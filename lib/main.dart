import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:flutter/services.dart';
import 'package:flutter/material.dart';
import 'package:pointer_interceptor/pointer_interceptor.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';

import 'src/controller.dart';
import 'src/iframe.dart';
import 'src/models.dart';
import 'src/services.dart';

part 'src/ui/app_shell.dart';
part 'src/ui/pages.dart';
part 'src/ui/widgets.dart';
part 'src/ui/ui_helpers.dart';

const Color _brandBlue = Color(0xFF185FA5);
const Color _brandBlueDark = Color(0xFF0C447C);
const Color _pageBackground = Color(0xFFF4F7FB);
const Color _softBlue = Color(0xFFE6F1FB);
const Color _softGreen = Color(0xFFEAF3DE);
const Color _softAmber = Color(0xFFFAEEDA);
const Color _softRed = Color(0xFFFCEBEB);

@immutable
class _AppPalette extends ThemeExtension<_AppPalette> {
  const _AppPalette({
    required this.accent,
    required this.accentStrong,
    required this.pageBackground,
    required this.surface,
    required this.surfaceAlt,
    required this.surfaceMuted,
    required this.border,
    required this.divider,
    required this.textPrimary,
    required this.textSecondary,
    required this.textTertiary,
    required this.softAccent,
    required this.selectedSurface,
    required this.successBg,
    required this.successText,
    required this.warningBg,
    required this.warningText,
    required this.dangerBg,
    required this.dangerText,
    required this.navBackground,
    required this.shadow,
    required this.overlayMist,
  });

  final Color accent;
  final Color accentStrong;
  final Color pageBackground;
  final Color surface;
  final Color surfaceAlt;
  final Color surfaceMuted;
  final Color border;
  final Color divider;
  final Color textPrimary;
  final Color textSecondary;
  final Color textTertiary;
  final Color softAccent;
  final Color selectedSurface;
  final Color successBg;
  final Color successText;
  final Color warningBg;
  final Color warningText;
  final Color dangerBg;
  final Color dangerText;
  final Color navBackground;
  final Color shadow;
  final Color overlayMist;

  bool get isDark => pageBackground.computeLuminance() < 0.2;

  @override
  _AppPalette copyWith({
    Color? accent,
    Color? accentStrong,
    Color? pageBackground,
    Color? surface,
    Color? surfaceAlt,
    Color? surfaceMuted,
    Color? border,
    Color? divider,
    Color? textPrimary,
    Color? textSecondary,
    Color? textTertiary,
    Color? softAccent,
    Color? selectedSurface,
    Color? successBg,
    Color? successText,
    Color? warningBg,
    Color? warningText,
    Color? dangerBg,
    Color? dangerText,
    Color? navBackground,
    Color? shadow,
    Color? overlayMist,
  }) {
    return _AppPalette(
      accent: accent ?? this.accent,
      accentStrong: accentStrong ?? this.accentStrong,
      pageBackground: pageBackground ?? this.pageBackground,
      surface: surface ?? this.surface,
      surfaceAlt: surfaceAlt ?? this.surfaceAlt,
      surfaceMuted: surfaceMuted ?? this.surfaceMuted,
      border: border ?? this.border,
      divider: divider ?? this.divider,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      textTertiary: textTertiary ?? this.textTertiary,
      softAccent: softAccent ?? this.softAccent,
      selectedSurface: selectedSurface ?? this.selectedSurface,
      successBg: successBg ?? this.successBg,
      successText: successText ?? this.successText,
      warningBg: warningBg ?? this.warningBg,
      warningText: warningText ?? this.warningText,
      dangerBg: dangerBg ?? this.dangerBg,
      dangerText: dangerText ?? this.dangerText,
      navBackground: navBackground ?? this.navBackground,
      shadow: shadow ?? this.shadow,
      overlayMist: overlayMist ?? this.overlayMist,
    );
  }

  @override
  _AppPalette lerp(ThemeExtension<_AppPalette>? other, double t) {
    if (other is! _AppPalette) {
      return this;
    }
    return _AppPalette(
      accent: Color.lerp(accent, other.accent, t)!,
      accentStrong: Color.lerp(accentStrong, other.accentStrong, t)!,
      pageBackground: Color.lerp(pageBackground, other.pageBackground, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      surfaceAlt: Color.lerp(surfaceAlt, other.surfaceAlt, t)!,
      surfaceMuted: Color.lerp(surfaceMuted, other.surfaceMuted, t)!,
      border: Color.lerp(border, other.border, t)!,
      divider: Color.lerp(divider, other.divider, t)!,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t)!,
      textTertiary: Color.lerp(textTertiary, other.textTertiary, t)!,
      softAccent: Color.lerp(softAccent, other.softAccent, t)!,
      selectedSurface: Color.lerp(selectedSurface, other.selectedSurface, t)!,
      successBg: Color.lerp(successBg, other.successBg, t)!,
      successText: Color.lerp(successText, other.successText, t)!,
      warningBg: Color.lerp(warningBg, other.warningBg, t)!,
      warningText: Color.lerp(warningText, other.warningText, t)!,
      dangerBg: Color.lerp(dangerBg, other.dangerBg, t)!,
      dangerText: Color.lerp(dangerText, other.dangerText, t)!,
      navBackground: Color.lerp(navBackground, other.navBackground, t)!,
      shadow: Color.lerp(shadow, other.shadow, t)!,
      overlayMist: Color.lerp(overlayMist, other.overlayMist, t)!,
    );
  }
}

const _AppPalette _skyBluePalette = _AppPalette(
  accent: _brandBlue,
  accentStrong: _brandBlueDark,
  pageBackground: _pageBackground,
  surface: Colors.white,
  surfaceAlt: Color(0xFFF8FAFC),
  surfaceMuted: Color(0xFFF3F5F8),
  border: Color(0xFFE4EDF6),
  divider: Color(0xFFE5E7EB),
  textPrimary: Color(0xFF111827),
  textSecondary: Color(0xFF475467),
  textTertiary: Color(0xFF667085),
  softAccent: _softBlue,
  selectedSurface: _softBlue,
  successBg: _softGreen,
  successText: Color(0xFF0C7B53),
  warningBg: _softAmber,
  warningText: Color(0xFF7C4D12),
  dangerBg: _softRed,
  dangerText: Color(0xFFC2410C),
  navBackground: Colors.white,
  shadow: Color(0x1A0F172A),
  overlayMist: Colors.white,
);

const _AppPalette _monoPalette = _AppPalette(
  accent: Color(0xFF007AFF),
  accentStrong: Color(0xFF0A58CA),
  pageBackground: Color(0xFFF2F2F7),
  surface: Colors.white,
  surfaceAlt: Color(0xFFF7F7F8),
  surfaceMuted: Color(0xFFF0F0F3),
  border: Color(0xFFD1D1D6),
  divider: Color(0xFFE5E5EA),
  textPrimary: Color(0xFF111111),
  textSecondary: Color(0xFF3C3C43),
  textTertiary: Color(0xFF6E6E73),
  softAccent: Color(0xFFF2F2F7),
  selectedSurface: Color(0xFFF0F0F3),
  successBg: Color(0xFFE8F5EA),
  successText: Color(0xFF1F7A3B),
  warningBg: Color(0xFFFFF4D8),
  warningText: Color(0xFF8A5A00),
  dangerBg: Color(0xFFFFE9E7),
  dangerText: Color(0xFFD70015),
  navBackground: Colors.white,
  shadow: Color(0x14000000),
  overlayMist: Colors.white,
);

const _AppPalette _darkPalette = _AppPalette(
  accent: Color(0xFF64B5F6),
  accentStrong: Color(0xFF90CAF9),
  pageBackground: Color(0xFF0E1116),
  surface: Color(0xFF1C1C1E),
  surfaceAlt: Color(0xFF2C2C2E),
  surfaceMuted: Color(0xFF3A3A3C),
  border: Color(0xFF3A3A3C),
  divider: Color(0xFF48484A),
  textPrimary: Color(0xFFF2F2F7),
  textSecondary: Color(0xFFE1E5EA),
  textTertiary: Color(0xFFC9D1DC),
  softAccent: Color(0xFF2C2C2E),
  selectedSurface: Color(0xFF133A5A),
  successBg: Color(0xFF133522),
  successText: Color(0xFF7EDB9F),
  warningBg: Color(0xFF3A2C12),
  warningText: Color(0xFFFFCC66),
  dangerBg: Color(0xFF3A1F22),
  dangerText: Color(0xFFFF8A80),
  navBackground: Color(0xFF171B22),
  shadow: Color(0x66000000),
  overlayMist: Color(0xFF111827),
);

_AppPalette _paletteForPreset(AppThemePreset preset) {
  switch (preset) {
    case AppThemePreset.mono:
      return _monoPalette;
    case AppThemePreset.dark:
      return _darkPalette;
    case AppThemePreset.skyBlue:
      return _skyBluePalette;
  }
}

_AppPalette _paletteOf(BuildContext context) {
  return Theme.of(context).extension<_AppPalette>() ?? _skyBluePalette;
}

SystemUiOverlayStyle _systemOverlayFor(_AppPalette palette) {
  final iconBrightness = palette.isDark ? Brightness.light : Brightness.dark;
  final statusBrightness = palette.isDark ? Brightness.dark : Brightness.light;
  return SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: iconBrightness,
    statusBarBrightness: statusBrightness,
    systemNavigationBarColor: palette.navBackground,
    systemNavigationBarIconBrightness: iconBrightness,
  );
}

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
      statusBarBrightness: Brightness.light,
      systemNavigationBarColor: Colors.transparent,
      systemNavigationBarIconBrightness: Brightness.dark,
    ),
  );
  runApp(MyApp(controller: AppController.create(), autoHydrate: true));
}
