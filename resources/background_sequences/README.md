# Background Sequences for Phylogeny
=====================================

Place FASTA files containing background/reference sequences here
to include them in phylogenetic analysis alongside your pipeline-generated
consensus sequences.

## File Format

- Files should have `.fasta` or `.fa` extension
- Standard FASTA format with unique sequence headers
- Sequences should be of the same virus type as your samples

## Example

```
>Reference_Strain_A_2023
ATGCGATCGATCG...
>Vaccine_Strain_B
ATGCGATCGATCG...
```

## Usage

1. Add your background FASTA files to this directory
2. Enable in config.yaml:
   ```yaml
   phylogeny:
     include_background: true
     background_dir: "resources/background_sequences/"
   ```
3. Run the pipeline - sequences will be included in alignment and tree building
