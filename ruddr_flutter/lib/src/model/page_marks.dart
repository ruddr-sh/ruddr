import 'dart:math' as math;

import 'package:ruddr_client/message_words.dart' show LineMarks;

import 'page_edits.dart';
import 'page_text.dart';

// What typing, taking out and Ctrl+B do to a Markdown file's marks, which never
// show in its page (docs.md, *You type into the page*; type-try/p1 A; A757): the
// page shows what you'd see, and the file gets the marks that make it so. Each
// edit tries the least change first, reads it as the page would, and keeps the
// first that shows what's meant.

/// How words are marked beside what they are: what Ctrl+B and Ctrl+I set.
typedef Emphasis = ({bool bold, bool italic, bool struck});

const plainWords = (bold: false, italic: false, struck: false);

Emphasis emphasisOf(LineMarks look) =>
    (bold: look.bold, italic: look.italic, struck: look.struck);

/// Whether letters marked [one] and [other] are drawn alike and lead to the same
/// place.
bool _isAlike(LineMarks one, LineMarks other) =>
    one.drawsAs(other) &&
    one.link == other.link &&
    one.picture == other.picture;

/// A letter a field is meant to show: one it has, [at] its place there, or one
/// typed in.
final class Want {
  Want(this.own, this.shown, this.look, [this.at]);

  /// As the file writes it, and as it's drawn.
  final String own;
  final String shown;
  final LineMarks look;
  final int? at;

  bool get isRoom => shown.trim().isEmpty;

  Want marked(Emphasis emphasis) => Want(
    own,
    shown,
    LineMarks(
      bold: emphasis.bold,
      italic: emphasis.italic,
      struck: emphasis.struck,
      code: look.code,
      link: look.link,
      picture: look.picture,
      alt: look.alt,
    ),
    at,
  );
}

/// [field]'s own letters.
List<Want> wantsOf(PageText page, TypedWords field) => [
  for (var at = 0; at < field.length; at++)
    Want(
      // What the file writes as one thing, as a picture, is its first letter's.
      at > 0 && field.fromOf(at) == field.fromOf(at - 1)
          ? ''
          : page.text.substring(field.fromOf(at), field.toOf(at)),
      field.text[at],
      field.marksOf(at),
      at,
    ),
];

/// A file's text as an edit made it, and where each letter of the field it's in
/// stands there.
final class Made {
  Made(this.text, this.from, this.to, this.start);

  final String text;
  final List<int> from;
  final List<int> to;
  final int start;

  /// Where a caret after [letters] of the field's stands.
  int after(int letters) => from.isEmpty
      ? start
      : letters == 0
      ? from.first
      : to[letters - 1];
}

/// Whether the page shows [wants] where [made] put them.
bool _shows(PageText page, Made made, List<Want> wants) {
  final read = PageText(made.text, before: page);
  final place = read.placeOf(made.after(0));
  final field = place?.$2;
  if (wants.isEmpty) return field == null || field.length == 0;
  if (field == null || field.length != wants.length) return false;
  for (final (at, want) in wants.indexed) {
    if (field.text[at] != want.shown) return false;
    final look = field.marksOf(at);
    if (look.code != want.look.code ||
        look.link != want.look.link ||
        look.picture != want.look.picture) {
      return false;
    }
    // Room looks the same, bold or not.
    if (!want.isRoom && emphasisOf(look) != emphasisOf(want.look)) return false;
  }
  return true;
}

/// The text with [field] showing [wants], by the least of it written again; null
/// where nothing tried shows them.
Made? written(PageText page, TypedWords field, List<Want> wants) {
  for (final made in _writings(page, field, wants)) {
    if (_shows(page, made, wants)) return made;
  }
  return null;
}

final _tokens = RegExp(
  r'\]\([^)\n]*\)|\]\[[^\]\n]*\]|!?\[|\]|`+|[*_]+|~+|[\s\S]',
);

Iterable<Made> _writings(
  PageText page,
  TypedWords field,
  List<Want> wants,
) sync* {
  final text = page.text;
  final length = field.length;
  final looks = [for (var at = 0; at < length; at++) field.marksOf(at)];
  String gap(int at) => page.marksAt(field, at);
  bool isSame(int at, Want want) =>
      want.at == at && _isAlike(want.look, looks[at]);
  // What stays as it is at each end.
  final least = math.min(length, wants.length);
  var head = 0;
  while (head < least && isSame(head, wants[head])) {
    head++;
  }
  var tail = 0;
  while (tail < least - head &&
      isSame(length - 1 - tail, wants[wants.length - 1 - tail])) {
    tail++;
  }
  // Out to where no mark stands, and none runs across.
  bool runsAt(int at) {
    if (at <= 0 || at >= length) return false;
    final (one, other) = (looks[at - 1], looks[at]);
    return one.bold && other.bold ||
        one.italic && other.italic ||
        one.struck && other.struck;
  }

  var low = head;
  while (low > 0 && (gap(low).isNotEmpty || runsAt(low))) {
    low--;
  }
  var high = length - tail;
  while (high < length && (gap(high).isNotEmpty || runsAt(high))) {
    high++;
  }
  final from = low == 0 || length == 0
      ? field.start
      : low == length
      ? field.fileAt(length)
      : field.fromOf(low);
  final to = high == length ? page.endOfField(field) : field.fromOf(high);
  final own = wants.sublist(low, wants.length - (length - high));

  // Room at the ends of what's bold stands outside its marks.
  List<bool> flags(bool Function(LineMarks look) isOn) {
    final all = [for (final want in own) isOn(want.look)];
    for (var at = 0; at < all.length;) {
      if (!all[at]) {
        at++;
        continue;
      }
      var end = at;
      while (end < all.length && all[end]) {
        end++;
      }
      for (var each = at; each < end && own[each].isRoom; each++) {
        all[each] = false;
      }
      for (var each = end - 1; each >= at && own[each].isRoom; each--) {
        all[each] = false;
      }
      at = end;
    }
    return all;
  }

  final marked = {
    '**': flags((look) => look.bold),
    '*': flags((look) => look.italic),
    '~~': flags((look) => look.struck),
  };

  // The other marks of the file, before each letter and past the last.
  final others = [for (var at = 0; at <= own.length; at++) <String>[]];
  var next = low;
  void flush(int slot, int upTo) {
    for (; next <= upTo; next++) {
      for (final each in _tokens.allMatches(gap(next))) {
        final token = each[0]!;
        if (!'*_~'.contains(token[0])) others[slot].add(token);
      }
    }
  }

  LineMarks? before = low > 0 ? looks[low - 1] : null;
  for (final (slot, want) in own.indexed) {
    if (want.at case final at?) {
      flush(slot, at);
    } else if (before == null
        ? length > 0 &&
              want.look.code == looks[0].code &&
              want.look.link == looks[0].link
        : want.look.code != before.code || want.look.link != before.link) {
      flush(slot, math.min(next, high));
    }
    before = want.look;
  }
  flush(own.length, high);
  for (final all in others) {
    // A link's or code's marks with no letter left between them go too.
    for (var at = 0; at + 1 < all.length;) {
      final (one, other) = (all[at], all[at + 1]);
      if (one.endsWith('[') && other.startsWith(']') ||
          one[0] == '`' && one == other ||
          one == '<' && other == '>') {
        all.removeRange(at, at + 2);
        at = math.max(0, at - 1);
      } else {
        at++;
      }
    }
  }

  final hasOthers = others.any((all) => all.isNotEmpty);
  for (final (opensOut, closesOut) in [
    (true, true),
    if (hasOthers) ...[(false, false), (true, false), (false, true)],
  ]) {
    final made = StringBuffer();
    final froms = <int>[];
    final tos = <int>[];
    final open = <String>[];
    void step(int slot) {
      final closes = StringBuffer();
      final opens = StringBuffer();
      bool isOn(String mark, int at) => at < own.length && marked[mark]![at];
      final stops = open.indexWhere((mark) => !isOn(mark, slot));
      if (stops >= 0) {
        while (open.length > stops) {
          closes.write(open.removeLast());
        }
      }
      int runOf(String mark) {
        var at = slot;
        while (isOn(mark, at)) {
          at++;
        }
        return at;
      }

      final starts =
          [
            for (final mark in marked.keys)
              if (isOn(mark, slot) && !open.contains(mark)) mark,
          ]..sort((one, other) {
            final by = runOf(other).compareTo(runOf(one));
            return by != 0 ? by : other.length.compareTo(one.length);
          });
      for (final mark in starts) {
        open.add(mark);
        opens.write(mark);
      }
      final isAfterCode = slot > 0
          ? own[slot - 1].look.code
          : low > 0 && looks[low - 1].code;
      final itsCloses = StringBuffer();
      final itsOpens = StringBuffer();
      for (final token in others[slot]) {
        final isClose =
            token.startsWith(']') ||
            token == '>' ||
            token[0] == '`' && isAfterCode && itsOpens.isEmpty;
        (isClose ? itsCloses : itsOpens).write(token);
      }
      made
        ..write(closesOut ? '$itsCloses$closes' : '$closes$itsCloses')
        ..write(opensOut ? '$opens$itsOpens' : '$itsOpens$opens');
    }

    for (final (slot, want) in own.indexed) {
      step(slot);
      froms.add(from + made.length);
      made.write(want.own);
      tos.add(from + made.length);
    }
    step(own.length);
    final by = made.length - (to - from);
    yield Made(
      text.replaceRange(from, to, '$made'),
      [
        for (var at = 0; at < low; at++) field.fromOf(at),
        ...froms,
        for (var at = high; at < length; at++) field.fromOf(at) + by,
      ],
      [
        for (var at = 0; at < low; at++) field.toOf(at),
        ...tos,
        for (var at = high; at < length; at++) field.toOf(at) + by,
      ],
      field.start,
    );
  }
}

/// Whether marks can stand in [row]'s words.
bool _takesMarks(TypedRow row) =>
    !row.isMade &&
    switch (row.kind) {
      TypedKind.words || TypedKind.heading || TypedKind.cells => true,
      _ => false,
    };

/// What's typed that may be a mark, which the file takes as it is.
final _mayMark = RegExp(r'[*_~`\[\]<>\\\n]');

/// Whether a caret at [offset] of [field] stands past the marks that close what's
/// before it, as you've just typed them: what comes next isn't in them.
bool isPast(TypedWords field, int offset) {
  final at = field.shownAt(offset);
  return at > 0 && offset > field.toOf(at - 1);
}

/// [put] typed at [offset], drawn as the letter before it is, or marked [next];
/// null for what goes in the file as it is.
Typed? typedAt(PageText page, int offset, String put, Emphasis? next) {
  final (row, field) = switch (page.placeOf(offset)) {
    final place? when _takesMarks(place.$1) => place,
    _ => (null, null),
  };
  if (row == null || field == null) return null;
  final at = field.shownAt(offset);
  final marks = page.marksAt(field, at);
  if (next == null &&
      (marks.isEmpty || _mayMark.hasMatch(put) || isPast(field, offset))) {
    return null;
  }
  final look = field.length == 0
      ? const LineMarks()
      : field.marksOf(math.max(0, at - 1));
  // A space ends code and a link, or you'd never leave one at its end.
  final leaves =
      put.trim().isEmpty &&
      marks.isNotEmpty &&
      (look.code || look.link != null);
  final its = LineMarks(
    bold: next?.bold ?? look.bold,
    italic: next?.italic ?? look.italic,
    struck: next?.struck ?? look.struck,
    code: look.code && !leaves,
    link: leaves ? null : look.link,
  );
  final had = wantsOf(page, field);
  if (next != null && put.trim().isNotEmpty) {
    // The room typed since goes with what it parts.
    for (var each = at - 1; each >= 0 && had[each].isRoom; each--) {
      had[each] = had[each].marked(next);
    }
  }
  final wants = [
    ...had.take(at),
    for (var each = 0; each < put.length; each++)
      Want(
        put[each] == '|' && row.kind == TypedKind.cells ? r'\|' : put[each],
        put[each],
        its,
      ),
    ...had.skip(at),
  ];
  if (next == null && !put.contains('|')) {
    // As it's typed, on one side of the marks there or the other.
    final first = at > 0 ? field.toOf(at - 1) : field.start;
    final end = first + marks.length;
    final places = [
      for (var place = first; place <= end; place++)
        if (place == first ||
            place == end ||
            page.text[place] != page.text[place - 1])
          place,
    ];
    for (final place in at > 0 ? places : places.reversed) {
      final by = put.length;
      final made = Made(
        page.text.replaceRange(place, place, put),
        [
          for (var each = 0; each < at; each++) field.fromOf(each),
          for (var each = 0; each < by; each++) place + each,
          for (var each = at; each < field.length; each++)
            field.fromOf(each) + by,
        ],
        [
          for (var each = 0; each < at; each++) field.toOf(each),
          for (var each = 1; each <= by; each++) place + each,
          for (var each = at; each < field.length; each++)
            field.toOf(each) + by,
        ],
        field.start,
      );
      if (_shows(page, made, wants)) {
        return Typed.written(made.text, made.after(at + by));
      }
    }
  }
  final made = written(page, field, wants);
  return made == null
      ? null
      : Typed.written(made.text, made.after(at + put.length));
}

/// What's drawn from [from] up to [to] of the file taken out, and the marks left
/// with nothing between them.
Typed cut(PageText page, int from, int to) {
  final text = page.text;
  Typed asItIs() => Typed.written(text.replaceRange(from, to, ''), from);
  if (from == 0 && to == text.length) return asItIs();
  final (first, last) = (page.placeOf(from), page.placeOf(to));
  if (first == null || last == null) return asItIs();
  final (row, field) = first;
  final (under, other) = last;
  if (identical(field, other)) {
    if (!_takesMarks(row)) return asItIs();
    return _cutIn(page, field, field.shownAt(from), field.shownAt(to)) ??
        asItIs();
  }
  if (row.card != null || under.card != null) {
    if (row.kind == TypedKind.code && identical(row.card, under.card)) {
      return asItIs();
    }
    return _cleared(page, from, to);
  }
  bool isWords(TypedRow row) =>
      row.kind == TypedKind.words || row.kind == TypedKind.heading;
  if (!isWords(row) || !isWords(under)) return asItIs();
  final (at, end) = (field.shownAt(from), other.shownAt(to));
  final rest = written(page, other, wantsOf(page, other).sublist(end));
  final head = written(page, field, wantsOf(page, field).sublist(0, at));
  if (rest == null || head == null) return asItIs();
  final byRest = rest.text.length - text.length;
  final byHead = head.text.length - text.length;
  final whole =
      text.substring(0, field.start) +
      head.text.substring(field.start, page.endOfField(field) + byHead) +
      rest.text.substring(other.start, page.endOfField(other) + byRest) +
      text.substring(page.endOfField(other));
  return Typed.written(whole, head.after(at));
}

Typed? _cutIn(PageText page, TypedWords field, int first, int end) {
  if (first >= end) return null;
  final (from, to) = (field.fromOf(first), field.toOf(end - 1));
  final had = wantsOf(page, field);
  final wants = [...had.take(first), ...had.skip(end)];
  final isPlain = [
    for (var at = first; at <= end; at++) page.marksAt(field, at),
  ].every((marks) => marks.isEmpty);
  if (isPlain) return Typed.written(page.text.replaceRange(from, to, ''), from);
  final by = to - from;
  final made = Made(
    page.text.replaceRange(from, to, ''),
    [
      for (var at = 0; at < first; at++) field.fromOf(at),
      for (var at = end; at < field.length; at++) field.fromOf(at) - by,
    ],
    [
      for (var at = 0; at < first; at++) field.toOf(at),
      for (var at = end; at < field.length; at++) field.toOf(at) - by,
    ],
    field.start,
  );
  // With marks on both sides, those that held it alone go with it.
  final isBetween =
      page.marksAt(field, first).isNotEmpty &&
      page.marksAt(field, end).isNotEmpty;
  final its =
      (isBetween ? written(page, field, wants) : null) ??
      (_shows(page, made, wants) ? made : written(page, field, wants));
  return its == null ? null : Typed.written(its.text, its.after(first));
}

/// Only the letters from [from] up to [to] taken out, where a table or a code
/// block is in it: what holds them stays.
Typed _cleared(PageText page, int from, int to) {
  final rows = page.rows;
  var now = page;
  var caret = from;
  for (final row in rows.reversed) {
    for (final field in row.fields.reversed) {
      if (field.length == 0) continue;
      if (field.fromOf(0) >= to || field.toOf(field.length - 1) <= from) {
        continue;
      }
      final (at, end) = (field.shownAt(from), field.shownAt(to));
      if (at >= end) continue;
      final made = _takesMarks(row)
          ? _cutIn(now, field, at, end)
          : Typed.written(
              now.text.replaceRange(field.fromOf(at), field.toOf(end - 1), ''),
              field.fromOf(at),
            );
      if (made == null) continue;
      now = PageText(made.text, before: now);
      caret = made.extent.offset;
    }
  }
  return Typed.written(now.text, caret);
}

/// Enter's [made] from [caret], its words parted: each side keeps its own marks.
Typed parted(PageText page, int offset, Typed made) {
  final text = page.text;
  final place = page.placeOf(offset);
  if (place == null || !_takesMarks(place.$1)) return made;
  if (place.$1.kind == TypedKind.cells) return made;
  final field = place.$2;
  final at = field.shownAt(offset);
  if (field.length == 0) return made;
  final runs =
      at > 0 &&
      at < field.length &&
      (emphasisOf(field.marksOf(at - 1)) != plainWords ||
          field.marksOf(at - 1).code ||
          field.marksOf(at - 1).link != null);
  if (!runs && page.marksAt(field, at).isEmpty) return made;
  // What Enter put, in the place of the caret and the room after it.
  if (!made.text.startsWith(text.substring(0, offset))) return made;
  var skipped = 0;
  while (offset + skipped < text.length && text[offset + skipped] == ' ') {
    skipped++;
  }
  final by = made.text.length - text.length + skipped;
  if (by <= 0) return made;
  final put = made.text.substring(offset, offset + by);
  final all = wantsOf(page, field);
  var next = at;
  while (next < all.length && all[next].isRoom) {
    next++;
  }
  final head = written(page, field, all.sublist(0, at));
  final rest = written(page, field, all.sublist(next));
  if (head == null || rest == null) return made;
  final end = page.endOfField(field);
  final before =
      text.substring(0, field.start) +
      head.text.substring(field.start, end + head.text.length - text.length) +
      put;
  final after = rest.text.substring(
    field.start,
    end + rest.text.length - text.length,
  );
  final caret = before.length + (rest.after(0) - field.start);
  return Typed.written(
    before + after + text.substring(end),
    caret,
    did: made.did,
  );
}

/// What's drawn from [from] up to [to] made bold, or italic, or not any more
/// where all of it is; null where it holds no words.
Typed? toggled(PageText page, int from, int to, {required bool isBold}) {
  final all = <(TypedWords, int, int)>[];
  for (final row in page.rows) {
    if (!_takesMarks(row)) continue;
    for (final field in row.fields) {
      if (field.length == 0 ||
          field.fromOf(0) >= to ||
          field.toOf(field.length - 1) <= from) {
        continue;
      }
      final (at, end) = (field.shownAt(from), field.shownAt(to));
      if (at < end) all.add((field, at, end));
    }
  }
  bool isOn(LineMarks look) => isBold ? look.bold : look.italic;
  var isAll = true;
  var isAny = false;
  for (final (field, at, end) in all) {
    for (var each = at; each < end; each++) {
      if (field.text[each].trim().isEmpty) continue;
      isAny = true;
      isAll = isAll && isOn(field.marksOf(each));
    }
  }
  if (!isAny) return null;
  var now = page;
  int? last;
  var first = from;
  for (final (field, at, end) in all.reversed) {
    final had = wantsOf(now, field);
    final wants = [
      for (final (each, want) in had.indexed)
        each < at || each >= end
            ? want
            : want.marked((
                bold: isBold ? !isAll : want.look.bold,
                italic: isBold ? want.look.italic : !isAll,
                struck: want.look.struck,
              )),
    ];
    final made = written(now, field, wants);
    if (made == null) {
      last ??= field.toOf(end - 1);
      first = field.fromOf(at);
      continue;
    }
    final by = made.text.length - now.text.length;
    last = last == null ? made.to[end - 1] : last + by;
    first = made.from[at];
    now = PageText(made.text, before: now);
  }
  return Typed(
    now.text,
    PagePlace.written(first),
    PagePlace.written(last!),
    did: switch ((isBold, isAll)) {
      (true, false) => PageDid.bold,
      (true, true) => PageDid.notBold,
      (false, false) => PageDid.italic,
      (false, true) => PageDid.notItalic,
    },
  );
}

/// [put] in the place of what's drawn from [from] up to [to], drawn as that is,
/// where it's some of one row's words, all drawn alike; null for any other, and
/// for what may be a mark.
Typed? retyped(PageText page, int from, int to, String put) {
  final (first, last) = (page.placeOf(from), page.placeOf(to));
  if (first == null || last == null || !identical(first.$2, last.$2)) {
    return null;
  }
  final (row, field) = first;
  if (!_takesMarks(row) || _mayMark.hasMatch(put) || put.contains('|')) {
    return null;
  }
  final (at, end) = (field.shownAt(from), field.shownAt(to));
  if (at >= end) return null;
  final look = field.marksOf(at);
  if (look.picture != null) return null;
  for (var each = at; each < end; each++) {
    if (!_isAlike(field.marksOf(each), look)) return null;
  }
  final (start, past) = (field.fromOf(at), field.toOf(end - 1));
  final by = put.length - (past - start);
  final made = Made(
    page.text.replaceRange(start, past, put),
    [
      for (var each = 0; each < at; each++) field.fromOf(each),
      for (var each = 0; each < put.length; each++) start + each,
      for (var each = end; each < field.length; each++) field.fromOf(each) + by,
    ],
    [
      for (var each = 0; each < at; each++) field.toOf(each),
      for (var each = 1; each <= put.length; each++) start + each,
      for (var each = end; each < field.length; each++) field.toOf(each) + by,
    ],
    math.min(field.start, start),
  );
  final had = wantsOf(page, field);
  final wants = [
    ...had.take(at),
    for (final letter in put.split('')) Want(letter, letter, look),
    ...had.skip(end),
  ];
  if (!_shows(page, made, wants)) return null;
  return Typed.written(made.text, made.after(at + put.length));
}

/// What's drawn from [from] up to [to] as Markdown: the file's own text, but that
/// the words it starts in and those it ends in have the marks of their letters
/// in it, and no half of a pair.
String markdownOf(PageText page, int from, int to) {
  final text = page.text;
  if (from == 0 && to == text.length) return text;
  final (first, last) = (page.placeOf(from), page.placeOf(to));
  String? some(
    (TypedRow, TypedWords)? place,
    int Function(TypedWords) first,
    int Function(TypedWords) end,
  ) {
    if (place == null || !_takesMarks(place.$1)) return null;
    final field = place.$2;
    final (at, to) = (first(field), end(field));
    if (at >= to) return '';
    final made = written(page, field, wantsOf(page, field).sublist(at, to));
    return made?.text.substring(
      field.start,
      page.endOfField(field) + made.text.length - text.length,
    );
  }

  if (first != null && last != null && identical(first.$2, last.$2)) {
    return some(
          first,
          (field) => field.shownAt(from),
          (field) => field.shownAt(to),
        ) ??
        text.substring(from, to);
  }
  final head = some(
    first,
    (field) => field.shownAt(from),
    (field) => field.length,
  );
  final foot = some(last, (_) => 0, (field) => field.shownAt(to));
  final (start, end) = (
    head == null ? from : page.endOfField(first!.$2),
    foot == null ? to : last!.$2.start,
  );
  if (start > end) return text.substring(from, to);
  return '${head ?? ''}${text.substring(start, end)}${foot ?? ''}';
}
