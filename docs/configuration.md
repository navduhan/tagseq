# Configuration Reference

This document provides a complete reference for all TAG-Seq configuration options.

## Table of Contents

- [Configuration Files](#configuration-files)
- [Sample Sheet](#sample-sheet)
- [Main Configuration](#main-configuration)
- [HPC Configuration](#hpc-configuration)
- [SLURM Profile](#slurm-profile)

---

## Configuration Files

| File | Purpose | Required |
|------|---------|----------|
| `config/config.yaml` | Main pipeline settings | Yes |
| `config/samples.tsv` | Sample information | Yes |
| `config/hpc.yaml` | HPC-specific settings | HPC only |
| `profiles/slurm/config.yaml` | SLURM job resources | HPC only |

---

## Sample Sheet

**File:** `config/samples.tsv`

Tab-separated file listing all samples to process.

### Format

```tsv
sample_id	r1	r2	platform	virus
S001	data/S001_R1.fastq.gz	data/S001_R2.fastq.gz	illumina	ampv
S002	data/S002_R1.fastq.gz	data/S002_R2.fastq.gz	illumina	ampv
S003	data/S003.fastq.gz	-	nanopore	influenza
```

### Columns

| Column | Type | Required | Description |
|--------|------|----------|-------------|
| `sample_id` | string | Yes | Unique sample identifier (alphanumeric, underscores) |
| `r1` | path | Yes | Path to R1 FASTQ file (or single file for Nanopore) |
| `r2` | path | No | Path to R2 FASTQ file (use `-` for single-end/Nanopore) |
| `platform` | enum | Yes | `illumina`, `nanopore`, or `auto` |
| `virus` | enum | Yes | `ampv` or `influenza` |

### Notes

- Paths can be absolute or relative to the pipeline directory
- FASTQ files can be gzipped (`.gz`) or uncompressed
- For Nanopore, use `-` for the r2 column
- Sample IDs must be unique and contain only `[A-Za-z0-9_]`

### Example: Mixed Platform Run

```tsv
sample_id	r1	r2	platform	virus
AMPV_IL_001	/data/illumina/S001_R1.fq.gz	/data/illumina/S001_R2.fq.gz	illumina	ampv
AMPV_IL_002	/data/illumina/S002_R1.fq.gz	/data/illumina/S002_R2.fq.gz	illumina	ampv
AMPV_NP_001	/data/nanopore/barcode01.fastq.gz	-	nanopore	ampv
FLU_IL_001	/data/illumina/FLU01_R1.fq.gz	/data/illumina/FLU01_R2.fq.gz	illumina	influenza
```

---

## Main Configuration

**File:** `config/config.yaml`

### Complete Reference

```yaml
# =============================================================================
# Sample Sheet
# =============================================================================
samples: "config/samples.tsv"

# =============================================================================
# Platform & Virus Settings
# =============================================================================

# Platform detection mode
# Options: auto | illumina | nanopore
# 'auto' detects based on read length and quality score distribution
platform: auto

# Target virus
# Options: ampv | influenza
virus: ampv

# Enable BLAST-based subtype detection
# When true, automatically determines subtype and selects appropriate reference
subtype_detection: true

# =============================================================================
# Assembly Settings
# =============================================================================

# Assembly mode
# Options: reference | denovo
# 'reference' is recommended for amplicon sequencing
assembly_mode: reference

# =============================================================================
# Quality Control
# =============================================================================
qc:
  illumina:
    min_length: 50           # Minimum read length after trimming
    min_quality: 20          # Minimum average quality score
    adapter_trim: true       # Auto-detect and trim adapters
    cut_front: 0             # Trim N bases from 5' end
    cut_tail: 0              # Trim N bases from 3' end
    
  nanopore:
    min_length: 200          # Minimum read length
    min_quality: 10          # Minimum average quality (Q10)
    headcrop: 50             # Trim N bases from start
    tailcrop: 50             # Trim N bases from end

# =============================================================================
# Read Mapping
# =============================================================================
mapping:
  illumina:
    min_mapping_quality: 30  # Minimum MAPQ to keep
    mark_duplicates: true    # Mark PCR duplicates
    
  nanopore:
    min_mapping_quality: 20  # Minimum MAPQ to keep
    preset: "map-ont"        # minimap2 preset (map-ont, map-hifi)

# =============================================================================
# Primer Trimming
# =============================================================================
primers:
  trim_primers: true         # Trim primer sequences from reads
  min_amplicon_depth: 20     # Flag amplicons below this depth
  
  # Primer BED files for each virus/subtype
  primer_files:
    ampv_a: "resources/primers/ampv_a_primers.bed"
    ampv_b: "resources/primers/ampv_b_primers.bed"
    influenza_ha: "resources/primers/influenza/HA_primers.bed"
    influenza_na: "resources/primers/influenza/NA_primers.bed"
    influenza_internal: "resources/primers/influenza/internal_primers.bed"

# =============================================================================
# Consensus Calling
# =============================================================================
consensus:
  min_depth: 10              # Mask positions below this depth with N
  min_freq: 0.75             # Call base if frequency >= threshold
  min_base_quality: 20       # Minimum base quality to count
  min_insert_size: 0         # Minimum insert size (0 = no filter)
  max_insert_size: 0         # Maximum insert size (0 = no filter)

# =============================================================================
# Reference Genomes
# =============================================================================
references:
  ampv:
    a: "resources/references/ampv/ampv_a.fasta"
    b: "resources/references/ampv/ampv_b.fasta"
  influenza:
    segments_dir: "resources/references/influenza/segments/"
    # Expects files: PB2.fasta, PB1.fasta, PA.fasta, HA.fasta,
    #                NP.fasta, NA.fasta, M.fasta, NS.fasta

# Annotation files for SnpEff database building
annotations:
  ampv:
    a: "resources/references/ampv/ampv_a.gff"
    b: "resources/references/ampv/ampv_b.gff"
  influenza:
    gff_dir: "resources/references/influenza/annotations/"

# =============================================================================
# Subtype Detection (BLAST)
# =============================================================================
subtype_db:
  ampv: "resources/blast_db/ampv_subtypes.fasta"
  influenza: "resources/blast_db/influenza_subtypes.fasta"

# =============================================================================
# Variant Calling
# =============================================================================
variants:
  enabled: true
  
  illumina:
    caller: "bcftools"       # bcftools | freebayes
    min_depth: 10            # Minimum depth at variant site
    min_qual: 20             # Minimum variant quality
    min_allele_freq: 0.25    # Minimum allele frequency
    
  nanopore:
    caller: "medaka"         # medaka (GPU-accelerated)
    model: "r941_min_hac_g507"  # Medaka model for your flowcell/basecaller

# =============================================================================
# Variant Annotation (SnpEff)
# =============================================================================
annotation:
  enabled: true
  build_db: true             # Build custom SnpEff database from GFF

# =============================================================================
# Phylogenetic Analysis
# =============================================================================
phylogeny:
  enabled: true
  aligner: "mafft"           # mafft | muscle
  tree_builder: "iqtree"     # iqtree | fasttree
  bootstrap: 1000            # UFBoot replicates (IQ-TREE)
  model: "AUTO"              # Model selection (AUTO = ModelFinder)
  outgroup: null             # Outgroup sequence ID (optional)
  
  # Include background/reference sequences
  include_background: true
  background_dir: "resources/background_sequences/"

# =============================================================================
# Reporting
# =============================================================================
reporting:
  generate_html: true        # Generate interactive HTML reports
  generate_pdf: false        # Generate PDF reports (requires weasyprint)
  coverage_plot_format: "png"  # png | svg | pdf

# =============================================================================
# Resource Allocation (Local)
# =============================================================================
resources:
  threads:
    qc: 4
    mapping: 8
    assembly: 8
    variants: 4
    phylogeny: 4
  memory:
    default: "4G"
    assembly: "16G"
    phylogeny: "8G"

# =============================================================================
# Output
# =============================================================================
output_dir: "results"
```

### Parameter Details

#### Platform Detection

| Value | Description |
|-------|-------------|
| `auto` | Detect platform from read characteristics |
| `illumina` | Force Illumina processing |
| `nanopore` | Force Nanopore processing |

Auto-detection examines:
- Read length distribution
- Quality score encoding
- File naming patterns

#### Variant Callers

**Illumina:**

| Caller | Description | Best For |
|--------|-------------|----------|
| `bcftools` | Fast, standard caller | Most use cases |
| `freebayes` | Bayesian caller | Low-frequency variants |

**Nanopore:**

| Caller | Description | Notes |
|--------|-------------|-------|
| `medaka` | Neural network caller | GPU-accelerated, most accurate |

#### Medaka Models

Select based on your flowcell and basecaller:

| Model | Flowcell | Basecaller |
|-------|----------|------------|
| `r941_min_hac_g507` | R9.4.1 | Guppy HAC |
| `r941_min_sup_g507` | R9.4.1 | Guppy SUP |
| `r1041_e82_400bps_hac_g632` | R10.4.1 | Guppy HAC |
| `r1041_e82_400bps_sup_g632` | R10.4.1 | Guppy SUP |

See [Medaka models](https://github.com/nanoporetech/medaka#models) for full list.

#### Phylogeny Settings

| Parameter | Options | Description |
|-----------|---------|-------------|
| `aligner` | mafft, muscle | Multiple sequence aligner |
| `tree_builder` | iqtree, fasttree | Tree inference method |
| `bootstrap` | integer | Bootstrap replicates (IQ-TREE) |
| `model` | AUTO, GTR+G, etc. | Substitution model |

---

## HPC Configuration

**File:** `config/hpc.yaml`

### Complete Reference

```yaml
# =============================================================================
# SLURM Settings
# =============================================================================
slurm:
  default_partition: "normal"     # Standard compute partition
  gpu_partition: "gpu"            # GPU partition for medaka
  highmem_partition: "highmem"    # High-memory partition
  account: ""                     # Allocation account (if required)
  qos: ""                         # Quality of Service (if required)
  max_walltime: "24:00:00"        # Maximum job duration
  email: ""                       # Email for notifications
  email_type: "FAIL"              # NONE, BEGIN, END, FAIL, ALL

# =============================================================================
# Paths
# =============================================================================
paths:
  scratch: "/scratch/$USER/tagseq"           # Scratch directory
  data_dir: "/data/projects/tagseq"          # Input data location
  results_dir: "/data/projects/tagseq/results"  # Output location
  container: "/data/containers/tagseq.sif"   # Singularity container
  databases: "/data/databases"               # Shared databases

# =============================================================================
# Singularity Settings
# =============================================================================
singularity:
  module: "singularity/3.11"      # Module to load (or empty)
  
  # Bind paths (host:container format)
  bind_paths:
    - "/data:/data"
    - "/scratch:/scratch"
    - "/home/$USER:/home/$USER"
  
  extra_binds: []                 # Additional bind paths
  nvidia_gpu: true                # Enable GPU support (--nv flag)
  cache_dir: "/scratch/$USER/.singularity/cache"
  tmp_dir: "/scratch/$USER/.singularity/tmp"

# =============================================================================
# Modules to Load
# =============================================================================
modules:
  - "singularity/3.11"
  # - "cuda/11.8"                 # If GPU nodes need CUDA

# =============================================================================
# Environment Variables
# =============================================================================
env_vars:
  TMPDIR: "/scratch/$USER/tmp"
  SINGULARITY_CACHEDIR: "/scratch/$USER/.singularity/cache"
  SINGULARITY_TMPDIR: "/scratch/$USER/.singularity/tmp"
  PYTHONDONTWRITEBYTECODE: "1"

# =============================================================================
# Resource Limits
# =============================================================================
resources:
  max_jobs: 50                    # Maximum concurrent SLURM jobs
  max_jobs_per_rule: 20           # Max jobs per rule type
  local_cores: 4                  # Cores for local rules
```

### Cluster-Specific Examples

#### SDSU Cluster

```yaml
slurm:
  default_partition: "compute"
  gpu_partition: "gpu-shared"
  account: "your-allocation"

singularity:
  module: "singularitypro"
  bind_paths:
    - "/expanse/lustre:/expanse/lustre"
    - "/scratch:/scratch"
```

#### Generic SLURM Cluster

```yaml
slurm:
  default_partition: "batch"
  gpu_partition: "gpu"
  
singularity:
  module: "singularity"
  bind_paths:
    - "/home:/home"
    - "/work:/work"
```

---

## SLURM Profile

**File:** `profiles/slurm/config.yaml`

This file controls per-rule resource allocation for SLURM jobs.

### Key Sections

#### Default Resources

```yaml
default-resources:
  slurm_partition: "normal"
  mem_mb: 4000
  runtime: 60          # minutes
  cpus_per_task: 1
  slurm_extra: "'--mail-type=FAIL'"
```

#### Per-Rule Resources

```yaml
set-resources:
  # QC rules
  fastp_paired:
    cpus_per_task: 4
    mem_mb: 8000
    runtime: 30
    
  # Alignment (heavier)
  bwa_mem2_paired:
    cpus_per_task: 8
    mem_mb: 16000
    runtime: 120
    
  # GPU rule (medaka)
  medaka_consensus:
    cpus_per_task: 8
    mem_mb: 16000
    runtime: 120
    slurm_partition: "gpu"
    slurm_extra: "'--gres=gpu:1 --mail-type=FAIL'"
    
  # Assembly (very heavy)
  spades:
    cpus_per_task: 16
    mem_mb: 64000
    runtime: 480
```

#### Local Rules

Rules that run on the login node (not submitted to SLURM):

```yaml
localrules:
  - all
  - generate_sample_list
  - rename_consensus_header
  - combine_consensus
  - collect_background_sequences
  - combine_for_phylogeny
```

### Customizing Resources

To increase resources for a specific rule:

```yaml
set-resources:
  your_rule_name:
    cpus_per_task: 16
    mem_mb: 32000
    runtime: 240
    slurm_partition: "highmem"
```

---

## Environment Variables

### Pipeline Variables

| Variable | Description | Example |
|----------|-------------|---------|
| `TAGSEQ_CONTAINER` | Path to Singularity container | `/data/tagseq.sif` |
| `TAGSEQ_BIND_PATHS` | Colon-separated bind paths | `/data:/data:/scratch:/scratch` |

### Snakemake Variables

| Variable | Description |
|----------|-------------|
| `SNAKEMAKE_PROFILE` | Default profile to use |
| `SNAKEMAKE_OUTPUT_CACHE` | Output caching directory |

---

## Next Steps

- [Usage Guide](usage.md) - Run the pipeline
- [Output Reference](output.md) - Understand the results
