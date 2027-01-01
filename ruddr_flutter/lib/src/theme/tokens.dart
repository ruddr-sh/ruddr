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

  /// A file's mark: Seti's, VS Code's own set (review.md, *File icons*),
  /// one glyph a mark (model/seti.dart).
  static const seti = 'Seti';

  /// Where each family finds the glyphs it lacks that the agents' terminals
  /// draw, such as Claude's ❯ ⏺ ⎿ ⏵ and its spinner's ✻ ✽ ✶ ✳ ✢: in
  /// JuliaMono's, whose every glyph takes one of Geist Mono's cells, so a
  /// screen's columns hold. They go by [signs], without those Unicode shows
  /// as an emoji by itself, such as ✅ ❌ ⭐ ⏳, which come after it from the
  /// system's own font for them, in colour, by its name on a Mac and an
  /// iPhone, on Windows, and on Linux and Android: a system left to choose
  /// may give one of another font's, in one colour (L631).
  static const fallback = [
    signs,
    'Apple Color Emoji',
    'Segoe UI Emoji',
    'Noto Color Emoji',
  ];

  /// JuliaMono without the signs of an emoji's own (tool/signs.dart).
  static const signs = 'Ruddr Signs';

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

/// The corners (look.md, *Corners*; app.css's `--r-*`): a control's from
/// its height, a box's by its kind, a control inside another from its
/// holder's, and what's round. No widget writes a corner as a number.
abstract final class Radii {
  /// How much of its height a control's corner takes: 3/14, the desktop
  /// button's 6 on 28, so that every control reads as round as every other
  /// (buttons/p2 A). A control is a thing one line tall: a button, a tab, a
  /// field, a tag, a key cap, a tip or a list's row.
  static const ofHeight = 3 / 14;

  /// The corner of a control [height] tall: 5.1 on 24, 6 on 28, 8.6 on 40.
  /// One whose words and room set its height takes its ground from
  /// [ControlDecoration], which measures it.
  static double control(double height) => height * ofHeight;

  /// What sits in the page: cards, your messages, the composer, code
  /// blocks; and a box you write in that is taller than a line at rest.
  static const card = 10.0;

  /// What floats: menus, popovers, toasts, the doors.
  static const float = 12.0;

  /// The phone's sheets, at their top.
  static const sheet = 16.0;

  /// The iPhone's own menu over the words you hold, as iOS draws it.
  static const iPhoneMenu = 8.0;

  /// A phone's own screen where it doesn't say how round it is, as most are.
  static const screen = 34.0;

  /// Your message's tail, its corner at the foot of your side, under the
  /// rest of its corners at [card]'s (app.css's `.msg.me .bubble`).
  static const tail = 4.0;

  /// A control [gap] in from the edge of what holds it, whose corner is
  /// [holder]: the holder's less the gap, so that the two curves run side
  /// by side, as a menu's rows do in it.
  static double inside(double holder, double gap) => math.max(0, holder - gap);

  /// A ring [gap] out from a box whose corner is [inner], as a card's ring
  /// is: the box's corner and the gap, the same two curves side by side.
  static double around(double inner, double gap) => inner + gap;

  /// What's round, past half of any height, which Flutter draws as round
  /// ends: a count, a dot, a chip's ends, a thin bar's.
  static const round = 999.0;

  // What marks a thing and holds no words keeps its corner as page 59
  // drew it, "as now" (A221's answer, 5).

  /// A fix's diamond in the team's strip.
  static const fixMark = 1.0;

  /// A run's mark in the code, as a found word's.
  static const runMark = 2.0;

  /// A word a chat's Find lights, over what draws it.
  static const foundMark = 3.0;

  /// A part's little square in a list's group or row.
  static const partMark = 2.0;

  /// A project's square, as Machine lists it.
  static const projectMark = 3.0;

  /// A type's box beside its name in a path.
  static const typeMark = 3.0;

  /// The meter's bar in the context's popover.
  static const meterMark = 3.0;

  /// A decision's flash over its words as a patch changes them.
  static const flashMark = 4.0;

  /// The square of a check's run among its job's, and the phone's, larger (A814).
  static const runSquare = 1.5;
  static const runSquareOnPhone = 2.0;

  /// The bracket under Machine's big bar that spans the VM's share.
  static const bracketMark = 4.0;
}

/// A control's ground whose height its words and room set (look.md,
/// *Corners*): a [BoxDecoration] whose corner is [Radii.control] of the
/// height it's drawn at, whatever the text's size. Past a line, as its
/// words wrap, it stands as a box in the page does, at [Radii.card] at the
/// most, so that a tall one never rounds into a lozenge.
class ControlDecoration extends BoxDecoration {
  const ControlDecoration({
    super.color,
    super.border,
    super.boxShadow,
    super.gradient,
    this.squareLeft = false,
  });

  /// Whether its left corners stand square, as a row's that hangs from a
  /// line on its left does.
  final bool squareLeft;

  /// It drawn [size] large, with the corner that height gives it.
  BoxDecoration at(Size size) {
    final corner = Radius.circular(
      math.min(Radii.control(size.height), Radii.card),
    );
    return BoxDecoration(
      color: color,
      border: border,
      boxShadow: boxShadow,
      gradient: gradient,
      borderRadius: squareLeft
          ? BorderRadius.horizontal(right: corner)
          : BorderRadius.all(corner),
    );
  }

  @override
  Path getClipPath(Rect rect, TextDirection textDirection) =>
      at(rect.size).getClipPath(rect, textDirection);

  @override
  bool hitTest(Size size, Offset position, {TextDirection? textDirection}) =>
      at(size).hitTest(size, position, textDirection: textDirection);

  // Its lerps and its scale stay a control's, as a fade's grounds go.
  @override
  ControlDecoration? lerpFrom(Decoration? a, double t) =>
      _of(super.lerpFrom(a, t));

  @override
  ControlDecoration? lerpTo(Decoration? b, double t) => _of(super.lerpTo(b, t));

  @override
  ControlDecoration scale(double factor) => _of(super.scale(factor))!;

  ControlDecoration? _of(BoxDecoration? box) => box == null
      ? null
      : ControlDecoration(
          color: box.color,
          border: box.border,
          boxShadow: box.boxShadow,
          gradient: box.gradient,
          squareLeft: squareLeft,
        );

  @override
  bool operator ==(Object other) =>
      super == other &&
      other is ControlDecoration &&
      other.squareLeft == squareLeft;

  @override
  int get hashCode => Object.hash(super.hashCode, squareLeft);

  @override
  BoxPainter createBoxPainter([VoidCallback? onChanged]) =>
      _ControlPainter(this, onChanged);
}

/// [ControlDecoration]'s painter: a [BoxDecoration]'s, made again as the
/// size it paints changes.
class _ControlPainter extends BoxPainter {
  _ControlPainter(this._decoration, super.onChanged);

  final ControlDecoration _decoration;
  Size? _size;
  BoxPainter? _painter;

  @override
  void paint(Canvas canvas, Offset offset, ImageConfiguration configuration) {
    final size = configuration.size;
    if (size == null) return;
    if (size != _size) {
      _painter?.dispose();
      _painter = _decoration.at(size).createBoxPainter(onChanged);
      _size = size;
    }
    _painter!.paint(canvas, offset, configuration);
  }

  @override
  void dispose() {
    _painter?.dispose();
    super.dispose();
  }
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
