#!/usr/bin/env python3
"""Plot LogR and tumor BAF along a chromosome, with LOH regions highlighted.

Input is the per-SNP TSV produced by CALCULATE_LOH. Writes one PNG with two tracks:
LogR (top) and tumor BAF with LOH SNPs shaded (bottom).
"""

from __future__ import annotations

import argparse
import logging
from pathlib import Path

import matplotlib

matplotlib.use("Agg")

import matplotlib.pyplot as plt  # noqa: E402
import pandas as pd  # noqa: E402

logger = logging.getLogger(__name__)

DEFAULT_TITLE = "HCC1395 vs HCC1395BL (chr8 via bcftools): 8p LOH vs 8q Copy Gain"
DEFAULT_CENTROMERE_MB = 45.0
LOGR_YLIM = (-2.5, 2.0)
BAF_YLIM = (-0.05, 1.05)
LOH_SHADE_STEP = 10
LOH_SHADE_HALF_WIDTH_MB = 0.15


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--input", required=True, type=Path, help="Per-SNP TSV from CALCULATE_LOH")
    parser.add_argument("--output", required=True, type=Path, help="Output PNG")
    parser.add_argument("--title", default=DEFAULT_TITLE, help="Plot title")
    parser.add_argument(
        "--centromere-mb",
        type=float,
        default=DEFAULT_CENTROMERE_MB,
        help="Centromere position in Mb, drawn as a vertical line (default: %(default)s)",
    )
    return parser.parse_args()


def plot_loh(df: pd.DataFrame, out_png: Path, title: str, centromere_mb: float) -> None:
    df = df.assign(pos=df["POS"])

    fig, (ax1, ax2) = plt.subplots(2, 1, figsize=(14, 7), sharex=True)
    # Top Track: LogR
    ax1.scatter(df["pos"] / 1e6, df["logR"], s=2, alpha=0.2, color="#3b6998", label="Raw SNP LogR")
    ax1.plot(df["pos"] / 1e6, df["seg_LogR"], color="#e63946", lw=1.8, label="Smoothed LogR")
    ax1.axhline(0, color="black", ls="--", lw=0.8)
    ax1.axvline(centromere_mb, color="#555555", ls=":", lw=1.2, label=f"Centromere (~{centromere_mb:g} Mb)")
    ax1.set_ylabel("LogR (log2 depth ratio)")
    ax1.set_ylim(*LOGR_YLIM)
    ax1.legend(loc="upper left")
    ax1.set_title(title, fontsize=13, fontweight="bold")

    # Bottom Track: BAF with LOH highlighted
    ax2.scatter(df["pos"] / 1e6, df["tumor_BAF"], s=2, alpha=0.3, color="#1d8a7e", label="Tumor BAF")
    for pos_mb in df.loc[df["LOH"], "pos"].iloc[::LOH_SHADE_STEP] / 1e6:
        ax2.axvspan(pos_mb - LOH_SHADE_HALF_WIDTH_MB, pos_mb + LOH_SHADE_HALF_WIDTH_MB, color="#ffcccc", alpha=0.25, lw=0)
    ax2.axhline(0.5, color="black", ls="--", lw=0.8)
    ax2.axvline(centromere_mb, color="#555555", ls=":", lw=1.2)
    ax2.set_ylabel("B-Allele Frequency (BAF)")
    ax2.set_xlabel("Chromosome 8 Position (Mb)")
    ax2.set_ylim(*BAF_YLIM)
    ax2.legend(loc="upper left")

    for ax in (ax1, ax2):
        ax.grid(axis="y", alpha=0.25)

    plt.tight_layout()
    plt.savefig(out_png, dpi=200)
    plt.close(fig)
    print(f"Saved plot to {out_png}")


def main() -> None:
    args = parse_args()
    logging.basicConfig(level=logging.INFO, format="%(levelname)s: %(message)s")

    df = pd.read_csv(args.input, sep="\t")
    logger.info("Read %d SNPs from %s", len(df), args.input)

    plot_loh(df, args.output, args.title, args.centromere_mb)


if __name__ == "__main__":
    main()
