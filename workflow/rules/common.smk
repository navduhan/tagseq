"""
Common helper functions and variables for the TAG-Seq pipeline.
"""

import os
from pathlib import Path


def get_reference_for_sample(sample, subtype=None):
    """
    Get the appropriate reference genome path for a sample.
    
    Args:
        sample: Sample ID
        subtype: Detected subtype (optional, will be read from file if not provided)
    
    Returns:
        Path to reference FASTA file
    """
    virus = get_virus(sample)
    
    if virus == "ampv":
        # Try to get subtype from detection results
        if subtype is None:
            subtype_file = f"results/subtype/{sample}_subtype.txt"
            if os.path.exists(subtype_file):
                with open(subtype_file) as f:
                    subtype = f.read().strip().lower()
            else:
                subtype = "a"  # Default to subtype A
        
        subtype = subtype.lower()
        if subtype in ["a", "ampv_a", "ampv-a"]:
            return config["references"]["ampv"]["a"]
        elif subtype in ["b", "ampv_b", "ampv-b"]:
            return config["references"]["ampv"]["b"]
        else:
            return config["references"]["ampv"]["a"]
    
    elif virus == "influenza":
        # For influenza, return the segments directory
        return config["references"]["influenza"]["segments_dir"]
    
    return None


def get_primer_bed_for_sample(sample, subtype=None):
    """
    Get the appropriate primer BED file for a sample.
    
    Args:
        sample: Sample ID
        subtype: Detected subtype
    
    Returns:
        Path to primer BED file
    """
    virus = get_virus(sample)
    
    if virus == "ampv":
        if subtype is None:
            subtype_file = f"results/subtype/{sample}_subtype.txt"
            if os.path.exists(subtype_file):
                with open(subtype_file) as f:
                    subtype = f.read().strip().lower()
            else:
                subtype = "a"
        
        subtype = subtype.lower()
        if subtype in ["a", "ampv_a", "ampv-a"]:
            return config["primers"]["primer_files"]["ampv_a"]
        elif subtype in ["b", "ampv_b", "ampv-b"]:
            return config["primers"]["primer_files"]["ampv_b"]
        else:
            return config["primers"]["primer_files"]["ampv_a"]
    
    elif virus == "influenza":
        # Return internal primers for now; segment-specific handling elsewhere
        return config["primers"]["primer_files"]["influenza_internal"]
    
    return None


def get_influenza_segments():
    """Return list of influenza segment names."""
    return ["PB2", "PB1", "PA", "HA", "NP", "NA", "M", "NS"]


def get_detected_platform(sample):
    """
    Get the platform for a sample, handling 'auto' detection.
    
    Args:
        sample: Sample ID
    
    Returns:
        Platform string: 'illumina' or 'nanopore'
    """
    platform = get_platform(sample)
    
    if platform == "auto":
        # Check if detection has been run
        detect_file = f"results/platform/{sample}_platform.txt"
        if os.path.exists(detect_file):
            with open(detect_file) as f:
                return f.read().strip()
        else:
            # Default based on whether R2 exists
            if is_paired(sample):
                return "illumina"
            else:
                return "nanopore"
    
    return platform


def get_threads(rule_name):
    """Get configured thread count for a rule."""
    return config.get("resources", {}).get("threads", {}).get(rule_name, 4)


def get_memory(rule_name):
    """Get configured memory for a rule."""
    default_mem = config.get("resources", {}).get("memory", {}).get("default", "4G")
    return config.get("resources", {}).get("memory", {}).get(rule_name, default_mem)


# Wildcard constraints
wildcard_constraints:
    sample = r"[A-Za-z0-9_-]+",
    segment = r"PB2|PB1|PA|HA|NP|NA|M|NS"
