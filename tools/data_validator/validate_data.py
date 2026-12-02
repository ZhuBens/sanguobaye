#!/usr/bin/env python3
"""Validate SanGuoBaYe/data/ JSON datasets."""

import json
from pathlib import Path

DATA_DIR = Path(__file__).resolve().parents[2] / "data"


def main():
    cities = json.loads((DATA_DIR / "cities" / "cities.json").read_text(encoding="utf-8"))
    generals = json.loads((DATA_DIR / "generals" / "generals.json").read_text(encoding="utf-8"))
    goods = json.loads((DATA_DIR / "units" / "goods.json").read_text(encoding="utf-8"))
    skills = json.loads((DATA_DIR / "skills" / "skills.json").read_text(encoding="utf-8"))

    for p in range(1, 5):
        key = f"period_{p}"
        assert key in cities and len(cities[key]["cities"]) == 38, f"{key} cities count mismatch"
        assert key in generals and len(generals[key]["generals"]) == 200, f"{key} generals count mismatch"

    assert len(goods) == 33, f"goods count mismatch: {len(goods)}"
    assert len(skills) == 43, f"skills count mismatch: {len(skills)}"
    print("OK: All 4 periods (38 cities, 200 generals each), 33 goods, 43 skills validated.")


if __name__ == "__main__":
    main()
