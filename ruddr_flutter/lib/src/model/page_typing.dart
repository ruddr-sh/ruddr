import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:ruddr_client/markdown_file.dart' show FileLines, MarkdownCode;

import 'markdown_edits.dart';
import 'page_edits.dart';
import 'page_marks.dart';
import 'page_text.dart';

// The page you type in, with no window: its text, what's selected of it, and what
// each key does there (docs.md, *You type into the page*; A757). A key, a click
// and a screen reader make the same calls, and each says what it did ([PageDid]).

/// The page's text at one moment, what's selected of it, from [base] to [extent],
/// the caret's, the blank lines you [made], each of which has a row, and the lines you
/// [opened] to write a picture in as the file has it, until the caret leaves them. With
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
    this.opened,
  });

  final String text;
  final PagePlace base;
  final PagePlace extent;
  final bool ends;
  final Set<int> made;

  /// A drawing's are open while the caret is in them, with none here (A760).
  final PageOpened? opened;

  @override
  bool operator ==(Object other) =>
      other is PageTyped &&
      other.text == text &&
      other.base == base &&
      other.extent == extent &&
      other.ends == ends &&
      setEquals(other.made, made) &&
      other.opened == opened;

  @override
  int get hashCode =>
      Object.hash(text, base, extent, ends, made.length, opened);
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

  /// The lines that [now] has opened, with all of the blocks they've come to reach
  /// into; none once both of its ends are elsewhere.
  PageOpened? _openIn(PageTyped now) {
    if (now.opened case (:final lines, :final held)?) {
      final whole = _page.wholeLines(lines);
      if (!_isOn(whole, now.base) && !_isOn(whole, now.extent)) return null;
      return (
        lines: whole,
        held: (
          was: held.was,
          most: math.max(held.most, _page.longestIn(whole)),
        ),
      );
    }
    return null;
  }

  bool _isOn(FileLines lines, PagePlace place) {
    final line = _page.lineOf(place.offset);
    return line >= lines.first && line <= lines.last;
  }

  /// The lines opened as they are in [text], what the page becomes; none where what
  /// changes goes out of them.
  PageOpened? _openedAs(String text) {
    final opened = value.opened;
    if (opened == null || text == value.text) return opened;
    final was = _page;
    final now = _pageOf(text);
    final (:start, :end) = now.since!;
    final (from, to) = (was.lineOf(start), was.lineOf(was.text.length - end));
    final (lines: (:first, :last), :held) = opened;
    if (from > last) return opened;
    final by = now.starts.length - was.starts.length;
    if (to < first) {
      return (lines: (first: first + by, last: last + by), held: held);
    }
    if (from < first || to > last) return null;
    return (lines: (first: first, last: last + by), held: held);
  }

  /// Your changes, with all you've typed.
  MarkdownEdits get edits => _edits;
  MarkdownEdits _edits;

  /// A save's answer, or another version's text with your changes on top of it:
  /// the caret stays where it stands in what's the same.
  set edits(MarkdownEdits value) {
    final text = value.text;
    if (text != _page.text) {
      final was = this.value;
      final (:start, :end) = _pageOf(text).since!;
      final by = text.length - was.text.length;
      PagePlace moved(PagePlace at) => at.offset <= start
          ? at
          : at.offset >= was.text.length - end
          ? PagePlace(at.offset + by, cell: at.cell)
          : PagePlace.written(start);
      _becomes(
        PageTyped(
          text,
          moved(was.base),
          moved(was.extent),
          made: _madeIn(text),
          opened: _openedAs(text),
        ),
        edits: value,
      );
    } else {
      _edits = value;
      notifyListeners();
    }
  }

  PageText get page => _page;
  PageText _page;

  /// The page that [text], what's about to be, makes: read once, as the key that makes
  /// it asks where its lines stand before the page is that one.
  PageText _pageOf(String text) => switch (_coming) {
    final next? when identical(next.text, text) => next,
    _ => _coming = PageText(text, mdx: mdx, before: _page),
  };
  PageText? _coming;

  /// The page's rows, and what names each, the same for as long as it stands,
  /// whatever you type over it: the same list of names while no row comes or goes.
  TypedRows get rows => _rows;
  late TypedRows _rows;
  List<Object> get names => _names;
  late List<Object> _names;
  var _named = 0;

  /// How what's typed next is marked, where that isn't as the letter before the
  /// caret: Ctrl+B with nothing selected, or a space typed at a bold's end.
  Emphasis? get next => _next;
  Emphasis? _next;

  @override
  set value(PageTyped now) => _becomes(now);

  /// You typed [now], or another's text came under it, with your changes on it, the
  /// [edits].
  void _becomes(PageTyped now, {MarkdownEdits? edits}) {
    final text = now.text;
    final was = _page;
    if (text != was.text) {
      _page = _pageOf(text);
      _edits = edits ?? _editsFrom(was);
    }
    _coming = null;
    // The columns of a table and the ground of a code block you typed in settle as
    // you leave it.
    _page = _page.settled(but: _page.placeOf(now.extent.offset)?.$1.card);
    final closed = _closedFor(now);
    final opened = _openIn(now);
    if (!identical(_page, was) ||
        !setEquals(now.made, value.made) ||
        !mapEquals(closed, _closed) ||
        opened != value.opened) {
      _closed = closed;
      _takesRows(now.made, opened);
    }
    super.value = _shown(now, opened);
  }

  /// Your changes, with what you typed since the page was [was].
  MarkdownEdits _editsFrom(PageText was) {
    final page = _page;
    if (page.text.isEmpty) return _edits.typed('');
    final (:start, :end) = page.since!;
    final last = page.lineOf(page.text.length - end);
    return _edits.retyped(
      was.lineOf(start),
      was.lineOf(was.text.length - end),
      [
        for (var line = page.lineOf(start); line <= last; line++)
          page.lineAt(line),
      ],
    );
  }

  void _takesRows(Set<int> made, PageOpened? opened) {
    final rows = _page.rowsWith(made, closed: _closed, opened: opened);
    _names = _namesOf(rows);
    _rows = rows;
  }

  // One thing drawn in place of what the file writes for it (A760).

  /// [now], its lines [opened]. A caret where the page draws a picture or a drawing
  /// would be seen nowhere, and what's typed would go in what the file writes for it:
  /// that one is taken whole instead.
  PageTyped _shown(PageTyped now, PageOpened? opened) {
    final PageTyped(:text, :base, :extent, :ends, :made) = now;
    final on = base.offset == extent.offset ? _thingOn(extent.offset) : null;
    if (on == null && opened == now.opened) return now;
    return PageTyped(
      text,
      on == null ? base : PagePlace.written(on.thing.from),
      on == null ? extent : PagePlace.written(on.thing.to),
      ends: ends && on == null,
      made: made,
      opened: opened,
    );
  }

  /// The thing that the page draws where the file has [offset], and its row, where no
  /// caret can be seen: at the edges of one that stands alone too.
  ({int at, PageThing thing})? _thingOn(int offset) {
    final line = _page.lineOf(offset);
    // A drawing's fences stand over its first line and under its last.
    for (var at = _rows.endingFrom(line - 1); at < _rows.length; at++) {
      final row = _rows[at];
      if (row.first > line + 1) return null;
      for (final thing in _page.thingsOf(row)) {
        final (:from, :to, each: _, :first) = thing;
        if (first == null
            ? from <= offset && offset <= to
            : from < offset && offset < to) {
          return (at: at, thing: thing);
        }
      }
    }
    return null;
  }

  /// The one that stands alone where the caret's end of what's selected is.
  ({int at, PageThing thing})? get _caretOn =>
      switch (_thingOn(value.extent.offset)) {
        final on? when on.thing.first == null => on,
        _ => null,
      };

  /// Whether the caret's end of what's selected is at a picture or a drawing that
  /// stands alone, with no letter there to go on from.
  bool get isOnThing => _caretOn != null;

  /// The thing selected, whole and alone, and the row that draws it; null for
  /// anything else.
  ({int at, PageThing thing})? get taken {
    if (identical(_takenFor, value)) return _taken;
    _takenFor = value;
    return _taken = selects ? _thingFrom(selected) : null;
  }

  PageTyped? _takenFor;
  ({int at, PageThing thing})? _taken;

  ({int at, PageThing thing})? _thingFrom(
    ({PagePlace from, PagePlace to}) all,
  ) {
    final (from: PagePlace(offset: from), to: PagePlace(offset: to)) = all;
    final line = _page.lineOf(from);
    for (var at = _rows.endingFrom(line); at < _rows.length; at++) {
      final row = _rows[at];
      // The first of a drawing's lines stands under its fence.
      if (row.first > line + 1) return null;
      for (final thing in _page.thingsOf(row)) {
        if (thing.from == from && thing.to == to) return (at: at, thing: thing);
      }
    }
    return null;
  }

  /// That one, where its row has no other words, so that no caret stands beside it.
  ({int at, PageThing thing})? get takenAlone => switch (taken) {
    final taken? when taken.thing.first == null => taken,
    _ => null,
  };

  /// Opens the lines that the file writes [thing] of the row [at] on, to type in them
  /// as they are until the caret leaves them: a drawing's as the code block they are,
  /// the caret in its first, and any other's the caret before it.
  void open(int at, PageThing thing) {
    final row = _rows[at];
    if (row.isDiagram) {
      final lines = _page.diagrams[row.card]?.rows ?? const [];
      final first = lines.expand((line) => line.fields).firstOrNull;
      if (first != null) moveTo(first.placeAt(0));
      return;
    }
    final lines = _page.wholeLines((first: row.first, last: row.last));
    final to = PagePlace.written(thing.from);
    _next = null;
    value = PageTyped(
      value.text,
      to,
      to,
      made: value.made,
      opened: (lines: lines, held: _page.heldAt(lines)),
    );
  }

  /// Leaves the lines you opened, as Escape does: what they write is drawn again, and
  /// selected whole; with nothing of theirs to draw, the caret goes on from them.
  /// Whether it was in any.
  bool leave() {
    final row = caret.row;
    if (row.isOpened) {
      shut();
      return true;
    }
    final code = row.card;
    final draws = this.draws;
    if (!row.asLines || draws == null || code is! MarkdownCode) return false;
    if (draws(_page.diagrams[code]?.words ?? '')) {
      final (:from, :to, each: _, first: _) = _page.thingOn((
        first: code.lines.first + row.lineBy,
        last: code.lines.last + row.lineBy,
      ));
      select(PagePlace.written(from), PagePlace.written(to));
      return true;
    }
    final at = caret.at;
    bool isElse(TypedRow row) =>
        row.fields.isNotEmpty && !identical(row.card, code);
    if (_rows.skip(at).where(isElse).firstOrNull case final under?) {
      moveTo(under.fields.first.placeAt(0));
    } else if (_rows.take(at).where(isElse).lastOrNull case final over?) {
      moveTo(over.fields.last.placeAt(over.fields.last.length));
    }
    return true;
  }

  /// Draws again what the lines you opened write: what's selected in them is selected
  /// as the page draws it, a picture whole, and the caret stands at the letter it was
  /// at, or takes the picture it was on.
  void shut() {
    if (value.opened == null) return;
    final (:from, :to) = selected;
    _takesRows(value.made, null);
    final (start, end) = (_drawnAt(from.offset), _drawnAt(to.offset));
    _next = null;
    value = PageTyped(value.text, start.from, end.to, made: value.made);
  }

  /// Where the page shows what the file has at [offset], anywhere in what it writes for
  /// it: a letter's place, or the ends of the picture there.
  ({PagePlace from, PagePlace to}) _drawnAt(int offset) {
    final line = _page.lineOf(offset);
    for (var at = _rows.endingFrom(line); at < _rows.length; at++) {
      final row = _rows[at];
      if (row.first > line) break;
      for (final (:from, :to, each: _, first: _) in _page.thingsOf(row)) {
        if (from <= offset && offset <= to) {
          return (from: PagePlace.written(from), to: PagePlace.written(to));
        }
      }
    }
    final TypedCaret(:field, :letter) = caretAt(PagePlace.written(offset));
    final place = field.placeAt(letter);
    return (from: place, to: place);
  }

  /// Whether both ends of what's selected are in the lines you opened, which are typed
  /// in as the file has them.
  bool get _isRaw => switch (value.opened) {
    (:final lines, held: _)? =>
      _isOn(lines, value.base) && _isOn(lines, value.extent),
    null => false,
  };

  /// [put] in the place of the file's from [from] up to [to], as it is: in the lines you
  /// opened, which have as many more or fewer as it brings.
  PageDid? _raw(int from, int to, String put) {
    final text = _page.text;
    int breaksIn(String words) => '\n'.allMatches(words).length;
    final by = breaksIn(put) - breaksIn(text.substring(from, to));
    return _make(
      Typed.written(text.replaceRange(from, to, put), from + put.length),
      opened: switch (value.opened) {
        (lines: (:final first, :final last), :final held)? => (
          lines: (first: first, last: last + by),
          held: held,
        ),
        null => null,
      },
    );
  }

  static final _lead = RegExp(r'^[ \t>]*');

  /// What names each of [rows]: at the head of the page and at its foot, those
  /// drawn as they were keep theirs; between the two, they keep them in order,
  /// and those that came have their own. With as many as there were, that's all of
  /// them.
  List<Object> _namesOf(TypedRows rows) {
    if (rows.length == _rows.length) return _names;
    final olds = _rows;
    bool isSame(TypedRow row, TypedRow old) =>
        row.isMade == old.isMade &&
        (identical(row.part, old.part) || row.part.drawnAs(old.part));
    var (from: head, :to, :was) = rows.since(olds);
    while (head < math.min(to, was) && isSame(rows[head], olds[head])) {
      head++;
    }
    while (math.min(to, was) > head && isSame(rows[to - 1], olds[was - 1])) {
      to--;
      was--;
    }
    return [
      ..._names.getRange(0, math.min(to, was)),
      for (var came = was; came < to; came++) _named++,
      ..._names.getRange(was, _names.length),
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
    final first = _rows.endingFrom(line);
    (int, int)? near;
    for (var at = first - 1; at >= 0 && near == null; at--) {
      final fields = _rows[at].fields;
      if (fields.isNotEmpty) near = (at, fields.length - 1);
    }
    for (var at = first; at < _rows.length; at++) {
      final row = _rows[at];
      if (near != null && row.first > line) break;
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
  /// end of its words, and past one picture or drawing that stands alone, as past a
  /// letter ([nextFrom]). From one taken whole, that's the one it goes past, but with
  /// [extend], where it stays selected.
  PagePlace beside({required bool back, bool extend = false}) {
    final by = back ? -1 : 1;
    final int from;
    PageThing? past, over;
    if (_caretOn case (:final at, :final thing)?) {
      final offset = value.extent.offset;
      if (takenAlone != null) {
        (from, past, over) = (at + by, thing, extend ? null : thing);
      } else if (back ? offset <= thing.from : offset >= thing.to) {
        (from, past) = (at + by, thing);
      } else {
        from = at;
      }
    } else {
      final TypedCaret(:at, :row, :each, :field, :letter) = caret;
      if (letter != (back ? 0 : field.length)) {
        return field.placeAt(back ? field.before(letter) : field.after(letter));
      }
      final next = each + by;
      if (next >= 0 && next < row.fields.length) {
        final beside = row.fields[next];
        return beside.placeAt(back ? beside.length : 0);
      }
      from = at + by;
    }
    final (:row, :on) = nextFrom(from, back: back, past: past, over: over);
    if (on != null) return on;
    if (row < 0 || row >= _rows.length) return value.extent;
    final fields = _rows[row].fields;
    return back
        ? fields.last.placeAt(fields.last.length)
        : fields.first.placeAt(0);
  }

  /// The first row with words from the row [from] on, or [back], past one picture or
  /// drawing that stands alone at most. Where another comes next, or nothing, there's no
  /// place for a caret after that one: [on] is the next one's near edge, or its own far
  /// one, and a caret there takes the one it's at whole ([_shown]).
  ///
  /// [past] is left behind already; and [over] is the one it went past.
  ({int row, PagePlace? on}) nextFrom(
    int from, {
    required bool back,
    PageThing? past,
    PageThing? over,
  }) {
    var row = from;
    for (; row >= 0 && row < _rows.length; back ? row-- : row++) {
      if (_rows[row].fields.isNotEmpty) return (row: row, on: null);
      final thing = _page.thingsOf(_rows[row]).firstOrNull;
      // Each line of a drawing says the one it is.
      if (thing == null || thing == past || thing == over) continue;
      if (over != null) {
        return (row: row, on: PagePlace.written(back ? thing.to : thing.from));
      }
      over = thing;
    }
    return (
      row: row,
      on: over == null ? null : PagePlace.written(back ? over.from : over.to),
    );
  }

  /// Puts the caret at [place], or, with [extend], takes what's selected there.
  void moveTo(PagePlace place, {bool extend = false, bool ends = false}) =>
      select(extend ? value.base : place, place, ends: ends);

  /// Has the caret stand at the first words on the file's [line], from 1, or on the
  /// nearest after it that has some.
  void moveToLine(int line) {
    for (var at = _rows.endingFrom(line); at < _rows.length; at++) {
      final fields = _rows[at].fields;
      if (fields.isNotEmpty) return moveTo(fields.first.placeAt(0));
    }
  }

  void select(PagePlace base, PagePlace extent, {bool ends = false}) {
    _next = null;
    value = PageTyped(
      value.text,
      base,
      extent,
      ends: ends,
      made: value.made,
      opened: value.opened,
    );
  }

  void selectAll() =>
      select(const PagePlace.written(0), PagePlace.written(value.text.length));

  /// What's selected, as Markdown; null for nothing.
  String? get copied {
    final (:from, :to) = selected;
    if (!selects) return null;
    return _isRaw || taken != null
        ? _page.text.substring(from.offset, to.offset)
        : markdownOf(_page, from.offset, to.offset);
  }

  // What a key does.

  /// [put] typed, or pasted, at the caret or in the place of what's selected.
  PageDid? type(String put) {
    final (from: PagePlace(offset: from), to: PagePlace(offset: to)) = selected;
    if (_isRaw || takenAlone != null) {
      return selects || put.isNotEmpty ? _raw(from, to, put) : null;
    }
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
    if (takenAlone != null) return type(put);
    final field = caret.field;
    if (first < last) {
      final next = _next;
      value = PageTyped(
        value.text,
        PagePlace.written(field.fromOf(first)),
        PagePlace.written(field.toOf(last - 1)),
        made: value.made,
        opened: value.opened,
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
  ///
  /// With one thing taken that stands alone, a line under it, as no caret stands beside
  /// it to start one from.
  PageDid? enter({bool soft = false}) {
    if (_isRaw) {
      final (:from, :to) = selected;
      final lead = _lead.stringMatch(_page.lineAt(_page.lineOf(from.offset)))!;
      return _raw(from.offset, to.offset, '\n$lead');
    }
    if (takenAlone case (at: _, :final thing)?) {
      return _make(
        Typed.written(
          _page.text.replaceRange(thing.to, thing.to, '\n\n'),
          thing.to + 2,
        ),
      );
    }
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
  PageDid? tab({bool back = false}) =>
      _isRaw || takenAlone != null ? null : _make(tabbed(caret, isBack: back));

  /// Whether [tab] does anything where the caret is.
  bool tabs({bool back = false}) {
    if (_isRaw || takenAlone != null) return false;
    final Typed(:text, :base, :extent) = tabbed(caret, isBack: back);
    return text != value.text || base != value.extent || extent != value.extent;
  }

  /// Backspace, or, [forward], Delete: what's selected, else the letter you see
  /// beside the caret.
  PageDid? erase({bool forward = false}) {
    if (selects) return type('');
    final TypedCaret(:row, :field, :letter) = caret;
    if (_isRaw && letter == (forward ? field.length : 0)) {
      // The line's own end, but for the one the first begins after, and the last's.
      final (:first, :last) = value.opened!.lines;
      if (row.first == (forward ? last : first)) return null;
      final at = value.extent.offset;
      return forward ? _raw(at, at + 1, '') : _raw(at - 1, at, '');
    }
    if (row.isShut && (forward ? letter == 0 : letter > 0)) return null;
    if (forward ? letter < field.length : letter > 0) {
      final first = forward ? letter : field.before(letter);
      final end = forward ? field.after(letter) : letter;
      final (from, to) = (field.fromOf(first), field.toOf(end - 1));
      return _isRaw ? _raw(from, to, '') : _make(cut(_page, from, to));
    }
    final made = forward ? erasedAfter(caret) : erasedBefore(caret);
    return made == null ? null : _make(made);
  }

  /// What's selected, else all from the caret to [place].
  PageDid? eraseTo(PagePlace place) {
    if (selects) return type('');
    final (at, offset) = (value.extent.offset, place.offset);
    if (offset == at) return null;
    final (from, to) = (math.min(offset, at), math.max(offset, at));
    if (_isRaw) {
      return _isOn(value.opened!.lines, place) ? _raw(from, to, '') : null;
    }
    // One that stands alone on the way is taken first, as by the key for a letter.
    final last = _page.lineOf(to);
    final isPast = _rows
        .skip(_rows.endingFrom(_page.lineOf(from)))
        .takeWhile((row) => row.first <= last)
        .any(
          (row) =>
              row.fields.isEmpty &&
              _page.thingsOf(row).any((it) => from <= it.from && it.to <= to),
        );
    return isPast ? erase(forward: offset > at) : _make(cut(_page, from, to));
  }

  /// Ctrl+B, or Ctrl+I where not [bold]: what's selected, or what's typed next.
  PageDid? mark({required bool bold}) {
    if (_isRaw || takenAlone != null) return null;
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
      opened: _openedAs(made.text),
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
      made: _madeIn(text),
      opened: _openedAs(text),
    );
  }

  /// [left] is a line that all its words left, whose row stays; [opened] the lines you
  /// opened, where the text can't tell, as of two line breaks in a row, which came.
  PageDid? _make(Typed made, {int? left, PageOpened? opened}) {
    _next = null;
    value = PageTyped(
      made.text,
      made.base,
      made.extent,
      made: _madeIn(made.text, caret: made.extent.offset, left: left),
      opened: opened ?? _openedAs(made.text),
    );
    return made.did;
  }

  /// The blank lines you made that [text], what the page becomes, still has; and
  /// of those the caret stands on, or that all its words [left], each that is one.
  Set<int> _madeIn(String text, {int? caret, int? left}) {
    final PageTyped(:made) = value;
    final was = _page;
    final now = text == was.text ? was : _pageOf(text);
    final own = {
      for (final line in [if (caret != null) now.lineOf(caret), ?left])
        if (now.isBlank(line)) line,
    };
    if (identical(now, was) || made.isEmpty) return {...made, ...own};
    final (:start, :end) = now.since!;
    final by = now.starts.length - was.starts.length;
    return {
      for (final line in made)
        if (was.endOf(line) <= start)
          line
        else if (was.starts[line - 1] >= was.text.length - end)
          line + by,
      ...own,
    };
  }
}
