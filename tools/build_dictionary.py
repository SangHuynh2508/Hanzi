#!/usr/bin/env python3
"""Build the bundled read-only Hanzi dictionary from licensed raw sources."""

from __future__ import annotations

import argparse
import hashlib
import os
import re
import sqlite3
import sys
import tempfile
from pathlib import Path
from typing import Iterable

from dictionary_common import (
    is_hanzi,
    load_cedict,
    load_cvdict,
    load_hanviet,
    load_hanzi,
    load_hsk,
    load_overrides,
    load_reading_counts,
    load_variants,
    normalize_vi,
    numbered_to_marked,
    pinyin_key,
    to_plain,
)


ROOT = Path(__file__).resolve().parents[1]

# HSK words whose everyday entry the rules in hsk_rows() cannot pick out,
# as "traditional pinyin".
HSK_READINGS = {
    "丑": ("醜 chou3",),
    "云": ("雲 yun2",),
    "冬": ("冬 dong1",),
    "凄凉": ("淒涼 qi1 liang2",),
    "口音": ("口音 kou3 yin1",),
    "只": ("只 zhi3", "隻 zhi1"),
    "台风": ("颱風 tai2 feng1",),
    "吊": ("吊 diao4",),
    "咸": ("鹹 xian2",),
    "哄": ("哄 hong3",),
    "困": ("睏 kun4",),
    "土地": ("土地 tu3 di4",),
    "女人": ("女人 nü3 ren2",),
    "年": ("年 nian2",),
    "得": ("得 de5", "得 dei3"),
    "拽": ("拽 zhuai4",),
    "教": ("教 jiao1",),
    "款式": ("款式 kuan3 shi4",),
    "正当": ("正當 zheng4 dang4",),
    "温和": ("溫和 wen1 he2",),
    "系": ("系 xi4",),
    "结果": ("結果 jie2 guo3",),
    "脏": ("髒 zang1",),
    "起来": ("起來 qi3 lai5",),
    "跟前": ("跟前 gen1 qian2",),
    "过去": ("過去 guo4 qu4",),
    "重点": ("重點 zhong4 dian3",),
    "钟": ("鐘 zhong1",),
    "铺": ("鋪 pu1",),
}
_RARE_MEANING = re.compile(
    r"(\(?(old|archaic|dialect|erhua|unofficial|Japanese)\b.*)?variant of|see |surname |used in |\(?(old|archaic)\)", re.I
)


def hsk_rows(
    word: str,
    record: dict[str, object],
    rows: list[dict[str, object]],
    reading_counts: dict[str, dict[str, int]],
) -> list[dict[str, object]]:
    """The entries of [word] that HSK teaches: one per reading HSK lists."""
    fixed = []
    for value in HSK_READINGS.get(word, ()):
        traditional, pinyin = value.split(" ", 1)
        fixed.append((traditional, pinyin_key(pinyin)))
    missing = set(fixed) - {(row["traditional"], row["pinyin_key"]) for row in rows}
    if missing:
        raise ValueError(f"HSK_READINGS entry not in CC-CEDICT: {missing}")
    counts = reading_counts.get(word, {})

    def rank(row: dict[str, object]) -> tuple[object, ...]:
        key = str(row["pinyin_key"])
        meanings = row["meaning_en"]
        return (
            fixed.index(entry) if (entry := (row["traditional"], key)) in fixed else len(fixed),
            key not in record["pinyin_keys"],  # type: ignore[operator]
            key.startswith("^"),
            bool(_RARE_MEANING.match(str(meanings[0]))) if meanings else True,  # type: ignore[index]
            -counts.get(key, 0),
            -key.count("5"),  # 东西 dōng xi "thing" before dōng xī "east and west"
            -len(meanings),  # type: ignore[arg-type]
        )

    chosen: dict[str, dict[str, object]] = {}
    for row in sorted(rows, key=rank):
        chosen.setdefault(str(row["pinyin_key"]), row)
    return list(chosen.values())[: max(int(record["readings"]), len(fixed), 1)]  # type: ignore[call-overload]


def vietnamese_meanings(
    cvdict: dict[tuple[str, str, str], tuple[str, ...]],
    simplified: str,
    traditional: str,
    key: str,
) -> tuple[str, ...]:
    """Exact match first; any traditional form otherwise, since the CC-CEDICT
    snapshot CVDICT was translated from spells some of them differently."""
    return cvdict.get((simplified, traditional, key)) or cvdict.get((simplified, "", key), ())


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--schema", type=Path, default=ROOT / "lib/data/db/dictionary.drift")
    parser.add_argument("--cedict", type=Path, default=ROOT / "tools/raw/cedict/cedict.zip")
    parser.add_argument("--cvdict", type=Path, default=ROOT / "tools/raw/cvdict/CVDICT.u8")
    parser.add_argument("--hsk", type=Path, default=ROOT / "tools/raw/hsk/complete.json")
    parser.add_argument("--unihan", type=Path, default=ROOT / "tools/raw/unihan/Unihan.zip")
    parser.add_argument("--hanviet", type=Path, default=ROOT / "tools/raw/hanviet/hanviet.csv")
    parser.add_argument(
        "--makemeahanzi",
        type=Path,
        default=ROOT / "tools/raw/makemeahanzi/dictionary.txt",
    )
    parser.add_argument(
        "--meaning-overrides",
        type=Path,
        default=ROOT / "tools/overrides/meaning_vi.csv",
    )
    parser.add_argument(
        "--hanviet-char-overrides",
        type=Path,
        default=ROOT / "tools/overrides/hanviet_chars.csv",
    )
    parser.add_argument(
        "--hanviet-overrides",
        type=Path,
        default=ROOT / "tools/overrides/hanviet.csv",
    )
    parser.add_argument("--output", type=Path, default=ROOT / "assets/dictionary.sqlite")
    parser.add_argument(
        "--hsk-plus-top",
        type=int,
        help=(
            "Keep all HSK 2.0 words plus HSK-source words whose published frequency "
            "rank is at most this value. This is not a separate 30k-word frequency corpus."
        ),
    )
    args = parser.parse_args()
    for argument in (
        "schema",
        "cedict",
        "cvdict",
        "hsk",
        "unihan",
        "hanviet",
        "makemeahanzi",
    ):
        path = getattr(args, argument)
        if not path.is_file():
            parser.error(f"{argument} source does not exist: {path}")
    if args.hsk_plus_top is not None and args.hsk_plus_top < 1:
        parser.error("--hsk-plus-top must be positive")
    return args


def sha256(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as source:
        for block in iter(lambda: source.read(1024 * 1024), b""):
            digest.update(block)
    return digest.hexdigest()


def read_entries(args: argparse.Namespace) -> tuple[
    list[dict[str, object]],
    dict[str, dict[str, object]],
    dict[tuple[str, str, str], tuple[str, ...]],
    int,
    int,
    set[str],
    set[str],
    dict[tuple[str, ...], str],
]:
    hsk = load_hsk(args.hsk)
    if not hsk:
        raise ValueError("No HSK 2.0 old-1..old-6 entries were found in the HSK source")
    cvdict, cv_lines, cv_duplicates = load_cvdict(args.cvdict)
    cedict, cedict_duplicates = load_cedict(args.cedict)

    entries_by_key: dict[tuple[str, str, str], dict[str, object]] = {}
    for traditional, simplified, pinyin, definitions in cedict:
        entry_key = (simplified, traditional, pinyin_key(pinyin))
        existing = entries_by_key.get(entry_key)
        if existing is None:
            entries_by_key[entry_key] = {
                "traditional": traditional,
                "simplified": simplified,
                "pinyin": numbered_to_marked(pinyin),
                "pinyin_key": pinyin_key(pinyin),
                "meaning_en": list(definitions),
            }
        else:
            existing["meaning_en"] = list(
                dict.fromkeys([*existing["meaning_en"], *definitions])  # type: ignore[arg-type]
            )

    cedict_simplified = {key[0] for key in entries_by_key}
    missing_hsk = set(hsk) - cedict_simplified
    for simplified in sorted(missing_hsk):
        record = hsk[simplified]
        pinyin = str(record["pinyin"])
        entries_by_key[(simplified, str(record["traditional"]), pinyin_key(pinyin))] = {
            "traditional": str(record["traditional"]),
            "simplified": simplified,
            "pinyin": pinyin,
            "pinyin_key": pinyin_key(pinyin),
            "meaning_en": [str(record["meaning_en"])],
        }

    raw_meaning_overrides = load_overrides(
        args.meaning_overrides,
        ("simplified", "pinyin", "meaning_vi"),
        ("simplified", "pinyin"),
    )
    meaning_overrides = {
        (simplified, pinyin_key(pinyin)): value
        for (simplified, pinyin), value in raw_meaning_overrides.items()
    }
    hanviet_overrides = load_overrides(
        args.hanviet_overrides,
        ("simplified", "han_viet"),
        ("simplified",),
    )
    known = {(key[0], key[2]) for key in entries_by_key}
    unused = [key for key in raw_meaning_overrides if (key[0], pinyin_key(key[1])) not in known]
    unused += [key for key in hanviet_overrides if key[0] not in {word for word, _ in known}]
    if unused:
        raise ValueError(f"Overrides that match no entry (check hanzi, pinyin spacing, capitals): {unused}")

    if args.hsk_plus_top is not None:
        kept_hsk = {
            simplified
            for simplified, record in hsk.items()
            if record["hsk_level"] is not None
            or (
                record["freq_rank"] is not None
                and int(record["freq_rank"]) <= args.hsk_plus_top
            )
        }
        entries_by_key = {
            key: entry
            for key, entry in entries_by_key.items()
            if str(entry["simplified"]) in kept_hsk
        }

    by_word: dict[str, list[dict[str, object]]] = {}
    for entry in entries_by_key.values():
        by_word.setdefault(str(entry["simplified"]), []).append(entry)
    reading_counts = load_reading_counts(args.unihan)
    taught = {
        id(row)
        for word, record in hsk.items()
        for row in hsk_rows(word, record, by_word[word], reading_counts)
    }

    result: list[dict[str, object]] = []
    missing_vi: set[str] = set()
    for entry in entries_by_key.values():
        simplified = str(entry["simplified"])
        pkey = str(entry["pinyin_key"])
        hsk_info = hsk[simplified] if id(entry) in taught else None
        english = "; ".join(str(value) for value in entry["meaning_en"] if value)
        vietnamese = meaning_overrides.get((simplified, pkey))
        if vietnamese is None:
            cv_meanings = vietnamese_meanings(cvdict, simplified, str(entry["traditional"]), pkey)
            vietnamese = "; ".join(cv_meanings) if cv_meanings else english
            if hsk_info and not cv_meanings:
                missing_vi.add(simplified)
        result.append(
            {
                **entry,
                "meaning_en": english,
                "meaning_vi": vietnamese,
                "hsk_level": hsk_info["hsk_level"] if hsk_info else None,
                "freq_rank": hsk_info["freq_rank"] if hsk_info else None,
            }
        )

    result.sort(
        key=lambda item: (
            str(item["simplified"]),
            str(item["traditional"]),
            str(item["pinyin_key"]),
        )
    )
    for identifier, entry in enumerate(result, start=1):
        entry["id"] = identifier

    return (
        result,
        hsk,
        cvdict,
        cv_lines,
        cv_duplicates,
        missing_hsk,
        missing_vi,
        hanviet_overrides,
    )


def _readings_of(
    characters: Iterable[str], readings: dict[str, dict[str, list[str]]]
) -> dict[str, list[str]]:
    """The first of these forms that the Hán-Việt list knows."""
    return next((readings[c] for c in characters if c in readings), {})


def _word_han_viet(
    simplified: str,
    traditional: str,
    key: str,
    readings: dict[str, dict[str, list[str]]],
    variants: dict[str, tuple[str, ...]],
) -> str:
    """Reads each character by its pinyin in this word: 长 trường or trưởng."""
    syllables = re.findall(r"[a-z]+[1-5]", key)
    if len(syllables) != len(simplified) or len(traditional) != len(simplified):
        syllables = [""] * len(simplified)
        traditional = traditional if len(traditional) == len(simplified) else simplified
    parts: list[str] = []
    for character, original, syllable in zip(simplified, traditional, syllables):
        if not is_hanzi(character):
            continue
        by_pinyin = _readings_of((original, character, *variants.get(character, ())), readings)
        if not by_pinyin:
            return ""  # 北京 must not become just "kinh"; hanviet.csv fills it in
        same_sound = (v for k, v in by_pinyin.items() if k[:-1] == syllable[:-1])
        found = by_pinyin.get(syllable) or next(same_sound, None) or next(iter(by_pinyin.values()))
        parts.append(found[0])
    return " ".join(parts)


def _character_readings(
    character: str,
    readings: dict[str, dict[str, list[str]]],
    variants: dict[str, tuple[str, ...]],
) -> str:
    by_pinyin = _readings_of((character, *variants.get(character, ())), readings)
    return ", ".join(dict.fromkeys(value for values in by_pinyin.values() for value in values))


def _character_row(
    character: str,
    hanviet: dict[str, dict[str, list[str]]],
    variants: dict[str, tuple[str, ...]],
    hanzi_source: dict[str, dict[str, str]],
) -> tuple[str, str, str, str, str]:
    info = hanzi_source.get(character)
    if info is None:
        info = next((hanzi_source[candidate] for candidate in variants.get(character, ()) if candidate in hanzi_source), {})
    return (
        character,
        _character_readings(character, hanviet, variants),
        str(info.get("radical", "")),
        str(info.get("decomposition", "")),
        str(info.get("meaning", "")),
    )


def build(args: argparse.Namespace) -> None:
    (
        entries,
        hsk,
        _cvdict,
        cv_lines,
        cv_duplicates,
        missing_hsk,
        missing_vi,
        hanviet_overrides,
    ) = read_entries(args)
    hanviet = load_hanviet(args.hanviet, args.hanviet_char_overrides)
    variants = load_variants(args.unihan)
    hanzi_source = load_hanzi(args.makemeahanzi)

    args.output.parent.mkdir(parents=True, exist_ok=True)
    fd, temporary_name = tempfile.mkstemp(
        prefix=f"{args.output.stem}-",
        suffix=".sqlite.tmp",
        dir=args.output.parent,
    )
    os.close(fd)
    temporary = Path(temporary_name)
    try:
        connection = sqlite3.connect(temporary)
        connection.executescript(args.schema.read_text(encoding="utf-8"))
        connection.execute("PRAGMA user_version = 1")
        entry_rows = []
        missing_hanviet: set[str] = set()
        for entry in entries:
            simplified = str(entry["simplified"])
            traditional = str(entry["traditional"])
            pinyin = str(entry["pinyin"])
            pkey = str(entry["pinyin_key"])
            han_viet = hanviet_overrides.get((simplified,)) or _word_han_viet(
                simplified, traditional, pkey, hanviet, variants
            )
            if not han_viet:
                missing_hanviet.add(simplified)
            hsk_level = entry["hsk_level"]
            entry_rows.append(
                (
                    int(entry["id"]),
                    simplified,
                    traditional,
                    pinyin,
                    to_plain(pinyin),
                    han_viet,
                    normalize_vi(han_viet),
                    str(entry["meaning_vi"]),
                    normalize_vi(str(entry["meaning_vi"])),
                    str(entry["meaning_en"]),
                    hsk_level,
                    entry["freq_rank"],
                )
            )
        connection.executemany(
            "INSERT INTO dict_entries VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)",
            entry_rows,
        )

        characters = sorted(
            {
                character
                for entry in entries
                for value in (str(entry["simplified"]), str(entry["traditional"]))
                for character in value
                if is_hanzi(character)
            }
        )
        character_rows = [
            _character_row(character, hanviet, variants, hanzi_source)
            for character in characters
        ]
        connection.executemany("INSERT INTO hanzi VALUES (?, ?, ?, ?, ?)", character_rows)
        connection.execute("INSERT INTO dict_fts(dict_fts) VALUES('rebuild')")
        connection.commit()
        integrity = connection.execute("PRAGMA integrity_check").fetchone()[0]
        if integrity != "ok":
            raise RuntimeError(f"PRAGMA integrity_check failed: {integrity}")
        connection.execute("VACUUM")
        connection.close()
        os.replace(temporary, args.output)
    except Exception:
        try:
            connection.close()  # type: ignore[possibly-undefined]
        except Exception:
            pass
        temporary.unlink(missing_ok=True)
        raise

    size = args.output.stat().st_size
    hsk_unique = {level: sum(1 for item in hsk.values() if item["hsk_level"] == level) for level in range(1, 7)}
    missing_hsk_hanviet = {
        simplified
        for simplified, record in hsk.items()
        if (simplified,) not in hanviet_overrides
        and not _word_han_viet(simplified, str(record["traditional"]), str(record["pinyin_key"]), hanviet, variants)
    }
    missing_character_readings = sum(1 for row in character_rows if not row[1])
    print(f"Built: {args.output}")
    print(f"Rows: {len(entries):,}; hanzi characters: {len(characters):,}")
    print("Distinct HSK 2.0 words by assigned level: " + ", ".join(f"{level}={count:,}" for level, count in hsk_unique.items()))
    print(f"HSK words absent from CC-CEDICT; added from licensed HSK source: {len(missing_hsk):,}")
    print(f"CVDICT valid rows: {cv_lines:,}; duplicate source rows merged: {cv_duplicates:,}")
    print(f"HSK simplified entries missing a matching Vietnamese source/override: {len(missing_vi):,}")
    for simplified in sorted(missing_vi):
        print(f"  missing meaning_vi: {simplified}")
    print(f"HSK words with incomplete Hán-Việt (override CSV needed): {len(missing_hsk_hanviet):,}")
    for simplified in sorted(missing_hsk_hanviet, key=lambda word: (hsk[word]["hsk_level"], word)):
        print(f"  missing Hán-Việt override: {simplified} (HSK {hsk[simplified]['hsk_level']})")
    print(f"Hanzi characters without a Hán-Việt reading: {missing_character_readings:,}")
    print(f"Full-dictionary entries with no Hán-Việt reading: {len(missing_hanviet):,}")
    print(f"SQLite size: {size:,} bytes; integrity_check: ok")
    if size > 40_000_000:
        print("WARNING: dictionary exceeds 40 MB; try --hsk-plus-top 30000 if the smaller HSK/frequency-ranked build is acceptable.")
    for name, path in (
        ("CC-CEDICT", args.cedict),
        ("CVDICT", args.cvdict),
        ("HSK", args.hsk),
        ("Unihan", args.unihan),
        ("Han-Viet", args.hanviet),
        ("Make Me a Hanzi", args.makemeahanzi),
    ):
        print(f"SHA256 {name}: {sha256(path)}")


if __name__ == "__main__":
    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(encoding="utf-8")
    build(parse_args())
