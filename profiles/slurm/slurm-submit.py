#!/usr/bin/env python3
"""
SLURM job submission script for Snakemake.
This script is called by Snakemake to submit jobs to SLURM.
"""

import os
import sys
import subprocess
from snakemake.utils import read_job_properties


# Read job properties from Snakemake
jobscript = sys.argv[1]
job_properties = read_job_properties(jobscript)

# Extract job information
rule = job_properties.get("rule", "unknown")
jobid = job_properties.get("jobid", "0")
wildcards = job_properties.get("wildcards", {})
threads = job_properties.get("threads", 1)
resources = job_properties.get("resources", {})

# Build job name
if wildcards:
    wc_str = "_".join(f"{k}={v}" for k, v in wildcards.items())
    job_name = f"tagseq.{rule}.{wc_str}"
else:
    job_name = f"tagseq.{rule}.{jobid}"

# Truncate job name if too long
if len(job_name) > 50:
    job_name = job_name[:47] + "..."

# Get resources with defaults
partition = resources.get(
    "slurm_partition", os.environ.get("SLURM_PARTITION", "normal")
)
mem_mb = resources.get("mem_mb", 4000)
runtime = resources.get("runtime", 60)  # minutes
cpus = resources.get("cpus_per_task", threads)
extra = resources.get("slurm_extra", "")

# Get email for notifications
email = os.environ.get("SLURM_EMAIL", "")

# Build sbatch command
sbatch_cmd = [
    "sbatch",
    f"--job-name={job_name}",
    f"--partition={partition}",
    f"--cpus-per-task={cpus}",
    f"--mem={mem_mb}M",
    f"--time={runtime}",
    f"--output=logs/slurm/%x_%j.out",
    f"--error=logs/slurm/%x_%j.err",
    "--parsable",
]

# Add email notifications if configured
if email:
    sbatch_cmd.extend(
        [
            f"--mail-user={email}",
            "--mail-type=FAIL,TIME_LIMIT",
        ]
    )

# Add extra SLURM options
if extra:
    # Remove quotes if present
    extra = extra.strip("'\"")
    sbatch_cmd.extend(extra.split())

# Add the job script
sbatch_cmd.append(jobscript)

# Ensure log directory exists
os.makedirs("logs/slurm", exist_ok=True)

# Submit the job
try:
    result = subprocess.run(sbatch_cmd, capture_output=True, text=True, check=True)
    # Print job ID (required by Snakemake)
    job_id = result.stdout.strip().split(";")[0]
    print(job_id)
except subprocess.CalledProcessError as e:
    print(f"Error submitting job: {e.stderr}", file=sys.stderr)
    sys.exit(1)
