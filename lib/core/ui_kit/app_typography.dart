import 'package:fitplayer_flutter/core/ui_kit/app_colors.dart';
import 'package:fitplayer_flutter/core/ui_kit/app_palette.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Typography scale: Plus Jakarta Sans (template Soft UI).
abstract final class AppTypography {
  static TextStyle _base([Color? color]) => GoogleFonts.plusJakartaSans(
        color: color ?? AppColors.ink,
        height: 1.25,
      );

  static TextStyle _baseFor(AppPalette p) => GoogleFonts.plusJakartaSans(
        color: p.ink,
        height: 1.25,
      );

  /// Large title — album / now playing (~24–26)
  static TextStyle get h1 => _base().copyWith(
        fontSize: 26,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.4,
      );

  /// Section / album header (~20)
  static TextStyle get h2 => _base().copyWith(
        fontSize: 20,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.2,
      );

  /// Track title / screen title (~16)
  static TextStyle get h3 => _base().copyWith(
        fontSize: 16,
        fontWeight: FontWeight.w600,
      );

  static TextStyle get body => _base().copyWith(
        fontSize: 15,
        fontWeight: FontWeight.w500,
      );

  static TextStyle get bodyRegular => _base().copyWith(
        fontSize: 15,
        fontWeight: FontWeight.w400,
      );

  static TextStyle get caption => _base(AppColors.secondaryText).copyWith(
        fontSize: 13,
        fontWeight: FontWeight.w400,
      );

  static TextStyle get label => _base(AppColors.secondaryText).copyWith(
        fontSize: 11,
        fontWeight: FontWeight.w500,
      );

  static TextStyle get button => _base(AppColors.onPrimary).copyWith(
        fontSize: 15,
        fontWeight: FontWeight.w600,
      );

  static TextStyle get buttonSecondary => _base().copyWith(
        fontSize: 15,
        fontWeight: FontWeight.w600,
      );

  static TextStyle buttonFor(AppPalette p) => _baseFor(p).copyWith(
        fontSize: 15,
        fontWeight: FontWeight.w600,
        color: p.onPrimary,
      );

  static TextStyle buttonSecondaryFor(AppPalette p) => _baseFor(p).copyWith(
        fontSize: 15,
        fontWeight: FontWeight.w600,
      );

  static TextTheme textThemeFor(AppPalette p) {
    final base = _baseFor(p);
    final h1 = base.copyWith(
      fontSize: 26,
      fontWeight: FontWeight.w700,
      letterSpacing: -0.4,
    );
    final h2 = base.copyWith(
      fontSize: 20,
      fontWeight: FontWeight.w700,
      letterSpacing: -0.2,
    );
    final h3 = base.copyWith(
      fontSize: 16,
      fontWeight: FontWeight.w600,
    );
    final body = base.copyWith(
      fontSize: 15,
      fontWeight: FontWeight.w500,
    );
    final bodyRegular = base.copyWith(
      fontSize: 15,
      fontWeight: FontWeight.w400,
    );
    final caption = base.copyWith(
      fontSize: 13,
      fontWeight: FontWeight.w400,
      color: p.secondaryText,
    );
    final label = base.copyWith(
      fontSize: 11,
      fontWeight: FontWeight.w500,
      color: p.secondaryText,
    );
    final button = base.copyWith(
      fontSize: 15,
      fontWeight: FontWeight.w600,
      color: p.onPrimary,
    );
    return TextTheme(
      displayLarge: h1,
      displayMedium: h2,
      displaySmall: h3,
      headlineLarge: h1,
      headlineMedium: h2,
      headlineSmall: h3,
      titleLarge: h2,
      titleMedium: h3,
      titleSmall: body,
      bodyLarge: body,
      bodyMedium: bodyRegular,
      bodySmall: caption,
      labelLarge: button,
      labelMedium: label,
      labelSmall: label,
    );
  }

  static TextTheme get textTheme => textThemeFor(AppColors.palette);
}
