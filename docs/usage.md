# Usage Guide

This guide explains how to run the TAG-Seq pipeline for both local and HPC environments.

## Table of Contents

- [Quick Start](#quick-start)
- [Preparing Input Data](#preparing-input-data)
- [Running Locally](#running-locally)
- [Running on HPC](#running-on-hpc)
- [Running Specific Steps](#running-specific-steps)
- [Resuming Failed Runs](#resuming-failed-runs)
- [Generating Reports](#generating-reports)
- [Best Practices](#best-practices)

---

## Quick Start

### Local (30 seconds)

```bash
# 1. Activate environment
conda activate tagseq

# 2. Edit sample sheet
nano config/samples.tsv

# 3. Dry run
./run_local.sh -n

# 4. Run
./run_local.sh -j 8
```

### HPC (30 seconds)

```bash
# 1. Edit sample sheet
nano config/samples.tsv

# 2. Dry run
./run_hpc.sh -n

# 3. Submit jobs
./run_hpc.sh
```

---

## Preparing Input Data

### Step 1: Organize FASTQ Files

Recommended directory structure:

```
data/
├── illumina/
│   ├── Sample1_R1.fastq.gz
│   ├── Sample1_R2.fastq.gz
│   ├── Sample2_R1.fastq.gz
│   └── Sample2_R2.fastq.gz
└── nanopore/
    ├── barcode01.fastq.gz
    ├── barcode02.fastq.gz
    └── barcode03.fastq.gz
```

### Step 2: Create Sample Sheet

Edit `config/samples.tsv`:

```tsv
sample_id	r1	r2	platform	virus
Sample1	data/illumina/Sample1_R1.fastq.gz	data/illumina/Sample1_R2.fastq.gz	illumina	ampv
Sample2	data/illumina/Sample2_R1.fastq.gz	data/illumina/Sample2_R2.fastq.gz	illumina	ampv
NP_001	data/nanopore/barcode01.fastq.gz	-	nanopore	ampv
NP_002	data/nanopore/barcode02.fastq.gz	-	nanopore	influenza
```

**Tips:**
- Use tab characters between columns (not spaces)
- Use `-` for R2 with Nanopore samples
- Sample IDs should be alphanumeric with underscores only
- Paths can be absolute or relative

### Step 3: Verify Sample Sheet

```bash
# Check format
head config/samples.tsv

# Count samples
tail -n +2 config/samples.tsv | wc -l

# Verify files exist
tail -n +2 config/samples.tsv | cut -f2 | xargs ls -la
```

### Step 4: Configure Settings

Review and edit `config/config.yaml`:

```yaml
# Key settings to check
virus: ampv              # or 'influenza'
assembly_mode: reference # recommended for amplicons

consensus:
  min_depth: 10          # Adjust based on expected coverage
  min_freq: 0.75         # Consensus threshold

phylogeny:
  enabled: true          # Set false to skip phylogeny
```

---

## Running Locally

### Using the Convenience Script

```bash
# Basic run with 8 cores
./run_local.sh -j 8

# Dry run (show what would be done)
./run_local.sh -n

# Run with 16 cores
./run_local.sh -j 16

# Run specific target
./run_local.sh -t qc

# Run with custom config
./run_local.sh -c config/my_config.yaml
```

### Script Options

| Option | Description |
|--------|-------------|
| `-h, --help` | Show help message |
| `-n, --dry-run` | Show jobs without running |
| `-j, --jobs N` | Number of cores (default: 8) |
| `-c, --config FILE` | Custom config file |
| `-t, --target NAME` | Specific target to build |
| `--create-env` | Create/update conda environment |
| `--unlock` | Unlock working directory |
| `--report FILE` | Generate HTML report |

### Direct Snakemake Commands

```bash
# Activate environment first
conda activate tagseq

# Basic run
snakemake --snakefile workflow/Snakefile --cores 8

# Dry run
snakemake --snakefile workflow/Snakefile -n

# Run specific rule
snakemake --snakefile workflow/Snakefile --cores 8 results/qc/multiqc_report.html

# Force re-run a rule
snakemake --snakefile workflow/Snakefile --cores 8 --forcerun fastp_paired

# List all rules
snakemake --snakefile workflow/Snakefile --list
```

---

## Running on HPC

### Using the Convenience Script

```bash
# Submit jobs to SLURM
./run_hpc.sh

# Dry run
./run_hpc.sh -n

# Allow more concurrent jobs
./run_hpc.sh -j 100

# Use specific container
./run_hpc.sh -C /path/to/tagseq.sif

# Monitor job status
./run_hpc.sh --status

# Cancel all jobs
./run_hpc.sh --cancel
```

### Script Options

| Option | Description |
|--------|-------------|
| `-h, --help` | Show help message |
| `-n, --dry-run` | Show jobs without running |
| `-j, --jobs N` | Max concurrent SLURM jobs (default: 50) |
| `-C, --container` | Path to Singularity container |
| `-t, --target NAME` | Specific target to build |
| `--local` | Run locally with Singularity (no SLURM) |
| `--status` | Show SLURM job status |
| `--cancel` | Cancel all pipeline jobs |
| `--unlock` | Unlock working directory |

### Direct Snakemake Commands (HPC)

```bash
# Load Singularity
module load singularity

# Run with SLURM profile
snakemake \
    --snakefile workflow/Snakefile \
    --profile profiles/slurm \
    --use-singularity \
    --singularity-args "--bind /data:/data,/scratch:/scratch" \
    --jobs 50

# Dry run
snakemake \
    --snakefile workflow/Snakefile \
    --profile profiles/slurm \
    -n
```

### Monitoring Jobs

```bash
# Check pipeline job status
./run_hpc.sh --status

# SLURM queue
squeue -u $USER

# Watch job progress
watch -n 30 'squeue -u $USER | head -20'

# Check specific job
sacct -j JOBID --format=JobID,JobName,State,ExitCode,Elapsed
```

---

## Running Specific Steps

### Available Targets

| Target | Description |
|--------|-------------|
| `all` | Full pipeline (default) |
| `qc` | QC and trimming only |
| `align` | Up to alignment |
| `consensus` | Up to consensus generation |
| `variants` | Up to variant calling |
| `phylogeny` | Up to phylogenetic analysis |
| `reports` | Generate all reports |

### Examples

```bash
# QC only
./run_local.sh -t qc

# Everything up to consensus
./run_local.sh -t consensus

# Specific output file
./run_local.sh -- results/consensus/Sample1.fasta

# Multiple targets
./run_local.sh -- results/qc/multiqc_report.html results/phylogeny/tree.nwk
```

### Running Single Samples

```bash
# Specific sample consensus
snakemake --snakefile workflow/Snakefile \
    results/consensus/Sample1.fasta \
    --cores 4

# Specific sample report
snakemake --snakefile workflow/Snakefile \
    results/reports/Sample1_report.html \
    --cores 4
```

---

## Resuming Failed Runs

### Automatic Resume

Snakemake automatically resumes from where it left off:

```bash
# Just run again - completed steps are skipped
./run_local.sh -j 8
```

### Locked Directory

If the pipeline crashed, unlock first:

```bash
# Local
./run_local.sh --unlock

# HPC
./run_hpc.sh --unlock
```

### Force Re-run

```bash
# Re-run specific rule
./run_local.sh -- --forcerun rule_name

# Re-run from specific step
./run_local.sh -- --forceall --until consensus

# Re-run everything
./run_local.sh -- --forceall
```

### Check Incomplete Files

```bash
# List incomplete outputs
snakemake --snakefile workflow/Snakefile -n --rerun-incomplete

# Run and rerun incomplete
./run_local.sh -- --rerun-incomplete
```

---

## Generating Reports

### Snakemake Report

```bash
# Generate after pipeline completes
./run_local.sh --report pipeline_report.html

# Or directly
snakemake --snakefile workflow/Snakefile --report report.html
```

### Pipeline Reports

The pipeline automatically generates:

| Report | Location | Description |
|--------|----------|-------------|
| MultiQC | `results/qc/multiqc_report.html` | Aggregated QC metrics |
| Sample Reports | `results/reports/{sample}_report.html` | Per-sample summary |
| Run Summary | `results/reports/run_summary.html` | All samples overview |

---

## Best Practices

### Before Running

1. **Validate sample sheet**
   ```bash
   python3 -c "
   import pandas as pd
   df = pd.read_csv('config/samples.tsv', sep='\t')
   print(f'Samples: {len(df)}')
   print(df)
   "
   ```

2. **Check disk space**
   ```bash
   df -h .
   ```

3. **Dry run first**
   ```bash
   ./run_local.sh -n
   ```

### During Running

1. **Monitor progress**
   ```bash
   # Local
   tail -f .snakemake/log/*.log
   
   # HPC
   ./run_hpc.sh --status
   ```

2. **Check for errors**
   ```bash
   # Recent errors
   grep -r "Error" .snakemake/log/ | tail -20
   ```

### After Running

1. **Verify outputs**
   ```bash
   ls -la results/consensus/
   ls -la results/reports/
   ```

2. **Check quality**
   ```bash
   # Open MultiQC report
   open results/qc/multiqc_report.html
   ```

3. **Backup results**
   ```bash
   tar -czvf results_backup.tar.gz results/
   ```

### Performance Tips

#### Local

- Use SSD storage for input/output
- Set cores to physical CPU count
- Close other applications during runs

#### HPC

- Use scratch storage for working directory
- Increase `max_jobs` for large sample sets
- Use `--local` for testing before submitting

```bash
# Test with one sample first
head -2 config/samples.tsv > config/test_samples.tsv
./run_hpc.sh -c config/config.yaml --local -j 4
```

---

## Example Workflows

### Workflow 1: Small Illumina Run (< 10 samples)

```bash
# Setup
cp config/samples.tsv config/samples.tsv.bak
nano config/samples.tsv  # Add your samples

# Configure
nano config/config.yaml
# Set: virus: ampv
# Set: assembly_mode: reference

# Run locally
./run_local.sh -j 8

# Check results
ls results/consensus/
open results/qc/multiqc_report.html
```

### Workflow 2: Large HPC Run (100+ samples)

```bash
# Setup (on login node)
nano config/samples.tsv
nano config/hpc.yaml  # Verify cluster settings

# Dry run
./run_hpc.sh -n

# Submit with high parallelism
./run_hpc.sh -j 200

# Monitor
watch -n 60 './run_hpc.sh --status'

# When done, copy results
cp -r results/ /data/projects/my_analysis/
```

### Workflow 3: Mixed Platform Run

```bash
# Sample sheet with both platforms
cat << 'EOF' > config/samples.tsv
sample_id	r1	r2	platform	virus
IL_001	data/illumina/S1_R1.fq.gz	data/illumina/S1_R2.fq.gz	illumina	ampv
IL_002	data/illumina/S2_R1.fq.gz	data/illumina/S2_R2.fq.gz	illumina	ampv
NP_001	data/nanopore/bc01.fq.gz	-	nanopore	ampv
NP_002	data/nanopore/bc02.fq.gz	-	nanopore	ampv
EOF

# Run - pipeline handles both automatically
./run_local.sh -j 8
```

---

## Next Steps

- [Output Reference](output.md) - Understand the results
- [Troubleshooting](troubleshooting.md) - Fix common issues
