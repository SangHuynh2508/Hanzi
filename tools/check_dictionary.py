#!/usr/bin/env python3
"""Validate the generated SQLite dictionary and its HSK/FTS contracts."""

from __future__ import annotations

import argparse
import sqlite3
import sys
from pathlib import Path

from dictionary_common import is_hanzi, load_hsk, load_overrides


ROOT = Path(__file__).resolve().parents[1]


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--database", type=Path, default=ROOT / "assets/dictionary.sqlite")
    parser.add_argument("--hsk", type=Path, default=ROOT / "tools/raw/hsk/complete.json")
    parser.add_argument(
        "--hanviet-overrides",
        type=Path,
        default=ROOT / "tools/overrides/hanviet.csv",
    )
    parser.add_argument("--allow-small", action="store_true", help="Allow the HSK 1 v0 database size.")
    return parser.parse_args()


def main() -> int:
    args = parse_args()
    failures: list[str] = []
    if not args.database.is_file():
        print(f"FAIL: database not found: {args.database}")
        return 1

    hsk = load_hsk(args.hsk)
    hanviet_overrides = load_overrides(
        args.hanviet_overrides,
        ("simplified", "han_viet"),
        ("simplified",),
    )

    connection = sqlite3.connect(args.database)
    connection.row_factory = sqlite3.Row
    try:
        version = connection.execute("PRAGMA user_version").fetchone()[0]
        row_count = connection.execute("SELECT COUNT(*) FROM dict_entries").fetchone()[0]
        hanzi_count = connection.execute("SELECT COUNT(*) FROM hanzi").fetchone()[0]
        integrity = connection.execute("PRAGMA integrity_check").fetchone()[0]
        if version != 1:
            failures.append(f"user_version is {version}; expected 1")
        if integrity != "ok":
            failures.append(f"integrity_check returned {integrity}")
        if not args.allow_small and row_count <= 100_000:
            failures.append(f"only {row_count:,} dictionary rows; full build requires >100,000")

        duplicate = connection.execute(
            "SELECT simplified, traditional, pinyin, COUNT(*) AS n "
            "FROM dict_entries GROUP BY simplified, traditional, pinyin HAVING n > 1 LIMIT 1"
        ).fetchone()
        if duplicate:
            failures.append(
                "duplicate entry key: "
                f"{duplicate['simplified']} / {duplicate['traditional']} [{duplicate['pinyin']}]"
            )

        present = {
            row[0]
            for row in connection.execute(
                "SELECT DISTINCT simplified FROM dict_entries WHERE hsk_level BETWEEN 1 AND 6"
            )
        }
        missing_hsk = sorted(set(hsk) - present)
        if missing_hsk:
            failures.append(f"{len(missing_hsk)} HSK 2.0 words missing from dict_entries")
            for word in missing_hsk:
                print(f"  missing HSK word: {word}")

        counts_by_level = {
            level: connection.execute(
                "SELECT COUNT(DISTINCT simplified) FROM dict_entries WHERE hsk_level = ?",
                (level,),
            ).fetchone()[0]
            for level in range(1, 7)
        }
        for level, count in counts_by_level.items():
            if count == 0:
                failures.append(f"HSK {level} has no entries")

        student = connection.execute(
            "SELECT 1 FROM dict_entries WHERE simplified = ? AND pinyin_plain = ? "
            "AND han_viet = ? AND hsk_level = 1 LIMIT 1",
            ("学生", "xuesheng", "học sinh"),
        ).fetchone()
        if student is None:
            failures.append("学生 sample check failed (Hán-Việt/pinyin/HSK level)")

        fts = connection.execute(
            "SELECT e.simplified FROM dict_fts f JOIN dict_entries e ON e.id = f.rowid "
            "WHERE dict_fts MATCH ? LIMIT 1",
            ("xue*",),
        ).fetchone()
        if fts is None:
            failures.append("FTS prefix xue* returned no result")

        # One row per reading HSK lists, or HSK decks get surnames and variants.
        for simplified, count in connection.execute(
            "SELECT simplified, COUNT(*) FROM dict_entries WHERE hsk_level IS NOT NULL GROUP BY simplified"
        ):
            allowed = max(int(hsk[simplified]["readings"]), 1) if simplified in hsk else 0
            if count > allowed:
                failures.append(f"{simplified} has {count} HSK rows; expected at most {allowed}")

        for simplified, pinyin in (("能", "néng"), ("和", "hé"), ("北京", "Běi jīng"), ("东西", "dōng xi")):
            rows = [
                row[0]
                for row in connection.execute(
                    "SELECT pinyin FROM dict_entries WHERE simplified = ? AND hsk_level = 1", (simplified,)
                )
            ]
            if rows != [pinyin]:
                failures.append(f"{simplified} HSK 1 reading is {rows}; expected {pinyin}")

        for simplified, han_viet in connection.execute(
            "SELECT simplified, han_viet FROM dict_entries WHERE hsk_level IS NOT NULL AND han_viet <> ''"
        ):
            if (simplified,) not in hanviet_overrides and len(han_viet.split()) < sum(map(is_hanzi, simplified)):
                failures.append(f"{simplified} has incomplete Hán-Việt: {han_viet}")

        missing_vi = [
            row[0]
            for row in connection.execute(
                "SELECT DISTINCT simplified FROM dict_entries "
                "WHERE hsk_level IS NOT NULL AND meaning_vi = meaning_en ORDER BY hsk_level, simplified"
            )
        ]
        for word in missing_vi:
            print(f"missing Vietnamese source/override (English fallback used): {word}")

        hsk_hanviet_missing = [
            row[0]
            for row in connection.execute(
                "SELECT DISTINCT simplified FROM dict_entries "
                "WHERE hsk_level IS NOT NULL AND han_viet = '' ORDER BY hsk_level, simplified"
            )
        ]

        print(f"Rows: {row_count:,}; Hanzi rows: {hanzi_count:,}; user_version: {version}")
        print("Distinct HSK 2.0 words: " + ", ".join(f"{level}={count:,}" for level, count in counts_by_level.items()))
        print(f"HSK words missing Vietnamese source/override: {len(missing_vi):,}")
        print(f"HSK words with incomplete Unihan Hán-Việt pending overrides: {len(hsk_hanviet_missing):,}")
        for word in hsk_hanviet_missing[:20]:
            print(f"  missing Hán-Việt override: {word}")
        print(f"PRAGMA integrity_check: {integrity}")
        print(f"SQLite size: {args.database.stat().st_size:,} bytes")
        if args.database.stat().st_size > 40_000_000:
            print("WARNING: exceeds 40 MB; see tools/README.md for the reduced HSK/frequency option.")
    finally:
        connection.close()

    if failures:
        for failure in failures:
            print(f"FAIL: {failure}")
        return 1
    print("PASS: dictionary checks")
    return 0


if __name__ == "__main__":
    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(encoding="utf-8")
    raise SystemExit(main())
