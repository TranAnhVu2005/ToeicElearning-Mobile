import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/constants/app_assets.dart';
import '../../../core/theme/editorial_colors.dart';
import '../../../core/utils/date_time_utils.dart';
import '../../../core/widgets/app_feedback.dart';

/// Màn hình Liên hệ & Hỗ trợ: hiển thị kênh điện thoại/Zalo, Email, địa chỉ cơ sở
/// và trạng thái khung giờ hỗ trợ trực tiếp theo múi giờ Việt Nam (UTC+7).
class ContactScreen extends StatelessWidget {
  const ContactScreen({super.key});

  static const _phone = '0359906510';
  static const _email = 'trananhvu314159@gmail.com';
  static const _address =
      'Khu II, Đường 3/2, Phường Xuân Khánh, Quận Ninh Kiều, TP. Cần Thơ';

  Future<void> _copy(BuildContext context, String value) async {
    await Clipboard.setData(ClipboardData(text: value));
    if (context.mounted) {
      AppFeedback.toast(
        context,
        'Đã sao chép thông tin liên hệ.',
        type: FeedbackType.success,
      );
    }
  }

  Future<void> _open(BuildContext context, Uri uri) async {
    final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!opened && context.mounted) {
      AppFeedback.toast(
        context,
        'Không thể mở ứng dụng tương ứng trên thiết bị.',
        type: FeedbackType.warning,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final inHours = DateTimeUtils.isWithinSupportHours();
    return Scaffold(
      appBar: AppBar(title: const Text('Liên hệ')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
          children: [
            Container(
              height: 180,
              decoration: BoxDecoration(
                image: const DecorationImage(
                  image: AssetImage(AppAssets.coursesLibrary),
                  fit: BoxFit.cover,
                ),
                border: Border.all(color: EditorialColors.line),
              ),
              child: ColoredBox(
                color: Colors.white.withValues(alpha: .72),
                child: const Padding(
                  padding: EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        'Liên hệ',
                        style: TextStyle(
                          fontSize: 32,
                          fontWeight: FontWeight.w700,
                          color: EditorialColors.primary,
                        ),
                      ),
                      SizedBox(height: 8),
                      Text(
                        'Tiếp nhận phản hồi về nội dung đề thi, hỗ trợ kỹ thuật khi gặp sự cố trong xử lý giao dịch, hồ sơ giáo viên.',
                        style: TextStyle(color: EditorialColors.text),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: EditorialColors.surface,
                border: Border.all(color: EditorialColors.line),
                borderRadius: BorderRadius.circular(3),
              ),
              child: Row(
                children: [
                  Icon(
                    inHours
                        ? Icons.schedule_outlined
                        : Icons.nights_stay_outlined,
                    color: inHours
                        ? EditorialColors.success
                        : EditorialColors.warning,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          inHours
                              ? 'Đang trong giờ hỗ trợ trực tuyến (08:00 – 21:00, UTC+7)'
                              : 'Ngoài giờ hỗ trợ trực tuyến (08:00 – 21:00, UTC+7)',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: inHours
                                ? EditorialColors.success
                                : EditorialColors.warning,
                          ),
                        ),
                        const SizedBox(height: 2),
                        const Text(
                          'Địa chỉ: $_address',
                          style: TextStyle(
                            fontSize: 13,
                            color: EditorialColors.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            _ContactCard(
              image: AppAssets.contactZalo,
              heading: 'ĐIỆN THOẠI / ZALO TRỰC TIẾP',
              value: '0359 906 510',
              detail:
                  'Khi bạn có vấn đề khẩn cấp cần xử lý, hãy liên hệ ngay với chúng tôi.',
              actionLabel: 'Gọi ngay 0359 906 510',
              onTap: () => _open(context, Uri(scheme: 'tel', path: _phone)),
              onCopy: () => _copy(context, _phone),
              onZalo: () =>
                  _open(context, Uri.parse('https://zalo.me/$_phone')),
            ),
            const SizedBox(height: 12),
            _ContactCard(
              image: AppAssets.contactEmail,
              heading: 'HỘP THƯ ĐIỆN TỬ',
              value: _email,
              detail:
                  'Tiếp nhận góp ý nội dung đề thi, đề xuất tính năng và trao đổi về hồ sơ giáo viên.',
              actionLabel: 'Gửi email hỗ trợ',
              onTap: () => _open(context, Uri(scheme: 'mailto', path: _email)),
              onCopy: () => _copy(context, _email),
            ),
            const SizedBox(height: 20),
            const Text(
              'MÔ TẢ CHÍNH XÁC YÊU CẦU HỖ TRỢ KHI LIÊN HỆ',
              style: TextStyle(
                color: EditorialColors.accent,
                fontWeight: FontWeight.w700,
                fontSize: 13,
              ),
            ),
            const Divider(height: 20),
            const _SupportItem(
              number: '01',
              title: 'Báo lỗi audio, hình ảnh hoặc đáp án câu hỏi',
              detail: 'Vui lòng ghi rõ tên đề thi, phần và số câu.',
            ),
            const _SupportItem(
              number: '02',
              title: 'Hỗ trợ tài khoản, lớp học và giao dịch PayOS',
              detail:
                  'Cung cấp email đăng nhập hoặc mã đơn hàng PayOS một cách chính xác.',
            ),
            const _SupportItem(
              number: '03',
              title: 'Góp ý trải nghiệm phòng thi & tính năng mới',
              detail:
                  'Mọi đóng góp về giao diện làm bài, tốc độ phát audio hoặc tính năng ôn tập đều được ghi nhận.',
            ),
            const SizedBox(height: 16),
            const Text(
              'HÌNH ẢNH KHUÔN VIÊN ĐẠI HỌC CẦN THƠ',
              style: TextStyle(
                color: EditorialColors.accent,
                fontWeight: FontWeight.w700,
                fontSize: 13,
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              height: 196,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: 4,
                separatorBuilder: (_, _) => const SizedBox(width: 10),
                itemBuilder: (context, index) {
                  const gallery = [
                    (AppAssets.contactCtuGate, 'Cổng Đại học Cần Thơ'),
                    (AppAssets.contactTurtleHall, 'Hội trường Rùa'),
                    (AppAssets.contactAdminBuilding, 'Nhà điều hành'),
                    (AppAssets.contactOverview, 'Toàn cảnh khuôn viên'),
                  ];
                  final item = gallery[index];
                  return SizedBox(
                    width: 240,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          Image.asset(item.$1, fit: BoxFit.cover),
                          Positioned(
                            left: 0,
                            right: 0,
                            bottom: 0,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 8,
                              ),
                              color: Colors.black.withValues(alpha: .58),
                              child: Text(
                                item.$2,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 16),
            Container(
              decoration: BoxDecoration(
                color: EditorialColors.surface,
                border: Border.all(color: EditorialColors.lineLight),
                borderRadius: BorderRadius.circular(4),
              ),
              clipBehavior: Clip.antiAlias,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Image.asset(
                    AppAssets.homePractice,
                    height: 150,
                    fit: BoxFit.cover,
                  ),
                  const Padding(
                    padding: EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'MỖI GÓP Ý CỦA BẠN LÀ NHỮNG ĐIỀU ĐÁNG QUÝ MÀ CHÚNG TÔI SẼ CHẮT LỌC ĐỂ NÂNG CẤP HỆ THỐNG',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: EditorialColors.accent,
                            height: 1.4,
                          ),
                        ),
                        SizedBox(height: 6),
                        Text(
                          'Cùng tạo ra một cộng đồng học tiếng Anh sạch, đẹp và cùng nhau tiến bộ nhé.',
                          style: TextStyle(
                            fontSize: 13,
                            color: EditorialColors.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ContactCard extends StatelessWidget {
  const _ContactCard({
    required this.image,
    required this.heading,
    required this.value,
    required this.detail,
    required this.actionLabel,
    required this.onTap,
    required this.onCopy,
    this.onZalo,
  });

  final String image;
  final String heading;
  final String value;
  final String detail;
  final String actionLabel;
  final VoidCallback onTap;
  final VoidCallback onCopy;
  final VoidCallback? onZalo;

  @override
  Widget build(BuildContext context) => Card(
    elevation: 0,
    color: EditorialColors.surface,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(3),
      side: const BorderSide(color: EditorialColors.line),
    ),
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  border: Border.all(color: EditorialColors.lineLight),
                ),
                child: Image.asset(image, fit: BoxFit.contain),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  heading,
                  style: const TextStyle(
                    fontSize: 12,
                    color: EditorialColors.muted,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const Divider(height: 24),
          SelectableText(
            value,
            style: const TextStyle(
              fontSize: 20,
              color: EditorialColors.primary,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            detail,
            style: const TextStyle(color: EditorialColors.muted, height: 1.45),
          ),
          const Divider(height: 24),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              SizedBox(
                height: 48,
                child: TextButton.icon(
                  onPressed: onTap,
                  icon: const Icon(Icons.arrow_forward),
                  label: Text(actionLabel),
                ),
              ),
              SizedBox(
                height: 48,
                child: IconButton(
                  tooltip: 'Sao chép',
                  onPressed: onCopy,
                  icon: const Icon(Icons.copy_outlined),
                ),
              ),
              if (onZalo != null)
                SizedBox(
                  height: 48,
                  child: OutlinedButton.icon(
                    onPressed: onZalo,
                    icon: const Icon(Icons.chat_bubble_outline),
                    label: const Text('Mở Zalo'),
                  ),
                ),
            ],
          ),
        ],
      ),
    ),
  );
}

class _SupportItem extends StatelessWidget {
  const _SupportItem({
    required this.number,
    required this.title,
    required this.detail,
  });
  final String number;
  final String title;
  final String detail;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 12),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          number,
          style: const TextStyle(color: EditorialColors.muted, fontSize: 12),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              Text(
                detail,
                style: const TextStyle(color: EditorialColors.muted),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}
