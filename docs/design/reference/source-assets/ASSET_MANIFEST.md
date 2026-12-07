# ASSET_MANIFEST — Danh mục tài nguyên & Ánh xạ Icon Web → Flutter

> Toàn bộ ảnh và icon nội bộ đã được copy từ `frontend/src/assets/img/` và `frontend/public/` sang `docs/design/reference/source-assets/` (tổng **36 file**). Không copy ảnh rác, không copy `.env`.

---

## 1. Danh sách ảnh & SVG nội bộ đã copy (`assets/images/` & `icons/`)

| Thư mục trong `docs/design/reference/source-assets/` | File | File nguồn gốc | Màn hình sử dụng | Nguồn / Giấy phép |
|---|---|---|---|---|
| `icons/` | `logo1.png` | `frontend/public/logo1.png` | App Icon, Splash, AppBar Logo | Tài sản nội bộ dự án |
| `icons/` | `favicon.png` | `frontend/public/favicon.png` | Favicon / Icon phụ | Tài sản nội bộ dự án |
| `icons/` | `bell.svg` | `frontend/src/assets/img/notifications/bell.svg` | `NotificationsPage` header | Tài sản nội bộ dự án |
| `images/layout/` | `logo1.png` | `frontend/src/assets/img/layout/logo1.png` | Navbar / Header | Tài sản nội bộ dự án |
| `images/layout/` | `anh_cho_co_streak.webp` | `frontend/src/assets/img/layout/anh_cho_co_streak.webp` | Popover / Thẻ Streak học tập | Tài sản nội bộ dự án |
| `images/home/` | `background_sach.jpg` | `frontend/src/assets/img/home/background_sach.jpg` | `HomePage` Hero Slide 1 | Tài sản nội bộ dự án |
| `images/home/` | `bangtrang.jpg` | `frontend/src/assets/img/home/bangtrang.jpg` | `HomePage` Hero Slide 2 | Tài sản nội bộ dự án |
| `images/home/` | `cacChuCai.jpg` | `frontend/src/assets/img/home/cacChuCai.jpg` | `HomePage` Hero Slide 3 | Tài sản nội bộ dự án |
| `images/home/` | `toeic_980_co_ban_tay.jpg` | `frontend/src/assets/img/home/toeic_980_co_ban_tay.jpg` | `HomePage` Hero Slide 4 | Tài sản nội bộ dự án |
| `images/home/` | `lambai.jpg` | `frontend/src/assets/img/home/lambai.jpg` | `HomePage` khối lộ trình học | Tài sản nội bộ dự án |
| `images/home/` | `sanGo.jpg` | `frontend/src/assets/img/home/sanGo.jpg` | `HomePage` nền dưới nội dung | Tài sản nội bộ dự án |
| `images/courses/` | `biasach.jpg` | `frontend/src/assets/img/courses/biasach.jpg` | `CoursesPage` header / fallback | Tài sản nội bộ dự án |
| `images/courses/` | `thuvien.jpg` | `frontend/src/assets/img/courses/thuvien.jpg` | `AdminPageHeader`, `DictationTakePage` | Tài sản nội bộ dự án |
| `images/course-detail/` | `ocean.jpg` | `frontend/src/assets/img/course-detail/ocean.jpg` | `CourseDetailPage` banner | Tài sản nội bộ dự án |
| `images/exam-take/` | `background.jpg` | `frontend/src/assets/img/exam-take/background.jpg` | `ExamTakePage` header | Tài sản nội bộ dự án |
| `images/classrooms/` | `muaThu.jpg` | `frontend/src/assets/img/classrooms/muaThu.jpg` | `ClassroomsPage` preset ảnh bìa lớp | Tài sản nội bộ dự án |
| `images/contact/` | `daihoccantho.jpg`, `hoitruongrua.jpg`, `nhadieuhanh.jpg`, `toancanh.jpg`, `email.png`, `zalo.png` | `frontend/src/assets/img/contact/*` | `ContactPage` | Tài sản nội bộ dự án |
| `images/notifications/` | `bell.svg`, `newspaper.jpg`, `thu_bao_quanh.png` | `frontend/src/assets/img/notifications/*` | `NotificationsPage` | Tài sản nội bộ dự án |
| `images/teacher-application/` | `teacher.png` | `frontend/src/assets/img/teacher-application/teacher.png` | `TeacherApplicationPage` | Tài sản nội bộ dự án |
| `images/mascot/` | `anh_cho_ban_sung.jpg` + 9 ảnh `toby_*.png` (`completion`, `encouragement`, `holding_heart`, `main_cheering`, `sleeping`, `studying_book`, `thinking`, `using_laptop`, `winning_trophy`) | `frontend/src/assets/img/mascot/*` | `AiAssistantWidget` (nền chat Nuna + avatar), trạng thái rỗng/hoàn thành ở `Notifications`, `Dictation`, `TestResult`, `Profile` | Tài sản nội bộ dự án |

---

## 2. Tài nguyên tải từ CDN
| Tài nguyên | URL CDN (`frontend/index.html`) | Giấy phép | Cách dùng trên Flutter |
|---|---|---|---|
| **Gelasio** (400, 500, 600, 700 + Italic) | `https://fonts.googleapis.com/css2?family=Gelasio:...` | SIL Open Font License 1.1 (OFL) | Dùng gói `google_fonts` (`GoogleFonts.gelasioTextTheme`) hoặc tải `.ttf` vào `assets/fonts/` |
| **Ubuntu Mono** (400, 700) | `https://fonts.googleapis.com/css2?family=Ubuntu+Mono:wght@400;700` | Ubuntu Font Licence 1.0 | Dùng `GoogleFonts.ubuntuMono()` cho mã đơn, UUID, mã lớp |

---

## 3. Bảng ánh xạ Icon Web (`lucide-react` v1.41.0) → Flutter (`lucide_icons_flutter`)
> Toàn bộ icon của web đều thuộc bộ **Lucide Icons** (Giấy phép **ISC License**). Gói `lucide_icons_flutter` trên pub.dev sử dụng đúng tên icon tương ứng (chỉ đổi sang `camelCase` đầu chữ thường `LucideIcons.<name>`).

| Nhóm | Icon Web (`lucide-react`) | Icon Flutter (`LucideIcons.*`) | Màn hình dùng |
|---|---|---|---|
| **Điều hướng & Chung** | `Home`, `ArrowLeft`, `ArrowRight`, `ArrowUpRight`, `ChevronLeft`, `ChevronRight`, `ChevronUp`, `ChevronDown`, `Menu`, `X`, `ExternalLink`, `RefreshCw`, `RotateCcw`, `RotateCw`, `Search`, `Filter`, `Sliders`, `Settings`, `Info`, `HelpCircle` | `home`, `arrowLeft`, `arrowRight`, `arrowUpRight`, `chevronLeft`, `chevronRight`, `chevronUp`, `chevronDown`, `menu`, `x`, `externalLink`, `refreshCw`, `rotateCcw`, `rotateCw`, `search`, `slidersHorizontal`/`filter`, `sliders`, `settings`, `info`, `circleHelp` | Toàn app |
| **Tài khoản & Bảo mật** | `User`, `UserPlus`, `UserCheck`, `UserCog`, `Users`, `LogIn`, `LogOut`, `Lock`, `Unlock`, `LockKeyhole`, `Shield`, `ShieldCheck`, `ShieldAlert`, `Mail`, `Phone`, `Camera` | `user`, `userPlus`, `userCheck`, `userCog`, `users`, `logIn`, `logOut`, `lock`, `unlock`, `lockKeyhole`, `shield`, `shieldCheck`, `shieldAlert`, `mail`, `phone`, `camera` | Auth, Profile, Admin Users, Classroom People |
| **Học tập & Đề thi** | `BookOpen`, `GraduationCap`, `Layers`, `FileText`, `Clock`, `Clock3`, `Calendar`, `Flag`, `Highlighter`, `Award`, `Trophy`, `Flame`, `Check`, `CheckCircle2`, `CircleAlert`, `AlertCircle`, `AlertTriangle`, `CircleX`, `LoaderCircle` | `bookOpen`, `graduationCap`, `layers`, `fileText`, `clock`, `clock3`, `calendar`, `flag`, `highlighter`, `award`, `trophy`, `flame`, `check`, `circleCheck`, `circleAlert`, `alertCircle`, `triangleAlert`, `circleX`, `loaderCircle` | Courses, ExamTake, TestResult, Dictation, Streak |
| **Audio & AI Nuna** | `Headphones`, `Play`, `Pause`, `Square`, `Repeat`, `SkipForward`, `Volume2`, `VolumeX`, `Mic`, `Sparkles`, `Lightbulb`, `Languages`, `Copy`, `Maximize2`, `Minimize2`, `MessageSquare`, `MessageSquareText`, `Send` | `headphones`, `play`, `pause`, `square`, `repeat`, `skipForward`, `volume2`, `volumeX`, `mic`, `sparkles`, `lightbulb`, `languages`, `copy`, `maximize2`, `minimize2`, `messageSquare`, `messageSquareText`, `send` | ExamTake, Dictation, AiAssistantWidget, CourseDetail |
| **Lớp học, Thông báo, Admin & PayOS** | `Bell`, `Inbox`, `Pin`, `Plus`, `PlusCircle`, `Edit2`, `Trash2`, `Upload`, `UploadCloud`, `Save`, `Eye`, `Image`, `ZoomIn`, `Link2`, `CreditCard`, `Receipt`, `BadgeCheck`, `ClipboardCheck`, `ClipboardList`, `Activity`, `BarChart3`, `ArrowUpDown`, `MapPin` | `bell`, `inbox`, `pin`, `plus`, `circlePlus`, `pencil`, `trash2`, `upload`, `cloudUpload`, `save`, `eye`, `image`, `zoomIn`, `link2`, `creditCard`, `receipt`, `badgeCheck`, `clipboardCheck`, `clipboardList`, `activity`, `barChart3`, `arrowUpDown`, `mapPin` | Classrooms, Notifications, Payments, TeacherApp, Admin |

