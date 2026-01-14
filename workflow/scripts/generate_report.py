#!/usr/bin/env python3
# type: ignore
"""
Generate comprehensive per-sample report for TAG-Seq pipeline.
"""

import sys
import json
import base64
from pathlib import Path
from typing import Dict, Any, List


def read_file_content(filepath: str) -> str:
    """Read file content, return empty string if file doesn't exist."""
    try:
        with open(filepath) as f:
            return f.read()
    except (FileNotFoundError, IOError):
        return ""


def encode_image_base64(image_path: str) -> str:
    """Encode image as base64 for embedding in HTML."""
    try:
        with open(image_path, "rb") as f:
            return base64.b64encode(f.read()).decode("utf-8")
    except (FileNotFoundError, IOError):
        return ""


def parse_flagstat(flagstat_file: str) -> Dict[str, Any]:
    """Parse samtools flagstat output."""
    stats = {}
    with open(flagstat_file) as f:
        for line in f:
            if "total" in line and "in total" in line:
                stats["total_reads"] = int(line.split()[0])
            elif "mapped" in line and "mapped (" in line:
                parts = line.split()
                stats["mapped_reads"] = int(parts[0])
                # Extract percentage
                for p in parts:
                    if "%" in p:
                        stats["mapped_pct"] = float(p.strip("()%"))
                        break
    return stats


def parse_consensus_stats(json_file: str) -> Dict[str, Any]:
    """Parse consensus stats JSON."""
    try:
        with open(json_file) as f:
            return json.load(f)
    except (FileNotFoundError, json.JSONDecodeError):
        return {}


def parse_variant_tsv(tsv_file: str) -> List[Dict[str, str]]:
    """Parse variant summary TSV."""
    variants = []
    try:
        with open(tsv_file) as f:
            headers = None
            for line in f:
                fields = line.strip().split("\t")
                if headers is None:
                    headers = fields
                    continue
                if len(fields) >= len(headers):
                    variants.append(dict(zip(headers, fields)))
    except FileNotFoundError:
        pass
    return variants


HTML_TEMPLATE = """
<!DOCTYPE html>
<html>
<head>
    <title>Sample Report - {sample}</title>
    <style>
        body {{ font-family: 'Segoe UI', Arial, sans-serif; margin: 0; padding: 20px; background: #f0f2f5; }}
        .container {{ max-width: 1200px; margin: 0 auto; }}
        .card {{ background: white; border-radius: 8px; padding: 20px; margin-bottom: 20px; box-shadow: 0 2px 4px rgba(0,0,0,0.1); }}
        h1 {{ color: #1a365d; margin: 0 0 10px 0; }}
        h2 {{ color: #2d3748; margin: 0 0 15px 0; font-size: 18px; border-bottom: 2px solid #4299e1; padding-bottom: 8px; }}
        .header {{ background: linear-gradient(135deg, #1e3a5f 0%, #2c5282 100%); color: white; padding: 30px; border-radius: 8px; margin-bottom: 20px; }}
        .header h1 {{ color: white; font-size: 28px; }}
        .header p {{ margin: 5px 0; opacity: 0.9; }}
        .grid {{ display: grid; grid-template-columns: repeat(auto-fit, minmax(250px, 1fr)); gap: 15px; }}
        .metric-card {{ background: #f7fafc; border-radius: 6px; padding: 15px; text-align: center; border-left: 4px solid #4299e1; }}
        .metric-value {{ font-size: 28px; font-weight: bold; color: #2b6cb0; }}
        .metric-label {{ font-size: 13px; color: #718096; margin-top: 5px; }}
        table {{ width: 100%; border-collapse: collapse; font-size: 14px; }}
        th, td {{ padding: 10px 12px; text-align: left; border-bottom: 1px solid #e2e8f0; }}
        th {{ background: #4299e1; color: white; font-weight: 600; }}
        tr:hover {{ background: #f7fafc; }}
        .plot-container {{ text-align: center; }}
        .plot-container img {{ max-width: 100%; height: auto; border-radius: 4px; }}
        .badge {{ display: inline-block; padding: 3px 8px; border-radius: 12px; font-size: 12px; font-weight: 600; }}
        .badge-success {{ background: #c6f6d5; color: #22543d; }}
        .badge-warning {{ background: #fefcbf; color: #744210; }}
        .badge-danger {{ background: #fed7d7; color: #742a2a; }}
        .sequence-box {{ background: #f7fafc; border: 1px solid #e2e8f0; border-radius: 4px; padding: 15px; font-family: monospace; font-size: 12px; word-break: break-all; max-height: 200px; overflow-y: auto; }}
    </style>
</head>
<body>
    <div class="container">
        <div class="header">
            <h1>{sample}</h1>
            <p>Virus: <strong>{virus}</strong> | Platform: <strong>{platform}</strong></p>
        </div>
        
        <div class="card">
            <h2>Alignment Summary</h2>
            <div class="grid">
                {alignment_metrics}
            </div>
        </div>
        
        <div class="card">
            <h2>Consensus Sequence</h2>
            <div class="grid">
                {consensus_metrics}
            </div>
        </div>
        
        <div class="card">
            <h2>Coverage Plot</h2>
            <div class="plot-container">
                {coverage_plot}
            </div>
        </div>
        
        {variants_section}
        
        <div class="card">
            <p style="text-align: center; color: #718096; font-size: 12px;">
                Generated by TAG-Seq Pipeline
            </p>
        </div>
    </div>
</body>
</html>
"""


def generate_report(
    sample: str,
    virus: str,
    platform: str,
    alignment_stats: Dict[str, Any],
    consensus_stats: Dict[str, Any],
    coverage_plot_path: str,
    variants: List[Dict[str, str]],
    output_file: str,
) -> None:
    """Generate comprehensive HTML report."""

    # Alignment metrics
    alignment_metrics = ""
    metrics = [
        ("Total Reads", f"{alignment_stats.get('total_reads', 0):,}"),
        ("Mapped Reads", f"{alignment_stats.get('mapped_reads', 0):,}"),
        ("Mapping Rate", f"{alignment_stats.get('mapped_pct', 0):.1f}%"),
    ]
    for label, value in metrics:
        alignment_metrics += f"""
        <div class="metric-card">
            <div class="metric-value">{value}</div>
            <div class="metric-label">{label}</div>
        </div>
        """

    # Consensus metrics
    consensus_metrics = ""
    c_metrics = [
        ("Length", f"{consensus_stats.get('length', 0):,} bp"),
        ("Completeness", f"{consensus_stats.get('completeness', 0):.1f}%"),
        ("N Content", f"{consensus_stats.get('n_percentage', 0):.1f}%"),
        ("GC Content", f"{consensus_stats.get('gc_content', 0):.1f}%"),
    ]
    for label, value in c_metrics:
        consensus_metrics += f"""
        <div class="metric-card">
            <div class="metric-value">{value}</div>
            <div class="metric-label">{label}</div>
        </div>
        """

    # Coverage plot
    if Path(coverage_plot_path).exists():
        img_data = encode_image_base64(coverage_plot_path)
        coverage_plot = (
            f'<img src="data:image/png;base64,{img_data}" alt="Coverage Plot">'
        )
    else:
        coverage_plot = "<p>Coverage plot not available</p>"

    # Variants section
    if variants:
        variants_html = """
        <div class="card">
            <h2>Variants ({count})</h2>
            <table>
                <tr><th>Position</th><th>Ref</th><th>Alt</th><th>Quality</th><th>Effect</th></tr>
                {rows}
            </table>
        </div>
        """
        rows = ""
        for v in variants[:50]:  # Limit to first 50
            rows += f"""
            <tr>
                <td>{v.get("POS", "")}</td>
                <td>{v.get("REF", "")}</td>
                <td>{v.get("ALT", "")}</td>
                <td>{v.get("QUAL", "")}</td>
                <td>{v.get("ANN[0].EFFECT", v.get("EFFECT", "-"))}</td>
            </tr>
            """
        variants_section = variants_html.format(count=len(variants), rows=rows)
    else:
        variants_section = ""

    # Generate HTML
    html = HTML_TEMPLATE.format(
        sample=sample,
        virus=virus,
        platform=platform,
        alignment_metrics=alignment_metrics,
        consensus_metrics=consensus_metrics,
        coverage_plot=coverage_plot,
        variants_section=variants_section,
    )

    with open(output_file, "w") as f:
        f.write(html)


def main():
    try:
        snakemake_obj = snakemake  # noqa: F821

        sample = snakemake_obj.params.sample
        virus = snakemake_obj.params.virus
        platform = snakemake_obj.params.platform

        # Parse inputs
        alignment_stats = parse_flagstat(snakemake_obj.input.alignment_stats)
        consensus_stats = parse_consensus_stats(snakemake_obj.input.consensus_stats)

        variants = []
        if hasattr(snakemake_obj.input, "annotated") and snakemake_obj.input.annotated:
            variants = parse_variant_tsv(snakemake_obj.input.annotated)
        elif hasattr(snakemake_obj.input, "variants") and snakemake_obj.input.variants:
            variants = parse_variant_tsv(snakemake_obj.input.variants)

        generate_report(
            sample=sample,
            virus=virus,
            platform=platform,
            alignment_stats=alignment_stats,
            consensus_stats=consensus_stats,
            coverage_plot_path=snakemake_obj.input.coverage_plot,
            variants=variants,
            output_file=snakemake_obj.output.html,
        )

        with open(snakemake_obj.log[0], "w") as f:
            f.write(f"Generated report for {sample}\n")

    except NameError:
        print("This script is designed to run within Snakemake")
        sys.exit(1)


if __name__ == "__main__":
    main()
