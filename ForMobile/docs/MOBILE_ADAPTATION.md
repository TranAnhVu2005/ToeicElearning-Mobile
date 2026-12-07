# MOBILE_ADAPTATION — Chuyển thể giao diện & tính năng Web sang Flutter Mobile

## 1. Quy tắc chuyển thể mẫu giao diện (Web → Mobile)

| Mẫu giao diện Web | Chuyển thể trên Flutter Mobile |
|---|---|
| **Navbar ngang (Desktop) + Menu Hamburger** | **Bottom Navigation Bar 5 mục** (`Trang chủ`, `Đề thi`, `Lớp học`, `Thông báo`, `Cá nhân`) + **AppBar** đơn giản hiển thị tiêu đề, Streak & Menu phụ (nếu là Admin). |
| **AdminNavTabs (5 tab ngang)** | Tab ngang cuộn được (`TabBar(isScrollable: true)`) hoặc mục "Quản trị hệ thống" trong Tab Cá nhân dẫn tới danh sách 5 chức năng Admin. |
| **Bảng dữ liệu rộng** (`UserManagement`, `PaymentManagement`, `Grades`, `TestHistory`, `AuditEvents`) | Chuyển thành **Danh sách thẻ (Card List)** dọc thoáng: mỗi thẻ hiện 3–4 thông tin chính (Tiêu đề, Trạng thái có icon+màu, Số liệu `tabularFigures`, Thời gian) → chạm vào thẻ mở **Màn hình chi tiết** hoặc **Bottom Sheet**. |
| **Hover states** (viền xanh khi rà chuột ô câu hỏi, hover nút action) | Thay bằng **`InkWell` ripple nhẹ**, trạng thái `selected` viền xanh `#1D4ED8`, và **Long-press / nút `⋮` MoreVert** cho các action phụ (Sửa/Xóa bình luận, Duyệt/Chặn thành viên). |
| **Modal lớn trên Web** (Tạo bài tập, Tùy chỉnh lớp, Chi tiết giao dịch, Chat AI Nuna) | Chuyển thành **`showModalBottomSheet(isScrollControlled: true)`** (chiếm 75–90% màn hình, bo góc trên, kéo đóng được) hoặc **Full-screen route** mới (như Test Builder, PDF Viewer). |
| **Phòng thi 2 cột** (`Câu hỏi` bên trái + `Palette câu 1..200` sticky bên phải) | Cột đơn cuộn dọc cho câu hỏi; **Palette câu 1..200** chuyển thành nút góc trên AppBar mở **`DraggableScrollableSheet` / Bottom Sheet lưới số câu**. |
| **Trình duyệt phân trang web (`Pagination`)** | Dùng **Infinite Scroll** (tự tải trang tiếp theo khi cuộn gần cuối) **hoặc** nút `"Tải thêm"` + `RefreshIndicator` kéo để làm mới (giữ nguyên tham số `numberPage` 1-based). |

---

## 2. Yêu cầu công thái học & vòng đời Mobile (Bắt buộc)
1. **Touch target ≥ 48×48dp:** Mọi nút chọn đáp án A/B/C/D, ô số câu hỏi `1..200`, nút Play/Pause, nút Đóng modal tối thiểu `48×48dp`.
2. **SafeArea:** Bọc mọi màn hình bằng `SafeArea` (đặc biệt thanh điều khiển dưới đáy ở phòng thi `ExamTake`, `DictationTake` và khung nhập chat Nuna).
3. **Bàn phím che form (`Keyboard Avoidance`):** Bọc các màn hình có form (`Login`, `Register`, `Profile`, `DictationTake`, `CourseDetail` bình luận) trong `Scaffold(resizeToAvoidBottomInset: true)` + `SingleChildScrollView` / `ListView` tự cuộn tới ô đang focus.
4. **Nút Back hệ thống Android (`PopScope`):**
   - Trên **`ExamTakeScreen`**: chặn `PopScope(canPop: false)`, hiện hộp thoại xác nhận `"Rời khỏi bài thi"` (chỉ gọi `DELETE /api/exam/sessions/{id}` khi user bấm xác nhận rời đi; không tự hủy phiên nếu user chỉ thu nhỏ app ra nền!).
   - Trên **Test Builder / Form đang sửa dở**: cảnh báo `"Còn thay đổi chưa lưu"` 3 lựa chọn (`Tiếp tục chỉnh sửa` / `Lưu nháp & Thoát` / `Thoát không lưu`).
5. **Kéo để làm mới (`RefreshIndicator`):** Bọc quanh mọi màn hình danh sách (`Courses`, `Classrooms`, `Notifications`, `Profile History/Payments`, `Admin*`).

---

## 3. Tính năng Web KHÔNG chuyển thẳng được & Giải pháp thay thế trên Flutter

| Tính năng Web hiện tại | Lý do không chạy thẳng trên Mobile | Giải pháp thay thế trên Flutter |
|---|---|---|
| **`localStorage` lưu JWT** | Kém an toàn trên mobile, không mã hóa | Dùng **`flutter_secure_storage`** (Keystore Android / Keychain iOS). |
| **`sessionStorage` lưu nháp thi & `submissionKey`** | Không tồn tại trong Flutter | Lưu bằng **`shared_preferences`** (key theo `testId + mode + userId`) kết hợp state Riverpod trong phiên. |
| **Xem trước PDF (`Blob URL + <iframe> + Google Docs Viewer`)** | `URL.createObjectURL` & trình xem PDF trong `<iframe>` là API của trình duyệt | Tải byte PDF bằng **Dio** (`ResponseType.bytes`, tự kèm JWT) từ `/preview`, lưu file tạm trong `getTemporaryDirectory()` và render native bằng **`pdfrx`** (hỗ trợ zoom, cuộn trang mượt, không lộ link Cloudinary). |
| **Audio Player HTML5 `<audio>` + Popover tốc độ** | Thẻ `<audio>` chỉ có trên DOM web | Dùng **`just_audio`** (`setUrl`, `setSpeed(0.5..2.0)`, `seek`), tự dọn `dispose()` khi thoát màn hình. |
| **AI Voice: `Web Speech API` + `MediaRecorder` WAV 16kHz** | API riêng của trình duyệt | Dùng **`speech_to_text`** (nhận diện trực tiếp) và **`record`** cấu hình `AudioEncoder.wav`, `sampleRate: 16000`, `numChannels: 1` (khớp chuẩn backend ≤ 4 MiB / 45s không cần tự viết bộ encode WAV!). |
| **AI Text-to-Speech (`speechSynthesis` fallback)** | API riêng của trình duyệt | Gọi **`POST /api/ai/tts`** phát `audio/mpeg` bằng `just_audio`; fallback dùng **`flutter_tts`** khi offline/lỗi server. |
| **Phím tắt bàn phím Dictation (`Space`, `Alt+←/→`, `Ctrl+Enter`)** | Điện thoại dùng bàn phím ảo cảm ứng | Thay bằng **Thanh công cụ dính ngay trên bàn phím** (nút `Phát/Dừng`, `-3s`, `+3s`, `Kiểm tra`, `Bỏ qua vế`). |
| **PayOS Checkout & Redirect `/payment/result`** | Web mở tab/redirect trình duyệt | Mở `checkoutUrl` bằng **`url_launcher`** (`LaunchMode.inAppBrowserView` / `externalApplication`), nhận quay lại app qua **App Links (`app_links`)** + luôn đặt nút **"Tôi đã thanh toán — Kiểm tra trạng thái"** gọi `GET /api/payments/me/{txnRef}`. |
| **`@react-oauth/google`** | SDK riêng cho React Web | Dùng **`google_sign_in`** với `serverClientId = GOOGLE_SERVER_CLIENT_ID` (Web Client ID) để lấy `idToken` hợp lệ gửi lên `POST /api/auth/google` và `POST /api/user/setpassword`. |
| **`window.dispatchEvent` đồng bộ UI** | Event bus của trình duyệt | Dùng **Riverpod** (`ref.invalidate(...)` / `StateNotifier`) để đồng bộ tức thì số thông báo chưa đọc & ngữ cảnh AI Nuna. |

---

## 4. Khuyến nghị phạm vi Mobile cho `TestManagement` (Trình soạn thảo 200 câu)
- Nhập liệu 200 câu TOEIC + audio/ảnh từng Part trên màn hình 390px rất tốn thao tác.
- **Đề xuất:** Hỗ trợ đầy đủ trên Mobile phần **Xem danh sách đề, Sửa nhanh Metadata (tên, ảnh bìa, VIP, giá, PUBLISHED/DRAFT), Xóa/Lưu trữ**, và vẫn cung cấp trình tạo/sửa câu hỏi đầy đủ cho Admin/Teacher (dạng wizard theo từng Part), nhưng có ghi chú khuyến nghị dùng màn hình lớn (Tablet/Web) khi nhập mới trọn bộ 200 câu (xem `OPEN_QUESTIONS.md` #2).
