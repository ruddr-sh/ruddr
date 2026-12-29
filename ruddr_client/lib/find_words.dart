/// What a Find in a chat looks for (S758, A550; design page 129, *Find in a
/// chat*): the one reading of the words you type, by which the server finds
/// what holds them and the app lights them in what it draws. Apart from the
/// client's main library, as it holds no protocol.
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
    final folded = foldWords(text).text;
    return _patterns.every(folded.contains);
  }

  /// Where any of them stand in [text], in its order, those that meet or
  /// overlap as one.
  List<({int start, int end})> marksIn(String text) {
    if (isEmpty) return const [];
    final folded = foldWords(text);
    final found = [
      for (final pattern in _patterns)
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

  /// What finds each, any run of spaces standing for the ones in quotes.
  late final _patterns = [
    for (final part in parts)
      RegExp(part.split(' ').map(RegExp.escape).join(r'\s+')),
  ];
}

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
