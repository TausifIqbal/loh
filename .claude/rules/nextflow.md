---
paths:
  - "**/*.nf"
  - "**/*.groovy"
---

# Nextflow rules

## Versions

- Nextflow DSL2.

## Directory structure

This repo follows the nf-core layout:

```text
bafloh/
├── main.nf                       # Pipeline entry point
├── nextflow.config               # Pipeline configuration
├── conf/                         # Profiles and per-module config (e.g. modules.config)
├── workflows/                    # Named workflows (e.g. bafloh.nf)
├── subworkflows/                 # local/ and nf-core/ subworkflows
├── modules/                      # local/ and nf-core/ process definitions
└── tests/                        # nf-test suite definitions (*.nf.test)
```

## Naming conventions

| Element | Convention | Example |
|---|---|---|
| Process names | UPPER_CASE | `EXTRACT_SNPS`, `CALCULATE_LOH`, `PLOT_LOH` |
| Subworkflow names | UPPER_CASE | `RUN_AND_EVALUATE` |

## Process conventions

- Each process has `container`, `label`, `input`, `output`, and `script` blocks, plus a `stub:` block that creates the declared outputs.
- Publishing is configured in `conf/modules.config` (`publishDir`), not inside the process.
- Reference tool binaries by name (they are on `PATH` inside the container).

## Testing

- nf-test files use the `.nf.test` extension.
- Pipeline-level tests live in `tests/`.
