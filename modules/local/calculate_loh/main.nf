process CALCULATE_LOH {
    tag "${meta.id}:${snps.name - '.snps.tsv'}"
    label 'process_single'

    container 'docker.io/bafloh/calculate_loh:0.1.0'

    input:
    tuple val(meta), path(snps)

    output:
    tuple val(meta), path("*.loh.tsv"), emit: loh
    tuple val("${task.process}"), val('python'), eval("python3 --version | sed 's/Python //g'"), topic: versions, emit: versions_python
    tuple val("${task.process}"), val('pandas'), eval("python3 -c 'import pandas; print(pandas.__version__)'"), topic: versions, emit: versions_pandas

    when:
    task.ext.when == null || task.ext.when

    script:
    def args = task.ext.args ?: ''
    def prefix = task.ext.prefix ?: "${snps.name - '.snps.tsv'}"
    """
    calculate_loh.py \\
        --input ${snps} \\
        --output ${prefix}.loh.tsv \\
        ${args}
    """

    stub:
    def prefix = task.ext.prefix ?: "${snps.name - '.snps.tsv'}"
    """
    touch ${prefix}.loh.tsv
    """
}
