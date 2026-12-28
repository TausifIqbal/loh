# Current workflow

This page shows the steps that run right now. The BCFtools germline, pileup, and merge steps, the software-version collation, and MultiQC are not part of the active workflow and are not shown in this diagram.

```mermaid
flowchart TD
    SS["Samplesheet<br/>(--input)"]
    REF["Reference FASTA<br/>(--fasta, --fasta_fai)"]

    INIT["PIPELINE_INITIALISATION<br/>validate params and BAM indexes"]
    SS --> INIT

    subgraph BAFLOH["BAFLOH workflow"]
        direction TB
        BRANCH["Split by status<br/>0 = normal, 1 = tumor"]
        PAIR["Join by patient<br/>one pair per patient"]
        BAI["Resolve BAI index<br/>for normal and tumor BAM"]
        CHROM["Read contig names<br/>from FAI index"]
        COMBINE["Combine each pair<br/>with each contig"]
        SNPS["EXTRACT_SNPS<br/>bcftools mpileup, call, view, query<br/>one run per pair and contig"]
        LOH["CALCULATE_LOH<br/>het SNP filter, BAF, LogR, rolling LOH<br/>one run per pair and contig"]
        PLOT["PLOT_LOH<br/>LogR and BAF plot with LOH regions<br/>one run per pair and contig"]

        BRANCH --> PAIR --> BAI --> COMBINE
        CHROM --> COMBINE
        COMBINE --> SNPS --> LOH --> PLOT
    end

    INIT --> BRANCH
    REF --> CHROM
    REF --> SNPS

    SNPS --> OUT_SNPS[("4_snps/*.snps.tsv")]
    LOH --> OUT_LOH[("5_loh/*.loh.tsv")]
    PLOT --> OUT_PLOT[("6_loh_plots/*.loh_plot.png")]
```

## Steps

| Step | Input | Output | Container |
|---|---|---|---|
| `PIPELINE_INITIALISATION` | samplesheet, parameters | validated samplesheet | nf-core subworkflow |
| Pairing | samplesheet | normal and tumor BAMs per patient | none |
| `EXTRACT_SNPS` | normal and tumor BAM with index, one contig | `<pair>.<chrom>.snps.tsv` (`CHROM POS n_ref n_alt t_ref t_alt`) | `bcftools-local:latest` |
| `CALCULATE_LOH` | SNP TSV | `<pair>.<chrom>.loh.tsv` (per-SNP BAF, LogR, LOH flag) | `docker.io/bafloh/calculate_loh:0.1.0` |
| `PLOT_LOH` | LOH TSV | `<pair>.<chrom>.loh_plot.png`, titled `tumor vs normal: chrom` | `docker.io/bafloh/plot_loh:0.1.0` |

The output directories are set in `conf/modules.config`. `EXTRACT_SNPS` and `CALCULATE_LOH` each run once per pair and contig, so `chr8` is the only contig for the current test data.
