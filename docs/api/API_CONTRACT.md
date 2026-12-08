# API_CONTRACT — Đặc tả toàn bộ REST API Backend

> Nguồn đối chiếu: 11 Controllers trong `backend/src/main/java/com/ctu_cit_nienLuanNganh/toeicLearning/module/`, `config/SecurityConfig.java`, `common/enums/ErrorCode.java`, `common/PageParams.java`, `frontend/src/api/apiClient.js`, `frontend/src/services/*.js`.

## 1. Quy ước chung
- **Base URL:** truyền qua `--dart-define=API_BASE_URL` (local emulator: `http://10.0.2.2:8080/api`).
- **Header xác thực:** `Authorization: Bearer <accessToken>` (gửi trên mọi endpoint trừ `/auth/login`, `/auth/register`, `/auth/google`).
- **Envelope phản hồi chuẩn (`ApiResponse<T>`):**
  ```json
  { "code": 1000, "message": "Thành công", "data": {}, "timestamp": "2026-12-07T10:00:00" }
  ```
- **Phân trang (`PageResponse<T>`):** `{ "content": [...], "pageNumber": 1, "pageSize": 10, "totalElements": 20, "totalPages": 2, "isFirst": true, "isLast": false }`. Toàn bộ các endpoint phân trang dùng chỉ số **1-based** (`numberPage` hoặc `page` bắt đầu từ `1`), gồm `/api/payments/me`, `/api/notifications/me`, `/api/admin/payments`, `/api/admin/audit-events`, `/api/admin/teacher-applications`.
- **Tham số phân trang chuẩn (`PageParams`):** `numberPage` (`1..10000`), `sizeOfPage` (`1..100`, mặc định `10`), `keyWord`, `sortBy` (allowlist: `id`, `createdAt`, `updatedAt`, `userName`, `userEmail`, `isLocked`, `totalScore`, `currentStreak`, `highestStreak`, `titleTest`, `status`), `direction` (`ASC` | `DESC`).

---

## 2. Danh sách đầy đủ 95 Endpoint Methods (96 URL Paths) theo Controller

### 2.1. `AuthController` (`/api/auth`) — 3 endpoints
*Nguồn: `module/auth/AuthController.java`*
| Method | Path | Quyền | Rate Limit (15p) | Input | Output (`data`) & Ghi chú |
|---|---|---|---|---|---|
| `POST` | `/api/auth/register` | Public | 10/IP, 5/IP+email | `{ userName, userEmail, userNumberphone, userPassword }` | `AuthResponseDTO` (`accessToken` + user info) |
| `POST` | `/api/auth/login` | Public | 20 fail/IP, 8 fail/IP+id | `{ emailOrPhone, userPassword }` (`emailOrPhone` = email hoặc SĐT) | `AuthResponseDTO`. Nếu khóa trả `403` code `2009` |
| `POST` | `/api/auth/google` | Public | 30/IP | `{ idToken }` | `AuthResponseDTO`. Xác minh Google JWK RS256 phía server |

### 2.2. `UserController` (`/api/user`) — 5 endpoints
*Nguồn: `module/user/UserController.java`*
| Method | Path | Quyền | Input | Output (`data`) & Ghi chú |
|---|---|---|---|---|
| `POST` | `/api/user/presence` | Authenticated | `{}` | `Void` — heartbeat online (server throttle 1 lần/phút/user) |
| `GET` | `/api/user/me` | Authenticated | — | `UserProfileDTO` (`id`, `userName`, `userEmail`, `userNumberphone`, `userAvatar`, `role`, `authProvider`, `hasLocalPassword`, `canSetLocalPassword`, `currentStreak`, `highestStreak`, `totalScore`, `lastActiveDate`) |
| `PATCH` | `/api/user/updateprofile` | Authenticated | `multipart/form-data` (`userName`, `userEmail`, `userNumberphone`, `userAvatar`, `file`) | `UserProfileDTO` |
| `POST` | `/api/user/changepassword` | Authenticated | `{ oldPassword, newPassword }` | `Void` — tăng `authVersion`, thu hồi JWT cũ |
| `POST` | `/api/user/setpassword` | Authenticated | `{ googleIdToken, newUserPassword }` | `Void` — chỉ tài khoản `GOOGLE` chưa có local password (`iat` ≤ 5 phút), tăng `authVersion` |

### 2.3. `ExamController` (`/api/exam`) — 31 endpoints
*Nguồn: `module/exam/ExamController.java`*
| Method | Path | Quyền | Params / Body | Output (`data`) & Ghi chú |
|---|---|---|---|---|
| `GET` | `/api/exam/list` | Public (120/IP) | `numberPage`, `sizeOfPage`, `keyWord`, `category` (`ALL`\|`FULL`\|`LISTENING`\|`READING`), `isVip` (`true`\|`false`), `sortBy`, `direction` | `PageResponse<TestCatalogItemDTO>` (chỉ đề hệ thống `PUBLISHED`, không có câu hỏi) |
| `GET` | `/api/exam/{testID}/access` | Public (120/IP, 60/user) | Path `testID` | `TestAccessResponse` (`hasAccess`, `isVip`, `vipPriceVnd`, `titleTest`, `status`...) |
| `GET` | `/api/exam/{testID}` | Authenticated (60/IP, 30/user) | Path `testID` | Chi tiết đề thi (đã kiểm tra VIP/lớp; **không** trả `correctAnswer`, ký media 2h) |
| `GET` | `/api/exam/{testID}/parts/{partID}` | Authenticated (khuyến nghị) / Service check | Path `testID`, `partID` | `PartForUserResponseDTO` (lọc theo Part; kiểm tra VIP/lớp ở Service) |
| `GET` | `/api/exam/{testID}/dictation` | Authenticated (60/IP, 30/user) | Path `testID` | `DictationResponseDTO` (chỉ context Listening + transcript/translation, không có options/answer key) |
| `POST` | `/api/exam/sessions` | Authenticated (30/IP, 15/user) | `StartExamSessionRequest` (`testId`, `assignmentId`, `sourceResultId`, `partNumbers`, `questionIds`, `restartActive`) | `ExamSessionResponse` (`sessionId`, `resumed`, `remainingSeconds`, `elapsedSeconds`, `savedAnswers`...) |
| `PATCH` | `/api/exam/sessions/{sessionId}/answers` | Authenticated (600/IP, 600/user) | `{ answers: [{ questionId, selectedAnswer }] }` | `ExamSessionResponse` |
| `DELETE` | `/api/exam/sessions/{sessionId}` | Authenticated (60/IP, 30/user) | Path `sessionId` | `Void` — hủy phiên `CANCELLED` & xóa nháp |
| `POST` | `/api/exam/submit` | Authenticated (30/IP, 15/user) | `{ sessionId, submissionKey, testId, partId, partIds, partNumbers, assignmentId, sourceResultId, answers }` | `SubmitExamResponseDTO` (idempotent theo `submissionKey`, tính điểm & streak) |
| `GET` | `/api/exam/history` | Authenticated | Query tùy chọn `testId` | `List<TestHistoryResponseDTO>` |
| `GET` | `/api/exam/results/{resultId}` | Authenticated | Path `resultId` | `TestResultDetailResponseDTO` (chỉ owner hoặc đủ quyền; kèm đáp án đúng & giải thích) |
| `GET` | `/api/exam/assignment-results/{resultId}` | `ROLE_TEACHER` | Path `resultId` | `TestResultDetailResponseDTO` (GV chủ lớp xem bài nộp của HV) |
| `GET` | `/api/exam/{testID}/comments` | Public | Path `testID` | `List<CommentResponseDTO>` |
| `POST` | `/api/exam/{testID}/comments` | Authenticated | `{ content }` (1–2000 ký tự) | `CommentResponseDTO` |
| `PUT` | `/api/exam/comments/{commentId}` | Authenticated | `{ content }` | `CommentResponseDTO` (tác giả hoặc `ROLE_ADMIN`) |
| `DELETE` | `/api/exam/comments/{commentId}` | Authenticated | Path `commentId` | `Void` (tác giả hoặc `ROLE_ADMIN`) |
| `GET` | `/api/exam/admin/list` | `ROLE_ADMIN` | `PageParams` + `status` | `PageResponse` danh sách toàn bộ đề hệ thống (gồm `DRAFT`) |
| `GET` | `/api/exam/admin/{testID}` | `ROLE_ADMIN` | Path `testID` | Chi tiết đầy đủ đề hệ thống để sửa |
| `POST` | `/api/exam/create` | `ROLE_ADMIN` | `CreateTestRequest` | `String` (`testId` vừa tạo) |
| `PUT` | `/api/exam/update/{testID}` | `ROLE_ADMIN` | `CreateTestRequest` | Cập nhật tại chỗ (`upsertTestDetailInPlace`) |
| `PATCH` | `/api/exam/update/{testID}/metadata` | `ROLE_ADMIN` | `TestMetadataRequest` (`titleTest`, `coverImageUrl`, `clearCoverImage`, `status`, `isVip`, `vipPriceVnd`) | Metadata đề sau cập nhật |
| `PATCH` | `/api/exam/{testID}/publish` | `ROLE_ADMIN` | Path `testID` | Xuất bản đề (kiểm tra đủ điều kiện Part 1–7 & media VIP) |
| `PATCH` | `/api/exam/{testID}/draft` | `ROLE_ADMIN` | Path `testID` | Chuyển đề về `DRAFT` |
| `DELETE` | `/api/exam/delete/{testID}` | `ROLE_ADMIN` | Path `testID` | Trả `ARCHIVED` (chuyển `DRAFT` nếu có lịch sử/VIP) hoặc `DELETED` |
| `GET` | `/api/exam/classrooms/{classroomId}/tests` | `ROLE_TEACHER` | `numberPage`, `sizeOfPage` | `PageResponse` đề riêng của lớp |
| `GET` | `/api/exam/classrooms/{classroomId}/tests/{testId}` | `ROLE_TEACHER` | Path `classroomId`, `testId` | Chi tiết đề lớp để sửa |
| `GET` | `/api/exam/classrooms/{classroomId}/tests/assignable` | `ROLE_TEACHER` | `numberPage`, `sizeOfPage` | Đề hệ thống `PUBLISHED` (không VIP) + đề `PUBLISHED` của lớp |
| `POST` | `/api/exam/classrooms/{classroomId}/tests` | `ROLE_TEACHER` | `CreateTestRequest` | `String` (`testId` vừa tạo) |
| `PUT` | `/api/exam/classrooms/{classroomId}/tests/{testId}` | `ROLE_TEACHER` | `CreateTestRequest` | Cập nhật đề riêng lớp |
| `PATCH` | `/api/exam/classrooms/{classroomId}/tests/{testId}/publish` | `ROLE_TEACHER` | Path `classroomId`, `testId` | Xuất bản đề riêng lớp |
| `DELETE` | `/api/exam/classrooms/{classroomId}/tests/{testId}` | `ROLE_TEACHER` | Path `classroomId`, `testId` | Xóa đề riêng lớp (từ chối nếu đã có kết quả/bài tập) |

### 2.4. `ClassRoomController` (`/api/classrooms`) — 26 endpoints
*Nguồn: `module/classroom/ClassRoomController.java`*
| Method | Path | Quyền | Input | Ghi chú |
|---|---|---|---|---|
| `GET` | `/api/classrooms/mine` | Authenticated | — | DS lớp đang sở hữu (GV) hoặc tham gia (HV) kèm `themeColor`, `bannerUrl` |
| `POST` | `/api/classrooms` | `ROLE_TEACHER` *(check service)* | `{ className, description }` | Tạo lớp mới, tự sinh `joinCode` |
| `PUT` | `/api/classrooms/{classroomId}` | `ROLE_TEACHER` | `{ className, description }` | Sửa tên/mô tả lớp |
| `PATCH` | `/api/classrooms/{classroomId}/appearance` | `ROLE_TEACHER` | `{ themeColor, bannerUrl }` | Đổi màu chủ đề / ảnh bìa lớp |
| `POST` | `/api/classrooms/{classroomId}/join-code/rotate` | `ROLE_TEACHER` | — | Tạo mã lớp mới, vô hiệu hóa mã cũ |
| `POST` | `/api/classrooms/{classroomId}/announcements` | `ROLE_TEACHER` | `{ title, content }` | Đăng bảng tin + thông báo in-app + gửi Gmail HV `APPROVED` |
| `POST` | `/api/classrooms/{classroomId}/invitations` | `ROLE_TEACHER` | `{ emails: [...], message }` | Mời ≤ 100 Gmail (có TK thì duyệt thẳng, chưa có gửi mail kèm `joinCode`) |
| `POST` | `/api/classrooms/join` | Authenticated | `{ classCode }` | Gửi yêu cầu tham gia lớp (`PENDING`) |
| `GET` | `/api/classrooms/{classroomId}/members` | `ROLE_TEACHER` | Query `status` (`PENDING`\|`APPROVED`\|`BLOCKED`\|`REMOVED`) | Danh sách thành viên theo trạng thái |
| `PATCH` | `/api/classrooms/{classroomId}/members/{memberId}` | `ROLE_TEACHER` | `{ status }` (`APPROVED`\|`BLOCKED`\|`REMOVED`) | Duyệt / chặn / xóa thành viên |
| `GET` | `/api/classrooms/{classroomId}/materials` | `TEACHER`/`USER` | — | Tài liệu lớp (`assignmentAttachment=false`, không trả URL gốc) |
| `POST` | `/api/classrooms/{classroomId}/materials` | `ROLE_TEACHER` | Multipart `title`, `file` (PDF ≤ 10 MiB), `notify`, `assignmentAttachment` | Upload PDF private (30/IP, 10/teacher trong 15p; quota 512 MiB/lớp) |
| `GET` | `/api/classrooms/{classroomId}/materials/{materialId}/preview` | `TEACHER`/`USER` | — | Trả `byte[]` `application/pdf` (`Content-Disposition: inline`) |
| `GET` | `/api/classrooms/{classroomId}/materials/{materialId}/download` | `TEACHER`/`USER` | Query `attachment` (mặc định `true`) | Trả `{ url, expiresAt }` link ký Cloudinary 5 phút |
| `DELETE` | `/api/classrooms/{classroomId}/materials/{materialId}` | `ROLE_TEACHER` | — | Xóa cứng DB + xóa tệp Cloudinary (chặn nếu gắn bài tập đang mở) |
| `POST` | `/api/classrooms/{classroomId}/assignments` | `ROLE_TEACHER` | `{ title, instructions, testId, materialId, deadline, latePolicy }` | Tạo bài tập TOEIC hoặc PDF + gửi thông báo & Gmail |
| `GET` | `/api/classrooms/{classroomId}/assignments` | Authenticated | — | DS bài tập của lớp |
| `PATCH` | `/api/classrooms/assignments/{assignmentId}` | `ROLE_TEACHER` | `{ title, instructions, deadline, latePolicy }` | Cập nhật bài tập / gia hạn + thông báo |
| `DELETE` | `/api/classrooms/assignments/{assignmentId}` | `ROLE_TEACHER` | — | Xóa bài tập, gỡ `assignment_id=NULL` ở `test_result`/`exam_session`, xóa PDF |
| `GET` | `/api/classrooms/assignments/{assignmentId}/submissions` | `ROLE_TEACHER` | `sortBy` (`name`\|`score`), `direction` (`ASC`\|`DESC`) | Roster đã nộp / nộp trễ / chưa nộp (phân biệt bài TOEIC qua `resultId` và bài PDF qua `submissionId`, `fileName`) |
| `GET` | `/api/classrooms/assignments/{assignmentId}/summary` | `ROLE_TEACHER` | — | Thống kê số lượng + `averageScore`, `averageScoreSubmissionCount` |
| `PATCH` | `/api/classrooms/assignments/submissions/{resultId}/feedback` | `ROLE_TEACHER` | `{ comment }` | Nhận xét bài làm TOEIC |
| `POST` | `/api/classrooms/assignments/{assignmentId}/pdf-submissions` | `ROLE_USER` | Multipart `file` (PDF ≤ 10 MiB), `note` | HV nộp / nộp lại bài PDF |
| `GET` | `/api/classrooms/assignments/pdf-submissions/{submissionId}/preview` | `TEACHER`/`USER` | — | Trả `byte[]` `application/pdf` (`inline`) |
| `GET` | `/api/classrooms/assignments/pdf-submissions/{submissionId}/download` | `TEACHER`/`USER` | Query `attachment` | Link ký Cloudinary 5 phút |
| `PATCH` | `/api/classrooms/assignments/pdf-submissions/{submissionId}/feedback` | `ROLE_TEACHER` | `{ score, comment }` (`score` `0..990` tùy chọn) | Chấm điểm & nhận xét bài nộp PDF |

### 2.5. `PaymentController` (`/api/payments`) — 5 methods (6 paths)
*Nguồn: `module/payment/PaymentController.java`*
| Method | Path | Quyền | Input | Output & Ghi chú |
|---|---|---|---|---|
| `POST` | `/api/payments/vip/checkout` | Authenticated (20/IP, 10/user) | `{ testId }` | Tạo giao dịch `PENDING` & link QR PayOS (`checkoutUrl`, `transactionReference`, `payosOrderCode`) |
| `POST` | `/api/payments/payos/webhook` và `/api/payments/webhook` | Public (1000/IP) | PayOS JSON + signature | Xác minh HMAC-SHA256, idempotent cấp `TestEntitlement` hoặc chuyển hồ sơ GV sang `PENDING_REVIEW` |
| `GET` | `/api/payments/payos/return` | Public | Query `txnRef` / `orderCode` / `status` | Redirect 302 về `${FRONTEND_URL}/payment/result?...` |
| `GET` | `/api/payments/me/{transactionReference}` | Authenticated | Path `transactionReference` | Đồng bộ từ PayOS API & trả trạng thái giao dịch của chủ sở hữu |
| `GET` | `/api/payments/me` | Authenticated | `page` (1-based), `size` (max 50) | Lịch sử giao dịch của user hiện tại |

### 2.6. `TeacherApplicationController` (`/api/teacher-applications`) — 2 endpoints
*Nguồn: `module/teacher/TeacherApplicationController.java`*
| Method | Path | Quyền | Input | Output & Ghi chú |
|---|---|---|---|---|
| `POST` | `/api/teacher-applications` | Authenticated | `{ statement }` | Tạo hồ sơ (`PENDING_PAYMENT`) + QR PayOS phí giáo viên; hoặc tạo lại QR mới nếu đơn cũ hết hạn |
| `GET` | `/api/teacher-applications/me` | Authenticated | — | Lấy hồ sơ mới nhất (tự đồng bộ trạng thái PayOS nếu đang `PENDING_PAYMENT`) |

### 2.7. `NotificationController` (`/api/notifications`) — 6 endpoints
*Nguồn: `module/notification/NotificationController.java`*
| Method | Path | Quyền | Input / Params | Output & Ghi chú |
|---|---|---|---|---|
| `GET` | `/api/notifications/me` | Authenticated | `unreadOnly`, `category` (`ALL`\|`EXAM`\|`ASSIGNMENT`\|`CLASSROOM`\|`PAYMENT`\|`SYSTEM`), `page`, `size` | `PageResponse<NotificationResponse>` |
| `GET` | `/api/notifications/me/unread-count` | Authenticated | — | `{ unreadCount, totalCount }` |
| `PATCH` | `/api/notifications/{notificationId}/read` | Authenticated | Path `notificationId` | Đánh dấu 1 thông báo đã đọc |
| `PATCH` | `/api/notifications/read-all` | Authenticated | — | Đánh dấu tất cả đã đọc (bulk update) |
| `DELETE` | `/api/notifications/{notificationId}` | Authenticated | Path `notificationId` | Xóa 1 thông báo |
| `DELETE` | `/api/notifications/read` | Authenticated | — | Xóa toàn bộ thông báo đã đọc |

### 2.8. `AiAssistantController` (`/api/ai`) — 3 endpoints
*Nguồn: `module/ai/AiAssistantController.java`*
| Method | Path | Quyền | Rate Limit (15p) | Input & Output |
|---|---|---|---|---|
| `POST` | `/api/ai/chat` | Public (nạp `resultId` nếu là chủ sở hữu) | 60/IP, 45/user | `{ message, resultId, questionId, questionNumber, pageContext, history }` → `AiChatResponseDTO` |
| `POST` | `/api/ai/voice-chat` | Authenticated | 30/IP, 20/user | Multipart `audio` (≤ 4 MiB), `resultId`, `questionId`, `questionNumber`, `pageContext`, `historyJson`, `languageHint`, `clientTranscript` → `AiChatResponseDTO` (kèm `userTranscript`) |
| `POST` | `/api/ai/tts` | Public | 90/IP, 60/user | `{ text, lang }` (`vi`\|`en`, max 900 ký tự) → `byte[]` `audio/mpeg` |

### 2.9. `MediaController` (`/api/media`) — 2 endpoints
*Nguồn: `module/media/MediaController.java`*
| Method | Path | Quyền | Input & Output |
|---|---|---|---|
| `POST` | `/api/media/upload` | `ADMIN` / `TEACHER` | Multipart `file`, `folder`, `privateExamMedia` → ảnh JPEG/PNG ≤ 5 MiB, audio MP3/WAV/M4A ≤ 20 MiB; trả URL + metadata `ExamMediaAsset` |
| `GET` | `/api/media/local/**` | Public | Phục vụ file local fallback công khai (chặn asset `authenticated` của đề VIP) |

### 2.10. `AdminController` (`/api/admin`) — 9 endpoints (`ROLE_ADMIN`)
*Nguồn: `module/admin/AdminController.java`*
| Method | Path | Params / Body | Ghi chú |
|---|---|---|---|
| `GET` | `/api/admin/users` | `PageParams` | Danh sách người dùng phân trang |
| `PATCH` | `/api/admin/changestatus` | `{ userId, isLocked }` | Khóa/mở khóa tài khoản + tăng `authVersion` + audit |
| `GET` | `/api/admin/payments` | `status`, `productType`, `keyword`, `from`, `to`, `page`, `size` | Tra cứu giao dịch PayOS |
| `GET` | `/api/admin/payments/{paymentId}` | Path `paymentId` | Chi tiết đối soát giao dịch (`payosOrderCode`, `payosReference`, `payosCode`, `payosStatus`) |
| `GET` | `/api/admin/metrics/overview` | — | Online 5 phút, login & lượt thi hôm nay/tháng này |
| `GET` | `/api/admin/metrics/tests` | `from`, `to` (`YYYY-MM-DD`, ≤ 367 ngày) | Chuỗi lượt bắt đầu & submit theo ngày |
| `GET` | `/api/admin/metrics/activity` | `from`, `to` (≤ 367 ngày) | Chuỗi hoạt động theo ngày |
| `GET` | `/api/admin/metrics/activity/monthly` | `months` (`1..24`) | Chuỗi hoạt động theo tháng |
| `GET` | `/api/admin/audit-events` | `page`, `size` (max 100) | Nhật ký thao tác nhạy cảm `audit_event` |

### 2.11. `TeacherApplicationAdminController` (`/api/admin/teacher-applications`) — 3 endpoints (`ROLE_ADMIN`)
*Nguồn: `module/admin/TeacherApplicationAdminController.java`*
| Method | Path | Input | Ghi chú |
|---|---|---|---|
| `GET` | `/api/admin/teacher-applications` | `status`, `page`, `size` | Danh sách hồ sơ đăng ký giáo viên |
| `PATCH` | `/api/admin/teacher-applications/{id}/approve` | — | Duyệt & nâng `ROLE_TEACHER` + tăng `authVersion` |
| `PATCH` | `/api/admin/teacher-applications/{id}/reject` | `{ reason }` | Từ chối hồ sơ kèm lý do |

---

## 3. Bảng đầy đủ 39 Mã lỗi (`ErrorCode.java`)

| Enum | Code | HTTP | Message mặc định |
|---|---:|---:|---|
| `INVALID_KEY` | 1001 | 400 | Yêu cầu không hợp lệ |
| `VALIDATION_ERROR` | 1002 | 400 | Dữ liệu gửi lên không hợp lệ |
| `RESOURCE_NOT_FOUND` | 1003 | 404 | Không tìm thấy tài nguyên yêu cầu |
| `DATA_INTEGRITY_VIOLATION` | 1004 | 409 | Dữ liệu đã tồn tại trên hệ thống hoặc vi phạm ràng buộc dữ liệu |
| `REQUEST_BODY_MALFORMED` | 1005 | 400 | Định dạng JSON gửi lên không hợp lệ |
| `ROLE_NOT_FOUND` | 1006 | 400 | Cấu hình sai, chưa có vai trò là user tối thiểu trong database |
| `PART_NOT_FOUND` | 1007 | 400 | Chọn part không đúng chuẩn hoặc không tồn tại part này trong format hiện tại của IIG |
| `UNAUTHENTICATED` | 2001 | 401 | Bạn chưa đăng nhập hoặc phiên đăng nhập đã hết hạn |
| `UNAUTHORIZED` | 2002 | 403 | Bạn không có quyền truy cập chức năng này |
| `USER_NOT_EXISTED` | 2003 | 404 | Người dùng không tồn tại |
| `EMAIL_ALREADY_EXISTS` | 2004 | 400 | Email này đã được sử dụng trên hệ thống |
| `PHONE_ALREADY_EXISTS` | 2005 | 400 | Số điện thoại này đã được sử dụng trên hệ thống |
| `INVALID_CREDENTIALS` | 2006 | 400 | Email/Số điện thoại hoặc mật khẩu không chính xác |
| `OLD_PASSWORD_INCORRECT` | 2007 | 400 | Mật khẩu cũ không chính xác |
| `NEW_PASSWORD_SAME_AS_OLD` | 2008 | 400 | Mật khẩu mới không được trùng với mật khẩu cũ |
| `USER_ACCOUNT_LOCKED` | 2009 | 403 | Tài khoản của bạn đã bị khóa, vui lòng liên hệ quản trị viên |
| `CANNOT_LOCK_CURRENT_USER` | 2010 | 400 | Quản trị viên không thể tự khóa tài khoản của chính mình |
| `PAYMENT_NOT_CONFIGURED` | 2011 | 503 | Thanh toán trực tuyến chưa được cấu hình |
| `TEACHER_APPLICATION_CONFLICT` | 2012 | 409 | Hồ sơ đăng ký giáo viên hiện không thể thực hiện thao tác này |
| `PAYMENT_RECONCILIATION_REQUIRED` | 2013 | 409 | Giao dịch đã hết hạn nhưng chưa có kết quả xác nhận; cần đối soát trước khi tạo giao dịch mới |
| `LOCAL_PASSWORD_NOT_SET` | 2014 | 400 | Tài khoản này chưa có mật khẩu đăng nhập cục bộ để thay đổi |
| `LOCAL_PASSWORD_ALREADY_SET` | 2015 | 409 | Tài khoản đã có mật khẩu cục bộ; hãy dùng chức năng đổi mật khẩu |
| `AUTH_RATE_LIMITED` | 2016 | 429 | Bạn đã gửi quá nhiều yêu cầu. Vui lòng thử lại sau. |
| `MEDIA_STORAGE_NOT_CONFIGURED` | 2017 | 503 | Dịch vụ lưu trữ tệp chưa được cấu hình đầy đủ. Vui lòng kiểm tra cấu hình Cloudinary của máy chủ. |
| `TEST_NOT_FOUND` | 3001 | 404 | Không tìm thấy bài thi yêu cầu |
| `QUESTION_NOT_FOUND` | 3002 | 404 | Không tìm thấy câu hỏi yêu cầu |
| `FILE_NOT_FOUND` | 3003 | 404 | Không tìm thấy file |
| `FILE_UPLOAD_FAILED` | 3004 | 500 | Tải file lên hệ thống thất bại |
| `TEST_RESULT_NOT_FOUND` | 3005 | 404 | Không tìm thấy kết quả làm bài thi |
| `TEST_CONTENT_INVALID` | 3006 | 400 | Đề thi chưa đạt yêu cầu nội dung để xuất bản |
| `TEST_ACCESS_REQUIRED` | 3007 | 403 | Bạn chưa có quyền truy cập đề thi này |
| `TEST_ALREADY_OWNED` | 3008 | 409 | Bạn đã có quyền truy cập đề thi này |
| `CLASSROOM_STORAGE_QUOTA_EXCEEDED` | 3009 | 413 | Lớp đã đạt giới hạn dung lượng tài liệu. |
| `TEST_HAS_HISTORY` | 3010 | 409 | Đề đã có lượt làm, giao dịch hoặc bài tập liên quan; chỉ được sửa tên, ảnh bìa hoặc trạng thái để bảo toàn lịch sử. |
| `COMMENT_NOT_FOUND` | 3015 | 404 | Không tìm thấy bình luận yêu cầu |
| `COMMENT_ACTION_FORBIDDEN` | 3016 | 403 | Bạn không có quyền thao tác trên bình luận này |
| `AI_VOICE_INVALID_AUDIO` | 3017 | 400 | Tệp ghi âm không hợp lệ hoặc vượt quá dung lượng cho phép (tối đa 4 MB). |
| `AI_VOICE_UNAVAILABLE` | 3018 | 503 | Dịch vụ nghe hiểu giọng nói AI hiện không khả dụng. Vui lòng thử lại sau hoặc chuyển sang nhận diện nhanh / nhập chữ. |
| `UNCATEGORIZED_EXCEPTION` | 9999 | 500 | Lỗi hệ thống không xác định |

---

## 4. Đối chiếu 2 chiều Backend ↔ Frontend (`frontend/src/services/*.js`)
1. **Endpoint Backend CÓ nhưng Frontend (`services/`) KHÔNG gọi trực tiếp (3 methods):**
   - `POST /api/payments/payos/webhook` (và alias `/api/payments/webhook`): do máy chủ **PayOS** gọi server-to-server.
   - `GET /api/payments/payos/return`: endpoint fallback redirect trình duyệt (hiện `PayosGatewayService` đặt thẳng `returnUrl` về frontend `/payment/result`).
   - `GET /api/media/local/**`: do thẻ `<img>`/`<audio>` trình duyệt tự tải khi chạy local fallback, không gọi qua `apiClient`.
2. **Lời gọi Frontend CÓ nhưng Backend KHÔNG có endpoint khớp:** **0** (100% các hàm trong 10 file `frontend/src/services/*.js` đều khớp endpoint backend).
