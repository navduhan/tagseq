# Troubleshooting Guide

This guide helps resolve common issues when running the TAG-Seq pipeline.

## Table of Contents

- [Quick Diagnostics](#quick-diagnostics)
- [Installation Issues](#installation-issues)
- [Configuration Issues](#configuration-issues)
- [Runtime Errors](#runtime-errors)
- [HPC-Specific Issues](#hpc-specific-issues)
- [Quality Issues](#quality-issues)
- [Performance Issues](#performance-issues)
- [Getting Help](#getting-help)

---

## Quick Diagnostics

### Check Pipeline Status

```bash
# What went wrong?
snakemake --snakefile workflow/Snakefile -n 2>&1 | head -50

# Check recent logs
ls -lt results/logs/*/*.log | head -10
tail -50 results/logs/*/*.log 2>/dev/null | head -100

# Check Snakemake logs
tail -100 .snakemake/log/*.snakemake.log
```

### Common Quick Fixes

```bash
# Unlock directory after crash
./run_local.sh --unlock

# Clear incomplete outputs
snakemake --snakefile workflow/Snakefile --cleanup-metadata

# Force rerun
./run_local.sh -- --forceall
```

---

## Installation Issues

### Issue: Conda Environment Creation Fails

**Symptoms:**
```
ResolvePackageNotFound: ...
UnsatisfiableError: ...
```

**Solutions:**

1. **Update conda/mamba**
   ```bash
   conda update conda
   # or
   mamba update mamba
   ```

2. **Use mamba instead of conda**
   ```bash
   # Install mamba
   conda install -n base -c conda-forge mamba
   
   # Create environment with mamba
   mamba env create -f environment.yaml
   ```

3. **Create environment with flexible versions**
   ```bash
   # Edit environment.yaml to remove strict version pins
   # Change: tool=1.2.3 to: tool>=1.2
   ```

4. **Check channel priority**
   ```bash
   conda config --show channel_priority
   # Should be 'flexible' or 'strict'
   conda config --set channel_priority flexible
   ```

### Issue: Singularity Build Fails

**Symptoms:**
```
FATAL: ...
ERROR: ...
```

**Solutions:**

1. **Use fakeroot**
   ```bash
   singularity build --fakeroot tagseq.sif Singularity.def
   ```

2. **Build remotely**
   ```bash
   singularity build --remote tagseq.sif Singularity.def
   ```

3. **Build on different system**
   ```bash
   # Build on a machine with sudo
   sudo singularity build tagseq.sif Singularity.def
   # Transfer to cluster
   scp tagseq.sif cluster:/data/containers/
   ```

4. **Check disk space**
   ```bash
   df -h /tmp
   export SINGULARITY_TMPDIR=/scratch/$USER/tmp
   mkdir -p $SINGULARITY_TMPDIR
   ```

### Issue: Tools Not Found

**Symptoms:**
```
Command 'fastp' not found
```

**Solutions:**

1. **Activate environment**
   ```bash
   conda activate tagseq
   ```

2. **Verify installation**
   ```bash
   conda list | grep fastp
   ```

3. **Reinstall tool**
   ```bash
   mamba install -n tagseq fastp
   ```

---

## Configuration Issues

### Issue: Sample Sheet Errors

**Symptoms:**
```
KeyError: 'sample_id'
ValueError: could not convert string to float
```

**Solutions:**

1. **Check tab separation**
   ```bash
   # Visualize tabs
   cat -A config/samples.tsv
   # Tabs should appear as ^I
   ```

2. **Fix whitespace**
   ```bash
   # Convert spaces to tabs
   sed -i 's/  */\t/g' config/samples.tsv
   ```

3. **Validate format**
   ```bash
   python3 -c "
   import pandas as pd
   df = pd.read_csv('config/samples.tsv', sep='\t')
   print(df.columns.tolist())
   print(df.head())
   "
   ```

4. **Check for special characters**
   ```bash
   # Sample IDs should be alphanumeric
   cut -f1 config/samples.tsv | grep -v '^[A-Za-z0-9_]*$'
   ```

### Issue: YAML Parse Errors

**Symptoms:**
```
yaml.scanner.ScannerError: ...
```

**Solutions:**

1. **Check indentation**
   ```bash
   # Use spaces, not tabs
   cat -A config/config.yaml | grep -E '^\t'
   ```

2. **Validate YAML**
   ```bash
   python3 -c "import yaml; yaml.safe_load(open('config/config.yaml'))"
   ```

3. **Check quotes**
   ```yaml
   # Wrong
   path: /path/with spaces/file
   
   # Correct
   path: "/path/with spaces/file"
   ```

### Issue: Reference Files Not Found

**Symptoms:**
```
FileNotFoundError: resources/references/ampv/ampv_a.fasta
```

**Solutions:**

1. **Check paths in config**
   ```bash
   grep -r "resources/references" config/config.yaml
   ls -la resources/references/
   ```

2. **Use absolute paths**
   ```yaml
   references:
     ampv:
       a: "/full/path/to/ampv_a.fasta"
   ```

3. **Create directory structure**
   ```bash
   mkdir -p resources/references/ampv
   mkdir -p resources/references/influenza/segments
   ```

---

## Runtime Errors

### Issue: Directory Locked

**Symptoms:**
```
LockException: Error: Directory cannot be locked.
```

**Solutions:**

```bash
# Unlock
./run_local.sh --unlock
# or
snakemake --snakefile workflow/Snakefile --unlock
```

### Issue: Missing Input Files

**Symptoms:**
```
MissingInputException: Missing input files for rule ...
```

**Solutions:**

1. **Verify input files exist**
   ```bash
   tail -n +2 config/samples.tsv | while read -r line; do
     r1=$(echo "$line" | cut -f2)
     ls -la "$r1" 2>&1
   done
   ```

2. **Check file permissions**
   ```bash
   ls -la data/*.fastq.gz
   chmod +r data/*.fastq.gz
   ```

3. **Check symbolic links**
   ```bash
   file data/*.fastq.gz
   ```

### Issue: Rule Failed

**Symptoms:**
```
Error in rule fastp_paired:
    jobid: 1
    output: results/trimmed/Sample1_R1.trimmed.fastq.gz
```

**Solutions:**

1. **Check rule log**
   ```bash
   cat results/logs/fastp/Sample1.log
   ```

2. **Check stderr**
   ```bash
   cat .snakemake/log/*.snakemake.log | grep -A 20 "Error"
   ```

3. **Run rule manually**
   ```bash
   # Get the command
   snakemake --snakefile workflow/Snakefile -n --printshellcmds \
       results/trimmed/Sample1_R1.trimmed.fastq.gz
   
   # Run manually to see full error
   fastp -i input.fq.gz -o output.fq.gz ...
   ```

### Issue: Out of Memory

**Symptoms:**
```
MemoryError
Killed
slurmstepd: error: Exceeded memory limit
```

**Solutions:**

1. **Increase memory (local)**
   - Close other applications
   - Reduce parallel jobs: `./run_local.sh -j 2`

2. **Increase memory (HPC)**
   ```yaml
   # In profiles/slurm/config.yaml
   set-resources:
     rule_name:
       mem_mb: 32000  # Increase from 16000
   ```

3. **Process in batches**
   ```bash
   # Run subset of samples
   head -5 config/samples.tsv > config/batch1.tsv
   ./run_local.sh -c config/config.yaml
   ```

### Issue: Disk Full

**Symptoms:**
```
OSError: [Errno 28] No space left on device
```

**Solutions:**

1. **Check disk usage**
   ```bash
   df -h .
   du -sh results/*
   ```

2. **Clean intermediate files**
   ```bash
   rm -rf results/trimmed/  # If consensus complete
   rm -rf .snakemake/conda/  # Rebuild if needed
   ```

3. **Use scratch (HPC)**
   ```bash
   # Run on scratch, copy results
   cd /scratch/$USER/tagseq
   ./run_hpc.sh
   cp -r results/ /data/projects/
   ```

---

## HPC-Specific Issues

### Issue: SLURM Jobs Failing

**Symptoms:**
```
slurmstepd: error: ...
Job exceeded time limit
```

**Solutions:**

1. **Check job output**
   ```bash
   cat slurm-*.out
   sacct -j JOBID --format=JobID,State,ExitCode,MaxRSS,Elapsed
   ```

2. **Increase time limit**
   ```yaml
   # In profiles/slurm/config.yaml
   set-resources:
     iqtree:
       runtime: 1440  # 24 hours instead of 8
   ```

3. **Check partition limits**
   ```bash
   sinfo -p partition_name
   ```

### Issue: Singularity Bind Errors

**Symptoms:**
```
FATAL: container creation failed: mount error
WARNING: skipping mount, path not found
```

**Solutions:**

1. **Check bind paths exist**
   ```bash
   ls -la /data
   ls -la /scratch
   ```

2. **Update bind paths**
   ```yaml
   # In config/hpc.yaml
   singularity:
     bind_paths:
       - "/actual/path:/actual/path"
   ```

3. **Test manually**
   ```bash
   singularity exec --bind /data:/data tagseq.sif ls /data
   ```

### Issue: GPU Not Detected

**Symptoms:**
```
No GPU detected
CUDA out of memory
```

**Solutions:**

1. **Check GPU node**
   ```bash
   # On GPU node
   nvidia-smi
   ```

2. **Request GPU correctly**
   ```bash
   srun -p gpu --gres=gpu:1 --pty bash
   ```

3. **Test with Singularity**
   ```bash
   singularity exec --nv tagseq.sif nvidia-smi
   ```

4. **Check medaka model**
   ```yaml
   # Match model to your flowcell
   variants:
     nanopore:
       model: "r941_min_hac_g507"  # Check this matches your data
   ```

### Issue: Module Not Found

**Symptoms:**
```
module: command not found
Lmod has detected error
```

**Solutions:**

1. **Source module init**
   ```bash
   source /etc/profile.d/modules.sh
   # or
   source /usr/share/Modules/init/bash
   ```

2. **Check module name**
   ```bash
   module avail singularity
   module spider singularity
   ```

3. **Update hpc.yaml**
   ```yaml
   modules:
     - "singularitypro/3.11"  # Use exact name from module avail
   ```

---

## Quality Issues

### Issue: Low Mapping Rate

**Symptoms:**
- < 80% reads mapped
- Many unmapped reads in BAM

**Solutions:**

1. **Check reference matches samples**
   ```bash
   # Quick BLAST check
   head -1000 data/Sample1_R1.fastq | seqtk seq -a | \
       blastn -db resources/blast_db/ampv_subtypes.fasta -outfmt 6
   ```

2. **Check for contamination**
   ```bash
   # Run FastQC to check for unexpected sequences
   fastqc data/Sample1_R1.fastq.gz
   ```

3. **Verify subtype detection**
   ```bash
   cat results/subtype/Sample1_subtype.txt
   ```

### Issue: Low Coverage

**Symptoms:**
- Many N's in consensus
- Amplicon dropouts

**Solutions:**

1. **Check amplicon coverage**
   ```bash
   cat results/coverage/Sample1_amplicon_coverage.tsv
   ```

2. **Review coverage plot**
   ```bash
   open results/coverage/Sample1_coverage.png
   ```

3. **Consider reasons:**
   - Low input DNA/RNA
   - PCR failure for specific amplicons
   - Primer mismatch to sample strain

### Issue: No Variants Called

**Symptoms:**
- Empty VCF files
- Only reference alleles

**Solutions:**

1. **Check coverage at variant sites**
   ```bash
   samtools depth -r NC_039229.1:1234-1234 results/aligned/Sample1.sorted.bam
   ```

2. **Lower thresholds**
   ```yaml
   variants:
     illumina:
       min_depth: 5      # Lower from 10
       min_qual: 10      # Lower from 20
       min_allele_freq: 0.1  # Lower from 0.25
   ```

3. **Check for consensus differences**
   ```bash
   # Compare to reference
   minimap2 -a ref.fa results/consensus/Sample1.fasta | \
       samtools view -F 4
   ```

---

## Performance Issues

### Issue: Pipeline Running Slowly

**Solutions:**

1. **Increase parallelism**
   ```bash
   ./run_local.sh -j 16  # Use more cores
   ```

2. **Check I/O bottleneck**
   ```bash
   iostat -x 1 5  # Check disk I/O
   ```

3. **Use local storage**
   ```bash
   # Copy data to SSD
   cp -r data/ /local/scratch/
   ```

4. **Profile slow rules**
   ```bash
   snakemake --snakefile workflow/Snakefile --profile profiles/slurm \
       --benchmark-extended
   ```

### Issue: High Memory Usage

**Solutions:**

1. **Reduce parallelism**
   ```bash
   ./run_local.sh -j 2
   ```

2. **Run heavy rules sequentially**
   ```bash
   # In config
   resources:
     threads:
       assembly: 1  # Reduce parallel assembly jobs
   ```

---

## Getting Help

### Information to Collect

When reporting issues, include:

1. **Error message**
   ```bash
   ./run_local.sh 2>&1 | tail -100
   ```

2. **Log files**
   ```bash
   cat results/logs/*/*.log
   cat .snakemake/log/*.snakemake.log
   ```

3. **Configuration**
   ```bash
   cat config/config.yaml
   head config/samples.tsv
   ```

4. **Environment**
   ```bash
   conda list
   snakemake --version
   uname -a
   ```

### Reporting Bugs

1. **GitHub Issues**: https://github.com/your-repo/tagseq/issues

2. **Include:**
   - Steps to reproduce
   - Error messages
   - Sample sheet (anonymized)
   - Config file
   - Snakemake version

### Community Resources

- [Snakemake Documentation](https://snakemake.readthedocs.io/)
- [Bioconda](https://bioconda.github.io/)
- [Singularity Documentation](https://sylabs.io/docs/)

---

## Next Steps

- [Development Guide](development.md) - Customize the pipeline
