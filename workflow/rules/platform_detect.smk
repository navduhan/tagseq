"""
Platform detection rules - automatically detect Illumina vs Nanopore.
"""


rule detect_platform:
    """
    Detect sequencing platform based on read characteristics.
    
    Detection criteria:
    - Illumina: Fixed read lengths, high quality scores, paired-end available
    - Nanopore: Variable read lengths (typically 500-50000bp), lower quality
    """
    input:
        r1 = lambda wc: get_r1(wc.sample)
    output:
        "results/platform/{sample}_platform.txt"
    log:
        "logs/platform_detect/{sample}.log"
    conda:
        "../envs/qc.yaml"
    script:
        "../scripts/detect_platform.py"


rule detect_platform_all:
    """Detect platform for all samples with 'auto' setting."""
    input:
        expand("results/platform/{sample}_platform.txt",
               sample=[s for s in get_samples() if get_platform(s) == "auto"])
    output:
        touch("results/platform/.detection_complete")
