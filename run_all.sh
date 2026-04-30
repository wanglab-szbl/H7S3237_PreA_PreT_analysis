#!/usr/bin/env bash
# Master pipeline for H7S3237 PreA/PreT structural analysis.
#
# Part 1 – AF3: Generate H7S3237 proteome structures with AlphaFold3.
#   All 3159 proteins already have AF3 output, so Part 1 will exit immediately
#   with "nothing to run" when outputs are complete.
#
# Part 2 – FoldSeek: Search PreA (P25889) and PreT (P76440) against H7S3237
#   structures and produce a scored hit table + top-100-per-query CIF files.
#
# Usage:
#   bash run_all.sh          # run Part 1 then Part 2
#   bash run_all.sh demo     # run Foldseek demo against included top-100 targets
#   bash run_all.sh af3      # run Part 1 (AF3) only
#   bash run_all.sh foldseek # run Part 2 (FoldSeek) only
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
MODE="${1:-all}"

run_af3() {
    echo "============================================"
    echo " PART 1: AlphaFold3 Structure Generation"
    echo "============================================"
    echo "[1/2] Creating AF3 JSON inputs (skips completed proteins)..."
    python3 "${SCRIPT_DIR}/01_af3/01_split_and_create_json.py"

    echo "[2/2] Running AF3 (skips if all outputs exist)..."
    bash "${SCRIPT_DIR}/01_af3/02_run_af3.sh"
}

run_foldseek() {
    echo "============================================"
    echo " PART 2: FoldSeek PreA/PreT Search"
    echo "============================================"
    echo "[1/3] Fetching PreA (P25889) and PreT (P76440) structures from AFDB..."
    python3 "${SCRIPT_DIR}/02_foldseek/01_fetch_query_structures.py"

    echo "[2/3] Running FoldSeek structure search..."
    bash "${SCRIPT_DIR}/02_foldseek/02_run_foldseek.sh"

    echo "[3/3] Generating scoring table and copying top-100-per-query hits..."
    python3 "${SCRIPT_DIR}/02_foldseek/03_summarize_hits.py"
}

run_demo() {
    echo "============================================"
    echo " DEMO: FoldSeek Search Against Included Top Targets"
    echo "============================================"
    bash "${SCRIPT_DIR}/02_foldseek/run_demo.sh"
}

case "$MODE" in
    demo)
        run_demo
        ;;
    af3)
        run_af3
        ;;
    foldseek)
        run_foldseek
        ;;
    all)
        run_af3
        run_foldseek
        ;;
    *)
        echo "ERROR: Unknown mode '${MODE}'"
        echo "Usage: bash run_all.sh [demo | af3 | foldseek | all]"
        exit 1
        ;;
esac

echo ""
echo "=== Pipeline complete ==="
if [[ "$MODE" == "demo" ]]; then
    echo "  Demo scored table   : ${SCRIPT_DIR}/02_foldseek/demo_output/results/prea_pret_top100_targets_scored.csv"
    echo "  Demo filtered table : ${SCRIPT_DIR}/02_foldseek/demo_output/results/prea_pret_top100_targets_filtered.csv"
else
    echo "  Scored table   : ${SCRIPT_DIR}/02_foldseek/results/prea_pret_hits_scored.csv"
    echo "  Filtered table : ${SCRIPT_DIR}/02_foldseek/results/prea_pret_hits_filtered.csv"
    echo "  Top-100 CIFs   : ${SCRIPT_DIR}/02_foldseek/top100_per_query_hits/"
fi
