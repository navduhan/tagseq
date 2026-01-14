"""
Subtype detection rules using BLAST.
"""


rule build_blast_db:
    """Build BLAST database from subtype reference sequences."""
    input:
        fasta = lambda wc: config["subtype_db"][wc.virus]
    output:
        db = "results/blast_db/{virus}_subtypes.nhr",
        complete = touch("results/blast_db/{virus}_subtypes.complete")
    log:
        "logs/blast_db/{virus}.log"
    conda:
        "../envs/blast.yaml"
    params:
        db_prefix = "results/blast_db/{virus}_subtypes"
    shell:
        """
        makeblastdb \
            -in {input.fasta} \
            -dbtype nucl \
            -out {params.db_prefix} \
            2> {log}
        """


rule subsample_for_subtyping:
    """Subsample reads for faster subtype detection."""
    input:
        lambda wc: get_r1(wc.sample)
    output:
        temp("results/subtype/{sample}_subsample.fasta")
    log:
        "logs/subtype/{sample}_subsample.log"
    conda:
        "../envs/qc.yaml"
    params:
        n_reads = 1000  # Number of reads to sample
    shell:
        """
        # Extract first N reads and convert to FASTA
        zcat {input} | \
        head -n $(({params.n_reads} * 4)) | \
        awk 'NR%4==1 {{print ">" substr($0, 2)}} NR%4==2 {{print}}' \
        > {output} 2> {log}
        """


rule detect_subtype:
    """Detect virus subtype using BLAST against reference database."""
    input:
        reads = "results/subtype/{sample}_subsample.fasta",
        db = lambda wc: f"results/blast_db/{get_virus(wc.sample)}_subtypes.complete"
    output:
        blast = "results/subtype/{sample}_blast.tsv",
        subtype = "results/subtype/{sample}_subtype.txt",
        json = "results/subtype/{sample}_subtype.json"
    log:
        "logs/subtype/{sample}_detect.log"
    conda:
        "../envs/blast.yaml"
    params:
        virus = lambda wc: get_virus(wc.sample),
        db_prefix = lambda wc: f"results/blast_db/{get_virus(wc.sample)}_subtypes"
    threads: 4
    script:
        "../scripts/detect_subtype.py"


rule detect_subtype_all:
    """Detect subtypes for all samples when enabled."""
    input:
        expand("results/subtype/{sample}_subtype.txt",
               sample=[s for s in get_samples() if config.get("subtype_detection", True)])
    output:
        touch("results/subtype/.detection_complete")
