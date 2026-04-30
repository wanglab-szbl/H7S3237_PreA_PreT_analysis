#!/usr/bin/env bash
# FoldSeek search: PreA (P25889) and PreT (P76440) vs. all H7S3237 AF3 structures.
#
# Steps:
#   1. Collect target CIF files (best model per protein from AF3 output)
#   2. Build foldseek databases for queries and targets
#   3. Run foldseek easy-search
#   4. Write raw TSV results
#
# Prerequisites:
#   - Run 01_fetch_query_structures.py to populate queries/
#   - AF3 outputs at AF3_OUTPUT_DIR must contain *_model.cif files
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
FOLDSEEK="${FOLDSEEK:-/home/DATA_2/hujiameng/mybin/foldseek}"
THREADS="${THREADS:-16}"

QUERY_DIR="${QUERY_DIR:-${SCRIPT_DIR}/queries}"
TARGET_LINK_DIR="${TARGET_LINK_DIR:-${SCRIPT_DIR}/target_cifs}"
DB_DIR="${DB_DIR:-${SCRIPT_DIR}/target_db}"
RESULTS_DIR="${RESULTS_DIR:-${SCRIPT_DIR}/results}"
TMP_DIR="${TMP_DIR:-${SCRIPT_DIR}/tmp}"
AF3_OUTPUT_DIR="${AF3_OUTPUT_DIR:-/home/DATA_1/cursor-work/H7S3237/H7S3237_protein/H7S3237_protein_AF3_output}"
TARGET_CIF_SOURCE_DIR="${TARGET_CIF_SOURCE_DIR:-}"

RAW_HITS="${RAW_HITS:-${RESULTS_DIR}/prea_pret_vs_h7s3237_raw.tsv}"

mkdir -p "$TARGET_LINK_DIR" "$DB_DIR" "$RESULTS_DIR" "$TMP_DIR"

if [[ ! -x "$FOLDSEEK" ]]; then
    echo "ERROR: Foldseek executable not found or not executable: ${FOLDSEEK}"
    echo "Set FOLDSEEK=/path/to/foldseek and rerun."
    exit 1
fi
if [[ ! -d "$QUERY_DIR" ]]; then
    echo "ERROR: Query directory not found: ${QUERY_DIR}"
    echo "Run 01_fetch_query_structures.py first."
    exit 1
fi
if [[ -z "$TARGET_CIF_SOURCE_DIR" && ! -d "$AF3_OUTPUT_DIR" ]]; then
    echo "ERROR: AF3 output directory not found: ${AF3_OUTPUT_DIR}"
    echo "Set AF3_OUTPUT_DIR=/path/to/full_af3_outputs or TARGET_CIF_SOURCE_DIR=/path/to/flat_cif_library."
    exit 1
fi
shopt -s nullglob
query_cifs=("${QUERY_DIR}"/*.cif)
if [ ${#query_cifs[@]} -eq 0 ]; then
    echo "ERROR: No query CIF files found in ${QUERY_DIR}"
    echo "Run 01_fetch_query_structures.py first."
    exit 1
fi

echo "=== Step 1: Collecting target CIF files ==="
find "$TARGET_LINK_DIR" -maxdepth 1 -type l -delete
find "$TARGET_LINK_DIR" -maxdepth 1 -type f -name '*.cif' -delete
count=0
if [[ -n "$TARGET_CIF_SOURCE_DIR" ]]; then
    if [[ ! -d "$TARGET_CIF_SOURCE_DIR" ]]; then
        echo "ERROR: TARGET_CIF_SOURCE_DIR does not exist: ${TARGET_CIF_SOURCE_DIR}"
        exit 1
    fi
    for cif in "${TARGET_CIF_SOURCE_DIR}"/*.cif; do
        [[ -f "$cif" ]] || continue
        ln -sf "$(realpath "$cif")" "${TARGET_LINK_DIR}/$(basename "$cif")" 2>/dev/null || \
            cp "$cif" "${TARGET_LINK_DIR}/$(basename "$cif")"
        ((count++)) || true
    done
else
    # Use the top-ranking model CIF (*_model.cif) for each protein
    for protein_dir in "${AF3_OUTPUT_DIR}"/*/; do
        protein_id="$(basename "$protein_dir")"
        cif="${protein_dir}${protein_id}_model.cif"
        if [[ -f "$cif" ]]; then
            ln -sf "$(realpath "$cif")" "${TARGET_LINK_DIR}/${protein_id}_model.cif" 2>/dev/null || \
                cp "$cif" "${TARGET_LINK_DIR}/${protein_id}_model.cif"
            ((count++)) || true
        fi
    done
fi
echo "  Collected ${count} target CIF files -> ${TARGET_LINK_DIR}"
if [[ "$count" -eq 0 ]]; then
    echo "ERROR: No AF3 target CIFs found under ${AF3_OUTPUT_DIR}"
    exit 1
fi

echo ""
echo "=== Step 2: Running FoldSeek easy-search ==="
echo "  Query : ${QUERY_DIR}/*.cif"
echo "  Target: ${TARGET_LINK_DIR}"
echo "  Output: ${RAW_HITS}"
echo "  Threads: ${THREADS}"
echo ""

"$FOLDSEEK" easy-search \
    "${QUERY_DIR}" \
    "${TARGET_LINK_DIR}" \
    "${RAW_HITS}" \
    "${TMP_DIR}" \
    --format-output "query,target,fident,alnlen,mismatch,gapopen,qstart,qend,tstart,tend,evalue,bits" \
    --exhaustive-search \
    -e 1000 \
    --threads "$THREADS" \
    -v 2

echo ""
echo "=== FoldSeek Search Complete ==="
echo "  Raw results: ${RAW_HITS}"
echo "  Run 03_summarize_hits.py to generate scoring table and top-100-per-query structures."
