import json
import tempfile
import unittest
from pathlib import Path

from dictionary_common import (
    load_cedict,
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


if __name__ == "__main__":
    unittest.main()
