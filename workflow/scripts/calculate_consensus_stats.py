#!/usr/bin/env python3
# type: ignore
"""
Consensus sequence statistics calculation script for TAG-Seq pipeline.
"""

import sys
import json
from pathlib import Path
from typing import Dict, Any


def parse_fasta(fasta_file: str) -> Dict[str, str]:
    """Parse FASTA file and return dict of header -> sequence."""
    sequences = {}
    current_header = ""
    current_seq = []

    with open(fasta_file) as f:
        for line in f:
            line = line.strip()
            if line.startswith(">"):
                if current_header:
                    sequences[current_header] = "".join(current_seq)
                current_header = line[1:].split()[0]
                current_seq = []
            else:
                current_seq.append(line.upper())

        if current_header:
            sequences[current_header] = "".join(current_seq)

    return sequences


def calculate_stats(
    sequence: str, depths: Dict[int, int] = None, min_depth: int = 10
) -> Dict[str, Any]:
    """
    Calculate consensus sequence statistics.

    Args:
        sequence: Consensus sequence string
        depths: Optional dict of position -> depth
        min_depth: Minimum depth threshold

    Returns:
        Dictionary of statistics
    """
    length = len(sequence)

    if length == 0:
        return {
            "length": 0,
            "n_count": 0,
            "n_percentage": 0,
            "gc_content": 0,
            "completeness": 0,
            "covered_bases": 0,
        }

    # Count Ns (ambiguous bases)
    n_count = sequence.count("N")
    n_percentage = (n_count / length) * 100 if length > 0 else 0

    # Calculate GC content (excluding Ns)
    non_n_length = length - n_count
    if non_n_length > 0:
        gc_count = sequence.count("G") + sequence.count("C")
        gc_content = (gc_count / non_n_length) * 100
    else:
        gc_content = 0

    # Completeness (percentage of non-N bases)
    completeness = ((length - n_count) / length) * 100 if length > 0 else 0

    # Coverage stats if depth data available
    covered_bases = 0
    mean_depth = 0
    if depths:
        covered_bases = sum(1 for d in depths.values() if d >= min_depth)
        mean_depth = sum(depths.values()) / len(depths) if depths else 0

    return {
        "length": length,
        "n_count": n_count,
        "n_percentage": round(n_percentage, 2),
        "gc_content": round(gc_content, 2),
        "completeness": round(completeness, 2),
        "covered_bases": covered_bases,
        "mean_depth": round(mean_depth, 2) if depths else None,
        "a_count": sequence.count("A"),
        "t_count": sequence.count("T"),
        "g_count": sequence.count("G"),
        "c_count": sequence.count("C"),
    }


def parse_depth_file(depth_file: str) -> Dict[int, int]:
    """Parse samtools depth output."""
    depths = {}
    with open(depth_file) as f:
        for line in f:
            fields = line.strip().split("\t")
            if len(fields) >= 3:
                pos = int(fields[1])
                depth = int(fields[2])
                depths[pos] = depth
    return depths


def main():
    try:
        snakemake_obj = snakemake  # noqa: F821

        fasta_file = snakemake_obj.input.fasta
        depth_file = snakemake_obj.input.depth
        output_file = snakemake_obj.output.stats
        log_file = snakemake_obj.log[0]

        # Parse inputs
        sequences = parse_fasta(fasta_file)
        depths = parse_depth_file(depth_file)

        # Calculate stats for first/only sequence
        if sequences:
            seq_name = list(sequences.keys())[0]
            sequence = sequences[seq_name]
            stats = calculate_stats(sequence, depths)
            stats["sequence_name"] = seq_name
        else:
            stats = {"error": "No sequences found"}

        # Write output
        with open(output_file, "w") as f:
            json.dump(stats, f, indent=2)

        with open(log_file, "w") as f:
            f.write(f"Calculated stats for {fasta_file}\n")
            f.write(f"Length: {stats.get('length', 0)}\n")
            f.write(f"Completeness: {stats.get('completeness', 0)}%\n")

    except NameError:
        if len(sys.argv) < 3:
            print(
                "Usage: calculate_consensus_stats.py <consensus.fasta> <depth.tsv> [output.json]"
            )
            sys.exit(1)

        fasta_file = sys.argv[1]
        depth_file = sys.argv[2]
        output_file = sys.argv[3] if len(sys.argv) > 3 else "consensus_stats.json"

        sequences = parse_fasta(fasta_file)
        depths = parse_depth_file(depth_file)

        if sequences:
            seq_name = list(sequences.keys())[0]
            stats = calculate_stats(sequences[seq_name], depths)
            stats["sequence_name"] = seq_name
        else:
            stats = {"error": "No sequences found"}

        print(json.dumps(stats, indent=2))

        with open(output_file, "w") as f:
            json.dump(stats, f, indent=2)


if __name__ == "__main__":
    main()
