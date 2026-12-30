import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../widgets/buttons.dart';
import '../widgets/glyph.dart';
import '../widgets/menu_keys.dart' show MenuEntry;

/// A line you copy whole, as the link a sign-in opened (the page's
/// `.si-link`), cut short where it's longer than its well, or, [whole], a
/// command you run in a terminal, read to its end before you do (A485); with
/// the button [label], which puts it on the clipboard. Its ground is the
/// well's, or [ground] over one.
class CopyWell extends StatelessWidget {
  const CopyWell(
    this.line, {
    super.key,
    required this.label,
    this.whole = false,
    this.ground,
  });

  final String line;
  final String label;
  final bool whole;
  final Color? ground;

  void _copy() => Clipboard.setData(ClipboardData(text: line)).ignore();

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 3, 3, 3),
      decoration: BoxDecoration(
        color: ground ?? palette.well,
        borderRadius: BorderRadius.circular(Radii.control(30)),
      ),
      child: Row(
        spacing: 8,
        children: [
          Expanded(
            child: Text(
              line,
              maxLines: whole ? null : 1,
              softWrap: whole,
              overflow: whole ? null : TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: Fonts.mono,
                fontSize: 11.5,
                color: palette.ink2,
              ),
            ),
          ),
          MenuEntry(
            label: label,
            onPress: _copy,
            child: Button(
              label: label,
              glyph: Glyphs.copy,
              look: ButtonLook.ghost,
              small: true,
              onPressed: _copy,
            ),
          ),
        ],
      ),
    );
  }
}
