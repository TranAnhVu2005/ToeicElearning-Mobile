# AGENTS.md — Hướng dẫn cho AI Agent xây dựng TOEIC Learning Mobile (Flutter)

## 1. Mục tiêu & Phạm vi
- Xây dựng ứng dụng **Flutter (Android + iOS)** tương đương đầy đủ chức năng với web **TOEIC Learning**, dùng lại **100% backend Spring Boot 4.1.0 hiện có** (không sửa backend).
- Ngôn ngữ giao diện: **Tiếng Việt** (giữ nguyên thuật ngữ, nhãn nút và thông báo như bản web).
- Thư mục `ForMobile/` là **nguồn sự thật duy nhất** cho giai đoạn code Flutter.

## 2. Thứ tự đọc tài liệu bắt buộc
1. [docs/OVERVIEW.md](docs/OVERVIEW.md) — mục đích, 3 vai trò (`ROLE_USER`, `ROLE_TEACHER`, `ROLE_ADMIN`), stack.
2. [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) — cấu trúc thư mục Flutter, thư viện chốt, state management, bảo mật token.
3. [docs/DESIGN_SYSTEM.md](docs/DESIGN_SYSTEM.md) — hệ thiết kế **Editorial** (palette, typography `Gelasio` + `Ubuntu Mono`, 8pt spacing, touch target ≥ 48×48dp).
4. [docs/MOBILE_ADAPTATION.md](docs/MOBILE_ADAPTATION.md) — quy tắc chuyển đổi từng mẫu UI web sang mobile.
5. [docs/NAVIGATION.md](docs/NAVIGATION.md) — 21 route trong `App.jsx`, bottom navigation, route guards theo vai trò.
6. [docs/API_CONTRACT.md](docs/API_CONTRACT.md) — toàn bộ 95 endpoint methods (96 paths) + 39 mã lỗi `ErrorCode`.
7. [docs/DATA_MODELS.md](docs/DATA_MODELS.md) — 23 entity/bảng MySQL + 7 enums.
8. [docs/BUSINESS_RULES.md](docs/BUSINESS_RULES.md) — quy tắc nghiệp vụ tách rõ `[Server-enforced]` và `[Client-only]`.
9. [docs/FEATURE_MATRIX.md](docs/FEATURE_MATRIX.md) — danh mục đầy đủ mọi tính năng (`F-001`..`F-085`) để theo dõi tiến độ.
10. [docs/SCREENS.md](docs/SCREENS.md) — đặc tả chi tiết từng màn hình, modal, form, thông báo nguyên văn.
11. [docs/PLAN.md](docs/PLAN.md) — lộ trình 8 giai đoạn triển khai và tiêu chí nghiệm thu.
12. [docs/OPEN_QUESTIONS.md](docs/OPEN_QUESTIONS.md) — điểm cần chốt trước khi code các phần nhạy cảm.
13. [assets_src/ASSET_MANIFEST.md](assets_src/ASSET_MANIFEST.md) — ảnh, icon đã copy và bảng ánh xạ icon Web → Flutter.

## 3. Quy tắc kỹ thuật & bảo mật bắt buộc
- **Token & Phiên đăng nhập:** Lưu JWT trong `flutter_secure_storage` (KHÔNG dùng `SharedPreferences` cho token). Đính kèm `Authorization: Bearer <token>` trên mọi request trừ `/auth/login`, `/auth/register`, `/auth/google`.
- **Xử lý lỗi phiên:** Chỉ xóa token và đẩy về màn hình Đăng nhập khi nhận HTTP `401` hoặc HTTP `403` có `code == 2009` (`USER_ACCOUNT_LOCKED`). Tuyệt đối **không** đăng xuất khi gặp `403` thiếu quyền VIP/lớp học.
- **Cấu hình API:** Đọc `API_BASE_URL` qua `--dart-define=API_BASE_URL=...` (phải bao gồm hậu tố `/api`). Không hardcode secret, API key, hay mật khẩu trong source Flutter.
- **Phân quyền:** Guard trên Flutter chỉ phục vụ UX; mọi quyền VIP, lớp học, bài tập, điểm số luôn tin theo phản hồi server. Không tự tính/gửi điểm thay server.
- **Resumable Exam & Idempotency:** Mọi lượt thi bắt buộc khởi tạo/khôi phục qua `POST /api/exam/sessions`, lưu nháp qua `PATCH /api/exam/sessions/{id}/answers` (coalescing queue), và nộp bài bằng `submissionKey` (UUID v4 cố định cho mỗi lượt thi).
- **Thời gian & Múi giờ:** Các trường `LocalDateTime` từ API không có offset (hiểu theo `Asia/Ho_Chi_Minh`, UTC+7). Luôn định dạng hiển thị theo UTC+7 (`vi_VN`).
- **Tài liệu PDF private:** Luôn tải byte từ `/preview` (có JWT) để render bằng PDF viewer native trong app; **không** gửi signed URL sang Google Docs Viewer trừ khi cần fallback.
- **Trợ lý AI Nuna:** Ẩn hoàn toàn và ngắt ghi âm/TTS khi đang ở màn hình phòng thi (`ExamTakeScreen`).

## 4. Quy tắc UI/UX Mobile
- Áp dụng **Editorial Design System**: nền trắng `#FFFFFF` / xám sáng `#F8FAFC`, chữ `#111111`/`#111827`, viền mảnh `1px #C9CDD3`, accent `#1D4ED8`, font `Gelasio` + `Ubuntu Mono` cho mã kỹ thuật, `tabularFigures` cho mọi số liệu/đồng hồ/điểm số.
- Mọi vùng chạm tương tác tối thiểu **48×48dp**; bọc `SafeArea`; xử lý bàn phím che form (`resizeToAvoidBottomInset` + `SingleChildScrollView`); xử lý nút Back Android (xác nhận thoát phòng thi / chưa lưu); hỗ trợ kéo để làm mới (`RefreshIndicator`) trên mọi màn hình danh sách.
- Mọi màn hình phải có đủ 4 trạng thái: **Loading**, **Empty**, **Error (có nút Thử lại)** và **Success**.

## 5. Quy trình làm việc cho Agent code Flutter
- Triển khai tuần tự theo từng mốc trong [docs/PLAN.md](docs/PLAN.md).
- Sau mỗi tính năng hoàn thành, cập nhật trạng thái trong `docs/FEATURE_MATRIX.md` (`Chưa làm` → `Hoàn thành`).
- Không bịa thêm API chưa có trong `docs/API_CONTRACT.md`; nếu phát hiện thiếu hoặc mâu thuẫn, ghi vào `docs/OPEN_QUESTIONS.md` và hỏi người dùng.
