import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../model/files.dart' show lineTextOf;
import '../model/review.dart';
import 'code_layout.dart';
import 'code_wrap.dart';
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

  /// The column up and down keep, as an editor's do: its place in its
  /// line, which the page keys keep, and how far across its row it stands
  /// as drawn, which the arrows keep; none until they move it.
  ({int offset, double across})? _goal;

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

  /// The words selected of a Markdown file's page in the code, which have no
  /// line for the cursor: Ctrl C copies them while there are any. None in a code
  /// that draws no page.
  String? Function()? words;

  /// Whether it selects anything.
  bool get selects => _anchor != null && _anchor != _at;

  /// Where the code reads from: told by the code as its cursor moves and
  /// as it scrolls.
  final where = ValueNotifier<CodeWhere?>(null);

  /// How tall the scopes the code keeps over its top stand, as last drawn
  /// (A298): the line it reads from stands under them, the line under the
  /// bar that Whole file keeps where it is (A360). None while none is kept.
  double keptOver = 0;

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

  /// Another text takes the place of the one its rows showed, as its file is
  /// written (A625): it stays on the line it's on, and its selection on the
  /// lines it runs from and to, each by what [now] says of its row: the row
  /// that line has by now, or, the line changed or gone, the one that stands
  /// in its place, where nothing of it is selected and it stands at the
  /// line's start. Its code is about to be drawn with that text, which tells
  /// who follows it.
  void textComes(({Object row, bool same}) Function(Object row) now) {
    ({CodeCaret at, bool same}) on(CodeCaret caret) => switch (now(caret.row)) {
      (:final row, same: true) => (
        at: (row: row, offset: caret.offset),
        same: true,
      ),
      (:final row, same: false) => (at: (row: row, offset: 0), same: false),
    };
    final at = _at, anchor = _anchor;
    if (at == null) return;
    final end = on(at);
    final start = anchor == null ? null : on(anchor);
    _at = end.at;
    _anchor = end.same && (start?.same ?? false) ? start!.at : null;
    if (!end.same) _goal = null;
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

  /// The lines a note at it stands on, as c writes one (A155's answer 8):
  /// its selection's while it has one, from the line that began on (L683),
  /// else its line; none with neither.
  CodeLines? linesIn(CodeLayout layout) {
    final at = _at;
    final to = at == null ? null : layout.indexOf(at.row);
    if (to == null) return null;
    final anchor = _anchor;
    final began = anchor == null ? to : layout.indexOf(anchor.row) ?? to;
    return linesOfRows(layout.rows, began, to);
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
  /// whole, its line break after it, as VS Code copies it. Each line is as its
  /// file's text reads it ([lineTextOf]), as Copy on the phone has it (A657).
  String? copiedIn(CodeLayout layout) {
    if (words?.call() case final words?) return words;
    final rows = layout.rows;
    final range = rangeIn(layout);
    if (range == null) {
      final index = _at == null ? null : layout.indexOf(_at!.row);
      if (index == null || rows[index] is! CodeLine) return null;
      return '${lineTextOf((rows[index] as CodeLine).line.text)}\n';
    }
    return [
      for (var index = range.first; index <= range.last; index++)
        if (rows[index] case final CodeLine row when readable(row))
          if (lineTextOf(row.line.text) case final text)
            text.substring(
              index == range.first
                  ? math.min(range.from.offset, text.length)
                  : 0,
              index == range.last
                  ? math.min(range.to.offset, text.length)
                  : text.length,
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
    int lineFrom(int index, int by) => _lineFrom(rows, index, by);
    CodeCaret on(int index, int offset) => _on(rows, index, offset);

    void upOrDown(int by) {
      final goal = _goal ?? (offset: at.offset, across: _acrossOf(layout, at));
      final to = lineFrom(index, by);
      put(
        to == index ? on(index, by < 0 ? 0 : text.length) : on(to, goal.offset),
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
        byRow(-1, layout, extend: extend);
      case LogicalKeyboardKey.arrowDown:
        byRow(1, layout, extend: extend);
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

  /// Moves it to the row drawn [by] one above or below, as a text box
  /// does: a wrapped line's rows each a row, the next line's first or the
  /// last line's last past them, at the place nearest the column it kept
  /// ([_goal]); past the first row or the last, to the code's start or its
  /// end. With [extend], its selection runs on. The code scrolls to keep
  /// it in sight.
  void byRow(int by, CodeLayout layout, {bool extend = false}) {
    final at = _at;
    if (at == null) return;
    final rows = layout.rows;
    final index = layout.indexOf(at.row);
    if (index == null || rows[index] is! CodeLine) return;
    final line = rows[index] as CodeLine;
    final goal = _goal ?? (offset: at.offset, across: _acrossOf(layout, at));
    final drawn = layout.rowsAt(line);
    final within = drawn.rowOf(at.offset);
    final CodeCaret to;
    if (within + by >= 0 && within + by < drawn.count) {
      to = _on(rows, index, _nearest(layout, line, within + by, goal.across));
    } else {
      final next = _lineFrom(rows, index, by);
      if (next == index) {
        to = _on(rows, index, by < 0 ? 0 : line.line.text.length);
      } else {
        final nextLine = rows[next] as CodeLine;
        final row = by < 0 ? layout.rowsAt(nextLine).count - 1 : 0;
        to = _on(rows, next, _nearest(layout, nextLine, row, goal.across));
      }
    }
    put(to, extend: extend, keepGoal: true, reveal: true);
    _goal = goal;
  }

  /// The readable line [by] lines on from [index] in [rows], as far as
  /// there are.
  static int _lineFrom(List<CodeRow> rows, int index, int by) {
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

  /// [offset] of the line at [index] of [rows]: never inside a character as
  /// it reads, as an emoji's two code units.
  static CodeCaret _on(List<CodeRow> rows, int index, int offset) {
    final row = rows[index] as CodeLine;
    return (row: row.id, offset: characterStartAt(row.line.text, offset));
  }

  /// How far across its row, as drawn, [at] stands: its row's indent under
  /// its line's, past its first, and the row's text before it.
  static double _acrossOf(CodeLayout layout, CodeCaret at) {
    final index = layout.indexOf(at.row);
    final row = index == null ? null : layout.rows[index];
    if (row is! CodeLine) return 0;
    final text = row.line.text;
    final drawn = layout.rowsAt(row);
    final within = drawn.rowOf(at.offset);
    final (from, _) = drawn.rangeOf(within, text);
    final offset = at.offset.clamp(from, text.length);
    return (within > 0 ? drawn.hang : 0) +
        widthIn(text.substring(from, offset), layout.wrap);
  }

  /// The place in [line]'s text nearest [across] on its row [within], as
  /// drawn: on that row, before its last character where a row follows
  /// it, so that it stands on that row, not the next.
  static int _nearest(
    CodeLayout layout,
    CodeLine line,
    int within,
    double across,
  ) {
    final text = line.line.text;
    final drawn = layout.rowsAt(line);
    final (from, to) = drawn.rangeOf(within, text);
    final last = within < drawn.count - 1 ? math.max(from, to - 1) : to;
    final along = across - (within > 0 ? drawn.hang : 0);
    final offset =
        from + offsetNear(text.substring(from, to), along, layout.wrap);
    return offset.clamp(from, last);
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
