#!/usr/bin/env bash
# Run AlphaFold3 for all JSON inputs in json_inputs/.
# Skips proteins whose output directory already contains *_model.cif.
# If json_inputs/ is empty (all AF3 outputs already exist), exits successfully.
#
# Usage:
#   bash 02_run_af3.sh          # normal run
#   bash 02_run_af3.sh --force  # rerun even if output exists
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
JSON_DIR="${SCRIPT_DIR}/json_inputs"
AF3_SCRIPT="/md/alphafold3/run_alphafold.py"
MODEL_DIR="/md/alphafold3"
DB_DIR="/home/DATA_0/AlphaFold3_Databases"
OUTPUT_DIR="/home/DATA_1/cursor-work/H7S3237/H7S3237_protein/H7S3237_protein_AF3_output"
LOG_FILE="${SCRIPT_DIR}/logs/run_af3_$(date +%Y%m%d_%H%M%S).log"
FORCE="${1:-}"

mkdir -p "${SCRIPT_DIR}/logs"

# If there are no pending JSON inputs, AF3 does not need to be initialized.
# This is the expected state when all 3159 H7S3237 proteins have already been
# predicted.
shopt -s nullglob
json_files=("${JSON_DIR}"/*.json)
if [ ${#json_files[@]} -eq 0 ]; then
    echo "=== AF3 Run Start: $(date) ===" | tee -a "$LOG_FILE"
    echo "  JSON input dir : ${JSON_DIR}" | tee -a "$LOG_FILE"
    echo "  AF3 output dir : ${OUTPUT_DIR}" | tee -a "$LOG_FILE"
    echo "[INFO] No JSON files in ${JSON_DIR}." | tee -a "$LOG_FILE"
    echo "[INFO] All AF3 outputs already exist or no proteins are pending; nothing to run." | tee -a "$LOG_FILE"
    echo "=== AF3 Run End (nothing to do): $(date) ===" | tee -a "$LOG_FILE"
    exit 0
fi

# --- Environment setup ---
# Try to source conda from known locations; fall back to plain `source activate`.
CONDA_BASES=(
    "/md/miniconda3"
    "/home/csy/anaconda3"
    "/home/DATA_1/csy/software/miniforge3"
    "/home/DATA_2/xiaofang/software/miniforge3"
)
CONDA_ACTIVATED=0
if command -v conda >/dev/null 2>&1; then
    CONDA_SH="$(conda info --base)/etc/profile.d/conda.sh"
    if [[ -f "$CONDA_SH" ]]; then
        # shellcheck disable=SC1090
        source "$CONDA_SH"
        conda activate af3
        CONDA_ACTIVATED=1
        echo "[ENV] Activated af3 via ${CONDA_SH}" | tee -a "$LOG_FILE"
    fi
fi
for BASE in "${CONDA_BASES[@]}"; do
    [[ "$CONDA_ACTIVATED" -eq 1 ]] && break
    CONDA_SH="${BASE}/etc/profile.d/conda.sh"
    if [[ -f "$CONDA_SH" ]]; then
        # shellcheck disable=SC1090
        source "$CONDA_SH"
        conda activate af3
        CONDA_ACTIVATED=1
        echo "[ENV] Activated af3 via ${CONDA_SH}" | tee -a "$LOG_FILE"
        break
    fi
done
if [[ "$CONDA_ACTIVATED" -eq 0 ]]; then
    # Fall back to the pattern used by the original job scripts on this server.
    source activate af3
    echo "[ENV] Activated af3 via plain 'source activate'" | tee -a "$LOG_FILE"
fi

# CUDA settings (adjust CUDA_HOME / CUDA_VISIBLE_DEVICES as needed)
export CUDA_HOME="${CUDA_HOME:-/usr/local/cuda-12.4}"
export PATH="$CUDA_HOME/bin:$PATH"
export CUDA_VISIBLE_DEVICES="${CUDA_VISIBLE_DEVICES:-0}"
export XLA_FLAGS="${XLA_FLAGS:---xla_gpu_enable_command_buffer=}"
echo "[ENV] CUDA_HOME=${CUDA_HOME}  GPU=${CUDA_VISIBLE_DEVICES}" | tee -a "$LOG_FILE"

if [[ ! -f "$AF3_SCRIPT" ]]; then
    echo "ERROR: AlphaFold3 runner not found: ${AF3_SCRIPT}" | tee -a "$LOG_FILE"
    exit 1
fi
if [[ ! -d "$MODEL_DIR" ]]; then
    echo "ERROR: AlphaFold3 model directory not found: ${MODEL_DIR}" | tee -a "$LOG_FILE"
    exit 1
fi
if [[ ! -d "$DB_DIR" ]]; then
    echo "ERROR: AlphaFold3 database directory not found: ${DB_DIR}" | tee -a "$LOG_FILE"
    exit 1
fi

# --- Main loop ---
echo "=== AF3 Run Start: $(date) ===" | tee -a "$LOG_FILE"
echo "  JSON input dir : ${JSON_DIR}" | tee -a "$LOG_FILE"
echo "  AF3 output dir : ${OUTPUT_DIR}" | tee -a "$LOG_FILE"

echo "  Found ${#json_files[@]} JSON files." | tee -a "$LOG_FILE"

skipped=0
processed=0
failed=0

for json_file in "${json_files[@]}"; do
    base="$(basename "$json_file" .json)"
    cif_check="${OUTPUT_DIR}/${base}/${base}_model.cif"

    if [[ "$FORCE" != "--force" && -f "$cif_check" ]]; then
        echo "[SKIP] ${base}" | tee -a "$LOG_FILE"
        ((skipped++)) || true
        continue
    fi

    echo "[START] ${base} at $(date)" | tee -a "$LOG_FILE"
    start_time=$(date +%s)

    if python "$AF3_SCRIPT" \
        --json_path="$json_file" \
        --model_dir="$MODEL_DIR" \
        --db_dir="$DB_DIR" \
        --output_dir="$OUTPUT_DIR" >> "$LOG_FILE" 2>&1; then
        end_time=$(date +%s)
        echo "[DONE]  ${base} in $((end_time - start_time))s" | tee -a "$LOG_FILE"
        ((processed++)) || true
    else
        echo "[FAIL]  ${base}" | tee -a "$LOG_FILE"
        ((failed++)) || true
    fi

    sleep 5
done

echo "" | tee -a "$LOG_FILE"
echo "=== AF3 Run End: $(date) ===" | tee -a "$LOG_FILE"
echo "  Processed : ${processed}" | tee -a "$LOG_FILE"
echo "  Skipped   : ${skipped}" | tee -a "$LOG_FILE"
echo "  Failed    : ${failed}" | tee -a "$LOG_FILE"
