FROM mambaorg/micromamba:1.5.1

LABEL maintainer="TAG-Seq Pipeline"
LABEL description="Container for TAG-Seq: Targeted Amplicon Genome Sequencing Pipeline"
LABEL version="1.0.0"

# Set working directory
WORKDIR /opt/tagseq

# Copy conda environment files
COPY workflow/envs/*.yaml /opt/tagseq/envs/

# Install all environments into a single combined environment
RUN micromamba create -n tagseq -y && \
    micromamba install -n tagseq -y -c bioconda -c conda-forge \
        python>=3.9 \
        snakemake>=7.0 \
        # QC tools
        fastp>=0.23 \
        fastqc>=0.12 \
        multiqc>=1.14 \
        porechop>=0.2.4 \
        nanofilt>=2.8 \
        nanoplot>=1.41 \
        # Alignment tools
        bwa-mem2>=2.2 \
        minimap2>=2.24 \
        samtools>=1.17 \
        picard>=2.27 \
        # Assembly tools
        spades>=3.15 \
        flye>=2.9 \
        # Primer/consensus tools
        ivar>=1.4 \
        bedtools>=2.30 \
        # Variant calling
        bcftools>=1.17 \
        freebayes>=1.3 \
        medaka>=1.8 \
        # Annotation
        snpeff>=5.1 \
        snpsift>=5.1 \
        # Phylogeny
        mafft>=7.5 \
        iqtree>=2.2 \
        fasttree>=2.1 \
        # Reporting
        pandas>=1.5 \
        matplotlib>=3.7 \
        seaborn>=0.12 \
        plotly>=5.14 \
        jinja2>=3.1 \
        biopython>=1.81 \
        # Other
        blast>=2.14 \
        pigz \
        tabix && \
    micromamba clean --all -y

# Set environment activation
ENV PATH="/opt/conda/envs/tagseq/bin:$PATH"
ENV MAMBA_ROOT_PREFIX="/opt/conda"

# Copy pipeline code
COPY workflow/ /opt/tagseq/workflow/
COPY config/ /opt/tagseq/config/
COPY schemas/ /opt/tagseq/schemas/
COPY resources/ /opt/tagseq/resources/

# Set default command
ENTRYPOINT ["snakemake"]
CMD ["--help"]
