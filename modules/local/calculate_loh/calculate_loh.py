#!/usr/bin/env python3
"""Calculate per-SNP BAF, depth-normalized LogR, and LOH calls for one chromosome.

Input is the TSV produced by EXTRACT_SNPS with the header:
CHROM POS n_ref n_alt t_ref t_alt

Keeps germline heterozygous SNPs (normal BAF between 0.35 and 0.65), adds the
per-SNP values, and writes them to the output TSV with a rolling-median
segment mBAF and LogR and an LOH flag.
"""

from __future__ import annotations

import argparse
import logging
from pathlib import Path

import numpy as np
import pandas as pd

logger = logging.getLogger(__name__)

HET_MIN = 0.35
HET_MAX = 0.65
MBAF_HALF_LINE = 0.5
LOH_THRESHOLD = 0.85
PSEUDOCOUNT = 1e-5


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--input", required=True, type=Path, help="SNP depth TSV from EXTRACT_SNPS")
    parser.add_argument("--output", required=True, type=Path, help="Output TSV with per-SNP values")
    parser.add_argument(
        "--window-snps",
        type=int,
        default=10,
        help="Number of neighbouring SNPs in the rolling median window (default: %(default)s)",
    )
    return parser.parse_args()


def calculate_loh(df: pd.DataFrame, window_snps: int) -> pd.DataFrame:
    df = df.sort_values(["CHROM", "POS"]).copy()

    df["n_dp"] = df["n_ref"] + df["n_alt"]
    df["t_dp"] = df["t_ref"] + df["t_alt"]
    df["normal_BAF"] = df["n_alt"] / df["n_dp"]
    df["tumor_BAF"] = df["t_alt"] / df["t_dp"]

    # Keep clean germline heterozygous SNPs (normal BAF between 0.35 and 0.65)
    df = df[(df["normal_BAF"] >= HET_MIN) & (df["normal_BAF"] <= HET_MAX)].copy()

    # Calculate depth-normalized LogR
    norm_factor = df["t_dp"].median() / df["n_dp"].median()
    df["logR"] = np.log2((df["t_dp"] + PSEUDOCOUNT) / (df["n_dp"] * norm_factor + PSEUDOCOUNT))
    df["mBAF"] = np.where(df["tumor_BAF"] >= MBAF_HALF_LINE, df["tumor_BAF"], 1.0 - df["tumor_BAF"])

    df["seg_mBAF"] = df["mBAF"].rolling(window_snps, min_periods=1, center=True).median()
    df["seg_LogR"] = df["logR"].rolling(window_snps, min_periods=1, center=True).median()
    df["LOH"] = df["seg_mBAF"] > LOH_THRESHOLD

    return df


def main() -> None:
    args = parse_args()
    logging.basicConfig(level=logging.INFO, format="%(levelname)s: %(message)s")

    df = pd.read_csv(args.input, sep="\t")
    logger.info("Read %d SNPs from %s", len(df), args.input)

    result = calculate_loh(df, args.window_snps)
    logger.info("Kept %d heterozygous SNPs, %d flagged as LOH", len(result), int(result["LOH"].sum()))

    result.to_csv(args.output, sep="\t", index=False)


if __name__ == "__main__":
    main()
