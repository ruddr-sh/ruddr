import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../model/review.dart';
import 'code_layout.dart';
import 'review_code.dart';

// A cursor that reads (A152; review.md, *Round 4*: a click puts the cursor
// in the code; the arrows, Home, End and the page keys move it, Shift
// selects and Ctrl C copies; nothing edits, BRIEF §3): where it stands in
// the code's lines, by a line's row and a place in its text, what it
// selects from, and the keys that move it, the review's code and Files'
// alike.

/// A place in the code: a line's row, by its id ([CodeRow.id]), and the
/// place in its text, before its code unit [offset].
typedef CodeCaret = ({Object row, int offset});

/// Where the code reads from, for what follows it, as the path bar: the
/// cursor's line, else the line at the code's top; its file, the end it's
/// at and its number there, and where on it the cursor stands, none for
/// the top's.
typedef CodeWhere = ({ReviewFile file, CodeSide side, int line, int? offset});

/// The places of the symbol at the cursor, as its language's server marks
/// them in its file (S198): the file as it's named at [side], and each
/// place's line there.
typedef CodePlaces = ({String path, CodeSide side, List<CodePlace> places});

/// The cursor in a code view: where it stands, [at], and where its
/// selection starts, [anchor], none while nothing is selected; and where
/// the code reads from now ([where]), the cursor's line, or the top's.
class CodeCursor extends ChangeNotifier {
  CodeCaret? _at;
  CodeCaret? _anchor;

  /// The column up and down keep, as an editor's do; none until they move
  /// it.
  int? _goal;

  /// Whether a key moved it last, so that the code scrolls to keep it in
  /// sight; a click puts it where it shows already.
  var _keyMoved = false;

  /// Whether a key moved it since this was last asked.
  bool takeKeyMoved() {
    final moved = _keyMoved;
    _keyMoved = false;
    return moved;
  }

  CodeCaret? get at => _at;
  CodeCaret? get anchor => _anchor;

  /// Whether it selects anything.
  bool get selects => _anchor != null && _anchor != _at;

  /// Where the code reads from: told by the code as its cursor moves and
  /// as it scrolls.
  final where = ValueNotifier<CodeWhere?>(null);

  /// Puts it at [caret]; with [extend], its selection runs on from where it
  /// stood, else it selects nothing. With [reveal], the code scrolls to
  /// keep it in sight, as for a key that moved it: a text field's under the
  /// code, as a Markdown page's whole Markdown has (A268).
  void put(
    CodeCaret caret, {
    bool extend = false,
    bool keepGoal = false,
    bool reveal = false,
  }) {
    final anchor = extend ? _anchor ?? _at : null;
    if (!keepGoal) _goal = null;
    if (caret == _at && anchor == _anchor) return;
    _at = caret;
    _anchor = anchor;
    if (reveal) _keyMoved = true;
    notifyListeners();
  }

  /// It goes, as the code's rows do.
  void clear() {
    if (_at == null && _anchor == null) return;
    _at = _anchor = null;
    _goal = null;
    notifyListeners();
  }

  /// Its selection in [rows], from its earlier end to its later; none
  /// while it selects nothing, or an end has gone.
  ({CodeCaret from, CodeCaret to, int first, int last})? rangeIn(
    CodeLayout layout,
  ) {
    final at = _at, anchor = _anchor;
    if (at == null || anchor == null || at == anchor) return null;
    final a = layout.indexOf(at.row), b = layout.indexOf(anchor.row);
    if (a == null || b == null) return null;
    final atFirst = a < b || (a == b && at.offset < anchor.offset);
    return atFirst
        ? (from: at, to: anchor, first: a, last: b)
        : (from: anchor, to: at, first: b, last: a);
  }

  /// The part of row [index]'s line, [text], its selection holds, from and
  /// to, and whether it runs on past its end, onto the next line; none for
  /// none.
  ({int from, int to, bool past})? selectedOn(
    CodeLayout layout,
    int index,
    String text,
  ) {
    final range = rangeIn(layout);
    if (range == null || index < range.first || index > range.last) {
      return null;
    }
    final from = index == range.first ? range.from.offset : 0;
    final to = index == range.last ? range.to.offset : text.length;
    return (
      from: math.min(from, text.length),
      to: math.min(to, text.length),
      past: index < range.last,
    );
  }

  /// What Ctrl C copies of [layout]'s lines: its selection's text, a line
  /// break between its lines; with nothing selected, the cursor's line
  /// whole, its line break after it, as VS Code copies it.
  String? copiedIn(CodeLayout layout) {
    final rows = layout.rows;
    final range = rangeIn(layout);
    if (range == null) {
      final index = _at == null ? null : layout.indexOf(_at!.row);
      if (index == null || rows[index] is! CodeLine) return null;
      return '${(rows[index] as CodeLine).line.text}\n';
    }
    return [
      for (var index = range.first; index <= range.last; index++)
        if (rows[index] case final CodeLine row when readable(row))
          row.line.text.substring(
            index == range.first
                ? math.min(range.from.offset, row.line.text.length)
                : 0,
            index == range.last
                ? math.min(range.to.offset, row.line.text.length)
                : row.line.text.length,
          ),
    ].join('\n');
  }

  /// Whether [row] is a line the cursor stands on: one that shows, not
  /// folded away nor folded into its change's divider.
  static bool readable(CodeRow row) =>
      row is CodeLine && !row.divider && row.folding == null;

  /// Moves it as [event], a key, does, in [layout]'s lines, [page] lines a
  /// page: the arrows a character or a line, Home to its line's first word
  /// and then its start, End to its end, the page keys a page; with Shift
  /// held, its selection runs on. Ctrl C copies ([copiedIn]). Whether the
  /// key was its.
  bool keyed(KeyEvent event, CodeLayout layout, {required int page}) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) return false;
    final keyboard = HardwareKeyboard.instance;
    final key = event.logicalKey;
    final primary = defaultTargetPlatform == TargetPlatform.macOS
        ? keyboard.isMetaPressed
        : keyboard.isControlPressed;
    if (primary && key == LogicalKeyboardKey.keyC) {
      final copied = copiedIn(layout);
      if (copied == null) return false;
      Clipboard.setData(ClipboardData(text: copied));
      return true;
    }
    if (primary || keyboard.isAltPressed) return false;
    final at = _at;
    if (at == null) return false;
    final rows = layout.rows;
    final index = layout.indexOf(at.row);
    if (index == null || rows[index] is! CodeLine) return false;
    final text = (rows[index] as CodeLine).line.text;
    final extend = keyboard.isShiftPressed;

    /// The readable line [by] lines on from [index], as far as there are.
    int lineFrom(int index, int by) {
      var found = index;
      var left = by.abs();
      for (
        var each = index + by.sign;
        left > 0 && each >= 0 && each < rows.length;
        each += by.sign
      ) {
        if (!readable(rows[each])) continue;
        found = each;
        left--;
      }
      return found;
    }

    // Never inside a character as it reads, as an emoji's two code units.
    CodeCaret on(int index, int offset) {
      final row = rows[index] as CodeLine;
      return (row: row.id, offset: characterStartAt(row.line.text, offset));
    }

    void upOrDown(int by) {
      final goal = _goal ?? at.offset;
      final to = lineFrom(index, by);
      put(
        to == index ? on(index, by < 0 ? 0 : text.length) : on(to, goal),
        extend: extend,
        keepGoal: true,
      );
      _goal = goal;
    }

    _keyMoved = true;
    switch (key) {
      case LogicalKeyboardKey.arrowLeft:
        if (at.offset > 0) {
          put(on(index, characterBefore(text, at.offset)), extend: extend);
        } else if (lineFrom(index, -1) case final up when up != index) {
          final row = rows[up] as CodeLine;
          put(on(up, row.line.text.length), extend: extend);
        }
      case LogicalKeyboardKey.arrowRight:
        if (at.offset < text.length) {
          put(on(index, characterAfter(text, at.offset)), extend: extend);
        } else if (lineFrom(index, 1) case final down when down != index) {
          put(on(down, 0), extend: extend);
        }
      case LogicalKeyboardKey.arrowUp:
        upOrDown(-1);
      case LogicalKeyboardKey.arrowDown:
        upOrDown(1);
      case LogicalKeyboardKey.pageUp:
        upOrDown(-page);
      case LogicalKeyboardKey.pageDown:
        upOrDown(page);
      case LogicalKeyboardKey.home:
        final words = text.length - text.trimLeft().length;
        put(on(index, at.offset == words ? 0 : words), extend: extend);
      case LogicalKeyboardKey.end:
        put(on(index, text.length), extend: extend);
      default:
        _keyMoved = false;
        return false;
    }
    return true;
  }

  @override
  void dispose() {
    where.dispose();
    super.dispose();
  }
}

/// Where the character [offset] stands in, in [text], starts: the places
/// between [text]'s characters as one reads them, its grapheme clusters,
/// so that an emoji's code units, or a letter and its accent, move and
/// copy as one. [offset] itself between two, and the text's end past it.
int characterStartAt(String text, int offset) {
  if (offset >= text.length) return text.length;
  var at = 0;
  for (final character in text.characters) {
    final next = at + character.length;
    if (next > offset) return at;
    at = next;
  }
  return text.length;
}

/// The place between [text]'s characters before [offset], one character
/// back ([characterStartAt]).
int characterBefore(String text, int offset) {
  var before = 0;
  var at = 0;
  for (final character in text.characters) {
    if (at >= offset) break;
    before = at;
    at += character.length;
  }
  return before;
}

/// The place between [text]'s characters after [offset], one character
/// on ([characterStartAt]).
int characterAfter(String text, int offset) {
  var at = 0;
  for (final character in text.characters) {
    at += character.length;
    if (at > offset) return at;
  }
  return text.length;
}
