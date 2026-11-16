import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../model/project.dart';
import '../theme/form_factor.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../widgets/buttons.dart';
import '../widgets/glyph.dart';

// The one Find (shell.md, *One Find*; L153): the Decisions view's field, at
// the top of Decisions, Notes and Pages.

/// Find (the decisions page's `.dv-find`, and its find state, How it
/// behaves 1): the glass and [hint] on the well, what you type looked for
/// as you type it ([onChanged]), how many it [found] at its end while it
/// looks, and × after them, which clears it, as Escape does. In the phone's
/// app bar it narrows to the room the bar leaves it.
class FindField extends HookWidget {
  const FindField({
    super.key,
    required this.hint,
    required this.text,
    required this.onChanged,
    this.found,
  });

  /// What it says while empty, as "Find a decision".
  final String hint;

  /// What it looks for, as its place keeps it.
  final String text;

  /// Looks for what you typed, the empty text once it's cleared.
  final ValueChanged<String> onChanged;

  /// How many it found, while it looks; nothing shows at null.
  final int? found;

  /// Its width, at most (`.dv-find`).
  static const width = 280.0;

  /// The tip, and what screen readers say, of its ×.
  static const clearLabel = 'Clear';

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final controller = useTextEditingController(text: text);
    // What its place clears or sets elsewhere comes into the field.
    useEffect(() {
      if (controller.text != text) controller.text = text;
      return null;
    }, [text]);
    final written = useListenableSelector(
      controller,
      () => controller.text.isNotEmpty,
    );
    void clear() {
      controller.clear();
      onChanged('');
    }

    final desktop = FormFactor.of(context) != FormFactor.phone;
    final x = IconButtonGhost(
      glyph: Glyphs.x,
      label: clearLabel,
      onPressed: clear,
    );
    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      onKeyEvent: (node, event) {
        if (event is KeyUpEvent ||
            event.logicalKey != LogicalKeyboardKey.escape ||
            controller.text.isEmpty) {
          return KeyEventResult.ignored;
        }
        clear();
        return KeyEventResult.handled;
      },
      child: Container(
        height: 30,
        constraints: const BoxConstraints(maxWidth: width),
        // × stands as far from the end as from the top and the foot.
        padding: EdgeInsetsDirectional.only(start: 10, end: written ? 3 : 10),
        decoration: BoxDecoration(
          color: palette.well,
          borderRadius: BorderRadius.circular(Radii.control),
        ),
        child: Row(
          children: [
            Glyph(Glyphs.search, size: 14, color: palette.ink3),
            const SizedBox(width: 8),
            Expanded(
              // Material's field asks for a Material over it; the well is
              // the field's ground.
              child: Material(
                type: MaterialType.transparency,
                child: TextField(
                  controller: controller,
                  onChanged: onChanged,
                  maxLines: 1,
                  cursorColor: palette.ink,
                  cursorWidth: 1.5,
                  // Material's field starts from its own type, so the
                  // window's is set again in full.
                  style: TextStyle(
                    fontSize: FontSizes.s,
                    fontWeight: FontWeight.w400,
                    letterSpacing: 0,
                    height: Fonts.height,
                    leadingDistribution: TextLeadingDistribution.even,
                    color: palette.ink,
                  ),
                  decoration: InputDecoration(
                    isCollapsed: true,
                    border: InputBorder.none,
                    floatingLabelBehavior: FloatingLabelBehavior.never,
                    hintText: hint,
                    hintStyle: TextStyle(color: palette.ink3),
                    hintFadeDuration: Duration.zero,
                  ),
                ),
              ),
            ),
            if (found case final found?) ...[
              const SizedBox(width: 8),
              Text(
                '$found found',
                style: TextStyle(
                  fontFamily: Fonts.mono,
                  fontSize: 11,
                  color: palette.ink3,
                ),
              ),
            ],
            if (written) ...[
              const SizedBox(width: 4),
              desktop ? Tooltip(message: clearLabel, child: x) : x,
            ],
          ],
        ),
      ),
    );
  }
}

/// Whether one of [texts] holds what [find] looks for, its case aside, as
/// the server's Find of decisions reads it: the words as you typed them,
/// their spaces at either end left out.
bool findsIn(String find, Iterable<String> texts) {
  final wanted = find.trim().toLowerCase();
  return wanted.isEmpty ||
      texts.any((text) => text.toLowerCase().contains(wanted));
}

/// What a Find looks for in one place, as you type it, while the place
/// shows: empty while it doesn't look.
class FindText extends Notifier<String> {
  @override
  String build() => '';

  /// Looks for [text] as you type it.
  void look(String text) => state = text;
}

/// What project [ProjectId]'s Notes' Find looks for, while Notes shows.
final notesFindProvider = NotifierProvider.autoDispose
    .family<FindText, String, ProjectId>((_) => FindText());
