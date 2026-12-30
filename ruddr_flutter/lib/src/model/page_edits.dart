import 'dart:math' as math;

import 'package:ruddr_client/markdown_file.dart';

import 'page_text.dart';

// What Enter, Backspace, Delete, Tab and a click on a task's box do to a Markdown
// file's text, by what the caret stands in (docs.md, *You type into the page*;
// A757). Each gives the text it makes, where the caret goes and what it did, and
// touches nothing else of the text.

/// What an edit did beside putting letters in or taking them out, for one who
/// hears the page rather than sees it.
enum PageDid {
  bold,
  notBold,
  italic,
  notItalic,

  /// Another item came, and the caret went to it; or its list ended.
  item,
  listEnded,

  /// An item went under the one over it, or back out; or is one no longer.
  itemIn,
  itemOut,
  itemGone,
  ticked,
  notTicked,

  /// A row came at a table's foot.
  rowAdded,

  /// A code block began.
  code,
  lineBreak,
}

/// A text an edit made, what's selected of it, and what the edit did, where that's
/// more than its letters.
final class Typed {
  const Typed(this.text, this.base, this.extent, {this.did});

  /// With the caret at [at], and nothing selected.
  const Typed.at(this.text, PagePlace at, {this.did}) : base = at, extent = at;

  /// With the caret at [at], among letters the text has.
  Typed.written(String text, int at, {PageDid? did})
    : this.at(text, PagePlace.written(at), did: did);

  final String text;
  final PagePlace base;
  final PagePlace extent;
  final PageDid? did;
}

/// What the caret stands in.
final class TypedCaret {
  TypedCaret(this.page, this.rows, this.at, this.each, this.letter);

  final PageText page;
  final List<TypedRow> rows;

  /// Its row, its field there and the letter it's before.
  final int at;
  final int each;
  final int letter;

  TypedRow get row => rows[at];
  TypedWords get field => row.fields[each];
  PagePlace get place => field.placeAt(letter);

  /// Where that is in the file, for what's written there.
  int get offset => place.offset;
  String get text => page.text;
}

Typed _put(
  String text,
  int from,
  int to,
  String put, {
  PagePlace? caret,
  PageDid? did,
}) => Typed.at(
  text.replaceRange(from, to, put),
  caret ?? PagePlace.written(from + put.length),
  did: did,
);

/// An item's marker on its first line: what stands before it, the marker, the
/// room after it, and a task's box.
final _marker = RegExp(
  r'^((?:[ \t]|>)*)([-*+]|\d{1,9}[.)])([ \t]+|$)(\[[ xX]\](?:[ \t]+|$))?',
);

final _holders = RegExp(r'^(?:[ \t]|>)*');

/// [item]'s, one of those [row] stands in.
RegExpMatch? _markerOf(PageText page, TypedRow row, MarkdownItem item) =>
    _marker.firstMatch(page.lineAt(_firstOf(row, item)));

/// The lines of the file [item] stands on.
int _firstOf(TypedRow row, MarkdownItem item) => item.lines.first + row.lineBy;
int _lastOf(TypedRow row, MarkdownItem item) => item.lines.last + row.lineBy;

/// An item's marker alone.
final _bullet = RegExp(r'[-*+]|\d{1,9}[.)]');

/// What a line that goes on after [row]'s starts with: its quotes' marks, the room
/// before its items' words and, of a line of code, the room before its own. Of
/// its first line, no more than [upTo].
String _lead(PageText page, TypedRow row, {int? upTo}) {
  final whole = page.lineAt(row.first);
  final line = whole.substring(0, math.min(upTo ?? whole.length, whole.length));
  // The items that begin on that line, whose marker is room under it; and how
  // many marks are a quote's, where a line of code may start with one as well.
  var items = 0;
  var quotes = 0;
  for (final holder in row.within) {
    switch (holder) {
      case final MarkdownItem item:
        if (_firstOf(row, item) == row.first) items++;
      case MarkdownQuote():
        quotes++;
    }
  }
  final lead = StringBuffer();
  var at = 0;
  void room() {
    for (; at < line.length; at++) {
      if (line[at] == '>') {
        if (quotes == 0) return;
        quotes--;
      } else if (line[at] != ' ' && line[at] != '\t') {
        return;
      }
      lead.write(line[at]);
    }
  }

  room();
  for (; items > 0; items--) {
    final bullet = _bullet.matchAsPrefix(line, at);
    if (bullet == null) break;
    lead.write(' ' * (bullet.end - at));
    at = bullet.end;
    room();
    // One with nothing after it still has its words a space on.
    if (at == bullet.end) lead.write(' ');
  }
  return lead.toString();
}

/// Enter, with nothing selected; [isSoft] for a line break in the same words.
Typed entered(TypedCaret caret, {bool isSoft = false}) {
  final TypedCaret(:page, :row, :field, :offset, :text) = caret;
  switch (row.kind) {
    case TypedKind.cells:
      return _under(caret);
    case TypedKind.code:
      final before = math.max(0, offset - page.starts[row.first - 1]);
      return _put(text, offset, offset, '\n${_lead(page, row, upTo: before)}');
    case TypedKind.written:
      return _put(text, offset, offset, '\n');
    case TypedKind.shut:
      // A paragraph beside it, on the side the caret is.
      return caret.letter == 0
          ? _put(text, offset, offset, '\n\n', caret: caret.place)
          : _put(text, offset, offset, '\n\n');
    case TypedKind.words || TypedKind.heading || TypedKind.rule:
  }
  final lead = _lead(page, row);
  if (row.kind == TypedKind.heading && caret.letter == 0 && field.length > 0) {
    // Over a heading, whose mark stays its own.
    final from = page.starts[row.first - 1] + lead.length;
    final put = '\n${lead.trimRight()}\n$lead';
    return _put(
      text,
      from,
      from,
      put,
      caret: PagePlace.written(offset + put.length),
    );
  }
  // The room after the caret goes: a block's words start with none.
  var to = offset;
  if (field.length > 0 && !row.isMade) {
    while (to < text.length && text[to] == ' ') {
      to++;
    }
  }
  if (isSoft) {
    return _put(text, offset, to, '\\\n$lead', did: PageDid.lineBreak);
  }
  if (row.item case final item?) {
    final marker = _markerOf(page, row, item);
    if (marker != null) {
      if (field.length == 0) return _outOfList(caret, item, marker);
      final (before, own, room) = (marker[1]!, marker[2]!, marker[3]!);
      final box = marker[4] ?? '';
      final number = int.tryParse(own.substring(0, own.length - 1));
      final next = number == null ? own : '${number + 1}${own[own.length - 1]}';
      final gap = item.isLoose ? '\n${before.trimRight()}' : '';
      return _put(
        text,
        offset,
        to,
        '$gap\n$before$next${room.isEmpty ? ' ' : room}'
        '${box.isEmpty ? '' : '[ ] '}',
        did: PageDid.item,
      );
    }
  }
  final quote = lead.trimRight();
  if (row.isMade) {
    // A line of its own already: a quote's empty one ends the quote.
    if (quote.isNotEmpty) {
      final start = page.starts[row.first - 1];
      return _put(text, start, page.endOf(row.first), '');
    }
    return _put(text, offset, offset, '\n');
  }
  return _put(text, offset, to, '\n$quote\n$lead');
}

/// Out of the list, from an item with no words: a level up, or to words of
/// their own.
Typed _outOfList(TypedCaret caret, MarkdownItem item, RegExpMatch marker) {
  final TypedCaret(:page, :row, :text) = caret;
  final outer = row.within.reversed.skip(1).firstOrNull;
  final start = page.starts[_firstOf(row, item) - 1];
  final end = page.endOf(_firstOf(row, item));
  if (outer is MarkdownItem) {
    if (_markerOf(page, row, outer) case final over?) {
      final own = over[2]!;
      final number = int.tryParse(own.substring(0, own.length - 1));
      final next = number == null ? own : '${number + 1}${own[own.length - 1]}';
      return _put(text, start, end, '${over[1]!}$next ', did: PageDid.itemOut);
    }
  }
  // A blank line parts it from the item over it.
  final before = marker[1]!.trimRight();
  final isAfter =
      _firstOf(row, item) > 1 &&
      page.lineAt(_firstOf(row, item) - 1).trim().isNotEmpty;
  return _put(
    text,
    start,
    end,
    isAfter ? '$before\n$before' : before,
    did: PageDid.listEnded,
  );
}

/// The cell under the caret's, a new row's past the last.
Typed _under(TypedCaret caret) {
  final TypedCaret(:page, :rows, :at, :each, :row, :text) = caret;
  if (at + 1 < rows.length && identical(rows[at + 1].card, row.card)) {
    final fields = rows[at + 1].fields;
    final field = fields[math.min(each, fields.length - 1)];
    return Typed.at(text, field.placeAt(field.length));
  }
  return _newRow(caret, each);
}

Typed _newRow(TypedCaret caret, int cell) {
  final TypedCaret(:page, :row, :text) = caret;
  // Past the line under its head, in a table with no other row.
  final table = row.card! as MarkdownTable;
  final last = row.isHead ? table.lines.first + row.lineBy + 1 : row.last;
  final lead = _holders.stringMatch(page.lineAt(row.first)) ?? '';
  final cells = List.filled(row.fields.length, '  ').join('|');
  final end = page.endOf(last);
  final from = end + 1 + lead.length + 2 + cell * 3;
  return _put(
    text,
    end,
    end,
    '\n$lead|$cells|',
    caret: PagePlace.written(from),
    did: PageDid.rowAdded,
  );
}

/// The cells that the file leaves out of the caret's row written, up to the
/// caret's own, for something to be typed there.
Typed filled(TypedCaret caret) {
  final TypedCaret(:page, :row, :each, :text) = caret;
  final line = page.lineAt(row.first).trimRight();
  final end = page.starts[row.first - 1] + line.length;
  final cells = row.fields.take(each + 1).where((field) => field.isLeftOut);
  final put = '${_isClosed.hasMatch(line) ? '' : ' |'}${'  |' * cells.length}';
  return _put(
    text,
    end,
    end,
    put,
    caret: PagePlace.written(end + put.length - 2),
  );
}

/// Whether a table's row ends in a bar of its own, none written in its last cell.
final _isClosed = RegExp(r'(?<!\\)(?:\\\\)*\|$');

/// Tab, or with [isBack] Shift and Tab.
Typed tabbed(TypedCaret caret, {bool isBack = false}) {
  final TypedCaret(:page, :rows, :at, :each, :row, :offset, :text) = caret;
  final stays = Typed.at(text, caret.place);
  switch (row.kind) {
    case TypedKind.cells:
      final cells = [
        for (final (on, its) in rows.indexed)
          if (identical(its.card, row.card))
            for (var cell = 0; cell < its.fields.length; cell++) (on, cell),
      ];
      final to = cells.indexOf((at, each)) + (isBack ? -1 : 1);
      if (to < 0) return stays;
      if (to >= cells.length) return _newRow(caret, 0);
      final (on, cell) = cells[to];
      final field = rows[on].fields[cell];
      // The whole cell, as a table's Tab takes it.
      return Typed(text, field.placeAt(0), field.placeAt(field.length));
    case TypedKind.code:
      final start = row.fields.first.start;
      if (!isBack) return _put(text, offset, offset, '  ');
      final room = RegExp('^ {1,2}').stringMatch(row.fields.first.text) ?? '';
      return _put(
        text,
        start,
        start + room.length,
        '',
        caret: PagePlace.written(math.max(start, offset - room.length)),
      );
    case TypedKind.words || TypedKind.heading:
      final item = row.item;
      if (item == null) return stays;
      return _moved(caret, item, isBack: isBack);
    case TypedKind.rule || TypedKind.written || TypedKind.shut:
      return stays;
  }
}

/// [item] a level in, under the item over it, or a level out, with all it holds.
Typed _moved(TypedCaret caret, MarkdownItem item, {required bool isBack}) {
  final TypedCaret(:page, :rows, :row, :offset, :text) = caret;
  final stays = Typed.at(text, caret.place);
  final marker = _markerOf(page, row, item);
  if (marker == null) return stays;
  final before = marker[1]!;
  final int by;
  if (isBack) {
    final outer = row.within.reversed.skip(1).firstOrNull;
    if (outer is! MarkdownItem) return stays;
    final over = _markerOf(page, row, outer);
    if (over == null) return stays;
    by = over[1]!.length - before.length;
  } else {
    // The item over it at its own depth.
    RegExpMatch? over;
    for (var line = _firstOf(row, item) - 1; line >= 1; line--) {
      final whole = page.lineAt(line);
      if (whole.trim().isEmpty) continue;
      final its = _marker.firstMatch(whole);
      if (its != null && its[1]!.length == before.length) {
        over = its;
        break;
      }
      if (its == null || its[1]!.length < before.length) {
        final depth = _holders.stringMatch(whole)!.length;
        if (depth <= before.length) break;
      }
    }
    if (over == null) return stays;
    by = over[2]!.length + math.max(1, over[3]!.length);
  }
  final lines = <String>[];
  var caretBy = 0;
  final on = page.lineOf(offset);
  for (var line = _firstOf(row, item); line <= _lastOf(row, item); line++) {
    final whole = page.lineAt(line);
    // After its quotes' marks.
    final depth = before.lastIndexOf('>') + 1;
    final from = math.min(depth, whole.length);
    final String made;
    if (whole.trim().isEmpty) {
      made = whole;
    } else if (by > 0) {
      made = whole.replaceRange(from, from, ' ' * by);
    } else {
      final room = RegExp(' *').matchAsPrefix(whole, from)!;
      made = whole.replaceRange(
        from,
        from + math.min(-by, room.end - room.start),
        '',
      );
    }
    lines.add(made);
    if (line <= on) caretBy += made.length - whole.length;
  }
  return _put(
    text,
    page.starts[_firstOf(row, item) - 1],
    page.endOf(_lastOf(row, item)),
    lines.join('\n'),
    caret: PagePlace.written(offset + caretBy),
    did: isBack ? PageDid.itemOut : PageDid.itemIn,
  );
}

/// The first line of a fence: its marks, and the language after them.
final _opens = RegExp(r'(?:`{3,}|~{3,})[ \t]*([^\s`]*)');

/// Where [row]'s code block says its language, from and up to; null for one by
/// its depth alone, which has nowhere to say it.
({int from, int to})? languageAt(PageText page, TypedRow row) {
  if (row.card case MarkdownCode(:final lines)) {
    final first = lines.first + row.lineBy;
    // Its first line of code stands under its fence.
    if (row.fields.isNotEmpty &&
        row.cardParts.first.block.lines.first == lines.first) {
      return null;
    }
    if (_opens.firstMatch(page.lineAt(first)) case final fence?) {
      final to = page.starts[first - 1] + fence.end;
      return (from: to - fence[1]!.length, to: to);
    }
  }
  return null;
}

/// Backspace, with nothing selected; null for a caret at the page's start.
Typed? erasedBefore(TypedCaret caret) {
  final TypedCaret(:page, :rows, :at, :each, :row, :field, :letter, :text) =
      caret;
  if (letter > 0) {
    final first = field.before(letter);
    return _put(text, field.fromOf(first), field.toOf(letter - 1), '');
  }
  final offset = field.start;
  switch (row.kind) {
    case TypedKind.cells:
      return null;
    case TypedKind.code:
      final over = at == 0 ? null : rows[at - 1];
      if (over == null || !identical(over.card, row.card)) return null;
      return _put(text, page.endOf(over.last), offset, '');
    case TypedKind.rule:
      // The line across, and the blank one that parts it from what's under.
      final next = row.first < page.starts.length && page.isBlank(row.first + 1)
          ? row.first + 1
          : row.first;
      final end = next < page.starts.length ? page.starts[next] : text.length;
      final over = at == 0 ? null : rows[at - 1].fields.lastOrNull;
      return _put(
        text,
        page.starts[row.first - 1],
        end,
        '',
        caret: over?.placeAt(over.length),
      );
    case TypedKind.written || TypedKind.shut:
      break;
    case TypedKind.heading:
      final start = page.starts[row.first - 1];
      final marks = text.lastIndexOf('#', offset - 1);
      if (marks < start) break;
      var from = marks;
      while (from > start && text[from - 1] == '#') {
        from--;
      }
      return _put(text, from, offset, '');
    case TypedKind.words:
      final item = row.item;
      if (row.begins > 0 && item != null) {
        final marker = _markerOf(page, row, item);
        if (marker != null) return _unmarked(caret, item, marker);
      }
  }
  if (at == 0) return null;
  final over = rows[at - 1];
  // A picture or a drawing over it is taken first, and goes by the next.
  if (over.fields.isEmpty) {
    if (page.thingsOf(over).firstOrNull
        case (:final from, :final to, each: _, first: _)?) {
      final (base, extent) = (PagePlace.written(from), PagePlace.written(to));
      if (!row.isMade || row.fields.first.length > 0) {
        return Typed(text, base, extent);
      }
      final end = page.endOf(row.first - _blanksOf(caret, row));
      return Typed(
        text.replaceRange(end, page.endOf(row.first), ''),
        base,
        extent,
      );
    }
    return null;
  }
  final last = over.fields.last;
  final to = last.placeAt(last.length);
  if (over.isShut || row.isShut && !over.isMade) {
    return Typed.at(text, to);
  }
  if (over.kind == TypedKind.rule) {
    return _put(
      text,
      page.starts[over.first - 1],
      page.starts[row.first - 1],
      '',
      caret: PagePlace.written(
        page.starts[over.first - 1] + offset - page.starts[row.first - 1],
      ),
    );
  }
  // A line that holds nothing goes, and so does the room between two blocks of
  // words; into a table or a code block, the caret alone goes.
  if (row.isMade && row.fields.first.length == 0) {
    final from = page.endOf(row.first - _blanksOf(caret, row));
    return _put(
      text,
      from,
      page.endOf(row.first),
      '',
      caret: to.offset <= from ? to : PagePlace.written(from),
    );
  }
  if (over.card != null) return Typed.at(text, to);
  // After the marks that close the words before it.
  return _put(text, page.endOfField(last), offset, '', caret: to);
}

/// How many blank lines go with [row], a blank one that you made: with one more
/// where it's the one row between two blocks, which it came with.
int _blanksOf(TypedCaret caret, TypedRow row) {
  final (:first, :last) = caret.page.blanksAt(row.first);
  final made = caret.rows.where(
    (each) => each.isMade && first <= each.first && each.first <= last,
  );
  return made.length == 1 && last - first >= 2 && first > 1 ? 2 : 1;
}

/// [item]'s words without its marker, apart from the item over it.
Typed _unmarked(TypedCaret caret, MarkdownItem item, RegExpMatch marker) {
  final TypedCaret(:page, :row, :text) = caret;
  final first = _firstOf(row, item);
  final start = page.starts[first - 1];
  final before = marker[1]!;
  final isAfter = first > 1 && page.lineAt(first - 1).trim().isNotEmpty;
  final lead = isAfter ? '${before.trimRight()}\n$before' : before;
  return _put(text, start, start + marker.end, lead, did: PageDid.itemGone);
}

/// Delete, with nothing selected; null at the page's end.
Typed? erasedAfter(TypedCaret caret) {
  final TypedCaret(:page, :rows, :at, :each, :row, :field, :letter, :text) =
      caret;
  if (letter < field.length) {
    final last = field.after(letter) - 1;
    return _put(text, field.fromOf(letter), field.toOf(last), '');
  }
  if (row.kind == TypedKind.cells) return null;
  if (at + 1 == rows.length) return null;
  final under = rows[at + 1];
  final thing = under.fields.isEmpty ? page.thingsOf(under).firstOrNull : null;
  if (under.fields.isEmpty && thing == null) return null;
  if (row.isMade && field.length == 0) {
    final from = page.starts[row.first - 1];
    final last = row.first - 1 + _blanksOf(caret, row);
    if (last >= page.starts.length) return null;
    final by = page.starts[last] - from;
    if (thing != null) {
      return Typed(
        text.replaceRange(from, from + by, ''),
        PagePlace.written(thing.from - by),
        PagePlace.written(thing.to - by),
      );
    }
    final next = under.fields.first.fileAt(0);
    return _put(text, from, from + by, '', caret: PagePlace.written(next - by));
  }
  if (thing != null) {
    return Typed(
      text,
      PagePlace.written(thing.from),
      PagePlace.written(thing.to),
    );
  }
  final made = erasedBefore(TypedCaret(page, rows, at + 1, 0, 0));
  // The caret stays where it stood, wherever the next block's words went.
  if (made == null || made.text == text) return null;
  return Typed.at(made.text, caret.place, did: made.did);
}

/// [row]'s item's box ticked, or not any more, moving nothing; null for one with
/// none.
({String text, PageDid did})? ticked(PageText page, TypedRow row) {
  final item = row.item;
  if (item == null) return null;
  final marker = _markerOf(page, row, item);
  final box = marker?[4];
  if (marker == null || box == null) return null;
  final at = page.starts[_firstOf(row, item) - 1] + marker.end - box.length + 1;
  final isTicked = item.checked ?? false;
  return (
    text: page.text.replaceRange(at, at + 1, isTicked ? ' ' : 'x'),
    did: isTicked ? PageDid.notTicked : PageDid.ticked,
  );
}

/// [put], typed or pasted in [row], as the file writes it there: a bar in a
/// table's cell after a backslash, and its line breaks a space.
String writtenIn(TypedRow row, String put) => row.kind != TypedKind.cells
    ? put
    : put
          .replaceAll(RegExp(r'\s*\n\s*'), ' ')
          .replaceAllMapped(
            RegExp(r'(\\?)\|'),
            (bar) => bar[1]!.isEmpty ? r'\|' : bar[0]!,
          );
