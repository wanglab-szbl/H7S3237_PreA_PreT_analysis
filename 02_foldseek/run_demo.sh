#!/usr/bin/env bash
# Demo: search PreA/PreT against the included top-100-per-query AF3 target set.
# This keeps the package runnable without the full 3159-structure AF3 directory.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DEMO_DIR="${SCRIPT_DIR}/demo_output"
TARGET_LIBRARY="${SCRIPT_DIR}/top100_per_query_hits"

if [[ ! -d "$TARGET_LIBRARY" ]]; then
    echo "ERROR: Demo target library not found: ${TARGET_LIBRARY}"
    exit 1
fi

echo "[DEMO] Target library: ${TARGET_LIBRARY}"
echo "[DEMO] Output dir    : ${DEMO_DIR}"

mkdir -p "${DEMO_DIR}/results"

TARGET_CIF_SOURCE_DIR="$TARGET_LIBRARY" \
TARGET_LINK_DIR="${DEMO_DIR}/target_cifs" \
RESULTS_DIR="${DEMO_DIR}/results" \
TMP_DIR="${DEMO_DIR}/tmp" \
RAW_HITS="${DEMO_DIR}/results/prea_pret_vs_top100_targets_raw.tsv" \
THREADS="${THREADS:-4}" \
bash "${SCRIPT_DIR}/02_run_foldseek.sh"

python3 "${SCRIPT_DIR}/03_summarize_hits.py" \
    --raw-hits "${DEMO_DIR}/results/prea_pret_vs_top100_targets_raw.tsv" \
    --output-csv "${DEMO_DIR}/results/prea_pret_top100_targets_scored.csv" \
    --filtered-csv "${DEMO_DIR}/results/prea_pret_top100_targets_filtered.csv" \
    --top100-dir "${DEMO_DIR}/top20_per_query_hits" \
    --source-cif-dir "$TARGET_LIBRARY" \
    --top-n 20

echo ""
echo "[DEMO] Complete."
echo "[DEMO] Scored table  : ${DEMO_DIR}/results/prea_pret_top100_targets_scored.csv"
echo "[DEMO] Filtered table: ${DEMO_DIR}/results/prea_pret_top100_targets_filtered.csv"
