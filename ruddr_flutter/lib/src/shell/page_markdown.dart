import 'dart:async';
import 'dart:ui' show BoxWidthStyle;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../model/code_grammar.dart';
import '../model/markdown_edits.dart';
import '../model/review.dart';
import '../theme/motion.dart';
import '../theme/palette.dart';
import '../widgets/wheel_glide.dart';
import 'code_cursor.dart';
import 'code_layout.dart';
import 'code_peek.dart';
import 'code_wrap.dart';
import 'files_view.dart' show fileRowsOf;
import 'review_code.dart';
import 'window_keys.dart' show Keys;

// A Markdown page's whole Markdown, to edit as text (docs.md, *Read, Edit,
// Markdown*; design page 73's #doc-c; A268).

/// A Markdown page's whole Markdown, to edit as text (docs.md, *Read, Edit,
/// Markdown*; design page 73's `#doc-c`): the code view's lines and
/// colours, Files' and a review's ([ReviewCode]), its file's grammar
/// coloring it ([CodeGrammar], `shiki_flutter`'s Markdown), over a text
/// field that takes what you type, its cursor the code's. Each line your
/// changes made, [MarkdownEdits.changedLines], is marked at its start, as
/// the change in front of you is in a review ([CodeLine.edited]). What you
/// type goes to [onTyped], whole; Ctrl+S to [onSave]. While [saving], a
/// save on its way, it takes no typing, so that the save's answer is of
/// the text you see.
class PageMarkdown extends ConsumerStatefulWidget {
  const PageMarkdown({
    super.key,
    required this.path,
    required this.edits,
    required this.onTyped,
    required this.onSave,
    this.saving = false,
  });

  final bool saving;

  /// The page's file, by its path, whose grammar colours it.
  final String path;

  /// The text you edit, and what your changes made of it.
  final MarkdownEdits edits;

  final ValueChanged<String> onTyped;
  final VoidCallback onSave;

  @override
  ConsumerState<PageMarkdown> createState() => _PageMarkdownState();
}

class _PageMarkdownState extends ConsumerState<PageMarkdown>
    with TickerProviderStateMixin {
  /// The text field under the code, which takes the keys: its text the
  /// whole Markdown, its selection the code's cursor's.
  late final _field = TextEditingController(text: widget.edits.text);
  final _focus = FocusNode(debugLabel: 'The whole Markdown');

  /// The field's tap region and the code's, one: a press or a drag in the
  /// code is in the field, which keeps the keys, so Ctrl+C copies what the
  /// drag selected; a press anywhere else lets it go, as a field's does
  /// (L424).
  final _region = Object();

  final _layout = CodeLayout();
  final _scroll = WheelGlideController();
  final _cursor = CodeCursor();
  late final _popups = CodePopups<Object?>(this);
  late final _byRow = _ByRowAction(_cursor, _layout);

  /// The text the rows were last laid out from, and what its grammar read
  /// of it.
  String? _laid;
  Set<int>? _laidEdited;
  CodeTokens _tokens = const {};
  String? _colouredFrom;

  /// Whether the cursor moves as the field's selection did, not from a
  /// click in the code.
  var _following = false;

  @override
  void initState() {
    super.initState();
    _field.addListener(_fieldMoved);
    _cursor.addListener(_cursorMoved);
    _layOut();
  }

  @override
  void didUpdateWidget(PageMarkdown oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Your changes dropped, or the version you edit another: the field
    // holds the text as it is now.
    if (widget.edits.text != _field.text &&
        widget.edits.text != _laid &&
        (widget.edits.changes.isEmpty ||
            widget.edits.version != oldWidget.edits.version)) {
      _field.value = TextEditingValue(
        text: widget.edits.text,
        selection: const TextSelection.collapsed(offset: 0),
      );
    }
    _layOut();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _popups.pace(Motion.of(context));
  }

  @override
  void dispose() {
    _field.removeListener(_fieldMoved);
    _cursor.removeListener(_cursorMoved);
    _field.dispose();
    _focus.dispose();
    _layout.dispose();
    _scroll.dispose();
    _cursor.dispose();
    _popups.dispose();
    super.dispose();
  }

  /// Lays the code's rows out as the field's text stands, each line your
  /// changes made marked, once either changed; and reads its colours.
  void _layOut() {
    final text = _field.text;
    final edited = widget.edits.text == text
        ? widget.edits.changedLines
        : (_laidEdited ?? const <int>{});
    if (text == _laid && _sameSet(edited, _laidEdited)) return;
    _laid = text;
    _laidEdited = edited;
    _layout.lay(fileRowsOf(widget.path, text.split('\n'), edited: edited));
    unawaited(_colour(text));
  }

  static bool _sameSet(Set<int> a, Set<int>? b) =>
      b != null && a.length == b.length && a.containsAll(b);

  Future<void> _colour(String text) async {
    if (text == _colouredFrom) return;
    final grammar = grammarOf(widget.path);
    // What you type takes its colours in the next frame.
    final FutureOr<CodeTokens> read =
        CodeGrammar.shared.readNow(text, grammar) ??
        CodeGrammar.shared.readSoon(text, grammar);
    final tokens = await read;
    if (!mounted || _field.text != text) return;
    setState(() {
      _colouredFrom = text;
      _tokens = tokens;
    });
  }

  /// The field's text or selection moved, as you typed or moved the caret:
  /// what you typed goes on, and the code's cursor follows the selection.
  void _fieldMoved() {
    final value = _field.value;
    if (value.text != _laid) {
      widget.onTyped(value.text);
      setState(_layOut);
    }
    // The selection set from the cursor, which stands there already.
    if (_following) return;
    final selection = value.selection;
    if (!selection.isValid) return;
    final base = _caretAt(selection.baseOffset);
    final extent = _caretAt(selection.extentOffset);
    if (base == null || extent == null) return;
    _following = true;
    try {
      _cursor.put(base, reveal: selection.isCollapsed);
      if (!selection.isCollapsed) {
        _cursor.put(extent, extend: true, reveal: true);
      }
    } finally {
      _following = false;
    }
  }

  /// The code's cursor moved by a click or a drag in the code: the field's
  /// selection follows it.
  void _cursorMoved() {
    if (_following) return;
    final at = _cursor.at;
    if (at == null) return;
    final extent = _offsetOf(at);
    final base = switch (_cursor.anchor) {
      final anchor? => _offsetOf(anchor),
      null => extent,
    };
    if (extent == null || base == null) return;
    final selection = TextSelection(baseOffset: base, extentOffset: extent);
    if (selection == _field.selection) return;
    _following = true;
    try {
      _field.selection = selection;
    } finally {
      _following = false;
    }
  }

  /// Where [offset] of the field's text stands in the code: its line's row
  /// and the place in its text.
  CodeCaret? _caretAt(int offset) {
    final text = _field.text;
    if (offset < 0 || offset > text.length) return null;
    final before = text.substring(0, offset);
    final line = '\n'.allMatches(before).length;
    final start = before.lastIndexOf('\n') + 1;
    final rows = _layout.rows;
    if (line >= rows.length) return null;
    return (row: rows[line].id, offset: offset - start);
  }

  /// Where [caret] stands in the field's text.
  int? _offsetOf(CodeCaret caret) {
    final index = _layout.indexOf(caret.row);
    if (index == null) return null;
    final lines = _field.text.split('\n');
    if (index >= lines.length) return null;
    var offset = 0;
    for (var at = 0; at < index; at++) {
      offset += lines[at].length + 1;
    }
    return offset + caret.offset.clamp(0, lines[index].length);
  }

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final grammar = {widget.path: ReviewFileCode(head: _tokens)};
    return Shortcuts(
      shortcuts: {Keys.save: const _SaveIntent()},
      child: Actions(
        actions: {
          _SaveIntent: CallbackAction<_SaveIntent>(
            onInvoke: (_) {
              widget.onSave();
              return null;
            },
          ),
        },
        child: TextFieldTapRegion(
          groupId: _region,
          child: ColoredBox(
            color: palette.page,
            child: Stack(
              fit: StackFit.expand,
              children: [
                // The field under the code, which takes the keys and draws
                // nothing of its own.
                Positioned(
                  left: 0,
                  top: 0,
                  width: 1,
                  height: 1,
                  child: ExcludeSemantics(
                    child: ClipRect(
                      child: OverflowBox(
                        alignment: Alignment.topLeft,
                        maxWidth: double.infinity,
                        maxHeight: double.infinity,
                        child: SizedBox(
                          width: 100000,
                          child: Opacity(
                            opacity: 0,
                            // ↑ and ↓ move by the rows the code draws, a
                            // wrapped line's each a row, as the code's cursor
                            // moves (L390); Shift with them selects.
                            child: Actions(
                              actions: {
                                // Under the intent ↑ and ↓ send, which the
                                // field looks its override up by (Flutter
                                // 3.47's #180883; A379): the page keys send
                                // one of their own, which the field moves by
                                // its lines.
                                ExtendSelectionVerticallyToAdjacentLineIntent:
                                    _byRow,
                              },
                              child: EditableText(
                                controller: _field,
                                focusNode: _focus,
                                groupId: _region,
                                // Unseen, its selection drawn by the code view's
                                // cursor, but tight as every field's (L367).
                                selectionWidthStyle: BoxWidthStyle.tight,
                                style: codeLineStyle(palette),
                                cursorColor: palette.ink,
                                backgroundCursorColor: palette.ink3,
                                maxLines: null,
                                readOnly: widget.saving,
                                autofocus: true,
                                keyboardType: TextInputType.multiline,
                                textInputAction: TextInputAction.newline,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                ReviewCode(
                  layout: _layout,
                  // The page's own ground, as its Markdown stands on.
                  ground: palette.page,
                  wraps: ref.watch(codeWrapsProvider),
                  popups: _popups,
                  language: CodeLanguage(grammar: grammar),
                  scroll: _scroll,
                  marked: const {},
                  cursor: _cursor,
                  focus: _focus,
                  onCursor: _focus.requestFocus,
                  onMark: (_, _) {},
                  onStand: (_) {},
                  onOpen: (_) {},
                  onLine: (_) => _focus.requestFocus(),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// ↑ or ↓ in the field, Shift with them or not: the code's cursor moves a
/// row drawn ([CodeCursor.byRow]), and the field's selection follows it.
/// While the cursor stands nowhere yet, ↑ or ↓ moves by the field's lines,
/// as the field's own move does.
class _ByRowAction extends ContextAction<DirectionalCaretMovementIntent> {
  _ByRowAction(this.cursor, this.layout);

  final CodeCursor cursor;
  final CodeLayout layout;

  @override
  Object? invoke(
    DirectionalCaretMovementIntent intent, [
    BuildContext? context,
  ]) {
    if (cursor.at == null) return callingAction?.invoke(intent);
    cursor.byRow(
      intent.forward ? 1 : -1,
      layout,
      extend: !intent.collapseSelection,
    );
    return null;
  }
}

class _SaveIntent extends Intent {
  const _SaveIntent();
}
