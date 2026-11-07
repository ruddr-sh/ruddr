/// The type and shape tokens of `design/shell/app.css`.
library;

/// The families: Geist for the interface, Geist Mono for code and figures, and
/// Literata, italic, for quoted words (`--font-ui`, `--font-mono` and
/// `--font-read`).
abstract final class Fonts {
  static const ui = 'Geist';
  static const mono = 'Geist Mono';
  static const read = 'Literata';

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
