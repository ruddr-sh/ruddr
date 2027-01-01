import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// [child], where a long press or a double click selects only the word that
/// stands under it, and three clicks only the paragraph.
///
/// Flutter 3.50 gives a press that no word stands under to the word nearest it
/// (`MultiSelectableSelectionContainerDelegate._handleSelectBoundary`), as
/// far as that may be: Pause all, held, would select a word of the sheet's
/// foot, with its handles and its menu (A379). Each list between here and the
/// words does so with its own, so it's asked here, once, before any of them.
class WordsUnder extends StatefulWidget {
  const WordsUnder({super.key, required this.child});

  final Widget child;

  @override
  State<WordsUnder> createState() => _WordsUnderState();
}

class _WordsUnderState extends State<WordsUnder> {
  /// Whether words that can be selected stand at [global], as they're drawn.
  bool _wordsAt(Offset global) {
    final under = HitTestResult();
    WidgetsBinding.instance.hitTestInView(
      under,
      global,
      View.of(context).viewId,
    );
    return under.path.any(
      (entry) => switch (entry.target) {
        final RenderParagraph words when words.registrar != null => _holds(
          words,
          words.globalToLocal(global),
        ),
        _ => false,
      },
    );
  }

  /// Whether a line of [words] holds [at], as Flutter's own selection asks.
  static bool _holds(RenderParagraph words, Offset at) => words
      .getBoxesForSelection(
        TextSelection(
          baseOffset: 0,
          extentOffset: words.text.toPlainText().length,
        ),
        boxHeightStyle: .max,
      )
      .any((line) => line.toRect().contains(at));

  _Under? _under;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final around = SelectionContainer.maybeOf(context);
    if (around != _under?.around) {
      _under = around == null ? null : _Under(around, _wordsAt);
    }
  }

  @override
  Widget build(BuildContext context) => switch (_under) {
    final under? => SelectionRegistrarScope(
      registrar: under,
      child: widget.child,
    ),
    null => widget.child,
  };
}

/// Registers what it's given with the selection [around] it, as it comes, but
/// for a press that no word stands under ([_Heard]).
///
/// No `SelectionContainer` of its own: with one more between the selection
/// and what it holds, a click with Shift no longer went on from the click
/// before it.
class _Under implements SelectionRegistrar {
  _Under(this.around, this._wordsAt);

  final SelectionRegistrar around;
  final bool Function(Offset global) _wordsAt;
  final _heard = <Selectable, _Heard>{};

  @override
  void add(Selectable selectable) =>
      around.add(_heard[selectable] = _Heard(selectable, _wordsAt));

  @override
  void remove(Selectable selectable) {
    if (_heard.remove(selectable) case final heard?) around.remove(heard);
  }
}

/// [_of] as it is, which hears of a word's or a paragraph's press only where
/// words stand under it.
class _Heard implements Selectable {
  _Heard(this._of, this._wordsAt);

  final Selectable _of;
  final bool Function(Offset global) _wordsAt;

  @override
  SelectionResult dispatchSelectionEvent(SelectionEvent event) {
    final at = switch (event) {
      SelectWordSelectionEvent(:final globalPosition) => globalPosition,
      SelectParagraphSelectionEvent(:final globalPosition, absorb: false) =>
        globalPosition,
      _ => null,
    };
    return at == null || _wordsAt(at)
        ? _of.dispatchSelectionEvent(event)
        : SelectionResult.end;
  }

  @override
  SelectionGeometry get value => _of.value;

  @override
  void addListener(VoidCallback listener) => _of.addListener(listener);

  @override
  void removeListener(VoidCallback listener) => _of.removeListener(listener);

  @override
  Matrix4 getTransformTo(RenderObject? ancestor) =>
      _of.getTransformTo(ancestor);

  @override
  Size get size => _of.size;

  @override
  List<Rect> get boundingBoxes => _of.boundingBoxes;

  @override
  void pushHandleLayers(LayerLink? startHandle, LayerLink? endHandle) =>
      _of.pushHandleLayers(startHandle, endHandle);

  @override
  SelectedContent? getSelectedContent() => _of.getSelectedContent();

  @override
  SelectedContentRange? getSelection() => _of.getSelection();

  @override
  int get contentLength => _of.contentLength;

  @override
  void dispose() => _of.dispose();
}
