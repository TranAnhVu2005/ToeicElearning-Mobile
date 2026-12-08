import 'package:flutter/material.dart';

import '../constants/app_assets.dart';
import '../theme/editorial_colors.dart';

/// Thanh tiêu đề thương hiệu dùng chung cho các tab chính của ứng dụng:
/// hiển thị logo `TOEIC ELearning`, tiêu đề màn hình (hoặc tên thương hiệu),
/// pill chuỗi ngày học (Streak) bên phải và các nút thao tác (`actions`) nếu có.
class EditorialBrandAppBar extends StatelessWidget
    implements PreferredSizeWidget {
  const EditorialBrandAppBar({
    super.key,
    this.title,
    this.showBrandTitle = false,
    this.streakDays,
    this.onStreakTap,
    this.actions,
  });

  final String? title;
  final bool showBrandTitle;
  final int? streakDays;
  final VoidCallback? onStreakTap;
  final List<Widget>? actions;

  @override
  Size get preferredSize => const Size.fromHeight(60);

  @override
  Widget build(BuildContext context) {
    return AppBar(
      toolbarHeight: 60,
      backgroundColor: EditorialColors.navBg,
      elevation: 0,
      scrolledUnderElevation: 0,
      titleSpacing: 16,
      shape: const Border(
        bottom: BorderSide(color: EditorialColors.lineLight),
      ),
      title: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: Image.asset(
              AppAssets.logo,
              width: 32,
              height: 32,
              fit: BoxFit.cover,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: showBrandTitle
                ? const Text.rich(
                    TextSpan(
                      text: 'TOEIC ',
                      style: TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w700,
                        color: EditorialColors.primary,
                      ),
                      children: [
                        TextSpan(
                          text: 'ELearning',
                          style: TextStyle(color: EditorialColors.accent),
                        ),
                      ],
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  )
                : Text(
                    title ?? 'TOEIC ELearning',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.w700,
                      color: EditorialColors.primary,
                    ),
                  ),
          ),
        ],
      ),
      actions: [
        if (streakDays != null)
          Padding(
            padding: EdgeInsets.only(
              right: (actions == null || actions!.isEmpty) ? 12 : 4,
            ),
            child: Center(
              child: InkWell(
                onTap: onStreakTap,
                borderRadius: BorderRadius.circular(4),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: EditorialColors.surface,
                    border: Border.all(color: EditorialColors.line),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Image.asset(
                        AppAssets.streakDog,
                        width: 20,
                        height: 20,
                        fit: BoxFit.contain,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        '$streakDays ngày',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: EditorialColors.primary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ...?actions,
      ],
    );
  }
}
