# Development Guide

This guide is for developers who want to modify, extend, or contribute to the TAG-Seq pipeline.

## Table of Contents

- [Project Structure](#project-structure)
- [Development Setup](#development-setup)
- [Adding New Rules](#adding-new-rules)
- [Adding New Scripts](#adding-new-scripts)
- [Adding New Viruses](#adding-new-viruses)
- [Testing](#testing)
- [Code Style](#code-style)
- [Contributing](#contributing)

---

## Project Structure

```
tagseq/
├── workflow/
│   ├── Snakefile              # Main workflow entry point
│   ├── rules/                 # Snakemake rule files
│   │   ├── common.smk         # Helper functions, wildcards
│   │   ├── platform_detect.smk
│   │   ├── subtype_detect.smk
│   │   ├── qc.smk
│   │   ├── assembly_reference.smk
│   │   ├── primer_mapping.smk
│   │   ├── consensus.smk
│   │   ├── variants.smk
│   │   ├── annotation.smk
│   │   ├── phylogeny.smk
│   │   └── reporting.smk
│   ├── scripts/               # Python helper scripts
│   │   ├── detect_platform.py
│   │   ├── detect_subtype.py
│   │   ├── parse_amplicon_coverage.py
│   │   ├── plot_coverage.py
│   │   ├── plot_amplicon_heatmap.py
│   │   ├── calculate_consensus_stats.py
│   │   ├── merge_segments.py
│   │   ├── plot_tree.py
│   │   ├── generate_qc_report.py
│   │   ├── generate_report.py
│   │   ├── generate_run_summary.py
│   │   └── export_results.py
│   └── envs/                  # Per-tool conda environments (reference)
├── config/
│   ├── config.yaml            # Main configuration
│   ├── samples.tsv            # Sample sheet
│   └── hpc.yaml               # HPC settings
├── schemas/
│   ├── config.schema.yaml     # Config validation
│   └── samples.schema.yaml    # Sample sheet validation
├── profiles/
│   └── slurm/                 # SLURM profile
│       ├── config.yaml
│       ├── slurm-submit.py
│       └── slurm-status.py
├── resources/
│   ├── primers/               # Primer BED files
│   ├── references/            # Reference genomes (user-provided)
│   ├── blast_db/              # Subtype detection databases
│   └── background_sequences/  # Phylogeny background
├── containers/
│   ├── Dockerfile
│   └── Singularity.def
├── docs/                      # Documentation
├── tests/                     # Test suite (if implemented)
├── environment.yaml           # Combined conda environment
├── run_local.sh               # Local execution script
├── run_hpc.sh                 # HPC execution script
└── README.md
```

---

## Development Setup

### 1. Clone and Install

```bash
# Clone repository
git clone https://github.com/your-repo/tagseq.git
cd tagseq

# Create development environment
mamba env create -f environment.yaml
conda activate tagseq

# Install development tools
pip install snakemake-lint pre-commit ruff
```

### 2. Pre-commit Hooks (Optional)

```bash
# Install pre-commit
pre-commit install

# Create .pre-commit-config.yaml
cat << 'EOF' > .pre-commit-config.yaml
repos:
  - repo: https://github.com/astral-sh/ruff-pre-commit
    rev: v0.1.0
    hooks:
      - id: ruff
        args: [--fix]
      - id: ruff-format
  - repo: https://github.com/snakemake/snakefmt
    rev: v0.8.0
    hooks:
      - id: snakefmt
EOF
```

### 3. Verify Setup

```bash
# Check Snakemake
snakemake --version

# Lint rules
snakemake --lint

# Dry run
snakemake --snakefile workflow/Snakefile -n
```

---

## Adding New Rules

### Rule File Structure

Create a new file in `workflow/rules/`:

```python
# workflow/rules/my_analysis.smk
"""
My Analysis Rules

This module contains rules for custom analysis.
"""


rule my_analysis_step1:
    """Brief description of what this rule does."""
    input:
        bam="results/aligned/{sample}.sorted.bam",
        bai="results/aligned/{sample}.sorted.bam.bai",
    output:
        result="results/my_analysis/{sample}_result.txt",
    params:
        min_qual=config.get("my_analysis", {}).get("min_qual", 20),
    log:
        "results/logs/my_analysis/{sample}.log",
    threads: 4
    resources:
        mem_mb=8000,
        runtime=60,
    conda:
        "../envs/my_analysis.yaml"
    shell:
        """
        my_tool \
            --input {input.bam} \
            --output {output.result} \
            --min-qual {params.min_qual} \
            --threads {threads} \
            2>&1 | tee {log}
        """


rule my_analysis_aggregate:
    """Aggregate results across all samples."""
    input:
        expand(
            "results/my_analysis/{sample}_result.txt",
            sample=SAMPLES
        ),
    output:
        summary="results/my_analysis/summary.tsv",
    log:
        "results/logs/my_analysis/aggregate.log",
    script:
        "../scripts/aggregate_my_analysis.py"
```

### Include in Snakefile

Edit `workflow/Snakefile`:

```python
# Add include statement
include: "rules/my_analysis.smk"

# Add to rule all if needed
rule all:
    input:
        # ... existing inputs ...
        "results/my_analysis/summary.tsv",  # Add new output
```

### Best Practices for Rules

1. **Use descriptive names**: `bwa_mem2_paired` not `align1`

2. **Always include log files**:
   ```python
   log:
       "results/logs/rule_name/{sample}.log"
   ```

3. **Redirect stderr**:
   ```python
   shell:
       "command 2>&1 | tee {log}"
   ```

4. **Use params for config values**:
   ```python
   params:
       threshold=config.get("section", {}).get("param", default_value),
   ```

5. **Specify resources**:
   ```python
   threads: 4
   resources:
       mem_mb=8000,
       runtime=60,  # minutes
   ```

6. **Use temporary files**:
   ```python
   output:
       temp("results/tmp/{sample}.intermediate.txt"),
   ```

---

## Adding New Scripts

### Script Template

```python
#!/usr/bin/env python3
"""
Script description.

This script does X and Y.

Usage:
    As Snakemake script:
        script: "../scripts/my_script.py"
    
    Standalone:
        python my_script.py --input file.txt --output result.txt
"""

import argparse
import logging
import sys
from pathlib import Path

# Optional: for type hints
from typing import List, Optional

# Configure logging
logging.basicConfig(
    level=logging.INFO,
    format="%(asctime)s - %(levelname)s - %(message)s"
)
logger = logging.getLogger(__name__)


def process_data(input_file: Path, output_file: Path, threshold: float = 0.5) -> None:
    """
    Process input data and write results.
    
    Args:
        input_file: Path to input file
        output_file: Path to output file
        threshold: Minimum threshold value
    """
    logger.info(f"Processing {input_file}")
    
    # Your processing logic here
    with open(input_file) as f:
        data = f.read()
    
    # Process data...
    result = data.upper()  # Example
    
    # Write output
    output_file.parent.mkdir(parents=True, exist_ok=True)
    with open(output_file, "w") as f:
        f.write(result)
    
    logger.info(f"Wrote results to {output_file}")


def main():
    """Main entry point for command-line usage."""
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--input", "-i", required=True, help="Input file")
    parser.add_argument("--output", "-o", required=True, help="Output file")
    parser.add_argument("--threshold", "-t", type=float, default=0.5, help="Threshold")
    args = parser.parse_args()
    
    process_data(
        input_file=Path(args.input),
        output_file=Path(args.output),
        threshold=args.threshold,
    )


if __name__ == "__main__":
    # Check if running under Snakemake
    try:
        snakemake  # noqa: F821
    except NameError:
        # Running standalone
        main()
    else:
        # Running under Snakemake
        process_data(
            input_file=Path(snakemake.input[0]),  # noqa: F821
            output_file=Path(snakemake.output[0]),  # noqa: F821
            threshold=snakemake.params.get("threshold", 0.5),  # noqa: F821
        )
```

### Using Scripts in Rules

```python
rule process_data:
    input:
        "results/input/{sample}.txt",
    output:
        "results/output/{sample}.processed.txt",
    params:
        threshold=0.5,
    log:
        "results/logs/process/{sample}.log",
    script:
        "../scripts/my_script.py"
```

### Script Guidelines

1. **Support both Snakemake and CLI**: Check for `snakemake` object
2. **Use logging**: Not print statements
3. **Handle errors gracefully**: Clear error messages
4. **Type hints**: For better maintainability
5. **Docstrings**: For all functions

---

## Adding New Viruses

### 1. Add Reference Files

```
resources/references/new_virus/
├── new_virus.fasta
└── new_virus.gff
```

### 2. Add Primer Files

```
resources/primers/new_virus_primers.bed
```

### 3. Update Configuration Schema

Edit `schemas/config.schema.yaml`:

```yaml
properties:
  virus:
    type: string
    enum:
      - ampv
      - influenza
      - new_virus  # Add new option
```

### 4. Update config.yaml

```yaml
references:
  new_virus:
    reference: "resources/references/new_virus/new_virus.fasta"

annotations:
  new_virus:
    gff: "resources/references/new_virus/new_virus.gff"

primers:
  primer_files:
    new_virus: "resources/primers/new_virus_primers.bed"
```

### 5. Update common.smk

Add helper functions for the new virus:

```python
def get_reference(wildcards):
    """Get reference file based on virus type."""
    virus = config["virus"]
    if virus == "new_virus":
        return config["references"]["new_virus"]["reference"]
    # ... existing logic
```

### 6. Update Subtype Detection (Optional)

If the virus has subtypes:

```python
# In detect_subtype.py
VIRUS_SUBTYPES = {
    "ampv": ["A", "B", "C", "D"],
    "influenza": [...],
    "new_virus": ["type1", "type2"],
}
```

---

## Testing

### Manual Testing

```bash
# Dry run
snakemake --snakefile workflow/Snakefile -n

# Run specific rule
snakemake --snakefile workflow/Snakefile \
    results/qc/Sample1_fastqc.html \
    --cores 1

# Run with test data
./run_local.sh -c config/test_config.yaml -j 2
```

### Creating Test Data

```bash
# Create test directory
mkdir -p tests/data

# Subsample FASTQ
seqtk sample -s42 real_data.fastq.gz 1000 | gzip > tests/data/test_R1.fastq.gz

# Create test sample sheet
cat << EOF > tests/samples.tsv
sample_id	r1	r2	platform	virus
test001	tests/data/test_R1.fastq.gz	tests/data/test_R2.fastq.gz	illumina	ampv
EOF
```

### Automated Tests (Future)

```python
# tests/test_rules.py
import pytest
import subprocess


def test_dry_run():
    """Test that dry run completes without errors."""
    result = subprocess.run(
        ["snakemake", "--snakefile", "workflow/Snakefile", "-n"],
        capture_output=True,
        text=True,
    )
    assert result.returncode == 0


def test_config_validation():
    """Test config file validation."""
    import yaml
    with open("config/config.yaml") as f:
        config = yaml.safe_load(f)
    assert "virus" in config
    assert "samples" in config
```

---

## Code Style

### Python

Use [Ruff](https://github.com/astral-sh/ruff) for linting and formatting:

```bash
# Check
ruff check workflow/scripts/

# Fix automatically
ruff check --fix workflow/scripts/

# Format
ruff format workflow/scripts/
```

Configuration in `pyproject.toml`:

```toml
[tool.ruff]
line-length = 100
target-version = "py39"

[tool.ruff.lint]
select = ["E", "F", "I", "W"]
ignore = ["E501"]  # Line too long (handled by formatter)
```

### Snakemake

Use [snakefmt](https://github.com/snakemake/snakefmt):

```bash
# Check
snakefmt --check workflow/

# Format
snakefmt workflow/
```

### Shell Commands

- Use long options: `--output` not `-o`
- Quote variables: `"${variable}"`
- Use `set -euo pipefail` in scripts

---

## Contributing

### Workflow

1. **Fork** the repository
2. **Create branch**: `git checkout -b feature/my-feature`
3. **Make changes**
4. **Test**: `./run_local.sh -n`
5. **Lint**: `ruff check workflow/scripts/`
6. **Commit**: `git commit -m "Add feature X"`
7. **Push**: `git push origin feature/my-feature`
8. **Pull Request**: Open PR on GitHub

### Commit Messages

Follow conventional commits:

```
feat: Add support for new virus type
fix: Correct primer trimming for long reads
docs: Update installation guide
refactor: Simplify coverage calculation
test: Add tests for subtype detection
```

### Pull Request Checklist

- [ ] Dry run succeeds: `snakemake -n`
- [ ] Lint passes: `ruff check`
- [ ] Documentation updated
- [ ] CHANGELOG updated
- [ ] Tests pass (if applicable)

---

## Debugging Tips

### Snakemake Debug Mode

```bash
# Verbose output
snakemake --snakefile workflow/Snakefile -n -p --verbose

# Debug specific rule
snakemake --snakefile workflow/Snakefile \
    results/output/Sample1.txt \
    --debug
```

### Python Script Debugging

```python
# Add to script
import pdb; pdb.set_trace()

# Or use logging
import logging
logging.basicConfig(level=logging.DEBUG)
```

### Check Rule Inputs/Outputs

```bash
# List all rules
snakemake --snakefile workflow/Snakefile --list

# Show rule details
snakemake --snakefile workflow/Snakefile --list-input-changes
snakemake --snakefile workflow/Snakefile --list-params-changes
```

---

## Resources

- [Snakemake Documentation](https://snakemake.readthedocs.io/)
- [Snakemake Best Practices](https://snakemake.readthedocs.io/en/stable/snakefiles/best_practices.html)
- [Bioconda Guidelines](https://bioconda.github.io/contributor/guidelines.html)
- [Python Packaging](https://packaging.python.org/)
