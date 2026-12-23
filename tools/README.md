# Công cụ cắt MP3 theo từng câu (`slice_chapter_audio.py`)

Dành cho **file MP3 cả chương mà bạn đã sở hữu hợp lệ** (tự ghi âm, đã mua hoặc được cấp phép). Script tự động chuẩn hóa tên sách theo `assets/data/books_66_vi.json` và xuất file đúng chuẩn tên của ứng dụng **Ghi Lòng**:

```text
{MÃ_SÁCH}_{CHƯƠNG}_{CÂU}.mp3
Ví dụ: JHN_3_16.mp3, PSA_23_1.mp3, EPH_2_8-9.mp3
```

## 1. Cài đặt (chỉ cần làm 1 lần)

Yêu cầu **Python 3.9+** và **ffmpeg** (không cần cài thêm gói `pip` nào):

- **macOS:** `brew install ffmpeg`
- **Windows:** `winget install Gyan.FFmpeg`
- **Ubuntu / Debian:** `sudo apt install ffmpeg`

## 2. Ba cách sử dụng

### Cách A — Cắt nhanh 1 câu duy nhất (chính xác tuyệt đối)
Nghe file MP3 chương bằng QuickTime / VLC / Audacity để xem mốc bắt đầu & kết thúc rồi chạy:

```bash
python3 tools/slice_chapter_audio.py \
  -i giang_chuong_3.mp3 \
  --book "Giăng" \
  -c 3 \
  --verse 16 \
  --start 01:08.9 \
  --end 01:18.4 \
  -o output_mp3
```
→ Tạo file `output_mp3/JHN_3_16.mp3`.

Có thể cắt **cụm nhiều câu** (như Ê-phê-sô 2:8-9) bằng `--verse 8-9` → `EPH_2_8-9.mp3`.

### Cách B — Cắt hàng loạt theo file mốc thời gian (`CSV` hoặc `JSON`)
Xem file mẫu [sample_timestamps.csv](sample_timestamps.csv):

```bash
python3 tools/slice_chapter_audio.py \
  -i giang_chuong_3.mp3 \
  --book JHN \
  -c 3 \
  --timestamps tools/sample_timestamps.csv \
  --only 16 \
  -o output_mp3
```

*Mẹo:* Cũng hỗ trợ file JSON dạng mảng `[{"verse": "16", "start": "01:08.9", "end": "01:18.4"}]` hoặc object `{"timings": [{"verse": "16", "start_ms": 68900, "end_ms": 78400}]}`.

### Cách C — Tự động phát hiện khoảng lặng giữa các câu
Phù hợp khi file đọc rõ ràng, có ngắt nghỉ giữa từng câu:

```bash
# Bước 1: Xem trước (--dry-run) để kiểm tra số đoạn phát hiện có khớp số câu không
python3 tools/slice_chapter_audio.py \
  -i thi_thien_23.mp3 \
  --book "Thi Thiên" \
  -c 23 \
  --auto-silence \
  --noise -35dB \
  --min-silence 0.65 \
  --skip-intro 1 \
  --dry-run

# Bước 2: Bỏ --dry-run để cắt thật (có thể thêm --only 1 để chỉ lấy câu 1)
```

## 3. Tùy chọn hữu ích
- `--pad 0.12`: đệm thêm 0.12 giây ở đầu và cuối mỗi câu để tránh cắt cụt âm.
- `--copy`: cắt siêu nhanh không mã hóa lại (nếu thấy lệch nhẹ vài phần mười giây thì bỏ `--copy`).
- `--dry-run`: xem trước danh sách file đầu ra và câu lệnh `ffmpeg` trước khi cắt thật.
