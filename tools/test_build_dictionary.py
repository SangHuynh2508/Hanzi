import json
import tempfile
import unittest
from pathlib import Path

from build_dictionary import _character_readings, _word_han_viet, hsk_rows, vietnamese_meanings
from dictionary_common import (
    load_cedict,
    load_cvdict,
    load_hanviet,
    load_hsk,
    normalize_vi,
    numbered_to_marked,
    parse_cedict_line,
    pinyin_key,
    to_plain,
)


ROOT = Path(__file__).resolve().parents[1]


class DictionaryCommonTests(unittest.TestCase):
    def test_normalizers_match_shared_contract(self) -> None:
        samples = json.loads((ROOT / "test/fixtures/normalize_samples.json").read_text(encoding="utf-8"))
        for source, expected in samples["to_plain"]:
            with self.subTest(source=source):
                self.assertEqual(to_plain(source), expected)
        for source, expected in samples["normalize_vi"]:
            with self.subTest(source=source):
                self.assertEqual(normalize_vi(source), expected)

    def test_numbered_pinyin_is_marked_like_the_dart_helper(self) -> None:
        self.assertEqual(numbered_to_marked("xue2 sheng5"), "xué sheng")
        self.assertEqual(numbered_to_marked("lv4"), "lǜ")
        self.assertEqual(numbered_to_marked("m2"), "m2")

    def test_pinyin_key_matches_numbered_and_marked_forms(self) -> None:
        self.assertEqual(pinyin_key("xue2 sheng5"), pinyin_key("xué sheng"))

    def test_cedict_parser_and_duplicate_merge(self) -> None:
        parsed = parse_cedict_line("學生 学生 [xue2 sheng5] /student/schoolchild/")
        self.assertEqual(parsed, ("學生", "学生", "xue2 sheng5", ("student", "schoolchild")))
        with tempfile.TemporaryDirectory(dir=ROOT / "tools") as directory:
            source = Path(directory) / "cedict.txt"
            source.write_text(
                "# CC-CEDICT\n"
                "學生 学生 [xue2 sheng5] /student/\n"
                "學生 学生 [xue2 sheng5] /schoolchild/\n",
                encoding="utf-8",
            )
            entries, duplicate_lines = load_cedict(source)
        self.assertEqual(duplicate_lines, 1)
        self.assertEqual(len(entries), 1)
        self.assertEqual(entries[0][3], ("student", "schoolchild"))

    def test_hsk_source_filters_to_legacy_levels_and_uses_lowest(self) -> None:
        data = [
            {
                "simplified": "测试",
                "level": ["new-3", "old-3", "old-2", "old-2"],
                "frequency": 20,
                "forms": [
                    {
                        "traditional": "測試",
                        "transcriptions": {"pinyin": "cè shì", "numeric": "ce4 shi4"},
                        "meanings": ["test"]
                    }
                ]
            },
            {
                "simplified": "新词",
                "level": ["new-1"],
                "forms": [{"traditional": "新詞", "transcriptions": {"numeric": "xin1 ci2"}, "meanings": ["new word"]}]
            }
        ]
        with tempfile.TemporaryDirectory(dir=ROOT / "tools") as directory:
            source = Path(directory) / "hsk.json"
            source.write_text(json.dumps(data, ensure_ascii=False), encoding="utf-8")
            result = load_hsk(source)
        self.assertEqual(set(result), {"测试"})
        self.assertEqual(result["测试"]["hsk_level"], 2)
        self.assertEqual(result["测试"]["pinyin"], "cè shì")

    def test_pinyin_key_keeps_tone_of_u_umlaut(self) -> None:
        self.assertNotEqual(pinyin_key("lu:3"), pinyin_key("lu:4"))
        for same in ("lü3", "lv3", "lǚ"):
            self.assertEqual(pinyin_key("lu:3"), pinyin_key(same))

    def test_surname_is_not_merged_with_common_word(self) -> None:
        text = "能 能 [Neng2] /surname Neng/\n能 能 [neng2] /can/\n"
        with tempfile.TemporaryDirectory(dir=ROOT / "tools") as directory:
            source = Path(directory) / "cedict.txt"
            source.write_text(text, encoding="utf-8")
            entries, _duplicates = load_cedict(source)
            meanings, _lines, _merged = load_cvdict(source)
        self.assertEqual([entry[2:] for entry in entries], [("Neng2", ("surname Neng",)), ("neng2", ("can",))])
        self.assertEqual(vietnamese_meanings(meanings, "能", "能", pinyin_key("neng2")), ("can",))

    def test_hsk_level_goes_to_the_common_reading_only(self) -> None:
        def row(traditional: str, pinyin: str, meaning: str) -> dict[str, object]:
            return {"traditional": traditional, "pinyin_key": pinyin_key(pinyin), "meaning_en": [meaning]}

        def picked(word: str, rows: list[dict[str, object]], readings: int = 1) -> list[object]:
            record = {"pinyin_keys": {row["pinyin_key"] for row in rows}, "readings": readings}
            chosen = hsk_rows(word, record, rows, {"和": {"he2": 9513, "he4": 9}, "长": {"zhang3": 1879, "chang2": 1179}})
            return [(row["traditional"], row["pinyin_key"]) for row in chosen]

        he = [row("咊", "he2", "old variant of 和[he2]"), row("和", "He2", "surname He"),
              row("和", "he4", "to compose a poem"), row("和", "he2", "and")]
        self.assertEqual(picked("和", he), [("和", "he2")])
        chang = [row("長", "chang2", "long"), row("長", "zhang3", "chief")]
        self.assertEqual(len(picked("长", chang, readings=2)), 2)
        thing = [row("東西", "dong1 xi1", "east and west"), row("東西", "dong1 xi5", "thing")]
        self.assertEqual(picked("东西", thing), [("東西", "dong1xi5")])

    def test_han_viet_follows_pinyin(self) -> None:
        with tempfile.TemporaryDirectory() as directory:
            source = Path(directory) / "hanviet.csv"
            source.write_text(
                "char,hanviet,pinyin\n長,['trường'],chang2\n長,['trưởng'],zhang3\n"
                "子,\"['tử', 'tý']\",zi3\n學,['học'],*\n京,['kinh'],*\n丫,[],*\n女,['nữ'],nu:3\n",
                encoding="utf-8",
            )
            readings = load_hanviet(source)
            corrections = Path(directory) / "corrections.csv"
            corrections.write_text("char,pinyin,hanviet\n長,chang2,['tràng']\n", encoding="utf-8")
            corrected = load_hanviet(source, corrections)

        def read(simplified: str, traditional: str, pinyin: str) -> str:
            return _word_han_viet(simplified, traditional, pinyin_key(pinyin), readings, {})

        self.assertEqual(read("学长", "學長", "xue2 zhang3"), "học trưởng")
        self.assertEqual(read("长", "長", "chang2"), "trường")
        self.assertEqual(read("女子", "女子", "nü3 zi5"), "nữ tử")  # neutral tone
        self.assertEqual(read("长", "長", "zhang4"), "trưởng")  # nearest sound
        self.assertEqual(read("长", "長", "ke1"), "trường")  # unknown: first listed
        self.assertEqual(read("丫", "丫", "ya5"), "")  # listed without a reading
        # A correction replaces only that character and pinyin.
        self.assertEqual(corrected["長"], {"chang2": ["tràng"], "zhang3": ["trưởng"]})
        # 北 is not in this list: must not become just "kinh".
        self.assertEqual(read("北京", "北京", "Bei3 jing1"), "")
        self.assertEqual(_character_readings("长", readings, {"长": ("長",)}), "trường, trưởng")


if __name__ == "__main__":
    unittest.main()
