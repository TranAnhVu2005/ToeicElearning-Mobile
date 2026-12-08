# OPEN_QUESTIONS — Những điểm chưa chốt & Sai khác phát hiện trên Web

> Tài liệu này liệt kê các sai khác nhỏ ở backend/web và những điểm cần lưu ý khi triển khai thực tế trên thiết bị di động.

## 1. Sai khác & Lỗi nhỏ phát hiện trên mã nguồn Web
1. **`DictationTakePage` chưa bọc `ProtectedRoute` trong `frontend/src/App.jsx` (dòng 70):**
   - Route `/courses/:testId/dictation` đang để public ở Web, nhưng endpoint `GET /api/exam/{testId}/dictation` ở `ExamController.java` bắt buộc đăng nhập.
   - **Trên Mobile:** Đã bọc route Dictation trong `DictationAuthGuard` và `GoRouter` redirect để yêu cầu đăng nhập trước khi mở màn hình.
2. **Thiếu file `/apple-touch-icon.png` trên Web:**
   - Trên Mobile sử dụng `assets/branding/` (`logo1.png`) làm nguồn App Icon Android & iOS.
3. **Nút `Tiếng Việt` / `Tiếng Anh` trong Trợ lý AI Nuna:**
   - Nút này đổi ngôn ngữ nhận diện đầu vào cho Micro (`vi-VN` / `en-US`) và ngôn ngữ đọc TTS (`vi` / `en`), trong khi `PLATFORM_SYSTEM_PROMPT` ở backend trả lời bằng tiếng Việt.
4. **Cột `test_comment.parent_id` có trong SQL nhưng chưa dùng ở Java/UI:**
   - Mobile chỉ triển khai bình luận phẳng 1 cấp đúng theo `TestComment` API hiện có.
5. **Enum `RoleType.java` chỉ liệt kê `ROLE_USER` và `ROLE_ADMIN`:**
   - Trong DB và `@PreAuthorize` có `ROLE_TEACHER`. Mobile xử lý đủ cả 3 vai trò (`ROLE_USER`, `ROLE_TEACHER`, `ROLE_ADMIN`) qua `RoleUtils`.
6. **Giới hạn tốc độ đăng nhập (`LoginRateLimitService.java`):**
   - Backend chạy cửa sổ cố định 15 phút (fixed window) theo IP và IP+định danh.

---

## 2. Cấu hình hạ tầng cần chủ dự án hoàn tất khi phát hành (Release)
1. **Cấu hình Deep Link & App Link cho PayOS:**
   - Backend hiện trả `returnUrl` về `${FRONTEND_URL}/payment/result?txnRef=...`. Nếu triển khai Android App Links (`.well-known/assetlinks.json`) / iOS Universal Links (`apple-app-site-association`) trên domain web, app sẽ tự nhảy về `/payment/result` sau khi thanh toán; ngoài ra Mobile luôn tự đồng bộ lại trạng thái khi quay về app (`AppLifecycleState.resumed`) và có nút `"Kiểm tra lại trạng thái"`.
2. **Google Sign-In trên Android & iOS:**
   - Khi build release trên máy thật, cần thêm **SHA-1 / SHA-256** keystore lên Google Cloud Console (Android) và cấu hình **iOS OAuth Client ID** (`REVERSED_CLIENT_ID` trong `Info.plist`) cùng Google Cloud Project với `GOOGLE_CLIENT_ID` của backend.
3. **API đọc danh sách thông báo lớp (`Stream`):**
   - Backend hiện không có bảng lưu riêng feed bảng tin (`POST /api/classrooms/{id}/announcements` phát thông báo vào hộp thư `Notification` + Gmail). Trên Mobile hiển thị rõ cơ chế gửi thông báo này ở tab Bảng tin.
