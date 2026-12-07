# OPEN_QUESTIONS — Những điểm chưa chốt & Sai khác phát hiện trên Web

> Tài liệu này liệt kê các vấn đề phát hiện trực tiếp trong mã nguồn web và các quyết định cần chủ dự án xác nhận trước/trong khi code Flutter.

## 1. Sai khác & Lỗi nhỏ phát hiện trên mã nguồn Web
1. **`DictationTakePage` chưa bọc `ProtectedRoute` trong `frontend/src/App.jsx` (dòng 70):**
   - Route `/courses/:testId/dictation` đang để public ở `App.jsx`, nhưng endpoint `GET /api/exam/{testId}/dictation` ở `ExamController.java` (dòng 99) gắn `@PreAuthorize("isAuthenticated()")` bắt buộc đăng nhập.
   - **Đề xuất cho Mobile:** Bọc route Dictation trong `AuthGuard` (yêu cầu đăng nhập trước khi mở màn hình) để tránh gọi API rồi mới bị văng `401`.
2. **Thiếu file `/apple-touch-icon.png`:**
   - `frontend/index.html` (dòng 7) khai báo `<link rel="apple-touch-icon" sizes="180x180" href="/apple-touch-icon.png" />`, nhưng file này không tồn tại trong `frontend/public/` (chỉ có `favicon.png`, `favicon.svg`, `icons.svg`, `logo1.png`).
   - **Trên Mobile:** Dùng `logo1.png` làm nguồn tạo App Icon Android & iOS qua `flutter_launcher_icons`.
3. **Nút `Tiếng Việt` / `Tiếng Anh` trong Trợ lý AI Nuna dễ gây hiểu nhầm:**
   - Trên web (`AiAssistantWidget.jsx` dòng 2240–2244), nút này chỉ đổi ngôn ngữ nhận diện đầu vào cho **Micro** (`vi-VN` / `en-US`), còn `PLATFORM_SYSTEM_PROMPT` ở `AiAssistantServiceImpl.java` (dòng 86) luôn yêu cầu Nuna trả lời bằng **tiếng Việt**.
   - **Cần xác nhận:** Trên Mobile giữ nguyên hành vi như web (đổi nhãn rõ hơn thành `Mic: Việt` / `Mic: Anh`) hay muốn hỗ trợ trả lời song ngữ?
4. **Cột `test_comment.parent_id` có trong SQL nhưng chưa dùng ở Java/UI:**
   - Bảng `test_comment` trong `database/toeic_elearning.sql` có cột `parent_id` tự tham chiếu, nhưng `TestComment.java` và `CourseDetailPage.jsx` hiện chỉ triển khai bình luận phẳng 1 cấp. Mobile chỉ làm bình luận 1 cấp theo API hiện có.
5. **Enum `RoleType.java` chỉ liệt kê `ROLE_USER` và `ROLE_ADMIN`:**
   - Trong DB (`role`) và `@PreAuthorize` có `ROLE_TEACHER`, nhưng `RoleType.java` chưa thêm hằng `ROLE_TEACHER`. Trên Flutter cần định nghĩa đủ 3 enum (`ROLE_USER`, `ROLE_TEACHER`, `ROLE_ADMIN`).
6. **Comment trong `LoginRateLimitService.java` ghi "cửa sổ trượt 15 phút" nhưng code chạy "cửa sổ cố định 15 phút":**
   - Logic `ON DUPLICATE KEY UPDATE` reset sau 15 phút kể từ `window_started_at` (fixed window). Không ảnh hưởng client nhưng cần hiểu đúng khi hiển thị thông báo chờ `429`.

---

## 2. Câu hỏi cần chủ dự án chốt cho bản Mobile
1. **Phạm vi Admin & Test Builder 200 câu trên điện thoại:**
   - Chủ dự án muốn làm **đầy đủ 100%** cả 5 màn hình Admin + trình soạn 200 câu (`TestManagement`) trên điện thoại, hay chỉ làm **quản trị gọn** (Dashboard, Khóa user, Duyệt giáo viên, Xem giao dịch, Sửa metadata/VIP/xuất bản đề) còn việc nhập mới 200 câu để ở Web/Tablet?
2. **Cấu hình Deep Link & App Link cho PayOS:**
   - Backend hiện trả `returnUrl` về `${FRONTEND_URL}/payment/result?txnRef=...`. Chủ dự án có triển khai Android App Links (`.well-known/assetlinks.json`) / iOS Universal Links (`apple-app-site-association`) trên domain web để tự nhảy về app sau khi thanh toán PayOS, hay người dùng đóng trình duyệt in-app rồi bấm nút `"Kiểm tra trạng thái thanh toán"` trong app?
3. **Google Sign-In trên Android & iOS:**
   - Để `google_sign_in` hoạt động trên máy thật, cần cung cấp **SHA-1 / SHA-256** của keystore debug/release lên Google Cloud Console (Android) và tạo **iOS OAuth Client ID** (gắn `REVERSED_CLIENT_ID` vào `Info.plist`) cùng thuộc một Google Cloud Project với `GOOGLE_CLIENT_ID` backend.
4. **Lưu nháp Dictation (`localStorage` trên web):**
   - Trên web, tiến độ nghe chép chính tả lưu ở `localStorage` của trình duyệt (không đồng bộ server). Trên Mobile lưu bằng `shared_preferences` theo từng thiết bị là đủ hay cần giữ nguyên như web?
5. **Giao diện Sáng / Tối (Theme):**
   - Bản web chỉ có Light Editorial. Bản Mobile giữ duy nhất Light Editorial như web hay có cần bổ sung Dark Mode?
6. **Địa chỉ & giờ hỗ trợ trang Liên hệ:**
   - Email `trananhvu314159@gmail.com` và số/Zalo `0359 906 510` đã được chép đúng từ screenshot web `17_lien_he.png`. Screenshot/tài liệu hiện có không hiển thị địa chỉ cơ sở hoặc khung giờ hỗ trợ cụ thể; cần bổ sung nếu muốn đưa hai thông tin này lên mobile.

## 3. Thiếu hợp đồng dữ liệu cho Test Builder
1. **Schema `CreateTestRequest` chưa được mô tả:** `API_CONTRACT.md` chỉ nêu tên DTO cho `POST/PUT /api/exam/create`, `/api/exam/update/{testID}` và các endpoint đề riêng lớp. Tài liệu chưa chỉ rõ cấu trúc `parts`, `contextQuestions`, `questions`, trường bắt buộc và định dạng liên kết media. Mobile chưa gửi payload tự suy đoán để tránh tạo đề sai cấu trúc hoặc làm hỏng dữ liệu; cần bổ sung schema request đầy đủ từ backend trước khi hoàn thành Test Builder 200 câu (F-033, F-042).
2. **Thiếu API đọc bảng tin và thông tin chi tiết lớp:** hợp đồng hiện liệt kê `/api/classrooms/mine` nhưng không có endpoint GET riêng cho chi tiết lớp/thông báo. Mobile chưa thể tải lại các announcement cũ sau khi mở lại màn hình.
