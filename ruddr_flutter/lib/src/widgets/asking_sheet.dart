import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';

import '../theme/palette.dart';
import '../theme/tokens.dart';
import 'ask_once.dart' show AskedWhy;
import 'buttons.dart';
import 'glyph.dart';
import 'popover.dart';
import 'tip.dart';

/// The sheet that asks before it acts, a chat's and a project's Delete, a
/// project's Rename, Reset now, and Save as a template: [glyph] and [title] at
/// its head, its [lines], in [leadOf]'s look where they're its words, then
/// Cancel and [act], which closes it and does it ([onAct]), off while there's
/// none, or while it's [off], which its tip says. What [whyNot] says as it's
/// pressed stands under the lines, the sheet staying, as the question at the
/// phone's centre has it ([AskOnce]).
class AskingSheet extends HookWidget {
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
    this.off,
    this.whyNot,
    this.closesAtOnce = true,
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

  /// Why its button is off, as its tip; null for one that isn't.
  final String? off;

  /// Why it can't go now, as with the PC out of reach; null as it can.
  final String? Function()? whyNot;

  /// Whether [act] closes it at once, as but for one that may be refused
  /// first, which closes it itself.
  final bool closesAtOnce;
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
    final why = useState<String?>(null);
    final off = this.off;
    final whyNot = this.whyNot;
    final button = Button(
      label: act,
      firstClickOnly: firstClickOnly,
      look: look,
      tall: phone,
      onPressed: switch (onAct) {
        final onAct? when off == null => () {
          why.value = whyNot?.call();
          if (why.value != null) return;
          if (closesAtOnce) close();
          onAct();
        },
        _ => null,
      },
    );
    return SheetPanel(
      width: width,
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          SheetHead(glyph: glyph, title: title),
          if (whyNot == null)
            ...lines
          else ...[
            ...lines.take(lines.length - 1),
            // Its fold's room is its own, none while there's nothing to say.
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                lines.last,
                AskedWhy(why.value, style: leadOf(context)),
              ],
            ),
          ],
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
                if (off == null) button else Tip(tip: off, child: button),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
