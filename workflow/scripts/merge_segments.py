#!/usr/bin/env python3
# type: ignore
"""
Merge influenza segment consensus sequences into a single file.
"""

import sys
from pathlib import Path
from typing import List, Dict


SEGMENT_ORDER = ["PB2", "PB1", "PA", "HA", "NP", "NA", "M", "NS"]


def parse_fasta(fasta_file: str) -> Dict[str, str]:
    """Parse FASTA file."""
    sequences = {}
    current_header = ""
    current_seq = []

    with open(fasta_file) as f:
        for line in f:
            line = line.strip()
            if line.startswith(">"):
                if current_header:
                    sequences[current_header] = "".join(current_seq)
                current_header = line[1:]
                current_seq = []
            else:
                current_seq.append(line)

        if current_header:
            sequences[current_header] = "".join(current_seq)

    return sequences


def merge_segments(
    segment_files: List[str], sample_name: str, output_file: str
) -> None:
    """
    Merge segment consensus files into a single multi-FASTA file.

    Args:
        segment_files: List of segment FASTA files
        sample_name: Sample name for headers
        output_file: Output merged FASTA path
    """
    # Parse all segment files
    all_segments = {}

    for seg_file in segment_files:
        # Extract segment name from filename
        filename = Path(seg_file).stem
        for seg in SEGMENT_ORDER:
            if seg in filename.upper():
                sequences = parse_fasta(seg_file)
                if sequences:
                    # Get first sequence
                    seq = list(sequences.values())[0]
                    all_segments[seg] = seq
                break

    # Write merged output in order
    with open(output_file, "w") as f:
        for seg in SEGMENT_ORDER:
            if seg in all_segments:
                f.write(f">{sample_name}_{seg}\n")
                # Write sequence in 80-char lines
                seq = all_segments[seg]
                for i in range(0, len(seq), 80):
                    f.write(seq[i : i + 80] + "\n")


def main():
    try:
        snakemake_obj = snakemake  # noqa: F821

        segment_files = snakemake_obj.input.segments
        output_file = snakemake_obj.output.fasta
        log_file = snakemake_obj.log[0]

        # Extract sample name from output path
        sample_name = Path(output_file).stem.replace(".influenza.consensus", "")

        merge_segments(segment_files, sample_name, output_file)

        with open(log_file, "w") as f:
            f.write(f"Merged {len(segment_files)} segments for {sample_name}\n")

    except NameError:
        if len(sys.argv) < 3:
            print(
                "Usage: merge_segments.py <output.fasta> <segment1.fasta> [segment2.fasta ...]"
            )
            sys.exit(1)

        output_file = sys.argv[1]
        segment_files = sys.argv[2:]
        sample_name = Path(output_file).stem.replace(".consensus", "")

        merge_segments(segment_files, sample_name, output_file)
        print(f"Merged {len(segment_files)} segments to {output_file}")


if __name__ == "__main__":
    main()
