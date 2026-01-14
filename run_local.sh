#!/usr/bin/env bash
# =============================================================================
# TAG-Seq Local Execution Script
# =============================================================================
# This script runs the TAG-Seq pipeline locally using a Conda environment.
#
# Usage:
#   ./run_local.sh                    # Run with default settings (8 cores)
#   ./run_local.sh -n                 # Dry-run (show what would be done)
#   ./run_local.sh -j 16              # Run with 16 cores
#   ./run_local.sh --until consensus  # Run until a specific target
#   ./run_local.sh -- --forcerun qc   # Pass extra args to Snakemake
#
# =============================================================================

set -euo pipefail

# -----------------------------------------------------------------------------
# Configuration
# -----------------------------------------------------------------------------
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SNAKEFILE="${SCRIPT_DIR}/workflow/Snakefile"
CONFIG="${SCRIPT_DIR}/config/config.yaml"
CONDA_ENV_NAME="tagseq"
CONDA_ENV_FILE="${SCRIPT_DIR}/environment.yaml"

# Default settings
CORES=8
DRY_RUN=""
TARGET=""
EXTRA_ARGS=""

# -----------------------------------------------------------------------------
# Parse Arguments
# -----------------------------------------------------------------------------
show_help() {
	cat <<EOF
TAG-Seq Local Execution Script

Usage: $(basename "$0") [OPTIONS] [-- SNAKEMAKE_ARGS]

Options:
    -h, --help              Show this help message
    -n, --dry-run           Perform a dry run (show what would be done)
    -j, --jobs CORES        Number of cores to use (default: 8)
    -c, --config FILE       Path to config file (default: config/config.yaml)
    -t, --target TARGET     Specific target to build (e.g., qc, consensus)
    --create-env            Create/update the conda environment
    --unlock                Unlock the working directory
    --report FILE           Generate an HTML report

Examples:
    $(basename "$0")                    # Run full pipeline with 8 cores
    $(basename "$0") -n                 # Dry run
    $(basename "$0") -j 16              # Use 16 cores
    $(basename "$0") -t qc              # Run only QC steps
    $(basename "$0") -- --forcerun qc   # Force rerun of QC

EOF
}

CREATE_ENV=false
UNLOCK=false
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
		CORES="$2"
		shift 2
		;;
	-c | --config)
		CONFIG="$2"
		shift 2
		;;
	-t | --target)
		TARGET="$2"
		shift 2
		;;
	--create-env)
		CREATE_ENV=true
		shift
		;;
	--unlock)
		UNLOCK=true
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

log_error() {
	echo -e "\033[0;31m[ERROR]\033[0m $1" >&2
}

check_conda() {
	if ! command -v conda &>/dev/null; then
		log_error "Conda not found. Please install Conda/Mamba first."
		exit 1
	fi
}

check_env() {
	if ! conda env list | grep -q "^${CONDA_ENV_NAME} "; then
		log_error "Conda environment '${CONDA_ENV_NAME}' not found."
		log_info "Run: ./run_local.sh --create-env"
		exit 1
	fi
}

create_env() {
	log_info "Creating/updating conda environment '${CONDA_ENV_NAME}'..."

	# Prefer mamba if available
	if command -v mamba &>/dev/null; then
		mamba env create -f "${CONDA_ENV_FILE}" -n "${CONDA_ENV_NAME}" ||
			mamba env update -f "${CONDA_ENV_FILE}" -n "${CONDA_ENV_NAME}"
	else
		conda env create -f "${CONDA_ENV_FILE}" -n "${CONDA_ENV_NAME}" ||
			conda env update -f "${CONDA_ENV_FILE}" -n "${CONDA_ENV_NAME}"
	fi

	log_success "Environment '${CONDA_ENV_NAME}' is ready."
}

activate_env() {
	# Source conda.sh to enable conda activate
	CONDA_BASE=$(conda info --base)
	source "${CONDA_BASE}/etc/profile.d/conda.sh"
	conda activate "${CONDA_ENV_NAME}"
	log_info "Activated conda environment: ${CONDA_ENV_NAME}"
}

# -----------------------------------------------------------------------------
# Main
# -----------------------------------------------------------------------------
log_info "TAG-Seq Pipeline - Local Execution"
log_info "Working directory: ${SCRIPT_DIR}"

check_conda

# Create environment if requested
if [[ "${CREATE_ENV}" == true ]]; then
	create_env
	exit 0
fi

# Check environment exists
check_env

# Activate environment
activate_env

# Unlock if requested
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
CMD="snakemake"
CMD+=" --snakefile ${SNAKEFILE}"
CMD+=" --configfile ${CONFIG}"
CMD+=" --cores ${CORES}"
CMD+=" --printshellcmds"
CMD+=" --rerun-incomplete"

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
	log_success "Pipeline completed successfully!"
fi
