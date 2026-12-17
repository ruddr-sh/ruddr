import 'package:flutter/material.dart';

import 'palette.dart';
import 'tokens.dart';

/// The app's two themes: Material's pieces in app.css's colours and type, and
/// every colour token as the [Palette] extension.
abstract final class AppTheme {
  static final light = _theme(Brightness.light, Palette.light);
  static final dark = _theme(Brightness.dark, Palette.dark);

  static ThemeData _theme(Brightness brightness, Palette palette) {
    return ThemeData(
      brightness: brightness,
      colorScheme: ColorScheme(
        brightness: brightness,
        primary: palette.accent,
        onPrimary: palette.onAccent,
        secondary: palette.accent,
        onSecondary: palette.onAccent,
        error: palette.negative,
        onError: palette.onNegative,
        surface: palette.page,
        onSurface: palette.ink,
      ),
      // Its pieces' room is the app's own, the same on every platform, as
      // the design pages draw it: never Material's closer desktop default,
      // which set a message box's words low in it on Windows (the owner,
      // 2026-12-16: "The bottom part seems smaller than the top"; L432).
      visualDensity: VisualDensity.standard,
      scaffoldBackgroundColor: palette.page,
      canvasColor: palette.page,
      fontFamily: Fonts.ui,
      fontFamilyFallback: Fonts.fallback,
      // The window's text, app.css's `.win`. CSS sets a line's extra height
      // evenly above and below its glyphs.
      textTheme: TextTheme(
        bodyMedium: TextStyle(
          fontSize: FontSizes.m,
          fontWeight: FontWeight.w400,
          height: Fonts.height,
          leadingDistribution: TextLeadingDistribution.even,
          letterSpacing: 0,
          color: palette.ink,
        ),
      ),
      extensions: [palette],
    );
  }
}
