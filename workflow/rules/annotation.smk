"""
SnpEff variant annotation rules.
"""


rule build_snpeff_db:
    """Build custom SnpEff database from reference and GFF."""
    input:
        fasta = lambda wc: config["references"][wc.virus].get(wc.subtype, 
                           config["references"][wc.virus].get("a")),
        gff = lambda wc: config["annotations"][wc.virus].get(wc.subtype,
                         config["annotations"][wc.virus].get("a"))
    output:
        db_marker = "results/snpeff_db/{virus}_{subtype}/.complete"
    log:
        "logs/snpeff/{virus}_{subtype}_build.log"
    conda:
        "../envs/snpeff.yaml"
    params:
        db_dir = "results/snpeff_db/{virus}_{subtype}",
        db_name = "{virus}_{subtype}"
    shell:
        """
        # Create SnpEff database directory structure
        mkdir -p {params.db_dir}/data/{params.db_name}
        
        # Copy and prepare files
        cp {input.fasta} {params.db_dir}/data/{params.db_name}/sequences.fa
        cp {input.gff} {params.db_dir}/data/{params.db_name}/genes.gff
        
        # Create snpEff.config
        echo "data.dir = {params.db_dir}/data" > {params.db_dir}/snpEff.config
        echo "{params.db_name}.genome : {params.db_name}" >> {params.db_dir}/snpEff.config
        
        # Build database
        snpEff build \
            -c {params.db_dir}/snpEff.config \
            -gff3 \
            -v {params.db_name} \
        2> {log}
        
        touch {output.db_marker}
        """


rule get_snpeff_db_name:
    """Determine SnpEff database name for a sample."""
    input:
        subtype = "results/subtype/{sample}_subtype.txt"
    output:
        db_name = "results/snpeff/{sample}_db_name.txt"
    log:
        "logs/snpeff/{sample}_db_name.log"
    run:
        virus = get_virus(wildcards.sample)
        with open(input.subtype) as f:
            subtype = f.read().strip().lower()
        
        # Normalize subtype
        if virus == "ampv":
            if subtype in ["a", "ampv_a", "ampv-a"]:
                subtype = "a"
            else:
                subtype = "b"
        
        db_name = f"{virus}_{subtype}"
        with open(output.db_name, 'w') as f:
            f.write(db_name)


rule annotate_variants:
    """Annotate variants with SnpEff."""
    input:
        vcf = "results/variants/{sample}.vcf.gz",
        db_name = "results/snpeff/{sample}_db_name.txt"
    output:
        vcf = "results/variants/{sample}.annotated.vcf",
        html = "results/variants/{sample}.snpeff_report.html",
        csv = "results/variants/{sample}.snpeff_stats.csv"
    log:
        "logs/snpeff/{sample}_annotate.log"
    conda:
        "../envs/snpeff.yaml"
    params:
        db_dir = "results/snpeff_db"
    shell:
        """
        # Read database name
        DB_NAME=$(cat {input.db_name})
        
        # Find config file
        CONFIG_FILE="{params.db_dir}/${{DB_NAME}}/snpEff.config"
        
        if [ ! -f "$CONFIG_FILE" ]; then
            echo "SnpEff database not found: $DB_NAME" >&2
            # Create empty output files
            zcat {input.vcf} > {output.vcf}
            echo "<html><body>No annotation available</body></html>" > {output.html}
            echo "No stats" > {output.csv}
        else
            snpEff ann \
                -c "$CONFIG_FILE" \
                -v \
                -stats {output.html} \
                -csvStats {output.csv} \
                "$DB_NAME" \
                {input.vcf} \
            > {output.vcf} 2> {log}
        fi
        """


rule annotation_summary:
    """Create summary table of annotated variants."""
    input:
        vcf = "results/variants/{sample}.annotated.vcf"
    output:
        tsv = "results/variants/{sample}.annotated_summary.tsv"
    log:
        "logs/snpeff/{sample}_summary.log"
    conda:
        "../envs/snpeff.yaml"
    shell:
        """
        # Extract key annotation fields
        SnpSift extractFields \
            {input.vcf} \
            CHROM POS REF ALT QUAL \
            "ANN[0].EFFECT" \
            "ANN[0].GENE" \
            "ANN[0].HGVS_P" \
            "ANN[0].HGVS_C" \
        > {output.tsv} 2> {log}
        """
