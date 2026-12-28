process EXTRACT_SNPS {
    tag "${meta.id}:${chrom}"
    label 'process_single'

    // Local image built from modules/local/bcftools/Dockerfile
    container "bcftools-local:latest"

    input:
    tuple val(meta), path(normal_bam), path(normal_bai), path(tumor_bam), path(tumor_bai), val(chrom)
    tuple val(meta_ref), path(fasta), path(fai)

    output:
    tuple val(meta), path("*.snps.tsv"), emit: tsv
    tuple val("${task.process}"), val('bcftools'), eval("bcftools --version | sed '1!d; s/^.*bcftools //'"), topic: versions, emit: versions_bcftools

    when:
    task.ext.when == null || task.ext.when

    script:
    def prefix = task.ext.prefix ?: "${meta.id}.${chrom}"
    """
    set -o pipefail

    printf 'CHROM\\tPOS\\tn_ref\\tn_alt\\tt_ref\\tt_alt\\n' > ${prefix}.snps.tsv

    bcftools mpileup -f ${fasta} -r ${chrom} -q 20 -Q 20 -a FORMAT/AD,FORMAT/DP ${normal_bam} ${tumor_bam} \\
        | bcftools call -m -v -Ou \\
        | bcftools view -v snps -i 'GT[0]="0/1" && FORMAT/DP[0]>=20 && FORMAT/DP[1]>=20' \\
        | bcftools query -f '%CHROM\\t%POS[\\t%AD{0}\\t%AD{1}]\\n' \\
        >> ${prefix}.snps.tsv
    """

    stub:
    def prefix = task.ext.prefix ?: "${meta.id}.${chrom}"
    """
    printf 'CHROM\\tPOS\\tn_ref\\tn_alt\\tt_ref\\tt_alt\\n' > ${prefix}.snps.tsv
    """
}
