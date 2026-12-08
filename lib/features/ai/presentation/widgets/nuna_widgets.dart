import 'package:flutter/material.dart';

import '../../../../core/constants/app_assets.dart';
import '../../../../core/theme/editorial_colors.dart';
import '../ai_assistant_sheet.dart';

/// Ảnh đại diện tròn của linh vật Nuna (Toby), dùng thống nhất cho nút nổi, header chat và nút hỏi nhanh.
class NunaAvatar extends StatelessWidget {
  const NunaAvatar({
    super.key,
    this.size = 40,
    this.assetPath = AppAssets.tobyUsingLaptop,
    this.showOnlineDot = true,
  });

  final double size;
  final String assetPath;
  final bool showOnlineDot;

  @override
  Widget build(BuildContext context) {
    final dotSize = (size * 0.24).clamp(8.0, 13.0);
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.white,
              border: Border.all(
                color: EditorialColors.lineLight,
                width: 1.5,
              ),
            ),
            child: ClipOval(
              child: Padding(
                padding: EdgeInsets.all(size >= 48 ? 4 : 3),
                child: Image.asset(
                  assetPath,
                  fit: BoxFit.contain,
                ),
              ),
            ),
          ),
          if (showOnlineDot)
            Positioned(
              right: 0,
              bottom: 0,
              child: Container(
                width: dotSize,
                height: dotSize,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: const Color(0xFF22C55E),
                  border: Border.all(color: Colors.white, width: 1.5),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Nút nổi tròn mở Trợ lý AI Nuna với hình linh vật Toby giống phiên bản web (đạt chuẩn >= 48x48dp).
class NunaFloatingButton extends StatelessWidget {
  const NunaFloatingButton({
    super.key,
    this.tooltip = 'Hỏi Trợ lý Nuna',
    required this.onPressed,
  });

  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: tooltip,
    child: Tooltip(
      message: tooltip,
      child: Material(
        shape: const CircleBorder(),
        color: Colors.white,
        elevation: 6,
        shadowColor: Colors.black26,
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onPressed,
          child: const SizedBox(
            width: 56,
            height: 56,
            child: NunaAvatar(
              size: 56,
              assetPath: AppAssets.tobyMainCheering,
              showOnlineDot: true,
            ),
          ),
        ),
      ),
    ),
  );
}

/// Lớp phủ gắn nút mở Trợ lý AI Nuna trên các màn hình ngoài `ShellRoute` (Login, Register, Contact, PaymentResult).
class AiAssistantOverlay extends StatelessWidget {
  const AiAssistantOverlay({super.key, required this.child, this.pageContext});
  final Widget child;
  final String? pageContext;

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      Positioned.fill(child: child),
      Positioned(
        right: 16,
        bottom:
            16 +
            MediaQuery.paddingOf(context).bottom +
            MediaQuery.viewInsetsOf(context).bottom,
        child: NunaFloatingButton(
          tooltip: 'Hỏi Trợ lý Nuna',
          onPressed: () =>
              showAiAssistantSheet(context, pageContext: pageContext),
        ),
      ),
    ],
  );
}
