# H7S3237 PreA/PreT Structural Search

## Associated publication
Ye, J., Chen, B., Xu, Y. et al. Systemic 5-fluorouracil drives competitive release of multidrug-resistant virulent Enterococcus faecalis lineages in the gut. Nature Communications (2026).

https://doi.org/10.1038/s41467-026-80349-3

## Overview

This package contains source code and a compact real demo dataset for the
H7S3237 PreA/PreT structural-search workflow. It has two parts:

1. Generate H7S3237 protein structures with local AlphaFold3.
2. Search PreA/PreT query structures against H7S3237 structures with Foldseek.

The full 3159-protein AF3 structure library is not included. Instead, this
package includes the top-100-per-query AF3 target structures as a small Foldseek
demo library.

## Contents

- `run_all.sh`: main runner.
- `01_af3/`: FASTA-to-AF3 JSON creation and local AF3 runner.
- `02_foldseek/queries/`: PreA P25889 and PreT P76440 query CIF files from AlphaFold DB.
- `02_foldseek/top100_per_query_hits/`: 190 selected H7S3237 AF3 CIF files used as the demo Foldseek library.
- `02_foldseek/results/`: full precomputed Foldseek result tables from the 3159-target search.

## System Requirements

Tested environment:

- OS: Ubuntu 22.04.3 LTS, Linux x86_64.
- Python: 3.10.12.
- Python package: pandas 2.2.3.
- Foldseek: local binary tested with version hash `ef4e960ab84fc502665eb7b84573dfff9c2aa89d`.
- AlphaFold3: local installation at `/md/alphafold3`.
- CUDA: 12.4 for AF3 runs.

Non-standard hardware:

- AF3 generation requires an NVIDIA GPU and local AF3 model parameters/databases.
- Foldseek demo and scoring run on CPU only; 4 threads are used by default for the demo.

## Installation

No compilation is required for this package.

```bash
cd H7S3237_PreA_PreT_analysis
python3 -m venv .venv
source .venv/bin/activate
pip install -r requirements.txt
```

Install time on a normal desktop or server is usually under 2 minutes, excluding
separate AlphaFold3 and Foldseek installation.

If Foldseek is not at `/home/DATA_2/hujiameng/mybin/foldseek`, set:

```bash
export FOLDSEEK=/path/to/foldseek
```

## Demo

Run the demo against the included top-100-per-query AF3 structure library:

```bash
cd H7S3237_PreA_PreT_analysis
bash run_all.sh demo
```

Expected output files:

- `02_foldseek/demo_output/results/prea_pret_vs_top100_targets_raw.tsv`
- `02_foldseek/demo_output/results/prea_pret_top100_targets_scored.csv`
- `02_foldseek/demo_output/results/prea_pret_top100_targets_filtered.csv`
- `02_foldseek/demo_output/top20_per_query_hits/*.cif`

Expected demo runtime: about 1-5 minutes on a normal CPU workstation or server.

## Full Use

Generate AF3 inputs and run local AF3:

```bash
bash run_all.sh af3
```

This reads the local FASTA:

```text
/home/DATA_1/cursor-work/H7S3237/H7S3237_protein/H7S3237.protein .fasta
```

and writes/uses AF3 outputs at:

```text
/home/DATA_1/cursor-work/H7S3237/H7S3237_protein/H7S3237_protein_AF3_output
```

Run Foldseek against the full local 3159-target AF3 library:

```bash
bash run_all.sh foldseek
```

Expected full-search outputs:

- `02_foldseek/results/prea_pret_vs_h7s3237_raw.tsv`
- `02_foldseek/results/prea_pret_hits_scored.csv`
- `02_foldseek/results/prea_pret_hits_filtered.csv`
- `02_foldseek/top100_per_query_hits/*.cif`

The scored table is an exhaustive ranking from `--exhaustive-search -e 1000`.
Use `prea_pret_hits_filtered.csv` for the stricter filtered hit set.

## Reproduction Notes

- The included query structures are AlphaFold DB predicted models for PreA
  P25889 and PreT P76440, not locally re-predicted AF3 models.
- The included demo target library contains selected AF3 predictions from the
  top-100-per-query Foldseek results, so reviewers do not need the full 3159
  AF3 structure library to test the code.
- To reproduce the full search from scratch, install AF3 and Foldseek, update
  script paths if needed, generate the full AF3 output directory, then run
  `bash run_all.sh foldseek`.

## License

Custom scripts are released under the MIT License. AlphaFold3, AlphaFold DB
structures, and Foldseek remain subject to their respective third-party terms.
