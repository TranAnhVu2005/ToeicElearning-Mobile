import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'editorial_colors.dart';

/// Cấu hình kiểu chữ Editorial:
/// - `Gelasio`: Phông chữ chính cho tiêu đề, nội dung tiếng Việt và điều hướng.
/// - `Ubuntu Mono`: Phông đơn cách cho mã giao dịch, mã lớp và dữ liệu kỹ thuật.
/// - `tabularFigures`: Đảm bảo các chữ số `0–9` luôn đều chiều cao và độ rộng.
abstract final class EditorialTypography {
  static TextTheme get textTheme => GoogleFonts.gelasioTextTheme().apply(
    bodyColor: EditorialColors.text,
    displayColor: EditorialColors.primary,
  );

  static TextStyle technical({double? fontSize, Color? color}) =>
      GoogleFonts.ubuntuMono(fontSize: fontSize, color: color);

  static const tabularFigures = <FontFeature>[
    FontFeature.liningFigures(),
    FontFeature.tabularFigures(),
  ];
}
