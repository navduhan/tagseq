"""
Reporting rules - generate HTML reports and summaries.
"""


rule sample_report:
    """Generate comprehensive HTML report for a sample."""
    input:
        qc = lambda wc: (
            f"results/qc/fastp/{wc.sample}_fastp.json"
            if get_detected_platform(wc.sample) == "illumina"
            else f"results/qc/nanoplot/{wc.sample}/NanoStats.txt"
        ),
        alignment_stats = "results/aligned/{sample}.flagstat.txt",
        depth = "results/coverage/{sample}.depth.tsv",
        amplicon_stats = "results/coverage/{sample}.amplicon_stats.tsv",
        coverage_plot = "results/coverage/plots/{sample}_coverage.png",
        consensus = "results/consensus/{sample}.consensus.fasta",
        consensus_stats = "results/consensus/{sample}.consensus_stats.json",
        variants = "results/variants/{sample}.variants.tsv" if config["variants"]["enabled"] else [],
        annotated = "results/variants/{sample}.annotated_summary.tsv" if config["annotation"]["enabled"] else []
    output:
        html = "results/reports/{sample}_report.html"
    log:
        "logs/reports/{sample}.log"
    conda:
        "../envs/report.yaml"
    params:
        sample = lambda wc: wc.sample,
        virus = lambda wc: get_virus(wc.sample),
        platform = lambda wc: get_detected_platform(wc.sample)
    script:
        "../scripts/generate_report.py"


rule run_summary:
    """Generate overall run summary report."""
    input:
        sample_reports = expand("results/reports/{sample}_report.html",
                               sample=get_samples()),
        consensus_all = "results/consensus/all_samples.fasta",
        heatmap = "results/coverage/plots/amplicon_heatmap.png",
        tree = "results/phylogeny/tree.png" if config["phylogeny"]["enabled"] else [],
        multiqc = "results/qc/multiqc_report.html"
    output:
        html = "results/reports/run_summary.html"
    log:
        "logs/reports/run_summary.log"
    conda:
        "../envs/report.yaml"
    params:
        samples = get_samples(),
        config = config
    script:
        "../scripts/generate_run_summary.py"


rule export_results:
    """Export key results to a summary TSV file."""
    input:
        consensus_stats = expand("results/consensus/{sample}.consensus_stats.json",
                                sample=get_samples()),
        variant_stats = expand("results/variants/{sample}.variant_stats.txt",
                              sample=get_samples()) if config["variants"]["enabled"] else []
    output:
        summary = "results/reports/results_summary.tsv"
    log:
        "logs/reports/export_results.log"
    conda:
        "../envs/report.yaml"
    script:
        "../scripts/export_results.py"
