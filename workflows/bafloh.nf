/*
~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
    IMPORT MODULES / SUBWORKFLOWS / FUNCTIONS
~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
*/
include { paramsSummaryMap       } from 'plugin/nf-schema'
include { paramsSummaryMultiqc   } from '../subworkflows/nf-core/utils_nfcore_pipeline'
include { softwareVersionsToYAML } from '../subworkflows/nf-core/utils_nfcore_pipeline'
include { methodsDescriptionText } from '../subworkflows/local/utils_nfcore_bafloh_pipeline'
include { MULTIQC                } from '../modules/nf-core/multiqc/main'
include { BCFTOOLS_MPILEUP as BCFTOOLS_MPILEUP_GERMLINE } from '../modules/nf-core/bcftools/mpileup/main'
include { BCFTOOLS_MPILEUP as BCFTOOLS_MPILEUP_NORMAL   } from '../modules/nf-core/bcftools/mpileup/main'
include { BCFTOOLS_MPILEUP as BCFTOOLS_MPILEUP_TUMOR    } from '../modules/nf-core/bcftools/mpileup/main'
include { BCFTOOLS_VIEW as BCFTOOLS_VIEW_HET            } from '../modules/nf-core/bcftools/view/main'
include { BCFTOOLS_MERGE                                } from '../modules/nf-core/bcftools/merge/main'
include { BCFTOOLS_QUERY                                } from '../modules/nf-core/bcftools/query/main'
include { ALLELE_COUNTS_TSV                             } from '../modules/local/allele_counts_tsv/main'
include { PLOT_BAF                                      } from '../modules/local/plot_baf/main'
include { EXTRACT_SNPS                                  } from '../modules/local/extract_snps/main'
include { CALCULATE_LOH                                 } from '../modules/local/calculate_loh/main'
include { PLOT_LOH                                      } from '../modules/local/plot_loh/main'

/*
~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
    RUN MAIN WORKFLOW
~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
*/

//
// Find the BAI index next to a BAM, as sample.bai or sample.bam.bai
// Nextflow stages only the BAM, so the index is passed to processes as a separate input
//
def bamIndex(bam) {
    def index = [ bam.resolveSibling(bam.name.replaceFirst(/\.bam$/, '.bai')), bam.resolveSibling("${bam.name}.bai") ]
        .find { candidate -> candidate.exists() }
    if (!index) {
        error("No BAM index found for '${bam}'")
    }
    return index
}

workflow BAFLOH {

    take:
    ch_samplesheet // channel: [ meta, bam ] read in from --input
    fasta          //     path: reference FASTA
    fasta_fai      //     path: reference FASTA index (.fai)
    multiqc_config
    multiqc_logo
    multiqc_methods_description
    outdir

    main:

    def ch_versions = channel.empty()
    def ch_multiqc_files = channel.empty()
    def ch_fasta = channel.value([ [ id: 'fasta' ], file(fasta, checkIfExists: true), file(fasta_fai, checkIfExists: true) ])

    //
    // Pair normal and tumor samples of each patient
    //
    def ch_branched = ch_samplesheet.branch { meta, _bam ->
        normal: meta.status == 0
        tumor:  meta.status == 1
    }
    def ch_normal_by_patient = ch_branched.normal.map { meta, bam -> [ meta.patient, meta, bam ] }
    def ch_tumor_by_patient  = ch_branched.tumor.map  { meta, bam -> [ meta.patient, meta, bam ] }
    def ch_pairs = ch_normal_by_patient
        .join(ch_tumor_by_patient, failOnDuplicate: true, failOnMismatch: true)
        .map { patient, norm_meta, norm_bam, tum_meta, tum_bam ->
            [
                [ id: "${patient}_${tum_meta.sample}", patient: patient, normal_sample: norm_meta.sample, tumor_sample: tum_meta.sample ],
                norm_bam,
                tum_bam
            ]
        }

    //
    // MODULE: Extract SNP allele depths for each pair, one run per contig listed in the reference index
    //
    def ch_chroms = channel.fromPath(fasta_fai, checkIfExists: true)
        .splitCsv(sep: '\t')
        .map { row -> row[0] }
    def ch_pairs_indexed = ch_pairs.map { meta, norm_bam, tum_bam ->
        [ meta, norm_bam, bamIndex(norm_bam), tum_bam, bamIndex(tum_bam) ]
    }
    EXTRACT_SNPS(ch_pairs_indexed.combine(ch_chroms), ch_fasta)

    //
    // MODULE: Calculate per-SNP BAF, LogR, and LOH for each chromosome of each pair
    //
    CALCULATE_LOH(EXTRACT_SNPS.out.tsv)

    //
    // MODULE: Plot LogR and tumor BAF with LOH regions highlighted, one plot per chromosome
    //
    PLOT_LOH(CALCULATE_LOH.out.loh)

/*
    //
    // MODULE: Call variants on the normal sample and keep biallelic heterozygous SNPs
    //
    def ch_germline_in = ch_pairs.map { meta, norm_bam, _tum_bam ->
        [ meta + [ id: "${meta.id}_normal", pair_id: meta.id ], norm_bam, [], [] ]
    }
    BCFTOOLS_MPILEUP_GERMLINE(ch_germline_in, ch_fasta, false)
    BCFTOOLS_VIEW_HET(
        BCFTOOLS_MPILEUP_GERMLINE.out.vcf.map { meta, vcf -> [ meta, vcf, [] ] },
        [], [], []
    )
    def ch_het_sites = BCFTOOLS_VIEW_HET.out.vcf.map { meta, vcf -> [ meta.pair_id, vcf ] }

    //
    // MODULE: Pile up normal and tumor reads at the normal het SNP sites
    //
    def ch_allele_in = ch_pairs
        .map { meta, norm_bam, tum_bam -> [ meta.id, meta, norm_bam, tum_bam ] }
        .join(ch_het_sites)
        .map { _id, meta, norm_bam, tum_bam, het_vcf -> [ meta, norm_bam, tum_bam, het_vcf ] }

    BCFTOOLS_MPILEUP_NORMAL(
        ch_allele_in.map { meta, norm_bam, _tum_bam, het_vcf -> [ meta + [ id: "${meta.id}_normal", pair_id: meta.id ], norm_bam, het_vcf, het_vcf ] },
        ch_fasta,
        false
    )
    BCFTOOLS_MPILEUP_TUMOR(
        ch_allele_in.map { meta, _norm_bam, tum_bam, het_vcf -> [ meta + [ id: "${meta.id}_tumor", pair_id: meta.id ], tum_bam, het_vcf, het_vcf ] },
        ch_fasta,
        false
    )

    //
    // MODULE: Merge normal and tumor pileups into one joint VCF and extract allele depths
    //
    def ch_merge_in = BCFTOOLS_MPILEUP_NORMAL.out.vcf.join(BCFTOOLS_MPILEUP_NORMAL.out.index)
        .mix(BCFTOOLS_MPILEUP_TUMOR.out.vcf.join(BCFTOOLS_MPILEUP_TUMOR.out.index))
        .map { meta, vcf, tbi -> [ meta.pair_id, vcf, tbi ] }
        .groupTuple(size: 2)
        .map { pair_id, vcfs, tbis -> [ [ id: pair_id ], vcfs, tbis, [] ] }
    BCFTOOLS_MERGE(ch_merge_in, ch_fasta)
    BCFTOOLS_QUERY(
        BCFTOOLS_MERGE.out.vcf.map { meta, vcf -> [ meta, vcf, [] ] },
        [], [], []
    )

    //
    // MODULE: Add the header to the allele counts and compute BAF/LOH plots
    //
    ALLELE_COUNTS_TSV(BCFTOOLS_QUERY.out.output)
    PLOT_BAF(ALLELE_COUNTS_TSV.out.tsv)
    ch_versions = ch_versions.mix(ALLELE_COUNTS_TSV.out.versions, PLOT_BAF.out.versions)

    //
    // Collate and save software versions
    //
    def topic_versions = channel.topic("versions")
        .distinct()
        .branch { entry ->
            versions_file: entry instanceof Path
            versions_tuple: true
        }

    def topic_versions_string = topic_versions.versions_tuple
        .map { process, tool, version ->
            [ process[process.lastIndexOf(':')+1..-1], "  ${tool}: ${version}" ]
        }
        .groupTuple(by:0)
        .map { process, tool_versions ->
            tool_versions.unique().sort()
            "${process}:\n${tool_versions.join('\n')}"
        }

    def ch_collated_versions = softwareVersionsToYAML(ch_versions.mix(topic_versions.versions_file))
        .mix(topic_versions_string)
        .collectFile(
            storeDir: "${outdir}/pipeline_info",
            name: 'nf_core_'  +  'bafloh_software_'  + 'mqc_'  + 'versions.yml',
            sort: true,
            newLine: true
        )

    //
    // MODULE: MultiQC
    //
    ch_multiqc_files = ch_multiqc_files.mix(ch_collated_versions)
    def ch_summary_params = paramsSummaryMap(workflow, parameters_schema: "nextflow_schema.json")
    def ch_workflow_summary = channel.value(paramsSummaryMultiqc(ch_summary_params))
    ch_multiqc_files = ch_multiqc_files.mix(ch_workflow_summary.collectFile(name: 'workflow_summary_mqc.yaml'))
    def ch_multiqc_custom_methods_description = multiqc_methods_description
        ? file(multiqc_methods_description, checkIfExists: true)
        : file("${projectDir}/assets/methods_description_template.yml", checkIfExists: true)
    def ch_methods_description = channel.value(methodsDescriptionText(ch_multiqc_custom_methods_description))
    ch_multiqc_files = ch_multiqc_files.mix(ch_methods_description.collectFile(name: 'methods_description_mqc.yaml', sort: true))
    MULTIQC(
        ch_multiqc_files.flatten().collect().map { files ->
            [
                [id: 'bafloh'],
                files,
                multiqc_config
                    ? file(multiqc_config, checkIfExists: true)
                    : file("${projectDir}/assets/multiqc_config.yml", checkIfExists: true),
                multiqc_logo ? file(multiqc_logo, checkIfExists: true) : [],
                [],
                [],
            ]
        }
    )
*/

    emit:
    snps           = EXTRACT_SNPS.out.tsv // channel: [ meta, path(*.snps.tsv) ]
    loh            = CALCULATE_LOH.out.loh // channel: [ meta, path(*.loh.tsv) ]
    loh_plot       = PLOT_LOH.out.plot     // channel: [ meta, path(*.loh_plot.png) ]
    multiqc_report = channel.empty()       // MultiQC is disabled while only EXTRACT_SNPS, CALCULATE_LOH, and PLOT_LOH run
}

/*
~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
    THE END
~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
*/
