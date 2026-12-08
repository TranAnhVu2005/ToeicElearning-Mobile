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
