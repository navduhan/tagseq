#!/usr/bin/env python3
"""
Coverage plotting script for TAG-Seq pipeline.
Generates coverage depth plots and amplicon coverage visualizations.

Note: This script requires matplotlib and numpy, which are installed
via the report.yaml conda environment.
"""
# type: ignore

import sys
from pathlib import Path
from typing import Dict, List, Any, Tuple, Optional

# These will be imported lazily
plt = None
np = None


def _ensure_matplotlib() -> bool:
    """Import matplotlib and numpy, return True if successful."""
    global plt, np
    if plt is not None:
        return True
    try:
        import matplotlib

        matplotlib.use("Agg")  # Non-interactive backend
        import matplotlib.pyplot as _plt
        import numpy as _np

        plt = _plt
        np = _np
        return True
    except ImportError:
        return False


def parse_depth_file(depth_file: str) -> Tuple[List[int], List[int], str]:
    """
    Parse samtools depth output.

    Returns:
        Tuple of (positions, depths, chromosome name)
    """
    positions: List[int] = []
    depths: List[int] = []
    chrom = ""

    with open(depth_file) as f:
        for line in f:
            fields = line.strip().split("\t")
            if len(fields) >= 3:
                if not chrom:
                    chrom = fields[0]
                positions.append(int(fields[1]))
                depths.append(int(fields[2]))

    return positions, depths, chrom


def parse_amplicon_stats(stats_file: str) -> List[Dict[str, Any]]:
    """Parse amplicon statistics TSV file."""
    amplicons: List[Dict[str, Any]] = []

    with open(stats_file) as f:
        headers = None
        for line in f:
            if line.startswith("#"):
                continue

            fields = line.strip().split("\t")

            if headers is None:
                headers = fields
                continue

            amp: Dict[str, Any] = {}
            for i, h in enumerate(headers):
                if i < len(fields):
                    val = fields[i]
                    # Try to convert to number
                    try:
                        if "." in val:
                            amp[h] = float(val)
                        else:
                            amp[h] = int(val)
                    except ValueError:
                        amp[h] = val

            amplicons.append(amp)

    return amplicons


def plot_coverage(
    positions: List[int],
    depths: List[int],
    output_file: str,
    sample_name: str = "",
    min_depth: int = 10,
    amplicons: Optional[List[Dict[str, Any]]] = None,
) -> None:
    """
    Plot coverage depth across genome.

    Args:
        positions: List of genomic positions
        depths: List of depth values
        output_file: Path to output PNG file
        sample_name: Sample name for title
        min_depth: Minimum depth threshold line
        amplicons: Optional amplicon stats for overlay
    """
    if not _ensure_matplotlib():
        print("matplotlib not available, skipping plot generation", file=sys.stderr)
        Path(output_file).touch()
        return

    fig, ax = plt.subplots(figsize=(14, 5))

    # Plot coverage
    ax.fill_between(positions, depths, alpha=0.6, color="steelblue", label="Coverage")
    ax.plot(positions, depths, color="steelblue", linewidth=0.5)

    # Add minimum depth threshold line
    ax.axhline(
        y=min_depth,
        color="red",
        linestyle="--",
        linewidth=1,
        label=f"Min depth ({min_depth}x)",
    )

    # Add amplicon boundaries if provided
    if amplicons:
        for i, amp in enumerate(amplicons):
            start = amp.get("start", 0)
            end = amp.get("end", 0)
            # Alternate colors for visibility
            color = "lightgreen" if i % 2 == 0 else "lightyellow"
            ax.axvspan(start, end, alpha=0.2, color=color)

    # Formatting
    ax.set_xlabel("Genome Position (bp)", fontsize=12)
    ax.set_ylabel("Read Depth", fontsize=12)
    ax.set_title(
        f"Coverage Depth - {sample_name}" if sample_name else "Coverage Depth",
        fontsize=14,
        fontweight="bold",
    )

    # Log scale for y-axis if max depth is high
    max_depth = max(depths) if depths else 1
    if max_depth > 1000:
        ax.set_yscale("log")
        ax.set_ylabel("Read Depth (log scale)", fontsize=12)

    ax.set_xlim(min(positions) if positions else 0, max(positions) if positions else 1)
    ax.set_ylim(0, None)

    ax.legend(loc="upper right")
    ax.grid(True, alpha=0.3)

    plt.tight_layout()
    plt.savefig(output_file, dpi=150, bbox_inches="tight")
    plt.close()


def plot_amplicon_coverage(
    amplicons: List[Dict[str, Any]],
    output_file: str,
    sample_name: str = "",
    min_depth: int = 20,
) -> None:
    """
    Plot per-amplicon coverage as bar chart.

    Args:
        amplicons: List of amplicon stats dictionaries
        output_file: Path to output PNG file
        sample_name: Sample name for title
        min_depth: Minimum depth threshold
    """
    if not _ensure_matplotlib():
        print("matplotlib not available, skipping plot generation", file=sys.stderr)
        Path(output_file).touch()
        return

    if not amplicons:
        # Create empty plot
        fig, ax = plt.subplots(figsize=(10, 5))
        ax.text(0.5, 0.5, "No amplicon data available", ha="center", va="center")
        plt.savefig(output_file, dpi=150)
        plt.close()
        return

    fig, ax = plt.subplots(figsize=(max(10, len(amplicons) * 0.5), 6))

    # Extract data
    amp_ids = [a.get("amplicon_id", f"Amp{i}") for i, a in enumerate(amplicons)]
    mean_depths = [a.get("mean_depth", 0) for a in amplicons]

    # Color bars based on depth
    colors = ["red" if d < min_depth else "steelblue" for d in mean_depths]

    # Create bar plot
    x = np.arange(len(amp_ids))
    ax.bar(x, mean_depths, color=colors, edgecolor="black", linewidth=0.5)

    # Add threshold line
    ax.axhline(
        y=min_depth,
        color="red",
        linestyle="--",
        linewidth=2,
        label=f"Min depth ({min_depth}x)",
    )

    # Formatting
    ax.set_xlabel("Amplicon", fontsize=12)
    ax.set_ylabel("Mean Depth", fontsize=12)
    ax.set_title(
        f"Amplicon Coverage - {sample_name}" if sample_name else "Amplicon Coverage",
        fontsize=14,
        fontweight="bold",
    )

    ax.set_xticks(x)
    ax.set_xticklabels(amp_ids, rotation=45, ha="right", fontsize=8)

    ax.legend(loc="upper right")
    ax.grid(True, alpha=0.3, axis="y")

    plt.tight_layout()
    plt.savefig(output_file, dpi=150, bbox_inches="tight")
    plt.close()


def main() -> None:
    try:
        snakemake_obj = snakemake  # noqa: F821

        depth_file = snakemake_obj.input.depth
        amplicon_stats_file = snakemake_obj.input.amplicon_stats

        coverage_output = snakemake_obj.output.coverage_plot
        amplicon_output = snakemake_obj.output.amplicon_plot
        log_file = snakemake_obj.log[0]

        sample_name = Path(depth_file).stem.replace(".depth", "")

        # Parse data
        positions, depths, chrom = parse_depth_file(depth_file)
        amplicons = parse_amplicon_stats(amplicon_stats_file)

        # Generate plots
        plot_coverage(
            positions,
            depths,
            coverage_output,
            sample_name,
            min_depth=10,
            amplicons=amplicons,
        )
        plot_amplicon_coverage(amplicons, amplicon_output, sample_name, min_depth=20)

        with open(log_file, "w") as f:
            f.write(f"Generated coverage plots for {sample_name}\n")
            f.write(f"Positions: {len(positions)}\n")
            f.write(f"Amplicons: {len(amplicons)}\n")

    except NameError:
        if len(sys.argv) < 4:
            print(
                "Usage: plot_coverage.py <depth.tsv> <amplicon_stats.tsv> <output_prefix>"
            )
            sys.exit(1)

        depth_file = sys.argv[1]
        stats_file = sys.argv[2]
        output_prefix = sys.argv[3]

        positions, depths, chrom = parse_depth_file(depth_file)
        amplicons = parse_amplicon_stats(stats_file)

        plot_coverage(positions, depths, f"{output_prefix}_coverage.png")
        plot_amplicon_coverage(amplicons, f"{output_prefix}_amplicons.png")

        print(f"Plots saved to {output_prefix}_*.png")


if __name__ == "__main__":
    main()
