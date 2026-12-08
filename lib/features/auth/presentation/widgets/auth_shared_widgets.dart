import 'package:flutter/material.dart';

import '../../../../core/theme/editorial_colors.dart';

/// Dải chào mừng kèm linh vật Cún Nuna trên các màn hình Đăng nhập / Đăng ký.
class AuthNunaWelcomeBanner extends StatelessWidget {
  const AuthNunaWelcomeBanner({
    super.key,
    required this.assetPath,
    required this.boldPrefix,
    required this.message,
  });

  final String assetPath;
  final String boldPrefix;
  final String message;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
    decoration: BoxDecoration(
      color: EditorialColors.accentSoft,
      border: Border.all(color: EditorialColors.lineLight),
      borderRadius: BorderRadius.circular(4),
    ),
    child: Row(
      children: [
        Image.asset(assetPath, width: 34, height: 34, fit: BoxFit.contain),
        const SizedBox(width: 10),
        Expanded(
          child: Text.rich(
            TextSpan(
              text: boldPrefix,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: EditorialColors.accent,
              ),
              children: [
                TextSpan(
                  text: message,
                  style: const TextStyle(
                    fontWeight: FontWeight.w400,
                    color: EditorialColors.text,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    ),
  );
}

/// Biểu tượng chữ G 4 màu chuẩn của Google dùng cho nút Đăng nhập bằng Google.
class GoogleLogoIcon extends StatelessWidget {
  const GoogleLogoIcon({super.key, this.size = 20});

  final double size;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: CustomPaint(painter: _GoogleLogoPainter()),
  );
}

class _GoogleLogoPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final stroke = size.width * 0.2;
    final rect = Rect.fromCircle(
      center: Offset(size.width / 2, size.height / 2),
      radius: (size.width - stroke) / 2,
    );
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.butt;

    // Vẽ 4 cung màu đặc trưng của logo Google (đỏ, vàng, xanh lá, xanh dương).
    const deg = 3.1415926535897932 / 180;
    paint.color = const Color(0xFFEA4335);
    canvas.drawArc(rect, -145 * deg, 105 * deg, false, paint);

    paint.color = const Color(0xFFFBBC05);
    canvas.drawArc(rect, 145 * deg, 70 * deg, false, paint);

    paint.color = const Color(0xFF34A853);
    canvas.drawArc(rect, 45 * deg, 100 * deg, false, paint);

    paint.color = const Color(0xFF4285F4);
    canvas.drawArc(rect, -5 * deg, 55 * deg, false, paint);

    // Thanh ngang chữ G màu xanh dương.
    final barPaint = Paint()
      ..color = const Color(0xFF4285F4)
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.butt;
    final y = size.height / 2;
    canvas.drawLine(Offset(size.width * 0.52, y), Offset(size.width * 0.96, y), barPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Khung thông báo lỗi hoặc cảnh báo trên biểu mẫu xác thực.
class AuthNotice extends StatelessWidget {
  const AuthNotice(this.text, {super.key, this.danger = false});

  final String text;
  final bool danger;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 16),
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: danger ? Colors.red.shade50 : Colors.blue.shade50,
      border: Border.all(
        color: danger ? EditorialColors.danger : EditorialColors.accent,
      ),
      borderRadius: BorderRadius.circular(4),
    ),
    child: Text(text),
  );
}
