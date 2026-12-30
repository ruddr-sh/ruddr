import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import 'markdown_edits.dart';
import 'page_edits.dart';
import 'page_marks.dart';
import 'page_text.dart';

// The page you type in, with no window: its text, what's selected of it, and what
// each key does there (docs.md, *You type into the page*; A757). A key, a click
// and a screen reader make the same calls, and each says what it did ([PageDid]).

/// The page's text at one moment, what's selected of it, from [base] to [extent],
/// the caret's, and the blank lines you [made], each of which has a row. With
/// [ends], the caret stands at the end of the line over its letter's, where one
/// goes on under it with no room between them.
@immutable
final class PageTyped {
  const PageTyped(
    this.text,
    this.base,
    this.extent, {
    this.ends = false,
    this.made = const {},
  });

  final String text;
  final PagePlace base;
  final PagePlace extent;
  final bool ends;
  final Set<int> made;

  @override
  bool operator ==(Object other) =>
      other is PageTyped &&
      other.text == text &&
      other.base == base &&
      other.extent == extent &&
      other.ends == ends &&
      setEquals(other.made, made);

  @override
  int get hashCode => Object.hash(text, base, extent, ends, made.length);
}

/// A Markdown page you type in, over your changes to it ([MarkdownEdits]), whose
/// version it starts from.
class PageTyping extends ValueNotifier<PageTyped> {
  PageTyping(MarkdownEdits edits, {this.mdx = false, this.draws})
    : _edits = edits,
      _page = PageText(edits.text, mdx: mdx),
      super(
        PageTyped(
          edits.text,
          const PagePlace.written(0),
          const PagePlace.written(0),
        ),
      ) {
    _closed = _closedFor(null);
    _rows = _page.rowsWith(const {}, closed: _closed);
    _names = [for (final _ in _rows) _named++];
    final first = _rows.expand((row) => row.fields).firstOrNull;
    final at = first?.placeAt(0) ?? const PagePlace.written(0);
    value = PageTyped(edits.text, at, at);
  }

  final bool mdx;

  /// Whether a Mermaid block of these words is drawn, as the page draws it; with none,
  /// each stands as its lines.
  final bool Function(String words)? draws;

  /// The Mermaid blocks you don't write in, and whether each is drawn
  /// ([PageText.rowsWith]): the caret goes past one that is, as past a picture.
  Map<Object, bool> _closed = const {};

  /// Those with [now] selected, or with none of the page: all but one that an end of
  /// that is in.
  Map<Object, bool> _closedFor(PageTyped? now) {
    final draws = this.draws;
    if (draws == null) return const {};
    bool isIn(PagePlace place, List<TypedRow> rows) =>
        rows.any((row) => row.fields.any((field) => field.has(place)));
    return {
      for (final MapEntry(key: code, value: (:words, :rows))
          in _page.diagrams.entries)
        if (now == null || !isIn(now.base, rows) && !isIn(now.extent, rows))
          code: draws(words),
    };
  }

  /// Your changes, with all you've typed.
  MarkdownEdits get edits => _edits;
  MarkdownEdits _edits;

  /// A save's answer, or another version's text with your changes on top of it:
  /// the caret stays where it stands in what's the same.
  set edits(MarkdownEdits value) {
    _edits = value;
    final text = value.text;
    if (text != _page.text) {
      final was = this.value;
      final (:start, :end) = changedIn(was.text, text);
      final by = text.length - was.text.length;
      PagePlace moved(PagePlace at) => at.offset <= start
          ? at
          : at.offset >= was.text.length - end
          ? PagePlace(at.offset + by, cell: at.cell)
          : PagePlace.written(start);
      this.value = PageTyped(
        text,
        moved(was.base),
        moved(was.extent),
        made: _madeIn(was, text),
      );
    } else {
      notifyListeners();
    }
  }

  PageText get page => _page;
  PageText _page;

  /// The page's rows, and what names each, the same for as long as it stands,
  /// whatever you type over it.
  List<TypedRow> get rows => _rows;
  late List<TypedRow> _rows;
  List<Object> get names => _names;
  late List<Object> _names;
  var _named = 0;

  /// How what's typed next is marked, where that isn't as the letter before the
  /// caret: Ctrl+B with nothing selected, or a space typed at a bold's end.
  Emphasis? get next => _next;
  Emphasis? _next;

  @override
  set value(PageTyped now) {
    final text = now.text;
    final was = _page;
    if (text != was.text) {
      _page = PageText(text, mdx: mdx, before: was);
      _edits = _edits.typed(text);
    }
    // The columns of a table and the ground of a code block you typed in settle as
    // you leave it.
    _page = _page.settled(but: _page.placeOf(now.extent.offset)?.$1.card);
    final closed = _closedFor(now);
    if (identical(_page, was) &&
        setEquals(now.made, value.made) &&
        mapEquals(closed, _closed)) {
      super.value = now;
      return;
    }
    _closed = closed;
    final rows = _page.rowsWith(now.made, closed: closed);
    _names = _namesOf(rows);
    _rows = rows;
    super.value = now;
  }

  /// What names each of [rows]: at the head of the page and at its foot, those
  /// drawn as they were keep theirs; between the two, they keep them in order,
  /// and those that came have their own.
  List<Object> _namesOf(List<TypedRow> rows) {
    final olds = _rows;
    bool isSame(TypedRow row, TypedRow old) =>
        row.isMade == old.isMade &&
        (identical(row.part, old.part) || row.part.drawnAs(old.part));
    final least = math.min(rows.length, olds.length);
    var head = 0;
    while (head < least && isSame(rows[head], olds[head])) {
      head++;
    }
    var foot = 0;
    while (foot < least - head &&
        isSame(rows[rows.length - 1 - foot], olds[olds.length - 1 - foot])) {
      foot++;
    }
    final kept = olds.length - foot;
    return [
      for (var at = 0; at < rows.length; at++)
        if (at >= rows.length - foot)
          _names[at - rows.length + olds.length]
        else if (at < kept)
          _names[at]
        else
          _named++,
    ];
  }

  // Where the caret is.

  /// Whether anything of the file is selected: nothing stands between two cells
  /// that it leaves out.
  bool get selects => value.base.offset != value.extent.offset;
  ({PagePlace from, PagePlace to}) get selected {
    final PageTyped(:base, :extent) = value;
    return base.compareTo(extent) <= 0
        ? (from: base, to: extent)
        : (from: extent, to: base);
  }

  TypedCaret get caret => caretAt(value.extent);

  /// What a caret at [place] stands in; the nearest before it, for one in no row's
  /// words.
  TypedCaret caretAt(PagePlace place) {
    final PagePlace(:offset) = place;
    final line = _page.lineOf(offset);
    (int, int)? near;
    for (final (at, row) in _rows.indexed) {
      if (near != null && row.first > line) break;
      // One over it is asked for none of its letters' places.
      if (row.last < line) {
        if (row.fields.isNotEmpty) near = (at, row.fields.length - 1);
        continue;
      }
      final isOn = row.first <= line;
      final isOwn = row.fields.any((field) => field.has(place));
      for (final (each, field) in row.fields.indexed) {
        if (isOn && (isOwn ? field.has(place) : field.holds(offset))) {
          return TypedCaret(_page, _rows, at, each, field.shownAt(offset));
        }
        if (near == null || field.fileAt(0) <= offset) near = (at, each);
      }
    }
    final (at, each) = near!;
    return TypedCaret(
      _page,
      _rows,
      at,
      each,
      _rows[at].fields[each].shownAt(offset),
    );
  }

  /// The place a letter on from the caret's, or [back]: into the row beside at an
  /// end of its words.
  PagePlace beside({required bool back}) {
    final TypedCaret(:at, :each, :field, :letter) = caret;
    if (letter != (back ? 0 : field.length)) {
      return field.placeAt(back ? field.before(letter) : field.after(letter));
    }
    final by = back ? -1 : 1;
    var row = at;
    var next = each + by;
    while (next < 0 || next >= _rows[row].fields.length) {
      row += by;
      if (row < 0 || row >= _rows.length) return value.extent;
      next = back ? _rows[row].fields.length - 1 : 0;
    }
    final beside = _rows[row].fields[next];
    return beside.placeAt(back ? beside.length : 0);
  }

  /// Puts the caret at [place], or, with [extend], takes what's selected there.
  void moveTo(PagePlace place, {bool extend = false, bool ends = false}) =>
      select(extend ? value.base : place, place, ends: ends);

  /// Has the caret stand at the first words on the file's [line], from 1, or on the
  /// nearest after it that has some.
  void moveToLine(int line) {
    for (final row in _rows) {
      if (row.last < line || row.fields.isEmpty) continue;
      return moveTo(row.fields.first.placeAt(0));
    }
  }

  void select(PagePlace base, PagePlace extent, {bool ends = false}) {
    _next = null;
    value = PageTyped(value.text, base, extent, ends: ends, made: value.made);
  }

  void selectAll() =>
      select(const PagePlace.written(0), PagePlace.written(value.text.length));

  /// What's selected, as Markdown; null for nothing.
  String? get copied {
    final (:from, :to) = selected;
    return selects ? markdownOf(_page, from.offset, to.offset) : null;
  }

  // What a key does.

  /// [put] typed, or pasted, at the caret or in the place of what's selected.
  PageDid? type(String put) {
    final (from: PagePlace(offset: from), to: PagePlace(offset: to)) = selected;
    if (!selects && caret.row.isShut) return null;
    if (put.isEmpty) return selects ? _make(cut(_page, from, to)) : null;
    if (!selects) {
      if (put == '`') {
        if (_fenced(from) case final made?) return _make(made);
      }
      final next = _nextAfter(put);
      final into = caret.field.isLeftOut ? filled(caret) : null;
      final did = _make(
        into == null
            ? _typed(_page, from, put, _next)
            : _typed(
                PageText(into.text, mdx: mdx, before: _page),
                into.extent.offset,
                put,
                _next,
              ),
      );
      _next = next;
      return did;
    }
    if (retyped(_page, from, to, put) case final made?) return _make(made);
    final gone = cut(_page, from, to);
    return _make(
      _typed(
        PageText(gone.text, mdx: mdx, before: _page),
        gone.extent.offset,
        put,
      ),
    );
  }

  /// The letters from [first] up to [last] of the caret's words replaced by
  /// [put]: what a keyboard that spells a letter in several goes says.
  PageDid? retype(int first, int last, String put) {
    final field = caret.field;
    if (first < last) {
      final next = _next;
      value = PageTyped(
        value.text,
        PagePlace.written(field.fromOf(first)),
        PagePlace.written(field.toOf(last - 1)),
        made: value.made,
      );
      _next = next;
    }
    return type(put);
  }

  static Typed _typed(PageText page, int at, String put, [Emphasis? next]) {
    if (typedAt(page, at, put, next) case final made?) return made;
    final row = page.placeOf(at)?.$1;
    final own = row == null ? put : writtenIn(row, put);
    return Typed.written(page.text.replaceRange(at, at, own), at + own.length);
  }

  /// A line's third `, which starts a code block: closed at once, so that what's
  /// under it stays as it was.
  Typed? _fenced(int at) {
    final line = _page.lineOf(at);
    if (at != _page.endOf(line)) return null;
    if (_page.placeOf(at)?.$1.kind != TypedKind.words) return null;
    final lead = _twoTicks.firstMatch(_page.lineAt(line))?[1];
    if (lead == null) return null;
    return Typed.written(
      _page.text.replaceRange(at, at, '`\n$lead\n$lead```'),
      at + 2 + lead.length,
      did: PageDid.code,
    );
  }

  static final _twoTicks = RegExp(r'^((?:[ \t]|>)*)``$');

  /// How what's typed after [put], typed at the caret, is marked: a space at the
  /// end of a bold stands outside it, and the word after it goes on bold.
  Emphasis? _nextAfter(String put) {
    if (put.trim().isNotEmpty) return null;
    if (_next case final next?) return next;
    final TypedCaret(:field, :letter) = caret;
    if (letter == 0 ||
        isPast(field, value.extent.offset) ||
        _page.marksAt(field, letter).isEmpty) {
      return null;
    }
    final own = emphasisOf(field.marksOf(letter - 1));
    return own == plainWords ? null : own;
  }

  /// Enter, or, [soft], Shift+Enter.
  PageDid? enter({bool soft = false}) {
    if (selects) type('');
    final at = caret;
    final TypedCaret(:field, :letter, :offset) = at;
    return _make(
      parted(_page, offset, entered(at, isSoft: soft)),
      // Words that all go down leave a row over them.
      left: !soft && letter == 0 && field.length > 0
          ? _page.lineOf(offset)
          : null,
    );
  }

  /// Tab, or, [back], Shift+Tab.
  PageDid? tab({bool back = false}) => _make(tabbed(caret, isBack: back));

  /// Whether [tab] does anything where the caret is.
  bool tabs({bool back = false}) {
    final Typed(:text, :base, :extent) = tabbed(caret, isBack: back);
    return text != value.text || base != value.extent || extent != value.extent;
  }

  /// Backspace, or, [forward], Delete: what's selected, else the letter you see
  /// beside the caret.
  PageDid? erase({bool forward = false}) {
    if (selects) return type('');
    final TypedCaret(:row, :field, :letter) = caret;
    if (row.isShut && (forward ? letter == 0 : letter > 0)) return null;
    if (forward ? letter < field.length : letter > 0) {
      final first = forward ? letter : field.before(letter);
      final end = forward ? field.after(letter) : letter;
      return _make(cut(_page, field.fromOf(first), field.toOf(end - 1)));
    }
    final made = forward ? erasedAfter(caret) : erasedBefore(caret);
    return made == null ? null : _make(made);
  }

  /// What's selected, else all from the caret to [place].
  PageDid? eraseTo(PagePlace place) {
    if (selects) return type('');
    final (at, offset) = (value.extent.offset, place.offset);
    if (offset == at) return null;
    return _make(cut(_page, math.min(offset, at), math.max(offset, at)));
  }

  /// Ctrl+B, or Ctrl+I where not [bold]: what's selected, or what's typed next.
  PageDid? mark({required bool bold}) {
    if (selects) {
      final (:from, :to) = selected;
      final made = toggled(_page, from.offset, to.offset, isBold: bold);
      return made == null ? null : _make(made);
    }
    final TypedCaret(:field, :letter) = caret;
    final own =
        _next ??
        (field.length == 0
            ? plainWords
            : emphasisOf(field.marksOf(math.max(0, letter - 1))));
    final next = _next = (
      bold: bold ? !own.bold : own.bold,
      italic: bold ? own.italic : !own.italic,
      struck: own.struck,
    );
    notifyListeners();
    return switch (bold) {
      true => next.bold ? PageDid.bold : PageDid.notBold,
      false => next.italic ? PageDid.italic : PageDid.notItalic,
    };
  }

  /// A click on [row]'s task's box, which moves neither the caret nor the page.
  PageDid? tick(TypedRow row) {
    final made = ticked(_page, row);
    if (made == null) return null;
    value = PageTyped(
      made.text,
      value.base,
      value.extent,
      ends: value.ends,
      made: value.made,
    );
    return made.did;
  }

  /// [language] said by [row]'s code block's fence, in the place of its own: it
  /// moves neither the caret nor the page.
  void colourAs(TypedRow row, String language) {
    final at = languageAt(_page, row);
    if (at == null) return;
    final (:from, :to) = at;
    final text = _page.text.replaceRange(from, to, language);
    final by = text.length - _page.text.length;
    PagePlace moved(PagePlace at) => at.offset >= to
        ? PagePlace(at.offset + by, cell: at.cell)
        : at.offset > from
        ? PagePlace.written(from)
        : at;
    value = PageTyped(
      text,
      moved(value.base),
      moved(value.extent),
      ends: value.ends,
      made: _madeIn(value, text),
    );
  }

  /// [left] is a line that all its words left, whose row stays.
  PageDid? _make(Typed made, {int? left}) {
    _next = null;
    value = PageTyped(
      made.text,
      made.base,
      made.extent,
      made: _madeIn(value, made.text, caret: made.extent.offset, left: left),
    );
    return made.did;
  }

  /// The blank lines you made that [text] still has, [was] the one before it; and
  /// of those the caret stands on, or that all its words [left], each that is one.
  static Set<int> _madeIn(PageTyped was, String text, {int? caret, int? left}) {
    final now = TextLines(text);
    final own = {
      for (final line in [if (caret != null) now.lineOf(caret), ?left])
        if (PageText.isBlankLine(now.lineAt(line))) line,
    };
    if (text == was.text || was.made.isEmpty) return {...was.made, ...own};
    final old = TextLines(was.text);
    final (:start, :end) = changedIn(was.text, text);
    final by = now.starts.length - old.starts.length;
    return {
      for (final line in was.made)
        if (old.endOf(line) <= start)
          line
        else if (old.starts[line - 1] >= was.text.length - end)
          line + by,
      ...own,
    };
  }
}
