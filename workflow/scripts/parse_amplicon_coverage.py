#!/usr/bin/env python3
"""
Amplicon coverage analysis script for TAG-Seq pipeline.
Calculates per-amplicon coverage statistics from depth file and primer BED.
"""

import sys
import json
from pathlib import Path
from typing import Dict, List, Tuple, Any


def parse_primer_bed(bed_file: str) -> List[Dict[str, Any]]:
    """
    Parse primer BED file and extract amplicon regions.

    BED format expected:
    chrom  start  end  name  pool  strand

    Primer names should follow pattern: PREFIX_AMPLICON_LEFT/RIGHT
    """
    primers = []

    with open(bed_file) as f:
        for line in f:
            if line.startswith("#") or not line.strip():
                continue

            fields = line.strip().split("\t")
            if len(fields) < 4:
                continue

            primers.append(
                {
                    "chrom": fields[0],
                    "start": int(fields[1]),
                    "end": int(fields[2]),
                    "name": fields[3],
                    "pool": fields[4] if len(fields) > 4 else "1",
                    "strand": fields[5] if len(fields) > 5 else "+",
                }
            )

    return primers


def identify_amplicons(primers: List[Dict[str, Any]]) -> List[Dict[str, Any]]:
    """
    Identify amplicon regions from paired primers.

    Matches LEFT and RIGHT primers to define amplicon boundaries.
    """
    amplicons = []
    left_primers = {}
    right_primers = {}

    for p in primers:
        name = p["name"]

        # Extract amplicon ID from primer name
        # Expected patterns: PREFIX_1_LEFT, PREFIX_1_RIGHT, etc.
        if "_LEFT" in name.upper():
            amp_id = name.upper().replace("_LEFT", "")
            left_primers[amp_id] = p
        elif "_RIGHT" in name.upper():
            amp_id = name.upper().replace("_RIGHT", "")
            right_primers[amp_id] = p

    # Match left and right primers
    for amp_id in left_primers:
        if amp_id in right_primers:
            left = left_primers[amp_id]
            right = right_primers[amp_id]

            amplicons.append(
                {
                    "id": amp_id,
                    "chrom": left["chrom"],
                    "start": left["start"],
                    "end": right["end"],
                    "left_primer": left["name"],
                    "right_primer": right["name"],
                    "pool": left.get("pool", "1"),
                }
            )

    # Sort by start position
    amplicons.sort(key=lambda x: x["start"])

    return amplicons


def parse_depth_file(depth_file: str) -> Dict[str, Dict[int, int]]:
    """
    Parse samtools depth output.

    Format: chrom  position  depth

    Returns:
        Dictionary of chrom -> position -> depth
    """
    depths = {}

    with open(depth_file) as f:
        for line in f:
            fields = line.strip().split("\t")
            if len(fields) >= 3:
                chrom = fields[0]
                pos = int(fields[1])
                depth = int(fields[2])

                if chrom not in depths:
                    depths[chrom] = {}
                depths[chrom][pos] = depth

    return depths


def calculate_amplicon_stats(
    amplicons: List[Dict[str, Any]],
    depths: Dict[str, Dict[int, int]],
    min_depth_threshold: int = 20,
) -> Tuple[List[Dict[str, Any]], List[str]]:
    """
    Calculate coverage statistics for each amplicon.

    Args:
        amplicons: List of amplicon dictionaries
        depths: Depth dictionary from parse_depth_file
        min_depth_threshold: Minimum depth to consider position covered

    Returns:
        Tuple of (amplicon stats list, dropout amplicon IDs)
    """
    stats = []
    dropouts = []

    for amp in amplicons:
        chrom = amp["chrom"]
        start = amp["start"]
        end = amp["end"]

        # Get depths for this region
        region_depths = []
        chrom_depths = depths.get(chrom, {})

        for pos in range(start, end + 1):
            depth = chrom_depths.get(pos, 0)
            region_depths.append(depth)

        if not region_depths:
            mean_depth = 0
            median_depth = 0
            min_depth = 0
            max_depth = 0
            pct_covered = 0
        else:
            mean_depth = sum(region_depths) / len(region_depths)
            sorted_depths = sorted(region_depths)
            median_depth = sorted_depths[len(sorted_depths) // 2]
            min_depth = min(region_depths)
            max_depth = max(region_depths)
            pct_covered = (
                sum(1 for d in region_depths if d >= min_depth_threshold)
                / len(region_depths)
                * 100
            )

        amp_stats = {
            "amplicon_id": amp["id"],
            "chrom": chrom,
            "start": start,
            "end": end,
            "length": end - start + 1,
            "pool": amp["pool"],
            "mean_depth": round(mean_depth, 2),
            "median_depth": median_depth,
            "min_depth": min_depth,
            "max_depth": max_depth,
            "pct_covered": round(pct_covered, 2),
        }

        stats.append(amp_stats)

        # Check for dropout
        if mean_depth < min_depth_threshold:
            dropouts.append(amp["id"])

    return stats, dropouts


def write_stats_tsv(stats: List[Dict[str, Any]], output_file: str):
    """Write amplicon statistics to TSV file."""
    headers = [
        "amplicon_id",
        "chrom",
        "start",
        "end",
        "length",
        "pool",
        "mean_depth",
        "median_depth",
        "min_depth",
        "max_depth",
        "pct_covered",
    ]

    with open(output_file, "w") as f:
        f.write("\t".join(headers) + "\n")
        for s in stats:
            row = [str(s.get(h, "")) for h in headers]
            f.write("\t".join(row) + "\n")


def write_dropout_file(dropouts: List[str], output_file: str, min_depth: int):
    """Write dropout amplicons to file."""
    with open(output_file, "w") as f:
        f.write(f"# Amplicons with mean depth < {min_depth}x\n")
        for amp_id in dropouts:
            f.write(f"{amp_id}\n")


def main():
    try:
        snakemake_obj = snakemake  # type: ignore  # noqa: F821

        bam_file = snakemake_obj.input.bam
        primer_bed = snakemake_obj.input.primers
        depth_file = snakemake_obj.input.depth

        stats_output = snakemake_obj.output.stats
        dropout_output = snakemake_obj.output.dropout
        log_file = snakemake_obj.log[0]

        min_depth = snakemake_obj.params.min_depth

        # Parse inputs
        primers = parse_primer_bed(primer_bed)
        amplicons = identify_amplicons(primers)
        depths = parse_depth_file(depth_file)

        # Calculate stats
        stats, dropouts = calculate_amplicon_stats(amplicons, depths, min_depth)

        # Write outputs
        write_stats_tsv(stats, stats_output)
        write_dropout_file(dropouts, dropout_output, min_depth)

        # Log summary
        with open(log_file, "w") as f:
            f.write(f"Total amplicons: {len(amplicons)}\n")
            f.write(f"Dropout amplicons: {len(dropouts)}\n")
            if stats:
                mean_coverage = sum(s["mean_depth"] for s in stats) / len(stats)
                f.write(f"Mean amplicon depth: {mean_coverage:.2f}x\n")

    except NameError:
        # Command-line mode
        if len(sys.argv) < 4:
            print(
                "Usage: parse_amplicon_coverage.py <depth.tsv> <primers.bed> <output_prefix>"
            )
            sys.exit(1)

        depth_file = sys.argv[1]
        primer_bed = sys.argv[2]
        output_prefix = sys.argv[3]
        min_depth = int(sys.argv[4]) if len(sys.argv) > 4 else 20

        primers = parse_primer_bed(primer_bed)
        amplicons = identify_amplicons(primers)
        depths = parse_depth_file(depth_file)

        stats, dropouts = calculate_amplicon_stats(amplicons, depths, min_depth)

        write_stats_tsv(stats, f"{output_prefix}.amplicon_stats.tsv")
        write_dropout_file(dropouts, f"{output_prefix}.dropout.txt", min_depth)

        print(f"Analyzed {len(amplicons)} amplicons, {len(dropouts)} dropouts")


if __name__ == "__main__":
    main()
