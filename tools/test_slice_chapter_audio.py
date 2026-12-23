import json
import sys
import tempfile
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import slice_chapter_audio as sca  # noqa: E402


class SliceChapterAudioTests(unittest.TestCase):
    def setUp(self) -> None:
        self.books = sca.load_books_catalog(Path(__file__).resolve().parent)

    def test_resolve_book_code_supports_usfm_and_vietnamese(self) -> None:
        self.assertEqual(sca.resolve_book_code("JHN", self.books), "JHN")
        self.assertEqual(sca.resolve_book_code("Giăng", self.books), "JHN")
        self.assertEqual(sca.resolve_book_code("Thi-thiên", self.books), "PSA")
        self.assertEqual(sca.resolve_book_code("Thi Thiên", self.books), "PSA")
        self.assertEqual(sca.resolve_book_code("EXO", self.books), "EXO")
        self.assertEqual(sca.resolve_book_code("Xuất Ai Cập Ký", self.books), "EXO")
        self.assertEqual(sca.resolve_book_code("EZR", self.books), "EZR")
        self.assertEqual(sca.resolve_book_code("II Ti-mô-thê", self.books), "2TI")
        self.assertEqual(sca.resolve_book_code("2 Ti-mô-thê", self.books), "2TI")

    def test_parse_timestamp_formats(self) -> None:
        self.assertAlmostEqual(sca.parse_timestamp("12.5"), 12.5)
        self.assertAlmostEqual(sca.parse_timestamp("12,5"), 12.5)
        self.assertAlmostEqual(sca.parse_timestamp("01:08.900"), 68.9)
        self.assertAlmostEqual(sca.parse_timestamp("01:02:03.5"), 3723.5)
        with self.assertRaises(ValueError):
            sca.parse_timestamp("-1")

    def test_load_segments_from_csv_and_json(self) -> None:
        sample_csv = Path(__file__).resolve().parent / "sample_timestamps.csv"
        csv_segs = sca.load_segments_from_file(sample_csv)
        self.assertEqual(len(csv_segs), 4)
        self.assertEqual(csv_segs[2].verse, "16")
        self.assertAlmostEqual(csv_segs[2].start_sec, 68.9)

        with tempfile.TemporaryDirectory() as tmp:
            json_path = Path(tmp) / "timings.json"
            json_path.write_text(
                json.dumps(
                    {
                        "timings": [
                            {"verse": "8-9", "start_ms": 15000, "end_ms": 24500},
                        ]
                    }
                ),
                encoding="utf-8",
            )
            json_segs = sca.load_segments_from_file(json_path)
            self.assertEqual(len(json_segs), 1)
            self.assertEqual(json_segs[0].verse, "8-9")
            self.assertAlmostEqual(json_segs[0].start_sec, 15.0)
            self.assertAlmostEqual(json_segs[0].end_sec, 24.5)

    def test_parse_silencedetect_log(self) -> None:
        log = """
[silencedetect @ 0x1] silence_start: 0.0
[silencedetect @ 0x1] silence_end: 0.5 | silence_duration: 0.5
[silencedetect @ 0x1] silence_start: 5.2
[silencedetect @ 0x1] silence_end: 6.1 | silence_duration: 0.9
[silencedetect @ 0x1] silence_start: 11.4
[silencedetect @ 0x1] silence_end: 12.2 | silence_duration: 0.8
"""
        segs = sca.parse_silencedetect_log(log, total_duration=18.0, min_segment_sec=1.0)
        self.assertEqual(len(segs), 3)
        self.assertAlmostEqual(segs[0][0], 0.5)
        self.assertAlmostEqual(segs[0][1], 5.2)
        self.assertAlmostEqual(segs[2][0], 12.2)
        self.assertAlmostEqual(segs[2][1], 18.0)

    def test_build_output_filename_and_ffmpeg_cmd(self) -> None:
        self.assertEqual(sca.build_output_filename("jhn", 3, "16"), "JHN_3_16.mp3")
        self.assertEqual(sca.build_output_filename("eph", 2, "8-9"), "EPH_2_8-9.mp3")
        cmd = sca.build_ffmpeg_slice_command(
            ffmpeg_bin="ffmpeg",
            input_file=Path("in.mp3"),
            output_file=Path("out/JHN_3_16.mp3"),
            start_sec=68.9,
            end_sec=78.4,
            pad_sec=0.1,
            total_duration=100.0,
        )
        self.assertIn("-ss", cmd)
        self.assertIn("68.800", cmd)
        self.assertIn("-t", cmd)
        self.assertIn("9.700", cmd)


if __name__ == "__main__":
    unittest.main()
