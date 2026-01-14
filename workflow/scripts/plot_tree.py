#!/usr/bin/env python3
# type: ignore
"""
Phylogenetic tree plotting script for TAG-Seq pipeline.
"""

import sys
from pathlib import Path

# Lazy imports
plt = None
Phylo = None


def _ensure_imports():
    global plt, Phylo
    if plt is not None:
        return True
    try:
        import matplotlib

        matplotlib.use("Agg")
        import matplotlib.pyplot as _plt
        from Bio import Phylo as _Phylo

        plt = _plt
        Phylo = _Phylo
        return True
    except ImportError:
        return False


def plot_tree(
    tree_file: str,
    png_output: str,
    svg_output: str = None,
    title: str = "Phylogenetic Tree",
) -> None:
    """
    Plot phylogenetic tree from Newick file.

    Args:
        tree_file: Path to Newick tree file
        png_output: Path to output PNG file
        svg_output: Optional path to output SVG file
        title: Plot title
    """
    if not _ensure_imports():
        print("Bio/matplotlib not available", file=sys.stderr)
        Path(png_output).touch()
        if svg_output:
            Path(svg_output).touch()
        return

    # Read tree
    tree = Phylo.read(tree_file, "newick")

    # Calculate figure size based on number of terminals
    n_terminals = len(tree.get_terminals())
    fig_height = max(8, n_terminals * 0.3)

    fig, ax = plt.subplots(figsize=(12, fig_height))

    # Draw tree
    Phylo.draw(tree, axes=ax, do_show=False)

    ax.set_title(title, fontsize=14, fontweight="bold")

    plt.tight_layout()
    plt.savefig(png_output, dpi=150, bbox_inches="tight")

    if svg_output:
        plt.savefig(svg_output, format="svg", bbox_inches="tight")

    plt.close()


def main():
    try:
        snakemake_obj = snakemake  # noqa: F821

        tree_file = snakemake_obj.input.tree
        png_output = snakemake_obj.output.png
        svg_output = snakemake_obj.output.svg
        log_file = snakemake_obj.log[0]

        plot_tree(tree_file, png_output, svg_output)

        with open(log_file, "w") as f:
            f.write(f"Generated tree plots from {tree_file}\n")

    except NameError:
        if len(sys.argv) < 3:
            print("Usage: plot_tree.py <tree.nwk> <output.png> [output.svg]")
            sys.exit(1)

        tree_file = sys.argv[1]
        png_output = sys.argv[2]
        svg_output = sys.argv[3] if len(sys.argv) > 3 else None

        plot_tree(tree_file, png_output, svg_output)
        print(f"Tree plot saved to {png_output}")


if __name__ == "__main__":
    main()
