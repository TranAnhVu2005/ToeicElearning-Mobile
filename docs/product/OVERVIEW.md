# OVERVIEW — Tổng quan dự án TOEIC Learning

> Nguồn đối chiếu: `PROJECT_CONTEXT.md`, `backend/pom.xml`, `frontend/package.json`, `database/toeic_elearning.sql`.

## 1. Mục đích hệ thống
**TOEIC Learning** là nền tảng luyện thi TOEIC trực tuyến thương mại (Listening & Reading chuẩn 200 câu, Part 1–7), kết hợp:
- Luyện thi Full Test 200 câu (120 phút), luyện theo từng Part, luyện lại câu sai và Nghe chép chính tả (Dictation Part 1–4).
- Lưu & khôi phục phiên làm bài (`ExamSession`) chống mất bài khi thoát/tải lại, chấm điểm server-side và lưu chuỗi ngày học (`streak`).
- Lớp học trực tuyến kiểu Google Classroom (tài liệu PDF private, xem trước PDF trực tiếp, đề thi riêng lớp, giao bài tập TOEIC/PDF, nộp bài & chấm nhận xét, thông báo Gmail).
- Thương mại hóa đề VIP (mua 1 lần sở hữu vĩnh viễn) và quy trình đăng ký nâng cấp tài khoản Giáo viên qua cổng thanh toán **PayOS**.
- Trợ lý học tập **AI Nuna** (chat văn bản, hỏi bằng giọng nói và đọc câu trả lời TTS, tự nạp ngữ cảnh bài thi/câu hỏi khi xem kết quả).
- Hệ thống quản trị dành cho Admin (dashboard thống kê, nhật ký audit, quản lý người dùng, đề thi, giao dịch PayOS và duyệt hồ sơ giáo viên).

## 2. Vai trò người dùng (3 vai trò trong bảng `role` + Khách)

| Vai trò | Mã trong DB (`role.role_name`) | Phạm vi chức năng chính |
|---|---|---|
| **Khách (Guest)** | *(chưa đăng nhập)* | Xem Trang chủ, Danh mục đề thi công khai, Chi tiết đề (metadata + bình luận), Liên hệ, hỏi Trợ lý AI Nuna (chỉ kiến thức TOEIC/hướng dẫn web, không voice-chat), Đăng nhập / Đăng ký. |
| **Học viên (User)** | `ROLE_USER` | Toàn bộ quyền Khách + Làm Full Test / luyện Part / Dictation / Luyện lại câu sai, xem lại kết quả chi tiết kèm AI Nuna (text + voice), bình luận đề, quản lý hồ sơ & đổi/đặt mật khẩu, nhận thông báo, mua đề VIP qua PayOS, đăng ký trở thành Giáo viên, tham gia lớp học bằng mã mời/Gmail, xem/tải tài liệu PDF lớp, làm bài tập TOEIC & nộp bài PDF. |
| **Giáo viên (Teacher)** | `ROLE_TEACHER` | Toàn bộ quyền Học viên + Tạo & quản lý lớp học sở hữu, tùy chỉnh màu/ảnh bìa lớp, xoay mã lớp, mời học viên hàng loạt qua Gmail, đăng thông báo bảng tin, tải/xóa tài liệu PDF private (quota 512 MiB/lớp), tạo/sửa/xuất bản đề thi riêng cho lớp, giao bài tập (đề thi hoặc PDF), xem thống kê & chấm điểm/nhận xét bài nộp. |
| **Quản trị viên (Admin)** | `ROLE_ADMIN` | Quản trị toàn hệ thống: Dashboard thống kê (online 5 phút, biểu đồ đăng nhập/lượt thi, nhật ký `audit_event`), Quản lý người dùng (tìm kiếm, khóa/mở khóa thu hồi JWT tức thì), Quản lý kho đề hệ thống (thêm/sửa/xuất bản/metadata/VIP/xóa-lưu trữ), Quản lý & đối soát giao dịch PayOS, Duyệt/từ chối hồ sơ đăng ký giáo viên, Kiểm duyệt xóa/sửa bình luận. |

## 3. Công nghệ bản Web hiện tại (nguồn tham khảo)

| Tầng | Công nghệ thực tế | File nguồn xác nhận |
|---|---|---|
| **Backend** | Java 17, **Spring Boot 4.1.0**, Maven WAR, Spring Data JPA (Hibernate 7.4), Spring Security (Stateless JWT), Jackson 3 + Jackson 2 (`JacksonConfig`) | `backend/pom.xml`, `backend/.../config/SecurityConfig.java`, `backend/.../config/JacksonConfig.java` |
| **Database** | MySQL 8+ / MariaDB (`toeiclearning`, 23 bảng, 3 role, 7 part, 20 đề ETS/YBM seed) | `database/toeic_elearning.sql` |
| **Frontend Web** | React `19.2.8`, Vite `8.2.2`, React Router `7.18.3`, Tailwind CSS `4.3.3`, Axios `1.20.0`, `lucide-react` `1.41.0`, `@react-oauth/google` `0.13.5` | `frontend/package.json` |
| **Dịch vụ bên ngoài** | **Cloudinary** (ảnh/audio công khai & `authenticated`, PDF `raw/private`), **PayOS** (QR checkout + HMAC-SHA256 webhook), **Google OAuth/OIDC** (RS256 JWK), **Google Gemini 2.5 Flash** (AI Nuna text + voice), **Gmail SMTP** (email lớp học) | `backend/src/main/resources/application.properties` |

## 4. Mục tiêu bản Mobile (Flutter)
- **Nền tảng đích:** Android + iOS (chung 1 codebase Flutter).
- **Ngôn ngữ giao diện:** Tiếng Việt (giữ nguyên như web).
- **Backend:** Dùng lại **100%** REST API của backend Spring Boot hiện có, không sửa đổi backend.
- **Tùy chỉnh riêng cho mobile:** Không thay đổi nghiệp vụ; chỉ chuyển thể bố cục, điều hướng, trình phát audio/PDF, ghi âm micro và thanh toán PayOS sang trải nghiệm mobile bản địa (chi tiết tại `docs/design/MOBILE_ADAPTATION.md`).

