# PLAN — Lộ trình triển khai ứng dụng Flutter TOEIC Learning

> Toàn bộ Phase 0 → Phase 7 đã được triển khai hoàn chỉnh trong `lib/`. Tài liệu này lưu lại lộ trình và tiêu chí nghiệm thu của từng giai đoạn.

## Phase 0: Khởi tạo dự án & Core Nền tảng
- **Công việc:** Khởi tạo project Flutter, cấu hình `pubspec.yaml`, khai báo assets (`assets/images/`), tạo `Env` đọc `--dart-define`, cấu hình cleartext dev (`AndroidManifest` debug / `Info.plist`), thiết lập Editorial Theme (`Gelasio`, `Ubuntu Mono`, palette, `tabularFigures`), `DioClient` + Interceptor (`401` & `403-2009`), `SecureTokenStorage`, `GoRouter` shell (BottomNav 5 mục), và các widget dùng chung (`Toast`, `Modal`, `EmptyView`, `ErrorView`).
- **Tiêu chí hoàn thành:** App build & chạy được trên Android Emulator/iOS Simulator; kết nối được tới backend local; theme Editorial hiển thị đúng font `Gelasio` & `Ubuntu Mono`.

## Phase 1: Xác thực, Hồ sơ cá nhân & Heartbeat
- **Công việc:** Màn hình `LoginScreen` (LOCAL + `google_sign_in` + xử lý `?locked=true`), `RegisterScreen` (đủ validate client), `AuthNotifier` đồng bộ `GET /api/user/me`, `Heartbeat` 60s khi app `resumed`, `ProfileScreen` 4 tab (`profile` upload avatar ≤ 5 MiB, `security` đổi/đặt mật khẩu, `history`, `payments`), `ContactScreen`.
- **Tiêu chí hoàn thành:** Đăng nhập/đăng ký/Google OAuth thành công; token lưu trong `flutter_secure_storage`; khi Admin khóa tài khoản từ web thì app tự đăng xuất về `/login?locked=true` ở request kế tiếp.

## Phase 2: Trang chủ, Danh mục đề & Chi tiết đề
- **Công việc:** `HomeScreen` (Hero 4 slide có play/pause & `disableAnimations`, Lộ trình, tối đa 2 Đề nổi bật, Bảng 7 Parts), `CoursesScreen` (tìm kiếm, lọc `ALL`/`FULL`/`LISTENING`/`READING`, lọc gói `isVip`, sắp xếp, phân trang 10 đề/trang + `RefreshIndicator`), `CourseDetailScreen` (4 tab, kiểm tra quyền VIP, lịch sử đề, CRUD bình luận `TestComment` có modal xác nhận xóa).
- **Tiêu chí hoàn thành:** Xem/lọc/tìm kiếm 20 bộ đề ETS/YBM mượt mà; bình luận thêm/sửa/xóa hoạt động đúng theo vai trò tác giả/Admin.

## Phase 3: Phòng thi (Resumable ExamSession) & Xem kết quả
- **Công việc:** `ExamTakeScreen` (`POST /api/exam/sessions`, coalescing queue `PATCH .../answers`, snapshot cục bộ, `just_audio` chỉnh tốc độ `0.5×–2×` + Reload, ảnh zoom, Part 2 chỉ A/B/C, Part 7 tách bài đọc, Palette sheet `1..200`, `PopScope` xác nhận rời bài gọi `DELETE /api/exam/sessions/{id}`, nộp bài idempotent bằng `submissionKey` UUID v4). `TestResultScreen` (`ESTIMATED_SCALED` vs `RAW_CORRECT_COUNT`, xem giải thích/transcript, cuộn tới câu + highlight, nút `"Luyện lại các câu sai"`).
- **Tiêu chí hoàn thành:** Đang làm dở tắt app mở lại vẫn khôi phục đúng đáp án đã chọn & thời gian server; nộp bài 2 lần không bị tạo trùng kết quả.

## Phase 4: Nghe chép chính tả (Dictation) & Trợ lý AI Nuna
- **Công việc:** `DictationTakeScreen` (`GET /api/exam/{id}/dictation`, bộ `dictation_matcher.dart` Suffix LCS + tách vế ngoại lệ từ viết tắt, che `*****`, thanh điều khiển audio dính trên bàn phím ảo, lưu nháp cục bộ). `AiAssistantSheet` (FAB toàn cục tự ẩn trên `ExamTakeScreen`, chat văn bản + ngữ cảnh `resultId`/`questionId`, render Markdown giữ `<ol start>`, ghi âm WAV 16kHz mono bằng `record` ≤ 4 MiB / 45s gửi `/api/ai/voice-chat`, `speech_to_text`, nút đọc `/api/ai/tts` + `flutter_tts` + `Tự đọc`).
- **Tiêu chí hoàn thành:** Dictation gõ đúng tới dấu `.` tự mở vế kế tiếp; Nuna hỏi text/voice và đọc câu trả lời hoạt động ổn định cả tiếng Việt & tiếng Anh.

## Phase 5: Thanh toán PayOS (VIP & Giáo viên) & Thông báo
- **Công việc:** Luồng mua đề VIP (`POST /api/payments/vip/checkout` → mở `url_launcher`), `PaymentResultScreen` (nhận Deep Link + nút kiểm tra thủ công gọi `GET /api/payments/me/{ref}`), `TeacherApplicationScreen` (nộp hồ sơ, thanh toán PayOS, tạo lại QR khi hết hạn, hiển thị 4 trạng thái). `NotificationsScreen` (6 danh mục, lọc chưa đọc, đọc tất cả, xóa đã đọc, badge đồng bộ tức thời).
- **Tiêu chí hoàn thành:** Mua đề VIP hoặc nộp phí giáo viên xong quay lại app đồng bộ đúng trạng thái `SUCCESS` và tự mở khóa đề / chuyển `PENDING_REVIEW`.

## Phase 6: Lớp học trực tuyến, Xem trước PDF & Chấm bài
- **Công việc:** `ClassroomsScreen` danh sách lớp + tham gia bằng mã (`?joinCode=`) + tạo lớp (`ROLE_TEACHER`). Chi tiết lớp 4 tab: Bảng tin (banner 8 màu/ảnh, xoay mã, đăng thông báo), Bài tập trên lớp (upload PDF ≤ 10 MiB, **xem trước PDF native bằng `flutter_pdfview` từ `/preview` bytes**, tải xuống, giao bài tập TOEIC/PDF, học viên nộp/nộp lại bài PDF), Mọi người (mời ≤ 100 Gmail, duyệt/chặn/xóa), Điểm số (thống kê, sắp xếp, xem bài & chấm điểm `0–990` + nhận xét).
- **Tiêu chí hoàn thành:** Xem trước được PDF private trong app không cần trình duyệt ngoài; giáo viên giao bài/chấm bài & học viên nộp bài hoạt động đầy đủ.

## Phase 7: Nhóm màn hình Admin, Embedded Test Studio & Nghiệm thu
- **Công việc:** `AdminDashboardScreen` (KPI + biểu đồ thanh ngang Editorial theo tháng + Audit Events), `UserManagementScreen` (khóa/mở khóa + sắp xếp), `PaymentManagementScreen` (lọc khoảng ngày/trạng thái/loại + modal đối soát), `TeacherApplicationsAdminScreen` (duyệt/từ chối có lý do), `TestManagementScreen` (danh sách, metadata/VIP, xuất bản/nháp/xóa, và Test Builder toàn màn hình theo Part cho Admin/Teacher).
- **Tiêu chí hoàn thành:** Pass `flutter analyze` (0 errors); kiểm tra đủ 4 trạng thái Loading/Empty/Error/Success, touch target ≥ 48×48dp, bàn phím không che nút, Back Android không thoát nhầm phòng thi trên cả Android & iOS.

