# Installation Guide

This guide covers installing TAG-Seq for both local (laptop/workstation) and HPC (cluster) environments.

## Table of Contents

- [Prerequisites](#prerequisites)
- [Local Installation](#local-installation)
- [HPC Installation](#hpc-installation)
- [Verifying Installation](#verifying-installation)
- [Reference Data Setup](#reference-data-setup)

---

## Prerequisites

### Local Environment

| Requirement | Version | Purpose |
|-------------|---------|---------|
| Conda or Mamba | Latest | Package management |
| Git | Any | Clone repository |
| Python | 3.9+ | Scripts (installed via conda) |

### HPC Environment

| Requirement | Version | Purpose |
|-------------|---------|---------|
| Singularity/Apptainer | 3.7+ | Container runtime |
| SLURM | Any | Job scheduler |
| Python | 3.6+ | Helper scripts |

---

## Local Installation

### Step 1: Clone the Repository

```bash
git clone https://github.com/your-repo/tagseq.git
cd tagseq
```

### Step 2: Install Conda/Mamba

If you don't have Conda installed:

```bash
# Option A: Miniforge (recommended, includes mamba)
curl -L -O "https://github.com/conda-forge/miniforge/releases/latest/download/Miniforge3-$(uname)-$(uname -m).sh"
bash Miniforge3-$(uname)-$(uname -m).sh

# Option B: Miniconda
curl -L -O "https://repo.anaconda.com/miniconda/Miniconda3-latest-Linux-x86_64.sh"
bash Miniconda3-latest-Linux-x86_64.sh
```

Restart your shell after installation.

### Step 3: Create the Environment

Using the convenience script:

```bash
./run_local.sh --create-env
```

Or manually:

```bash
# With mamba (faster)
mamba env create -f environment.yaml

# Or with conda
conda env create -f environment.yaml
```

This creates a `tagseq` environment with all required tools.

### Step 4: Verify Installation

```bash
# Activate environment
conda activate tagseq

# Check key tools
snakemake --version
fastp --version
bwa-mem2 version
minimap2 --version
ivar version
```

---

## HPC Installation

### Step 1: Clone the Repository

```bash
# Clone to your project directory
cd /data/projects/your-project
git clone https://github.com/your-repo/tagseq.git
cd tagseq
```

### Step 2: Build the Singularity Container

**Option A: Build on the cluster (requires fakeroot)**

```bash
cd containers

# Load Singularity module
module load singularity

# Build container
singularity build --fakeroot tagseq.sif Singularity.def
```

**Option B: Build locally with sudo**

```bash
# On a machine with sudo access
cd containers
sudo singularity build tagseq.sif Singularity.def

# Transfer to cluster
scp tagseq.sif user@cluster:/data/containers/
```

**Option C: Build using Singularity remote builder**

```bash
# Requires Sylabs account
singularity build --remote tagseq.sif Singularity.def
```

### Step 3: Configure HPC Settings

Edit `config/hpc.yaml` for your cluster:

```yaml
slurm:
  default_partition: "normal"      # Your standard partition
  gpu_partition: "gpu"             # GPU partition (for medaka)
  account: "your-allocation"       # Allocation/account name
  email: "you@university.edu"      # Job notifications

paths:
  scratch: "/scratch/$USER/tagseq"
  container: "/data/containers/tagseq.sif"

singularity:
  module: "singularity/3.11"       # Module name on your cluster
  bind_paths:
    - "/data:/data"
    - "/scratch:/scratch"
    - "/home/$USER:/home/$USER"
  nvidia_gpu: true                 # Enable GPU for medaka

modules:
  - "singularity/3.11"
```

### Step 4: Test the Container

```bash
# Load Singularity
module load singularity

# Test container
singularity exec /data/containers/tagseq.sif snakemake --version
singularity exec /data/containers/tagseq.sif fastp --version
```

### Step 5: Test GPU Support (Optional)

If using Nanopore data with medaka:

```bash
# Request a GPU node
srun -p gpu --gres=gpu:1 --time=00:10:00 --pty bash

# Test GPU visibility
singularity exec --nv /data/containers/tagseq.sif nvidia-smi
singularity exec --nv /data/containers/tagseq.sif medaka --version
```

---

## Verifying Installation

### Dry Run Test

After installation, verify the workflow:

```bash
# Local
./run_local.sh -n

# HPC
./run_hpc.sh -n
```

A successful dry run shows the jobs that would be executed without errors.

### Common Verification Commands

```bash
# Check Snakemake
snakemake --version

# Check YAML configs are valid
python3 -c "import yaml; yaml.safe_load(open('config/config.yaml'))"

# List available rules
snakemake --snakefile workflow/Snakefile --list
```

---

## Reference Data Setup

The pipeline requires reference genomes and primer files.

### Directory Structure

```
resources/
├── references/
│   ├── ampv/
│   │   ├── ampv_a.fasta          # aMPV subtype A reference
│   │   ├── ampv_a.gff            # Annotations
│   │   ├── ampv_b.fasta          # aMPV subtype B reference
│   │   └── ampv_b.gff
│   └── influenza/
│       ├── segments/
│       │   ├── PB2.fasta
│       │   ├── PB1.fasta
│       │   ├── PA.fasta
│       │   ├── HA.fasta
│       │   ├── NP.fasta
│       │   ├── NA.fasta
│       │   ├── M.fasta
│       │   └── NS.fasta
│       └── annotations/
│           ├── PB2.gff
│           └── ...
├── primers/
│   ├── ampv_a_primers.bed
│   ├── ampv_b_primers.bed
│   └── influenza/
│       ├── HA_primers.bed
│       ├── NA_primers.bed
│       └── internal_primers.bed
├── blast_db/
│   ├── ampv_subtypes.fasta       # For subtype detection
│   └── influenza_subtypes.fasta
└── background_sequences/
    └── *.fasta                    # Reference sequences for phylogeny
```

### Obtaining References

**aMPV References:**

```bash
# Download from NCBI (example accessions)
# aMPV-A: NC_039229.1
# aMPV-B: NC_007652.1

cd resources/references/ampv
# Use your preferred method (Entrez, wget, etc.)
```

**Influenza References:**

```bash
# Download from NCBI Influenza Virus Database
# https://www.ncbi.nlm.nih.gov/genomes/FLU/Database/nph-select.cgi

cd resources/references/influenza/segments
# Download each segment separately
```

### Creating Primer BED Files

Primer files must be in BED format with 6 columns:

```
chrom    start    end    name              pool    strand
NC_039229.1    100    125    aMPV_1_LEFT      1    +
NC_039229.1    450    475    aMPV_1_RIGHT     1    -
NC_039229.1    400    425    aMPV_2_LEFT      2    +
NC_039229.1    800    825    aMPV_2_RIGHT     2    -
```

**Column descriptions:**

| Column | Description |
|--------|-------------|
| chrom | Reference sequence name (must match FASTA header) |
| start | 0-based start position |
| end | End position |
| name | Primer name (must end in _LEFT or _RIGHT) |
| pool | Pool number (1 or 2 for alternating pools) |
| strand | + for forward, - for reverse |

### Building BLAST Databases

For subtype detection:

```bash
# aMPV subtype database
cd resources/blast_db
makeblastdb -in ampv_subtypes.fasta -dbtype nucl -parse_seqids

# Influenza subtype database
makeblastdb -in influenza_subtypes.fasta -dbtype nucl -parse_seqids
```

---

## Environment Variables

### Local

```bash
# Add to ~/.bashrc for convenience
export TAGSEQ_DIR="/path/to/tagseq"
alias tagseq="cd $TAGSEQ_DIR && conda activate tagseq"
```

### HPC

```bash
# Add to ~/.bashrc
export TAGSEQ_CONTAINER="/data/containers/tagseq.sif"
export TAGSEQ_BIND_PATHS="/data:/data,/scratch:/scratch"
```

---

## Updating the Pipeline

### Local

```bash
cd /path/to/tagseq
git pull

# Update conda environment if environment.yaml changed
mamba env update -f environment.yaml
```

### HPC

```bash
cd /path/to/tagseq
git pull

# Rebuild container if Singularity.def changed
cd containers
singularity build --fakeroot tagseq.sif Singularity.def
```

---

## Next Steps

- [Configuration Guide](configuration.md) - Configure the pipeline for your data
- [Usage Guide](usage.md) - Run the pipeline
