#!/usr/bin/env python3
"""
Subtype detection script for TAG-Seq pipeline.
Uses BLAST to identify virus subtypes from sequencing reads.
"""

import subprocess
import json
import sys
from pathlib import Path
from collections import Counter
from typing import Dict, Any, Optional


def run_blast(
    query_fasta: str, db_prefix: str, output_file: str, num_threads: int = 4
) -> bool:
    """
    Run BLASTN against subtype database.

    Args:
        query_fasta: Path to query FASTA file
        db_prefix: Path prefix to BLAST database
        output_file: Path to output TSV file
        num_threads: Number of threads to use

    Returns:
        True if successful, False otherwise
    """
    cmd = [
        "blastn",
        "-query",
        query_fasta,
        "-db",
        db_prefix,
        "-out",
        output_file,
        "-outfmt",
        "6 qseqid sseqid pident length mismatch gapopen qstart qend sstart send evalue bitscore",
        "-max_target_seqs",
        "1",
        "-num_threads",
        str(num_threads),
        "-evalue",
        "1e-10",
    ]

    try:
        subprocess.run(cmd, check=True, capture_output=True, text=True)
        return True
    except subprocess.CalledProcessError as e:
        print(f"BLAST error: {e.stderr}", file=sys.stderr)
        return False


def parse_blast_results(blast_file: str) -> Dict[str, int]:
    """
    Parse BLAST output and count hits per subject.

    Args:
        blast_file: Path to BLAST output TSV

    Returns:
        Dictionary of subject ID to hit count
    """
    hits = Counter()

    try:
        with open(blast_file) as f:
            for line in f:
                if line.strip():
                    fields = line.strip().split("\t")
                    if len(fields) >= 2:
                        subject_id = fields[1]
                        # Extract subtype from subject ID
                        # Expected format: ampv_a, ampv_b, H5N1, H7N9, etc.
                        hits[subject_id] += 1
    except FileNotFoundError:
        pass

    return dict(hits)


def determine_subtype(hits: Dict[str, int], virus: str) -> Dict[str, Any]:
    """
    Determine the most likely subtype from BLAST hits.

    Args:
        hits: Dictionary of subject ID to hit count
        virus: Virus type (ampv or influenza)

    Returns:
        Dictionary with subtype detection results
    """
    if not hits:
        return {
            "subtype": "unknown",
            "confidence": 0.0,
            "total_hits": 0,
            "hit_distribution": {},
        }

    total_hits = sum(hits.values())

    # Sort by hit count
    sorted_hits = sorted(hits.items(), key=lambda x: x[1], reverse=True)
    top_hit = sorted_hits[0]

    # Calculate confidence based on proportion of top hit
    confidence = top_hit[1] / total_hits if total_hits > 0 else 0

    # Extract subtype from subject ID
    subtype = top_hit[0]

    # Normalize subtype name
    if virus == "ampv":
        subtype_lower = subtype.lower()
        if "a" in subtype_lower and "b" not in subtype_lower:
            subtype = "A"
        elif "b" in subtype_lower:
            subtype = "B"
        else:
            subtype = subtype.upper()

    elif virus == "influenza":
        # For influenza, expect format like H5N1, H7N9, etc.
        # Just use as-is but uppercase
        subtype = subtype.upper()

    return {
        "subtype": subtype,
        "confidence": round(confidence, 3),
        "total_hits": total_hits,
        "top_hit": top_hit[0],
        "top_hit_count": top_hit[1],
        "hit_distribution": hits,
    }


def main():
    # Check if running in Snakemake context
    try:
        snakemake_obj = snakemake  # type: ignore  # noqa: F821

        reads_fasta = snakemake_obj.input.reads
        db_prefix = snakemake_obj.params.db_prefix
        virus = snakemake_obj.params.virus
        num_threads = snakemake_obj.threads

        blast_output = snakemake_obj.output.blast
        subtype_output = snakemake_obj.output.subtype
        json_output = snakemake_obj.output.json
        log_file = snakemake_obj.log[0]

        # Run BLAST
        success = run_blast(reads_fasta, db_prefix, blast_output, num_threads)

        if success:
            # Parse results
            hits = parse_blast_results(blast_output)
            result = determine_subtype(hits, virus)
        else:
            result = {"subtype": "unknown", "confidence": 0.0, "error": "BLAST failed"}

        # Write subtype to output file
        with open(subtype_output, "w") as f:
            f.write(result["subtype"])

        # Write full results to JSON
        with open(json_output, "w") as f:
            json.dump(result, f, indent=2)

        # Write to log
        with open(log_file, "w") as f:
            f.write(f"Detected subtype: {result['subtype']}\n")
            f.write(f"Confidence: {result.get('confidence', 0)}\n")
            f.write(f"Total hits: {result.get('total_hits', 0)}\n")

    except NameError:
        # Command-line mode
        if len(sys.argv) < 4:
            print(
                "Usage: detect_subtype.py <query.fasta> <blast_db> <virus_type> [output_prefix]"
            )
            sys.exit(1)

        query_fasta = sys.argv[1]
        db_prefix = sys.argv[2]
        virus = sys.argv[3]
        output_prefix = sys.argv[4] if len(sys.argv) > 4 else "subtype_result"

        blast_output = f"{output_prefix}_blast.tsv"

        # Run BLAST
        success = run_blast(query_fasta, db_prefix, blast_output)

        if success:
            hits = parse_blast_results(blast_output)
            result = determine_subtype(hits, virus)
        else:
            result = {"subtype": "unknown", "error": "BLAST failed"}

        print(json.dumps(result, indent=2))

        # Write subtype
        with open(f"{output_prefix}.txt", "w") as f:
            f.write(result["subtype"])


if __name__ == "__main__":
    main()
