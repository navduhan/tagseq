#!/usr/bin/env python3
"""
Platform detection script for TAG-Seq pipeline.
Automatically detects whether reads are from Illumina or Nanopore sequencing.
"""

import gzip
import sys
import json
from pathlib import Path
from typing import Dict, Any


def detect_platform(fastq_path: str, n_reads: int = 1000) -> Dict[str, Any]:
    """
    Detect sequencing platform based on read characteristics.

    Args:
        fastq_path: Path to FASTQ file (can be gzipped)
        n_reads: Number of reads to sample for detection

    Returns:
        Dictionary with detection results
    """
    read_lengths = []
    quality_scores = []

    # Determine if gzipped
    opener = gzip.open if fastq_path.endswith(".gz") else open
    mode = "rt" if fastq_path.endswith(".gz") else "r"

    try:
        with opener(fastq_path, mode) as f:
            line_count = 0
            for line in f:
                line_count += 1

                # Sequence line (every 4th line starting from 2)
                if line_count % 4 == 2:
                    read_lengths.append(len(line.strip()))

                # Quality line (every 4th line starting from 4)
                elif line_count % 4 == 0:
                    qual_line = line.strip()
                    # Calculate mean quality (Phred+33 encoding)
                    if qual_line:
                        mean_qual = sum(ord(str(c)) - 33 for c in qual_line) / len(
                            qual_line
                        )
                        quality_scores.append(mean_qual)

                # Stop after n_reads
                if line_count >= n_reads * 4:
                    break

    except Exception as e:
        return {"platform": "unknown", "confidence": 0.0, "error": str(e)}

    if not read_lengths:
        return {"platform": "unknown", "confidence": 0.0, "error": "No reads found"}

    # Calculate statistics
    mean_length = sum(read_lengths) / len(read_lengths)
    min_length = min(read_lengths)
    max_length = max(read_lengths)
    length_std = (
        sum((x - mean_length) ** 2 for x in read_lengths) / len(read_lengths)
    ) ** 0.5
    length_cv = length_std / mean_length if mean_length > 0 else 0

    mean_quality = sum(quality_scores) / len(quality_scores) if quality_scores else 0

    # Detection logic
    # Illumina: Fixed read lengths (low CV), higher quality, shorter reads (50-300bp typical)
    # Nanopore: Variable read lengths (high CV), lower quality, longer reads possible

    platform = "illumina"
    confidence = 0.5
    reasons = []

    # Length variability check
    if length_cv > 0.3:  # High variability suggests Nanopore
        platform = "nanopore"
        confidence += 0.2
        reasons.append(f"High length variability (CV={length_cv:.2f})")
    else:
        reasons.append(f"Low length variability (CV={length_cv:.2f})")
        confidence += 0.1

    # Mean read length check
    if mean_length > 500:
        if platform == "nanopore":
            confidence += 0.2
        else:
            platform = "nanopore"
            confidence = 0.7
        reasons.append(f"Long mean read length ({mean_length:.0f}bp)")
    elif mean_length < 350:
        if platform == "illumina":
            confidence += 0.1
        reasons.append(f"Short mean read length ({mean_length:.0f}bp)")

    # Quality score check (Illumina typically >30, Nanopore typically 10-15)
    if mean_quality < 20:
        if platform == "nanopore":
            confidence += 0.1
        else:
            platform = "nanopore"
            confidence = 0.6
        reasons.append(f"Lower quality scores (mean={mean_quality:.1f})")
    elif mean_quality > 30:
        if platform == "illumina":
            confidence += 0.1
        reasons.append(f"High quality scores (mean={mean_quality:.1f})")

    # Cap confidence at 0.95
    confidence = min(confidence, 0.95)

    return {
        "platform": platform,
        "confidence": round(confidence, 2),
        "mean_read_length": round(mean_length, 1),
        "min_read_length": min_length,
        "max_read_length": max_length,
        "length_cv": round(length_cv, 3),
        "mean_quality": round(mean_quality, 1),
        "n_reads_sampled": len(read_lengths),
        "reasons": reasons,
    }


def main():
    # Check if running in Snakemake context
    try:
        snakemake_obj = snakemake  # type: ignore  # noqa: F821
        fastq_path = snakemake_obj.input.r1
        output_file = snakemake_obj.output[0]
        log_file = snakemake_obj.log[0]

        result = detect_platform(fastq_path)

        # Write platform to output file
        with open(output_file, "w") as f:
            f.write(result["platform"])

        # Write full results to log
        with open(log_file, "w") as f:
            json.dump(result, f, indent=2)

    except NameError:
        # Command-line mode
        if len(sys.argv) < 2:
            print("Usage: detect_platform.py <fastq_file> [output_file]")
            sys.exit(1)

        fastq_path = sys.argv[1]
        result = detect_platform(fastq_path)

        print(json.dumps(result, indent=2))

        if len(sys.argv) >= 3:
            with open(sys.argv[2], "w") as f:
                f.write(result["platform"])


if __name__ == "__main__":
    main()
