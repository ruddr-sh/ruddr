import 'package:flutter/widgets.dart';

import '../theme/palette.dart';
import '../theme/tokens.dart';
import 'buttons.dart';
import 'glyph.dart';
import 'popover.dart';

/// The sheet that asks before it acts, a chat's and a project's Delete and a
/// project's Rename: [glyph] and [title] at its head, its [lines], in
/// [leadOf]'s look where they're its words, then Cancel and [act], which
/// closes it and does it ([onAct]), off while there's none.
class AskingSheet extends StatelessWidget {
  const AskingSheet({
    super.key,
    required this.width,
    required this.glyph,
    required this.title,
    required this.lines,
    required this.act,
    required this.onAct,
    required this.close,
    this.look = ButtonLook.ink,
    this.firstClickOnly = false,
  });

  /// How wide it is over the window.
  final double width;
  final GlyphData glyph;
  final String title;
  final List<Widget> lines;

  /// What its button says and does, how it looks, and whether a double
  /// click's second press is let go ([Button.firstClickOnly]).
  final String act;
  final VoidCallback? onAct;
  final ButtonLook look;
  final bool firstClickOnly;
  final VoidCallback close;

  /// How its words look.
  static TextStyle leadOf(BuildContext context) => TextStyle(
    fontSize: FontSizes.s,
    height: 1.5,
    color: Palette.of(context).ink3,
  );

  @override
  Widget build(BuildContext context) {
    final phone = Popover.inSheet(context);
    return SheetPanel(
      width: width,
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          SheetHead(glyph: glyph, title: title),
          ...lines,
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: FootButtons(
              children: [
                Button(
                  label: 'Cancel',
                  look: ButtonLook.ghost,
                  tall: phone,
                  onPressed: close,
                ),
                Button(
                  label: act,
                  firstClickOnly: firstClickOnly,
                  look: look,
                  tall: phone,
                  onPressed: switch (onAct) {
                    final onAct? => () {
                      close();
                      onAct();
                    },
                    null => null,
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
