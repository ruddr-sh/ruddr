import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// [child], a chip among words that stands for [words] of them, which it
/// shows another way, as a file's name for its path (A529): a selection that
/// takes any of it copies [words], whole, and counts them, not what it
/// shows, and a mark on them marks it (`MarkedWords`).
class AsWritten extends StatefulWidget {
  const AsWritten({super.key, required this.words, required this.child});

  final String words;
  final Widget child;

  @override
  State<AsWritten> createState() => _AsWrittenState();
}

class _AsWrittenState extends State<AsWritten> {
  late final _whole = _WholeWords(() => widget.words);

  @override
  void dispose() {
    _whole.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _WordsBox(
    words: widget.words,
    child: SelectionContainer(delegate: _whole, child: widget.child),
  );
}

/// What an [AsWritten] holds of a selection: all its words, or none.
class _WholeWords extends StaticSelectionContainerDelegate {
  _WholeWords(this._words);

  final String Function() _words;

  @override
  int get contentLength => _words().length;

  /// The paragraph it stands in takes it whole, as three clicks on the words
  /// beside it do ([SelectParagraphSelectionEvent.absorb]): each paragraph in
  /// it then, wherever the pointer is, as a [Text]'s own does.
  @override
  SelectionResult handleSelectParagraph(SelectParagraphSelectionEvent event) {
    if (!event.absorb) return super.handleSelectParagraph(event);
    for (final selectable in selectables) {
      dispatchSelectionEventToChild(selectable, event);
    }
    currentSelectionStartIndex = 0;
    currentSelectionEndIndex = selectables.length - 1;
    didReceiveSelectionBoundaryEvents();
    return SelectionResult.next;
  }

  @override
  SelectedContentRange? getSelection() {
    final shown = super.getSelection();
    if (shown == null) return null;
    final (:startOffset, :endOffset) = (
      startOffset: shown.startOffset,
      endOffset: shown.endOffset,
    );
    final whole = contentLength;
    // An edge beside it, which takes none of it.
    if (startOffset == endOffset) {
      final at = startOffset == 0 ? 0 : whole;
      return SelectedContentRange(startOffset: at, endOffset: at);
    }
    final forward = startOffset < endOffset;
    return SelectedContentRange(
      startOffset: forward ? 0 : whole,
      endOffset: forward ? whole : 0,
    );
  }

  @override
  SelectedContent? getSelectedContent() => switch (super.getSelectedContent()) {
    final shown? when shown.plainText.isNotEmpty => SelectedContent(
      plainText: _words(),
    ),
    final shown => shown,
  };
}

class _WordsBox extends SingleChildRenderObjectWidget {
  const _WordsBox({required this.words, required super.child});

  final String words;

  @override
  RenderAsWritten createRenderObject(BuildContext context) =>
      RenderAsWritten(words);

  @override
  void updateRenderObject(BuildContext context, RenderAsWritten renderObject) =>
      renderObject.words = words;
}

/// The box of an [AsWritten], which tells the words it stands for.
class RenderAsWritten extends RenderProxyBox {
  RenderAsWritten(this.words);

  String words;
}
