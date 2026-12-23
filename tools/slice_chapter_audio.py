#!/usr/bin/env python3
"""
Công cụ cắt file MP3 cả chương Kinh Thánh (do bạn sở hữu hợp lệ)
thành từng file MP3 câu lẻ theo chuẩn tên của ứng dụng Ghi Lòng:
    {BOOK_CODE}_{CHAPTER}_{VERSE}.mp3
Ví dụ: JHN_3_16.mp3, PSA_23_1.mp3, EPH_2_8-9.mp3

Yêu cầu: Python 3.9+ và ffmpeg (không cần cài thêm thư viện Python nào).
  - macOS:   brew install ffmpeg
  - Windows: winget install Gyan.FFmpeg
  - Ubuntu:  sudo apt install ffmpeg

Ví dụ sử dụng:
  1) Cắt chính xác 1 câu:
     python3 tools/slice_chapter_audio.py -i john3.mp3 --book "Giăng" -c 3 \\
       --verse 16 --start 01:10.5 --end 01:19.2 -o out_mp3

  2) Cắt hàng loạt theo file CSV/JSON mốc thời gian:
     python3 tools/slice_chapter_audio.py -i john3.mp3 --book JHN -c 3 \\
       --timestamps tools/sample_timestamps.csv -o out_mp3

  3) Tự động phát hiện khoảng lặng giữa các câu:
     python3 tools/slice_chapter_audio.py -i psa23.mp3 --book "Thi Thiên" -c 23 \\
       --auto-silence --noise -35dB --min-silence 0.65 --dry-run
"""

from __future__ import annotations

import argparse
import csv
import json
import re
import shutil
import subprocess
import sys
import unicodedata
from dataclasses import dataclass
from pathlib import Path
from typing import Iterable, List, Optional, Sequence, Tuple


@dataclass(frozen=True)
class VerseSegment:
    verse: str
    start_sec: float
    end_sec: float

    @property
    def duration(self) -> float:
        return max(0.0, self.end_sec - self.start_sec)


def remove_diacritics(text: str) -> str:
    decomposed = unicodedata.normalize("NFD", text)
    stripped = "".join(ch for ch in decomposed if unicodedata.category(ch) != "Mn")
    return stripped.replace("đ", "d").replace("Đ", "D")


def normalize_book_key(text: str) -> str:
    key = remove_diacritics(text).lower().strip()
    key = re.sub(r"[-_.\s]+", "", key)
    if key.startswith("iii"):
        key = "3" + key[3:]
    elif key.startswith("ii"):
        key = "2" + key[2:]
    elif key.startswith("i") and re.match(
        r"^(isamu|isuk|icacv|icor|ites|itim|iphi|igian)", key
    ):
        key = "1" + key[1:]
    return key


def load_books_catalog(script_dir: Path) -> List[dict]:
    candidates = [
        script_dir.parent / "assets" / "data" / "books_66_vi.json",
        Path.cwd() / "assets" / "data" / "books_66_vi.json",
    ]
    for path in candidates:
        if path.is_file():
            with path.open("r", encoding="utf-8") as fh:
                return json.load(fh)
    return []


def resolve_book_code(raw_book: str, books: Sequence[dict]) -> str:
    cleaned = raw_book.strip()
    if not cleaned:
        raise ValueError("Tên/mã sách không được để trống.")

    upper = cleaned.upper()
    for book in books:
        if book.get("code", "").upper() == upper:
            return book["code"].upper()

    target_key = normalize_book_key(cleaned)
    for book in books:
        names = [
            book.get("name", ""),
            book.get("shortName", ""),
            *book.get("aliases", []),
        ]
        for candidate in names:
            if candidate and normalize_book_key(candidate) == target_key:
                return book["code"].upper()

    # Fallback: nếu không tìm thấy file books_66_vi.json hoặc người dùng tự nhập mã USFM hợp lệ.
    if re.fullmatch(r"[1-3]?[A-Z]{2,4}", upper):
        return upper

    raise ValueError(
        f"Không nhận diện được sách '{raw_book}'. "
        "Vui lòng dùng mã USFM (VD: JHN, PSA, PHP, 1CO) hoặc đúng tên tiếng Việt (VD: \"Giăng\", \"Thi Thiên\")."
    )


def sanitize_verse_label(verse: str) -> str:
    label = verse.strip().replace(" ", "").replace("–", "-").replace("—", "-")
    if not label or not re.fullmatch(r"[0-9][0-9a-zA-Z,-]*", label):
        raise ValueError(f"Số/khoảng câu không hợp lệ: '{verse}'")
    return label


def parse_timestamp(value: str | int | float) -> float:
    """Chuyển đổi mốc thời gian (giây hoặc HH:MM:SS.mmm / MM:SS.mmm) sang giây (float)."""
    if isinstance(value, (int, float)):
        sec = float(value)
        if sec < 0:
            raise ValueError(f"Mốc thời gian không được âm: {value}")
        return sec

    raw = str(value).strip()
    if not raw:
        raise ValueError("Mốc thời gian trống.")

    if ":" not in raw:
        sec = float(raw.replace(",", "."))
        if sec < 0:
            raise ValueError(f"Mốc thời gian không được âm: {raw}")
        return sec

    parts = raw.replace(",", ".").split(":")
    if len(parts) not in (2, 3):
        raise ValueError(f"Định dạng thời gian không hợp lệ: '{raw}'")

    nums = [float(p) for p in parts]
    if any(n < 0 for n in nums):
        raise ValueError(f"Mốc thời gian không được âm: '{raw}'")

    if len(nums) == 2:
        minutes, seconds = nums
        return minutes * 60.0 + seconds
    hours, minutes, seconds = nums
    return hours * 3600.0 + minutes * 60.0 + seconds


def format_timestamp(seconds: float) -> str:
    seconds = max(0.0, seconds)
    mins = int(seconds // 60)
    hrs = mins // 60
    mins = mins % 60
    rem = seconds - (hrs * 3600 + mins * 60)
    if hrs > 0:
        return f"{hrs:02d}:{mins:02d}:{rem:06.3f}"
    return f"{mins:02d}:{rem:06.3f}"


def load_segments_from_file(path: Path) -> List[VerseSegment]:
    suffix = path.suffix.lower()
    content = path.read_text(encoding="utf-8-sig")

    raw_rows: List[Tuple[str, float, float]] = []
    if suffix == ".json":
        data = json.loads(content)
        if isinstance(data, dict) and isinstance(data.get("timings"), list):
            items = data["timings"]
        elif isinstance(data, list):
            items = data
        else:
            raise ValueError(
                "File JSON phải là mảng [{\"verse\",\"start\",\"end\"}] hoặc object có \"timings\"."
            )

        for idx, item in enumerate(items, start=1):
            if not isinstance(item, dict):
                raise ValueError(f"Dòng JSON #{idx} không phải object.")
            verse = str(
                item.get("verse")
                or item.get("verse_number")
                or item.get("label")
                or ""
            ).strip()
            if "start_ms" in item and "end_ms" in item:
                start = float(item["start_ms"]) / 1000.0
                end = float(item["end_ms"]) / 1000.0
            else:
                start = parse_timestamp(item["start"])
                end = parse_timestamp(item["end"])
            raw_rows.append((verse, start, end))
    elif suffix == ".csv":
        reader = csv.reader(content.splitlines())
        for idx, row in enumerate(reader):
            if not row or all(not c.strip() for c in row):
                continue
            if len(row) < 3:
                raise ValueError(f"Dòng CSV #{idx + 1} cần ít nhất 3 cột: verse,start,end")
            col0, col1, col2 = row[0].strip(), row[1].strip(), row[2].strip()
            if idx == 0 and col0.lower() in ("verse", "cau", "câu", "v"):
                continue
            raw_rows.append((col0, parse_timestamp(col1), parse_timestamp(col2)))
    else:
        raise ValueError("Chỉ hỗ trợ file mốc thời gian .csv hoặc .json")

    segments: List[VerseSegment] = []
    for verse, start, end in raw_rows:
        label = sanitize_verse_label(verse)
        if end <= start:
            raise ValueError(
                f"Câu {label}: mốc kết thúc ({end:.3f}s) phải lớn hơn bắt đầu ({start:.3f}s)."
            )
        segments.append(VerseSegment(verse=label, start_sec=start, end_sec=end))
    return segments


def parse_silencedetect_log(
    log_text: str,
    total_duration: float,
    min_segment_sec: float = 0.8,
) -> List[Tuple[float, float]]:
    """Chuyển log ffmpeg silencedetect thành danh sách đoạn có giọng nói (start, end)."""
    silences: List[Tuple[float, float]] = []
    current_start: Optional[float] = None

    for line in log_text.splitlines():
        m_start = re.search(r"silence_start:\s*([0-9.]+)", line)
        if m_start:
            current_start = float(m_start.group(1))
            continue
        m_end = re.search(r"silence_end:\s*([0-9.]+)", line)
        if m_end:
            end_val = float(m_end.group(1))
            start_val = current_start if current_start is not None else 0.0
            silences.append((start_val, end_val))
            current_start = None

    if current_start is not None:
        silences.append((current_start, total_duration))

    speech_segments: List[Tuple[float, float]] = []
    cursor = 0.0
    for s_start, s_end in silences:
        if s_start - cursor >= min_segment_sec:
            speech_segments.append((cursor, s_start))
        cursor = max(cursor, s_end)

    if total_duration - cursor >= min_segment_sec:
        speech_segments.append((cursor, total_duration))
    return speech_segments


def parse_only_filter(raw: Optional[str]) -> Optional[set[str]]:
    if not raw:
        return None
    return {sanitize_verse_label(part) for part in raw.split(",") if part.strip()}


def build_output_filename(book_code: str, chapter: int, verse_label: str) -> str:
    return f"{book_code.upper()}_{chapter}_{sanitize_verse_label(verse_label)}.mp3"


def probe_duration(input_file: Path) -> float:
    ffprobe = shutil.which("ffprobe")
    if not ffprobe:
        raise RuntimeError(
            "Không tìm thấy 'ffprobe'. Hãy cài ffmpeg đầy đủ (bao gồm ffprobe)."
        )
    proc = subprocess.run(
        [
            ffprobe,
            "-v",
            "error",
            "-show_entries",
            "format=duration",
            "-of",
            "default=noprint_wrappers=1:nokey=1",
            str(input_file),
        ],
        capture_output=True,
        text=True,
        check=True,
    )
    return float(proc.stdout.strip())


def detect_speech_segments(
    input_file: Path,
    noise: str,
    min_silence: float,
    min_segment_sec: float,
) -> List[Tuple[float, float]]:
    ffmpeg = shutil.which("ffmpeg")
    if not ffmpeg:
        raise RuntimeError("Không tìm thấy 'ffmpeg' trong PATH.")
    total_duration = probe_duration(input_file)
    proc = subprocess.run(
        [
            ffmpeg,
            "-hide_banner",
            "-i",
            str(input_file),
            "-af",
            f"silencedetect=noise={noise}:d={min_silence}",
            "-f",
            "null",
            "-",
        ],
        capture_output=True,
        text=True,
        check=False,
    )
    return parse_silencedetect_log(
        proc.stderr,
        total_duration=total_duration,
        min_segment_sec=min_segment_sec,
    )


def build_ffmpeg_slice_command(
    ffmpeg_bin: str,
    input_file: Path,
    output_file: Path,
    start_sec: float,
    end_sec: float,
    pad_sec: float = 0.0,
    stream_copy: bool = False,
    total_duration: Optional[float] = None,
) -> List[str]:
    padded_start = max(0.0, start_sec - pad_sec)
    padded_end = end_sec + pad_sec
    if total_duration is not None:
        padded_end = min(total_duration, padded_end)
    duration = max(0.05, padded_end - padded_start)

    cmd = [
        ffmpeg_bin,
        "-hide_banner",
        "-loglevel",
        "error",
        "-y",
        "-ss",
        f"{padded_start:.3f}",
        "-t",
        f"{duration:.3f}",
        "-i",
        str(input_file),
        "-vn",
    ]
    if stream_copy:
        cmd += ["-c", "copy"]
    else:
        cmd += ["-codec:a", "libmp3lame", "-q:a", "4"]
    cmd.append(str(output_file))
    return cmd


def export_segments(
    input_file: Path,
    output_dir: Path,
    book_code: str,
    chapter: int,
    segments: Iterable[VerseSegment],
    pad_sec: float,
    stream_copy: bool,
    dry_run: bool,
    only_filter: Optional[set[str]] = None,
    total_duration: Optional[float] = None,
) -> int:
    ffmpeg_bin = shutil.which("ffmpeg") or "ffmpeg"
    if not dry_run and not shutil.which("ffmpeg"):
        raise RuntimeError(
            "Không tìm thấy 'ffmpeg'. Cài nhanh:\n"
            "  - macOS:   brew install ffmpeg\n"
            "  - Windows: winget install Gyan.FFmpeg\n"
            "  - Ubuntu:  sudo apt install ffmpeg"
        )

    if not dry_run:
        output_dir.mkdir(parents=True, exist_ok=True)

    exported = 0
    for seg in segments:
        if only_filter and seg.verse not in only_filter:
            continue
        out_name = build_output_filename(book_code, chapter, seg.verse)
        out_path = output_dir / out_name
        cmd = build_ffmpeg_slice_command(
            ffmpeg_bin=ffmpeg_bin,
            input_file=input_file,
            output_file=out_path,
            start_sec=seg.start_sec,
            end_sec=seg.end_sec,
            pad_sec=pad_sec,
            stream_copy=stream_copy,
            total_duration=total_duration,
        )
        prefix = "[DRY-RUN]" if dry_run else "[CẮT]"
        print(
            f"{prefix} {out_name}  "
            f"({format_timestamp(seg.start_sec)} -> {format_timestamp(seg.end_sec)}, "
            f"{seg.duration:.2f}s)"
        )
        if dry_run:
            print("   ", " ".join(cmd))
        else:
            subprocess.run(cmd, check=True)
        exported += 1
    return exported


def build_arg_parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(
        description=(
            "Cắt file MP3 cả chương Kinh Thánh (bạn sở hữu hợp lệ) thành từng file "
            "câu lẻ {BOOK}_{CHAPTER}_{VERSE}.mp3 cho ứng dụng Ghi Lòng."
        )
    )
    parser.add_argument(
        "-i", "--input", required=True, type=Path, help="Đường dẫn file MP3 cả chương."
    )
    parser.add_argument(
        "-b",
        "--book",
        required=True,
        help="Tên tiếng Việt hoặc mã sách USFM (VD: \"Giăng\", \"Thi Thiên\", JHN, PSA).",
    )
    parser.add_argument(
        "-c", "--chapter", required=True, type=int, help="Số chương / Thi Thiên."
    )
    parser.add_argument(
        "-o",
        "--output-dir",
        type=Path,
        default=Path("output_mp3"),
        help="Thư mục lưu các file MP3 đầu ra (mặc định: output_mp3).",
    )

    mode = parser.add_mutually_exclusive_group(required=True)
    mode.add_argument(
        "--timestamps",
        type=Path,
        help="File CSV (verse,start,end) hoặc JSON chứa mốc thời gian từng câu.",
    )
    mode.add_argument(
        "--auto-silence",
        action="store_true",
        help="Tự phát hiện khoảng lặng giữa các câu bằng ffmpeg silencedetect.",
    )
    mode.add_argument(
        "--verse",
        help="Chế độ cắt nhanh 1 câu duy nhất (đi kèm --start và --end).",
    )

    parser.add_argument("--start", help="Mốc bắt đầu (cho --verse), VD: 01:10.5")
    parser.add_argument("--end", help="Mốc kết thúc (cho --verse), VD: 01:19.2")
    parser.add_argument(
        "--start-verse",
        type=int,
        default=1,
        help="Số câu bắt đầu khi dùng --auto-silence (mặc định: 1).",
    )
    parser.add_argument(
        "--skip-intro",
        type=int,
        default=0,
        help="Bỏ qua N đoạn đầu (ví dụ lời giới thiệu chương) khi dùng --auto-silence.",
    )
    parser.add_argument(
        "--noise",
        default="-35dB",
        help="Ngưỡng im lặng cho --auto-silence (mặc định: -35dB).",
    )
    parser.add_argument(
        "--min-silence",
        type=float,
        default=0.65,
        help="Độ dài khoảng lặng tối thiểu tính bằng giây (mặc định: 0.65).",
    )
    parser.add_argument(
        "--min-segment",
        type=float,
        default=1.0,
        help="Độ dài tối thiểu của 1 đoạn nói tính bằng giây (mặc định: 1.0).",
    )
    parser.add_argument(
        "--only",
        help="Chỉ xuất một số câu nhất định, cách nhau bởi dấu phẩy (VD: 16,17 hoặc 5-6).",
    )
    parser.add_argument(
        "--pad",
        type=float,
        default=0.12,
        help="Đệm thêm số giây đầu/cuối tránh cắt cụt chữ (mặc định: 0.12s).",
    )
    parser.add_argument(
        "--copy",
        action="store_true",
        help="Dùng stream copy (-c copy) siêu nhanh không mã hóa lại (có thể lệch vài trăm ms).",
    )
    parser.add_argument(
        "--dry-run",
        action="store_true",
        help="Chỉ in trước danh sách file & câu lệnh ffmpeg, chưa cắt file thật.",
    )
    return parser


def main(argv: Optional[Sequence[str]] = None) -> int:
    parser = build_arg_parser()
    args = parser.parse_args(argv)

    if args.chapter < 1:
        parser.error("--chapter phải >= 1")
    if not args.dry_run and not args.input.is_file():
        print(f"Lỗi: không tìm thấy file đầu vào: {args.input}", file=sys.stderr)
        return 1

    books = load_books_catalog(Path(__file__).resolve().parent)
    book_code = resolve_book_code(args.book, books)
    only_filter = parse_only_filter(args.only)
    total_duration: Optional[float] = None

    if args.verse:
        if not args.start or not args.end:
            parser.error("Chế độ --verse bắt buộc phải có cả --start và --end.")
        start_sec = parse_timestamp(args.start)
        end_sec = parse_timestamp(args.end)
        if end_sec <= start_sec:
            parser.error("--end phải lớn hơn --start.")
        segments = [
            VerseSegment(
                verse=sanitize_verse_label(args.verse),
                start_sec=start_sec,
                end_sec=end_sec,
            )
        ]
    elif args.timestamps:
        segments = load_segments_from_file(args.timestamps)
    else:
        speech = detect_speech_segments(
            input_file=args.input,
            noise=args.noise,
            min_silence=args.min_silence,
            min_segment_sec=args.min_segment,
        )
        total_duration = probe_duration(args.input)
        trimmed = speech[args.skip_intro :]
        segments = [
            VerseSegment(
                verse=str(args.start_verse + idx),
                start_sec=start,
                end_sec=end,
            )
            for idx, (start, end) in enumerate(trimmed)
        ]
        print(
            f"Phát hiện {len(speech)} đoạn nói "
            f"(bỏ qua {args.skip_intro} đoạn đầu -> xuất {len(segments)} câu)."
        )

    if not args.dry_run and total_duration is None and shutil.which("ffprobe"):
        try:
            total_duration = probe_duration(args.input)
        except Exception:
            total_duration = None

    count = export_segments(
        input_file=args.input,
        output_dir=args.output_dir,
        book_code=book_code,
        chapter=args.chapter,
        segments=segments,
        pad_sec=args.pad,
        stream_copy=args.copy,
        dry_run=args.dry_run,
        only_filter=only_filter,
        total_duration=total_duration,
    )
    print(f"Hoàn tất: {count} file ({'xem trước' if args.dry_run else 'đã lưu'} tại {args.output_dir}).")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
