#!/usr/bin/env python3
# type: ignore
"""
Generate run summary report for TAG-Seq pipeline.
"""

import sys
import json
import base64
from pathlib import Path
from typing import Dict, Any, List


def encode_image_base64(image_path: str) -> str:
    """Encode image as base64 for embedding in HTML."""
    try:
        with open(image_path, "rb") as f:
            return base64.b64encode(f.read()).decode("utf-8")
    except (FileNotFoundError, IOError):
        return ""


def parse_consensus_stats(json_file: str) -> Dict[str, Any]:
    """Parse consensus stats JSON."""
    try:
        with open(json_file) as f:
            return json.load(f)
    except (FileNotFoundError, json.JSONDecodeError):
        return {}


HTML_TEMPLATE = """
<!DOCTYPE html>
<html>
<head>
    <title>TAG-Seq Run Summary</title>
    <style>
        body {{ font-family: 'Segoe UI', Arial, sans-serif; margin: 0; padding: 20px; background: #f0f2f5; }}
        .container {{ max-width: 1400px; margin: 0 auto; }}
        .card {{ background: white; border-radius: 8px; padding: 20px; margin-bottom: 20px; box-shadow: 0 2px 4px rgba(0,0,0,0.1); }}
        h1 {{ color: #1a365d; }}
        h2 {{ color: #2d3748; margin: 0 0 15px 0; font-size: 18px; border-bottom: 2px solid #4299e1; padding-bottom: 8px; }}
        .header {{ background: linear-gradient(135deg, #1e3a5f 0%, #2c5282 100%); color: white; padding: 40px; border-radius: 8px; margin-bottom: 20px; text-align: center; }}
        .header h1 {{ color: white; font-size: 32px; margin: 0; }}
        .header p {{ margin: 10px 0 0 0; opacity: 0.9; font-size: 18px; }}
        .stats-grid {{ display: grid; grid-template-columns: repeat(4, 1fr); gap: 15px; margin-bottom: 20px; }}
        .stat-card {{ background: #f7fafc; border-radius: 6px; padding: 20px; text-align: center; border-top: 4px solid #4299e1; }}
        .stat-value {{ font-size: 36px; font-weight: bold; color: #2b6cb0; }}
        .stat-label {{ font-size: 14px; color: #718096; margin-top: 5px; }}
        table {{ width: 100%; border-collapse: collapse; font-size: 14px; }}
        th, td {{ padding: 12px 15px; text-align: left; border-bottom: 1px solid #e2e8f0; }}
        th {{ background: #4299e1; color: white; font-weight: 600; position: sticky; top: 0; }}
        tr:hover {{ background: #f7fafc; }}
        .plot-container {{ text-align: center; margin: 20px 0; }}
        .plot-container img {{ max-width: 100%; height: auto; border-radius: 4px; border: 1px solid #e2e8f0; }}
        .badge {{ display: inline-block; padding: 4px 10px; border-radius: 12px; font-size: 12px; font-weight: 600; }}
        .badge-success {{ background: #c6f6d5; color: #22543d; }}
        .badge-warning {{ background: #fefcbf; color: #744210; }}
        .badge-danger {{ background: #fed7d7; color: #742a2a; }}
        .two-col {{ display: grid; grid-template-columns: 1fr 1fr; gap: 20px; }}
        @media (max-width: 768px) {{
            .stats-grid {{ grid-template-columns: repeat(2, 1fr); }}
            .two-col {{ grid-template-columns: 1fr; }}
        }}
    </style>
</head>
<body>
    <div class="container">
        <div class="header">
            <h1>TAG-Seq Run Summary</h1>
            <p>Targeted Amplicon Genome Sequencing Pipeline</p>
        </div>
        
        <div class="stats-grid">
            <div class="stat-card">
                <div class="stat-value">{n_samples}</div>
                <div class="stat-label">Total Samples</div>
            </div>
            <div class="stat-card">
                <div class="stat-value">{n_complete}</div>
                <div class="stat-label">Complete Genomes (>90%)</div>
            </div>
            <div class="stat-card">
                <div class="stat-value">{mean_completeness:.1f}%</div>
                <div class="stat-label">Mean Completeness</div>
            </div>
            <div class="stat-card">
                <div class="stat-value">{n_variants}</div>
                <div class="stat-label">Total Variants</div>
            </div>
        </div>
        
        <div class="card">
            <h2>Sample Summary</h2>
            <table>
                <tr>
                    <th>Sample</th>
                    <th>Virus</th>
                    <th>Platform</th>
                    <th>Genome Length</th>
                    <th>Completeness</th>
                    <th>N Content</th>
                    <th>Report</th>
                </tr>
                {sample_rows}
            </table>
        </div>
        
        <div class="two-col">
            <div class="card">
                <h2>Amplicon Coverage Heatmap</h2>
                <div class="plot-container">
                    {heatmap_img}
                </div>
            </div>
            <div class="card">
                <h2>Phylogenetic Tree</h2>
                <div class="plot-container">
                    {tree_img}
                </div>
            </div>
        </div>
        
        <div class="card" style="text-align: center; color: #718096;">
            <p>Generated by TAG-Seq Pipeline</p>
        </div>
    </div>
</body>
</html>
"""


def generate_run_summary(
    samples: List[str],
    sample_stats: Dict[str, Dict[str, Any]],
    heatmap_path: str,
    tree_path: str,
    output_file: str,
    config: Dict[str, Any],
) -> None:
    """Generate run summary HTML report."""

    # Calculate summary statistics
    n_samples = len(samples)
    completeness_values = [s.get("completeness", 0) for s in sample_stats.values()]
    mean_completeness = (
        sum(completeness_values) / len(completeness_values)
        if completeness_values
        else 0
    )
    n_complete = sum(1 for c in completeness_values if c >= 90)
    n_variants = 0  # Would need variant counts

    # Generate sample rows
    sample_rows = ""
    for sample in samples:
        stats = sample_stats.get(sample, {})
        completeness = stats.get("completeness", 0)

        # Determine badge class
        if completeness >= 90:
            badge_class = "badge-success"
        elif completeness >= 70:
            badge_class = "badge-warning"
        else:
            badge_class = "badge-danger"

        sample_rows += f"""
        <tr>
            <td><strong>{sample}</strong></td>
            <td>{stats.get("virus", "Unknown")}</td>
            <td>{stats.get("platform", "Unknown")}</td>
            <td>{stats.get("length", 0):,} bp</td>
            <td><span class="badge {badge_class}">{completeness:.1f}%</span></td>
            <td>{stats.get("n_percentage", 0):.1f}%</td>
            <td><a href="{sample}_report.html">View</a></td>
        </tr>
        """

    # Embed images
    if Path(heatmap_path).exists():
        img_data = encode_image_base64(heatmap_path)
        heatmap_img = (
            f'<img src="data:image/png;base64,{img_data}" alt="Amplicon Heatmap">'
        )
    else:
        heatmap_img = "<p>Heatmap not available</p>"

    if tree_path and Path(tree_path).exists():
        img_data = encode_image_base64(tree_path)
        tree_img = (
            f'<img src="data:image/png;base64,{img_data}" alt="Phylogenetic Tree">'
        )
    else:
        tree_img = "<p>Phylogenetic tree not available</p>"

    # Generate HTML
    html = HTML_TEMPLATE.format(
        n_samples=n_samples,
        n_complete=n_complete,
        mean_completeness=mean_completeness,
        n_variants=n_variants,
        sample_rows=sample_rows,
        heatmap_img=heatmap_img,
        tree_img=tree_img,
    )

    with open(output_file, "w") as f:
        f.write(html)


def main():
    try:
        snakemake_obj = snakemake  # noqa: F821

        samples = snakemake_obj.params.samples
        config = snakemake_obj.params.config

        # Parse consensus stats for each sample
        sample_stats = {}
        # This would need to be implemented based on available inputs

        heatmap_path = snakemake_obj.input.heatmap
        tree_path = snakemake_obj.input.tree[0] if snakemake_obj.input.tree else ""

        generate_run_summary(
            samples=samples,
            sample_stats=sample_stats,
            heatmap_path=heatmap_path,
            tree_path=tree_path,
            output_file=snakemake_obj.output.html,
            config=config,
        )

        with open(snakemake_obj.log[0], "w") as f:
            f.write(f"Generated run summary for {len(samples)} samples\n")

    except NameError:
        print("This script is designed to run within Snakemake")
        sys.exit(1)


if __name__ == "__main__":
    main()
