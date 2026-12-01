import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// PaUtos colours (same palette as the web GUI: soft charcoal + orange, with a light mode).
@immutable
class AppColors extends ThemeExtension<AppColors> {
  const AppColors({
    required this.bg,
    required this.surface,
    required this.surface2,
    required this.surface3,
    required this.inputFill,
    required this.line,
    required this.line2,
    required this.text,
    required this.text2,
    required this.muted,
    required this.dim,
    required this.orange,
    required this.orangeLight,
    required this.orangeText,
    required this.ink,
    required this.green,
    required this.red,
    required this.amber,
  });

  final Color bg, surface, surface2, surface3, inputFill, line, line2;
  final Color text, text2, muted, dim;
  final Color orange, orangeLight, orangeText, ink;
  final Color green, red, amber;

  static const dark = AppColors(
    bg: Color(0xFF1B1A20),
    surface: Color(0xFF23222A),
    surface2: Color(0xFF2A2931),
    surface3: Color(0xFF34333C),
    inputFill: Color(0xFF1B1A20),
    line: Color(0xFF3A3943),
    line2: Color(0xFF4B4A56),
    text: Color(0xFFF6F5F3),
    text2: Color(0xFFD9D8DE),
    muted: Color(0xFFA9A8B4),
    dim: Color(0xFF91909D),
    orange: Color(0xFFFF7F22),
    orangeLight: Color(0xFFFF9648),
    orangeText: Color(0xFFFF9648),
    ink: Color(0xFF1F1005),
    green: Color(0xFF5FE08E),
    red: Color(0xFFFF8585),
    amber: Color(0xFFFCC548),
  );

  static const light = AppColors(
    bg: Color(0xFFE1E2E4),
    surface: Color(0xFFECEDED),
    surface2: Color(0xFFF5F5F6),
    surface3: Color(0xFFD3D4D8),
    inputFill: Color(0xFFF8F8F9),
    line: Color(0xFFC6C7CC),
    line2: Color(0xFFADAEB5),
    text: Color(0xFF1C1B21),
    text2: Color(0xFF383741),
    muted: Color(0xFF5C5B68),
    dim: Color(0xFF666572),
    orange: Color(0xFFFF7F22),
    orangeLight: Color(0xFFFF9648),
    orangeText: Color(0xFFC9540A),
    ink: Color(0xFF1F1005),
    green: Color(0xFF17803F),
    red: Color(0xFFC23434),
    amber: Color(0xFF8F5C00),
  );

  @override
  AppColors copyWith() => this;

  @override
  AppColors lerp(ThemeExtension<AppColors>? other, double t) =>
      other is AppColors ? (t < 0.5 ? this : other) : this;
}

extension AppColorsContext on BuildContext {
  AppColors get colors => Theme.of(this).extension<AppColors>()!;
}

class AppTheme {
  static ThemeData build(Brightness brightness) {
    final c = brightness == Brightness.dark ? AppColors.dark : AppColors.light;
    final scheme = ColorScheme(
      brightness: brightness,
      primary: c.orange,
      onPrimary: c.ink,
      secondary: c.orangeText,
      onSecondary: c.ink,
      error: c.red,
      onError: Colors.white,
      surface: c.surface,
      onSurface: c.text,
      outline: c.line2,
      outlineVariant: c.line,
    );

    OutlineInputBorder border(Color color, [double width = 1]) => OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: color, width: width),
        );

    final base = ThemeData(brightness: brightness, useMaterial3: true);
    return base.copyWith(
      colorScheme: scheme,
      scaffoldBackgroundColor: c.bg,
      extensions: [c],
      textTheme: base.textTheme.apply(bodyColor: c.text, displayColor: c.text),
      dividerTheme: DividerThemeData(color: c.line, thickness: 1, space: 1),
      appBarTheme: AppBarThemeData(
        backgroundColor: c.bg,
        foregroundColor: c.text,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        systemOverlayStyle: brightness == Brightness.dark
            ? SystemUiOverlayStyle.light
            : SystemUiOverlayStyle.dark,
      ),
      inputDecorationTheme: InputDecorationThemeData(
        filled: true,
        fillColor: c.inputFill,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        labelStyle: TextStyle(color: c.muted),
        floatingLabelStyle: TextStyle(color: c.orangeText),
        hintStyle: TextStyle(color: c.dim),
        helperStyle: TextStyle(color: c.dim),
        errorStyle: TextStyle(color: c.red),
        prefixIconColor: c.dim,
        suffixIconColor: c.dim,
        border: border(c.line),
        enabledBorder: border(c.line),
        focusedBorder: border(c.orange, 1.6),
        errorBorder: border(c.red),
        focusedErrorBorder: border(c.red, 1.6),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: c.orange,
          foregroundColor: c.ink,
          disabledBackgroundColor: c.orange.withValues(alpha: 0.5),
          disabledForegroundColor: c.ink.withValues(alpha: 0.6),
          minimumSize: const Size.fromHeight(52),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: c.text,
          side: BorderSide(color: c.line2),
          minimumSize: const Size.fromHeight(48),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: c.orangeText,
          minimumSize: const Size(48, 44),
          textStyle: const TextStyle(fontWeight: FontWeight.w600),
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? c.ink : c.muted,
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? c.orange : c.surface3,
        ),
        trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: c.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        height: 68,
        indicatorColor: c.orange.withValues(alpha: 0.16),
        labelTextStyle: WidgetStateProperty.resolveWith(
          (s) => TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: s.contains(WidgetState.selected) ? c.orangeText : c.muted,
          ),
        ),
        iconTheme: WidgetStateProperty.resolveWith(
          (s) => IconThemeData(
            size: 24,
            color: s.contains(WidgetState.selected) ? c.orangeText : c.muted,
          ),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: c.surface3,
        contentTextStyle: TextStyle(color: c.text),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }
}
