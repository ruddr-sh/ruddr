import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// [text] on one line, cut short with … where it doesn't fit, as a path
/// is, which a selection copies whole from where it starts once it reaches
/// the cut: Flutter's paragraph copies only what shows of it (L179).
class CutLine extends StatefulWidget {
  const CutLine(this.text, {super.key, this.style});

  final String text;
  final TextStyle? style;

  @override
  State<CutLine> createState() => _CutLineState();
}

class _CutLineState extends State<CutLine> {
  final _line = GlobalKey();
  late final _whole = _WholeWhenCut(
    paragraph: () => _paragraphIn(_line.currentContext?.findRenderObject()),
    text: () => widget.text,
  );

  /// The paragraph [box] is or holds: a selectable text puts the text
  /// cursor's region around it.
  static RenderParagraph? _paragraphIn(RenderObject? box) {
    if (box == null || box is RenderParagraph) return box as RenderParagraph?;
    RenderParagraph? found;
    box.visitChildren((child) => found ??= _paragraphIn(child));
    return found;
  }

  @override
  void dispose() {
    _whole.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SelectionContainer(
    delegate: _whole,
    child: Text(
      widget.text,
      key: _line,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: widget.style,
    ),
  );
}

/// What a [CutLine] holds of a selection: what shows of it, as Flutter's
/// own, until the selection reaches the cut, then the rest of the line
/// too.
class _WholeWhenCut extends StaticSelectionContainerDelegate {
  _WholeWhenCut({required this.paragraph, required this.text});

  /// The line's paragraph, while it is laid out.
  final RenderParagraph? Function() paragraph;

  /// The line's words, whole.
  final String Function() text;

  @override
  SelectedContent? getSelectedContent() {
    final content = super.getSelectedContent();
    final line = paragraph();
    final range = getSelection();
    if (content == null ||
        line == null ||
        !line.hasSize ||
        !line.didExceedMaxLines ||
        range == null) {
      return content;
    }
    // Where the cut falls: the last of the words that show.
    final cut = line
        .getPositionForOffset(Offset(line.size.width, line.size.height / 2))
        .offset;
    final start = math.min(range.startOffset, range.endOffset);
    final end = math.max(range.startOffset, range.endOffset);
    if (end < cut) return content;
    return SelectedContent(plainText: text().substring(start));
  }
}
