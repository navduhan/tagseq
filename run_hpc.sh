#!/usr/bin/env bash
# =============================================================================
# TAG-Seq HPC Execution Script
# =============================================================================
# This script runs the TAG-Seq pipeline on an HPC cluster using SLURM and
# Singularity containers.
#
# Usage:
#   ./run_hpc.sh                      # Run with default settings
#   ./run_hpc.sh -n                   # Dry-run (show what would be done)
#   ./run_hpc.sh -j 100               # Allow up to 100 concurrent jobs
#   ./run_hpc.sh --local              # Run interactively (not via SLURM)
#   ./run_hpc.sh -- --forcerun qc     # Pass extra args to Snakemake
#
# Before first use:
#   1. Edit config/hpc.yaml with your cluster settings
#   2. Build the Singularity container (or use a pre-built one)
#   3. Update paths in hpc.yaml to match your cluster
#
# =============================================================================

set -euo pipefail

# -----------------------------------------------------------------------------
# Configuration
# -----------------------------------------------------------------------------
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SNAKEFILE="${SCRIPT_DIR}/workflow/Snakefile"
CONFIG="${SCRIPT_DIR}/config/config.yaml"
HPC_CONFIG="${SCRIPT_DIR}/config/hpc.yaml"
SLURM_PROFILE="${SCRIPT_DIR}/profiles/slurm"

# Defaults (can be overridden by hpc.yaml or command line)
MAX_JOBS=50
DRY_RUN=""
TARGET=""
EXTRA_ARGS=""
RUN_LOCAL=false
CONTAINER=""

# Bind paths (loaded from hpc.yaml, but can add defaults here)
BIND_PATHS=()

# -----------------------------------------------------------------------------
# Parse Arguments
# -----------------------------------------------------------------------------
show_help() {
	cat <<EOF
TAG-Seq HPC Execution Script

Usage: $(basename "$0") [OPTIONS] [-- SNAKEMAKE_ARGS]

Options:
    -h, --help              Show this help message
    -n, --dry-run           Perform a dry run (show what would be done)
    -j, --jobs NUM          Maximum concurrent SLURM jobs (default: 50)
    -c, --config FILE       Path to config file (default: config/config.yaml)
    -C, --container FILE    Path to Singularity container (.sif)
    -t, --target TARGET     Specific target to build (e.g., qc, consensus)
    --local                 Run locally on login node (not via SLURM)
    --unlock                Unlock the working directory
    --status                Show status of running/pending jobs
    --cancel                Cancel all TAG-Seq jobs
    --report FILE           Generate an HTML report

Environment:
    TAGSEQ_CONTAINER        Alternative way to specify container path
    TAGSEQ_BIND_PATHS       Colon-separated bind paths

Examples:
    $(basename "$0")                        # Submit to SLURM
    $(basename "$0") -n                     # Dry run
    $(basename "$0") -j 100                 # Allow 100 concurrent jobs
    $(basename "$0") -C tagseq.sif          # Use specific container
    $(basename "$0") --local -j 8           # Run locally with 8 cores

EOF
}

UNLOCK=false
SHOW_STATUS=false
CANCEL_JOBS=false
REPORT=""

while [[ $# -gt 0 ]]; do
	case $1 in
	-h | --help)
		show_help
		exit 0
		;;
	-n | --dry-run)
		DRY_RUN="-n"
		shift
		;;
	-j | --jobs)
		MAX_JOBS="$2"
		shift 2
		;;
	-c | --config)
		CONFIG="$2"
		shift 2
		;;
	-C | --container)
		CONTAINER="$2"
		shift 2
		;;
	-t | --target)
		TARGET="$2"
		shift 2
		;;
	--local)
		RUN_LOCAL=true
		shift
		;;
	--unlock)
		UNLOCK=true
		shift
		;;
	--status)
		SHOW_STATUS=true
		shift
		;;
	--cancel)
		CANCEL_JOBS=true
		shift
		;;
	--report)
		REPORT="$2"
		shift 2
		;;
	--)
		shift
		EXTRA_ARGS="$*"
		break
		;;
	*)
		echo "Unknown option: $1"
		show_help
		exit 1
		;;
	esac
done

# -----------------------------------------------------------------------------
# Functions
# -----------------------------------------------------------------------------
log_info() {
	echo -e "\033[0;34m[INFO]\033[0m $1"
}

log_success() {
	echo -e "\033[0;32m[SUCCESS]\033[0m $1"
}

log_warn() {
	echo -e "\033[0;33m[WARN]\033[0m $1"
}

log_error() {
	echo -e "\033[0;31m[ERROR]\033[0m $1" >&2
}

# Parse YAML value (simple, single-line values only)
parse_yaml_value() {
	local file="$1"
	local key="$2"
	grep -E "^\s*${key}:" "$file" 2>/dev/null | head -1 | sed 's/.*:\s*"\?\([^"]*\)"\?.*/\1/' | sed 's/#.*//' | xargs
}

# Parse YAML list (indented items starting with -)
parse_yaml_list() {
	local file="$1"
	local section="$2"
	awk -v section="$section" '
        $0 ~ "^"section":" { capture=1; next }
        capture && /^[a-z]/ { capture=0 }
        capture && /^\s*-/ { gsub(/^\s*-\s*/, ""); gsub(/"/, ""); print }
    ' "$file"
}

load_hpc_config() {
	if [[ ! -f "${HPC_CONFIG}" ]]; then
		log_warn "HPC config not found: ${HPC_CONFIG}"
		log_warn "Using default settings. Consider creating config/hpc.yaml"
		return
	fi

	log_info "Loading HPC configuration from ${HPC_CONFIG}"

	# Load container path if not specified on command line
	if [[ -z "${CONTAINER}" ]]; then
		CONTAINER=$(parse_yaml_value "${HPC_CONFIG}" "container")
	fi

	# Load Singularity module
	SINGULARITY_MODULE=$(parse_yaml_value "${HPC_CONFIG}" "module")

	# Load bind paths
	while IFS= read -r path; do
		if [[ -n "$path" ]]; then
			BIND_PATHS+=("$path")
		fi
	done < <(parse_yaml_list "${HPC_CONFIG}" "bind_paths")

	# Load environment variables section
	TMPDIR_VAL=$(parse_yaml_value "${HPC_CONFIG}" "TMPDIR")
	if [[ -n "${TMPDIR_VAL}" ]]; then
		export TMPDIR="${TMPDIR_VAL/\$USER/$USER}"
	fi

	SINGULARITY_CACHEDIR_VAL=$(parse_yaml_value "${HPC_CONFIG}" "SINGULARITY_CACHEDIR")
	if [[ -n "${SINGULARITY_CACHEDIR_VAL}" ]]; then
		export SINGULARITY_CACHEDIR="${SINGULARITY_CACHEDIR_VAL/\$USER/$USER}"
	fi

	SINGULARITY_TMPDIR_VAL=$(parse_yaml_value "${HPC_CONFIG}" "SINGULARITY_TMPDIR")
	if [[ -n "${SINGULARITY_TMPDIR_VAL}" ]]; then
		export SINGULARITY_TMPDIR="${SINGULARITY_TMPDIR_VAL/\$USER/$USER}"
	fi
}

load_modules() {
	if [[ ! -f "${HPC_CONFIG}" ]]; then
		return
	fi

	# Load modules from config
	while IFS= read -r mod; do
		if [[ -n "$mod" ]]; then
			log_info "Loading module: ${mod}"
			module load "$mod" 2>/dev/null || log_warn "Failed to load module: ${mod}"
		fi
	done < <(parse_yaml_list "${HPC_CONFIG}" "modules")
}

check_singularity() {
	if ! command -v singularity &>/dev/null; then
		log_error "Singularity not found. Load the module or install Singularity."
		log_info "Try: module load singularity"
		exit 1
	fi
}

check_container() {
	# Check environment variable if not set
	if [[ -z "${CONTAINER}" ]]; then
		CONTAINER="${TAGSEQ_CONTAINER:-}"
	fi

	if [[ -z "${CONTAINER}" ]]; then
		log_error "Container not specified. Use -C or set in config/hpc.yaml"
		exit 1
	fi

	if [[ ! -f "${CONTAINER}" ]]; then
		log_error "Container not found: ${CONTAINER}"
		log_info "Build it with: singularity build tagseq.sif containers/Singularity.def"
		exit 1
	fi

	log_info "Using container: ${CONTAINER}"
}

build_bind_args() {
	local bind_str=""

	# Add paths from config
	for path in "${BIND_PATHS[@]}"; do
		# Expand $USER
		path="${path/\$USER/$USER}"
		if [[ -n "${bind_str}" ]]; then
			bind_str+=","
		fi
		bind_str+="${path}"
	done

	# Add environment variable paths
	if [[ -n "${TAGSEQ_BIND_PATHS:-}" ]]; then
		IFS=':' read -ra extra_paths <<<"${TAGSEQ_BIND_PATHS}"
		for path in "${extra_paths[@]}"; do
			if [[ -n "${bind_str}" ]]; then
				bind_str+=","
			fi
			bind_str+="${path}"
		done
	fi

	# Add script directory (always needed)
	if [[ -n "${bind_str}" ]]; then
		bind_str+=","
	fi
	bind_str+="${SCRIPT_DIR}:${SCRIPT_DIR}"

	# Add current working directory if different
	local cwd
	cwd=$(pwd)
	if [[ "${cwd}" != "${SCRIPT_DIR}" ]]; then
		bind_str+=",${cwd}:${cwd}"
	fi

	echo "${bind_str}"
}

show_job_status() {
	log_info "Checking SLURM job status..."
	squeue -u "${USER}" -n "smk-*" --format="%.18i %.15j %.8T %.10M %.9l %.6D %R" 2>/dev/null ||
		squeue -u "${USER}" --format="%.18i %.15j %.8T %.10M %.9l %.6D %R"
}

cancel_all_jobs() {
	log_warn "Cancelling all Snakemake jobs..."
	scancel -u "${USER}" -n "smk-*" 2>/dev/null ||
		scancel -u "${USER}" --name="snakemake*"
	log_success "Cancellation requested."
}

create_directories() {
	# Create necessary directories
	local dirs=(
		"${SINGULARITY_CACHEDIR:-/tmp/.singularity/cache}"
		"${SINGULARITY_TMPDIR:-/tmp/.singularity/tmp}"
		"${TMPDIR:-/tmp}"
	)

	for dir in "${dirs[@]}"; do
		dir="${dir/\$USER/$USER}"
		if [[ ! -d "${dir}" ]]; then
			mkdir -p "${dir}" 2>/dev/null || true
		fi
	done
}

# -----------------------------------------------------------------------------
# Main
# -----------------------------------------------------------------------------
log_info "TAG-Seq Pipeline - HPC Execution"
log_info "Working directory: ${SCRIPT_DIR}"

# Load HPC configuration
load_hpc_config

# Handle special commands
if [[ "${SHOW_STATUS}" == true ]]; then
	show_job_status
	exit 0
fi

if [[ "${CANCEL_JOBS}" == true ]]; then
	cancel_all_jobs
	exit 0
fi

# Load modules
load_modules

# Check Singularity is available
check_singularity

# Check container exists
check_container

# Create necessary directories
create_directories

# Build Singularity bind arguments
BIND_ARGS=$(build_bind_args)
log_info "Singularity bind paths: ${BIND_ARGS}"

# Check for NVIDIA GPU support
NVIDIA_ARGS=""
if [[ -f "${HPC_CONFIG}" ]]; then
	nvidia_gpu=$(parse_yaml_value "${HPC_CONFIG}" "nvidia_gpu")
	if [[ "${nvidia_gpu}" == "true" ]]; then
		NVIDIA_ARGS="--nv"
		log_info "GPU support enabled (--nv flag)"
	fi
fi

# Build Singularity args string
SINGULARITY_ARGS="--bind ${BIND_ARGS}"
if [[ -n "${NVIDIA_ARGS}" ]]; then
	SINGULARITY_ARGS+=" ${NVIDIA_ARGS}"
fi

# Handle unlock
if [[ "${UNLOCK}" == true ]]; then
	log_info "Unlocking working directory..."
	snakemake --snakefile "${SNAKEFILE}" --unlock
	log_success "Directory unlocked."
	exit 0
fi

# Generate report if requested
if [[ -n "${REPORT}" ]]; then
	log_info "Generating report: ${REPORT}"
	snakemake --snakefile "${SNAKEFILE}" --report "${REPORT}"
	log_success "Report generated: ${REPORT}"
	exit 0
fi

# Build Snakemake command
if [[ "${RUN_LOCAL}" == true ]]; then
	# Run locally with Singularity (no SLURM)
	CMD="snakemake"
	CMD+=" --snakefile ${SNAKEFILE}"
	CMD+=" --configfile ${CONFIG}"
	CMD+=" --cores ${MAX_JOBS}"
	CMD+=" --use-singularity"
	CMD+=" --singularity-args '${SINGULARITY_ARGS}'"
	CMD+=" --singularity-prefix ${SCRIPT_DIR}/.singularity"
	CMD+=" --printshellcmds"
	CMD+=" --rerun-incomplete"
else
	# Run via SLURM profile
	CMD="snakemake"
	CMD+=" --snakefile ${SNAKEFILE}"
	CMD+=" --configfile ${CONFIG}"
	CMD+=" --profile ${SLURM_PROFILE}"
	CMD+=" --jobs ${MAX_JOBS}"
	CMD+=" --singularity-args '${SINGULARITY_ARGS}'"
	CMD+=" --singularity-prefix ${SCRIPT_DIR}/.singularity"
	CMD+=" --rerun-incomplete"
fi

# Add dry-run flag if set
if [[ -n "${DRY_RUN}" ]]; then
	CMD+=" ${DRY_RUN}"
fi

# Add target if specified
if [[ -n "${TARGET}" ]]; then
	CMD+=" ${TARGET}"
fi

# Add extra args if provided
if [[ -n "${EXTRA_ARGS}" ]]; then
	CMD+=" ${EXTRA_ARGS}"
fi

# Display command
log_info "Running: ${CMD}"
echo ""

# Execute
eval "${CMD}"

if [[ -z "${DRY_RUN}" ]]; then
	if [[ "${RUN_LOCAL}" == true ]]; then
		log_success "Pipeline completed successfully!"
	else
		log_success "Jobs submitted to SLURM. Monitor with: ./run_hpc.sh --status"
	fi
fi
