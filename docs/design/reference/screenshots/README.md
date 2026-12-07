# Danh sách ảnh chụp màn hình cần tự chụp (`390px`)

Vì agent không có công cụ chụp trình duyệt tự động trên môi trường này, bạn hãy mở bản web trong Chrome DevTools chế độ **Mobile (`390 × 844`, iPhone 12/14)** và chụp các màn hình sau đặt vào `docs/design/reference/screenshots/`:

| # | Tên file khuyến nghị | URL / Trạng thái cần chụp |
|---|---|---|
| 1 | `01_home.png` | `/` (Trang chủ — Hero + NEWS + Bảng 7 Parts) |
| 2 | `02_courses.png` | `/courses` (Danh mục đề, bộ lọc `FULL`/`LISTENING`/`READING`) |
| 3 | `03_course_detail.png` | `/courses/:testId` (Đề miễn phí & đề VIP chưa mua + Tab Thảo luận) |
| 4 | `04_login_register.png` | `/login` và `/register` |
| 5 | `05_exam_take.png` | `/courses/:testId/take` (Part 1 có ảnh+audio, Part 7 có passage, và Bottom Sheet Palette câu hỏi) |
| 6 | `06_dictation_take.png` | `/courses/:testId/dictation` (lúc đang hiện kết quả che `*****`) |
| 7 | `07_test_result.png` | `/results/:resultId` (điểm số, nút Hỏi Nuna, chi tiết đáp án) |
| 8 | `08_ai_nuna.png` | Khung chat Trợ lý AI Nuna đang mở (kèm tin nhắn & nút Micro) |
| 9 | `09_profile.png` | `/profile` (Hồ sơ, Bảo mật, Lịch sử thi, Lịch sử thanh toán) |
| 10 | `10_notifications.png` | `/notifications` (bộ lọc 6 danh mục + danh sách thông báo) |
| 11 | `11_teacher_application.png` | `/teacher/application` |
| 12 | `12_payment_result.png` | `/payment/result` |
| 13 | `13_classrooms_list.png` | `/classrooms` (danh sách lớp) |
| 14 | `14_classroom_detail_tabs.png` | `/classrooms` chi tiết lớp (4 tab: Bảng tin, Bài tập, Mọi người, Điểm số + Modal Xem trước PDF) |
| 15 | `15_admin_dashboard.png` | `/admin/dashboard` |
| 16 | `16_admin_users.png` | `/admin/users` |
| 17 | `17_admin_tests.png` | `/admin/tests` (danh sách đề & giao diện Test Builder) |
| 18 | `18_admin_payments.png` | `/admin/payments` |
| 19 | `19_admin_teacher_apps.png` | `/admin/teacher-applications` |
| 20 | `20_contact.png` | `/contact` |

