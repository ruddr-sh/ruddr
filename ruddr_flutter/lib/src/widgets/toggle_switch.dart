import 'package:flutter/material.dart';

import '../theme/motion.dart';
import '../theme/palette.dart';
import '../theme/text_size.dart';
import '../theme/tokens.dart';
import 'touch_target.dart';

/// A switch and its words, which a tap anywhere on turns (app.css's
/// `input.ui.switch` in an `.opt-l`): the knob on the left on grey while
/// off, on the right on the accent while on. Its knob slides across, and
/// its ground fades, as a value that changes (motion.md). [wordsFirst],
/// its words come first and it ends the room it's given, as Group by
/// project in the list's filter (design page 1, *Filter and group*).
/// [bare], it stands alone, what it's for beside it already, as in a
/// routine's row (design page 117), and only a screen reader hears its
/// words. A [note] stands under its words, muted, on what it does off or
/// on.
class ToggleSwitch extends StatelessWidget {
  const ToggleSwitch({
    super.key,
    required this.on,
    required this.label,
    required this.onChanged,
    this.wordsFirst = false,
    this.bare = false,
    this.note,
    this.noteSize = FontSizes.xs,
    this.noteFits = false,
  });

  final bool on;

  /// Its words, after it, or before it [wordsFirst].
  final String label;

  /// Takes what it turns to.
  final ValueChanged<bool> onChanged;

  /// Whether its words come first, it at the end of the room it's given.
  final bool wordsFirst;

  /// Whether it stands alone, its words a screen reader's.
  final bool bare;

  /// What stands under its words, at [noteSize]; nothing for null.
  final String? note;
  final double noteSize;

  /// Whether its [note] keeps to one line, shrinking where that has no room
  /// for it, as on a narrow phone, rather than taking another; whole on as
  /// many as it takes, where the phone's text is larger.
  final bool noteFits;

  /// Its track, and the knob on it (`input.ui.switch`).
  static const _width = 30.0;
  static const _height = 18.0;
  static const _knob = 12.0;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final motion = Motion.of(context);
    final track = AnimatedContainer(
      duration: motion.short,
      curve: Motion.curve,
      width: _width,
      height: _height,
      padding: const EdgeInsets.all((_height - _knob) / 2),
      alignment: on ? Alignment.centerRight : Alignment.centerLeft,
      decoration: BoxDecoration(
        color: on ? palette.accent : palette.ink4,
        borderRadius: BorderRadius.circular(_height / 2),
      ),
      child: Container(
        width: _knob,
        height: _knob,
        decoration: BoxDecoration(color: palette.knob, shape: BoxShape.circle),
      ),
    );
    final note = this.note;
    // Whole on as many lines as they take, where the phone's text is larger.
    final larger = TextSize.larger(context);
    final noted = note == null
        ? null
        : Text(
            note,
            style: TextStyle(
              fontSize: noteSize,
              fontWeight: FontWeight.w400,
              color: palette.ink3,
            ),
          );
    final said = Text(
      label,
      maxLines: larger ? null : 1,
      softWrap: larger,
      overflow: larger ? TextOverflow.clip : TextOverflow.ellipsis,
    );
    final words = noted == null
        ? said
        : Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 2,
            children: [
              said,
              noteFits && !larger
                  ? FittedBox(fit: BoxFit.scaleDown, child: noted)
                  : noted,
            ],
          );
    return TouchTarget(
      child: Semantics(
        toggled: on,
        label: label,
        hint: note,
        onTap: () => onChanged(!on),
        excludeSemantics: true,
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => onChanged(!on),
            child: Row(
              mainAxisSize: wordsFirst ? MainAxisSize.max : MainAxisSize.min,
              children: bare
                  ? [track]
                  : wordsFirst
                  ? [Expanded(child: words), const SizedBox(width: 8), track]
                  : [track, const SizedBox(width: 8), Flexible(child: words)],
            ),
          ),
        ),
      ),
    );
  }
}
