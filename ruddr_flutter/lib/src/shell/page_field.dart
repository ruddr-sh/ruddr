import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show SemanticsInputType;

import 'package:flutter/foundation.dart'
    show ValueListenable, defaultTargetPlatform, listEquals;
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:ruddr_client/markdown_file.dart'
    show MarkdownCode, MarkdownParagraph;

import '../cupertino.dart' show cupertinoTextSelectionHandleControls;
import '../material.dart'
    show AdaptiveTextSelectionToolbar, materialTextSelectionHandleControls;
import '../model/page_change.dart' show PageBlock, PageChange, PagePart;
import '../model/page_edits.dart' show PageDid, TypedCaret, languageAt;
import '../model/page_elements.dart';
import '../model/page_heard.dart';
import '../model/page_text.dart'
    show PagePlace, PageThing, RowsChange, TypedKind, TypedRow, TypedRows;
import '../model/page_typing.dart';
import '../model/phone_platform.dart' show isPhone;
import '../theme/palette.dart';
import '../theme/tokens.dart' show Fonts;
import '../widgets/buttons.dart' show Button, ButtonLook;
import '../widgets/control.dart';
import '../widgets/glyph.dart';
import '../widgets/key_stops.dart' show NoKeyStop, OwnRing;
import '../widgets/least_height.dart';
import '../widgets/own_menu.dart' show MenuFrom, phoneWordsToolbar;
import '../widgets/said_aloud.dart' show sayAloud;
import '../widgets/scrolled_selection.dart' show ScrolledSelection;
import '../widgets/selection_lens.dart' show phoneReadingLens;
import '../widgets/sentence_input.dart' show sentenceCapitalization;
import '../widgets/shown_fade.dart';
import '../widgets/whole_pixels.dart' show PixelBorder;
import 'box_first.dart' show GivesBoxAll;
import 'code_language.dart';
import 'page_blocks.dart';
import 'page_letters.dart';
import 'page_reads.dart';
import 'page_row.dart';
import 'page_rows.dart';
import 'review_code.dart' show PageRead;
import 'window_keys.dart' show Keys;

part 'page_fingers.dart';
part 'page_keys.dart';
part 'page_steps.dart';

// The Markdown page you type in (docs.md, *You type into the page*; A757): the
// rows of the page you read, drawn by the same piece ([PageBody]), with a caret
// among their letters ([PageLook.lettersOf]). What a key does is [PageTyping]'s;
// here are the keyboard, the pointer, the clipboard, and what's drawn over the
// rows.
//
// No text field stands behind it: one that held the whole file would lay all of
// it out at each letter. The system's keyboard is told the words the caret is in,
// as they're shown, and what it changes there is typed.

/// [typing]'s page as you type in it, in [scroll].
class PageField extends StatefulWidget {
  const PageField({
    super.key,
    required this.typing,
    this.drawn,
    required this.places,
    required this.scroll,
    required this.focus,
    required this.list,
    this.bodyOf = _wordsOf,
    this.changes,
    this.keys,
    this.waits = false,
    this.ignores,
    this.autofocus = false,
    this.onDid,
  });

  final PageTyping typing;

  /// Its rows as they're drawn, where its page has them for more than typing.
  final TypedRowsDrawn? drawn;

  /// Told where its rows stand, for what stands beside them too.
  final PageRowPlaces places;
  final ScrollController scroll;
  final FocusNode focus;

  /// The page's list with the rows it's given ([PageRows]), each drawn by what comes
  /// with them, in [scroll] and telling [places].
  final Widget Function(
    List<PageRowDrawn> rows,
    PageRowBody bodyOf, {
    bool glides,
    Widget? floats,
  })
  list;

  /// Draws a row's words, with what's selected of them under them: heard by a screen
  /// reader as they are, or not, where a field over them says them ([_Field]).
  final Widget Function(
    PageRowDrawn row,
    PageLook look,
    double across, {
    Widget? under,
    bool isHeard,
  })
  bodyOf;
  static Widget _wordsOf(
    PageRowDrawn row,
    PageLook look,
    double across, {
    Widget? under,
    bool isHeard = true,
  }) => PageBody(
    row: row,
    look: look,
    across: across,
    form: look.formOf(row, diff: true),
    under: under,
    heard: isHeard ? pageHeardOf(row.part) : null,
    isHeard: isHeard,
  );

  /// Whether it shows your changes that wait for Save, as a review draws a
  /// document's, what went struck and what came marked, in place of the caret:
  /// till your next key, which types as ever, or your next click.
  final ValueNotifier<bool>? changes;

  /// What the row over a phone's keyboard asks of it, and hears of it
  /// ([PageKeysRow]).
  final PageTypingKeys? keys;

  /// Whether it takes nothing you type for now, as while a save is on its way: the
  /// caret goes where you take it.
  final bool waits;

  /// Whether the press under way is another's, as one that begins a note.
  final bool Function()? ignores;
  final bool autofocus;

  /// Told what a key or a click did, where that's more than its letters.
  final ValueChanged<PageDid>? onDid;

  /// What names its caret as it's drawn.
  static const caret = ValueKey('caret');

  /// What names the ring round a picture or a drawing that's selected whole.
  static const ring = ValueKey('ring');

  @override
  State<PageField> createState() => _PageFieldState();
}

/// The rows of a page you type in as they're drawn, each the same one for as long as
/// it's drawn as it was, whatever else of its code block or its table changed: its
/// list draws it no more.
final class TypedRowsDrawn {
  TypedRows? _of;
  List<Object>? _names;
  var _rows = <PageRowRead>[];

  /// Those that became others in the same list as it was last asked for, each at its
  /// place, and what it was; and those that are still to draw themselves again.
  List<({int at, PageRowRead was})> get changed => _changed;
  var _changed = const <({int at, PageRowRead was})>[];
  final _untold = <Object, PageRowRead>{};

  /// Where some came or went as it was last asked for; null where none did.
  RowsChange? get came => _came;
  RowsChange? _came;

  /// [typing]'s, as its list's [look] draws them, none before it's laid out: the same
  /// list for as long as no row comes or goes, one that changes in its own place there.
  List<PageRowRead> of(PageTyping typing, PageLook? look) {
    final PageTyping(:rows, :names) = typing;
    final was = _of;
    if (identical(rows, was)) return _rows;
    final (:from, :to, was: end) = was == null
        ? (from: 0, to: rows.length, was: 0)
        : rows.since(was);
    _of = rows;
    _changed = const [];
    _came = null;
    if (identical(names, _names)) {
      _changed = [];
      for (var at = from; at < to; at++) {
        final was = _rows[at];
        final row = _drawnAs(rowOf(rows[at], names[at]), was, look);
        if (identical(row, was)) continue;
        _changed.add((at: at, was: was));
        _rows[at] = _untold[row.id] = row;
      }
      return _rows;
    }
    _names = names;
    _untold.clear();
    final olds = {for (final row in _rows.getRange(from, end)) row.id: row};
    final own = [
      for (var at = from; at < to; at++)
        _drawnAs(rowOf(rows[at], names[at]), olds[names[at]], look),
    ];
    // Of those read again, the ones at each end that are drawn as they were.
    final least = math.min(to, end) - from;
    var head = 0, foot = 0;
    while (head < least && identical(own[head], _rows[from + head])) {
      head++;
    }
    while (foot < least - head &&
        identical(own[own.length - 1 - foot], _rows[end - 1 - foot])) {
      foot++;
    }
    _came = (from: from + head, to: to - foot, was: end - foot);
    return _rows = [
      ..._rows.getRange(0, from),
      ...own,
      ..._rows.getRange(end, _rows.length),
    ];
  }

  /// The rows that are still to draw themselves again, which do from now on.
  List<PageRowRead> tells() {
    final all = [..._untold.values];
    _untold.clear();
    return all;
  }

  static PageRowRead _drawnAs(
    PageRowRead row,
    PageRowRead? was,
    PageLook? look,
  ) => was != null && look != null && look.isDrawnAs(row, was) ? was : row;

  static PageRowRead rowOf(TypedRow row, [Object id = const Object()]) =>
      PageRowRead(
        row.part,
        id: id,
        cardParts: row.cardParts,
        colours: row.colours,
        held: row.held,
        asLines: row.asLines,
      );
}

class _PageFieldState extends State<PageField>
    with TextInputClient, UndoManagerClient {
  PageTyping get _typing => widget.typing;
  PageRowPlaces get _where => widget.places;

  @override
  void initState() {
    super.initState();
    _beginSteps();
    _typing.addListener(_changed);
    widget.focus.addListener(_focused);
    widget.scroll.addListener(_place);
    widget.changes?.addListener(_asked);
    if (widget.changes?.value ?? false) _asked();
    widget.keys?._field = this;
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
    if (widget.changes != old.changes) {
      old.changes?.removeListener(_asked);
      widget.changes?.addListener(_asked);
      _asked();
    }
    if (widget.keys != old.keys) {
      _leavesKeys(old.keys);
      widget.keys?._field = this;
    }
    if (widget.waits != old.waits) {
      SchedulerBinding.instance.addPostFrameCallback((_) {
        if (mounted) _stepped();
      });
    }
    if (widget.places != old.places) _forget();
    if (widget.typing != old.typing) {
      old.typing.removeListener(_changed);
      _typing.addListener(_changed);
      _forget();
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
    widget.changes?.removeListener(_asked);
    _input?.close();
    _blink?.cancel();
    _scroller?.stopAutoScroll();
    if (_menu.isShown) _menu.remove();
    _fingers.dispose();
    _leavesKeys(widget.keys);
    _isLit.dispose();
    _under.dispose();
    if (UndoManager.client == this) UndoManager.client = null;
    _steps.dispose();
    _forget();
    super.dispose();
  }

  // The rows, and where their letters stand.

  /// The rows as they're drawn, and as the list last had them.
  late final _ownDrawn = TypedRowsDrawn();
  TypedRowsDrawn get _drawn => widget.drawn ?? _ownDrawn;
  List<PageRowRead>? _listed;

  /// How they're set and how wide they stand, once they are.
  PageLook get _look => _where.look!;
  double get _across => _where.across;

  /// Where each name's row stands among them.
  Map<Object, int> get _places {
    final names = _typing.names;
    if (identical(_placesFor, names)) return _placesNow;
    _placesFor = names;
    return _placesNow = {for (final (at, name) in names.indexed) name: at};
  }

  List<Object>? _placesFor;
  var _placesNow = const <Object, int>{};

  TypedCaret get _caret {
    if (identical(_caretFor, _typing.value)) return _caretNow;
    _caretFor = _typing.value;
    return _caretNow = _typing.caret;
  }

  PageTyped? _caretFor;
  late TypedCaret _caretNow;

  LetterPlace get _spot => (letter: _caret.letter, ends: _typing.value.ends);

  /// Where the letters of the rows asked last stand, by the look and the width
  /// they had.
  final _letters = <(PagePart, List<PagePart>, bool, Object?), PageLetters>{};
  (PageLook, double)? _lettersBy;
  static const _kept = 80;

  PageLetters _lettersOf(TypedRow row) {
    final by = (_look, _across);
    if (by != _lettersBy) {
      _forget();
      _lettersBy = by;
    }
    final drawn = TypedRowsDrawn.rowOf(row);
    // Again as a picture among them comes.
    final at = (
      row.part,
      row.cardParts,
      row.asLines,
      _look.pictures?.drawnFrom(drawn),
    );
    if (_letters.remove(at) case final kept?) return _letters[at] = kept;
    while (_letters.length >= _kept) {
      _letters.remove(_letters.keys.first)!.dispose();
    }
    return _letters[at] = _look.lettersOf(
      drawn,
      _across,
      _look.formOf(drawn, diff: true),
    );
  }

  void _forget() {
    for (final letters in _letters.values) {
      letters.dispose();
    }
    _letters.clear();
  }

  /// Where the caret stands in its row, and the words it's in.
  LettersLaid get _words => _lettersOf(_caret.row).texts[_caret.each];
  Rect get _caretRect => _words.caretAt(_spot);

  /// Where the caret stands in the list's view, or the one thing taken that no caret
  /// stands beside; null before it's laid out.
  Rect? get _caretInView => _typing.takenAlone != null
      ? _takenInView
      : _caretAt(_typing.value.extent, ends: _spot.ends);

  /// Where one at [place] would.
  Rect? _caretAt(PagePlace place, {bool ends = false}) {
    final caret = _typing.caretAt(place);
    final row = _where.placeOf(_typing.names[caret.at]);
    if (row == null) return null;
    return _wordsOf(
      caret,
    )?.caretAt((letter: caret.letter, ends: ends)).shift(row.topLeft);
  }

  /// The words [caret] is in, once they're laid out.
  LettersLaid? _wordsOf(TypedCaret caret) =>
      _lettersOf(caret.row).texts.elementAtOrNull(caret.each);

  /// Where the picture or the drawing that's selected whole stands in the list's
  /// view; null for none, or before it's laid out.
  Rect? get _takenInView {
    final taken = _typing.taken;
    if (taken == null) return null;
    final row = _where.placeOf(_typing.names[taken.at]);
    return row == null
        ? null
        : _boxOf(taken.at, taken.thing)?.shift(row.topLeft);
  }

  /// Where [thing] of the row [at] is drawn, in that row, or the name that stands for
  /// one that can't be; null where neither is.
  Rect? _boxOf(int at, PageThing thing) {
    final row = _typing.rows[at];
    final letters = _lettersOf(row).texts.elementAtOrNull(thing.each);
    if (letters == null) return null;
    final first = thing.first ?? 0;
    for (final each in letters.things) {
      if (each.letters.start == first) return each.box;
    }
    final end = row.fields.isEmpty
        ? letters.text.length
        : row.fields[thing.each].after(first);
    final name = letters.boxesOf(first, end);
    return name.isEmpty
        ? null
        : name.reduce((all, box) => all.expandToInclude(box));
  }

  // Your changes, shown in the page.

  /// The page with them in it; none while you type.
  List<PageRowRead>? _shown;
  Object? _asks;

  void _asked() {
    if (!(widget.changes?.value ?? false)) {
      _asks = null;
      if (_shown != null) setState(() => _shown = null);
      return _tellsKeys();
    }
    _fingers.letGo();
    // They're drawn of the page, never of a picture's lines.
    _typing.shut();
    final ask = _asks = Object();
    _tellsKeys();
    void show(PageRead? read) {
      if (!mounted || !identical(ask, _asks)) return;
      if (read?.page case final page?) {
        setState(() => _shown = _rowsOf(page));
      } else {
        widget.changes!.value = false;
      }
    }

    switch (PagesRead.ofEdits(_typing.edits, mdx: _typing.mdx)) {
      case final Future<PageRead?> read:
        unawaited(read.then(show));
      case final PageRead? read:
        show(read);
    }
  }

  /// [page]'s rows, those that stand in your text named as they are where you type,
  /// so that each stays the same row as you go from one to the other.
  List<PageRowRead> _rowsOf(PageChange page) {
    final rows = [
      for (final (at, row) in _typing.rows.indexed)
        if (!row.isMade) (row: row, name: _typing.names[at]),
    ].iterator;
    // A link's definition that you didn't change is none of its parts.
    Object? nameOf(PageBlock block) {
      while (rows.moveNext()) {
        final (:row, :name) = rows.current;
        if (row.part.block.defines && row.first < block.lines.first) continue;
        return name;
      }
      return null;
    }

    return [
      for (final (at, part) in page.parts.indexed)
        PageRowRead(
          part,
          id:
              switch (part.now) {
                final block? => nameOf(block),
                null => null,
              } ??
              ('gone', at),
          cardParts: page.cards[part.card] ?? [part],
        ),
    ];
  }

  /// Back to typing, from your changes; whether they were shown.
  bool _leaveChanges() {
    if (_asks == null) return false;
    widget.changes!.value = false;
    return true;
  }

  /// While your changes are shown, a key goes back to typing and does what it does
  /// there: any but one that's only held, and Page Up and Down, which read on. Escape
  /// leaves the lines you opened of a picture or a drawing.
  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is KeyUpEvent) return KeyEventResult.ignored;
    final key = event.logicalKey;
    if (_asks == null) {
      if (key != LogicalKeyboardKey.escape || _spells || !_typing.leave()) {
        return KeyEventResult.ignored;
      }
      _follow();
      return KeyEventResult.handled;
    }
    if (_held.contains(key.synonyms.firstOrNull ?? key)) {
      return KeyEventResult.ignored;
    }
    final down = key == LogicalKeyboardKey.pageDown;
    if (down || key == LogicalKeyboardKey.pageUp) {
      final position = widget.scroll.position;
      final by = position.viewportDimension - 2 * _inSight;
      position.jumpTo(
        (position.pixels + (down ? by : -by)).clamp(
          position.minScrollExtent,
          position.maxScrollExtent,
        ),
      );
      return KeyEventResult.handled;
    }
    _leaveChanges();
    return key == LogicalKeyboardKey.escape
        ? KeyEventResult.handled
        : KeyEventResult.ignored;
  }

  static final _held = {
    LogicalKeyboardKey.shift,
    LogicalKeyboardKey.control,
    LogicalKeyboardKey.alt,
    LogicalKeyboardKey.meta,
    LogicalKeyboardKey.capsLock,
  };

  // The row over a phone's keyboard.

  void _tellsKeys() => widget.keys?.value = _keysNow;

  PageKeysNow? get _keysNow {
    if (!widget.focus.hasFocus || _asks != null) return null;
    final kind = _caret.row.kind;
    final takes = !widget.waits && _typing.takenAlone == null;
    return (
      undoes: canUndo,
      redoes: canRedo,
      marks: switch (kind) {
        TypedKind.words || TypedKind.heading || TypedKind.cells => takes,
        TypedKind.code ||
        TypedKind.rule ||
        TypedKind.written ||
        TypedKind.shut => false,
      },
      isInTable: kind == TypedKind.cells,
      outs: takes && _typing.tabs(back: true),
      ins: takes && _typing.tabs(),
    );
  }

  void _leavesKeys(PageTypingKeys? keys) {
    if (keys == null || !identical(keys._field, this)) return;
    keys._field = null;
    // Told once the tree it's let go from is done with.
    scheduleMicrotask(() {
      if (keys._field == null && !keys._isDisposed) keys.value = null;
    });
  }

  // What changes.

  /// What the caret keeps to across, as it goes up and down.
  double? _goal;

  /// The page as each change left it; and as it was last, wherever the caret went
  /// since a change.
  late _Steps _steps;
  late PageTyped _last;

  void _beginSteps() =>
      _steps = _Steps(_last = _typing.value)..addListener(_stepped);

  /// Takes a step where the page's text isn't what [was] had, but for a letter
  /// that's still being spelled.
  void _step(PageTyped was) {
    _steps.leaves(was);
    if (!_spells) _steps.takes(_typing.value);
  }

  /// What's being spelled is there to stay.
  void _settles() {
    if (!_spells) return;
    _composing = TextRange.empty;
    _step(_last);
  }

  /// Goes back a change, a word that the keyboard was still spelling as one, or
  /// [forward] again.
  void _goes({required bool forward}) {
    if (widget.waits) return;
    if (_spells) {
      _steps.closes();
      _settles();
    }
    if (_steps.goes(forward: forward) case final page?) {
      // Says what there is to go back to from there, as every change does.
      _typing.value = page;
      _follow();
    } else {
      _tell();
    }
  }

  /// Whether what's being spelled changed the page: a phone's keyboard has a word you
  /// only touched as one it spells.
  bool get _isAhead => _typing.value.text != _steps.now.text;

  @override
  bool get canUndo => !widget.waits && (_steps.canUndo || _isAhead);
  @override
  bool get canRedo => !widget.waits && _steps.canRedo && !_isAhead;
  @override
  void undo() => _goes(forward: false);
  @override
  void redo() => _goes(forward: true);
  @override
  void handlePlatformUndo(UndoDirection direction) {
    // An iPhone that undoes has used what it was told up, whatever's left to undo.
    _toldSystem = null;
    _goes(forward: direction == UndoDirection.redo);
    _stepped();
  }

  /// Says what there is to go back to: to the row over a phone's keyboard, and to an
  /// iPhone, whose own undo is a swipe of three fingers.
  void _stepped() {
    _tellsKeys();
    if (defaultTargetPlatform != TargetPlatform.iOS ||
        UndoManager.client != this) {
      return;
    }
    final now = (undo: canUndo, redo: canRedo);
    if (now == _toldSystem) return;
    _toldSystem = now;
    UndoManager.setUndoState(canUndo: now.undo, canRedo: now.redo);
  }

  /// What the iPhone was told last; null once that's used up, or another took its
  /// undo.
  ({bool undo, bool redo})? _toldSystem;

  bool get _spells => _composing.isValid && !_composing.isCollapsed;

  void _changed() {
    _goal = null;
    if (!_hears) {
      _composing = TextRange.empty;
      _step(_last);
    }
    _last = _typing.value;
    if (_menu.isShown) _menu.remove();
    _fingers.changed();
    _tell();
    _stepped();
    _blinks();
    _lists();
    // Another version came under them.
    if (_asks != null) _asked();
  }

  /// Has the list the rows as they are now: built again as any comes or goes; else one
  /// that changed draws itself again.
  void _lists() {
    if (!identical(_drawn.of(_typing, _where.look), _listed)) {
      return setState(() {});
    }
    if (_shown != null) return;
    final changed = _drawn.tells();
    if (changed.isNotEmpty) _where.redraws(changed);
  }

  /// The rows for the list to be built with.
  List<PageRowRead> _listing() {
    final rows = _listed = _drawn.of(_typing, _where.look);
    _drawn.tells();
    return rows;
  }

  /// Does [edit], says what it did, and brings the caret into sight.
  void _do(PageDid? Function() edit, {bool follows = true}) {
    if (widget.waits) return;
    final rows = _typing.rows;
    final did = edit();
    if (did != null) {
      widget.onDid?.call(did);
      _says(did);
    }
    if (follows) _comesTo(rows);
  }

  /// Brings the caret into sight: in this very frame, with no row of [rows], as they
  /// were, to lay out again.
  void _comesTo(List<TypedRow> rows) =>
      identical(rows, _typing.rows) ? _bring() : _follow();

  void _moveTo(PagePlace to, {required bool extend, bool ends = false}) {
    final rows = _typing.rows;
    _typing.moveTo(to, extend: extend, ends: ends);
    _comesTo(rows);
  }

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

  /// Scrolls the page as little as shows the caret, or, from far, to where it
  /// stands midway, and says to the keyboard where it stands.
  void _bring() {
    final caret = _caretInView;
    if (caret == null) return;
    final position = widget.scroll.position;
    final tall = position.viewportDimension;
    final room = math.min(_inSight, math.max(0.0, (tall - caret.height) / 2));
    final over = room - caret.top;
    final under = caret.bottom + room - tall;
    final by = switch (math.max(over, under)) {
      <= 0 => 0.0,
      final past when past > tall => caret.center.dy - tall / 2,
      _ => over > 0 ? -over : under,
    };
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

  /// How tall the page's view was last.
  var _room = 0.0;

  /// The keyboard came up under the page, or what stands over it: the caret's line
  /// stays over them, where it was in sight.
  bool _roomChanged(ScrollMetricsNotification told) {
    if (told.depth != 0) return false;
    final was = _room;
    _room = told.metrics.viewportDimension;
    if (_room >= was || !widget.focus.hasFocus || _asks != null) return false;
    final caret = _caretInView;
    if (caret != null && caret.bottom > 0 && caret.top < was) _follow();
    return false;
  }

  ScrollableState? get _view => switch (widget.scroll) {
    ScrollController(hasClients: true, :final position) =>
      switch (position.context) {
        final ScrollableState view => view,
        _ => null,
      },
    _ => null,
  };

  /// The view's own box, in the page's pixels, as [PageRowPlaces] tells them.
  RenderBox? get _viewBox => switch (_view?.context.findRenderObject()) {
    final RenderBox box when box.attached && box.hasSize => box,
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
    // A capture's caret stands still, as a field's does there.
    var isStill = false;
    assert(() {
      isStill = EditableText.debugDeterministicCursor;
      return true;
    }());
    if (!widget.focus.hasFocus || isStill) return;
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
      UndoManager.client = this;
    } else {
      if (UndoManager.client == this) UndoManager.client = null;
      _toldSystem = null;
      _input?.close();
      _input = null;
      _settles();
      _fingers.letGo();
    }
    _stepped();
    _blinks();
  }

  void _connect() {
    if (_input?.attached ?? false) return;
    _attach();
    _input!.show();
    _place();
  }

  void _attach() {
    _told = currentTextEditingValue;
    final corrects = _corrects = _isInProse;
    // What it writes is a file's: as you typed it, but for what a keyboard on the
    // screen makes of your words, as in any box you write in.
    _input = TextInput.attach(
      this,
      TextInputConfiguration(
        viewId: View.of(context).viewId,
        inputType: TextInputType.multiline,
        inputAction: TextInputAction.newline,
        autocorrect: corrects,
        enableSuggestions: corrects,
        textCapitalization: corrects
            ? sentenceCapitalization
            : TextCapitalization.none,
        smartDashesType: SmartDashesType.disabled,
        smartQuotesType: SmartQuotesType.disabled,
      ),
    )..setEditingState(_told);
  }

  /// Whether the system's keyboard is on the screen, as a phone's is.
  static bool get _isOnScreen => isPhone(defaultTargetPlatform);

  /// Whether such a keyboard corrects and completes what you type, as it was last
  /// told; and whether it's to where the caret is: in words, never in code nor in
  /// what stands as the file has it.
  var _corrects = false;
  bool get _isInProse =>
      _isOnScreen &&
      switch (_caret.row.kind) {
        TypedKind.words || TypedKind.heading || TypedKind.cells => true,
        TypedKind.code ||
        TypedKind.rule ||
        TypedKind.written ||
        TypedKind.shut => false,
      };

  /// What a keyboard on the screen has before the caret's words: the end of a
  /// sentence, so that it says so of a Backspace at their start, of which it says
  /// nothing with no letter there to take, and has a capital begin them.
  static String get _lead => _isOnScreen ? '. ' : '';

  /// [told] with no lead: the words alone.
  static TextEditingValue _unled(TextEditingValue told) {
    final by = _lead.length;
    if (by == 0 || !told.text.startsWith(_lead)) return told;
    int moved(int at) => math.max(0, at - by);
    final TextEditingValue(:text, :selection, :composing) = told;
    return TextEditingValue(
      text: text.substring(by),
      selection: selection.isValid
          ? selection.copyWith(
              baseOffset: moved(selection.baseOffset),
              extentOffset: moved(selection.extentOffset),
            )
          : selection,
      composing: composing.isValid && composing.end > by
          ? TextRange(start: moved(composing.start), end: moved(composing.end))
          : TextRange.empty,
    );
  }

  static TextEditingValue _led(TextEditingValue words) {
    final by = _lead.length;
    if (by == 0) return words;
    final TextEditingValue(:text, :selection, :composing) = words;
    return TextEditingValue(
      text: '$_lead$text',
      selection: selection.copyWith(
        baseOffset: selection.baseOffset + by,
        extentOffset: selection.extentOffset + by,
      ),
      composing: composing.isValid
          ? TextRange(start: composing.start + by, end: composing.end + by)
          : TextRange.empty,
    );
  }

  void _tell() {
    if (_isInProse != _corrects && (_input?.attached ?? false)) {
      return _attach();
    }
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
    final view = _viewBox;
    final row = _where.placeOf(_typing.names[_caret.at]);
    if (view == null || row == null) return;
    final words = _words;
    final Rect(:topLeft, :size) = words.rect;
    final at = row.topLeft + topLeft;
    input
      ..setEditableSizeAndTransform(
        size,
        view.getTransformTo(null)..translateByDouble(at.dx, at.dy, 0, 1),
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
  TextEditingValue get _shownWords {
    // A thing with no words beside it is one letter, selected.
    if (_typing.takenAlone != null) {
      return const TextEditingValue(
        text: '\uFFFC',
        selection: TextSelection(baseOffset: 0, extentOffset: 1),
      );
    }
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
  TextEditingValue get currentTextEditingValue => _led(_shownWords);

  @override
  void updateEditingValue(TextEditingValue value) {
    if (widget.waits) {
      // The keyboard has its words again as they were.
      _told = value;
      return _tell();
    }
    _leaveChanges();
    final was = _unled(_told);
    final before = _typing.value;
    final isOverStart = _isOverStart(value);
    _told = value;
    if (isOverStart != null) {
      _composing = TextRange.empty;
      isOverStart ? _do(_typing.erase) : _goesBack();
      // It has its words again, or the ones over them.
      return _tell();
    }
    value = _unled(value);
    _composing = value.composing;
    _hears = true;
    if (value.text != was.text) _type(was, value);
    // Where it has the caret, as among what it's still spelling.
    final TextEditingValue(:text, :selection) = value;
    if (_caret.field.text != text) {
      _composing = TextRange.empty;
    } else if (selection.isValid && selection != _shownWords.selection) {
      final field = _caret.field;
      _typing.select(
        field.placeAt(selection.baseOffset),
        field.placeAt(selection.extentOffset),
      );
    }
    _hears = false;
    _step(before);
    _tell();
    _follow();
  }

  /// Whether what the keyboard says, [now], is of what's before the caret's words:
  /// that a Backspace took some of it, or, false, that the caret went there. Null for
  /// what's of the words.
  bool? _isOverStart(TextEditingValue now) {
    if (_lead.isEmpty) return null;
    if (!now.text.startsWith(_lead)) return true;
    final TextEditingValue(:text, selection: TextSelection(:extentOffset)) =
        now;
    return text == _told.text &&
            now.selection.isCollapsed &&
            extentOffset >= 0 &&
            extentOffset < _lead.length
        ? false
        : null;
  }

  void _goesBack() => _moveTo(_typing.beside(back: true), extend: false);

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

  /// Where the caret was on the screen as a finger began to move it by the keyboard's
  /// own space, as an iPhone's does.
  Offset? _floats;

  @override
  void updateFloatingCursor(RawFloatingCursorPoint point) {
    switch (point.state) {
      case FloatingCursorDragState.Start:
        final caret = _caretInView;
        _floats = caret == null ? null : _viewBox?.localToGlobal(caret.center);
      case FloatingCursorDragState.Update:
        final from = _floats;
        final by = point.offset;
        if (from == null || by == null) return;
        final to = _takenAt(from + by, 1);
        if (to != null) _moveTo(to.from, extend: false, ends: to.ends);
      case FloatingCursorDragState.End:
        _floats = null;
    }
  }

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

  // What a screen reader hears (A761): each of the page's words you type in is a
  // field of its own, named by what they are, and the caret's has the focus, so that
  // it says each letter, word and row of them as it does any field's.

  /// The places of the items among the rows as they are now, each by its row.
  Map<TypedRow, ItemPlace> get _items {
    if (identical(_itemsFor, _typing.rows)) return _itemsNow;
    _itemsFor = _typing.rows;
    final rows = [
      for (final row in _typing.rows)
        if (!row.isMade) row,
    ];
    final elements = PageElements.typed(rows, _typing.page);
    return _itemsNow = Map.identity()
      ..addAll({
        for (final (at, row) in rows.indexed) row: ?elements.itemFrom(at),
      });
  }

  List<TypedRow>? _itemsFor;
  var _itemsNow = const <TypedRow, ItemPlace>{};

  PageHeard _heardOf(TypedRow row) => pageHeardOf(row.part, item: _items[row]);

  /// Says what a key or a click did, where what the caret came to doesn't.
  void _says(PageDid did) {
    if (!SemanticsBinding.instance.semanticsEnabled) return;
    final TypedCaret(:row, :each) = _caret;
    final said = didHeard(
      did,
      kind: _heardOf(row).kinds.elementAtOrNull(each) ?? '',
    );
    if (said != null) sayAloud(View.of(context), said);
  }

  /// Tells [config] of the words [each] of the row [name], as a field's.
  void _tellField(Object name, int each, SemanticsConfiguration config) {
    final at = _places[name];
    final row = at == null ? null : _typing.rows[at];
    if (row == null || each >= row.fields.length) return;
    final field = row.fields[each];
    final said = WordsHeard.of(field);
    final heard = _heardOf(row);
    // No caret is in any while a picture or a drawing is taken whole ([_takenHeard]).
    bool holdsCaret() =>
        _typing.takenAlone == null && _caret.at == at && _caret.each == each;
    final isIn = holdsCaret();
    final hasKeys = widget.focus.hasPrimaryFocus;
    void comes() {
      _leaveChanges();
      _asksKeys();
      if (!holdsCaret()) _moveTo(field.placeAt(0), extend: false);
    }

    config
      ..isSemanticBoundary = true
      ..textDirection = TextDirection.ltr
      ..label = heard.kinds.elementAtOrNull(each) ?? ''
      ..value = said.text
      ..isTextField = true
      ..inputType = SemanticsInputType.text
      ..isMultiline = true
      ..isReadOnly = widget.waits
      ..isFocused = isIn && hasKeys
      ..onTap = comes;
    if (heard.level case final level?) {
      config
        ..isHeader = true
        ..headingLevel = level;
    }
    // On a desktop a screen reader that comes to a field of a page that hasn't the
    // keys begins to type there, as in any of the app's.
    if (!hasKeys && _isDesktop) {
      config.onDidGainAccessibilityFocus = () {
        if (!widget.focus.hasPrimaryFocus) comes();
      };
    }
    if (!isIn) return;
    final TextSelection(:baseOffset, :extentOffset) = _shownWords.selection;
    config.textSelection = TextSelection(
      baseOffset: said.heardAt(baseOffset),
      extentOffset: said.heardAt(extentOffset),
    );
    if (!hasKeys) return;
    void goes(PagePlace Function() to, bool extend) =>
        _moveTo(to(), extend: extend);
    config
      ..onSetSelection = (selection) {
        _typing.select(
          field.placeAt(said.letterAt(selection.baseOffset)),
          field.placeAt(said.letterAt(selection.extentOffset)),
        );
        _follow();
      }
      ..onMoveCursorForwardByCharacter = ((extend) =>
          goes(() => _typing.beside(back: false), extend))
      ..onMoveCursorBackwardByCharacter = ((extend) =>
          goes(() => _typing.beside(back: true), extend))
      ..onMoveCursorForwardByWord = ((extend) =>
          goes(() => _wordBeside(forward: true), extend))
      ..onMoveCursorBackwardByWord = ((extend) =>
          goes(() => _wordBeside(forward: false), extend));
    if (_typing.selects) config.onCopy = () => _copy(cuts: false);
    if (widget.waits) return;
    if (_typing.selects) config.onCut = () => _copy(cuts: true);
    config
      ..onPaste = (() => unawaited(_paste()))
      ..onSetText = (text) {
        _leaveChanges();
        final field = _caret.field;
        final change = WordsHeard.of(field).changeTo(text);
        if (change == null) return;
        final (:from, :to, :put) = change;
        _do(() {
          if (from == to) {
            _typing.select(field.placeAt(from), field.placeAt(from));
          }
          return _typing.retype(from, to, put);
        });
      };
  }

  /// What a screen reader hears of the picture or the drawing that the row [name] is
  /// while it's selected whole, in place of a field with the caret, and whether it has
  /// the keys; null for any other row (A760).
  ({String says, bool hasKeys})? _takenHeard(Object name) {
    final at = _typing.takenAlone?.at;
    if (at == null || _places[name] != at) return null;
    return (
      says: switch (_typing.rows[at].block) {
        MarkdownParagraph(:final picture?) => pictureHeard(picture.alt),
        _ => diagramHeard,
      },
      hasKeys: widget.focus.hasPrimaryFocus,
    );
  }

  /// The links among the words of the row [name], each by the place it begins at, by
  /// what it's heard as, and by where it's drawn.
  List<({PagePlace from, String words, Rect at})> _linksOf(Object name) {
    final at = _places[name];
    if (at == null) return const [];
    final row = _typing.rows[at];
    final links = [
      for (final (each, field) in row.fields.indexed)
        for (final link in linksHeardIn(field)) (each: each, link: link),
    ];
    if (links.isEmpty) return const [];
    final letters = _lettersOf(row).texts;
    return [
      for (final (:each, :link) in links)
        if (each < letters.length)
          if (letters[each].boxesOf(link.from, link.to) case [
            final first,
            ...final more,
          ])
            (
              from: row.fields[each].placeAt(link.from),
              words: link.words,
              at: more.fold(first, (all, box) => all.expandToInclude(box)),
            ),
    ];
  }

  /// Has you type at [place], as a click there does.
  void _typesFrom(PagePlace place) {
    _leaveChanges();
    _asksKeys();
    _moveTo(place, extend: false);
  }

  static bool get _isDesktop => switch (defaultTargetPlatform) {
    TargetPlatform.windows ||
    TargetPlatform.macOS ||
    TargetPlatform.linux => true,
    _ => false,
  };

  /// Where the words of the row [row] that you type in stand in it, for a field
  /// over each; none for a row with nothing to type in, as a picture's.
  List<Rect> _fieldsOf(PageRowDrawn row, PageLook look, double across) {
    final at = _places[row.id];
    final fields = at == null ? 0 : _typing.rows[at].fields.length;
    if (fields == 0) return const [];
    final PageStood(:lefts, :widths, :top, :tall, :under) = look.stoodOf(
      row,
      across,
      look.formOf(row, diff: true),
    );
    if (lefts.isEmpty) return [Rect.fromLTWH(0, 0, across, tall)];
    return [
      for (var each = 0; each < math.min(fields, lefts.length); each++)
        Rect.fromLTWH(lefts[each], top, widths[each], tall - top - under),
    ];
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
    Keys.bold: const _MarkIntent(bold: true),
    Keys.italic: const _MarkIntent(bold: false),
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
      final extend = !intent.collapseSelection;
      // An arrow lets what's selected go, at the end it points to.
      final isLetGo =
          intent is ExtendSelectionByCharacterIntent &&
          !extend &&
          _typing.takenAlone == null;
      if (_typing.isOnThing &&
          !isLetGo &&
          intent is! ExtendSelectionToDocumentBoundaryIntent &&
          intent is! ExpandSelectionToDocumentBoundaryIntent) {
        _goPast(forward: intent.forward, extend: extend);
        return null;
      }
      final (to: place, :ends) = to(intent);
      _moveTo(place, extend: extend, ends: ends);
      return null;
    },
  );

  /// From the picture or the drawing that the caret's end is at, which has no letter
  /// there, to what's after it, or before it; with [extend], selected up to there, one
  /// taken whole with it.
  void _goPast({required bool forward, required bool extend}) {
    final to = _typing.beside(back: !forward, extend: extend);
    final (from: from, to: end) = _typing.selected;
    if (to == _typing.value.extent) return;
    final rows = _typing.rows;
    final base = _typing.takenAlone == null
        ? _typing.value.base
        : (forward ? from : end);
    _typing.select(extend ? base : to, to);
    _comesTo(rows);
  }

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
    UndoTextIntent: CallbackAction<UndoTextIntent>(onInvoke: (_) => undo()),
    RedoTextIntent: CallbackAction<RedoTextIntent>(onInvoke: (_) => redo()),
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
    if (_typing.isOnThing && by == null) {
      return _goPast(forward: down, extend: extend);
    }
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
    if (by == null) {
      // Past one picture or drawing, as the arrows across go.
      final (:row, :on) = _typing.nextFrom(to, back: !down);
      if (on != null) return _moveTo(on, extend: extend);
      to = row;
    }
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
    final drawn = TypedRowsDrawn.rowOf(row);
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

  late final _fingers = _Fingers(this);

  /// Asks for what you type, and for the screen's keyboard, which may have gone
  /// since it was last asked for.
  void _asksKeys() {
    widget.focus.requestFocus();
    if (_input case final input? when input.attached) input.show();
  }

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
    final view = _viewBox;
    if (view == null) return null;
    final point = view.globalToLocal(global);
    final under = _where.rowAt(point);
    final first = under == null ? null : _places[under.row.id];
    if (first == null) return null;
    // Past what has no words, as a picture: to the nearer of those beside it.
    final rows = _typing.rows;
    TypedRow? nearest;
    var at = Offset.zero;
    var least = double.infinity;
    for (final step in [-1, 1]) {
      var on = first;
      while (on >= 0 && on < rows.length && rows[on].fields.isEmpty) {
        on += step;
      }
      if (on < 0 || on >= rows.length) continue;
      final place = _where.placeOf(_typing.names[on]);
      if (place == null) continue;
      final away = math.max(place.top - point.dy, point.dy - place.bottom);
      if (away >= least) continue;
      (nearest, at, least) = (rows[on], point - place.topLeft, away);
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
    final point = _viewBox?.globalToLocal(global);
    final under = point == null ? null : _where.rowAt(point);
    if (under == null) return null;
    final (:row, :at) = under;
    final box = _look.boxOf(row, _across, _look.formOf(row, diff: true));
    final place = _places[row.id];
    return box != null && place != null && box.contains(at)
        ? _typing.rows[place]
        : null;
  }

  /// The picture or the drawing at [global], and the row that draws it; none for
  /// anywhere else.
  ({int at, PageThing thing})? _thingAt(Offset global) {
    final point = _viewBox?.globalToLocal(global);
    final under = point == null ? null : _where.rowAt(point);
    final at = under == null ? null : _places[under.row.id];
    if (under == null || at == null) return null;
    final row = _typing.rows[at];
    for (final thing in _typing.page.thingsOf(row)) {
      if (_boxOf(at, thing)?.contains(under.at) ?? false) {
        return (at: at, thing: thing);
      }
    }
    return null;
  }

  /// What a click at [global] takes, by how many there were: one thing whole, or what
  /// [_takenAt] says.
  ({PagePlace from, PagePlace to, bool ends})? _rangeAt(
    Offset global,
    int clicks,
  ) => switch (_thingAt(global)) {
    (at: _, thing: (:final from, :final to, each: _, first: _)) => (
      from: PagePlace.written(from),
      to: PagePlace.written(to),
      ends: false,
    ),
    null => _takenAt(global, clicks),
  };

  /// Takes what stands at [global], as a click there does, by how many [clicks] there
  /// were: a picture or a drawing whole; else the place between two letters, a word or
  /// a whole paragraph. With [extend], from where what's selected begins. A drag goes
  /// on from what it took. Whether anything stands there.
  bool _takeAt(Offset global, {required int clicks, required bool extend}) {
    final at = _rangeAt(global, clicks);
    if (at == null) return false;
    if (extend) {
      final PageTyped(:base) = _typing.value;
      final back = at.from.compareTo(base) < 0;
      _typing.select(base, back ? at.from : at.to, ends: at.ends);
      _begins((from: base, to: base, ends: false), clicks: clicks, at: global);
    } else {
      _typing.select(at.from, at.to, ends: at.ends);
      _begins(at, clicks: clicks, at: global);
    }
    return true;
  }

  /// Opens the lines that the file writes [thing] of the row [name] on.
  void _openLines(Object name, PageThing thing) {
    final at = _places[name];
    if (at == null || widget.waits) return;
    _asksKeys();
    _typing.open(at, thing);
    _follow();
  }

  /// Whether the press under way is on what stands in a corner, a code block's
  /// language or Edit, which is no place in the page.
  var _isOnCorner = false;

  void _down(TapDragDownDetails details) {
    ContextMenuController.removeAny();
    _goal = null;
    _clicks = 1;
    _taken = null;
    if (widget.ignores?.call() ?? false) return;
    if (_leaveChanges()) {
      widget.focus.requestFocus();
      return;
    }
    if (_isOnCorner) return;
    if (_tickedAt(details.globalPosition) case final row?) {
      widget.focus.requestFocus();
      _do(() => _typing.tick(row), follows: false);
      return;
    }
    final isExtended =
        HardwareKeyboard.instance.isShiftPressed && widget.focus.hasFocus;
    if (_takeAt(details.globalPosition, clicks: 1, extend: isExtended)) {
      widget.focus.requestFocus();
    }
  }

  /// A second click on what the first one was on, or a third.
  void _downAgain(TapDragDownDetails details, int clicks) {
    if (_touches(details.kind)) {
      return _fingers.tapAgain(details.globalPosition, clicks);
    }
    if (_taken == null) return;
    _takeAt(details.globalPosition, clicks: clicks, extend: false);
  }

  /// A drag begins at [at] with [taken], what as many [clicks] take there.
  void _begins(
    ({PagePlace from, PagePlace to, bool ends}) taken, {
    required int clicks,
    required Offset at,
  }) {
    _clicks = clicks;
    _taken = (from: taken.from, to: taken.to);
    _dragged = at;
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
    // The caret's own handle goes past a picture, as the caret does.
    final at = _fingers.dragsCaret
        ? _takenAt(_dragged, _clicks)
        : _rangeAt(_dragged, _clicks);
    if (taken == null || at == null || _fingers.reaches(at)) return;
    final back = at.from.compareTo(taken.from) < 0;
    // Never less than what it began on.
    final to = at.to.compareTo(taken.to) < 0 ? taken.to : at.to;
    final (base, extent) = back ? (taken.to, at.from) : (taken.from, to);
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
    final at = _rangeAt(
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
    _menu.show(
      context: context,
      contextMenuBuilder: (_) => MenuFrom(
        place: context,
        child: AdaptiveTextSelectionToolbar.buttonItems(
          anchors: TextSelectionToolbarAnchors(primaryAnchor: global),
          buttonItems: _offers(pastes: pastes, closes: _menu.remove),
        ),
      ),
    );
  }

  /// What the menu offers for what's selected now, or for the caret's place; each
  /// [closes] it.
  List<ContextMenuButtonItem> _offers({
    required bool pastes,
    required VoidCallback closes,
  }) {
    ContextMenuButtonItem offer(
      ContextMenuButtonType type,
      VoidCallback does,
    ) => ContextMenuButtonItem(
      type: type,
      onPressed: () {
        closes();
        widget.focus.requestFocus();
        does();
      },
    );
    return [
      if (_typing.selects) ...[
        offer(ContextMenuButtonType.cut, () => _copy(cuts: true)),
        offer(ContextMenuButtonType.copy, () => _copy(cuts: false)),
      ],
      if (pastes) offer(ContextMenuButtonType.paste, () => unawaited(_paste())),
      offer(ContextMenuButtonType.selectAll, () {
        _typing.selectAll();
        _fingers.offersAgain();
      }),
    ];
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

  /// The picture or the drawing that the pointer is on, or on the Edit of, and the row
  /// that draws it.
  final _under = ValueNotifier<_OfRow?>(null);

  void _leaves(_OfRow thing) {
    if (_under.value == thing) _under.value = null;
  }

  /// The one too small to hold Edit, which stands over it ([_EditOver]): what the
  /// pointer is on, or else what's selected whole.
  _OfRow? get _small {
    final taken = _typing.taken;
    return [
      ?_under.value,
      if (taken != null) (name: _typing.names[taken.at], thing: taken.thing),
    ].where((each) {
      final box = _drawnAt(each);
      return box != null && _isSmall(box);
    }).firstOrNull;
  }

  /// Under what Edit in its corner would cover much of a picture.
  static const _least = Size(120, 60);
  static bool _isSmall(Rect box) =>
      box.width < _least.width || box.height < _least.height;

  /// Where [thing] is drawn in its row; null once it no longer is.
  Rect? _drawnAt(_OfRow thing) => _thingsIn(
    thing.name,
  ).where((each) => each.thing == thing.thing).firstOrNull?.box;

  /// The things of the row [name], where each is drawn, and whether it's selected
  /// whole, among others or alone.
  List<({PageThing thing, Rect box, bool isIn, bool isAlone})> _thingsIn(
    Object name,
  ) {
    final at = _places[name];
    if (at == null) return const [];
    final taken = _typing.taken?.thing;
    final (:from, :to) = _typing.selected;
    return [
      for (final thing in _typing.page.thingsOf(_typing.rows[at]))
        if (_boxOf(at, thing) case final box?)
          (
            thing: thing,
            box: box,
            isIn:
                _typing.selects &&
                from.offset <= thing.from &&
                thing.to <= to.offset,
            isAlone: thing == taken,
          ),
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
    if (_places[name] case final at? when !widget.waits) {
      _typing.colourAs(_typing.rows[at], language);
    }
  }

  /// Where the lines under what the keyboard is still spelling in the row [name]
  /// stand.
  List<Rect> _spelledIn(Object name) => _spells && _places[name] == _caret.at
      ? _words.boxesOf(_composing.start, _composing.end)
      : const [];

  Widget _bodyOf(PageRowDrawn row, PageLook look, double across) =>
      _Row(field: this, row: row, look: look, across: across);

  /// Your changes' rows, which hold no caret.
  Widget _changeOf(PageRowDrawn row, PageLook look, double across) =>
      widget.bodyOf(row, look, across);

  @override
  Widget build(BuildContext context) => Shortcuts(
    shortcuts: {..._shortcuts, ..._marks},
    debugLabel: 'PageField',
    child: Actions(
      actions: _actions,
      child: Focus(
        focusNode: widget.focus,
        autofocus: widget.autofocus,
        onKeyEvent: _onKey,
        // The caret's row says that it has them.
        includeSemantics: false,
        debugLabel: 'PageField',
        child: MouseRegion(
          cursor: SystemMouseCursors.text,
          child: TextSelectionGestureDetector(
            behavior: HitTestBehavior.translucent,
            // A finger's own is a tap, once it's one and no scroll, and a hold.
            onTapDown: (details) {
              if (!_touches(details.kind)) _down(details);
            },
            onSingleTapUp: (details) {
              if (!_touches(details.kind)) return;
              _fingers.tap(details.globalPosition);
            },
            onDoubleTapDown: (details) => _downAgain(details, 2),
            onTripleTapDown: (details) => _downAgain(details, 3),
            onDragSelectionStart: (details) {
              if (!_touches(details.kind)) _dragTo(details.globalPosition);
            },
            onDragSelectionUpdate: (details) {
              if (!_touches(details.kind)) _dragTo(details.globalPosition);
            },
            onDragSelectionEnd: (_) => _up(),
            onSingleLongTapStart: (details) =>
                _fingers.held(details.globalPosition),
            onSingleLongTapMoveUpdate: (details) =>
                _fingers.heldMoves(details.globalPosition),
            onSingleLongTapEnd: (_) => _fingers.lifts(),
            onSecondaryTapDown: _secondDown,
            child: NotificationListener<ScrollMetricsNotification>(
              onNotification: _roomChanged,
              child: CompositedTransformTarget(
                link: _fingers.page,
                child: NotificationListener<ScrollNotification>(
                  onNotification: _fingers.scrolls,
                  child: widget.list(
                    _shown ?? _listing(),
                    _shown == null ? _bodyOf : _changeOf,
                    // What you type comes at once: a page glides only as you read
                    // it, your changes too.
                    glides: _shown != null,
                    floats: _shown == null ? _EditOver(this) : null,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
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
    required this.field,
    required this.row,
    required this.look,
    required this.across,
  });

  final _PageFieldState field;
  final PageRowDrawn row;
  final PageLook look;
  final double across;

  @override
  Widget build(BuildContext context) {
    final name = row.id;
    final palette = look.palette;
    final typing = field._typing;
    final focus = field.widget.focus;
    final seen = useMemoized(
      () => Listenable.merge([typing, focus, field._fingers.holds]),
      [typing, focus],
    );
    final selected = useListenableSelector(
      typing,
      () => field._selectedIn(name),
    );
    final caret = useListenableSelector(seen, () => field._caretIn(name));
    final handles = useListenableSelector(
      seen,
      () => field._fingers.standsIn(name),
    );
    final form = look.formOf(row, diff: true);
    final box = look.boxOf(row, across, form);
    final spelled = caret == null ? const <Rect>[] : field._spelledIn(name);
    final code = useListenableSelector(seen, () => field._codeFrom(name));
    final holds = _holdsThings;
    final things = useListenableSelector(
      typing,
      () => _Things(holds ? field._thingsIn(name) : const []),
    ).all;
    final under = useListenableSelector(
      field._under,
      () => field._under.value?.name == name ? field._under.value?.thing : null,
    );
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
    final fields = field._fieldsOf(row, look, across);
    final taken = useListenableSelector(seen, () => field._takenHeard(name));
    // Where they stand is laid out for a screen reader alone.
    final links = _useIsHeard()
        ? field._linksOf(name)
        : const <({PagePlace from, String words, Rect at})>[];
    final drawn = Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned.fill(
          child: field.widget.bodyOf(
            row,
            look,
            across,
            isHeard: fields.isEmpty && taken == null,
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
        for (final (each, words) in fields.indexed)
          Positioned.fromRect(
            rect: words,
            child: _Field(field: field, name: name, each: each, hears: seen),
          ),
        for (final (:from, :words, :at) in links)
          Positioned.fromRect(
            rect: at,
            child: NoKeyStop(
              child: Semantics(
                container: true,
                link: true,
                label: words,
                onTap: () => field._typesFrom(from),
                child: const SizedBox.expand(),
              ),
            ),
          ),
        if (box != null)
          Positioned.fromRect(
            rect: box,
            child: NoKeyStop(
              child: _TaskBox(field: field, name: name, hears: seen),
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
        for (final (:thing, box: at, :isIn, :isAlone) in things) ...[
          if (isIn)
            Positioned.fromRect(
              rect: at,
              child: IgnorePointer(
                child: Semantics(
                  container: taken != null,
                  image: taken == null ? null : true,
                  selected: taken == null ? null : true,
                  focusable: taken == null ? null : true,
                  focused: taken?.hasKeys,
                  label: taken?.says,
                  child: CustomPaint(
                    key: PageField.ring,
                    painter: _Ring(palette.accent),
                  ),
                ),
              ),
            ),
          if (!_PageFieldState._isSmall(at))
            Positioned.fromRect(
              rect: at.deflate(_editInset),
              child: Align(
                alignment: Alignment.topRight,
                child: ShownFade(
                  shown: isAlone || under == thing,
                  child: _Edit(field, (name: name, thing: thing)),
                ),
              ),
            ),
        ],
        if (caret != null)
          Positioned.fromRect(
            key: PageField.caret,
            rect: caret.topLeft & Size(_wide, caret.height),
            child: _Caret(isLit: field._isLit, palette: palette),
          ),
        for (final (link, at) in [
          (field._fingers.start, handles.start),
          (field._fingers.end, handles.end),
        ])
          if (at != null)
            Positioned(
              left: at.dx,
              top: at.dy,
              child: CompositedTransformTarget(
                link: link,
                child: const SizedBox.shrink(),
              ),
            ),
      ],
    );
    if (code == null && !holds) return drawn;
    return MouseRegion(
      opaque: false,
      onEnter: (_) => isOver.value = true,
      onHover: !holds
          ? null
          : (event) {
              final on = things
                  .where((each) => each.box.contains(event.localPosition))
                  .firstOrNull
                  ?.thing;
              if (on != null) {
                field._under.value = (name: name, thing: on);
              } else if (under != null) {
                field._leaves((name: name, thing: under));
              }
            },
      onExit: (_) {
        isOver.value = false;
        if (under != null) field._leaves((name: name, thing: under));
      },
      child: drawn,
    );
  }

  /// Whether it draws a picture or a Mermaid drawing.
  bool get _holdsThings {
    if (look.drawsDiagram(row)) return !row.part.joins;
    return row.part.block.words.any(
      (words) => words.runs.any((run) => run.marks.picture != null),
    );
  }

  /// How far Edit stands in from the corner of a picture or a drawing.
  static const _editInset = 6.0;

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
    onPointerDown: (_) => field._isOnCorner = true,
    onPointerUp: (_) => field._isOnCorner = false,
    onPointerCancel: (_) => field._isOnCorner = false,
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

/// A picture or a drawing, and the name of the row that draws it.
typedef _OfRow = ({Object name, PageThing thing});

/// The things of a row, equal while each is drawn as it was.
@immutable
class _Things {
  const _Things(this.all);

  final List<({PageThing thing, Rect box, bool isIn, bool isAlone})> all;

  @override
  bool operator ==(Object other) =>
      other is _Things && listEquals(other.all, all);

  @override
  int get hashCode => Object.hashAll(all);
}

/// Edit of a picture or a drawing, which opens its lines.
class _Edit extends StatelessWidget {
  const _Edit(this.field, this.thing);

  final _PageFieldState field;
  final _OfRow thing;

  @override
  Widget build(BuildContext context) => Listener(
    onPointerDown: (_) => field._isOnCorner = true,
    onPointerUp: (_) => field._isOnCorner = false,
    onPointerCancel: (_) => field._isOnCorner = false,
    child: MouseRegion(
      cursor: SystemMouseCursors.click,
      child: Button(
        label: 'Edit',
        look: ButtonLook.edged,
        small: true,
        onPressed: () => field._openLines(thing.name, thing.thing),
      ),
    ),
  );
}

/// Edit of one too small to hold it ([_PageFieldState._small]): just over its ring, at
/// the ring's right corner, so that it covers none of the picture. It stands over the
/// page's rows, as a row has no room of its own there.
class _EditOver extends HookWidget {
  const _EditOver(this.field);

  final _PageFieldState field;

  @override
  Widget build(BuildContext context) {
    final _PageFieldState(:_typing, :_under) = field;
    final seen = useMemoized(() => Listenable.merge([_typing, _under]), [
      _typing,
      _under,
    ]);
    final small = useListenableSelector(seen, () => field._small);
    // It fades out where it stood.
    final last = useRef(small);
    if (small != null) last.value = small;
    final stands = last.value;
    return Flow(
      delegate: _OverRing(field, stands),
      children: [
        ShownFade(
          shown: small != null,
          child: stands == null
              ? const SizedBox.shrink()
              : MouseRegion(
                  onEnter: (_) => _under.value = stands,
                  onExit: (_) => field._leaves(stands),
                  child: Padding(
                    // The pointer goes from the picture to it over their gap.
                    padding: const EdgeInsets.only(bottom: _OverRing.gap),
                    child: _Edit(field, stands),
                  ),
                ),
        ),
      ],
    );
  }
}

/// Stands what's over the ring of [thing] where that is in the page's view as it's
/// painted; nowhere, out of that view.
class _OverRing extends FlowDelegate {
  _OverRing(this.field, this.thing)
    : super(
        repaint: Listenable.merge([
          field.widget.scroll,
          field._typing,
          field._where.look?.pictures,
        ]),
      );

  final _PageFieldState field;
  final _OfRow? thing;

  /// From the picture to Edit: its ring, and as much room past that as the ring leaves.
  static const gap = _ring + OwnRing.gap;
  static const _ring = OwnRing.gap + OwnRing.line;

  @override
  BoxConstraints getConstraintsForChild(int i, BoxConstraints constraints) =>
      constraints.loosen();

  @override
  void paintChildren(FlowPaintingContext context) {
    final thing = this.thing;
    if (thing == null) return;
    final row = field._where.placeOf(thing.name);
    final box = field._drawnAt(thing)?.shift(row?.topLeft ?? Offset.zero);
    if (row == null ||
        box == null ||
        box.bottom <= 0 ||
        box.top >= context.size.height) {
      return;
    }
    final Size(:width, :height) = context.getChildSize(0)!;
    context.paintChild(
      0,
      transform: Matrix4.translationValues(
        math.max(0, box.right + _ring - width),
        math.max(0, box.top - height),
        0,
      ),
    );
  }

  @override
  bool shouldRepaint(_OverRing old) => true;
}

/// The app's own ring round what it fills.
class _Ring extends CustomPainter {
  const _Ring(this.ink);

  final Color ink;

  @override
  void paint(Canvas canvas, Size size) => OwnRing.draw(
    canvas,
    OwnRing.cornersOf(size.height).toRRect(Offset.zero & size),
    ink,
  );

  @override
  bool shouldRepaint(_Ring old) => old.ink != ink;
}

/// Whether a screen reader, or what reads as one, is on.
bool _useIsHeard() {
  final isHeard = useState(SemanticsBinding.instance.semanticsEnabled);
  useEffect(() {
    void turned() => isHeard.value = SemanticsBinding.instance.semanticsEnabled;
    SemanticsBinding.instance.addSemanticsEnabledListener(turned);
    return () =>
        SemanticsBinding.instance.removeSemanticsEnabledListener(turned);
  }, const []);
  return isHeard.value;
}

/// The words [each] of the row [name] as a screen reader has them, a field you type
/// in: nothing of it is drawn, and no click is its. Its links stand beside it, as
/// Windows has a field hold nothing but its words (`ax_node.cc:1107`).
class _Field extends LeafRenderObjectWidget {
  const _Field({
    required this.field,
    required this.name,
    required this.each,
    required this.hears,
  });

  final _PageFieldState field;
  final Object name;
  final int each;

  /// Tells as the page, its caret or its keys move.
  final Listenable hears;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderField(this);

  @override
  void updateRenderObject(BuildContext context, _RenderField renderObject) =>
      renderObject.widget = this;
}

class _RenderField extends RenderBox {
  _RenderField(this._widget);

  _Field _widget;
  set widget(_Field widget) {
    if (attached && widget.hears != _widget.hears) {
      _widget.hears.removeListener(markNeedsSemanticsUpdate);
      widget.hears.addListener(markNeedsSemanticsUpdate);
    }
    _widget = widget;
    markNeedsSemanticsUpdate();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _widget.hears.addListener(markNeedsSemanticsUpdate);
  }

  @override
  void detach() {
    _widget.hears.removeListener(markNeedsSemanticsUpdate);
    super.detach();
  }

  @override
  bool get sizedByParent => true;

  @override
  Size computeDryLayout(BoxConstraints constraints) => constraints.biggest;

  @override
  void describeSemanticsConfiguration(SemanticsConfiguration config) {
    super.describeSemanticsConfiguration(config);
    final _Field(:field, :name, :each) = _widget;
    if (field.mounted) field._tellField(name, each, config);
  }
}

/// The box of the task that the row [name] begins: a click on it ticks it, and so
/// does a screen reader, which hears it by the task's words.
class _TaskBox extends HookWidget {
  const _TaskBox({
    required this.field,
    required this.name,
    required this.hears,
  });

  final _PageFieldState field;
  final Object name;
  final Listenable hears;

  @override
  Widget build(BuildContext context) {
    final (:words, :isTicked) = useListenableSelector(hears, () {
      final at = field._places[name];
      final row = at == null ? null : field._typing.rows[at];
      return (
        words: row?.fields.firstOrNull?.text ?? '',
        isTicked: row?.item?.checked ?? false,
      );
    });
    return Semantics(
      container: true,
      checked: isTicked,
      label: words,
      onTap: () {
        final at = field._places[name];
        if (at == null) return;
        field._do(
          () => field._typing.tick(field._typing.rows[at]),
          follows: false,
        );
      },
      child: const MouseRegion(cursor: SystemMouseCursors.click),
    );
  }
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
