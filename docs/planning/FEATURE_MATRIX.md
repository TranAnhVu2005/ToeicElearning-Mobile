# FEATURE_MATRIX — Bảng kiểm toàn bộ tính năng

> Quy ước trạng thái ban đầu: `Chưa làm`. Agent code Flutter cập nhật thành `Hoàn thành` sau khi hoàn tất và kiểm thử từng tính năng.

## 1. Xác thực & Tài khoản (`Auth` + `Profile`)
| ID | Tính năng | Vai trò | Màn hình | API | File nguồn | Trạng thái |
|---|---|---|---|---|---|---|
| F-001 | Đăng nhập Email/SĐT + Mật khẩu | Khách | Login | `POST /api/auth/login` | `LoginPage.jsx`, `AuthController.java` | Hoàn thành |
| F-002 | Đăng nhập Google OAuth (`idToken`) | Khách | Login | `POST /api/auth/google` | `LoginPage.jsx`, `AuthController.java` | Hoàn thành |
| F-003 | Đăng ký tài khoản mới + validate form | Khách | Register | `POST /api/auth/register` | `RegisterPage.jsx`, `AuthController.java` | Hoàn thành |
| F-004 | Đồng bộ phiên khi mở app & xử lý `401`/`2009` khóa TK | User/Teacher/Admin | Toàn app | `GET /api/user/me` | `AuthContext.jsx`, `apiClient.js` | Hoàn thành |
| F-005 | Gửi heartbeat online mỗi 60 giây khi app active | User/Teacher/Admin | Toàn app | `POST /api/user/presence` | `Navbar.jsx`, `UserController.java` | Hoàn thành |
| F-006 | Xem & sửa hồ sơ (tên, email, SĐT, upload avatar JPEG/PNG ≤ 5 MiB) | User/Teacher/Admin | Profile | `GET /api/user/me`, `PATCH /api/user/updateprofile` | `ProfilePage.jsx`, `UserController.java` | Hoàn thành |
| F-007 | Đổi mật khẩu (tài khoản LOCAL) & bắt đăng nhập lại | User/Teacher/Admin | Profile (Bảo mật) | `POST /api/user/changepassword` | `ProfilePage.jsx`, `UserController.java` | Hoàn thành |
| F-008 | Đặt mật khẩu lần đầu cho tài khoản Google-only | User/Teacher/Admin | Profile (Bảo mật) | `POST /api/user/setpassword` | `ProfilePage.jsx`, `UserController.java` | Hoàn thành |
| F-009 | Xem Streak học tập (ngày liên tiếp, kỷ lục, điểm cao nhất) | User/Teacher/Admin | Nav / Profile | `GET /api/user/me` | `Navbar.jsx`, `ProfilePage.jsx` | Hoàn thành |

## 2. Trang chủ, Danh mục đề & Chi tiết đề
| ID | Tính năng | Vai trò | Màn hình | API | File nguồn | Trạng thái |
|---|---|---|---|---|---|---|
| F-010 | Trang chủ Editorial (Hero 4 slide có play/pause, Lộ trình, Đề nổi bật, Bảng 7 Parts) | Khách/All | Home | `GET /api/exam/list` | `HomePage.jsx`, `HeroSection.jsx` | Hoàn thành |
| F-011 | Trang Liên hệ (thông tin, giờ hỗ trợ động, copy/mở email & Zalo) | Khách/All | Contact | — | `ContactPage.jsx` | Hoàn thành |
| F-012 | Danh mục đề: tìm kiếm từ khóa, lọc `ALL`/`FULL`/`LISTENING`/`READING`, lọc gói `isVip`, sắp xếp, phân trang 10 đề/trang | Khách/All | Courses | `GET /api/exam/list` | `CoursesPage.jsx`, `ExamController.java` | Hoàn thành |
| F-013 | Chi tiết đề: kiểm tra quyền VIP/lớp, hiển thị giá VND, 4 tab (Part, Full Test, Dictation, Thảo luận) | Khách/All | CourseDetail | `GET /api/exam/{id}/access` | `CourseDetailPage.jsx`, `ExamController.java` | Hoàn thành |
| F-014 | Xem lịch sử làm bài của riêng đề đang mở | Authenticated | CourseDetail | `GET /api/exam/history?testId=...` | `CourseDetailPage.jsx`, `ExamController.java` | Hoàn thành |
| F-015 | Bình luận đề thi: xem, thêm mới (1–2000 ký tự), sửa inline, xóa kèm modal xác nhận | Khách (xem) / Auth (CRUD) | CourseDetail | `GET/POST /api/exam/{id}/comments`, `PUT/DELETE /api/exam/comments/{id}` | `CourseDetailPage.jsx`, `ExamController.java` | Hoàn thành |

## 3. Phòng thi, Kết quả & Nghe chép chính tả
| ID | Tính năng | Vai trò | Màn hình | API | File nguồn | Trạng thái |
|---|---|---|---|---|---|---|
| F-016 | Khởi tạo / khôi phục phiên làm bài (`ExamSession`) + snapshot cục bộ | Authenticated | ExamTake | `POST /api/exam/sessions`, `GET /api/exam/{id}` / `/parts/{partId}` | `ExamTakePage.jsx`, `ExamController.java` | Hoàn thành |
| F-017 | Làm bài Part 1–7 (ảnh, audio player chỉnh tốc độ 0.5×–2×, passage đôi/ba Part 7, đánh dấu câu) | Authenticated | ExamTake | `PATCH /api/exam/sessions/{id}/answers` | `ExamTakePage.jsx`, `ExamController.java` | Hoàn thành |
| F-018 | Bảng câu hỏi nhanh (palette 1–200), đồng hồ đếm ngược/stopwatch, tự nộp khi hết giờ | Authenticated | ExamTake | `POST /api/exam/submit` | `ExamTakePage.jsx` | Hoàn thành |
| F-019 | Thoát phòng thi: xác nhận "Rời khỏi bài thi" → hủy phiên `CANCELLED` & xóa nháp | Authenticated | ExamTake | `DELETE /api/exam/sessions/{id}` | `ExamTakePage.jsx`, `ExamController.java` | Hoàn thành |
| F-020 | Nộp bài idempotent bằng `submissionKey` (UUID v4) | Authenticated | ExamTake | `POST /api/exam/submit` | `ExamTakePage.jsx`, `ExamController.java` | Hoàn thành |
| F-021 | Xem kết quả chi tiết (tổng điểm/Nghe/Đọc, đúng/sai, đáp án đúng, giải thích, transcript, cuộn tới câu) | Authenticated | TestResult | `GET /api/exam/results/{resultId}` | `TestResultPage.jsx`, `ExamController.java` | Hoàn thành |
| F-022 | Luyện lại các câu sai/bỏ trống từ một kết quả thi | Authenticated | TestResult → ExamTake | `POST /api/exam/sessions` (`sourceResultId`) | `TestResultPage.jsx`, `ExamTakePage.jsx` | Hoàn thành |
| F-023 | Nghe chép chính tả Part 1–4 (tốc độ 0.5×–2×, tua 3s, lặp đoạn, chia vế Suffix LCS, che `*****`, bỏ qua vế, lưu nháp) | Authenticated | DictationTake | `GET /api/exam/{id}/dictation` | `DictationTakePage.jsx`, `ExamController.java` | Hoàn thành |

## 4. Thanh toán PayOS & Hồ sơ Giáo viên
| ID | Tính năng | Vai trò | Màn hình | API | File nguồn | Trạng thái |
|---|---|---|---|---|---|---|
| F-024 | Mua đề VIP qua PayOS (mở trang QR PayOS) | Authenticated | CourseDetail → PayOS | `POST /api/payments/vip/checkout` | `CourseDetailPage.jsx`, `PaymentController.java` | Hoàn thành |
| F-025 | Trang kết quả thanh toán: đồng bộ trạng thái thật từ PayOS & thông báo kết quả | Authenticated | PaymentResult | `GET /api/payments/me/{txnRef}` | `PaymentResultPage.jsx`, `PaymentController.java` | Hoàn thành |
| F-026 | Xem lịch sử thanh toán cá nhân (phân trang) & lịch sử làm bài (lọc theo đề/chế độ) | Authenticated | Profile | `GET /api/payments/me`, `GET /api/exam/history` | `ProfilePage.jsx` | Hoàn thành |
| F-027 | Nộp hồ sơ đăng ký Giáo viên, thanh toán phí PayOS, tạo lại QR nếu đơn cũ hết hạn | `ROLE_USER` | TeacherApplication | `POST/GET /api/teacher-applications` | `TeacherApplicationPage.jsx`, `TeacherApplicationController.java` | Hoàn thành |

## 5. Lớp học, Tài liệu PDF & Bài tập
| ID | Tính năng | Vai trò | Màn hình | API | File nguồn | Trạng thái |
|---|---|---|---|---|---|---|
| F-028 | Danh sách lớp học của tôi (GV/HV) & Tham gia lớp bằng mã mời (`?joinCode=...`) | `USER`/`TEACHER` | Classrooms | `GET /api/classrooms/mine`, `POST /api/classrooms/join` | `ClassroomsPage.jsx`, `ClassRoomController.java` | Hoàn thành |
| F-029 | Tạo lớp, sửa tên/mô tả, xoay mã lớp, tùy chỉnh 8 màu chủ đề & ảnh bìa (mẫu hoặc upload) | `ROLE_TEACHER` | Classrooms | `POST/PUT /api/classrooms`, `PATCH .../appearance`, `POST .../join-code/rotate`, `POST /api/media/upload` | `ClassroomsPage.jsx`, `ClassRoomController.java` | Hoàn thành |
| F-030 | Đăng thông báo bảng tin (kèm gửi Gmail) & Mời hàng loạt ≤ 100 Gmail | `ROLE_TEACHER` | Classrooms (Stream/People) | `POST .../announcements`, `POST .../invitations` | `ClassroomsPage.jsx`, `ClassRoomController.java` | Hoàn thành |
| F-031 | Quản lý thành viên lớp: lọc trạng thái, duyệt (`APPROVED`), chặn (`BLOCKED`), xóa (`REMOVED`) | `ROLE_TEACHER` | Classrooms (People) | `GET/PATCH /api/classrooms/{id}/members` | `ClassroomsPage.jsx`, `ClassRoomController.java` | Hoàn thành |
| F-032 | Tài liệu lớp PDF: tải lên (≤ 10 MiB, quota 512 MiB), xem trước native (stream byte PDF), tải về (signed URL 5p), xóa (kèm xác nhận) | `TEACHER` / `USER` (`APPROVED`) | Classrooms (Classwork/Materials) | `GET/POST/DELETE .../materials`, `GET .../preview`, `GET .../download` | `ClassroomsPage.jsx`, `ClassRoomController.java` | Hoàn thành |
| F-033 | Tạo/sửa/xóa đề thi riêng cho lớp (nhúng Test Studio) & xuất bản | `ROLE_TEACHER` | Classrooms → Test Builder | `GET/POST/PUT/PATCH/DELETE /api/exam/classrooms/{id}/tests/**` | `ClassroomsPage.jsx`, `TestManagementPage.jsx` | Hoàn thành |
| F-034 | Giao, sửa hạn nộp, xóa bài tập (`EXAM` hoặc `PDF`) + thông báo Gmail | `ROLE_TEACHER` | Classrooms (Classwork) | `POST/GET .../assignments`, `PATCH/DELETE /api/classrooms/assignments/{id}` | `ClassroomsPage.jsx`, `ClassRoomController.java` | Hoàn thành |
| F-035 | Học viên làm bài tập TOEIC hoặc nộp/nộp lại bài tập PDF (≤ 10 MiB + ghi chú) | `ROLE_USER` (`APPROVED`) | Classrooms / ExamTake | `POST /api/exam/submit`, `POST .../pdf-submissions` | `ClassroomsPage.jsx`, `ExamTakePage.jsx` | Hoàn thành |
| F-036 | Tab Điểm số: thống kê tỷ lệ nộp/trễ/chưa nộp, điểm TB, xem bài làm, chấm điểm (`0–990`) & nhận xét | `ROLE_TEACHER` (chấm) / `USER` (xem) | Classrooms (Grades) | `GET .../submissions`, `GET .../summary`, `PATCH .../feedback`, `GET /api/exam/assignment-results/{id}` | `ClassroomsPage.jsx`, `ClassRoomController.java` | Hoàn thành |

## 6. Trợ lý AI Nuna & Thông báo
| ID | Tính năng | Vai trò | Màn hình | API | File nguồn | Trạng thái |
|---|---|---|---|---|---|---|
| F-037 | Trợ lý AI Nuna: chat văn bản, gợi ý nhanh, copy, render Markdown giữ thứ tự số, gắn ngữ cảnh `resultId` + câu đang xem | Khách (cơ bản) / Auth (full ngữ cảnh) | Toàn app (trừ ExamTake) | `POST /api/ai/chat` | `AiAssistantWidget.jsx`, `AiAssistantController.java` | Hoàn thành |
| F-038 | Trợ lý AI Voice: nhận diện giọng nói + ghi âm WAV 16kHz mono (≤ 4 MiB / 45s), chọn ngôn ngữ Micro (`vi-VN`/`en-US`), đọc TTS (`audio/mpeg` + nút Tự đọc) | Authenticated (voice-chat) | Widget AI Nuna | `POST /api/ai/voice-chat`, `POST /api/ai/tts` | `AiAssistantWidget.jsx`, `aiVoiceHelpers.js` | Hoàn thành |
| F-039 | Hộp thư Thông báo: lọc 6 danh mục, lọc chưa đọc, phân trang, đánh dấu đã đọc (1 / tất cả), xóa (1 / tất cả đã đọc), badge số chưa đọc | Authenticated | Notifications | `GET/PATCH/DELETE /api/notifications/**` | `NotificationsPage.jsx`, `NotificationController.java` | Hoàn thành |

## 7. Hệ thống Quản trị Admin (`/admin/*`)
| ID | Tính năng | Vai trò | Màn hình | API | File nguồn | Trạng thái |
|---|---|---|---|---|---|---|
| F-040 | Admin Dashboard: KPI online 5p/login/lượt thi, lọc khoảng ngày (≤ 367 ngày) & theo tháng (1–24 tháng), biểu đồ, nhật ký Audit Event phân trang | `ROLE_ADMIN` | AdminDashboard | `GET /api/admin/metrics/**`, `GET /api/admin/audit-events` | `AdminDashboardPage.jsx`, `AdminController.java` | Hoàn thành |
| F-041 | Quản lý người dùng: tìm kiếm, sắp xếp, phân trang, khóa/mở khóa tài khoản kèm xác nhận | `ROLE_ADMIN` | UserManagement | `GET /api/admin/users`, `PATCH /api/admin/changestatus` | `UserManagementPage.jsx`, `AdminController.java` | Hoàn thành |
| F-042 | Quản lý kho đề hệ thống: tìm kiếm, lọc `PUBLISHED`/`DRAFT`, thêm/sửa 200 câu (Full/Listening/Reading/Mini Test, upload ảnh/audio private & cover), sửa nhanh metadata/VIP/giá, xuất bản/nháp, xóa (`ARCHIVED`/`DELETED`) | `ROLE_ADMIN` | TestManagement | `GET/POST/PUT/PATCH/DELETE /api/exam/**`, `POST /api/media/upload` | `TestManagementPage.jsx`, `ExamController.java`, `MediaController.java` | Hoàn thành |
| F-043 | Quản lý giao dịch PayOS: lọc trạng thái/loại sản phẩm/từ ngày–đến ngày/từ khóa, phân trang, xem chi tiết đối soát (`payosOrderCode`, `payosReference`, `payosCode`, `payosStatus`) | `ROLE_ADMIN` | PaymentManagement | `GET /api/admin/payments`, `GET /api/admin/payments/{id}` | `PaymentManagementPage.jsx`, `AdminController.java` | Hoàn thành |
| F-044 | Duyệt hồ sơ Giáo viên: lọc trạng thái, phân trang, duyệt (`approve`) hoặc từ chối (`reject` kèm lý do) | `ROLE_ADMIN` | TeacherApplications | `GET/PATCH /api/admin/teacher-applications/**` | `TeacherApplicationsPage.jsx`, `TeacherApplicationAdminController.java` | Hoàn thành |

## 8. Trạng thái hệ thống & Trải nghiệm nền tảng (Cross-cutting)
| ID | Tính năng | Vai trò | Màn hình | API | File nguồn | Trạng thái |
|---|---|---|---|---|---|---|
| F-045 | Xử lý trạng thái Loading / Empty / Error (có nút Thử lại) / Toast thông báo | All | Toàn app | — | `Toast.jsx`, `ErrorBoundary.jsx`, `NotFoundPage.jsx` | Hoàn thành |
| F-046 | Kéo để làm mới (`RefreshIndicator`), SafeArea, Back Android (xác nhận thoát), Keyboard avoidance | All | Toàn app | — | Đặc thù Mobile (`MOBILE_ADAPTATION.md`) | Hoàn thành |
