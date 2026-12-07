# TOEIC Learning — Bộ đặc tả chuyển đổi sang Flutter Mobile (`ForMobile/`)

Thư mục này chứa toàn bộ đặc tả nghiệp vụ, API, mô hình dữ liệu, thiết kế UI/UX, tài nguyên ảnh/icon và lộ trình triển khai để xây dựng ứng dụng **Flutter (Android + iOS)** tương đương bản web **TOEIC Learning**, dùng lại **100% backend Spring Boot hiện có**.

---

## 1. Cách chạy Backend hiện có (dùng chung cho Web & Mobile)

### Yêu cầu môi trường
- **Java 17+**, **Maven Wrapper** (`backend/mvnw.cmd` hoặc `./mvnw`), **MySQL 8+ / MariaDB** (local hoặc Cloud MySQL).
- Import schema chuẩn từ `database/toeic_elearning.sql` (23 bảng, 3 vai trò, 7 Part, 20 bộ đề ETS/YBM `PUBLISHED`).

### Biến môi trường Backend (chỉ ghi TÊN biến — cấu hình trong `backend/.env` hoặc OS env)
| Nhóm | Tên biến môi trường | Ghi chú |
|---|---|---|
| Database | `DB_URL`, `DB_USERNAME`, `DB_PASSWORD` | Kết nối MySQL |
| Auth & JWT | `JWT_SECRET` (bắt buộc, Base64 ≥ 32 bytes), `JWT_EXPIRATION` (mặc định `86400000` ms = 24h), `GOOGLE_CLIENT_ID` | `GOOGLE_CLIENT_ID` phải khớp Web Client ID dùng cho Google Sign-In |
| Server & CORS | `PORT` (mặc định `8080`), `SPRING_PROFILES_ACTIVE` (`prod` khi deploy), `APP_CORS_ALLOWED_ORIGINS`, `FRONTEND_URL`, `APP_BUSINESS_TIME_ZONE` (`Asia/Ho_Chi_Minh`), `APP_REPORTING_TIME_ZONE` (`Asia/Ho_Chi_Minh`), `JPA_SHOW_SQL` (`false`), `JPA_DDL_AUTO` (`update`/`validate`) | Mobile native không bị chặn CORS, nhưng `FRONTEND_URL` vẫn dùng cho link trong email & PayOS return |
| Cloudinary | `CLOUDINARY_CLOUD_NAME`, `CLOUDINARY_API_KEY`, `CLOUDINARY_API_SECRET` | Lưu ảnh/audio đề thi (`public` / `authenticated`) và PDF lớp học (`raw/private`) |
| PayOS | `PAYOS_CLIENT_ID`, `PAYOS_API_KEY`, `PAYOS_CHECKSUM_KEY`, `PAYOS_API_BASE_URL`, `PAYOS_FRONTEND_RESULT_URL`, `TEACHER_APPLICATION_FEE_VND` (mặc định `2000`) | Thanh toán đề VIP và phí hồ sơ giáo viên |
| AI Nuna | `GEMINI_API_KEY`, `GEMINI_API_URL` | Chat văn bản & Voice chat |
| Gmail SMTP | `MAIL_HOST` (`smtp.gmail.com`), `MAIL_PORT` (`465`), `MAIL_USERNAME`, `MAIL_PASSWORD` | Gửi email mời lớp, bảng tin, giao bài tập |
| Quota & Cleanup | `CLASSROOM_STORAGE_QUOTA_BYTES` (`536870912` = 512 MiB), `APP_EXAM_SESSION_CLEANUP_DELAY_MS` (`300000` = 5 phút) | Tùy chọn |

### Lệnh khởi chạy Backend local
```powershell
cd backend
.\mvnw.cmd spring-boot:run
# Hoặc đóng gói và chạy file WAR:
.\mvnw.cmd clean package -DskipTests
java -jar target\toeicLearning-0.0.1-SNAPSHOT.war
```
Backend lắng nghe tại `http://localhost:8080/api`.

---

## 2. Cách cấu hình & chạy ứng dụng Flutter Mobile

### Truyền cấu hình bằng `--dart-define` (KHÔNG dùng `.env` chứa secret)
| Tên biến `--dart-define` | Ý nghĩa | Ví dụ |
|---|---|---|
| `API_BASE_URL` | Địa chỉ gốc REST API (bắt buộc có `/api` ở cuối) | `http://10.0.2.2:8080/api` |
| `GOOGLE_SERVER_CLIENT_ID` | Google OAuth Web Client ID (trùng `GOOGLE_CLIENT_ID` của backend để lấy `idToken` hợp lệ) | `<your-web-client-id>.apps.googleusercontent.com` |
| `SUPPORT_EMAIL` | Email hỗ trợ hiển thị ở màn hình Liên hệ (tùy chọn) | `support@example.com` |

### Kết nối từ từng thiết bị phát triển tới Backend local (`localhost:8080`)
1. **Android Emulator:**
   ```bash
   flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8080/api
   ```
2. **iOS Simulator:**
   ```bash
   flutter run --dart-define=API_BASE_URL=http://localhost:8080/api
   ```
3. **Điện thoại Android thật qua cáp USB (`adb reverse` — khuyên dùng):**
   ```bash
   adb reverse tcp:8080 tcp:8080
   flutter run --dart-define=API_BASE_URL=http://127.0.0.1:8080/api
   ```
4. **Điện thoại thật (Android/iOS) qua Wi-Fi cùng mạng LAN:**
   - Tra IP LAN máy chạy backend (ví dụ `192.168.1.25`), mở Firewall cổng `8080`:
   ```bash
   flutter run --dart-define=API_BASE_URL=http://192.168.1.25:8080/api
   ```
5. **Bản Production (HTTPS):**
   ```bash
   flutter build apk --release --dart-define=API_BASE_URL=https://toeicelearning.onrender.com/api
   ```

### Quyền HTTP (Cleartext) chỉ cho môi trường phát triển (Dev)
- **Android:** Tạo `android/app/src/debug/AndroidManifest.xml` bật `android:usesCleartextTraffic="true"` (hoặc `network_security_config.xml` chỉ mở cleartext cho `10.0.2.2`, `127.0.0.1`, `localhost`). Bản `release` **bắt buộc dùng HTTPS** (`usesCleartextTraffic="false"`).
- **iOS:** Chỉ cho phép `NSAllowsLocalNetworking = true` trong `Info.plist` bản debug; bản release giữ ATS HTTPS mặc định.

---

## 3. Cấu trúc thư mục `ForMobile/`
- `AGENTS.md`: quy tắc ngắn gọn cho agent code Flutter.
- `docs/`: 12 tài liệu đặc tả toàn diện (Overview, Feature Matrix, Screens, Navigation, API Contract, Data Models, Business Rules, Design System, Mobile Adaptation, Architecture, Plan, Open Questions).
- `assets_src/`: toàn bộ ảnh/icon đã copy từ bản web và `ASSET_MANIFEST.md`.
- `reference/`: hướng dẫn danh sách ảnh chụp màn hình 390px (`screenshots/`) và các file JSON mẫu đã ẩn danh (`samples/`).
