# Workflow

The nf-core/bafloh pipeline validates the input samplesheet, pairs normal and tumor BAM files by patient, calculates allele-depth-based BAF/LOH results, and creates a MultiQC report.

```mermaid
flowchart TD
    INPUT[Input samplesheet<br/>BAM paths and metadata]
    REF[Reference FASTA<br/>and FAI index]

    subgraph INIT["Pipeline initialisation"]
        VALIDATE[Validate parameters<br/>and BAM indexes]
        PAIR_INPUT[Create samplesheet channel<br/>meta and BAM]
    end

    INPUT --> VALIDATE --> PAIR_INPUT

    subgraph ANALYSIS["BAFLOH analysis workflow"]
        SPLIT{Split by sample status}
        NORMAL[Normal samples<br/>status = 0]
        TUMOR[Tumor samples<br/>status = 1]
        JOIN[Join normal and tumor<br/>by patient]
        GERMLINE[BCFtools mpileup<br/>normal sample]
        HET[BCFtools view<br/>biallelic heterozygous SNPs]
        M_NORMAL[BCFtools mpileup<br/>normal at heterozygous sites]
        M_TUMOR[BCFtools mpileup<br/>tumor at heterozygous sites]
        MERGE[BCFtools merge<br/>normal and tumor pileups]
        QUERY[BCFtools query<br/>extract allele depths]
        COUNTS[ALLELE_COUNTS_TSV<br/>add header and normalize counts]
        PLOT[PLOT_BAF<br/>BAF and LOH plots]
    end

    PAIR_INPUT --> SPLIT
    SPLIT --> NORMAL
    SPLIT --> TUMOR
    NORMAL --> JOIN
    TUMOR --> JOIN

    JOIN --> GERMLINE
    REF --> GERMLINE
    GERMLINE --> HET
    HET --> M_NORMAL
    HET --> M_TUMOR
    JOIN --> M_NORMAL
    JOIN --> M_TUMOR
    REF --> M_NORMAL
    REF --> M_TUMOR

    M_NORMAL --> MERGE
    M_TUMOR --> MERGE
    REF --> MERGE
    MERGE --> QUERY
    QUERY --> COUNTS
    COUNTS --> PLOT

    subgraph REPORT["Reporting"]
        VERSIONS[Collate software versions]
        SUMMARY[Workflow parameter summary]
        METHODS[Methods description]
        MULTIQC[MultiQC report]
    end

    COUNTS --> VERSIONS
    PLOT --> VERSIONS
    VERSIONS --> MULTIQC
    SUMMARY --> MULTIQC
    METHODS --> MULTIQC

    MULTIQC --> COMPLETE[Pipeline completion<br/>email and summary]
```

## Main analysis stages

1. **Initialisation:** validate parameters, required reference files, and BAM indexes, then create the samplesheet channel.
2. **Pairing:** split samples into normal and tumor groups and join them by patient.
3. **Heterozygous-site discovery:** call variants in the normal sample and retain biallelic heterozygous SNPs.
4. **Allele counting:** pile up normal and tumor reads at the heterozygous sites, merge the results, and extract allele depths.
5. **BAF and LOH analysis:** generate the allele-count table and BAF/LOH plots.
6. **Reporting:** collate software versions and workflow metadata into a MultiQC report, then run completion handling.
