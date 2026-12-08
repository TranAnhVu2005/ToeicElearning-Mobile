# NAVIGATION — Sơ đồ điều hướng & Bảo vệ Route

> Nguồn đối chiếu: `frontend/src/App.jsx` (21 `<Route>` gồm 19 màn hình + 1 redirect `/practice` + 1 fallback 404 `*`), `frontend/src/components/layout/ProtectedRoute.jsx`, `frontend/src/components/layout/Navbar.jsx`, `frontend/src/context/AuthContext.jsx`.

## 1. Bảng đầy đủ toàn bộ Route của Web (21 Route trong `App.jsx`)

| # | Web Path | Màn hình Web (`frontend/src/pages/`) | Quyền truy cập (Web) | Query Params / Deep Link | Đề xuất Route Flutter (`go_router`) |
|---|---|---|---|---|---|
| 1 | `/` | `HomePage.jsx` | Public | — | `/` (Tab 1: Trang chủ) |
| 2 | `/contact` | `ContactPage.jsx` | Public | — | `/contact` |
| 3 | `/practice` | `<Navigate to="/courses" replace />` | Public (Redirect) | — | Redirect → `/courses` |
| 4 | `/courses` | `CoursesPage.jsx` | Public | `?category=ALL\|FULL\|LISTENING\|READING&isVip=true\|false` | `/courses` (Tab 2: Đề thi) |
| 5 | `/courses/:testId` | `CourseDetailPage.jsx` | Public (nội dung theo quyền) | — | `/courses/:testId` |
| 6 | `/courses/:testId/take` | `ExamTakePage.jsx` | Authenticated | `?mode=full\|part\|retry&parts=1,2&timer=...&assignmentId=...&sourceResultId=...` | `/courses/:testId/take` (Full-screen, ẩn BottomNav & Nuna) |
| 7 | `/courses/:testId/dictation` | `DictationTakePage.jsx` | Web: không bọc `ProtectedRoute` *(xem `OPEN_QUESTIONS.md` #1)*; API bắt buộc Authenticated | `?part=all\|1..4&speed=1` | `/courses/:testId/dictation` (**Khuyến nghị yêu cầu Auth**) |
| 8 | `/results/:resultId` | `TestResultPage.jsx` | Authenticated | `?assignmentView=true` (khi GV xem bài HV) | `/results/:resultId` |
| 9 | `/classrooms` | `ClassroomsPage.jsx` | Authenticated | `?joinCode=...` (từ email mời lớp) | `/classrooms` (Tab 3: Lớp học) |
| 10 | `/notifications` | `NotificationsPage.jsx` | Authenticated | — | `/notifications` (Tab 4: Thông báo) |
| 11 | `/teacher/application` | `TeacherApplicationPage.jsx` | Authenticated | — | `/teacher/application` |
| 12 | `/payment/result` | `PaymentResultPage.jsx` | Authenticated | `?txnRef=...` / `?orderCode=...` / `?status=...` | `/payment/result` (hỗ trợ Deep Link callback) |
| 13 | `/login` | `LoginPage.jsx` | Public | `?locked=true` | `/login` |
| 14 | `/register` | `RegisterPage.jsx` | Public | — | `/register` |
| 15 | `/profile` | `ProfilePage.jsx` | Authenticated | `?tab=profile\|security\|history\|payments` | `/profile` (Tab 5: Cá nhân) |
| 16 | `/admin/dashboard` | `admin/AdminDashboardPage.jsx` | `ROLE_ADMIN` | — | `/admin/dashboard` |
| 17 | `/admin/teacher-applications` | `admin/TeacherApplicationsPage.jsx` | `ROLE_ADMIN` | — | `/admin/teacher-applications` |
| 18 | `/admin/users` | `admin/UserManagementPage.jsx` | `ROLE_ADMIN` | — | `/admin/users` |
| 19 | `/admin/payments` | `admin/PaymentManagementPage.jsx` | `ROLE_ADMIN` | — | `/admin/payments` |
| 20 | `/admin/tests` | `admin/TestManagementPage.jsx` | `ROLE_ADMIN` | — | `/admin/tests` |
| 21 | `*` | `NotFoundPage.jsx` | Public | — | Fallback 404 |

> **Lưu ý:** Giáo viên (`ROLE_TEACHER`) tạo/sửa đề riêng lớp bằng **cùng component `TestManagementPage` (embedded studio)** được mở bên trong `ClassroomsPage`, không đi qua route `/admin/tests`.

---

## 2. Sơ đồ điều hướng trên Mobile (Bottom Navigation 5 mục + Sub-routes)

```text
Bottom Navigation Bar (hiển thị trên các màn hình chính, tùy biến Tab 3 theo vai trò)
├── Tab 1: Trang chủ        (/)              -> Hero, Lộ trình, Đề nổi bật, Bảng 7 Parts
├── Tab 2: Đề thi           (/courses)       -> Danh mục đề -> Chi tiết đề -> [Full-screen: Phòng thi / Dictation] -> Kết quả
├── Tab 3: Lớp học          (/classrooms)    -> [Khách / ROLE_USER / ROLE_TEACHER] Danh sách lớp -> Chi tiết lớp (4 tab)
│   hoặc Quản trị           (/admin/dashboard)-> [ROLE_ADMIN] Tổng quan, Người dùng, Đề thi, PayOS, Hồ sơ GV
├── Tab 4: Thông báo        (/notifications) -> Hộp thư thông báo (badge số chưa đọc) -> Deep link tới kết quả/lớp/đề
└── Tab 5: Cá nhân          (/profile)       -> Hồ sơ, Bảo mật, Lịch sử thi, Lịch sử thanh toán, Streak
                                                ├── Đăng ký Giáo viên (/teacher/application) [chỉ ROLE_USER]
                                                ├── Lớp học của tôi (/classrooms)            [chỉ ROLE_TEACHER]
                                                ├── Quản trị Admin (/admin/*)                [chỉ ROLE_ADMIN]
                                                └── Liên hệ (/contact)
```

### Quy tắc chặn truy cập theo vai trò (`GoRouter.redirect`)
- `/admin/*`: Chỉ `ROLE_ADMIN` (vai trò khác chuyển về `/`).
- `/classrooms`, `/classrooms/:id`: Chặn `ROLE_ADMIN` → chuyển về `/admin/dashboard`.
- `/classrooms/:id/tests/**`: Chỉ `ROLE_TEACHER` (`ROLE_ADMIN` → `/admin/tests`, `ROLE_USER` → `/classrooms`).
- `/teacher/application`: Chỉ `ROLE_USER` (`ROLE_ADMIN` → `/admin/teacher-applications`, `ROLE_TEACHER` → `/classrooms`).

### Quy tắc hiển thị Shell & Floating Button Trợ lý AI Nuna
- **Ẩn Bottom Navigation** khi ở các màn hình tập trung toàn màn hình: `/login`, `/register`, `/courses/:testId/take`, `/courses/:testId/dictation`, `/results/:resultId`, `/payment/result`, trình soạn thảo đề thi và trình xem PDF.
- **Nút nổi Trợ lý AI Nuna (FAB góc phải dưới):** hiển thị trên các màn hình chính và đặc biệt hữu ích tại `/results/:resultId` (tự gắn ngữ cảnh `resultId` + câu đang xem). **Bắt buộc ẩn và dừng mọi ghi âm/TTS** khi đang ở `/courses/:testId/take` (`App.jsx`, `AiAssistantWidget.jsx`).

---

## 3. Logic Bảo vệ Route (Route Guard theo `ProtectedRoute.jsx` & `AuthContext.jsx`)

1. **Khi đang khởi tạo phiên (`loading == true`):** hiển thị Splash/Loading screen trong lúc đọc JWT từ `flutter_secure_storage` và gọi `GET /api/user/me` đồng bộ hồ sơ mới nhất.
2. **Route yêu cầu đăng nhập (`isAuthenticated == false`):** chuyển hướng tới `/login` kèm lưu `fromLocation` để quay lại sau khi đăng nhập thành công.
3. **Route chỉ dành cho Admin (`requireAdmin == true`):**
   - Chưa đăng nhập → `/login`.
   - Đã đăng nhập nhưng `role != 'ROLE_ADMIN'` → chuyển về `/` kèm thông báo `"Bạn không có quyền truy cập chức năng này"`.
4. **Hết hạn phiên hoặc bị khóa tài khoản (Global Interceptor trong `apiClient.js`):**
   - Nhận `401` → xóa token & user → điều hướng `/login`.
   - Nhận `403` với `code == 2009` (hoặc message chứa `"khóa"` / `"locked"`) → xóa token & user → điều hướng `/login?locked=true` và hiện cảnh báo tài khoản đã bị khóa.
   - Nhận `403` khác (chưa mua đề VIP, chưa được duyệt vào lớp...) → **KHÔNG đăng xuất**, giữ nguyên phiên và hiện thông báo lỗi tại màn hình hiện tại.

---

## 4. Deep Links cần cấu hình trên Mobile
- `https://<domain>/classrooms?joinCode=<CODE>` → mở thẳng màn hình Lớp học và điền sẵn mã tham gia lớp.
- `https://<domain>/payment/result?txnRef=<REF>` (hoặc custom scheme `toeiclearning://payment/result?txnRef=<REF>`) → nhận người dùng quay lại app sau khi thanh toán QR PayOS trên trình duyệt/app ngân hàng, sau đó gọi `GET /api/payments/me/{txnRef}` để đồng bộ trạng thái thật từ server.
- Deep link nội bộ từ danh sách Thông báo (`notification.targetUrl`): `/results/:resultId`, `/classrooms`, `/courses/:testId`, `/teacher/application`, `/admin/teacher-applications`, `/profile?tab=payments`.
