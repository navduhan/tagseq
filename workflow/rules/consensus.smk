"""
Consensus sequence generation rules.
"""


rule ivar_consensus:
    """Generate consensus sequence using iVar."""
    input:
        bam = "results/primer_trimmed/{sample}.primertrimmed.sorted.bam",
        bai = "results/primer_trimmed/{sample}.primertrimmed.sorted.bam.bai",
        ref = lambda wc: get_reference_for_sample(wc.sample)
    output:
        fasta = "results/consensus/{sample}.consensus.fasta",
        qual = "results/consensus/{sample}.consensus.qual.txt"
    log:
        "logs/ivar/{sample}_consensus.log"
    conda:
        "../envs/ivar.yaml"
    params:
        prefix = "results/consensus/{sample}.consensus",
        min_depth = config["consensus"]["min_depth"],
        min_freq = config["consensus"]["min_freq"],
        min_qual = config["consensus"]["min_base_quality"]
    shell:
        """
        samtools mpileup \
            -aa \
            -A \
            -d 0 \
            -Q 0 \
            --reference {input.ref} \
            {input.bam} | \
        ivar consensus \
            -p {params.prefix} \
            -q {params.min_qual} \
            -t {params.min_freq} \
            -m {params.min_depth} \
            -n N \
        2> {log}
        """


rule rename_consensus_header:
    """Update consensus FASTA header with sample name."""
    input:
        "results/consensus/{sample}.consensus.fasta"
    output:
        "results/consensus/{sample}.consensus.renamed.fasta"
    log:
        "logs/consensus/{sample}_rename.log"
    run:
        with open(input[0]) as f_in, open(output[0], 'w') as f_out:
            for line in f_in:
                if line.startswith('>'):
                    # Replace header with sample name
                    f_out.write(f">{wildcards.sample}\n")
                else:
                    f_out.write(line)


rule consensus_stats:
    """Calculate consensus sequence statistics."""
    input:
        fasta = "results/consensus/{sample}.consensus.fasta",
        depth = "results/coverage/{sample}.depth.tsv"
    output:
        stats = "results/consensus/{sample}.consensus_stats.json"
    log:
        "logs/consensus/{sample}_stats.log"
    conda:
        "../envs/report.yaml"
    script:
        "../scripts/calculate_consensus_stats.py"


# =============================================================================
# Influenza Segment Consensus
# =============================================================================

rule ivar_consensus_influenza_segment:
    """Generate consensus for influenza segment."""
    input:
        bam = "results/primer_trimmed/influenza/{sample}_{segment}.primertrimmed.sorted.bam",
        bai = "results/primer_trimmed/influenza/{sample}_{segment}.primertrimmed.sorted.bam.bai",
        ref = lambda wc: os.path.join(
            config["references"]["influenza"]["segments_dir"],
            f"{wc.segment}.fasta"
        )
    output:
        fasta = "results/consensus/influenza/{sample}_{segment}.consensus.fasta"
    log:
        "logs/ivar/{sample}_{segment}_consensus.log"
    conda:
        "../envs/ivar.yaml"
    params:
        prefix = "results/consensus/influenza/{sample}_{segment}.consensus",
        min_depth = config["consensus"]["min_depth"],
        min_freq = config["consensus"]["min_freq"],
        min_qual = config["consensus"]["min_base_quality"]
    shell:
        """
        samtools mpileup \
            -aa \
            -A \
            -d 0 \
            -Q 0 \
            --reference {input.ref} \
            {input.bam} | \
        ivar consensus \
            -p {params.prefix} \
            -q {params.min_qual} \
            -t {params.min_freq} \
            -m {params.min_depth} \
            -n N \
        2> {log}
        """


rule merge_influenza_segments:
    """Merge all influenza segment consensus sequences for a sample."""
    input:
        segments = expand("results/consensus/influenza/{{sample}}_{segment}.consensus.fasta",
                         segment=get_influenza_segments())
    output:
        fasta = "results/consensus/{sample}.influenza.consensus.fasta"
    log:
        "logs/consensus/{sample}_merge_segments.log"
    conda:
        "../envs/report.yaml"
    script:
        "../scripts/merge_segments.py"


# =============================================================================
# Combined Consensus for Phylogeny
# =============================================================================

rule combine_consensus:
    """Combine all consensus sequences for phylogenetic analysis."""
    input:
        consensus = expand("results/consensus/{sample}.consensus.renamed.fasta",
                          sample=get_samples())
    output:
        combined = "results/consensus/all_samples.fasta"
    log:
        "logs/consensus/combine.log"
    shell:
        """
        cat {input.consensus} > {output.combined} 2> {log}
        """
