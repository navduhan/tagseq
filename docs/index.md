# TAG-Seq Documentation

**TAG-Seq** (Targeted Amplicon Genome Sequencing) is a Snakemake-based bioinformatics pipeline for processing amplicon sequencing data from **Avian Metapneumovirus (aMPV)** and **Avian Influenza** viruses.

## Documentation Contents

| Document | Description |
|----------|-------------|
| [Installation](installation.md) | Setup instructions for local and HPC environments |
| [Configuration](configuration.md) | Complete configuration reference |
| [Usage](usage.md) | Running the pipeline step-by-step |
| [Output](output.md) | Description of all output files |
| [Troubleshooting](troubleshooting.md) | Common issues and solutions |
| [Development](development.md) | Guide for developers and contributors |

## Quick Links

- **First time?** Start with [Installation](installation.md)
- **Ready to run?** See [Usage](usage.md)
- **Something wrong?** Check [Troubleshooting](troubleshooting.md)

## Pipeline Overview

### Workflow Diagram

```
                                    TAG-Seq Pipeline
    ============================================================================
    
    INPUT                    PROCESSING                              OUTPUT
    -----                    ----------                              ------
    
    Raw FASTQ ──┬──> QC & Trimming ──> Alignment ──> Primer Trim ──┬──> Consensus FASTA
                │         │                │              │         │
                │         v                v              v         ├──> Coverage Plots
                │    QC Reports      BAM Files      Depth Stats     │
                │                                                   ├──> Variant VCF
                │                                                   │
                └──────────────────────────────────────────────────>├──> Phylogenetic Tree
                                                                    │
                                                                    └──> HTML Reports
```

### Processing Steps

| Step | Illumina Tools | Nanopore Tools | Output |
|------|----------------|----------------|--------|
| 1. QC & Trim | fastp | porechop + nanofilt | Trimmed FASTQ |
| 2. QC Report | FastQC | NanoPlot | HTML reports |
| 3. Alignment | BWA-MEM2 | minimap2 | Sorted BAM |
| 4. Dedup | Picard MarkDuplicates | - | Deduped BAM |
| 5. Primer Trim | iVar trim | iVar trim | Trimmed BAM |
| 6. Coverage | samtools depth | samtools depth | Depth files, plots |
| 7. Consensus | iVar consensus | iVar consensus | FASTA |
| 8. Variants | bcftools/freebayes | medaka | VCF |
| 9. Annotation | SnpEff | SnpEff | Annotated VCF |
| 10. Phylogeny | MAFFT + IQ-TREE | MAFFT + IQ-TREE | Newick tree |
| 11. Reports | MultiQC + custom | MultiQC + custom | HTML |

## Supported Viruses

### Avian Metapneumovirus (aMPV)

| Property | Value |
|----------|-------|
| Genome | ~13 kb, single segment, negative-sense ssRNA |
| Subtypes | A, B, C, D |
| Genes | N, P, M, F, M2, SH, G, L |

The pipeline supports aMPV subtypes A and B with pre-configured primer schemes.

### Avian Influenza Virus (AIV)

| Property | Value |
|----------|-------|
| Genome | ~13.5 kb total, 8 segments, negative-sense ssRNA |
| Segments | PB2, PB1, PA, HA, NP, NA, M, NS |
| Subtypes | H1-H16, N1-N9 (HA/NA combinations) |

Each segment is processed independently and can be merged for full-genome analysis.

## Key Features

### Multi-Platform Support

- **Illumina**: Paired-end and single-end reads
- **Oxford Nanopore**: Native long-read support with GPU acceleration

### Automatic Detection

- **Platform**: Auto-detect Illumina vs Nanopore from read characteristics
- **Subtype**: BLAST-based subtype identification

### Flexible Execution

- **Local**: Conda environment on laptop/workstation
- **HPC**: SLURM + Singularity on compute clusters

### Comprehensive Analysis

- Per-amplicon coverage statistics
- Amplicon dropout detection
- Variant calling with functional annotation
- Phylogenetic tree with background sequences

## System Requirements

### Minimum (Local)

| Resource | Requirement |
|----------|-------------|
| CPU | 4 cores |
| RAM | 16 GB |
| Disk | 50 GB free |
| OS | Linux, macOS |

### Recommended (HPC)

| Resource | Requirement |
|----------|-------------|
| CPU | 8+ cores per job |
| RAM | 32+ GB |
| GPU | NVIDIA (for medaka) |
| Disk | 500+ GB scratch |

## Version History

| Version | Date | Changes |
|---------|------|---------|
| 1.0.0 | 2024 | Initial release |

## Citation

If you use TAG-Seq in your research, please cite:

```
TAG-Seq: A Snakemake pipeline for targeted amplicon sequencing
of avian respiratory viruses.
https://github.com/navduhan/tagseq
```

## License

TAG-Seq is released under the MIT License. See LICENSE file for details.

## Support

- **Issues**: Report bugs on GitHub Issues
- **Questions**: Use GitHub Discussions
- **Email**: naveen.duhan@outlook.com
