/// What a Find in a chat looks for (S758, A550; design page 129, *Find in a
/// chat*): the one reading of the words you type, by which the server finds
/// what holds them and the app lights them in what it draws, and the words
/// round what it finds ([excerptOf]). Apart from the client's main library, as
/// it holds no protocol.
library;

import 'dart:typed_data';

/// The words you typed in a Find, as they're looked for: each apart, in any
/// order, and those in quotes as they stand, small or capital and with or
/// without accents alike.
final class FindWords {
  FindWords._(this.parts);

  /// Those of [typed]. A quote with no end holds what's after it.
  factory FindWords.of(String typed) {
    final parts = <String>[];
    var quoted = false;
    for (final piece in typed.split(_quotes)) {
      final words = foldWords(piece).text.trim();
      if (words.isNotEmpty) {
        final each = words.split(_spaces);
        parts.addAll(quoted ? [each.join(' ')] : each);
      }
      quoted = !quoted;
    }
    return FindWords._(List.unmodifiable({...parts}));
  }

  static final _quotes = RegExp('["\u201C\u201D]');
  static final _spaces = RegExp(r'\s+');

  /// Each word, and each run of them in quotes, folded ([foldWords]).
  final List<String> parts;

  /// Whether it looks for nothing.
  bool get isEmpty => parts.isEmpty;

  /// Whether [text] holds every one of them, in any order.
  bool heldBy(String text) {
    if (isEmpty) return false;
    final folded = foldedText(text);
    return patterns.every(folded.contains);
  }

  /// Where any of them stand in [text], in its order, those that meet or
  /// overlap as one.
  List<({int start, int end})> marksIn(String text) {
    if (isEmpty) return const [];
    final folded = foldWords(text);
    final found = [
      for (final pattern in patterns)
        for (final match in pattern.allMatches(folded.text))
          (start: folded.at[match.start], end: folded.at[match.end]),
    ]..sort((a, b) => a.start.compareTo(b.start));
    final marks = <({int start, int end})>[];
    for (final each in found) {
      if (marks.lastOrNull case final last? when each.start <= last.end) {
        if (each.end > last.end) {
          marks.last = (start: last.start, end: each.end);
        }
      } else {
        marks.add(each);
      }
    }
    return marks;
  }

  /// What finds each of [parts], in their order, in a text folded already
  /// ([foldedText]), any run of spaces standing for the ones in quotes.
  late final List<Pattern> patterns = [
    for (final part in parts)
      if (part.contains(' '))
        RegExp(part.split(' ').map(RegExp.escape).join(r'\s+'))
      else
        part,
  ];
}

/// The words round a text's first match, and where each match stands in
/// them.
typedef Excerpt = ({String text, List<({int start, int end})> marks});

/// The most an excerpt holds, in characters.
const excerptMost = 160;

/// How much of what comes before the first match an excerpt shows.
const _excerptBefore = 48;

final _spaces = RegExp(r'\s+');

/// The words of [text] round the first match of [words], on one line: at
/// most [excerptMost] characters, cut between two words, `…` where it's cut.
Excerpt excerptOf(String text, FindWords words) {
  final line = text.replaceAll(_spaces, ' ').trim();
  if (line.length <= excerptMost) {
    return (text: line, marks: words.marksIn(line));
  }
  final marks = words.marksIn(line);
  final first = marks.firstOrNull?.start ?? 0;
  // The word that starts at [at] or is the first after it, never past the
  // one that holds the first match.
  final own = first == 0 ? 0 : line.lastIndexOf(' ', first - 1) + 1;
  int wordFrom(int at) {
    if (at <= 0) return 0;
    if (own < at) return _whole(line, at < first ? at : first);
    final space = line.indexOf(' ', at - 1);
    return space < 0 || space >= own ? own : space + 1;
  }

  var from = wordFrom(first - _excerptBefore);
  // The words that end it show with as much before them as there's room for.
  final last = wordFrom(line.length - excerptMost + 1);
  if (last < from) from = last;
  final room = excerptMost - (from > 0 ? 1 : 0);
  var end = line.length;
  if (end - from > room) {
    final space = line.lastIndexOf(' ', from + room - 1);
    end = space > first ? space : _whole(line, from + room - 1);
  }
  // Marked where they stand in the whole text: a match the cut goes through,
  // as a long phrase in quotes, is marked as far as it shows.
  final before = from > 0 ? '…' : '';
  final moved = before.length - from;
  return (
    text:
        '$before'
        '${line.substring(from, end)}'
        '${end < line.length ? '…' : ''}',
    marks: [
      for (final mark in marks)
        if (mark.end > from && mark.start < end)
          (
            start: (mark.start < from ? from : mark.start) + moved,
            end: (mark.end > end ? end : mark.end) + moved,
          ),
    ],
  );
}

/// [at], or the character before it where it falls within one of [line]'s
/// that is two of its units.
int _whole(String line, int at) =>
    at > 0 && at < line.length && (line.codeUnitAt(at) & 0xfc00) == 0xdc00
    ? at - 1
    : at;

/// [text] in small letters with no accents, and where each of its characters
/// stands in [text], its end last. A letter's own accents, written after it,
/// are none of its characters.
({String text, List<int> at}) foldWords(String text) {
  final folded = StringBuffer();
  final at = <int>[];
  for (var from = 0; from < text.length; from++) {
    final small = foldedUnit(text.codeUnitAt(from));
    if (small == null) continue;
    folded.writeCharCode(small);
    at.add(from);
  }
  at.add(text.length);
  return (text: folded.toString(), at: at);
}

/// [text] as [foldWords] folds it, for one that only asks whether it holds a
/// word: a text kept folded, as an issue's comments are, is one string, with
/// nothing on where each character stood.
String foldedText(String text) {
  var at = 0;
  while (at < text.length && text.codeUnitAt(at) < 0x80) {
    at++;
  }
  if (at == text.length) return text.toLowerCase();
  final folded = StringBuffer(text.substring(0, at).toLowerCase());
  for (; at < text.length; at++) {
    if (foldedUnit(text.codeUnitAt(at)) case final small?) {
      folded.writeCharCode(small);
    }
  }
  return folded.toString();
}

/// [unit], a character of a text's, as [foldWords] reads it: small, with no
/// accent; null for an accent written after its letter. By itself for what
/// reads a text's bytes, as the server's transcripts.
int? foldedUnit(int unit) {
  if (unit < 0x80) return unit >= 0x41 && unit <= 0x5a ? unit + 0x20 : unit;
  if (unit >= 0x300 && unit < 0x370) return null;
  final known = _folded[unit];
  return known != 0 ? known : _folded[unit] = _smallOf(unit);
}

/// Each character read so far, by itself: a text's few are asked over and
/// over.
final _folded = Uint16List(0x10000);

int _smallOf(int unit) {
  final small = String.fromCharCode(unit).toLowerCase();
  // One whose small letter is two characters, as a dotted capital I, is the
  // first of them.
  return (_plain[small] ?? _plain[small[0]] ?? small).codeUnitAt(0);
}

/// Each letter with an accent, by the one without.
final Map<String, String> _plain = {
  for (final MapEntry(key: plain, value: accented) in _accented.entries)
    for (final letter in accented.split('')) letter: plain,
};

const _accented = {
  'a': 'àáâãäåāăąǎǟǡǻȁȃȧḁạảấầẩẫậắằẳẵặ',
  'b': 'ḃḅḇ',
  'c': 'çćĉċčḉ',
  'd': 'ďđḋḍḏḑḓ',
  'e': 'èéêëēĕėęěȅȇȩḕḗḙḛḝẹẻẽếềểễệ',
  'f': 'ḟ',
  'g': 'ĝğġģǧǵḡ',
  'h': 'ĥħȟḣḥḧḩḫẖ',
  'i': 'ìíîïĩīĭįıǐȉȋḭḯỉị',
  'j': 'ĵǰ',
  'k': 'ķǩḱḳḵ',
  'l': 'ĺļľłḷḹḻḽ',
  'm': 'ḿṁṃ',
  'n': 'ñńņňǹṅṇṉṋ',
  'o': 'òóôõöøǿōŏőơǒǫǭȍȏȫȭȯȱṍṏṑṓọỏốồổỗộớờởỡợ',
  'p': 'ṕṗ',
  'r': 'ŕŗřȑȓṙṛṝṟ',
  's': 'śŝşšșṡṣṥṧṩ',
  't': 'ţťŧțṫṭṯṱẗ',
  'u': 'ùúûüũūŭůűųưǔǖǘǚǜȕȗṳṵṷṹṻụủứừửữự',
  'v': 'ṽṿ',
  'w': 'ŵẁẃẅẇẉẘ',
  'x': 'ẋẍ',
  'y': 'ýÿŷȳẏẙỳỵỷỹ',
  'z': 'źżžẑẓẕ',
  'α': 'άἀἁἂἃἄἅἆἇὰάᾀᾁᾂᾃᾄᾅᾆᾇᾰᾱᾲᾳᾴᾶᾷ',
  'ε': 'έἐἑἒἓἔἕὲέ',
  'η': 'ήἠἡἢἣἤἥἦἧὴήᾐᾑᾒᾓᾔᾕᾖᾗῂῃῄῆῇ',
  'ι': 'ΐίϊἰἱἲἳἴἵἶἷὶίῐῑῒΐῖῗ',
  'ο': 'όὀὁὂὃὄὅὸό',
  'ρ': 'ῤῥ',
  'σ': 'ς',
  'υ': 'ΰϋύὐὑὒὓὔὕὖὗὺύῠῡῢΰῦῧ',
  'ω': 'ώὠὡὢὣὤὥὦὧὼώᾠᾡᾢᾣᾤᾥᾦᾧῲῳῴῶῷ',
};
