# Ghi Lòng — Kinh Thánh 2010 (RVV11)

Ứng dụng **học thuộc lòng Kinh Thánh** theo bản dịch Truyền Thống Hiệu Đính 2010 (**RVV11**), thiết kế **offline-first** (ưu tiên hoạt động ngoại tuyến), lưu trữ dữ liệu cục bộ bằng SQLite/SharedPreferences, hỗ trợ đọc giọng nói (TTS), nhập/xuất dữ liệu JSON/CSV và tối ưu giao diện cho cả **iPhone** lẫn **iPad** (hỗ trợ xoay ngang/dọc, Split View và thanh điều hướng thích ứng).

## Tính năng chính

- **Offline-first**: Đọc, ôn tập và theo dõi tiến độ học thuộc không cần kết nối mạng.
- **Tối ưu iPhone & iPad**: Tự động chuyển giữa thanh điều hướng dưới (màn hình nhỏ) và `NavigationRail` bên cạnh (iPad / màn hình rộng).
- **Nhập / Xuất & Sao lưu**: Nhập danh mục 66 sách (JSON/CSV) và sao lưu/khôi phục tiến độ qua ứng dụng **Tệp (Files)** hoặc chia sẻ trực tiếp.
- **Đọc thành tiếng (TTS)**: Hỗ trợ nghe câu Kinh Thánh qua `flutter_tts` (sử dụng `AVSpeechSynthesizer` trên iOS/iPadOS).

---

## 3 cách cài đặt & dùng thử trên iPhone và iPad

### Cách 1: Safari PWA (Nhanh nhất, không cần máy Mac)

1. Đẩy mã nguồn lên GitHub (nhánh `main`).
2. Vào **Settings → Pages** trên repository và chọn **Source: GitHub Actions**. Workflow [`.github/workflows/deploy_pages.yml`](.github/workflows/deploy_pages.yml) sẽ tự động build và xuất bản ứng dụng lên đường dẫn HTTPS của GitHub Pages.
3. Mở đường dẫn GitHub Pages bằng **Safari** trên iPhone hoặc iPad.
4. Nhấn nút **Chia sẻ (Share)** → chọn **Thêm vào Màn hình chính (Add to Home Screen)** → **Thêm**.

> Mẹo: Với tên miền riêng (custom domain), chỉnh cờ `--base-href "/"` trong `.github/workflows/deploy_pages.yml`.

### Cách 2: GitHub Actions `.ipa` + Sideloadly / AltStore (Không cần máy Mac)

1. Trên GitHub repository, mở tab **Actions** → chọn workflow [`.github/workflows/ios_build.yml`](.github/workflows/ios_build.yml) → nhấn **Run workflow** (mặc định `build_mode: unsigned-ipa`).
2. Sau khi workflow chạy trên `macos-latest` hoàn tất, tải artifact **`GhiLong-unsigned.ipa`** (được lưu trong 30 ngày).
3. Cài đặt file `.ipa` lên iPhone/iPad bằng **Sideloadly** hoặc **AltStore** (Windows/macOS):
   - Kết nối thiết bị và đăng nhập Apple ID để ký cài đặt.
   - Trên iPhone/iPad, bật **Chế độ Nhà phát triển (Developer Mode)** tại *Cài đặt → Quyền riêng tư & Bảo mật*.
   - Nếu dùng Apple ID miễn phí, ứng dụng cần được ký lại/làm mới mỗi **7 ngày**.

### Cách 3: Cài trực tiếp bằng Xcode trên macOS

Yêu cầu: macOS có cài **Flutter SDK** (`>= 3.14.0` Dart SDK / Flutter stable), **Xcode** và **CocoaPods**.

```bash
flutter pub get
open ios/Runner.xcworkspace
```

1. Lưu ý mở **`ios/Runner.xcworkspace`** (không mở `Runner.xcodeproj`).
2. Trong Xcode, chọn target **Runner** → tab **Signing & Capabilities** → chọn **Team** (Apple ID cá nhân hoặc Developer Account).
3. Kết nối iPhone/iPad (hoặc chọn Simulator), chọn thiết bị đích và nhấn **Run** (`Cmd + R`).

*(Để phát hành lên **TestFlight / App Store**, chọn scheme **Release**, thực hiện **Product → Archive** → **Distribute App** trong Xcode.)*

---

## Thông tin cấu hình iOS / iPadOS

- **Tên hiển thị (`CFBundleDisplayName`)**: `Ghi Lòng`
- **Bundle Identifier**: `com.ghilong.ghiLongKinhThanh`
- **Phiên bản tối thiểu (`IPHONEOS_DEPLOYMENT_TARGET`)**: **iOS / iPadOS 15.0**
- **Thiết bị hỗ trợ (`TARGETED_DEVICE_FAMILY`)**: `"1,2"` (iPhone & iPad, không khóa `UIRequiresFullScreen` nên hỗ trợ Split View / Slide Over / Stage Manager)
- **Ngôn ngữ (`CFBundleLocalizations`)**: `vi`, `en`
- **Ứng dụng Tệp (Files)**: Đã bật `UIFileSharingEnabled` và `LSSupportsOpeningDocumentsInPlace` để người dùng dễ quản lý file JSON/CSV Kinh Thánh và bản sao lưu.
- **TestFlight**: Đã đặt `ITSAppUsesNonExemptEncryption = false` để bỏ qua bước xác nhận tuân thủ mã hóa xuất khẩu.

### Lưu ý kỹ thuật khi build native iOS

- **`flutter_tts` (4.2.5)**: Hiện chỉ cung cấp CocoaPods podspec (chưa có `Package.swift`) và khai báo `s.ios.deployment_target = '8.0'`. Khi build trên macOS, Flutter sẽ xử lý tích hợp CocoaPods; nếu Xcode cảnh báo hoặc báo lỗi deployment target quá cũ cho pod `flutter_tts`, hãy nâng target tối thiểu của pods lên `15.0` trong khối `post_install` của `ios/Podfile`.
- **Biểu tượng ứng dụng native (`AppIcon.appiconset`)**: Đầy đủ 19 kích thước iPhone/iPad/1024×1024 không kênh alpha, nhưng hiện vẫn là logo Flutter mặc định — nên thay bằng bộ icon Ghi Lòng trước khi phát hành TestFlight/App Store.
- **Môi trường kiểm thử**: Dự án có thể build/analyze/test trên Linux; các bước biên dịch iOS (`xcodebuild`, CocoaPods, ký `.ipa`) phải chạy trên macOS hoặc GitHub Actions `macos-latest`.
