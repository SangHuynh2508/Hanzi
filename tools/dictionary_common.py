"""Shared parsers and normalizers for the offline dictionary pipeline."""

from __future__ import annotations

import ast
import csv
import gzip
import json
import re
import unicodedata
import zipfile
from pathlib import Path
from typing import Iterator


_CEDICT_LINE = re.compile(r"^(\S+)\s+(\S+)\s+\[([^\]]+)\]\s+/(.*)/$")
_PINYIN_TOKEN = re.compile(
    r"[a-zA-ZüÜǖǘǚǜāáǎàēéěèīíǐìōóǒòūúǔù]+[0-5]?"
)
_TONE_MARKS = {
    "\u0304": 1,  # macron
    "\u0301": 2,  # acute
    "\u030c": 3,  # caron
    "\u0300": 4,  # grave
}
_VI_GROUPS = {
    "a": "àáạảãâầấậẩẫăằắặẳẵ",
    "e": "èéẹẻẽêềếệểễ",
    "i": "ìíịỉĩ",
    "o": "òóọỏõôồốộổỗơờớợởỡ",
    "u": "ùúụủũưừứựửữ",
    "y": "ỳýỵỷỹ",
    "d": "đ",
}
_VI_TRANSLATION = str.maketrans(
    {character: base for base, characters in _VI_GROUPS.items() for character in characters}
)
_PINYIN_MARKS = {
    "a": "āáǎà",
    "e": "ēéěè",
    "i": "īíǐì",
    "o": "ōóǒò",
    "u": "ūúǔù",
    "ü": "ǖǘǚǜ",
}


def to_plain(value: str) -> str:
    """Match core/utils/pinyin.dart: tone marks, spaces, digits and punctuation drop."""
    lower = value.lower().replace("u:", "v")
    lower = lower.translate(str.maketrans({character: "v" for character in "üǖǘǚǜ"}))
    decomposed = unicodedata.normalize("NFD", lower)
    return "".join(
        character
        for character in decomposed
        if "a" <= character <= "z"
    )


def normalize_vi(value: str) -> str:
    """Match core/utils/text_normalize.dart, including its explicit accent table."""
    return " ".join(value.lower().translate(_VI_TRANSLATION).split())


def pinyin_key(value: str) -> str:
    """Canonicalize numbered or marked pinyin into tone-numbered syllables.

    A leading "^" marks a proper noun ("Neng2" the surname vs "neng2" can), so
    the two never merge.
    """
    value = value.strip().replace("u:", "ü").replace("U:", "Ü")
    key: list[str] = ["^"] if value[:1].isupper() else []
    for match in _PINYIN_TOKEN.finditer(value):
        token = match.group(0).lower()
        digit = token[-1] if token[-1:] in "012345" else ""
        letters = token[:-1] if digit else token
        if digit:
            tone = "5" if digit in "05" else digit
            base = to_plain(letters)
        else:
            decomposed = unicodedata.normalize("NFD", letters)
            detected_tone = next(
                (_TONE_MARKS[character] for character in decomposed if character in _TONE_MARKS),
                5,
            )
            tone = str(detected_tone)
            base = to_plain(letters)
        key.append(base + tone)
    return "".join(key)


def numbered_to_marked(value: str) -> str:
    """Port of numberedToMarked from core/utils/pinyin.dart."""
    def convert(match: re.Match[str]) -> str:
        syllable = match.group(1)
        tone = int(match.group(2) or "0")
        capitalized = syllable[0] != syllable[0].lower()
        syllable = syllable.lower().replace("u:", "ü").replace("v", "ü")
        if 1 <= tone <= 4:
            marked = _place_tone_mark(syllable, tone)
            # Syllabic consonants such as m/ng have no vowel to mark. Keep
            # their source tone number so two different pronunciations do not
            # collapse to the same pinyin value in SQLite.
            syllable = marked if marked != syllable else f"{syllable}{tone}"
        return syllable[0].upper() + syllable[1:] if capitalized else syllable

    return re.sub(r"([a-zA-ZüÜ:]+)([0-5])?", convert, value)


def _place_tone_mark(syllable: str, tone: int) -> str:
    if "a" in syllable:
        index = syllable.index("a")
    elif "e" in syllable:
        index = syllable.index("e")
    elif "ou" in syllable:
        index = syllable.index("o")
    else:
        index = max(
            (position for position, character in enumerate(syllable) if character in _PINYIN_MARKS),
            default=-1,
        )
        if index < 0:
            return syllable
    vowel = syllable[index]
    marked = _PINYIN_MARKS[vowel][tone - 1]
    return syllable[:index] + marked + syllable[index + 1 :]


def parse_cedict_line(line: str) -> tuple[str, str, str, tuple[str, ...]] | None:
    match = _CEDICT_LINE.match(line.strip())
    if match is None:
        return None
    traditional, simplified, pinyin, raw_definitions = match.groups()
    definitions = tuple(
        dict.fromkeys(definition.strip() for definition in raw_definitions.split("/") if definition.strip())
    )
    return traditional, simplified, pinyin.strip(), definitions


def read_dictionary_text(path: Path) -> Iterator[str]:
    """Read a plain UTF-8, gzip, or ZIP source without extracting archives."""
    suffix = path.suffix.lower()
    if suffix == ".zip":
        with zipfile.ZipFile(path) as archive:
            names = [name for name in archive.namelist() if name.lower().endswith((".u8", ".txt"))]
            if len(names) != 1:
                raise ValueError(f"Expected one .u8/.txt member in {path}, found {names}")
            with archive.open(names[0]) as source:
                for raw in source:
                    yield raw.decode("utf-8").rstrip("\r\n")
    elif suffix == ".gz":
        with gzip.open(path, "rt", encoding="utf-8") as source:
            yield from (line.rstrip("\r\n") for line in source)
    else:
        with path.open(encoding="utf-8-sig") as source:
            yield from (line.rstrip("\r\n") for line in source)


def load_hsk(path: Path) -> dict[str, dict[str, object]]:
    """Return HSK 2.0 words, selecting the lowest level if source tags repeat."""
    source = json.loads(path.read_text(encoding="utf-8"))
    result: dict[str, dict[str, object]] = {}
    for item in source:
        old_levels = sorted(
            {
                int(match.group(1))
                for value in item.get("level", [])
                if (match := re.fullmatch(r"old-([1-6])", value)) is not None
            }
        )
        if not old_levels:
            continue
        forms = item.get("forms") or []
        if not forms:
            raise ValueError(f"HSK entry has no form: {item.get('simplified')!r}")
        form = forms[0]
        transcription = form.get("transcriptions") or {}
        numeric_pinyin = transcription.get("numeric") or transcription.get("pinyin") or ""
        meanings = [meaning.strip() for meaning in form.get("meanings", []) if meaning.strip()]
        simplified = item["simplified"]
        candidate = {
            "simplified": simplified,
            "traditional": form.get("traditional") or simplified,
            "pinyin": numbered_to_marked(numeric_pinyin),
            "pinyin_key": pinyin_key(numeric_pinyin),
            "pinyin_keys": {
                pinyin_key((value.get("transcriptions") or {}).get("numeric") or "")
                for value in forms
            },
            # The source repeats the level tag for words HSK lists under two
            # readings (长 cháng/zhǎng, 还 hái/huán).
            "readings": sum(value.startswith("old-") for value in item["level"]),
            "meaning_en": "; ".join(dict.fromkeys(meanings)),
            "hsk_level": old_levels[0],
            "freq_rank": item.get("frequency"),
            "old_levels": old_levels,
        }
        existing = result.get(simplified)
        if existing is None or candidate["hsk_level"] < existing["hsk_level"]:
            result[simplified] = candidate
        elif candidate["hsk_level"] == existing["hsk_level"]:
            old_rank = existing.get("freq_rank")
            new_rank = candidate.get("freq_rank")
            if new_rank is not None and (old_rank is None or new_rank < old_rank):
                existing["freq_rank"] = new_rank
    return result


def load_cedict(path: Path) -> tuple[list[tuple[str, str, str, tuple[str, ...]]], int]:
    entries: dict[tuple[str, str, str], list[str]] = {}
    valid_lines = 0
    for line in read_dictionary_text(path):
        if not line or line.startswith("#"):
            continue
        parsed = parse_cedict_line(line)
        if parsed is None:
            continue
        traditional, simplified, pinyin, definitions = parsed
        valid_lines += 1
        key = (simplified, traditional, pinyin_key(pinyin))
        values = entries.setdefault(key, [traditional, simplified, pinyin])
        if len(values) == 3:
            values.append("")
        combined = list(dict.fromkeys([*filter(None, values[3].split("\u0000")), *definitions]))
        values[3] = "\u0000".join(combined)
    normalized = [
        (traditional, simplified, pinyin, tuple(definitions.split("\u0000")) if definitions else ())
        for traditional, simplified, pinyin, definitions in entries.values()
    ]
    return normalized, valid_lines - len(normalized)


def load_cvdict(path: Path) -> tuple[dict[tuple[str, str, str], tuple[str, ...]], int, int]:
    entries: dict[tuple[str, str, str], list[str]] = {}
    valid_lines = 0
    for line in read_dictionary_text(path):
        if not line or line.startswith("#"):
            continue
        parsed = parse_cedict_line(line)
        if parsed is None:
            continue
        traditional, simplified, pinyin, definitions = parsed
        valid_lines += 1
        key = pinyin_key(pinyin)
        entries.setdefault((simplified, traditional, key), []).extend(definitions)
        # "" = whatever the traditional form; the first one listed wins.
        entries.setdefault((simplified, "", key), list(definitions))
    normalized = {key: tuple(dict.fromkeys(values)) for key, values in entries.items()}
    return normalized, valid_lines, valid_lines - sum(key[1] != "" for key in normalized)


def load_overrides(path: Path, expected_fields: tuple[str, ...], key_fields: tuple[str, ...]) -> dict[tuple[str, ...], str]:
    if not path.is_file():
        return {}
    result: dict[tuple[str, ...], str] = {}
    with path.open(encoding="utf-8-sig", newline="") as source:
        reader = csv.DictReader(source)
        if tuple(reader.fieldnames or ()) != expected_fields:
            raise ValueError(f"{path} header must be {','.join(expected_fields)}")
        for line_number, row in enumerate(reader, start=2):
            key = tuple((row[field] or "").strip() for field in key_fields)
            value = (row[expected_fields[-1]] or "").strip()
            if not all(key) or not value:
                raise ValueError(f"Incomplete override at {path}:{line_number}")
            if key in result:
                raise ValueError(f"Duplicate override key at {path}:{line_number}: {key}")
            result[key] = value
    return result


def load_hanviet(*paths: Path) -> dict[str, dict[str, list[str]]]:
    """Hán-Việt readings: traditional character -> pinyin syllable -> readings.

    "*" stands for every pinyin of the character. Later files win.
    """
    result: dict[str, dict[str, list[str]]] = {}
    for path in paths:
        with path.open(encoding="utf-8-sig", newline="") as source:
            for row in csv.DictReader(source):
                pinyin = row["pinyin"]
                key = pinyin if pinyin == "*" else pinyin_key(pinyin)
                if values := ast.literal_eval(row["hanviet"]):
                    result.setdefault(row["char"], {})[key] = values
    return result


def load_variants(path: Path) -> dict[str, tuple[str, ...]]:
    """Traditional and simplified forms of each character (Unihan)."""
    variants: dict[str, list[str]] = {}
    with zipfile.ZipFile(path) as archive:
        with archive.open("Unihan_Variants.txt") as source:
            for raw in source:
                line = raw.decode("utf-8").rstrip("\r\n")
                if not line or line.startswith("#"):
                    continue
                fields = line.split("\t")
                if len(fields) != 3 or fields[1] not in {"kTraditionalVariant", "kSimplifiedVariant"}:
                    continue
                character = chr(int(fields[0][2:], 16))
                equivalents = [chr(int(value, 16)) for value in re.findall(r"U\+([0-9A-Fa-f]{4,6})", fields[2])]
                if equivalents:
                    variants.setdefault(character, []).extend(equivalents)
                    for equivalent in equivalents:
                        variants.setdefault(equivalent, []).append(character)
    return {key: tuple(dict.fromkeys(value)) for key, value in variants.items()}


def load_reading_counts(path: Path) -> dict[str, dict[str, int]]:
    """Corpus frequency of each reading of a character (Unihan kHanyuPinlu)."""
    counts: dict[str, dict[str, int]] = {}
    with zipfile.ZipFile(path) as archive, archive.open("Unihan_Readings.txt") as source:
        for raw in source:
            fields = raw.decode("utf-8").rstrip("\r\n").split("\t")
            if len(fields) == 3 and fields[1] == "kHanyuPinlu":
                counts[chr(int(fields[0][2:], 16))] = {
                    pinyin_key(reading): int(count)
                    for reading, count in re.findall(r"([^\s(]+)\((\d+)\)", fields[2])
                }
    return counts


def load_hanzi(path: Path) -> dict[str, dict[str, str]]:
    result: dict[str, dict[str, str]] = {}
    with path.open(encoding="utf-8") as source:
        for line_number, line in enumerate(source, start=1):
            if not line.strip():
                continue
            try:
                item = json.loads(line)
            except json.JSONDecodeError as error:
                raise ValueError(f"Invalid Make Me a Hanzi JSON at {path}:{line_number}") from error
            character = item.get("character")
            if character:
                result.setdefault(
                    character,
                    {
                        "radical": item.get("radical") or "",
                        "decomposition": item.get("decomposition") or "",
                        "meaning": item.get("definition") or "",
                    },
                )
    return result


def is_hanzi(character: str) -> bool:
    codepoint = ord(character)
    return 0x3400 <= codepoint <= 0x4DBF or 0x4E00 <= codepoint <= 0x9FFF
