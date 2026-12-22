/*
~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
    IMPORT MODULES / SUBWORKFLOWS / FUNCTIONS
~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
*/
include { EXTRACT_SNPS } from '../modules/local/extract_snps/main'
include { CALCULATE_LOH } from '../modules/local/calculate_loh/main'
include { PLOT_LOH      } from '../modules/local/plot_loh/main'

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
    outdir

    main:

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

    emit:
    snps           = EXTRACT_SNPS.out.tsv  // channel: [ meta, path(*.snps.tsv) ]
    loh            = CALCULATE_LOH.out.loh // channel: [ meta, path(*.loh.tsv) ]
    loh_plot       = PLOT_LOH.out.plot     // channel: [ meta, path(*.loh_plot.png) ]
    multiqc_report = channel.empty()       // MultiQC is not run by this workflow yet
}

/*
~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
    THE END
~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
*/
