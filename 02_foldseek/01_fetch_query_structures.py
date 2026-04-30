#!/usr/bin/env python3
"""
Download predicted CIF models for PreA (P25889) and PreT (P76440) from the
AlphaFold Database (AFDB) by UniProt ID.

These are AlphaFold DB predicted structures, NOT locally re-predicted with AF3.
The AFDB API is queried to obtain the latest model version for each accession.

  PreA  P25889  NP_416652.4  411 aa  NAD-dependent DHPDH subunit PreA, E. coli K-12
  PreT  P76440  NP_416651.1  412 aa  NAD-dependent DHPDH subunit PreT, E. coli K-12
"""

from __future__ import annotations

import argparse
import urllib.request
from pathlib import Path

TARGETS = {
    "PreA_P25889": "P25889",
    "PreT_P76440": "P76440",
}

AFDB_API = "https://alphafold.ebi.ac.uk/api/prediction/{uniprot_id}"

QUERY_DIR = Path(__file__).parent / "queries"


def fetch_structure(uniprot_id: str, out_path: Path) -> bool:
    import json
    api_url = AFDB_API.format(uniprot_id=uniprot_id)
    try:
        with urllib.request.urlopen(api_url, timeout=60) as resp:
            data = json.loads(resp.read())
        if not data:
            print(f"  ERROR: AFDB API returned no records for {uniprot_id}")
            return False
        cif_url = data[0]["cifUrl"]
    except Exception as exc:
        print(f"  ERROR querying AFDB API: {exc}")
        return False

    print(f"Downloading {cif_url} -> {out_path.name}")
    try:
        urllib.request.urlretrieve(cif_url, out_path)
        return True
    except Exception as exc:
        print(f"  ERROR downloading: {exc}")
        return False


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--query-dir", type=Path, default=QUERY_DIR)
    parser.add_argument("--force", action="store_true", help="Re-download even if file exists")
    args = parser.parse_args()

    args.query_dir.mkdir(parents=True, exist_ok=True)

    for label, uniprot_id in TARGETS.items():
        out_path = args.query_dir / f"{label}.cif"
        if not args.force and out_path.exists():
            print(f"[SKIP] {out_path.name} already exists")
            continue
        ok = fetch_structure(uniprot_id, out_path)
        if ok:
            size_kb = out_path.stat().st_size // 1024
            print(f"  OK  {out_path.name}  ({size_kb} KB)")

    print("\nQuery structures saved to:", args.query_dir)


if __name__ == "__main__":
    main()
