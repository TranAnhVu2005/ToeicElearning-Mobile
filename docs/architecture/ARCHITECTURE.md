# ARCHITECTURE — Kiến trúc Flutter & Bộ thư viện

## Cấu trúc đang dùng trong mã nguồn

```text
lib/
├── app.dart                    # Composition root: theme, router, provider scope
├── router/                     # Khai báo routes và nối các feature screen
├── core/                       # Chỉ chứa nền tảng dùng chung, không chứa nghiệp vụ feature
│   ├── config/ network/ providers/ storage/ lifecycle/ theme/ utils/ widgets/
└── features/
    ├── admin/                  # Dashboard và các màn hình quản trị
    ├── ai/                     # Trợ lý Nuna, voice, TTS
    ├── auth/                    # Đăng nhập, đăng ký, phiên và token
    ├── classrooms/             # Lớp, thành viên, tài liệu, bài tập và PDF lớp
    ├── contact/                # Liên hệ
    ├── courses/                # Danh mục đề, chi tiết đề, quyền truy cập, bình luận
    ├── dictation/              # Luyện nghe chép chính tả
    ├── exam/                   # Phiên làm bài, lưu câu trả lời, nộp bài
    ├── home/                   # Trang chủ và đề nổi bật
    ├── notifications/          # Danh sách, thao tác và badge thông báo
    ├── payments/               # Checkout VIP, trạng thái và lịch sử thanh toán
    ├── profile/                # Hồ sơ, bảo mật và ghép các tab cá nhân
    ├── results/                # Kết quả và lịch sử làm bài
    └── teacher_application/    # Hồ sơ đăng ký giáo viên
```

Mỗi feature sở hữu `presentation/` và `data/` khi có UI và truy cập dữ liệu. `core/network/ApiClient` chỉ cung cấp thao tác HTTP chung; các endpoint nghiệp vụ và cách diễn giải phản hồi thuộc repository cùng feature. `AuthRepository` chỉ xử lý đăng nhập, đăng ký, Google OAuth, hồ sơ phiên hiện tại và heartbeat.

Các màn hình tổng hợp có thể phối hợp repository của feature khác khi đó là một luồng điều hướng rõ ràng: `CourseDetailScreen` gọi Payments để checkout, còn tab cá nhân hiển thị dữ liệu từ Results và Payments. Không đặt API nghiệp vụ của feature kia vào repository hiện tại.

`router/app_router.dart` là composition layer nên được phép import các màn hình feature. `core/` không được import `features/`; feature chỉ được import `core/` và các feature khác qua các giao diện/repository hẹp cho luồng tích hợp đã nêu.

## 1. Kiến trúc ứng dụng Flutter
- Áp dụng **Feature-first Clean Architecture** (đồng bộ 1–1 với cấu trúc module ở backend & `frontend/src/services/`):
  - `presentation/`: Screens, Widgets, Riverpod Notifiers/Controllers.
  - `domain/`: Models/Entities (Freezed), Enum trạng thái, Validator thuần túy.
  - `data/`: Remote DataSources (Dio API calls theo `API_CONTRACT.md`), Local Storage, Repositories.

### Cấu trúc phân lớp tham khảo ban đầu (`lib/`)

> Đây là phác thảo trước khi triển khai, không phải cây thư mục hiện tại. Cây đang dùng được liệt kê ở mục “Cấu trúc đang dùng trong mã nguồn” phía trên.
```text
lib/
├── main.dart
├── app.dart                        # MaterialApp.router + Editorial Theme + Global Session Listener
├── core/
│   ├── config/env.dart             # Đọc --dart-define (API_BASE_URL, GOOGLE_SERVER_CLIENT_ID...)
│   ├── theme/                      # editorial_colors.dart, editorial_typography.dart, editorial_theme.dart
│   ├── network/
│   │   ├── dio_client.dart         # Dio instance + AuthInterceptor + ErrorInterceptor (401 / 403-2009)
│   │   └── api_response.dart       # ApiResponse<T>, PageResponse<T>, ApiException
│   ├── storage/
│   │   ├── secure_token_storage.dart
│   │   └── draft_storage.dart
│   ├── router/app_router.dart      # GoRouter + AuthRedirect + DeepLinks
│   ├── utils/
│   │   ├── date_time_utils.dart    # Parse & format theo Asia/Ho_Chi_Minh (UTC+7)
│   │   ├── validators.dart         # Email, SĐT ^0\d{9}$, password 6..100
│   │   └── dictation_matcher.dart  # Suffix LCS + tách vế câu giống DictationTakePage.jsx
│   └── widgets/                    # EditorialCard, EditorialButton, AppToast, AppPagination, EmptyState, ErrorView
└── features/
    ├── auth/
    ├── home/
    ├── courses/                    # Danh mục + Chi tiết đề + Bình luận
    ├── exam/                       # ExamTake + ExamSession autosave + Palette sheet
    ├── dictation/                  # DictationTake + Thanh điều khiển audio trên bàn phím
    ├── results/                    # TestResult + Review chi tiết + Luyện lại câu sai
    ├── classrooms/                 # 4 tab + Tùy chỉnh giao diện + PDF Preview + Chấm bài
    ├── notifications/              # Hộp thư 6 danh mục + Badge realtime
    ├── payments/                   # VIP Checkout + PaymentResult + Lịch sử
    ├── teacher_application/        # Hồ sơ đăng ký giáo viên + PayOS QR
    ├── ai_assistant/               # Nuna BottomSheet + Voice WAV 16kHz + TTS
    ├── profile/                    # Hồ sơ + Bảo mật + Streak + Lịch sử
    └── admin/                      # Dashboard + Users + Tests + Payments + TeacherApps
```

---

## 2. Bộ thư viện Flutter khuyến nghị (đều đang được bảo trì tốt, không dư thừa)

| Nhóm | Package (`pubspec.yaml`) | Lý do chọn |
|---|---|---|
| **State Management** | `flutter_riverpod` | An toàn compile-time, dễ quản lý auth state toàn cục, heartbeat 60s, badge thông báo và trạng thái phòng thi phức tạp. |
| **Routing & Deep Link** | `go_router`, `app_links` | Khớp 1–1 với cấu trúc URL của web (`/courses/:testId`, `/results/:resultId`, `/classrooms?joinCode=...`, `/payment/result`). |
| **Network & JSON** | `dio`, `freezed_annotation`, `json_annotation` *(+ `build_runner`, `freezed`, `json_serializable` dev)* | `dio` hỗ trợ `Interceptor` JWT/401/2009, `MultipartFile` upload và `ResponseType.bytes` tải PDF stream. `freezed` sinh immutable model + `fromJson` chính xác. |
| **Bảo mật & Lưu nháp** | `flutter_secure_storage`, `shared_preferences` | Token JWT mã hóa trong Keystore/Keychain; nháp Dictation & `submissionKey` lưu ở `shared_preferences`. |
| **UI & Typography** | `google_fonts`, `lucide_icons_flutter`, `cached_network_image`, `fl_chart` | `google_fonts` cung cấp đúng `Gelasio` & `Ubuntu Mono`; `lucide_icons_flutter` khớp 100% icon `lucide-react` của web; `fl_chart` vẽ biểu đồ Admin Dashboard. |
| **Media & PDF** | `just_audio`, `pdfrx`, `file_picker`, `image_picker` | `just_audio` chỉnh tốc độ `0.5×–2×` mượt cho TOEIC & Dictation; `pdfrx` render PDF native từ `Uint8List` không cần Internet/Google Viewer; `file_picker` chọn PDF ≤ 10 MiB. |
| **Auth & Thanh toán ngoài** | `google_sign_in`, `url_launcher` | `google_sign_in` lấy `idToken` cho backend `/auth/google` & `/user/setpassword`; `url_launcher` mở PayOS QR Checkout. |
| **AI Nuna Voice** | `speech_to_text`, `record`, `flutter_tts` | `record` ghi thẳng `WAV 16kHz mono` gửi `/api/ai/voice-chat`; `speech_to_text` & `flutter_tts` hỗ trợ nghe/đọc dự phòng. |
| **Tiện ích chuẩn** | `uuid`, `intl` | `uuid` sinh `submissionKey` v4 idempotent; `intl` format tiền `vi_VN` (`đ`) và ngày giờ UTC+7. |

---

## 3. Thiết kế Auth, Dio Interceptor & Heartbeat

1. **Auth Flow (`AuthNotifier`):**
   - Khởi động app → đọc `accessToken` từ `flutter_secure_storage`. Nếu có → gọi `GET /api/user/me` đồng bộ hồ sơ & vai trò mới nhất.
   - Khi `POST /api/user/changepassword` hoặc `POST /api/user/setpassword` thành công → backend tăng `authVersion` → app xóa token và điều hướng về `/login`.
2. **Dio Interceptors (`dio_client.dart`):**
   - **Request Interceptor:** bỏ qua gắn `Authorization` với `/auth/login`, `/auth/register`, `/auth/google`; các endpoint còn lại đính kèm `Authorization: Bearer <token>`.
   - **Response / Error Interceptor:**
     - Nếu `statusCode == 401` → gọi `authNotifier.forceLogout(locked: false)`.
     - Nếu `statusCode == 403` và `response.data['code'] == 2009` (hoặc message chứa `"khóa"`/`"locked"`) → gọi `authNotifier.forceLogout(locked: true)` chuyển về `/login?locked=true`.
     - Các `403` khác → ném `ApiException` bình thường, **không** đăng xuất.
3. **Heartbeat `user_presence` (`WidgetsBindingObserver`):**
   - Dùng `Timer.periodic(Duration(seconds: 60))` chỉ chạy khi đã đăng nhập **và** `AppLifecycleState.resumed` (app đang mở trên màn hình). Khi app vào nền (`paused`) thì tạm dừng timer để tiết kiệm pin.
