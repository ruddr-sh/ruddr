import 'dart:math' as math;

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/widgets.dart';

import '../theme/palette.dart';
import '../widgets/buttons.dart';
import '../widgets/fold.dart';
import '../widgets/glyph.dart';
import '../widgets/whole_pixels.dart';
import 'code_wrap.dart';
import 'review_code.dart';

// A list beside the code it opens, or folded into its button at the code's
// head's left (n54; L278): a review's list, and Files' tree (L623), by one
// measure.

/// How many columns of the code's type the code keeps beside its list
/// (L278).
const besideColumns = 80;

/// How wide the code is at the least beside its list, at [scaler]:
/// its gutter, [besideColumns] of its type and its end, at the code's
/// scale, as its lines wrap ([CodeWrap]). The room holds both once it holds
/// this and the list as wide as it stands.
double codeBesideWidthOf(TextScaler scaler) =>
    (RenderCodeLine.textStart +
        besideColumns * codeAdvanceOf(codeMeasureStyle, scaler) +
        RenderCodeLine.textEnd) *
    codeScale;

/// How a pane's list stands with its code: in a column at the code's left
/// where the room holds both, else folded into its button, which shows it in
/// the code's place (L278); and as that button last said, for as long as the
/// room has it so.
class ListBeside {
  /// Whether the list shows (n54; round 4's rule 18), as its button at
  /// the head's left last said: null for as the pane stands, beside the
  /// code where the room holds both, folded into its button where it
  /// doesn't.
  bool? chosen;

  /// Whether the room holds the list beside the code, as it was last laid
  /// out ([layIn]); null before it's laid out.
  bool? get beside => _beside;
  bool? _beside;

  /// Whether the list's column opens and folds over its time: at once as
  /// Expand gives its pane the window or Collapse docks it, whose motion
  /// uncovers it as it rests.
  bool get glides => _glides;
  var _glides = true;

  /// Whether its pane had the window as it was last laid out, null before
  /// it's laid out.
  bool? _expanded;

  /// The code's type and how wide [codeBesideWidthOf] took the code beside
  /// the list at, so that it's measured once a scale.
  (TextScaler, double)? _measured;

  /// How wide the code is at the least beside the list, at the text's
  /// scale ([codeBesideWidthOf]).
  double codeLeast(TextScaler scaler) => switch (_measured) {
    (final at, final room) when at == scaler => room,
    _ => (_measured = (scaler, codeBesideWidthOf(scaler))).$2,
  };

  /// Its pane is laid out [width] wide, its column [list] wide, given the
  /// window or docked, as [expanded] says: whether that holds both. Across
  /// it, the list stands as the room has it again, whatever its button last
  /// said.
  void layIn(
    double width, {
    required double list,
    required TextScaler scaler,
    required bool expanded,
  }) {
    final beside = width >= list + codeLeast(scaler);
    if (_beside != null && beside != _beside) chosen = null;
    _glides = _expanded == null || _expanded == expanded;
    _expanded = expanded;
    _beside = beside;
  }
}

/// A list's column at its code's left, on the code's ground. It opens across
/// the row and folds back, with no [list], keeping its start, laid out once
/// at its own width, the code gliding beside it (motion.md, *The rule*;
/// [Fold]); at once where it [glides] not. It stands as wide as [width]
/// says, [least] at the least, laid out alone again as that moves. One that
/// [keeps] its list holds it built, out of sight, while it's folded.
class ListColumn extends StatelessWidget {
  const ListColumn({
    super.key,
    required this.width,
    this.least = 0,
    required this.glides,
    this.keeps = false,
    required this.list,
  });

  final ValueListenable<double> width;
  final double least;
  final bool glides;
  final bool keeps;
  final Widget? list;

  @override
  Widget build(BuildContext context) => Fold(
    axis: Axis.horizontal,
    glides: glides,
    keeps: keeps,
    takesKeys: true,
    child: switch (list) {
      final list? => ValueListenableBuilder(
        valueListenable: width,
        builder: (context, width, column) =>
            SizedBox(width: math.max(width, least), child: column),
        child: Container(
          height: double.infinity,
          decoration: BoxDecoration(
            color: Palette.of(context).page,
            border: PixelBorder.of(
              context,
              right: BorderSide(color: Palette.of(context).line),
            ),
          ),
          child: list,
        ),
      ),
      null => null,
    },
  );
}

/// The button at a code's head's left over the list it shows or hides (n54;
/// round 4's rule 18), in ink while the list is [shown]; its tip, [label],
/// says what the list holds.
class ListToggle extends StatelessWidget {
  const ListToggle({
    super.key,
    required this.label,
    required this.shown,
    required this.onPressed,
  });

  final String label;
  final bool shown;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => IconButtonGhost(
    glyph: Glyphs.panel,
    label: label,
    color: shown ? Palette.of(context).ink : null,
    onPressed: onPressed,
  );
}
