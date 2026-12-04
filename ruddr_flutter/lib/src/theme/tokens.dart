/// The type and shape tokens of `design/shell/app.css`.
library;

import 'dart:math' as math;

import 'package:flutter/widgets.dart';

/// The families: Geist for the interface, Geist Mono for figures and screens,
/// Literata, italic, for quoted words (`--font-ui`, `--font-mono` and
/// `--font-read`), and JetBrains Mono for the chat's code.
abstract final class Fonts {
  static const ui = 'Geist';
  static const mono = 'Geist Mono';
  static const read = 'Literata';

  /// The chat's code: in a sentence, in a block, a line's path or command,
  /// and the composer's (chat.md, *JetBrains Mono for code*).
  static const code = 'JetBrains Mono';

  /// Where each family finds the glyphs it lacks that the agents' terminals
  /// draw, such as Claude's ❯ ⏺ ⎿ ⏵ and its spinner's ✻ ✽ ✶ ✳ ✢: in
  /// JuliaMono, whose every glyph takes one of Geist Mono's cells, so a
  /// screen's columns hold.
  static const fallback = ['JuliaMono'];

  /// Geist Mono's own rule, the stroke of its `─`, as a fraction of the
  /// font size: 84 of its 1000 units per em. A terminal draws its box
  /// rules at this weight (L297), as the font would.
  static const monoRule = 0.084;

  /// The window's line height, a multiple of the font size.
  static const height = 1.45;
}

/// The type sizes, in logical pixels (`--fs-xs` to `--fs-l`).
abstract final class FontSizes {
  static const xs = 11.0;
  static const s = 12.5;
  static const m = 13.5;
  static const l = 15.0;
}

/// The corner radii: controls 6, cards 10, and what floats 12 (`--r-control`,
/// `--r-card` and `--r-float`).
abstract final class Radii {
  static const control = 6.0;
  static const card = 10.0;
  static const float = 12.0;
}

/// The shadows of what is raised and what floats (`--shadow-1` and
/// `--shadow-2`), which are deeper on the dark ground.
abstract final class Shadows {
  /// A chosen tab, raised a little.
  static List<BoxShadow> raised(Brightness brightness) => [
    _css(
      brightness == Brightness.dark
          ? const Color(0x66000000)
          : const Color(0x1419191E),
      y: 1,
      blur: 2,
    ),
  ];

  /// What floats over the window: menus and popovers.
  static List<BoxShadow> float(Brightness brightness) => switch (brightness) {
    Brightness.dark => [
      _css(const Color(0x80000000), y: 12, blur: 32),
      _css(const Color(0x59000000), y: 2, blur: 6),
    ],
    Brightness.light => [
      _css(const Color(0x1F19191E), y: 12, blur: 32),
      _css(const Color(0x1419191E), y: 2, blur: 6),
    ],
  };

  /// A CSS shadow: CSS blurs by half its radius, Flutter by its own measure.
  static BoxShadow _css(
    Color color, {
    required double y,
    required double blur,
  }) => BoxShadow(
    color: color,
    offset: Offset(0, y),
    blurRadius: math.max(0, (blur / 2 - .5) / .57735),
  );
}
