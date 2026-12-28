process PLOT_LOH {
    tag "${meta.id}:${loh.name - '.loh.tsv'}"
    label 'process_single'

    container 'docker.io/bafloh/plot_loh:0.1.0'

    input:
    tuple val(meta), path(loh)

    output:
    tuple val(meta), path("*.loh_plot.png"), emit: plot
    tuple val("${task.process}"), val('python'), eval("python3 --version | sed 's/Python //g'"), topic: versions, emit: versions_python
    tuple val("${task.process}"), val('matplotlib'), eval("python3 -c 'import matplotlib; print(matplotlib.__version__)'"), topic: versions, emit: versions_matplotlib

    when:
    task.ext.when == null || task.ext.when

    script:
    def args = task.ext.args ?: ''
    def prefix = task.ext.prefix ?: "${loh.name - '.loh.tsv'}"
    // Title from the sample sheet, e.g. "HCC1395 vs HCC1395BL: chr8"
    def chrom = prefix - "${meta.id}."
    def title = "${meta.tumor_sample} vs ${meta.normal_sample}: ${chrom}"
    """
    plot_loh.py \\
        --input ${loh} \\
        --output ${prefix}.loh_plot.png \\
        --title "${title}" \\
        ${args}
    """

    stub:
    def prefix = task.ext.prefix ?: "${loh.name - '.loh.tsv'}"
    """
    touch ${prefix}.loh_plot.png
    """
}
