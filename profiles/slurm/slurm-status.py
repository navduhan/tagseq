#!/usr/bin/env python3
"""
SLURM job status script for Snakemake.
This script checks the status of submitted SLURM jobs.
"""

import subprocess
import sys


# Job ID passed as argument
jobid = sys.argv[1]

# Query job status using sacct
try:
    result = subprocess.run(
        ["sacct", "-j", jobid, "--format=State", "--noheader", "--parsable2"],
        capture_output=True,
        text=True,
        check=True,
    )

    # Get the status (may have multiple lines for job steps)
    states = result.stdout.strip().split("\n")

    # Filter out empty lines
    states = [s.strip() for s in states if s.strip()]

    if not states:
        # Job not found, might still be pending
        print("running")
        sys.exit(0)

    # Check main job state (first entry)
    state = states[0].split("|")[0] if "|" in states[0] else states[0]

    # Map SLURM states to Snakemake states
    running_states = [
        "PENDING",
        "RUNNING",
        "REQUEUED",
        "RESIZING",
        "SUSPENDED",
        "CONFIGURING",
        "COMPLETING",
    ]
    failed_states = [
        "FAILED",
        "CANCELLED",
        "TIMEOUT",
        "PREEMPTED",
        "NODE_FAIL",
        "OUT_OF_MEMORY",
        "DEADLINE",
    ]
    success_states = ["COMPLETED"]

    if state in success_states:
        print("success")
    elif state in failed_states:
        print("failed")
    elif state in running_states:
        print("running")
    else:
        # Unknown state, assume running
        print("running")

except subprocess.CalledProcessError:
    # sacct failed, try squeue as fallback
    try:
        result = subprocess.run(
            ["squeue", "-j", jobid, "-h", "-o", "%T"], capture_output=True, text=True
        )

        if result.stdout.strip():
            state = result.stdout.strip()
            if state in ["PENDING", "RUNNING", "CONFIGURING"]:
                print("running")
            elif state == "COMPLETED":
                print("success")
            else:
                print("failed")
        else:
            # Job not in queue, check if completed
            # Assume success if no error
            print("success")

    except subprocess.CalledProcessError:
        # Both failed, assume job finished
        print("success")
