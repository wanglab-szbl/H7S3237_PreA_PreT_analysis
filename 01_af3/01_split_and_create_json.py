#!/usr/bin/env python3
"""
Create AlphaFold3 JSON inputs from the H7S3237 proteome FASTA.

Reads: /home/DATA_1/cursor-work/H7S3237/H7S3237_protein/H7S3237.protein .fasta
Writes AF3 JSON files to json_inputs/ subdirectory.
Skips proteins whose AF3 output (*_model.cif) already exists.
"""

from __future__ import annotations

import argparse
import json
from pathlib import Path

FASTA_PATH = Path("/home/DATA_1/cursor-work/H7S3237/H7S3237_protein/H7S3237.protein .fasta")
AF3_OUTPUT_DIR = Path("/home/DATA_1/cursor-work/H7S3237/H7S3237_protein/H7S3237_protein_AF3_output")
JSON_OUTPUT_DIR = Path(__file__).parent / "json_inputs"


def parse_fasta(fasta_path: Path) -> dict[str, str]:
    records: dict[str, str] = {}
    current_id = None
    seq_lines: list[str] = []
    with fasta_path.open() as fh:
        for line in fh:
            line = line.rstrip()
            if line.startswith(">"):
                if current_id:
                    records[current_id] = "".join(seq_lines)
                current_id = line[1:].split()[0].lower()
                seq_lines = []
            else:
                seq_lines.append(line)
    if current_id:
        records[current_id] = "".join(seq_lines)
    return records


def already_done(protein_id: str, af3_output_dir: Path) -> bool:
    cif = af3_output_dir / protein_id / f"{protein_id}_model.cif"
    return cif.exists()


def write_af3_json(protein_id: str, sequence: str, output_dir: Path) -> Path:
    payload = {
        "name": protein_id,
        "sequences": [{"protein": {"id": ["A"], "sequence": sequence}}],
        "modelSeeds": [1],
        "dialect": "alphafold3",
        "version": 1,
    }
    output_dir.mkdir(parents=True, exist_ok=True)
    out_path = output_dir / f"{protein_id}.json"
    out_path.write_text(json.dumps(payload, indent=2) + "\n")
    return out_path


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--fasta", type=Path, default=FASTA_PATH)
    parser.add_argument("--json-dir", type=Path, default=JSON_OUTPUT_DIR)
    parser.add_argument("--af3-output-dir", type=Path, default=AF3_OUTPUT_DIR)
    parser.add_argument("--force", action="store_true", help="Recreate JSONs even if AF3 output exists")
    args = parser.parse_args()

    records = parse_fasta(args.fasta)
    print(f"Total proteins in FASTA: {len(records)}")

    skipped = 0
    created = 0
    for protein_id, sequence in sorted(records.items()):
        if not args.force and already_done(protein_id, args.af3_output_dir):
            skipped += 1
            continue
        write_af3_json(protein_id, sequence, args.json_dir)
        created += 1

    print(f"  Skipped (AF3 output already exists): {skipped}")
    print(f"  JSON files created: {created}")
    print(f"  Output directory: {args.json_dir}")


if __name__ == "__main__":
    main()
