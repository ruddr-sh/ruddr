import 'package:flutter/widgets.dart';

import '../widgets/buttons.dart';
import '../widgets/glyph.dart';
import 'glance_pane.dart' show GlancePane;

/// The door to a thing's page on GitHub, ↗: [onPressed] opens it in your
/// browser, or at a glance with Shift held ([openOutside]), which its tip says
/// after its words (live.md, *A Glance*; A808).
class GitHubDoor extends StatelessWidget {
  const GitHubDoor({super.key, required this.onPressed, this.shown});

  /// None while its page isn't known yet.
  final VoidCallback? onPressed;

  /// For one that shows and hides ([IconButtonGhost.shown]).
  final bool? shown;

  /// What it says.
  static const label = 'Open on GitHub';

  /// What a door's tip says of a click with Shift held.
  static const glancesLabel = 'Shift+click: at a glance';

  /// [glancesLabel], for a door at [context]: null where nothing opens at a
  /// glance, as on the phone.
  static String? glancesIn(BuildContext context) =>
      GlancePane.holds(context) ? glancesLabel : null;

  @override
  Widget build(BuildContext context) => IconButtonGhost(
    glyph: Glyphs.external,
    label: label,
    also: glancesIn(context),
    shown: shown,
    onPressed: onPressed,
  );
}
