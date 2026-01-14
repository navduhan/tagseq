"""
Phylogenetic analysis rules.
"""


rule collect_background_sequences:
    """Collect user-provided background sequences for phylogeny."""
    input:
        background_dir = config["phylogeny"]["background_dir"]
    output:
        fasta = "results/phylogeny/background_sequences.fasta"
    log:
        "logs/phylogeny/collect_background.log"
    run:
        import os
        from pathlib import Path
        
        bg_dir = Path(input.background_dir)
        sequences = []
        
        if bg_dir.exists():
            for fasta_file in bg_dir.glob("*.fasta"):
                with open(fasta_file) as f:
                    sequences.append(f.read())
            for fasta_file in bg_dir.glob("*.fa"):
                with open(fasta_file) as f:
                    sequences.append(f.read())
        
        with open(output.fasta, 'w') as f:
            f.write(''.join(sequences))
        
        with open(str(log), 'w') as logf:
            logf.write(f"Collected {len(sequences)} background sequence files\n")


rule combine_for_phylogeny:
    """Combine consensus sequences with background sequences for phylogeny."""
    input:
        consensus = "results/consensus/all_samples.fasta",
        background = "results/phylogeny/background_sequences.fasta" if config["phylogeny"]["include_background"] else []
    output:
        combined = "results/phylogeny/sequences_for_alignment.fasta"
    log:
        "logs/phylogeny/combine_sequences.log"
    run:
        sequences = []
        
        # Read consensus sequences
        with open(input.consensus) as f:
            sequences.append(f.read())
        
        # Read background sequences if provided
        if input.background and os.path.getsize(input.background[0] if isinstance(input.background, list) else input.background) > 0:
            bg_file = input.background[0] if isinstance(input.background, list) else input.background
            with open(bg_file) as f:
                sequences.append(f.read())
        
        with open(output.combined, 'w') as f:
            f.write(''.join(sequences))


rule mafft_align:
    """Align sequences with MAFFT."""
    input:
        "results/phylogeny/sequences_for_alignment.fasta"
    output:
        "results/phylogeny/alignment.fasta"
    log:
        "logs/phylogeny/mafft.log"
    conda:
        "../envs/phylogeny.yaml"
    threads:
        get_threads("phylogeny")
    params:
        # Use --auto for automatic algorithm selection
        extra = "--auto"
    shell:
        """
        mafft \
            {params.extra} \
            --thread {threads} \
            {input} \
        > {output} 2> {log}
        """


rule iqtree:
    """Build phylogenetic tree with IQ-TREE."""
    input:
        "results/phylogeny/alignment.fasta"
    output:
        tree = "results/phylogeny/tree.nwk",
        iqtree = "results/phylogeny/alignment.fasta.iqtree",
        log_file = "results/phylogeny/alignment.fasta.log"
    log:
        "logs/phylogeny/iqtree.log"
    conda:
        "../envs/phylogeny.yaml"
    threads:
        get_threads("phylogeny")
    params:
        model = config["phylogeny"]["model"],
        bootstrap = config["phylogeny"]["bootstrap"],
        outgroup = config["phylogeny"].get("outgroup", ""),
        prefix = "results/phylogeny/alignment.fasta"
    shell:
        """
        # Determine model option
        if [ "{params.model}" = "AUTO" ]; then
            MODEL_OPT="-m MFP"  # ModelFinder Plus
        else
            MODEL_OPT="-m {params.model}"
        fi
        
        # Determine outgroup option
        if [ -n "{params.outgroup}" ]; then
            OUTGROUP_OPT="-o {params.outgroup}"
        else
            OUTGROUP_OPT=""
        fi
        
        iqtree \
            -s {input} \
            $MODEL_OPT \
            -bb {params.bootstrap} \
            $OUTGROUP_OPT \
            -nt {threads} \
            -pre {params.prefix} \
            --redo \
        2> {log}
        
        # Copy tree to standard output location
        cp {params.prefix}.treefile {output.tree}
        """


rule plot_tree:
    """Generate tree visualization."""
    input:
        tree = "results/phylogeny/tree.nwk"
    output:
        png = "results/phylogeny/tree.png",
        svg = "results/phylogeny/tree.svg"
    log:
        "logs/phylogeny/plot_tree.log"
    conda:
        "../envs/phylogeny.yaml"
    script:
        "../scripts/plot_tree.py"


rule fasttree:
    """Alternative: Build tree with FastTree (faster but less accurate)."""
    input:
        "results/phylogeny/alignment.fasta"
    output:
        tree = "results/phylogeny/tree.fasttree.nwk"
    log:
        "logs/phylogeny/fasttree.log"
    conda:
        "../envs/phylogeny.yaml"
    shell:
        """
        FastTree -nt -gtr < {input} > {output.tree} 2> {log}
        """
