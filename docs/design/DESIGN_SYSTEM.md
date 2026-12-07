# DESIGN_SYSTEM — Hệ thiết kế Editorial cho Flutter Mobile

> Nguồn đối chiếu: `docs/05_UI_UX_SPEC.md`, `frontend/index.html`, `frontend/src/editorial.css`, `frontend/src/editorial-application.css`, `PROJECT_CONTEXT.md`.

## 1. Triết lý thị giác: **Editorial**
- Cảm giác như ấn phẩm học thuật hiện đại: typography serif rõ ràng, khoảng trắng thoáng, nền trắng/xám sáng, đường chia mảnh `1px`, góc bo nhỏ gọn, nhấn xanh dương tiết chế.
- **Không dùng:** Neo-brutalism, viền dày, hard shadow, gradient loè loẹt, card lồng card nhiều lớp.
- **Chủ đề (Theme):** Light mode là mặc định và duy nhất ở bản web hiện tại (chưa triển khai Dark mode).

---

## 2. Bảng màu chuẩn (Color Palette)

| Token | Hex | Flutter `Color` | Vai trò sử dụng |
|---|---|---|---|
| `editorialPrimary` | `#111111` | `Color(0xFF111111)` | Heading, tiêu đề chính, icon chủ đạo |
| `editorialText` | `#111827` | `Color(0xFF111827)` | Văn bản nội dung đọc chính |
| `editorialMuted` | `#5B6472` | `Color(0xFF5B6472)` | Chữ phụ, metadata, timestamp, placeholder |
| `editorialSurface` | `#FFFFFF` | `Color(0xFFFFFFFF)` | Nền card, sheet, form, dialog |
| `editorialCanvas` | `#F8FAFC` | `Color(0xFFF8FAFC)` | Nền tổng thể của các trang ứng dụng |
| `editorialSecondary` | `#F1F1F1` | `Color(0xFFF1F1F1)` | Nền phụ, vùng phân nhóm, trạng thái nhấn nhẹ |
| `editorialLine` | `#C9CDD3` | `Color(0xFFC9CDD3)` | Viền & divider mảnh `1px` |
| `editorialLineLight` | `#D1D5DB` | `Color(0xFFD1D5DB)` | Viền ô nhập liệu, bảng, thẻ |
| `editorialAccent` | `#1D4ED8` | `Color(0xFF1D4ED8)` | Nút chính (Primary CTA), link, tab đang chọn, focus ring |
| `editorialAccentSoft` | `#EFF6FF` | `Color(0xFFEFF6FF)` | Nền chip/badge chọn, thông tin nhấn nhẹ |
| `editorialNavBg` | `#FFFCF8` | `Color(0xFFFFFCF8)` | Nền AppBar / BottomNav ấm nhẹ (đồng bộ Navbar web) |
| `editorialNavAccent` | `#4D35C9` | `Color(0xFF4D35C9)` | Điểm nhấn liên kết điều hướng chính trên thanh nav |
| `editorialSuccess` | `#16A34A` | `Color(0xFF16A34A)` | Thành công, đáp án đúng, đã nộp đúng hạn |
| `editorialWarning` | `#D97706` | `Color(0xFFD97706)` | Cảnh báo, nộp trễ, chờ duyệt, sắp hết giờ |
| `editorialDanger` | `#DC2626` | `Color(0xFFDC2626)` | Lỗi, đáp án sai, xóa/hủy, tài khoản bị khóa |

### 8 màu chủ đề lớp học (`classroom.themeColor`)
Đồng bộ theo `ClassroomsPage.jsx` & `ClassroomService.java`: `slate`, `blue`, `indigo`, `emerald`, `teal`, `amber`, `rose`, `violet` (dùng làm màu banner lớp khi không chọn ảnh bìa).

---

## 3. Typography (Phông chữ & Cỡ chữ)

### Nguồn Font & Giấy phép
- **Font chính (Heading & Body):** `Gelasio` (Regular 400, Medium 500, SemiBold 600, Bold 700, Italic).
  - CDN bản web (`frontend/index.html`): `https://fonts.googleapis.com/css2?family=Gelasio:ital,wght@0,400;0,500;0,600;0,700;1,400;1,500;1,600;1,700&family=Ubuntu+Mono:wght@400;700&display=swap`
  - Giấy phép: **SIL Open Font License 1.1 (OFL)** — miễn phí thương mại.
  - Trên Flutter: dùng gói `google_fonts` (`GoogleFonts.gelasioTextTheme()`) hoặc nhúng `.ttf` vào `assets/fonts/` để hoạt động offline ổn định.
- **Font kỹ thuật (Code / Mã đơn / UUID / Class Code):** `Ubuntu Mono` (Regular 400, Bold 700).
  - Giấy phép: **Ubuntu Font Licence 1.0** — miễn phí thương mại.
- **Chữ số đều hàng (Tabular Lining Numerals):**
  - Mọi đồng hồ đếm ngược, điểm số, giá tiền VND, số thứ tự câu hỏi `1..200`, KPI Admin **bắt buộc** dùng `fontFeatures: [FontFeature.liningFigures(), FontFeature.tabularFigures()]` (tương ứng `lining-nums tabular-nums` trên web).

### Thang cỡ chữ (Type Scale)
| Vai trò | Cỡ chữ (`sp`) | Weight | Line-height |
|---|---|---|---|
| Display / Hero Headline | `32` – `40` | `700` | `1.2` |
| Screen Title (`H1`) | `24` | `700` | `1.3` |
| Section Heading (`H2`) | `18` – `20` | `600` | `1.35` |
| Body / Câu hỏi & Đoạn đọc | `16` *(tối thiểu 16sp cho đề thi)* | `400` | `1.55` |
| UI Label / Button | `15` – `16` | `600` | `1.3` |
| Metadata / Caption / Badge | `14` *(không nhỏ hơn 12sp)* | `400` – `500` | `1.4` |

---

## 4. Spacing, Bo góc, Viền & Đổ bóng

- **Baseline 8pt:** `4` (vi mô), `8`, `12`, `16` (padding màn hình chuẩn mobile), `24`, `32`, `48`.
- **Viền (Border):** Mặc định `1.0px` màu `#C9CDD3` / `#D1D5DB`.
- **Bo góc (Border Radius):**
  - Card / Panel / Button / TextField tiêu chuẩn Editorial: **`2dp` – `4dp`** (giữ sắc nét biên tập).
  - Chip / Badge / Avatar: **`999dp`** (`StadiumBorder` / `CircleBorder`).
  - Bottom Sheet / Dialog: top radius `16dp` (hoặc `8dp` theo Editorial).
  - **Riêng Trợ lý AI Nuna (Editorial Companion):**
    - Khung sheet/panel: `24dp`–`26dp`.
    - Bong bóng tin nhắn Nuna: `BorderRadius.only(topLeft: 22, topRight: 22, bottomRight: 22, bottomLeft: 8)`.
    - Bong bóng tin nhắn User: `BorderRadius.only(topLeft: 22, topRight: 22, bottomLeft: 22, bottomRight: 8)`.
    - Chip gợi ý nhanh (`ai-quick-chip`): `999dp`.
    - Khung nhập liệu chat nổi: `22dp`.
- **Đổ bóng (Elevation / Shadow):** Hầu như phẳng (`elevation: 0`, phân tách bằng viền `1px`). Chỉ dùng bóng rất mờ (`BoxShadow(color: Colors.black.withValues(alpha: 0.08), blurRadius: 12, offset: Offset(0, 4))`) cho FAB Nuna, Bottom Sheet và Toast/SnackBar nổi.

---

## 5. Trạng thái tương tác & Accessibility (WCAG 2.2 AA)
- **Độ tương phản:** Văn bản thường ≥ `4.5:1`; chữ lớn và nút điều khiển ≥ `3:1`.
- **Vùng chạm (Touch target):** Mọi nút, tab, ô số câu hỏi, icon button tối thiểu **`48×48dp`**.
- **Trạng thái nút:** Có rõ 4 trạng thái `enabled`, `pressed` (ink splash nhẹ), `disabled` (opacity `0.45`), `loading` (hiển thị `CircularProgressIndicator` 18dp thay/kèm nhãn).
- **Không dựa duy nhất vào màu sắc:** Mọi trạng thái (`Đúng`/`Sai`, `Đã nộp`/`Nộp trễ`/`Chưa nộp`, `Thành công`/`Thất bại`) luôn đi kèm **biểu tượng + nhãn chữ tiếng Việt**.
- **Giảm chuyển động (`MediaQuery.disableAnimations`):** Tắt tự chuyển slide ở Hero Trang chủ và giảm hiệu ứng chuyển cảnh.
