import 'package:flutter/material.dart';

import '../../../../core/constants/app_assets.dart';
import '../../../../core/theme/editorial_colors.dart';

/// Phân tích chuỗi màu hex `#RRGGBB` của lớp học, trả về `EditorialColors.accent` nếu không hợp lệ.
Color parseClassroomThemeColor(String? hex) {
  if (hex == null || hex.isEmpty) return EditorialColors.accent;
  final clean = hex.replaceFirst('#', '').trim();
  if (clean.length == 6) {
    final parsed = int.tryParse('FF$clean', radix: 16);
    if (parsed != null) return Color(parsed);
  }
  return EditorialColors.accent;
}

/// Ánh xạ `bannerUrl` (`preset:autumn`, `preset:library`, `preset:campus` hoặc URL mạng) sang `ImageProvider`.
ImageProvider resolveClassroomBannerImage(String? rawBanner) {
  final value = (rawBanner ?? '').trim();
  if (value == 'preset:library') {
    return const AssetImage(AppAssets.coursesLibrary);
  }
  if (value == 'preset:campus') {
    return const AssetImage(AppAssets.contactOverview);
  }
  if (value.startsWith('http://') || value.startsWith('https://')) {
    return NetworkImage(value);
  }
  return const AssetImage(AppAssets.classroomAutumn);
}
