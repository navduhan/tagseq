#!/usr/bin/env python3
# type: ignore
"""
Export results to summary TSV file for TAG-Seq pipeline.
"""

import sys
import json
from pathlib import Path
from typing import Dict, Any, List


def parse_consensus_stats(json_file: str) -> Dict[str, Any]:
    """Parse consensus stats JSON."""
    try:
        with open(json_file) as f:
            return json.load(f)
    except (FileNotFoundError, json.JSONDecodeError):
        return {}


def parse_variant_stats(stats_file: str) -> Dict[str, Any]:
    """Parse bcftools stats output."""
    stats = {"n_snps": 0, "n_indels": 0, "n_variants": 0}
    try:
        with open(stats_file) as f:
            for line in f:
                if line.startswith("SN") and "number of SNPs:" in line:
                    stats["n_snps"] = int(line.strip().split("\t")[-1])
                elif line.startswith("SN") and "number of indels:" in line:
                    stats["n_indels"] = int(line.strip().split("\t")[-1])
                elif line.startswith("SN") and "number of records:" in line:
                    stats["n_variants"] = int(line.strip().split("\t")[-1])
    except FileNotFoundError:
        pass
    return stats


def export_results(
    samples: List[str],
    consensus_stats_files: List[str],
    variant_stats_files: List[str],
    output_file: str,
) -> None:
    """Export results to TSV file."""

    headers = [
        "sample_id",
        "genome_length",
        "completeness_pct",
        "n_count",
        "n_percentage",
        "gc_content",
        "mean_depth",
        "n_variants",
        "n_snps",
        "n_indels",
    ]

    rows = []

    # Create lookup by sample name
    consensus_by_sample = {}
    for f in consensus_stats_files:
        sample = Path(f).stem.replace(".consensus_stats", "")
        consensus_by_sample[sample] = parse_consensus_stats(f)

    variant_by_sample = {}
    for f in variant_stats_files:
        sample = Path(f).stem.replace(".variant_stats", "")
        variant_by_sample[sample] = parse_variant_stats(f)

    for sample in samples:
        c_stats = consensus_by_sample.get(sample, {})
        v_stats = variant_by_sample.get(sample, {})

        row = [
            sample,
            str(c_stats.get("length", 0)),
            f"{c_stats.get('completeness', 0):.2f}",
            str(c_stats.get("n_count", 0)),
            f"{c_stats.get('n_percentage', 0):.2f}",
            f"{c_stats.get('gc_content', 0):.2f}",
            f"{c_stats.get('mean_depth', 0):.2f}"
            if c_stats.get("mean_depth")
            else "NA",
            str(v_stats.get("n_variants", 0)),
            str(v_stats.get("n_snps", 0)),
            str(v_stats.get("n_indels", 0)),
        ]
        rows.append(row)

    # Write TSV
    with open(output_file, "w") as f:
        f.write("\t".join(headers) + "\n")
        for row in rows:
            f.write("\t".join(row) + "\n")


def main():
    try:
        snakemake_obj = snakemake  # noqa: F821

        consensus_files = snakemake_obj.input.consensus_stats
        variant_files = snakemake_obj.input.get("variant_stats", [])
        output_file = snakemake_obj.output.summary
        log_file = snakemake_obj.log[0]

        # Extract sample names from files
        samples = []
        for f in consensus_files:
            sample = Path(f).stem.replace(".consensus_stats", "")
            samples.append(sample)

        export_results(samples, consensus_files, variant_files, output_file)

        with open(log_file, "w") as f:
            f.write(f"Exported results for {len(samples)} samples\n")

    except NameError:
        if len(sys.argv) < 3:
            print(
                "Usage: export_results.py <output.tsv> <stats1.json> [stats2.json ...]"
            )
            sys.exit(1)

        output_file = sys.argv[1]
        consensus_files = sys.argv[2:]

        samples = [
            Path(f).stem.replace(".consensus_stats", "") for f in consensus_files
        ]

        export_results(samples, consensus_files, [], output_file)
        print(f"Results exported to {output_file}")


if __name__ == "__main__":
    main()
