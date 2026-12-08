# DATA_MODELS — Mô hình dữ liệu & Enum

> Nguồn đối chiếu: 23 JPA Entities + 3 Base classes trong `backend/src/main/java/com/ctu_cit_nienLuanNganh/toeicLearning/entity/`, 7 Enums, và `database/toeic_elearning.sql`.

## 1. Lớp cơ sở dùng chung (`entity/base/`)
- `BaseEntity.java`: `id` (`String`, UUID 36 ký tự, PK).
- `BaseCreatedEntity.java`: kế thừa `BaseEntity` + `createdAt` (`LocalDateTime`, không null).
- `BaseCreatedUpdatedEntity.java`: kế thừa `BaseCreatedEntity` + `updatedAt` (`LocalDateTime`, không null).

---

## 2. Danh sách đầy đủ 23 Entity / Bảng MySQL

| # | Entity Java | Bảng SQL | Khóa ngoại & Quan hệ chính | Các trường cốt lõi & ràng buộc |
|---|---|---|---|---|
| 1 | `Role` | `role` | 1–N với `User` | `roleName` (`VARCHAR(50)`, unique: `ROLE_ADMIN`, `ROLE_USER`, `ROLE_TEACHER`) |
| 2 | `User` | `user` | N–1 `Role` (`role_id`, not null) | `userName`, `userEmail` (unique), `userNumberphone` (nullable, unique), `userPassword` (`@JsonIgnore`), `userAvatar`, `authProvider` (`LOCAL`/`GOOGLE`), `googleSub` (unique, `@JsonIgnore`), `isLocked` (default `false`), `authVersion` (`@JsonIgnore`, default `0`), `currentStreak`, `highestStreak`, `totalScore`, `lastActiveDate` |
| 3 | `UserPresence` | `user_presence` | 1–1 `User` (`@MapsId` `user_id` vừa PK vừa FK) | `lastSeenAt` (indexed `idx_user_presence_last_seen`) |
| 4 | `LoginAttemptBucket` | `auth_login_attempt` | Độc lập (không dùng `BaseEntity`) | `bucketKey` (PK `VARCHAR(64)` SHA-256), `attemptCount` (`INT`), `windowStartedAt` (`DATETIME`) |
| 5 | `AuditEvent` | `audit_event` | Không FK cứng (lưu `actorUserId`, `targetId`) | `occurredAtUtc`, `actorUserId`, `actorRole`, `action`, `targetType`, `targetId`, `outcome` (`SUCCESS`/`FAILURE`), `detailsSummary` |
| 6 | `Part` | `part` | 1–N `ContextQuestion` | `partNumber` (`1..7`, unique), `partName`, `description` |
| 7 | `Test` | `test` | N–1 `Classroom` (`classroom_id`, nullable), N–1 `User` (`owner_teacher_id`, nullable), 1–N `ContextQuestion` | `titleTest`, `description`, `coverImageUrl` (nullable), `status` (`TestStatus`), `isVip` (default `false`), `vipPriceVnd` (nullable), `durationMinutes` |
| 8 | `ContextQuestion` | `context_question` | N–1 `Test` (`test_id`), N–1 `Part` (`part_id`, expose `@JsonProperty("partNumber")`), 1–N `Question` | `orderIndex`, `paragraph` (`TEXT`), `transcript` (`TEXT`), `translation` (`TEXT`), `audioUrl`, `imageUrl`, `audioPublicId`, `audioFormat`, `audioDeliveryType`, `imagePublicId`, `imageFormat`, `imageDeliveryType` |
| 9 | `Question` | `question` | N–1 `ContextQuestion` (`context_question_id`) | `questionNumber` (`1..200`), `questionContent` (nullable cho Part 6), `optionA`, `optionB`, `optionC`, `optionD` (nullable cho Part 2), `correctAnswer` (`A`/`B`/`C`/`D`), `explanation` |
| 10 | `ExamMediaAsset` | `exam_media_asset` | N–1 `User` (`uploaded_by_id`) | `publicId` (unique), `format`, `resourceType` (`image`/`video`), `deliveryType` (`authenticated`), `createdAt` |
| 11 | `ExamSession` | `exam_session` | N–1 `User`, N–1 `Test`, N–1 `Assignment` (nullable), N–1 `TestResult` `sourceResult` (nullable), N–1 `TestResult` `testResult` (nullable) | `scopeKey`, `testContentFingerprint` (SHA-256), `startedAt`, `expiresAt`, `durationLimitSeconds` (nullable), `status` (`ExamSessionStatus`), `targetQuestionIds` (`LONGTEXT`), `answersJson` (`LONGTEXT`), `lastSavedAt` |
| 12 | `TestResult` | `test_result` | N–1 `User`, N–1 `Test`, N–1 `Part` (nullable), N–1 `Assignment` (nullable, `ON DELETE SET NULL`), N–1 `TestResult` `sourceResult` (nullable), 1–N `UserAnswer` | `submissionKey` (unique cùng `(user_id, submission_key)`), `score` (estimated scaled hoặc raw count), `scoreType` (`ESTIMATED_SCALED` / `RAW_CORRECT_COUNT`), `listeningScore`, `readingScore`, `correctCount`, `totalQuestions`, `totalTime`, `assignmentDeadlineSnapshot`, `assignmentLate`, `teacherComment`, `commentedAt` |
| 13 | `UserAnswer` | `user_answer` | N–1 `TestResult` (`test_result_id`), N–1 `Question` (`question_id`) | `selectedAnswer` (nullable nếu bỏ trống), `isCorrect` |
| 14 | `TestComment` | `test_comment` | N–1 `Test` (`test_id`), N–1 `User` (`user_id`) | `content` (`TEXT`, max 2000). *Lưu ý: bảng SQL có thêm `parent_id` nhưng Entity hiện ánh xạ phẳng 1 cấp.* |
| 15 | `TeacherApplication` | `teacher_application` | N–1 `User` (`user_id`), N–1 `User` `reviewedBy` (nullable) | `statement` (`TEXT`), `status` (`TeacherApplicationStatus`), `rejectionReason`, `reviewedAt` |
| 16 | `PaymentTransaction` | `payment_transaction` | N–1 `User`, N–1 `TeacherApplication` (nullable), N–1 `Test` (nullable), 1–0..1 `TestEntitlement` | `amount` (`DECIMAL(10,2)` / VND), `payosOrderCode` (unique), `productType` (`TEST_VIP` / `TEACHER_APPLICATION`), `productNameSnapshot`, `status` (`PENDING`, `SUCCESS`, `FAILED`, `CANCELLED`, `EXPIRED`), `paymentDate`, `payosReference`, `payosCode`, `payosStatus`, `paidAt` |
| 17 | `TestEntitlement` | `test_entitlement` | N–1 `User`, N–1 `Test`, 1–1 `PaymentTransaction` (`payment_transaction_id`, unique) | `source` (`PAYMENT`), unique `(user_id, test_id)`, không có `expiresAt` (vĩnh viễn) |
| 18 | `Classroom` | `classroom` | N–1 `User` (`teacher_id`), 1–N `ClassMember`, `Material`, `Assignment`, `Test` | `className`, `description` (nullable), `joinCode` (unique), `themeColor` (nullable), `bannerUrl` (nullable), `active` |
| 19 | `ClassMember` | `class_member` | N–1 `Classroom`, N–1 `User` (`student_id`), N–1 `User` (`reviewed_by_id`, nullable) | `status` (`PENDING`, `APPROVED`, `BLOCKED`, `REMOVED`), `joinedAt`, `reviewedAt`, unique `(class_id, student_id)` |
| 20 | `Material` | `material` | N–1 `Classroom`, N–1 `User` (`uploaded_by_id`) | `title`, `originalFileName`, `cloudinaryPublicId`, `fileUrl`, `fileFormat`, `contentType`, `sizeBytes`, `active`, `assignmentAttachment` (boolean) |
| 21 | `Assignment` | `assignment` | N–1 `Classroom`, N–1 `Test` (nullable), N–1 `Material` (nullable, `ON DELETE SET NULL`), N–1 `User` (`created_by_id`) | `title`, `instructions`, `deadline` (`LocalDateTime`), `latePolicy` (`LatePolicy`), `active` |
| 22 | `AssignmentSubmission` | `assignment_submission` | N–1 `Assignment`, N–1 `User` (`student_id`) | `fileName`, `cloudinaryPublicId`, `cloudinaryUrl`, `fileSizeBytes`, `note`, `deadlineSnapshot`, `isLate`, `submittedAt`, `score` (`0..990`, nullable), `teacherComment`, `gradedAt`, unique `(assignment_id, student_id)` |
| 23 | `Notification` | `notification` | N–1 `User` (`user_id`) | `type`, `category` (`EXAM`, `ASSIGNMENT`, `CLASSROOM`, `PAYMENT`, `SYSTEM`), `title`, `message`, `targetUrl`, `isRead`, `readAt` |

---

## 3. Danh sách đầy đủ 7 Enums

| # | Enum | File nguồn | Các giá trị |
|---|---|---|---|
| 1 | `ErrorCode` | `common/enums/ErrorCode.java` | 39 mã lỗi (xem bảng chi tiết trong `API_CONTRACT.md`) |
| 2 | `ExamSessionStatus` | `common/enums/ExamSessionStatus.java` | `ACTIVE`, `SUBMITTED`, `CANCELLED`, `EXPIRED` |
| 3 | `RoleType` | `common/enums/RoleType.java` | `ROLE_USER`, `ROLE_ADMIN` *(lưu ý: `ROLE_TEACHER` có trong bảng SQL `role` và dùng bằng chuỗi ở `@PreAuthorize` / `TeacherApplicationService`)* |
| 4 | `TeacherApplicationStatus` | `common/enums/TeacherApplicationStatus.java` | `PENDING_PAYMENT`, `PENDING_REVIEW`, `APPROVED`, `REJECTED` |
| 5 | `TestCatalogCategory` | `common/enums/TestCatalogCategory.java` | `ALL`, `FULL`, `LISTENING`, `READING` |
| 6 | `TestStatus` | `common/enums/TestStatus.java` | `DRAFT`, `PUBLISHED` |
| 7 | `LatePolicy` | `module/classroom/LatePolicy.java` | `REJECT_AFTER_DEADLINE`, `ACCEPT_AND_MARK_LATE` |

---

## 4. Schema Request DTO cho trình soạn đề (`TestBuilder`)
- **`CreateTestRequest`** (dùng cho `POST /api/exam/create`, `PUT /api/exam/update/{testID}`, `POST/PUT /api/exam/classrooms/{classroomId}/tests`):
  ```json
  {
    "titleTest": "ETS TOEIC 2026 - TEST 01",
    "coverImageUrl": "https://res.cloudinary.com/.../cover.jpg",
    "clearCoverImage": false,
    "status": "DRAFT | PUBLISHED",
    "isVip": false,
    "vipPriceVnd": 199000,
    "parts": [
      {
        "partNumber": 1,
        "contextQuestions": [
          {
            "orderIndex": 1,
            "audioUrl": "...",
            "audioPublicId": "...",
            "audioFormat": "mp3",
            "audioDeliveryType": "authenticated",
            "imageUrl": "...",
            "imagePublicId": "...",
            "imageFormat": "jpg",
            "imageDeliveryType": "authenticated",
            "paragraph": "...",
            "transcript": "...",
            "translation": "...",
            "questions": [
              {
                "questionNumber": 1,
                "questionContent": "...",
                "optionA": "...",
                "optionB": "...",
                "optionC": "...",
                "optionD": "...",
                "correctAnswer": "A",
                "explanation": "..."
              }
            ]
          }
        ]
      }
    ]
  }
  ```
- **`TestMetadataRequest`** (dùng cho `PATCH /api/exam/update/{testID}/metadata`):
  `{ "titleTest": "...", "coverImageUrl": "...", "clearCoverImage": false, "status": "PUBLISHED", "isVip": true, "vipPriceVnd": 199000 }`

## 5. Điểm cần lưu ý khi parse JSON trên Flutter
- Các trường ngày giờ từ backend (`LocalDateTime`) **không kèm timezone offset** (ví dụ `"2026-12-07T19:30:00"`), luôn hiểu theo múi giờ **`Asia/Ho_Chi_Minh` (UTC+7)**.
- Các boolean có tiền tố `is...` như `isLocked`, `isVip`, `isFirst`, `isLast`, `isRead`, `isLate` cần kiểm tra tên key JSON khớp đúng DTO (backend đã gắn `@JsonProperty("isLocked")` ở các DTO Admin/User).
