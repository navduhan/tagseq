"""
QC and trimming rules for both Illumina and Nanopore platforms.
"""


# =============================================================================
# Illumina QC Rules
# =============================================================================

rule fastp_paired:
    """Trim and filter paired-end Illumina reads with fastp."""
    input:
        r1 = lambda wc: get_r1(wc.sample),
        r2 = lambda wc: get_r2(wc.sample)
    output:
        r1 = "results/trimmed/{sample}_R1.trimmed.fastq.gz",
        r2 = "results/trimmed/{sample}_R2.trimmed.fastq.gz",
        html = "results/qc/fastp/{sample}_fastp.html",
        json = "results/qc/fastp/{sample}_fastp.json"
    log:
        "logs/fastp/{sample}.log"
    conda:
        "../envs/qc.yaml"
    threads:
        get_threads("qc")
    params:
        min_length = config["qc"]["illumina"]["min_length"],
        min_quality = config["qc"]["illumina"]["min_quality"],
        cut_front = config["qc"]["illumina"].get("cut_front", 0),
        cut_tail = config["qc"]["illumina"].get("cut_tail", 0)
    shell:
        """
        fastp \
            --in1 {input.r1} \
            --in2 {input.r2} \
            --out1 {output.r1} \
            --out2 {output.r2} \
            --html {output.html} \
            --json {output.json} \
            --qualified_quality_phred {params.min_quality} \
            --length_required {params.min_length} \
            --cut_front_window_size 4 \
            --cut_front_mean_quality {params.min_quality} \
            --cut_tail_window_size 4 \
            --cut_tail_mean_quality {params.min_quality} \
            --detect_adapter_for_pe \
            --correction \
            --thread {threads} \
            2> {log}
        """


rule fastp_single:
    """Trim and filter single-end Illumina reads with fastp."""
    input:
        r1 = lambda wc: get_r1(wc.sample)
    output:
        r1 = "results/trimmed/{sample}_R1.trimmed.fastq.gz",
        html = "results/qc/fastp/{sample}_fastp.html",
        json = "results/qc/fastp/{sample}_fastp.json"
    log:
        "logs/fastp/{sample}.log"
    conda:
        "../envs/qc.yaml"
    threads:
        get_threads("qc")
    params:
        min_length = config["qc"]["illumina"]["min_length"],
        min_quality = config["qc"]["illumina"]["min_quality"]
    shell:
        """
        fastp \
            --in1 {input.r1} \
            --out1 {output.r1} \
            --html {output.html} \
            --json {output.json} \
            --qualified_quality_phred {params.min_quality} \
            --length_required {params.min_length} \
            --cut_front_window_size 4 \
            --cut_front_mean_quality {params.min_quality} \
            --cut_tail_window_size 4 \
            --cut_tail_mean_quality {params.min_quality} \
            --thread {threads} \
            2> {log}
        """


rule fastqc:
    """Run FastQC on trimmed Illumina reads."""
    input:
        "results/trimmed/{sample}_{read}.trimmed.fastq.gz"
    output:
        html = "results/qc/fastqc/{sample}_{read}_trimmed_fastqc.html",
        zip = "results/qc/fastqc/{sample}_{read}_trimmed_fastqc.zip"
    log:
        "logs/fastqc/{sample}_{read}.log"
    conda:
        "../envs/qc.yaml"
    threads: 2
    params:
        outdir = "results/qc/fastqc"
    shell:
        """
        fastqc {input} --outdir {params.outdir} --threads {threads} 2> {log}
        """


# =============================================================================
# Nanopore QC Rules
# =============================================================================

rule porechop:
    """Remove adapters from Nanopore reads."""
    input:
        lambda wc: get_r1(wc.sample)
    output:
        temp("results/trimmed/{sample}.porechop.fastq.gz")
    log:
        "logs/porechop/{sample}.log"
    conda:
        "../envs/qc.yaml"
    threads:
        get_threads("qc")
    shell:
        """
        porechop \
            -i {input} \
            -o {output} \
            --threads {threads} \
            2> {log}
        """


rule nanofilt:
    """Filter Nanopore reads by quality and length."""
    input:
        "results/trimmed/{sample}.porechop.fastq.gz"
    output:
        "results/trimmed/{sample}.nanopore.trimmed.fastq.gz"
    log:
        "logs/nanofilt/{sample}.log"
    conda:
        "../envs/qc.yaml"
    params:
        min_length = config["qc"]["nanopore"]["min_length"],
        min_quality = config["qc"]["nanopore"]["min_quality"],
        headcrop = config["qc"]["nanopore"].get("headcrop", 50),
        tailcrop = config["qc"]["nanopore"].get("tailcrop", 50)
    shell:
        """
        gunzip -c {input} | \
        NanoFilt \
            --quality {params.min_quality} \
            --length {params.min_length} \
            --headcrop {params.headcrop} \
            --tailcrop {params.tailcrop} | \
        gzip > {output} \
        2> {log}
        """


rule nanoplot:
    """Generate QC plots for Nanopore reads."""
    input:
        "results/trimmed/{sample}.nanopore.trimmed.fastq.gz"
    output:
        "results/qc/nanoplot/{sample}/NanoStats.txt",
        "results/qc/nanoplot/{sample}/NanoPlot-report.html"
    log:
        "logs/nanoplot/{sample}.log"
    conda:
        "../envs/qc.yaml"
    threads:
        get_threads("qc")
    params:
        outdir = "results/qc/nanoplot/{sample}"
    shell:
        """
        NanoPlot \
            --fastq {input} \
            --outdir {params.outdir} \
            --threads {threads} \
            --plots dot \
            2> {log}
        """


# =============================================================================
# Combined QC Report
# =============================================================================

rule multiqc:
    """Aggregate QC results with MultiQC."""
    input:
        expand("results/qc/fastp/{sample}_fastp.json", 
               sample=[s for s in get_samples() if get_detected_platform(s) == "illumina"]),
        expand("results/qc/fastqc/{sample}_{read}_trimmed_fastqc.zip",
               sample=[s for s in get_samples() if get_detected_platform(s) == "illumina" and is_paired(s)],
               read=["R1", "R2"]),
        expand("results/qc/nanoplot/{sample}/NanoStats.txt",
               sample=[s for s in get_samples() if get_detected_platform(s) == "nanopore"])
    output:
        "results/qc/multiqc_report.html"
    log:
        "logs/multiqc/multiqc.log"
    conda:
        "../envs/qc.yaml"
    params:
        outdir = "results/qc",
        indir = "results/qc"
    shell:
        """
        multiqc {params.indir} \
            --outdir {params.outdir} \
            --filename multiqc_report.html \
            --force \
            2> {log}
        """


# =============================================================================
# Helper rule to get correct trimmed reads based on platform
# =============================================================================

def get_trimmed_reads(sample):
    """Return trimmed read paths based on platform."""
    platform = get_detected_platform(sample)
    
    if platform == "illumina":
        if is_paired(sample):
            return {
                "r1": f"results/trimmed/{sample}_R1.trimmed.fastq.gz",
                "r2": f"results/trimmed/{sample}_R2.trimmed.fastq.gz"
            }
        else:
            return {"r1": f"results/trimmed/{sample}_R1.trimmed.fastq.gz"}
    else:  # nanopore
        return {"r1": f"results/trimmed/{sample}.nanopore.trimmed.fastq.gz"}


rule qc_report:
    """Generate per-sample QC summary report."""
    input:
        lambda wc: (
            f"results/qc/fastp/{wc.sample}_fastp.json" 
            if get_detected_platform(wc.sample) == "illumina"
            else f"results/qc/nanoplot/{wc.sample}/NanoStats.txt"
        )
    output:
        "results/qc/{sample}_qc_report.html"
    log:
        "logs/qc_report/{sample}.log"
    conda:
        "../envs/report.yaml"
    script:
        "../scripts/generate_qc_report.py"
