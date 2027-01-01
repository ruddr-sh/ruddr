import 'package:flutter/widgets.dart';

import '../widgets/buttons.dart';
import '../widgets/glyph.dart';
import '../widgets/tip.dart';
import 'glance_pane.dart' show GlancePane;

/// The door to a thing's page on GitHub, ↗: [onPressed] opens it in your
/// browser, or at a glance with Shift held ([openOutside]), which its tip says
/// after its words (live.md, *A Glance*; A808).
class GitHubDoor extends StatelessWidget {
  const GitHubDoor({super.key, required this.onPressed, this.shown})
    : worded = false;

  /// One that says its words after its ↗, on a small button, as on the line of
  /// a picture that can't come (A813).
  const GitHubDoor.worded({super.key, required this.onPressed})
    : worded = true,
      shown = null;

  /// None while its page isn't known yet.
  final VoidCallback? onPressed;

  /// For one that shows and hides ([IconButtonGhost.shown]).
  final bool? shown;

  /// Whether it says its words itself, not in its tip alone.
  final bool worded;

  /// What it says.
  static const label = 'Open on GitHub';

  /// What a door's tip says of a click with Shift held.
  static const glancesLabel = 'Shift+click: at a glance';

  /// [glancesLabel], for a door at [context]: null where nothing opens at a
  /// glance, as on the phone.
  static String? glancesIn(BuildContext context) =>
      GlancePane.holds(context) ? glancesLabel : null;

  @override
  Widget build(BuildContext context) {
    final also = glancesIn(context);
    if (!worded) {
      return IconButtonGhost(
        glyph: Glyphs.external,
        label: label,
        also: also,
        shown: shown,
        onPressed: onPressed,
      );
    }
    final button = Button(
      label: label,
      glyph: Glyphs.external,
      small: true,
      onPressed: onPressed,
    );
    // Its words are on it: its tip has something to add only where it glances.
    return also == null
        ? button
        : Tip(
            tip: label,
            also: also,
            excludeFromSemantics: true,
            child: button,
          );
  }
}
