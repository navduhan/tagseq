"""
Reference-based assembly rules for Illumina and Nanopore data.
"""


# =============================================================================
# Reference Indexing
# =============================================================================

rule bwa_index:
    """Index reference genome for BWA-MEM2."""
    input:
        "{reference}.fasta"
    output:
        "{reference}.fasta.0123",
        "{reference}.fasta.amb",
        "{reference}.fasta.ann",
        "{reference}.fasta.bwt.2bit.64",
        "{reference}.fasta.pac"
    log:
        "{reference}_bwa_index.log"
    conda:
        "../envs/align.yaml"
    shell:
        """
        bwa-mem2 index {input} 2> {log}
        """


rule samtools_faidx:
    """Index reference genome with samtools."""
    input:
        "{reference}.fasta"
    output:
        "{reference}.fasta.fai"
    log:
        "{reference}_faidx.log"
    conda:
        "../envs/align.yaml"
    shell:
        """
        samtools faidx {input} 2> {log}
        """


# =============================================================================
# Illumina Mapping (BWA-MEM2)
# =============================================================================

rule bwa_mem2_paired:
    """Map paired-end Illumina reads with BWA-MEM2."""
    input:
        r1 = "results/trimmed/{sample}_R1.trimmed.fastq.gz",
        r2 = "results/trimmed/{sample}_R2.trimmed.fastq.gz",
        ref = lambda wc: get_reference_for_sample(wc.sample),
        idx = lambda wc: f"{get_reference_for_sample(wc.sample)}.0123"
    output:
        bam = temp("results/aligned/{sample}.unsorted.bam")
    log:
        "logs/bwa/{sample}.log"
    conda:
        "../envs/align.yaml"
    threads:
        get_threads("mapping")
    params:
        rg = lambda wc: f"@RG\\tID:{wc.sample}\\tSM:{wc.sample}\\tPL:ILLUMINA"
    shell:
        """
        bwa-mem2 mem \
            -t {threads} \
            -R '{params.rg}' \
            {input.ref} \
            {input.r1} {input.r2} \
        2> {log} | \
        samtools view -bS - > {output.bam}
        """


rule bwa_mem2_single:
    """Map single-end Illumina reads with BWA-MEM2."""
    input:
        r1 = "results/trimmed/{sample}_R1.trimmed.fastq.gz",
        ref = lambda wc: get_reference_for_sample(wc.sample),
        idx = lambda wc: f"{get_reference_for_sample(wc.sample)}.0123"
    output:
        bam = temp("results/aligned/{sample}.unsorted.bam")
    log:
        "logs/bwa/{sample}.log"
    conda:
        "../envs/align.yaml"
    threads:
        get_threads("mapping")
    params:
        rg = lambda wc: f"@RG\\tID:{wc.sample}\\tSM:{wc.sample}\\tPL:ILLUMINA"
    shell:
        """
        bwa-mem2 mem \
            -t {threads} \
            -R '{params.rg}' \
            {input.ref} \
            {input.r1} \
        2> {log} | \
        samtools view -bS - > {output.bam}
        """


# =============================================================================
# Nanopore Mapping (minimap2)
# =============================================================================

rule minimap2_nanopore:
    """Map Nanopore reads with minimap2."""
    input:
        reads = "results/trimmed/{sample}.nanopore.trimmed.fastq.gz",
        ref = lambda wc: get_reference_for_sample(wc.sample)
    output:
        bam = temp("results/aligned/{sample}.unsorted.bam")
    log:
        "logs/minimap2/{sample}.log"
    conda:
        "../envs/align.yaml"
    threads:
        get_threads("mapping")
    params:
        preset = config["mapping"]["nanopore"]["preset"],
        rg = lambda wc: f"@RG\\tID:{wc.sample}\\tSM:{wc.sample}\\tPL:NANOPORE"
    shell:
        """
        minimap2 \
            -ax {params.preset} \
            -t {threads} \
            -R '{params.rg}' \
            {input.ref} \
            {input.reads} \
        2> {log} | \
        samtools view -bS - > {output.bam}
        """


# =============================================================================
# BAM Processing
# =============================================================================

rule sort_bam:
    """Sort BAM file by coordinate."""
    input:
        "results/aligned/{sample}.unsorted.bam"
    output:
        temp("results/aligned/{sample}.sorted.tmp.bam")
    log:
        "logs/samtools/{sample}_sort.log"
    conda:
        "../envs/align.yaml"
    threads:
        get_threads("mapping")
    shell:
        """
        samtools sort \
            -@ {threads} \
            -o {output} \
            {input} \
        2> {log}
        """


rule markdup_illumina:
    """Mark duplicates in Illumina BAM files."""
    input:
        "results/aligned/{sample}.sorted.tmp.bam"
    output:
        bam = "results/aligned/{sample}.sorted.bam",
        metrics = "results/aligned/{sample}.markdup_metrics.txt"
    log:
        "logs/picard/{sample}_markdup.log"
    conda:
        "../envs/align.yaml"
    shell:
        """
        picard MarkDuplicates \
            I={input} \
            O={output.bam} \
            M={output.metrics} \
            REMOVE_DUPLICATES=false \
            CREATE_INDEX=true \
        2> {log}
        """


rule index_bam:
    """Index BAM file."""
    input:
        "results/aligned/{sample}.sorted.bam"
    output:
        "results/aligned/{sample}.sorted.bam.bai"
    log:
        "logs/samtools/{sample}_index.log"
    conda:
        "../envs/align.yaml"
    shell:
        """
        samtools index {input} 2> {log}
        """


rule alignment_stats:
    """Generate alignment statistics."""
    input:
        bam = "results/aligned/{sample}.sorted.bam",
        bai = "results/aligned/{sample}.sorted.bam.bai"
    output:
        flagstat = "results/aligned/{sample}.flagstat.txt",
        stats = "results/aligned/{sample}.stats.txt"
    log:
        "logs/samtools/{sample}_stats.log"
    conda:
        "../envs/align.yaml"
    shell:
        """
        samtools flagstat {input.bam} > {output.flagstat} 2> {log}
        samtools stats {input.bam} > {output.stats} 2>> {log}
        """


# =============================================================================
# Influenza Segment-Specific Mapping
# =============================================================================

rule map_influenza_segment:
    """Map reads to a specific influenza segment."""
    input:
        reads = lambda wc: (
            ["results/trimmed/{sample}_R1.trimmed.fastq.gz", 
             "results/trimmed/{sample}_R2.trimmed.fastq.gz"]
            if get_detected_platform(wc.sample) == "illumina" and is_paired(wc.sample)
            else ["results/trimmed/{sample}.nanopore.trimmed.fastq.gz"]
            if get_detected_platform(wc.sample) == "nanopore"
            else ["results/trimmed/{sample}_R1.trimmed.fastq.gz"]
        ),
        ref = lambda wc: os.path.join(
            config["references"]["influenza"]["segments_dir"],
            f"{wc.segment}.fasta"
        )
    output:
        bam = "results/aligned/influenza/{sample}_{segment}.sorted.bam",
        bai = "results/aligned/influenza/{sample}_{segment}.sorted.bam.bai"
    log:
        "logs/mapping/{sample}_{segment}.log"
    conda:
        "../envs/align.yaml"
    threads:
        get_threads("mapping")
    params:
        platform = lambda wc: get_detected_platform(wc.sample),
        rg = lambda wc: f"@RG\\tID:{wc.sample}_{wc.segment}\\tSM:{wc.sample}\\tPL:ILLUMINA"
    shell:
        """
        if [ "{params.platform}" = "illumina" ]; then
            bwa-mem2 index {input.ref} 2>> {log}
            bwa-mem2 mem -t {threads} -R '{params.rg}' {input.ref} {input.reads} 2>> {log} | \
            samtools sort -@ {threads} -o {output.bam} - 2>> {log}
        else
            minimap2 -ax map-ont -t {threads} -R '{params.rg}' {input.ref} {input.reads} 2>> {log} | \
            samtools sort -@ {threads} -o {output.bam} - 2>> {log}
        fi
        samtools index {output.bam} 2>> {log}
        """


rule map_all_influenza_segments:
    """Map reads to all influenza segments for a sample."""
    input:
        expand("results/aligned/influenza/{{sample}}_{segment}.sorted.bam",
               segment=get_influenza_segments())
    output:
        touch("results/aligned/influenza/{sample}.segments_complete")
