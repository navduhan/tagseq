"""
Primer trimming and amplicon coverage analysis rules.
"""


rule ivar_trim:
    """Trim primer sequences from aligned reads using iVar."""
    input:
        bam = "results/aligned/{sample}.sorted.bam",
        bai = "results/aligned/{sample}.sorted.bam.bai",
        primers = lambda wc: get_primer_bed_for_sample(wc.sample)
    output:
        bam = "results/primer_trimmed/{sample}.primertrimmed.bam"
    log:
        "logs/ivar/{sample}_trim.log"
    conda:
        "../envs/ivar.yaml"
    params:
        prefix = "results/primer_trimmed/{sample}.primertrimmed",
        min_quality = config["consensus"]["min_base_quality"],
        min_length = 30,
        window = 4
    shell:
        """
        ivar trim \
            -i {input.bam} \
            -b {input.primers} \
            -p {params.prefix} \
            -q {params.min_quality} \
            -m {params.min_length} \
            -s {params.window} \
            -e \
        2> {log}
        """


rule sort_trimmed_bam:
    """Sort primer-trimmed BAM file."""
    input:
        "results/primer_trimmed/{sample}.primertrimmed.bam"
    output:
        bam = "results/primer_trimmed/{sample}.primertrimmed.sorted.bam",
        bai = "results/primer_trimmed/{sample}.primertrimmed.sorted.bam.bai"
    log:
        "logs/samtools/{sample}_sort_trimmed.log"
    conda:
        "../envs/ivar.yaml"
    threads: 4
    shell:
        """
        samtools sort -@ {threads} -o {output.bam} {input} 2> {log}
        samtools index {output.bam} 2>> {log}
        """


rule calculate_depth:
    """Calculate per-base depth across the genome."""
    input:
        bam = "results/primer_trimmed/{sample}.primertrimmed.sorted.bam",
        bai = "results/primer_trimmed/{sample}.primertrimmed.sorted.bam.bai"
    output:
        depth = "results/coverage/{sample}.depth.tsv"
    log:
        "logs/coverage/{sample}_depth.log"
    conda:
        "../envs/ivar.yaml"
    shell:
        """
        samtools depth -a {input.bam} > {output.depth} 2> {log}
        """


rule amplicon_coverage:
    """Calculate per-amplicon coverage statistics."""
    input:
        bam = "results/primer_trimmed/{sample}.primertrimmed.sorted.bam",
        bai = "results/primer_trimmed/{sample}.primertrimmed.sorted.bam.bai",
        primers = lambda wc: get_primer_bed_for_sample(wc.sample),
        depth = "results/coverage/{sample}.depth.tsv"
    output:
        stats = "results/coverage/{sample}.amplicon_stats.tsv",
        dropout = "results/coverage/{sample}.amplicon_dropout.txt"
    log:
        "logs/coverage/{sample}_amplicon.log"
    conda:
        "../envs/report.yaml"
    params:
        min_depth = config["primers"]["min_amplicon_depth"]
    script:
        "../scripts/parse_amplicon_coverage.py"


rule plot_coverage:
    """Generate coverage plots for a sample."""
    input:
        depth = "results/coverage/{sample}.depth.tsv",
        amplicon_stats = "results/coverage/{sample}.amplicon_stats.tsv"
    output:
        coverage_plot = "results/coverage/plots/{sample}_coverage.png",
        amplicon_plot = "results/coverage/plots/{sample}_amplicons.png"
    log:
        "logs/coverage/{sample}_plot.log"
    conda:
        "../envs/report.yaml"
    script:
        "../scripts/plot_coverage.py"


rule coverage_heatmap:
    """Generate combined amplicon coverage heatmap for all samples."""
    input:
        stats = expand("results/coverage/{sample}.amplicon_stats.tsv",
                      sample=get_samples())
    output:
        heatmap = "results/coverage/plots/amplicon_heatmap.png"
    log:
        "logs/coverage/heatmap.log"
    conda:
        "../envs/report.yaml"
    script:
        "../scripts/plot_amplicon_heatmap.py"


# =============================================================================
# Influenza Segment-Specific Primer Trimming
# =============================================================================

rule ivar_trim_influenza_segment:
    """Trim primers from influenza segment-specific BAM."""
    input:
        bam = "results/aligned/influenza/{sample}_{segment}.sorted.bam",
        bai = "results/aligned/influenza/{sample}_{segment}.sorted.bam.bai",
        primers = lambda wc: (
            config["primers"]["primer_files"]["influenza_ha"]
            if wc.segment == "HA"
            else config["primers"]["primer_files"]["influenza_na"]
            if wc.segment == "NA"
            else config["primers"]["primer_files"]["influenza_internal"]
        )
    output:
        bam = "results/primer_trimmed/influenza/{sample}_{segment}.primertrimmed.sorted.bam",
        bai = "results/primer_trimmed/influenza/{sample}_{segment}.primertrimmed.sorted.bam.bai"
    log:
        "logs/ivar/{sample}_{segment}_trim.log"
    conda:
        "../envs/ivar.yaml"
    params:
        prefix = "results/primer_trimmed/influenza/{sample}_{segment}.primertrimmed",
        min_quality = config["consensus"]["min_base_quality"]
    shell:
        """
        ivar trim \
            -i {input.bam} \
            -b {input.primers} \
            -p {params.prefix} \
            -q {params.min_quality} \
            -m 30 \
            -s 4 \
            -e \
        2> {log}
        samtools sort -o {output.bam} {params.prefix}.bam 2>> {log}
        samtools index {output.bam} 2>> {log}
        rm -f {params.prefix}.bam
        """
