import 'package:flutter/material.dart';

/// Token desain Masjid Saifillah (tokens.json), terang & gelap.
class AppColors extends ThemeExtension<AppColors> {
  const AppColors({
    required this.brand, required this.onBrand, required this.brandDeep,
    required this.brown, required this.onBrown, required this.sand,
    required this.surface, required this.surfaceRaised, required this.ink,
    required this.inkMuted, required this.border, required this.borderStrong,
    required this.focus,
  });
  final Color brand, onBrand, brandDeep, brown, onBrown, sand, surface, surfaceRaised, ink, inkMuted, border, borderStrong, focus;

  static const light = AppColors(
    brand: Color(0xFF0F6A96), onBrand: Color(0xFFFFFFFF), brandDeep: Color(0xFF0A4A69),
    brown: Color(0xFF7B4A2B), onBrown: Color(0xFFFFFFFF), sand: Color(0xFFE9D9C4),
    surface: Color(0xFFFFFFFF), surfaceRaised: Color(0xFFF6EFE4), ink: Color(0xFF2E1F14),
    inkMuted: Color(0xFF6B5444), border: Color(0xFFDCCCB7), borderStrong: Color(0xFF8A6A52),
    focus: Color(0xFF0F6A96),
  );
  static const dark = AppColors(
    brand: Color(0xFF8CC7E0), onBrand: Color(0xFF1C1511), brandDeep: Color(0xFF3F8DB0),
    brown: Color(0xFFD2A373), onBrown: Color(0xFF1C1511), sand: Color(0xFF4A382C),
    surface: Color(0xFF1C1511), surfaceRaised: Color(0xFF2B2019), ink: Color(0xFFF6EFE4),
    inkMuted: Color(0xFFC4B4A3), border: Color(0xFF4A382C), borderStrong: Color(0xFF9A7C63),
    focus: Color(0xFF8CC7E0),
  );

  @override
  AppColors copyWith() => this;
  @override
  AppColors lerp(ThemeExtension<AppColors>? other, double t) => t < 0.5 ? this : (other as AppColors? ?? this);
}

class Sp {
  static const double s1 = 4, s2 = 8, s3 = 12, s4 = 16, s6 = 24, s8 = 32;
}

class Rad {
  static const double sm = 4, md = 8, lg = 16;
  static BorderRadius get rSm => BorderRadius.circular(sm);
  static BorderRadius get rMd => BorderRadius.circular(md);
  static BorderRadius get rLg => BorderRadius.circular(lg);
}

extension AppTheme on BuildContext {
  AppColors get c => Theme.of(this).extension<AppColors>()!;
  AppText get t => AppText(c);
}

/// Skala tipografi dari token (font sistem).
class AppText {
  AppText(this.c);
  final AppColors c;
  TextStyle _s(double size, double lh, FontWeight w, {Color? color, double? ls}) =>
      TextStyle(fontSize: size, height: lh / size, fontWeight: w, color: color ?? c.ink, letterSpacing: ls);
  TextStyle get display => _s(48, 52, FontWeight.w700);
  TextStyle get heading => _s(28, 34, FontWeight.w700);
  TextStyle get title => _s(20, 26, FontWeight.w600);
  TextStyle get body => _s(16, 24, FontWeight.w400);
  TextStyle get bodyStrong => _s(16, 24, FontWeight.w600);
  TextStyle get small => _s(14, 20, FontWeight.w400);
  TextStyle get smallStrong => _s(14, 20, FontWeight.w600);
  TextStyle get caption => _s(12, 16, FontWeight.w600, color: c.inkMuted, ls: 0.48);
}

ThemeData buildTheme(Brightness b) {
  final c = b == Brightness.dark ? AppColors.dark : AppColors.light;
  final scheme = ColorScheme(
    brightness: b, primary: c.brand, onPrimary: c.onBrand, secondary: c.brown, onSecondary: c.onBrown,
    error: b == Brightness.dark ? const Color(0xFFFFB4A8) : const Color(0xFFB3261E), onError: b == Brightness.dark ? const Color(0xFF1C1511) : Colors.white,
    surface: c.surface, onSurface: c.ink,
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: c.surface,
    canvasColor: c.surface,
    dividerColor: c.border,
    extensions: [c],
    splashFactory: InkRipple.splashFactory,
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating, backgroundColor: c.ink,
      contentTextStyle: TextStyle(color: c.surface, fontSize: 14),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStatePropertyAll(c.surface),
      trackColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? c.brand : c.borderStrong),
      trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
    ),
    bottomSheetTheme: BottomSheetThemeData(backgroundColor: c.surface, shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(Rad.lg)))),
    dialogTheme: DialogThemeData(backgroundColor: c.surface, shape: RoundedRectangleBorder(borderRadius: Rad.rLg)),
    textSelectionTheme: TextSelectionThemeData(cursorColor: c.brand),
  );
}
