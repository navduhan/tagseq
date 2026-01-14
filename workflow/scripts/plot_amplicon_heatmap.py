#!/usr/bin/env python3
# type: ignore
"""
Amplicon coverage heatmap plotting script for TAG-Seq pipeline.
Generates a combined heatmap showing amplicon coverage across all samples.
"""

import sys
from pathlib import Path
from typing import Dict, List, Any

# Lazy import
plt = None
np = None
sns = None


def _ensure_plotting():
    global plt, np, sns
    if plt is not None:
        return True
    try:
        import matplotlib

        matplotlib.use("Agg")
        import matplotlib.pyplot as _plt
        import numpy as _np
        import seaborn as _sns

        plt = _plt
        np = _np
        sns = _sns
        return True
    except ImportError:
        return False


def parse_amplicon_stats(stats_file: str) -> Dict[str, Dict[str, float]]:
    """Parse amplicon statistics TSV file."""
    amplicons = {}

    with open(stats_file) as f:
        headers = None
        for line in f:
            if line.startswith("#"):
                continue

            fields = line.strip().split("\t")

            if headers is None:
                headers = fields
                continue

            if len(fields) > 0:
                amp_id = fields[0]
                mean_depth_idx = (
                    headers.index("mean_depth") if "mean_depth" in headers else 6
                )
                if mean_depth_idx < len(fields):
                    try:
                        amplicons[amp_id] = float(fields[mean_depth_idx])
                    except ValueError:
                        amplicons[amp_id] = 0.0

    return amplicons


def plot_heatmap(
    data: Dict[str, Dict[str, float]], output_file: str, min_depth: int = 20
) -> None:
    """
    Plot amplicon coverage heatmap across samples.

    Args:
        data: Dictionary of sample -> amplicon -> depth
        output_file: Path to output PNG file
        min_depth: Minimum depth threshold for coloring
    """
    if not _ensure_plotting():
        print("matplotlib/seaborn not available", file=sys.stderr)
        Path(output_file).touch()
        return

    if not data:
        fig, ax = plt.subplots(figsize=(10, 5))
        ax.text(0.5, 0.5, "No data available", ha="center", va="center")
        plt.savefig(output_file, dpi=150)
        plt.close()
        return

    # Get all unique amplicons
    all_amplicons = set()
    for sample_data in data.values():
        all_amplicons.update(sample_data.keys())

    amplicons = sorted(all_amplicons)
    samples = sorted(data.keys())

    # Build matrix
    matrix = []
    for sample in samples:
        row = []
        for amp in amplicons:
            row.append(data[sample].get(amp, 0))
        matrix.append(row)

    matrix_np = np.array(matrix)

    # Create heatmap
    fig_width = max(12, len(amplicons) * 0.4)
    fig_height = max(6, len(samples) * 0.4)

    fig, ax = plt.subplots(figsize=(fig_width, fig_height))

    # Use log scale for better visualization
    matrix_log = np.log10(matrix_np + 1)

    im = ax.imshow(matrix_log, aspect="auto", cmap="YlOrRd")

    # Add colorbar
    cbar = plt.colorbar(im, ax=ax)
    cbar.set_label("log10(Depth + 1)", fontsize=12)

    # Labels
    ax.set_xticks(range(len(amplicons)))
    ax.set_xticklabels(amplicons, rotation=90, fontsize=8)
    ax.set_yticks(range(len(samples)))
    ax.set_yticklabels(samples, fontsize=10)

    ax.set_xlabel("Amplicon", fontsize=12)
    ax.set_ylabel("Sample", fontsize=12)
    ax.set_title("Amplicon Coverage Heatmap", fontsize=14, fontweight="bold")

    plt.tight_layout()
    plt.savefig(output_file, dpi=150, bbox_inches="tight")
    plt.close()


def main():
    try:
        snakemake_obj = snakemake  # noqa: F821

        stats_files = snakemake_obj.input.stats
        output_file = snakemake_obj.output.heatmap
        log_file = snakemake_obj.log[0]

        # Parse all sample stats
        all_data = {}
        for stats_file in stats_files:
            sample_name = Path(stats_file).stem.replace(".amplicon_stats", "")
            all_data[sample_name] = parse_amplicon_stats(stats_file)

        # Generate heatmap
        plot_heatmap(all_data, output_file)

        with open(log_file, "w") as f:
            f.write(f"Generated heatmap for {len(all_data)} samples\n")

    except NameError:
        if len(sys.argv) < 3:
            print(
                "Usage: plot_amplicon_heatmap.py <output.png> <stats1.tsv> [stats2.tsv ...]"
            )
            sys.exit(1)

        output_file = sys.argv[1]
        stats_files = sys.argv[2:]

        all_data = {}
        for stats_file in stats_files:
            sample_name = Path(stats_file).stem.replace(".amplicon_stats", "")
            all_data[sample_name] = parse_amplicon_stats(stats_file)

        plot_heatmap(all_data, output_file)
        print(f"Heatmap saved to {output_file}")


if __name__ == "__main__":
    main()
