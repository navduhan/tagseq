"""
Variant calling rules for Illumina and Nanopore data.
"""


# =============================================================================
# Illumina Variant Calling (bcftools)
# =============================================================================

rule bcftools_mpileup:
    """Generate pileup for variant calling."""
    input:
        bam = "results/primer_trimmed/{sample}.primertrimmed.sorted.bam",
        bai = "results/primer_trimmed/{sample}.primertrimmed.sorted.bam.bai",
        ref = lambda wc: get_reference_for_sample(wc.sample)
    output:
        temp("results/variants/{sample}.mpileup.vcf.gz")
    log:
        "logs/variants/{sample}_mpileup.log"
    conda:
        "../envs/variants.yaml"
    params:
        min_qual = config["variants"]["illumina"]["min_qual"],
        min_depth = config["variants"]["illumina"]["min_depth"]
    shell:
        """
        bcftools mpileup \
            -f {input.ref} \
            -q {params.min_qual} \
            -Q {params.min_qual} \
            -d 10000 \
            --annotate FORMAT/AD,FORMAT/DP \
            {input.bam} | \
        bcftools call \
            -mv \
            -Oz \
            -o {output} \
        2> {log}
        """


rule bcftools_filter:
    """Filter variants by quality and depth."""
    input:
        "results/variants/{sample}.mpileup.vcf.gz"
    output:
        vcf = "results/variants/{sample}.vcf.gz",
        tbi = "results/variants/{sample}.vcf.gz.tbi"
    log:
        "logs/variants/{sample}_filter.log"
    conda:
        "../envs/variants.yaml"
    params:
        min_qual = config["variants"]["illumina"]["min_qual"],
        min_depth = config["variants"]["illumina"]["min_depth"],
        min_af = config["variants"]["illumina"]["min_allele_freq"]
    shell:
        """
        bcftools filter \
            -i 'QUAL>={params.min_qual} && DP>={params.min_depth}' \
            {input} | \
        bcftools view \
            -i 'AF>={params.min_af}' \
            -Oz \
            -o {output.vcf} \
        2> {log}
        tabix -p vcf {output.vcf} 2>> {log}
        """


# =============================================================================
# Nanopore Variant Calling (medaka)
# =============================================================================

rule medaka_consensus:
    """Call variants from Nanopore data using Medaka."""
    input:
        bam = "results/primer_trimmed/{sample}.primertrimmed.sorted.bam",
        ref = lambda wc: get_reference_for_sample(wc.sample)
    output:
        vcf = "results/variants/{sample}.medaka.vcf"
    log:
        "logs/variants/{sample}_medaka.log"
    conda:
        "../envs/variants.yaml"
    threads:
        get_threads("variants")
    params:
        model = config["variants"]["nanopore"]["model"],
        outdir = "results/variants/{sample}_medaka"
    shell:
        """
        medaka_variant \
            -i {input.bam} \
            -f {input.ref} \
            -o {params.outdir} \
            -m {params.model} \
            -t {threads} \
        2> {log}
        cp {params.outdir}/round_1.vcf {output.vcf}
        """


rule compress_medaka_vcf:
    """Compress and index Medaka VCF output."""
    input:
        "results/variants/{sample}.medaka.vcf"
    output:
        vcf = "results/variants/{sample}.vcf.gz",
        tbi = "results/variants/{sample}.vcf.gz.tbi"
    log:
        "logs/variants/{sample}_compress.log"
    conda:
        "../envs/variants.yaml"
    shell:
        """
        bgzip -c {input} > {output.vcf} 2> {log}
        tabix -p vcf {output.vcf} 2>> {log}
        """


# =============================================================================
# Variant Statistics
# =============================================================================

rule variant_stats:
    """Generate variant statistics."""
    input:
        vcf = "results/variants/{sample}.vcf.gz",
        tbi = "results/variants/{sample}.vcf.gz.tbi"
    output:
        stats = "results/variants/{sample}.variant_stats.txt"
    log:
        "logs/variants/{sample}_stats.log"
    conda:
        "../envs/variants.yaml"
    shell:
        """
        bcftools stats {input.vcf} > {output.stats} 2> {log}
        """


rule variant_summary:
    """Create variant summary table."""
    input:
        vcf = "results/variants/{sample}.vcf.gz"
    output:
        tsv = "results/variants/{sample}.variants.tsv"
    log:
        "logs/variants/{sample}_summary.log"
    conda:
        "../envs/variants.yaml"
    shell:
        """
        bcftools query \
            -f '%CHROM\t%POS\t%REF\t%ALT\t%QUAL\t%DP\t%AF\n' \
            {input.vcf} \
        > {output.tsv} 2> {log}
        
        # Add header
        sed -i '1i CHROM\tPOS\tREF\tALT\tQUAL\tDP\tAF' {output.tsv}
        """
