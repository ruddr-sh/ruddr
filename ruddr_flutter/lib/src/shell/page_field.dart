import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart'
    show ValueListenable, defaultTargetPlatform;
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart' show AdaptiveTextSelectionToolbar;
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:ruddr_client/markdown_file.dart' show MarkdownCode;

import '../model/page_change.dart' show PagePart;
import '../model/page_edits.dart' show PageDid, TypedCaret, languageAt;
import '../model/page_text.dart' show PagePlace, TypedRow;
import '../model/page_typing.dart';
import '../theme/palette.dart';
import '../widgets/glide_list.dart';
import '../widgets/primary_key.dart';
import '../widgets/scrolled_selection.dart' show ScrolledSelection;
import '../widgets/shown_fade.dart';
import '../widgets/wheel_glide.dart';
import 'code_language.dart';
import 'page_blocks.dart';
import 'page_letters.dart';
import 'page_row.dart';

// The Markdown page you type in (docs.md, *You type into the page*; A757): the
// rows of the page you read, drawn by the same piece ([PageBody]), with a caret
// among their letters ([PageLook.lettersOf]). What a key does is [PageTyping]'s;
// here are the keyboard, the pointer, the clipboard, and what's drawn over the
// rows.
//
// No text field stands behind it: one that held the whole file would lay all of
// it out at each letter. The system's keyboard is told the words the caret is in,
// as they're shown, and what it changes there is typed.

/// [typing]'s page as you type in it, its rows set by [look], in [scroll].
class PageField extends StatefulWidget {
  PageField({
    super.key,
    required this.typing,
    required this.look,
    required this.scroll,
    required this.focus,
    this.autofocus = false,
    this.padding = EdgeInsets.zero,
    this.onDid,
  }) : assert(look.zoom == 1, 'Its rows stand at their real size.');

  final PageTyping typing;

  /// How its rows are set, at their real size: the page's own list zooms it.
  final PageLook look;
  final ScrollController scroll;
  final FocusNode focus;
  final bool autofocus;
  final EdgeInsets padding;

  /// Told what a key or a click did, where that's more than its letters.
  final ValueChanged<PageDid>? onDid;

  /// What names its caret as it's drawn.
  static const caret = ValueKey('caret');

  @override
  State<PageField> createState() => _PageFieldState();
}

class _PageFieldState extends State<PageField> with TextInputClient {
  PageTyping get _typing => widget.typing;
  PageLook get _look => widget.look;

  @override
  void initState() {
    super.initState();
    _listed = _typing.rows;
    _beginSteps();
    _typing.addListener(_changed);
    widget.focus.addListener(_focused);
    widget.scroll.addListener(_place);
  }

  @override
  void didUpdateWidget(PageField old) {
    super.didUpdateWidget(old);
    if (widget.focus != old.focus) {
      old.focus.removeListener(_focused);
      widget.focus.addListener(_focused);
    }
    if (widget.scroll != old.scroll) {
      old.scroll.removeListener(_place);
      widget.scroll.addListener(_place);
    }
    if (widget.look != old.look) _forget();
    if (widget.typing != old.typing) {
      old.typing.removeListener(_changed);
      _typing.addListener(_changed);
      _forget();
      _listed = _typing.rows;
      _goal = null;
      _composing = TextRange.empty;
      _steps.dispose();
      _beginSteps();
      _tell();
    }
  }

  @override
  void dispose() {
    _typing.removeListener(_changed);
    widget.focus.removeListener(_focused);
    widget.scroll.removeListener(_place);
    _input?.close();
    _blink?.cancel();
    _scroller?.stopAutoScroll();
    if (_menu.isShown) _menu.remove();
    _isLit.dispose();
    _steps.dispose();
    _forget();
    super.dispose();
  }

  // The rows, and where their letters stand.

  /// How wide the pane stands, and the rows as the list last had them.
  double _across = 0;
  late List<TypedRow> _listed;

  /// Each row as it's drawn, by its name; and those on the screen.
  final _drawn = <Object, _Row>{};
  final _built = <Object, BuildContext>{};
  final _where = GlideRows();

  /// Where each name's row stands among them.
  Map<Object, int> get _places {
    if (identical(_placesFor, _typing.rows)) return _placesNow;
    _placesFor = _typing.rows;
    return _placesNow = {
      for (final (at, name) in _typing.names.indexed) name: at,
    };
  }

  List<TypedRow>? _placesFor;
  var _placesNow = const <Object, int>{};

  TypedCaret get _caret {
    if (identical(_caretFor, _typing.value)) return _caretNow;
    _caretFor = _typing.value;
    return _caretNow = _typing.caret;
  }

  PageTyped? _caretFor;
  late TypedCaret _caretNow;

  LetterPlace get _spot => (letter: _caret.letter, ends: _typing.value.ends);

  /// Where the letters of the rows asked last stand.
  final _letters = <(PagePart, List<PagePart>), PageLetters>{};
  static const _kept = 80;

  PageLetters _lettersOf(TypedRow row) {
    final at = (row.part, row.cardParts);
    if (_letters.remove(at) case final kept?) return _letters[at] = kept;
    while (_letters.length >= _kept) {
      _letters.remove(_letters.keys.first)!.dispose();
    }
    final drawn = _rowOf(row);
    return _letters[at] = _look.lettersOf(
      drawn,
      _across,
      _look.formOf(drawn, diff: true),
    );
  }

  static PageRowRead _rowOf(TypedRow row, [Object id = const Object()]) =>
      PageRowRead(
        row.part,
        id: id,
        cardParts: row.cardParts,
        colours: row.colours,
        held: row.held,
      );

  /// Lets go of what stands by the look or the width it had.
  void _forget() {
    for (final letters in _letters.values) {
      letters.dispose();
    }
    _letters.clear();
    _drawn.clear();
  }

  /// Where the caret stands in its row, and the words it's in.
  LettersLaid get _words => _lettersOf(_caret.row).texts[_caret.each];
  Rect get _caretRect => _words.caretAt(_spot);

  RenderBox? _boxOf(Object name) => switch (_built[name]) {
    final context? when context.mounted => switch (context.findRenderObject()) {
      final RenderBox box when box.hasSize => box,
      _ => null,
    },
    _ => null,
  };

  // What changes.

  /// What the caret keeps to across, as it goes up and down.
  double? _goal;

  /// The page as each change left it, what Ctrl+Z goes back through; and as it was
  /// last, wherever the caret went since a change.
  late ValueNotifier<_Step> _steps;
  late PageTyped _last;

  /// The last of them with no letter being spelled, which a spelling taken back
  /// comes back to.
  late _Step _settled;

  void _beginSteps() =>
      _steps = ValueNotifier(_settled = _Step(_last = _typing.value, at: 0));

  /// Takes a step where the page's text isn't what [was] had, or a letter that was
  /// being spelled is there to stay.
  void _step(PageTyped was, {bool spells = false}) {
    final step = _steps.value;
    final now = _typing.value;
    if (now.text == step.typed.text && spells == step.spells) return;
    if (was.text == step.typed.text) step.left = was;
    if (spells) {
      _steps.value = _Step(now, at: step.at + 1, spells: true);
    } else if (now.text == _settled.typed.text) {
      _steps.value = _settled;
    } else {
      _steps.value = _settled = _Step(now, at: step.at + 1);
    }
  }

  bool get _spells => _composing.isValid && !_composing.isCollapsed;

  void _changed() {
    _goal = null;
    if (!_hears) {
      _composing = TextRange.empty;
      _step(_last);
    }
    _last = _typing.value;
    if (_menu.isShown) _menu.remove();
    _tell();
    _blinks();
    if (!identical(_listed, _typing.rows)) {
      setState(() => _listed = _typing.rows);
    }
  }

  /// Does [edit], says what it did, and brings the caret into sight.
  void _do(PageDid? Function() edit, {bool follows = true}) {
    final rows = _typing.rows;
    final did = edit();
    if (did != null) widget.onDid?.call(did);
    if (!follows) return;
    // With no row to lay out again, in this very frame.
    identical(rows, _typing.rows) ? _bring() : _follow();
  }

  void _moveTo(PagePlace to, {required bool extend, bool ends = false}) =>
      _do(() {
        _typing.moveTo(to, extend: extend, ends: ends);
        return null;
      });

  /// Brings the caret into sight once its row is laid out.
  void _follow() {
    if (_follows) return;
    _follows = true;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      _follows = false;
      if (mounted) _bring();
    }, debugLabel: 'PageField.follow');
    SchedulerBinding.instance.scheduleFrame();
  }

  var _follows = false;

  /// The room kept between the caret and the view's edge.
  static const _inSight = 24.0;

  /// Scrolls the page as little as shows the caret, and says to the keyboard
  /// where it stands.
  void _bring({bool again = true}) {
    if (!widget.scroll.hasClients) return;
    final position = widget.scroll.position;
    final name = _typing.names[_caret.at];
    final row = _boxOf(name);
    final view = _view?.context.findRenderObject();
    if (row == null) {
      // Past what the list builds: to about where it stands, then to it.
      final top = _where.offsetOf(ValueKey(name));
      if (top == null || !again) return;
      position.jumpTo(
        (top - position.viewportDimension / 2).clamp(
          position.minScrollExtent,
          position.maxScrollExtent,
        ),
      );
      SchedulerBinding.instance.addPostFrameCallback((_) {
        if (mounted) _bring(again: false);
      }, debugLabel: 'PageField.bring');
      return;
    }
    if (view is! RenderBox) return;
    final caret = MatrixUtils.transformRect(
      row.getTransformTo(view),
      _caretRect,
    );
    final room = math.min(
      _inSight,
      math.max(0.0, (view.size.height - caret.height) / 2),
    );
    final by = caret.top < room
        ? caret.top - room
        : math.max(0.0, caret.bottom + room - view.size.height);
    if (by != 0) {
      position.jumpTo(
        (position.pixels + by).clamp(
          position.minScrollExtent,
          position.maxScrollExtent,
        ),
      );
    }
    _place();
  }

  ScrollableState? get _view => switch (widget.scroll) {
    ScrollController(hasClients: true, :final position) =>
      switch (position.context) {
        final ScrollableState view => view,
        _ => null,
      },
    _ => null,
  };

  // The caret's blink.

  final _isLit = ValueNotifier(true);
  Timer? _blink;

  /// As a field's of the app's.
  static const _blinkEvery = Duration(milliseconds: 500);

  void _blinks() {
    _blink?.cancel();
    _isLit.value = true;
    if (!widget.focus.hasFocus || EditableText.debugDeterministicCursor) return;
    _blink = Timer.periodic(_blinkEvery, (_) => _isLit.value = !_isLit.value);
  }

  // The system's keyboard.

  TextInputConnection? _input;

  /// What the keyboard has, as it last said or was told; what it's still
  /// spelling of it; and whether it's saying so now.
  var _told = TextEditingValue.empty;
  var _composing = TextRange.empty;
  var _hears = false;

  void _focused() {
    if (widget.focus.hasFocus) {
      _connect();
    } else {
      _input?.close();
      _input = null;
      _composing = TextRange.empty;
    }
    _blinks();
  }

  void _connect() {
    if (_input?.attached ?? false) return;
    _told = currentTextEditingValue;
    _input =
        TextInput.attach(
            this,
            TextInputConfiguration(
              viewId: View.of(context).viewId,
              inputType: TextInputType.multiline,
              inputAction: TextInputAction.newline,
              // What it writes is a file's: as you typed it.
              autocorrect: false,
              enableSuggestions: false,
              smartDashesType: SmartDashesType.disabled,
              smartQuotesType: SmartQuotesType.disabled,
            ),
          )
          ..setEditingState(_told)
          ..show();
    _place();
  }

  void _tell() {
    final now = currentTextEditingValue;
    if (now == _told) return;
    _told = now;
    if (_input case final input? when input.attached) {
      input.setEditingState(now);
    }
  }

  /// Says where the caret stands on the screen, where what helps you write opens.
  void _place() {
    final input = _input;
    if (input == null || !input.attached) return;
    final row = _boxOf(_typing.names[_caret.at]);
    if (row == null || !row.attached) return;
    final words = _words;
    final Rect(:topLeft, :size) = words.rect;
    input
      ..setEditableSizeAndTransform(
        size,
        row.getTransformTo(null)
          ..translateByDouble(topLeft.dx, topLeft.dy, 0, 1),
      )
      ..setCaretRect(_caretRect.shift(-topLeft));
    if (_spells) {
      final spelled = words.boxesOf(_composing.start, _composing.end);
      if (spelled.isNotEmpty) {
        input.setComposingRect(
          spelled.reduce((a, b) => a.expandToInclude(b)).shift(-topLeft),
        );
      }
    }
  }

  /// The words the caret is in, as they're shown, and what of them is selected.
  @override
  TextEditingValue get currentTextEditingValue {
    final field = _caret.field;
    return TextEditingValue(
      text: field.text,
      selection: TextSelection(
        baseOffset: _typing.selects
            ? field.shownAt(_typing.value.base.offset)
            : _caret.letter,
        extentOffset: _caret.letter,
      ),
      composing: _composing,
    );
  }

  @override
  void updateEditingValue(TextEditingValue value) {
    final was = _told;
    final before = _typing.value;
    _told = value;
    _composing = value.composing;
    _hears = true;
    if (value.text != was.text) _type(was, value);
    // Where it has the caret, as among what it's still spelling.
    final TextEditingValue(:text, :selection) = value;
    if (_caret.field.text != text) {
      _composing = TextRange.empty;
    } else if (selection.isValid &&
        selection != currentTextEditingValue.selection) {
      final field = _caret.field;
      _typing.select(
        field.placeAt(selection.baseOffset),
        field.placeAt(selection.extentOffset),
      );
    }
    _hears = false;
    _step(before, spells: _spells);
    _tell();
    _follow();
  }

  /// What the keyboard made of [was]: what's typed at the caret, or in the place
  /// of what's selected; or else in the place of letters of its own choosing, as
  /// one that spells a letter in several goes.
  void _type(TextEditingValue was, TextEditingValue now) {
    final TextSelection(:start, :end) = was.selection;
    final before = was.text.substring(0, start);
    final after = was.text.substring(end);
    if (now.text.length >= before.length + after.length &&
        now.text.startsWith(before) &&
        now.text.endsWith(after) &&
        now.selection.extentOffset == now.text.length - after.length) {
      final put = now.text.substring(start, now.text.length - after.length);
      _do(() => put == '\n' ? _typing.enter() : _typing.type(put));
      return;
    }
    // What's the same after its caret, then before it.
    var foot = 0;
    final most = math.min(
      was.text.length,
      now.selection.isValid
          ? math.max(0, now.text.length - now.selection.extentOffset)
          : now.text.length,
    );
    while (foot < most &&
        was.text[was.text.length - 1 - foot] ==
            now.text[now.text.length - 1 - foot]) {
      foot++;
    }
    var head = 0;
    final least = math.min(was.text.length, now.text.length) - foot;
    while (head < least && was.text[head] == now.text[head]) {
      head++;
    }
    _do(
      () => _typing.retype(
        head,
        was.text.length - foot,
        now.text.substring(head, now.text.length - foot),
      ),
    );
  }

  @override
  AutofillScope? get currentAutofillScope => null;

  @override
  void performAction(TextInputAction action) {}

  @override
  void performPrivateCommand(String action, Map<String, dynamic> data) {}

  @override
  void updateFloatingCursor(RawFloatingCursorPoint point) {}

  @override
  void showAutocorrectionPromptRect(int start, int end) {}

  /// A key as macOS names it, whose editing keys come through its keyboard.
  @override
  void performSelector(String selectorName) {
    final intent = intentForMacOSSelector(selectorName);
    final context = widget.focus.context;
    if (intent != null && context != null) Actions.maybeInvoke(context, intent);
  }

  @override
  void connectionClosed() {
    _input = null;
    widget.focus.unfocus();
  }

  // The keys.

  static final _shortcuts = <ShortcutActivator, Intent>{
    for (final key in [
      LogicalKeyboardKey.enter,
      LogicalKeyboardKey.numpadEnter,
    ]) ...{
      SingleActivator(key): const _EnterIntent(soft: false),
      SingleActivator(key, shift: true): const _EnterIntent(soft: true),
    },
    const SingleActivator(LogicalKeyboardKey.tab): const _TabIntent(
      back: false,
    ),
    const SingleActivator(LogicalKeyboardKey.tab, shift: true):
        const _TabIntent(back: true),
  };

  static Map<ShortcutActivator, Intent> get _marks => {
    primaryKey(LogicalKeyboardKey.keyB): const _MarkIntent(bold: true),
    primaryKey(LogicalKeyboardKey.keyI): const _MarkIntent(bold: false),
  };

  /// A key that's the keyboard's own while it spells a letter.
  Action<T> _key<T extends Intent>(PageDid? Function(T intent) edit) =>
      _FieldAction<T>(
        isOn: () => !_spells,
        onInvoke: (intent) {
          _do(() => edit(intent));
          return null;
        },
      );

  Action<T> _move<T extends DirectionalCaretMovementIntent>(
    ({PagePlace to, bool ends}) Function(T intent) to,
  ) => CallbackAction<T>(
    onInvoke: (intent) {
      final (to: place, :ends) = to(intent);
      _moveTo(place, extend: !intent.collapseSelection, ends: ends);
      return null;
    },
  );

  Action<T> _moveAcross<T extends DirectionalCaretMovementIntent>({
    double Function()? by,
  }) => CallbackAction<T>(
    onInvoke: (intent) {
      _goAcross(
        down: intent.forward,
        extend: !intent.collapseSelection,
        by: by?.call(),
      );
      return null;
    },
  );

  late final _actions = <Type, Action<Intent>>{
    _EnterIntent: _key<_EnterIntent>((it) => _typing.enter(soft: it.soft)),
    _TabIntent: _key<_TabIntent>((it) => _typing.tab(back: it.back)),
    _MarkIntent: _key<_MarkIntent>((it) => _typing.mark(bold: it.bold)),
    // A letter, a space among them, is the keyboard's.
    DoNothingAndStopPropagationTextIntent: DoNothingAction(consumesKey: false),
    DeleteCharacterIntent: _key<DeleteCharacterIntent>(
      (it) => _typing.erase(forward: it.forward),
    ),
    DeleteToNextWordBoundaryIntent: _key<DeleteToNextWordBoundaryIntent>(
      (it) => _typing.eraseTo(_wordBeside(forward: it.forward)),
    ),
    DeleteToLineBreakIntent: _key<DeleteToLineBreakIntent>(
      (it) => _typing.eraseTo(_lineEdge(forward: it.forward).to),
    ),
    ExtendSelectionByCharacterIntent: _move<ExtendSelectionByCharacterIntent>((
      it,
    ) {
      // An arrow lets what's selected go, at the end it points to.
      if (it.collapseSelection && _typing.selects) {
        final (:from, :to) = _typing.selected;
        return (to: it.forward ? to : from, ends: false);
      }
      return (to: _typing.beside(back: !it.forward), ends: false);
    }),
    ExtendSelectionToNextWordBoundaryIntent:
        _move<ExtendSelectionToNextWordBoundaryIntent>(
          (it) => (to: _wordBeside(forward: it.forward), ends: false),
        ),
    ExtendSelectionToNextWordBoundaryOrCaretLocationIntent:
        _move<ExtendSelectionToNextWordBoundaryOrCaretLocationIntent>(
          (it) => (to: _wordBeside(forward: it.forward), ends: false),
        ),
    ExtendSelectionToNextParagraphBoundaryIntent:
        _move<ExtendSelectionToNextParagraphBoundaryIntent>(
          (it) => (to: _wordsEdge(forward: it.forward), ends: false),
        ),
    ExtendSelectionToNextParagraphBoundaryOrCaretLocationIntent:
        _move<ExtendSelectionToNextParagraphBoundaryOrCaretLocationIntent>(
          (it) => (to: _wordsEdge(forward: it.forward), ends: false),
        ),
    ExtendSelectionToLineBreakIntent: _move<ExtendSelectionToLineBreakIntent>(
      (it) => _lineEdge(forward: it.forward),
    ),
    ExpandSelectionToLineBreakIntent: _move<ExpandSelectionToLineBreakIntent>(
      (it) => _lineEdge(forward: it.forward),
    ),
    ExtendSelectionToDocumentBoundaryIntent:
        _move<ExtendSelectionToDocumentBoundaryIntent>(
          (it) => (to: _pageEdge(forward: it.forward), ends: false),
        ),
    ExpandSelectionToDocumentBoundaryIntent:
        _move<ExpandSelectionToDocumentBoundaryIntent>(
          (it) => (to: _pageEdge(forward: it.forward), ends: false),
        ),
    ExtendSelectionVerticallyToAdjacentLineIntent:
        _moveAcross<ExtendSelectionVerticallyToAdjacentLineIntent>(),
    ExtendSelectionVerticallyToAdjacentPageIntent:
        _moveAcross<ExtendSelectionVerticallyToAdjacentPageIntent>(
          by: () => widget.scroll.position.viewportDimension - 2 * _inSight,
        ),
    // macOS's Home, End and Page keys, which move the page alone.
    ScrollToDocumentBoundaryIntent:
        CallbackAction<ScrollToDocumentBoundaryIntent>(
          onInvoke: (intent) {
            final position = widget.scroll.position;
            position.jumpTo(
              intent.forward
                  ? position.maxScrollExtent
                  : position.minScrollExtent,
            );
            return null;
          },
        ),
    ScrollIntent: CallbackAction<ScrollIntent>(
      onInvoke: (intent) {
        final view = _view;
        if (view == null) return null;
        final position = view.position;
        position.jumpTo(
          (position.pixels + ScrollAction.getDirectionalIncrement(view, intent))
              .clamp(position.minScrollExtent, position.maxScrollExtent),
        );
        return null;
      },
    ),
    SelectAllTextIntent: CallbackAction<SelectAllTextIntent>(
      onInvoke: (_) {
        _typing.selectAll();
        return null;
      },
    ),
    CopySelectionTextIntent: CallbackAction<CopySelectionTextIntent>(
      onInvoke: (intent) {
        _copy(cuts: intent.collapseSelection);
        return null;
      },
    ),
    PasteTextIntent: CallbackAction<PasteTextIntent>(onInvoke: (_) => _paste()),
  };

  /// Where the caret goes a word on from its place, or back.
  PagePlace _wordBeside({required bool forward}) {
    final TypedCaret(:field, :letter) = _caret;
    return letter == (forward ? field.length : 0)
        ? _typing.beside(back: !forward)
        : field.placeAt(_words.wordFrom(letter, forward: forward));
  }

  /// The end of the caret's words, or, from there, of the next ones.
  PagePlace _wordsEdge({required bool forward}) {
    PagePlace edgeOf(TypedCaret at) =>
        at.field.placeAt(forward ? at.field.length : 0);
    final caret = _caret;
    return caret.letter != (forward ? caret.field.length : 0)
        ? edgeOf(caret)
        : edgeOf(_typing.caretAt(_typing.beside(back: !forward)));
  }

  ({PagePlace to, bool ends}) _lineEdge({required bool forward}) {
    final words = _words;
    final (:start, :end) = words.lineAt(_spot);
    final letter = forward ? end : start;
    return (
      to: _caret.field.placeAt(letter),
      ends: forward && words.goesOnAt(letter),
    );
  }

  PagePlace _pageEdge({required bool forward}) {
    final rows = _typing.rows.where((row) => row.fields.isNotEmpty);
    if (!forward) return rows.first.fields.first.placeAt(0);
    final last = rows.last.fields.last;
    return last.placeAt(last.length);
  }

  /// The caret a line up or down, or [by] so many pixels.
  void _goAcross({required bool down, required bool extend, double? by}) {
    final TypedCaret(:at, :each) = _caret;
    final rows = _typing.rows;
    final caret = _caretRect;
    final goal = _goal ?? caret.left;
    final step = down ? 1 : -1;
    var to = at;
    var y = by == null
        ? (down ? caret.bottom + _past : caret.top - _past)
        : caret.center.dy + step * by;
    LettersLaid? words;
    if (by == null) {
      final own = _words;
      if (y >= own.rect.top && y < own.rect.bottom) {
        words = own;
      } else {
        to += step;
      }
    } else {
      while (to >= 0 && to < rows.length) {
        final tall = _tallOf(rows[to]);
        if (y < 0) {
          if (--to >= 0) y += _tallOf(rows[to]);
        } else if (y >= tall) {
          y -= tall;
          to++;
        } else {
          break;
        }
      }
    }
    // Past what has no words, as a picture.
    while (to >= 0 && to < rows.length && rows[to].fields.isEmpty) {
      to += step;
    }
    if (to < 0 || to >= rows.length) {
      _moveTo(_pageEdge(forward: down), extend: extend);
      _goal = goal;
      return;
    }
    final letters = _lettersOf(rows[to]);
    if (words == null) {
      words = letters.textAt(goal)!;
      if (by == null) {
        y = down ? words.rect.top + _past : words.rect.bottom - _past;
      }
    }
    final (:letter, :ends) = words.placeAt(Offset(goal, y));
    _moveTo(
      rows[to].fields[letters.texts.indexOf(words)].placeAt(letter),
      extend: extend,
      ends: ends,
    );
    _goal = goal;
  }

  /// How far into a line a place on it is asked for.
  static const _past = 2.0;

  /// How tall [row] stands, in its own pixels.
  double _tallOf(TypedRow row) {
    final drawn = _rowOf(row);
    return _look.stoodOf(drawn, _across, _look.formOf(drawn, diff: true)).tall;
  }

  // The clipboard.

  void _copy({required bool cuts}) {
    final copied = _typing.copied;
    if (copied == null) return;
    unawaited(Clipboard.setData(ClipboardData(text: copied)));
    if (cuts) _do(() => _typing.type(''));
  }

  Future<void> _paste() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text?.replaceAll('\r\n', '\n');
    if (!mounted || text == null || text.isEmpty) return;
    _do(() => _typing.type(text));
  }

  // The pointer.

  /// What a drag takes: letters, words or whole paragraphs, by its clicks; and
  /// what the first of them took. None where the click was a box's.
  var _clicks = 1;
  ({PagePlace from, PagePlace to})? _taken;
  var _dragged = Offset.zero;
  EdgeDraggingAutoScroller? _scroller;

  /// The words on the screen nearest to [global], and [global] in their row.
  ({TypedRow row, int each, LettersLaid words, Offset at})? _wordsAt(
    Offset global,
  ) {
    TypedRow? nearest;
    var at = Offset.zero;
    var least = double.infinity;
    for (final name in _built.keys) {
      final place = _places[name];
      final box = _boxOf(name);
      if (place == null || box == null) continue;
      final row = _typing.rows[place];
      if (row.fields.isEmpty) continue;
      final point = box.globalToLocal(global);
      final away = math.max(-point.dy, point.dy - box.size.height + 1);
      if (away >= least) continue;
      (nearest, at, least) = (row, point, away);
      if (away <= 0) break;
    }
    if (nearest == null) return null;
    final letters = _lettersOf(nearest);
    final words = letters.textAt(at.dx);
    if (words == null) return null;
    return (
      row: nearest,
      each: letters.texts.indexOf(words),
      words: words,
      at: at,
    );
  }

  /// What a click at [global] takes, by how many there were: a place between two
  /// letters, a word or a whole paragraph, or a cell.
  ({PagePlace from, PagePlace to, bool ends})? _takenAt(
    Offset global,
    int clicks,
  ) {
    final hit = _wordsAt(global);
    if (hit == null) return null;
    final (:row, :each, :words, :at) = hit;
    final field = row.fields[each];
    if (clicks == 1 || field.length == 0) {
      final (:letter, :ends) = words.placeAt(at);
      final place = field.placeAt(letter);
      return (from: place, to: place, ends: ends);
    }
    final (first, end) = switch (clicks) {
      2 => switch (words.wordAt(words.letterUnder(at))) {
        TextRange(:final start, :final end) => (start, end),
      },
      _ => (0, field.length),
    };
    return (
      from: first < field.length
          ? PagePlace.written(field.fromOf(first))
          : field.placeAt(first),
      to: field.placeAt(end),
      ends: false,
    );
  }

  /// The row whose task's box is at [global]; none for anywhere else.
  TypedRow? _tickedAt(Offset global) {
    for (final name in _built.keys) {
      final place = _places[name];
      final box = _boxOf(name);
      if (place == null || box == null) continue;
      final row = _typing.rows[place];
      final drawn = _rowOf(row);
      final at = _look.boxOf(drawn, _across, _look.formOf(drawn, diff: true));
      if (at != null && at.contains(box.globalToLocal(global))) return row;
    }
    return null;
  }

  /// Whether the press under way is on a code block's language, which is no place
  /// in the page.
  var _isOnLanguage = false;

  void _down(TapDragDownDetails details) {
    ContextMenuController.removeAny();
    _goal = null;
    _clicks = 1;
    _taken = null;
    if (_isOnLanguage) return;
    if (_tickedAt(details.globalPosition) case final row?) {
      widget.focus.requestFocus();
      _do(() => _typing.tick(row), follows: false);
      return;
    }
    final at = _takenAt(details.globalPosition, 1);
    if (at == null) return;
    final isExtended =
        HardwareKeyboard.instance.isShiftPressed && widget.focus.hasFocus;
    widget.focus.requestFocus();
    _typing.moveTo(at.from, extend: isExtended, ends: at.ends);
    final base = _typing.value.base;
    _taken = (from: base, to: base);
  }

  /// A second click on what the first one was on, or a third.
  void _downAgain(TapDragDownDetails details, int clicks) {
    if (_taken == null) return;
    final at = _takenAt(details.globalPosition, clicks);
    if (at == null) return;
    _clicks = clicks;
    _taken = (from: at.from, to: at.to);
    _typing.select(at.from, at.to);
  }

  void _dragTo(Offset global) {
    if (_taken == null) return;
    _dragged = global;
    _reach();
    final view = _view;
    if (view == null) return;
    (_scroller ??= EdgeDraggingAutoScroller(
      view,
      velocityScalar: ScrolledSelection.velocity,
      onScrollViewScrolled: _reach,
    )).startAutoScrollIfNecessary(global & Size.zero);
  }

  /// Selects from what the drag began on to what's under it now.
  void _reach() {
    final taken = _taken;
    final at = _takenAt(_dragged, _clicks);
    if (taken == null || at == null) return;
    final back = at.from.compareTo(taken.from) < 0;
    final (base, extent) = back ? (taken.to, at.from) : (taken.from, at.to);
    final PageTyped(base: wasBase, extent: wasExtent) = _typing.value;
    if (base == wasBase && extent == wasExtent) return;
    _typing.select(base, extent, ends: at.ends);
  }

  void _up() {
    _scroller?.stopAutoScroll();
    _scroller = null;
    _place();
  }

  // The menu.

  final _menu = ContextMenuController();

  void _secondDown(TapDownDetails details) {
    widget.focus.requestFocus();
    final global = details.globalPosition;
    // macOS takes the word under it, the others the place.
    final at = _takenAt(
      global,
      defaultTargetPlatform == TargetPlatform.macOS ? 2 : 1,
    );
    if (at != null) {
      final (:from, :to) = _typing.selected;
      final isIn =
          _typing.selects &&
          at.from.compareTo(from) >= 0 &&
          at.to.compareTo(to) <= 0;
      if (!isIn) _typing.select(at.from, at.to, ends: at.ends);
    }
    unawaited(_open(global));
  }

  /// The menu a field of the app's opens, with what it offers there.
  Future<void> _open(Offset global) async {
    final pastes = await Clipboard.hasStrings();
    if (!mounted) return;
    void act(VoidCallback does) {
      _menu.remove();
      widget.focus.requestFocus();
      does();
    }

    _menu.show(
      context: context,
      contextMenuBuilder: (context) => AdaptiveTextSelectionToolbar.buttonItems(
        anchors: TextSelectionToolbarAnchors(primaryAnchor: global),
        buttonItems: [
          if (_typing.selects) ...[
            ContextMenuButtonItem(
              type: ContextMenuButtonType.cut,
              onPressed: () => act(() => _copy(cuts: true)),
            ),
            ContextMenuButtonItem(
              type: ContextMenuButtonType.copy,
              onPressed: () => act(() => _copy(cuts: false)),
            ),
          ],
          if (pastes)
            ContextMenuButtonItem(
              type: ContextMenuButtonType.paste,
              onPressed: () => act(() => unawaited(_paste())),
            ),
          ContextMenuButtonItem(
            type: ContextMenuButtonType.selectAll,
            onPressed: () => act(_typing.selectAll),
          ),
        ],
      ),
    );
  }

  // What's drawn.

  /// What of the row [name] is selected, from where its first words start; none
  /// where nothing is.
  ({int from, int to})? _selectedIn(Object name) {
    if (!_typing.selects) return null;
    final row = switch (_places[name]) {
      final at? => _typing.rows[at],
      null => null,
    };
    if (row == null || row.fields.isEmpty) return null;
    final start = row.fields.first.fileAt(0);
    final last = row.fields.last;
    final end = last.fileAt(last.length);
    final (from: PagePlace(offset: from), to: PagePlace(offset: to)) =
        _typing.selected;
    if (to <= start || from > end) return null;
    return (
      from: math.max(from, start) - start,
      to: math.min(to, end + 1) - start,
    );
  }

  /// The boxes of what's selected of the row [name], [taken] of it.
  List<Rect> _boxesIn(Object name, ({int from, int to})? taken) {
    final at = _places[name];
    if (taken == null || at == null) return const [];
    final row = _typing.rows[at];
    final start = row.fields.first.fileAt(0);
    final (from, to) = (taken.from + start, taken.to + start);
    final letters = _lettersOf(row).texts;
    return [
      for (final (each, field) in row.fields.indexed)
        if (each < letters.length)
          if (field.length == 0) ...[
            // Words with nothing in them, as a blank line's: a little of it.
            if (from <= field.start && field.start < to)
              letters[each].rect.topLeft & Size(6, letters[each].height),
          ] else if (to > field.fromOf(0) &&
              from < field.toOf(field.length - 1))
            ...letters[each].boxesOf(field.shownAt(from), field.shownAt(to)),
    ];
  }

  /// Where the caret stands in the row [name]; none while it's elsewhere, as in the
  /// box that finds a language, or while something is selected.
  Rect? _caretIn(Object name) =>
      widget.focus.hasPrimaryFocus &&
          !_typing.selects &&
          _places[name] == _caret.at &&
          _caret.each < _lettersOf(_caret.row).texts.length
      ? _caretRect
      : null;

  /// The code block that begins with the row [name], where its fence can say its
  /// language: that one, and whether the caret is in it; none for any other row.
  ({String? language, bool isIn})? _codeFrom(Object name) {
    final at = _places[name];
    if (at == null) return null;
    final row = _typing.rows[at];
    if (row.part.joins) return null;
    if (row.card case final MarkdownCode code) {
      if (languageAt(_typing.page, row) == null) return null;
      return (
        language: code.language?.split(RegExp(r'\s')).first,
        isIn: widget.focus.hasFocus && identical(_caret.row.card, code),
      );
    }
    return null;
  }

  PageLetters? _lettersAt(Object name) => switch (_places[name]) {
    final at? => _lettersOf(_typing.rows[at]),
    null => null,
  };

  void _colourAs(Object name, String language) {
    if (_places[name] case final at?) {
      _typing.colourAs(_typing.rows[at], language);
    }
  }

  /// Where the lines under what the keyboard is still spelling in the row [name]
  /// stand.
  List<Rect> _spelledIn(Object name) => _spells && _places[name] == _caret.at
      ? _words.boxesOf(_composing.start, _composing.end)
      : const [];

  /// The same widget for as long as the row is drawn as it was, whatever else of
  /// its code block or its table changed.
  _Row _row(Object name, TypedRow row) {
    final drawn = _rowOf(row, name);
    final kept = _drawn[name];
    return kept != null && _look.isDrawnAs(drawn, kept.row)
        ? kept
        : _Row(
            key: ValueKey(name),
            field: this,
            row: drawn,
            look: _look,
            across: _across,
          );
  }

  @override
  Widget build(BuildContext context) => UndoHistory<_Step>(
    value: _steps,
    focusNode: widget.focus,
    // A letter being spelled is none of it.
    shouldChangeUndoStack: (was, now) =>
        !now.spells && was?.typed.text != now.typed.text,
    onTriggered: (step) {
      final isBack = step.at < _steps.value.at;
      _steps.value = _settled = step;
      _typing.value = isBack ? step.left : step.typed;
      _follow();
    },
    child: Shortcuts(
      shortcuts: {..._shortcuts, ..._marks},
      debugLabel: 'PageField',
      child: Actions(
        actions: _actions,
        child: Focus(
          focusNode: widget.focus,
          autofocus: widget.autofocus,
          debugLabel: 'PageField',
          child: MouseRegion(
            cursor: SystemMouseCursors.text,
            child: TextSelectionGestureDetector(
              behavior: HitTestBehavior.translucent,
              onTapDown: _down,
              onDoubleTapDown: (details) => _downAgain(details, 2),
              onTripleTapDown: (details) => _downAgain(details, 3),
              onDragSelectionStart: (details) =>
                  _dragTo(details.globalPosition),
              onDragSelectionUpdate: (details) =>
                  _dragTo(details.globalPosition),
              onDragSelectionEnd: (_) => _up(),
              onSecondaryTapDown: _secondDown,
              child: LayoutBuilder(
                builder: (context, room) {
                  final across = room.maxWidth - widget.padding.horizontal;
                  if (across != _across) {
                    _forget();
                    _across = across;
                  }
                  final names = _typing.names;
                  final rows = [
                    for (final (at, row) in _listed.indexed)
                      _row(names[at], row),
                  ];
                  _drawn
                    ..clear()
                    ..addAll({
                      for (final (at, name) in names.indexed) name: rows[at],
                    });
                  return GlideScrollView.slivers(
                    controller: widget.scroll,
                    padding: widget.padding,
                    scrollbar: true,
                    slivers: [
                      GlideList(
                        rows: _where,
                        // What you type comes at once: a page glides only as
                        // you read it.
                        glides: false,
                        oneStop: false,
                        holdsSight: true,
                        extentOf: (key) => switch (key) {
                          ValueKey(:final Object value) =>
                            switch (_drawn[value]) {
                              final drawn? => _look.heightOf(
                                drawn.row,
                                _across,
                              ),
                              null => null,
                            },
                          _ => null,
                        },
                        children: rows,
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

/// The page as a change left it, the [at]th, and whether a letter was still being
/// spelled; and as the next change found it, the caret where that was made, which is
/// what Ctrl+Z goes back to.
class _Step {
  _Step(this.typed, {required this.at, this.spells = false}) : left = typed;

  final PageTyped typed;
  final int at;
  final bool spells;
  PageTyped left;
}

class _EnterIntent extends Intent {
  const _EnterIntent({required this.soft});

  final bool soft;
}

class _TabIntent extends Intent {
  const _TabIntent({required this.back});

  final bool back;
}

class _MarkIntent extends Intent {
  const _MarkIntent({required this.bold});

  final bool bold;
}

/// What a key does while [isOn], and nothing else, so that the key goes on.
class _FieldAction<T extends Intent> extends CallbackAction<T> {
  _FieldAction({required this.isOn, required super.onInvoke});

  final bool Function() isOn;

  @override
  bool isEnabled(T intent) => isOn();
}

/// A row of the page you type in: as it's read, with what's selected of it under
/// its words, and the caret over them while it's there.
class _Row extends HookWidget {
  const _Row({
    super.key,
    required this.field,
    required this.row,
    required this.look,
    required this.across,
  });

  final _PageFieldState field;
  final PageRowRead row;
  final PageLook look;
  final double across;

  @override
  Widget build(BuildContext context) {
    final name = row.id;
    final palette = look.palette;
    final typing = field._typing;
    final focus = field.widget.focus;
    final own = useRef<BuildContext?>(null);
    useEffect(
      () => () {
        if (identical(field._built[name], own.value)) field._built.remove(name);
      },
      [field, name],
    );
    final seen = useMemoized(() => Listenable.merge([typing, focus]), [
      typing,
      focus,
    ]);
    final selected = useListenableSelector(
      typing,
      () => field._selectedIn(name),
    );
    final caret = useListenableSelector(seen, () => field._caretIn(name));
    final form = look.formOf(row, diff: true);
    final box = look.boxOf(row, across, form);
    final spelled = caret == null ? const <Rect>[] : field._spelledIn(name);
    final code = useListenableSelector(seen, () => field._codeFrom(name));
    final isOver = useState(false);
    final isOpen = useState(false);
    final corner = code == null ? null : _cornerOf(form);
    // Beside the first line where it has the room, and over its end only while
    // the pointer is on it.
    final showsLanguage =
        code != null &&
        corner != null &&
        (isOver.value ||
            corner.fits(code.language) && (code.language != null || code.isIn));
    final drawn = SizedBox(
      height: look.heightOf(row, across),
      child: Padding(
        padding: EdgeInsets.only(left: look.gutter.textStart),
        child: Align(
          alignment: Alignment.centerLeft,
          child: SizedBox(
            width: look.roomIn(across),
            child: Builder(
              builder: (context) {
                field._built[name] = own.value = context;
                return Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Positioned.fill(
                      child: PageBody(
                        row: row,
                        look: look,
                        across: across,
                        form: form,
                        under: selected == null
                            ? null
                            : CustomPaint(
                                painter: _Boxes(
                                  field._boxesIn(name, selected),
                                  palette.accentSoft,
                                ),
                              ),
                      ),
                    ),
                    if (box != null)
                      Positioned.fromRect(
                        rect: box,
                        child: const MouseRegion(
                          cursor: SystemMouseCursors.click,
                        ),
                      ),
                    if (spelled.isNotEmpty)
                      Positioned.fill(
                        child: CustomPaint(
                          painter: _Boxes([
                            for (final line in spelled)
                              Rect.fromLTRB(
                                line.left,
                                line.bottom - 2,
                                line.right,
                                line.bottom - 1,
                              ),
                          ], palette.ink2),
                        ),
                      ),
                    if (code != null && corner != null)
                      Positioned(
                        right: corner.right,
                        top: corner.top,
                        height: corner.tall,
                        child: ShownFade(
                          shown: showsLanguage || isOpen.value,
                          child: _language(code.language, isOpen),
                        ),
                      ),
                    if (caret != null)
                      Positioned.fromRect(
                        key: PageField.caret,
                        rect: caret.topLeft & Size(_wide, caret.height),
                        child: _Caret(isLit: field._isLit, palette: palette),
                      ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
    if (code == null) return drawn;
    return MouseRegion(
      opaque: false,
      onEnter: (_) => isOver.value = true,
      onExit: (_) => isOver.value = false,
      child: drawn,
    );
  }

  /// As a field's of the app's.
  static const _wide = 1.5;

  /// The corner of the ground of the code block it begins, level with its first
  /// line, and whether a language has the room there past that line's words.
  ({
    double right,
    double top,
    double tall,
    bool Function(String? language) fits,
  })?
  _cornerOf(PageForm form) {
    final PageStood(:card, :top, :line) = look.stoodOf(row, across, form);
    if (card == null) return null;
    final edge = card.left + card.width - PageLook.codeBeside;
    return (
      right: look.roomIn(across) - edge,
      top: top,
      tall: line,
      fits: (language) {
        final painter = TextPainter(
          text: TextSpan(
            text: language ?? CodeLanguage.none,
            style: CodeLanguage.style,
          ),
          textDirection: TextDirection.ltr,
          textScaler: look.scaler,
        )..layout();
        final wide = painter.width;
        painter.dispose();
        final words = field._lettersAt(row.id)?.texts.firstOrNull;
        if (words == null || words.text.isEmpty) return true;
        final first = words.lineAt((letter: 0, ends: false));
        final end = words.caretAt((
          letter: first.end,
          ends: words.goesOnAt(first.end),
        )).left;
        return end + PageLook.codeBeside + wide <= edge;
      },
    );
  }

  /// Its code block's language, on the block's ground, as it may stand over the
  /// end of a long line.
  Widget _language(String? language, ValueNotifier<bool> isOpen) => Listener(
    onPointerDown: (_) => field._isOnLanguage = true,
    onPointerUp: (_) => field._isOnLanguage = false,
    onPointerCancel: (_) => field._isOnLanguage = false,
    child: Align(
      alignment: Alignment.centerRight,
      child: ColoredBox(
        color: look.palette.surface,
        child: CodeLanguage(
          language: language,
          onOpen: (open) {
            isOpen.value = open;
            if (!open) field.widget.focus.requestFocus();
          },
          onPicked: (picked) => field._colourAs(row.id, picked),
        ),
      ),
    ),
  );
}

class _Caret extends HookWidget {
  const _Caret({required this.isLit, required this.palette});

  final ValueListenable<bool> isLit;
  final Palette palette;

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: ColoredBox(
      color: useValueListenable(isLit)
          ? palette.ink
          : palette.ink.withValues(alpha: 0),
    ),
  );
}

class _Boxes extends CustomPainter {
  const _Boxes(this.boxes, this.color);

  final List<Rect> boxes;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    for (final box in boxes) {
      canvas.drawRect(box, paint);
    }
  }

  @override
  bool shouldRepaint(_Boxes old) =>
      old.color != color || !identical(old.boxes, boxes);
}
