# TAG-Seq: Targeted Amplicon Genome Sequencing Pipeline

A Snakemake-based workflow for processing targeted amplicon sequencing data from **Avian Metapneumovirus (aMPV)** and **Avian Influenza** viruses.

## Features

- **Multi-platform support**: Illumina (paired-end) and Oxford Nanopore
- **Automatic detection**: Platform and virus subtype auto-detection
- **Complete workflow**: From raw reads to annotated consensus genomes
- **Primer coverage analysis**: Per-amplicon depth statistics and dropout detection
- **Variant calling**: SNP/indel calling with functional annotation (SnpEff)
- **Phylogenetic analysis**: Multiple sequence alignment and tree building
- **Rich reporting**: Interactive HTML reports with coverage plots
- **Dual execution modes**: Local (Conda) or HPC (SLURM + Singularity)

## Pipeline Workflow

```
Raw Reads -> Trim & QC -> Assembly -> Primer Mapping -> Coverage -> Variants -> Phylogeny
                                         |
                               Consensus Generation
```

## Quick Start

### Option 1: Local Execution (Laptop/Workstation)

Best for small datasets or testing.

```bash
# 1. Create the conda environment
./run_local.sh --create-env

# 2. Prepare your sample sheet
cp config/samples.tsv config/samples.tsv.bak
# Edit config/samples.tsv with your samples

# 3. Dry run to verify workflow
./run_local.sh -n

# 4. Run the pipeline
./run_local.sh -j 8
```

### Option 2: HPC Execution (SLURM Cluster)

Best for large datasets with many samples.

```bash
# 1. Build the Singularity container (one-time setup)
cd containers
sudo singularity build tagseq.sif Singularity.def
# Or without sudo: singularity build --fakeroot tagseq.sif Singularity.def

# 2. Configure HPC settings
cp config/hpc.yaml config/hpc.yaml.bak
# Edit config/hpc.yaml with your cluster settings

# 3. Prepare your sample sheet
# Edit config/samples.tsv

# 4. Dry run to verify workflow
./run_hpc.sh -n

# 5. Submit jobs to SLURM
./run_hpc.sh

# 6. Monitor job status
./run_hpc.sh --status
```

## Installation

### Prerequisites

- **Local**: Conda or Mamba
- **HPC**: Singularity/Apptainer, SLURM

### Local Environment Setup

```bash
# Using Mamba (recommended, faster)
mamba env create -f environment.yaml

# Or using Conda
conda env create -f environment.yaml

# Or use the convenience script
./run_local.sh --create-env
```

### HPC Container Setup

```bash
# Build container (requires root or fakeroot)
cd containers
singularity build tagseq.sif Singularity.def

# Move to a shared location
mv tagseq.sif /data/containers/

# Update config/hpc.yaml with container path
```

## Configuration

### Sample Sheet (`config/samples.tsv`)

```tsv
sample_id    r1                        r2                        platform    virus
S001         data/S001_R1.fastq.gz     data/S001_R2.fastq.gz     illumina    ampv
S002         data/S002.fastq.gz        -                         nanopore    influenza
```

| Column | Description |
|--------|-------------|
| sample_id | Unique sample identifier |
| r1 | Path to R1 FASTQ (or single-end/Nanopore reads) |
| r2 | Path to R2 FASTQ (use `-` for single-end/Nanopore) |
| platform | `illumina`, `nanopore`, or `auto` |
| virus | `ampv` or `influenza` |

### Main Configuration (`config/config.yaml`)

```yaml
# Platform: auto | illumina | nanopore
platform: auto

# Virus: ampv | influenza
virus: ampv

# Assembly mode: reference | denovo
assembly_mode: reference

# Consensus calling thresholds
consensus:
  min_depth: 10
  min_freq: 0.75

# Phylogeny settings
phylogeny:
  enabled: true
  include_background: true
```

### HPC Configuration (`config/hpc.yaml`)

Key settings to customize for your cluster:

```yaml
slurm:
  default_partition: "normal"
  gpu_partition: "gpu"
  account: "your-account"
  email: "you@university.edu"

paths:
  scratch: "/scratch/$USER/tagseq"
  container: "/data/containers/tagseq.sif"

singularity:
  module: "singularity/3.11"
  bind_paths:
    - "/data:/data"
    - "/scratch:/scratch"
  nvidia_gpu: true
```

## Execution Scripts

### Local: `run_local.sh`

```bash
./run_local.sh                    # Run with 8 cores (default)
./run_local.sh -n                 # Dry run
./run_local.sh -j 16              # Use 16 cores
./run_local.sh -t qc              # Run only QC steps
./run_local.sh --create-env       # Create/update conda environment
./run_local.sh --unlock           # Unlock if pipeline crashed
./run_local.sh --report report.html  # Generate HTML report
```

### HPC: `run_hpc.sh`

```bash
./run_hpc.sh                      # Submit jobs to SLURM
./run_hpc.sh -n                   # Dry run
./run_hpc.sh -j 100               # Allow 100 concurrent jobs
./run_hpc.sh -C /path/to/tagseq.sif  # Use specific container
./run_hpc.sh --local -j 8         # Run locally with Singularity
./run_hpc.sh --status             # Show job status
./run_hpc.sh --cancel             # Cancel all jobs
./run_hpc.sh --unlock             # Unlock working directory
```

## GPU Support (Nanopore)

Medaka (Nanopore variant caller) supports GPU acceleration:

1. **Container**: Built with NVIDIA/CUDA support
2. **SLURM profile**: Medaka jobs automatically request GPU partition
3. **Singularity**: Uses `--nv` flag when `nvidia_gpu: true` in hpc.yaml

To use GPU on HPC:
```yaml
# In config/hpc.yaml
slurm:
  gpu_partition: "gpu"  # Your GPU partition name

singularity:
  nvidia_gpu: true
```

## Output Structure

```
results/
├── qc/                    # FastQC, NanoPlot, MultiQC reports
├── trimmed/               # Trimmed FASTQ files
├── aligned/               # Sorted BAM files
├── primer_trimmed/        # Primer-trimmed BAM files
├── consensus/             # Consensus FASTA sequences
├── coverage/              # Depth files and coverage plots
├── variants/              # VCF files (raw and annotated)
├── phylogeny/             # Alignment and phylogenetic tree
└── reports/               # HTML reports (per-sample and summary)
```

## Supported Viruses

| Virus | Subtypes | Genome |
|-------|----------|--------|
| **aMPV** | A, B | ~13 kb single segment |
| **Avian Influenza** | H5N1, H7N9, etc. | 8 segments (PB2, PB1, PA, HA, NP, NA, M, NS) |

## Primer BED Format

Primer files should be in BED format:

```
chrom    start    end    name              pool    strand
NC_XXX   100      125    aMPV_A_1_LEFT     1       +
NC_XXX   450      475    aMPV_A_1_RIGHT    1       -
NC_XXX   400      425    aMPV_A_2_LEFT     2       +
NC_XXX   800      825    aMPV_A_2_RIGHT    2       -
```

Template files are provided in `resources/primers/`.

## Adding Background Sequences for Phylogeny

To include reference/background sequences in phylogenetic analysis:

1. Place FASTA files in `resources/background_sequences/`
2. Enable in config:
   ```yaml
   phylogeny:
     include_background: true
   ```

## Troubleshooting

### Pipeline Locked

If the pipeline crashes, the working directory may be locked:
```bash
./run_local.sh --unlock   # Local
./run_hpc.sh --unlock     # HPC
```

### HPC Jobs Failing

Check job logs:
```bash
# Find failed job IDs
./run_hpc.sh --status

# View SLURM output
cat slurm-<jobid>.out

# Cancel and restart
./run_hpc.sh --cancel
./run_hpc.sh
```

### Singularity Bind Errors

Ensure all data paths are bound:
```yaml
# In config/hpc.yaml
singularity:
  bind_paths:
    - "/your/data/path:/your/data/path"
```

### Memory Errors

Increase memory for specific rules in `profiles/slurm/config.yaml`:
```yaml
set-resources:
  your_rule_name:
    mem_mb: 32000
```

## Project Structure

```
tagseq/
├── run_local.sh              # Local execution script
├── run_hpc.sh                # HPC execution script
├── environment.yaml          # Conda environment (local)
├── workflow/
│   ├── Snakefile             # Main workflow entry
│   ├── rules/                # Snakemake rules (.smk files)
│   ├── scripts/              # Python helper scripts
│   └── envs/                 # Per-tool conda envs (reference)
├── config/
│   ├── config.yaml           # Pipeline configuration
│   ├── samples.tsv           # Sample sheet
│   └── hpc.yaml              # HPC-specific settings
├── profiles/
│   └── slurm/                # SLURM Snakemake profile
├── resources/
│   ├── primers/              # Primer BED files
│   ├── references/           # Reference genomes (user-provided)
│   └── background_sequences/ # Background seqs for phylogeny
├── schemas/                  # Config validation schemas
└── containers/
    ├── Dockerfile            # Docker container definition
    └── Singularity.def       # Singularity container definition
```

## Tool Versions

| Tool | Version | Purpose |
|------|---------|---------|
| fastp | >=0.23 | Illumina read QC/trimming |
| porechop | >=0.2.4 | Nanopore adapter removal |
| bwa-mem2 | >=2.2 | Illumina read mapping |
| minimap2 | >=2.24 | Nanopore read mapping |
| ivar | >=1.4 | Primer trimming & consensus |
| bcftools | >=1.17 | Variant calling |
| medaka | >=1.8 | Nanopore variant calling (GPU) |
| snpeff | >=5.1 | Variant annotation |
| mafft | >=7.5 | Multiple sequence alignment |
| iqtree | >=2.2 | Phylogenetic tree building |

## License

MIT License

## Citation

If you use TAG-Seq in your research, please cite:

> TAG-Seq Pipeline (2024). https://github.com/navduhan/tagseq

## Documentation

Full documentation is available at: https://navduhan.github.io/tagseq/

## Author

Naveen Duhan (naveen.duhan@outlook.com)
