import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'editorial_colors.dart';

abstract final class EditorialTypography {
  static TextTheme get textTheme => GoogleFonts.gelasioTextTheme().apply(
    bodyColor: EditorialColors.text,
    displayColor: EditorialColors.primary,
  );

  static TextStyle get technical => GoogleFonts.ubuntuMono();
  static const tabularFigures = <FontFeature>[
    FontFeature.liningFigures(),
    FontFeature.tabularFigures(),
  ];
}
