# SCREENS — Đặc tả chi tiết 20 Màn hình & Thành phần dùng chung

> Nguồn đối chiếu: `frontend/src/pages/` (15 file), `frontend/src/pages/admin/` (5 file), `frontend/src/components/`.

---

## 1. Màn hình Công khai & Xác thực

### 1.1. `HomePage` (`/`) — `frontend/src/pages/HomePage.jsx` + `components/home/*`
- **Thành phần:**
  1. `HeroSection`: Slideshow 4 ảnh (`background_sach.jpg`, `bangtrang.jpg`, `cacChuCai.jpg`, `toeic_980_co_ban_tay.jpg`), câu trích dẫn cố định `"To have another language is to possess a second soul."`, nút điều khiển trước/sau, chấm chọn slide, nút Tạm dừng/Tiếp tục, CTA `"Khám phá đề thi"` → `/courses`.
  2. `HomeLearningSection`: Khối giới thiệu lộ trình học kèm ảnh `lambai.jpg`.
  3. `FeaturedCoursesSection`: Masthead `"NEWS"`, hiển thị tối đa 2 thẻ đề nổi bật từ `GET /api/exam/list` (cover thật hoặc trạng thái `"Chưa có ảnh"`, badge VIP + giá VND hoặc Miễn phí).
  4. `HomeStudyOverviewSection`: Bảng tổng quan 7 Parts (Listening Part 1–4, Reading Part 5–7) kèm nút luyện nhanh từng Part.
- **Trạng thái:** Loading skeleton khi tải đề nổi bật; rỗng/lỗi có thông báo gọn và nút thử lại.

### 1.2. `CoursesPage` (`/courses`) — `frontend/src/pages/CoursesPage.jsx`
- **Thành phần:** Ô tìm kiếm từ khóa (`keyWord`), 4 chip lọc danh mục (`Tất cả` `ALL`, `Full Test (200 câu)` `FULL`, `Listening` `LISTENING`, `Reading` `READING`), bộ lọc gói đề (`isVip`: Tất cả / Miễn phí / Đề VIP) và sắp xếp (`createdAt`, `titleTest`), danh sách thẻ đề (10 đề/trang, hiển thị ảnh bìa hoặc `"Chưa có ảnh"`, nhãn `VIP · <giá> đ` / `Miễn phí`), thanh phân trang `Pagination`.
- **Trạng thái:** Loading; Empty `"Không tìm thấy đề thi phù hợp."`; Error kèm nút `"Thử lại"`.

### 1.3. `CourseDetailPage` (`/courses/:testId`) — `frontend/src/pages/CourseDetailPage.jsx`
- **Thành phần:** Header thông tin đề (`GET /api/exam/{testId}/access`), badge VIP/Miễn phí, CTA mua đề VIP nếu chưa sở hữu (`"Mở khóa đề VIP — <giá> đ"` → `POST /api/payments/vip/checkout` mở URL PayOS), **4 Tab chính:**
  1. `Luyện tập từng phần`: Chọn Part 1..7 + thời gian giới hạn hoặc không giới hạn → `"Bắt đầu luyện tập"` (`/courses/:testId/take?mode=part...`).
  2. `Làm Full Test`: Thông tin 200 câu / 120 phút → `"Bắt đầu làm bài"` (`/courses/:testId/take?mode=full`).
  3. `Chép chính tả`: Chọn Part 1–4 hoặc tất cả + tốc độ mặc định → `"Bắt đầu chép chính tả"` (`/courses/:testId/dictation`).
  4. `Thảo luận`: Danh sách bình luận (`GET /api/exam/{testId}/comments`), form thêm bình luận (1–2000 ký tự, yêu cầu đăng nhập), nút Sửa inline (của tác giả), nút Xóa (tác giả hoặc `ROLE_ADMIN`, mở modal xác nhận).
- **Khu vực phụ (khi đã đăng nhập):** Bảng lịch sử làm bài của riêng đề này (số điểm Nghe/Đọc, link sang `/results/:resultId`).

### 1.4. `LoginPage` (`/login`) — `frontend/src/pages/LoginPage.jsx`
- **Form:** `emailOrPhone` (Email hoặc Số điện thoại, bắt buộc), `userPassword` (Mật khẩu, bắt buộc, có nút hiện/ẩn mật khẩu).
- **Nút:** `"Đăng nhập"` (`POST /api/auth/login`), nút `"Đăng nhập bằng Google"` (`POST /api/auth/google`), link `"Đăng ký ngay"` → `/register`.
- **Thông báo đặc biệt:** Nếu URL có `?locked=true` hoặc API trả mã `2009`, hiện banner cảnh báo đỏ: `"Tài khoản của bạn đã bị khóa, vui lòng liên hệ quản trị viên"`.

### 1.5. `RegisterPage` (`/register`) — `frontend/src/pages/RegisterPage.jsx`
- **Form & Validate:**
  - `userName` (Họ và tên, bắt buộc).
  - `userEmail` (Email, regex `/^[^\s@]+@[^\s@]+\.[^\s@]+$/`).
  - `userNumberphone` (SĐT, regex `/^0[0-9]{9}$/` — bắt đầu bằng `0`, 10 chữ số).
  - `userPassword` (Mật khẩu, 6–100 ký tự).
  - `confirmPassword` (Xác nhận mật khẩu, bắt buộc khớp `userPassword` — `[Client-only]`).
- **Thông báo validate client:** `"Vui lòng nhập đầy đủ thông tin."`, `"Email không hợp lệ."`, `"Số điện thoại phải gồm 10 chữ số và bắt đầu bằng 0."`, `"Mật khẩu phải có ít nhất 6 ký tự."`, `"Mật khẩu xác nhận không khớp."`.

### 1.6. `ContactPage` (`/contact`) & `NotFoundPage` (`*`)
- `ContactPage.jsx`: Hiển thị địa chỉ, giờ hỗ trợ trực tiếp (tính theo giờ hiện tại UTC+7), nút sao chép / mở Email & Zalo.
- `NotFoundPage.jsx`: Minh họa & nút quay về Trang chủ `/` hoặc Danh mục đề `/courses`.

---

## 2. Màn hình Học tập, Phòng thi & Kết quả

### 2.1. `ExamTakePage` (`/courses/:testId/take`) — `frontend/src/pages/ExamTakePage.jsx`
- **Thành phần:**
  - Top bar cố định: nút `"Thoát"`, tên đề, đồng hồ đếm ngược (Full Test / Bài tập) hoặc stopwatch (Luyện Part), nút mở **Bảng câu hỏi (Palette 1..200)**, nút `"Nộp bài"`.
  - Vùng nội dung câu hỏi theo Part:
    - Audio player (Play/Pause, thanh tua, chọn tốc độ `0.5×`..`2×`, nút Reload File khi lỗi mạng).
    - Ảnh câu hỏi (Part 1, Part 3/4 nếu có — hỗ trợ chạm phóng to trên mobile).
    - Đoạn văn Part 6, Part 7 (tách bài đọc bằng `--- BÀI ĐỌC 2 ---` / `--- BÀI ĐỌC 3 ---`).
    - Các lựa chọn A–D (Part 2 chỉ hiện A/B/C), nút gắn cờ `"Đánh dấu"` (`flaggedQuestions`).
  - Bottom bar chuyển cụm/Part Trước – Sau.
- **Modal xác nhận:**
  1. **Thoát bài thi:** `"Bạn có chắc muốn rời khỏi bài thi? Tiến trình chưa nộp sẽ bị hủy nếu bạn chọn rời khỏi."` → Nút `"Ở lại làm tiếp"` / `"Rời khỏi bài thi"` (gọi `DELETE /api/exam/sessions/{id}`).
  2. **Nộp bài:** Hiển thị số câu đã làm / chưa làm → `"Xác nhận nộp bài"`. Tự động nộp khi hết giờ.

### 2.2. `DictationTakePage` (`/courses/:testId/dictation`) — `frontend/src/pages/DictationTakePage.jsx`
- **Thành phần:** Bộ lọc Part (`Tất cả`, `Part 1`..`Part 4`), Audio player (Play/Pause, tua ±3s, lặp đoạn `Repeat`, tốc độ `0.5×`..`2×`), ô nhập transcript người nghe được, danh sách số câu nghe, nút `"Kiểm tra kết quả"`, `"Bỏ qua vế này"`, `"Làm lại"`, tùy chọn `"Hiển thị đáp án đến dấu câu"` / `"Hiển thị toàn bộ đáp án"`, công tắc `"Xem bản dịch"`, Modal Tổng kết khi hoàn thành hết câu.
- **Hành vi đặc biệt:** Khung kết quả (Suffix LCS + che `*****`) tự ẩn khi chạm/gõ tiếp vào ô nhập liệu, hiện lại khi bấm Kiểm tra / Enter.

### 2.3. `TestResultPage` (`/results/:resultId`) — `frontend/src/pages/TestResultPage.jsx`
- **Thành phần:**
  - Thẻ tổng điểm: hiển thị `ESTIMATED_SCALED` (điểm `10–990`, kèm điểm `Nghe`/`Đọc` và lưu ý *"Điểm ước tính tham khảo"*) hoặc `RAW_CORRECT_COUNT` (số câu đúng / tổng số câu), thời gian làm bài, số câu đúng/sai/bỏ trống.
  - Nút `"Luyện lại các câu sai"` (nếu có câu sai/bỏ trống → mở `ExamTakePage` với `sourceResultId`).
  - Nút `"Hỏi Nuna câu này"` trên từng câu hỏi → mở Trợ lý Nuna kèm sẵn `resultId` + `questionId` + `questionNumber`.
  - Bảng điều hướng số câu (`1..200`, tô màu xanh đúng / đỏ sai / xám bỏ trống) — chạm để cuộn mượt tới câu và highlight 1.8 giây.
  - Chi tiết từng câu: đáp án đã chọn, đáp án đúng, giải thích, transcript & bản dịch.

---

## 3. Cá nhân, Thông báo, PayOS & Giáo viên

### 3.1. `ProfilePage` (`/profile`) — `frontend/src/pages/ProfilePage.jsx`
- **4 Tab (`?tab=`):**
  1. `profile` (Hồ sơ): Sửa `userName`, `userEmail`, `userNumberphone` (regex `^0[0-9]{9}$`), chọn ảnh đại diện (preview trước, JPEG/PNG ≤ 5 MiB) → `"Lưu thay đổi"`.
  2. `security` (Bảo mật): Nếu `hasLocalPassword == true` hiện form Đổi mật khẩu (`oldPassword`, `newPassword`, `confirmPassword`); nếu `canSetLocalPassword == true` (Google-only) hiện nút xác thực lại Google + nhập mật khẩu mới.
  3. `history` (Lịch sử làm bài): Lọc theo đề/chế độ, chạm để mở `/results/:resultId`.
  4. `payments` (Lịch sử thanh toán): Danh sách giao dịch PayOS cá nhân phân trang (`GET /api/payments/me`), mã đơn `Ubuntu Mono`, số tiền VND, trạng thái (`PENDING`, `SUCCESS`, `FAILED`, `CANCELLED`, `EXPIRED`).

### 3.2. `NotificationsPage` (`/notifications`) — `frontend/src/pages/NotificationsPage.jsx`
- **Thành phần:** Header thống kê (`Tổng cộng`, `Chưa đọc`, `Đã đọc`), bộ lọc 6 danh mục (`ALL`, `EXAM`, `ASSIGNMENT`, `CLASSROOM`, `PAYMENT`, `SYSTEM`), công tắc `"Chỉ hiện chưa đọc"`, nút `"Đọc tất cả"`, nút `"Xóa đã đọc"`, danh sách thông báo (chạm để đánh dấu đã đọc & mở `targetUrl`, nút xóa từng thông báo), thanh `Pagination`.
- **Trạng thái rỗng:** Hiển thị minh họa `toby_sleeping.png`.

### 3.3. `TeacherApplicationPage` (`/teacher/application`) — `frontend/src/pages/TeacherApplicationPage.jsx`
- **Thành phần:** Quy trình 3 bước, form giới thiệu kinh nghiệm (`statement`) + nút `"Gửi hồ sơ & Thanh toán PayOS"`.
- **Hiển thị theo trạng thái (`TeacherApplicationStatus`):**
  - `PENDING_PAYMENT`: nút `"Thanh toán ngay"` hoặc `"Tạo lại mã thanh toán QR"` nếu đơn cũ hết hạn.
  - `PENDING_REVIEW`: banner thông báo đang chờ Admin duyệt.
  - `APPROVED`: thông báo đã nâng `ROLE_TEACHER` + nút vào `/classrooms`.
  - `REJECTED`: hiển thị `rejectionReason` từ Admin + cho phép nộp lại.

### 3.4. `PaymentResultPage` (`/payment/result`) — `frontend/src/pages/PaymentResultPage.jsx`
- **Hành vi:** Lấy `txnRef`/`orderCode` từ query → gọi `GET /api/payments/me/{txnRef}` (server đồng bộ PayOS thật) → hiển thị trạng thái `SUCCESS` / `PENDING` (kèm nút `"Kiểm tra lại trạng thái"`) / `FAILED` / `CANCELLED` / `EXPIRED`, cùng nút về `/courses`, `/teacher/application` hoặc `/profile?tab=payments`.

---

## 4. Lớp học (`ClassroomsPage` — `/classrooms`)
*Nguồn: `frontend/src/pages/ClassroomsPage.jsx`*
- **Màn hình danh sách lớp:**
  - Nút `"Tham gia lớp học"` (nhập `classCode`, hỗ trợ tự điền từ `?joinCode=...`).
  - Nút `"Tạo lớp học mới"` (chỉ hiện với `ROLE_TEACHER`: nhập `className` ≤ 120, `description` ≤ 2000).
  - Thẻ lớp học hiển thị banner (`bannerUrl` hoặc 1 trong 8 `themeColor`), tên lớp, tên giáo viên, sĩ số, trạng thái thành viên (`APPROVED` / `PENDING`).
- **Màn hình chi tiết lớp (4 Tab):**
  1. **Bảng tin (`Stream`):** Banner lớp (GV có nút `"Tùy chỉnh giao diện"` chọn 8 màu hoặc ảnh bìa mẫu/upload, nút `"Chỉnh sửa lớp"`, mã lớp `joinCode` + nút copy + `"Đổi mã lớp"`), Hộp `"Sắp đến hạn"`, form đăng thông báo bảng tin (GV, gửi thông báo tới Hộp thư Thông báo in-app và Gmail học viên; backend không có bảng lưu riêng feed bảng tin).
  2. **Bài tập trên lớp (`Classwork`):**
     - Khu **Tài liệu học tập**: GV tải PDF (≤ 10 MiB), xem dung lượng đã dùng/512 MiB; HV & GV bấm **"Xem trước PDF"** (stream `/preview`) hoặc **"Tải về"** (signed URL 5p); GV có nút xóa (xác nhận).
     - Khu **Bài tập**: GV bấm `"Giao bài tập"` (chọn Đề thi assignable hoặc upload PDF riêng, đặt `deadline` + `latePolicy`), sửa hạn nộp, xóa bài tập, hoặc bấm `"Quản lý đề riêng lớp"` (mở `TestManagementPage` nhúng). HV bấm `"Làm bài"` (nếu là đề TOEIC) hoặc `"Nộp bài PDF"` / `"Nộp lại PDF"` (≤ 10 MiB + `note`).
  3. **Mọi người (`People`):** GV xem danh sách `PENDING` / `APPROVED` / `BLOCKED`, nút `"Mời qua Gmail"` (nhập tối đa 100 email + lời nhắn), nút Duyệt / Chặn / Xóa thành viên.
  4. **Điểm số (`Grades`):**
     - **HV:** Thẻ tổng quan điểm trung bình các bài đã chấm & danh sách trạng thái từng bài (`Đã nộp`, `Nộp trễ`, `Chưa nộp`, `Quá hạn`, `Đã chấm`).
     - **GV:** Chọn bài tập → xem thẻ thống kê (`summary`), bảng học viên sắp xếp theo tên/điểm (`ASC`/`DESC`), nút xem bài làm chi tiết (`/results/:resultId?assignmentView=true` hoặc xem trước bài nộp PDF), form nhập nhận xét & điểm (`0–990` cho PDF).

---

## 5. Nhóm màn hình Quản trị Admin (`/admin/*`)
1. **`AdminDashboardPage` (`/admin/dashboard`):** Bộ lọc ngày (`from`..`to` ≤ 367 ngày) và số tháng (`1..24`), thẻ KPI (Online 5p, Login hôm nay/tháng, Phiên thi & Lượt nộp hôm nay/tháng), biểu đồ theo ngày/tháng, bảng Nhật ký `AuditEvent` phân trang.
2. **`UserManagementPage` (`/admin/users`):** Tìm kiếm theo tên/email/SĐT, sắp xếp (`userName`, `userEmail`, `isLocked`, `createdAt`, `totalScore`...), phân trang, nút `"Khóa"` / `"Mở khóa"` (hỏi xác nhận; không cho tự khóa mình).
3. **`TestManagementPage` (`/admin/tests` & Embedded cho Teacher):** Tìm kiếm, lọc trạng thái (`ALL`/`PUBLISHED`/`DRAFT`), bảng/danh sách đề, nút Thêm đề mới / Sửa đề / Sửa nhanh Metadata (tên, cover, `isVip`, `vipPriceVnd`, trạng thái) / Xuất bản / Chuyển nháp / Xóa (`ARCHIVED`/`DELETED`). Trình soạn thảo Full-screen gồm 5 mẫu đề nhanh (`Full Test 200`, `Listening 100`, `Reading 100`, `Mini Test 50`, `Cấu trúc đề`), tự động lưu nháp cục bộ, upload media `privateExamMedia=true`, Modal kiểm tra điều kiện xuất bản và Modal xác nhận thoát khi chưa lưu.
4. **`PaymentManagementPage` (`/admin/payments`):** Thanh tìm kiếm từ khóa + 4 bộ lọc (`status`, `productType`, `from`, `to`), nút `"Tìm kiếm"` / `"Đặt lại"`, danh sách giao dịch phân trang, chạm để mở Modal chi tiết đối soát (`payosOrderCode`, `payosReference`, `payosCode`, `payosStatus`).
5. **`TeacherApplicationsPage` (`/admin/teacher-applications`):** Lọc theo trạng thái (`PENDING_REVIEW`, `APPROVED`, `REJECTED`, `PENDING_PAYMENT`), nút `"Duyệt"` (mở xác nhận nâng `ROLE_TEACHER`) và `"Từ chối"` (bắt buộc nhập lý do).

---

## 6. Thành phần dùng chung (`components/common/`)
- **`AiAssistantWidget`:** Nút nổi FAB hình Toby/Nuna (`TobyMascot.jsx`); khi mở hiện khung chat nền `anh_cho_ban_sung.jpg` phủ kem bán trong suốt, chip gợi ý nhanh 1 dòng, bong bóng chat tích hợp nút `Đọc`/`Dừng` + `Chép`, thanh nhập liệu có **1 nút Micro duy nhất**, nút đổi ngôn ngữ Micro (`Tiếng Việt`/`Tiếng Anh`) và nút `Tự đọc`.
- **`Toast` / `Modal` / `Pagination` / `UserAvatar` / `ErrorBoundary`:** Chuẩn hóa hiển thị thông báo 4 mức (`success`, `error`, `warning`, `info`), hộp thoại xác nhận, phân trang `isFirst`/`isLast`, avatar fallback chữ cái đầu.
