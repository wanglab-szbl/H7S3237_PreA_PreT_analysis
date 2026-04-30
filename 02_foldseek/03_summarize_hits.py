#!/usr/bin/env python3
"""
Parse FoldSeek results for PreA/PreT vs H7S3237, generate scoring tables,
and copy top-100-per-query hit structures to top100_per_query_hits/.

Output files:
  results/prea_pret_hits_scored.csv    - exhaustive ranked table (all 3159 targets)
  results/prea_pret_hits_filtered.csv  - significant hits only (evalue<=1e-3,
                                         aln_length>=100, bitscore>=100)
  top100_per_query_hits/               - CIF files for top 100 per query (union)

NOTE: The scored CSV is an exhaustive ranking; the search used --exhaustive-search
with -e 1000, so low-scoring rows are NOT meaningful structural homologs.
Use prea_pret_hits_filtered.csv for significant hits only.
"""

from __future__ import annotations

import argparse
import shutil
from pathlib import Path

import pandas as pd

SCRIPT_DIR = Path(__file__).parent
RAW_HITS    = SCRIPT_DIR / "results" / "prea_pret_vs_h7s3237_raw.tsv"
SCORED_CSV  = SCRIPT_DIR / "results" / "prea_pret_hits_scored.csv"
FILTERED_CSV = SCRIPT_DIR / "results" / "prea_pret_hits_filtered.csv"
TOP100_DIR  = SCRIPT_DIR / "top100_per_query_hits"
AF3_OUTPUT_DIR = Path("/home/DATA_1/cursor-work/H7S3237/H7S3237_protein/H7S3237_protein_AF3_output")

COLUMNS = [
    "query", "target", "fident", "alnlen", "mismatch", "gapopen",
    "qstart", "qend", "tstart", "tend", "evalue", "bits_score",
]

QUERY_LABEL = {
    "PreA_P25889": "PreA (P25889, E. coli K-12)",
    "PreT_P76440": "PreT (P76440, E. coli K-12)",
}

# Significance filter thresholds
FILTER_EVALUE   = 1e-3
FILTER_ALNLEN   = 100
FILTER_BITSCORE = 100


def clean_name(name: str) -> str:
    """Extract protein ID from foldseek names like cbnadfgb_00001_model.cif."""
    for ext in (".cif", ".pdb"):
        if name.endswith(ext):
            name = name[: -len(ext)]
    name = name.removesuffix("_model")
    for sep in ("_seed-", "_sample-"):
        idx = name.find(sep)
        if idx != -1:
            name = name[:idx]
    return name


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--raw-hits",     type=Path, default=RAW_HITS)
    parser.add_argument("--output-csv",   type=Path, default=SCORED_CSV)
    parser.add_argument("--filtered-csv", type=Path, default=FILTERED_CSV)
    parser.add_argument("--top100-dir",   type=Path, default=TOP100_DIR)
    parser.add_argument("--af3-dir",      type=Path, default=AF3_OUTPUT_DIR)
    parser.add_argument(
        "--source-cif-dir",
        type=Path,
        default=None,
        help="Optional flat directory containing {protein_id}_model.cif files",
    )
    parser.add_argument("--top-n",        type=int,  default=100)
    args = parser.parse_args()

    if not args.raw_hits.exists():
        raise SystemExit(
            f"Raw hits file not found: {args.raw_hits}\nRun 02_run_foldseek.sh first."
        )

    df = pd.read_csv(args.raw_hits, sep="\t", header=None, names=COLUMNS)
    print(f"Loaded {len(df)} raw hits from {args.raw_hits.name}")

    df["query_clean"]  = df["query"].apply(clean_name)
    df["target_clean"] = df["target"].apply(clean_name)

    # Keep best hit per (query, target) pair
    df_dedup = (
        df.sort_values("bits_score", ascending=False)
          .drop_duplicates(subset=["query_clean", "target_clean"])
          .reset_index(drop=True)
    )
    print(f"After deduplication: {len(df_dedup)} unique (query, target) pairs")

    df_dedup = df_dedup.sort_values(["query_clean", "bits_score"], ascending=[True, False])
    df_dedup["rank"] = df_dedup.groupby("query_clean").cumcount() + 1

    df_dedup["query_label"] = df_dedup["query_clean"].map(
        lambda q: next((v for k, v in QUERY_LABEL.items() if k.lower() in q.lower()), q)
    )

    out_cols = [
        "rank", "query_label", "query_clean", "target_clean",
        "fident", "alnlen", "mismatch", "evalue", "bits_score",
        "qstart", "qend", "tstart", "tend",
    ]
    df_out = df_dedup[out_cols].rename(columns={
        "query_clean":  "query_id",
        "target_clean": "target_protein",
        "fident":       "seq_identity",
        "alnlen":       "aln_length",
        "bits_score":   "bitscore",
    })

    args.output_csv.parent.mkdir(parents=True, exist_ok=True)
    df_out.to_csv(args.output_csv, index=False)
    print(f"Scored table saved : {args.output_csv}  ({len(df_out)} rows)")

    # Filtered table (significant hits only)
    df_filtered = df_out[
        (df_out["evalue"]     <= FILTER_EVALUE) &
        (df_out["aln_length"] >= FILTER_ALNLEN) &
        (df_out["bitscore"]   >= FILTER_BITSCORE)
    ].copy()
    df_filtered.to_csv(args.filtered_csv, index=False)
    print(f"Filtered table saved: {args.filtered_csv}  ({len(df_filtered)} rows)")
    print(f"  Filter: evalue<={FILTER_EVALUE}, aln_length>={FILTER_ALNLEN}, bitscore>={FILTER_BITSCORE}")

    # Print top 20 per query (from scored table)
    for qid, grp in df_out.groupby("query_id"):
        print(f"\n--- Top 20 hits for {qid} (exhaustive ranking) ---")
        print(grp.head(20).to_string(index=False))

    # Copy top-N CIF files (union of top-N per query)
    args.top100_dir.mkdir(parents=True, exist_ok=True)
    for old_cif in args.top100_dir.glob("*.cif"):
        old_cif.unlink()
    top_targets = (
        df_dedup[df_dedup["rank"] <= args.top_n]["target_clean"].unique()
    )

    copied = 0
    missing = 0
    for protein_id in top_targets:
        if args.source_cif_dir:
            cif_src = args.source_cif_dir / f"{protein_id}_model.cif"
        else:
            cif_src = args.af3_dir / protein_id / f"{protein_id}_model.cif"
        if cif_src.exists():
            shutil.copy2(cif_src, args.top100_dir / f"{protein_id}_model.cif")
            copied += 1
        else:
            print(f"  WARNING: CIF not found for {protein_id}")
            missing += 1

    print(
        f"\nTop-{args.top_n}-per-query structures: "
        f"{copied} copied, {missing} missing -> {args.top100_dir}"
    )
    print(
        f"  (Union of top {args.top_n} per query = {len(top_targets)} unique targets)"
    )


if __name__ == "__main__":
    main()
