# BUSINESS_RULES — Quy tắc nghiệp vụ & Kiểm tra dữ liệu

> Ký hiệu: **`[Server-enforced]`** = Backend đã thực thi; **`[Client-only]`** = Chỉ mới có ở Web Frontend, **ứng dụng Flutter bắt buộc phải cài đặt lại**.

---

## 1. Xác thực, Tài khoản & Bảo mật
- **Đăng ký (`RegisterPage.jsx`, `RegisterRequest.java`):**
  - `userName`: bắt buộc, không rỗng `[Server-enforced]`.
  - `userEmail`: bắt buộc, định dạng email (`/^[^\s@]+@[^\s@]+\.[^\s@]+$/` / `@Email`) `[Server-enforced]`.
  - `userNumberphone`: bắt buộc, đúng 10 chữ số bắt đầu bằng `0` (`^0\d{9}$`) `[Server-enforced]`.
  - `userPassword`: 6–100 ký tự `[Server-enforced]`.
  - `confirmPassword`: phải khớp `userPassword` **`[Client-only]`**.
- **Đăng nhập (`LoginPage.jsx`, `AuthServiceImpl.java`):**
  - `emailOrPhone` chấp nhận Email (có `@`) hoặc Số điện thoại `[Server-enforced]`.
  - Sai tài khoản/mật khẩu trả `400 INVALID_CREDENTIALS` (`2006`); tài khoản bị khóa trả `403 USER_ACCOUNT_LOCKED` (`2009`) ở cả LOCAL và Google OAuth `[Server-enforced]`.
  - Rate limit (`LoginRateLimitService.java`): cửa sổ cố định **15 phút**, tối đa 20 lần sai/IP và 8 lần sai/(IP + định danh); vượt ngưỡng trả `429 AUTH_RATE_LIMITED` (`2016`); tự dọn bucket cũ > 1 ngày mỗi 1 giờ `[Server-enforced]`.
- **Cập nhật hồ sơ & Đổi/Đặt mật khẩu (`ProfilePage.jsx`, `UserServiceImpl.java`):**
  - Avatar: chỉ nhận JPEG/PNG ≤ 5 MiB `[Server-enforced]`.
  - Đổi mật khẩu: xác minh mật khẩu cũ, mật khẩu mới khác mật khẩu cũ (6–100 ký tự) `[Server-enforced]`, khớp xác nhận mật khẩu **`[Client-only]`**. Thành công tăng `authVersion` → **buộc đăng nhập lại** `[Server-enforced]`.
  - Đặt mật khẩu cho tài khoản Google-only (`POST /api/user/setpassword`): cần Google `idToken` mới (`iat` ≤ 5 phút) + mật khẩu mới 6–100 ký tự, tăng `authVersion` `[Server-enforced]`.

---

## 2. Đề thi TOEIC, Phiên làm bài & Chấm điểm
- **Cấu trúc đề chuẩn 200 câu (`ExamServiceImpl.java`, `TestManagementPage.jsx`):**
  - Part 1: câu `1–6` (6 câu, ảnh + audio, chỉ nhãn A–D).
  - Part 2: câu `7–31` (25 câu, audio, **chỉ 3 lựa chọn A/B/C**, không hiện text option).
  - Part 3: câu `32–70` (39 câu = 13 context × 3 câu, audio bắt buộc, ảnh tùy chọn).
  - Part 4: câu `71–100` (30 câu = 10 context × 3 câu, audio bắt buộc, ảnh tùy chọn).
  - Part 5: câu `101–130` (30 câu đơn).
  - Part 6: câu `131–146` (16 câu = 4 đoạn × 4 câu; cho phép để trống `questionContent` với câu điền chỗ trống).
  - Part 7: câu `147–200` (54 câu: 10 bài đơn, 2 bài đôi, 3 bài ba; nhiều đoạn đọc trong 1 context tách bằng `--- BÀI ĐỌC 2 ---` / `--- BÀI ĐỌC 3 ---`).
- **Quyền truy cập đề (`ExamServiceImpl.java`):**
  - Đề hệ thống miễn phí (`isVip = false`, `PUBLISHED`): mọi user (làm bài cần đăng nhập).
  - Đề VIP (`isVip = true`): bắt buộc có `TestEntitlement` (mua 1 lần sở hữu vĩnh viễn, mở được cả khi đề đã gỡ khỏi catalog) `[Server-enforced]`.
  - Đề lớp học (`classroomId != null`): chỉ học viên `APPROVED` hoặc giáo viên chủ lớp `[Server-enforced]`.
- **Phiên làm bài `ExamSession` (`ExamServiceImpl.java`, `ExamTakePage.jsx`):**
  - Tạo/khôi phục qua `POST /api/exam/sessions` theo `scopeKey` và `testContentFingerprint` (SHA-256). `restartActive: false` khi vào phòng thi/tải lại `[Server-enforced]`.
  - TTL phiên: Full Test = 120 phút (+ 2 phút grace nộp); Assignment = theo `deadline`/`latePolicy` (nếu `ACCEPT_AND_MARK_LATE` cho thêm tối đa 24h); Luyện Part / Luyện câu sai = 24 giờ `[Server-enforced]`.
  - Lưu nháp đáp án: client gửi `PATCH` tuần tự qua hàng đợi gộp (coalescing queue) ngay mỗi khi chọn đáp án, đồng thời lưu snapshot cục bộ dự phòng **`[Client-only]`**.
  - Job dọn phiên quá hạn chạy mỗi **5 phút** (`ExamSessionCleanupService`) `[Server-enforced]`.
- **Nộp bài & Tính điểm (`ExamServiceImpl.java`):**
  - Chống nộp trùng bằng `submissionKey` (UUID v4) `[Server-enforced]`.
  - **Full Test (đủ 200 câu):** Quy đổi bảng điểm Listening (`0->5`, `1..75->c*5+10`, `76..95->c*5+15`, `96..100->495`) + Reading (`0..2->5`, `3..100->(c-1)*5`), tổng `10–990`, `scoreType = ESTIMATED_SCALED` `[Server-enforced]`.
  - **Luyện Part / < 200 câu:** Trả số câu đúng thực tế (`scoreType = RAW_CORRECT_COUNT`) `[Server-enforced]`.
  - **Streak & Total Score:** Nộp bài mới cập nhật `currentStreak` (+1 nếu `lastActiveDate` là hôm qua, giữ nguyên nếu hôm nay, về 1 nếu đứt quãng), `highestStreak`, `lastActiveDate`, và `totalScore` (điểm Full Test cao nhất) `[Server-enforced]`.

---

## 3. Nghe chép chính tả (`DictationTakePage.jsx`)
- API `GET /api/exam/{testId}/dictation` chỉ trả context Listening + `transcript` + `translation` (không trả options/answer key) `[Server-enforced]`.
- **Toàn bộ logic so khớp, chia vế & lưu tiến độ nháp là `[Client-only]`** (Mobile phải cài đặt lại giống hệt):
  - Chia transcript thành từng vế tại dấu `[.,;:?!]$` (loại trừ từ viết tắt `Mr.`, `Mrs.`, `Ms.`, `Dr.`, `St.`, `Jr.`, `Sr.`, `vs.`, `etc.`, `U.S.`, `a.m.`, `p.m.` và metadata `(A)`, `W-Am:`, `#7`).
  - Chuẩn hóa từ (`normalizeWord`), so khớp bằng thuật toán **Suffix LCS**, chỉ mở hiển thị tới hết vế đang làm, che phần sau bằng `*****`.
  - Lưu tiến độ từng câu ở local storage.

---

## 4. Lớp học, Tài liệu PDF, Bài tập & Email
- Tạo lớp, sửa tên/mô tả (`className` ≤ 120, `description` ≤ 2000), đổi theme/banner (`8` màu preset hoặc URL hợp lệ), xoay mã mời: chỉ `ROLE_TEACHER` là chủ lớp `[Server-enforced]`.
- Mời Gmail: tối đa 100 email/lần; email đã có TK `ROLE_USER` được duyệt thẳng `APPROVED` + gửi mail; chưa có TK nhận mail kèm mã lớp `/classrooms?joinCode=...` `[Server-enforced]`.
- Tài liệu PDF private: chỉ nhận PDF ≤ 10 MiB (kiểm tra `%PDF-` và `%%EOF`), quota **512 MiB/lớp**; xem trước qua `/preview` (stream `byte[]` có JWT) hoặc tải qua link ký 5 phút. Tham số `notify` (`true`/`false`) và `assignmentAttachment` (`true` nếu PDF tải kèm từ form Giao bài tập để tách biệt khỏi danh sách Tài liệu lớp). Xóa tài liệu (`DELETE .../materials/{id}`) xóa cứng bản ghi DB và tệp Cloudinary (bị chặn nếu đang gắn bài tập còn mở) `[Server-enforced]`.
- Giao bài tập (`EXAM` hoặc `PDF`): bắt buộc có ít nhất `testId` hoặc `materialId`; bài tập TOEIC bắt buộc nộp toàn bộ đề (từ chối filter Part); `LatePolicy` (`REJECT_AFTER_DEADLINE` chặn nộp sau hạn; `ACCEPT_AND_MARK_LATE` đánh dấu trễ). Xóa bài tập (`DELETE .../assignments/{id}`) xóa vĩnh viễn bài tập, gỡ `assignment_id = NULL` trên `test_result`/`exam_session` để giữ lịch sử thi, và xóa toàn bộ `assignment_submission` + tệp PDF liên quan trên Cloudinary `[Server-enforced]`.
- Chấm bài tập PDF: `score` tùy chọn `0–990`, `comment` nhận xét `[Server-enforced]`.

---

## 5. Thanh toán PayOS, Đề VIP & Hồ sơ Giáo viên
- Giá đề VIP (`1..99,999,999` VND) đọc từ DB khi checkout, không tin amount client `[Server-enforced]`.
- Chặn mua trùng đề VIP đã có `TestEntitlement` (`409 TEST_ALREADY_OWNED`) `[Server-enforced]`.
- Hồ sơ giáo viên (`PENDING_PAYMENT` → `PENDING_REVIEW` → `APPROVED`/`REJECTED`): nếu link PayOS hết hạn ở `PENDING_PAYMENT`, bấm gửi lại sẽ tái sử dụng `PaymentTransaction` tạo mã đơn + QR mới; chỉ khi Admin `approve` mới nâng `ROLE_TEACHER` + tăng `authVersion` `[Server-enforced]`.
- Trạng thái thanh toán chỉ xác nhận qua HMAC-SHA256 webhook hoặc `GET /api/payments/me/{ref}` (đồng bộ PayOS API), không tin tham số redirect URL `[Server-enforced]`.

---

## 6. Trợ lý AI Nuna, Thông báo & Quản trị
- AI Voice chat: chỉ user đăng nhập, audio ≤ 4 MiB / 45 giây (ưu tiên WAV 16kHz mono), kiểm tra magic bytes trong RAM `[Server-enforced]`. Server `POST /api/ai/tts` giới hạn tối đa **900 ký tự** mỗi request `[Server-enforced]`; client chuẩn hóa số đếm tiếng Việt (*"câu mười lăm"* → *"câu 15"*) và cắt câu TTS ≤ 220 ký tự **`[Client-only]`**.
- Ẩn widget AI và ngắt micro/TTS khi ở phòng thi **`[Client-only]`**.
- Heartbeat `POST /api/user/presence`: client gọi mỗi **60 giây** khi app active **`[Client-only]`**; server throttle 1 lần/phút `[Server-enforced]`.
- Xóa đề Admin (`DELETE /api/exam/delete/{id}`): có lịch sử/VIP/assignment → `ARCHIVED` (về `DRAFT`), chưa có tham chiếu → `DELETED` `[Server-enforced]`.
