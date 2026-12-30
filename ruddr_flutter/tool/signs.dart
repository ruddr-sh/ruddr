/// Writes the bundled fonts that hold signs of an emoji's own without them,
/// so that your system draws those, in colour (chat.md, *JetBrains Mono for
/// code*; assets/fonts/README.md):
///
/// - Ruddr Signs, every style's fallback, from JuliaMono as released, under a
///   name of its own, since JuliaMono's license reserves its name;
/// - JetBrains Mono, the chat's code, and the pages' at 500 too (A633), from
///   itself as released, under its name, which its license doesn't reserve.
///
/// What goes is each character Unicode shows as an emoji by itself
/// (`Emoji_Presentation`), out of the font's character map alone: no glyph
/// changes, and neither does any other character's. One with U+FE0E after it,
/// which asks for it as text, keeps the font's glyph.
///
/// Run it from ruddr_flutter with Unicode's emoji-data.txt and the fonts as
/// released:
/// `dart run tool/signs.dart <emoji-data.txt> <JuliaMono-Regular.ttf> <JetBrainsMono-Regular.ttf> <JetBrainsMono-Medium.ttf>`.
library;

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

/// U+FE0E, after a character asked for as text.
const _asText = 0xFE0E;

/// A font's tables, by their tags.
typedef _Tables = Map<String, Uint8List>;

void main(List<String> args) {
  if (args.length != 4) {
    stderr.writeln(
      'usage: dart run tool/signs.dart <emoji-data.txt> '
      '<JuliaMono-Regular.ttf> <JetBrainsMono-Regular.ttf> '
      '<JetBrainsMono-Medium.ttf>',
    );
    exit(64);
  }
  final [data, julia, jetBrains, jetBrainsMedium] = args;
  final emoji = _emojiOf(File(data).readAsLinesSync());
  _write(
    'assets/fonts/ruddr_signs/RuddrSigns-Regular.ttf',
    _without(emoji, _tablesOf(File(julia).readAsBytesSync()), renamed: true),
  );
  _write(
    'assets/fonts/jetbrains_mono/JetBrainsMono-Regular.ttf',
    _without(emoji, _tablesOf(File(jetBrains).readAsBytesSync())),
  );
  _write(
    'assets/fonts/jetbrains_mono/JetBrainsMono-Medium.ttf',
    _without(emoji, _tablesOf(File(jetBrainsMedium).readAsBytesSync())),
  );
}

void _write(String path, _Tables tables) {
  File(path)
    ..parent.createSync(recursive: true)
    ..writeAsBytesSync(_sfntOf(tables));
  stdout.writeln('$path, written');
}

/// The characters that [lines], emoji-data.txt's, give `Emoji_Presentation`.
Set<int> _emojiOf(List<String> lines) => {
  for (final line in lines)
    if (RegExp(
          r'^([0-9A-F]+)(?:\.\.([0-9A-F]+))?\s*;\s*Emoji_Presentation\b',
        ).firstMatch(line)
        case final range?)
      for (
        var each = int.parse(range[1]!, radix: 16);
        each <= int.parse(range[2] ?? range[1]!, radix: 16);
        each++
      )
        each,
};

/// [tables] with no character of [emoji], but where it's asked for as text;
/// [renamed], under the name Ruddr Signs.
_Tables _without(Set<int> emoji, _Tables tables, {bool renamed = false}) => {
  for (final MapEntry(key: tag, value: table) in tables.entries)
    // Its signature is the released file's.
    if (tag != 'DSIG')
      tag: switch (tag) {
        'cmap' => _charactersWithout(emoji, table),
        'name' when renamed => _renamed(table),
        _ => table,
      },
};

/// [cmap] with no character of [emoji] in the table of each of its
/// encodings, and with each given its glyph before U+FE0E.
Uint8List _charactersWithout(Set<int> emoji, Uint8List cmap) {
  final data = ByteData.sublistView(cmap);
  final glyphs = <int, int>{};
  final written = <int, Uint8List>{};
  final records = <(int, int, int)>[];
  int? variations;
  for (var index = 0; index < data.getUint16(2); index++) {
    final record = 4 + 8 * index;
    final at = data.getUint32(record + 4);
    records.add((data.getUint16(record), data.getUint16(record + 2), at));
    switch (data.getUint16(at)) {
      case 14:
        variations = at;
      case final format && (4 || 12):
        final all = format == 4 ? _readFirst(data, at) : _readFull(data, at);
        glyphs.addAll(all);
        final kept = {
          for (final MapEntry(:key, :value) in all.entries)
            if (!emoji.contains(key)) key: value,
        };
        written[at] = format == 4 ? _writeFirst(kept) : _writeFull(kept);
      case final format:
        throw StateError('a character map in format $format');
    }
  }
  final text = {for (final character in emoji) character: ?glyphs[character]};
  final varied = _writeVariations(data, variations, text);
  if (variations == null) {
    records.add((0, 5, -1));
    written[-1] = varied;
  } else {
    written[variations] = varied;
  }
  records.sort(
    (a, b) => a.$1 != b.$1 ? a.$1.compareTo(b.$1) : a.$2.compareTo(b.$2),
  );
  final head = ByteData(4 + 8 * records.length)..setUint16(2, records.length);
  final body = BytesBuilder();
  final starts = <int, int>{};
  for (final (index, (platform, encoding, at)) in records.indexed) {
    final start = starts[at] ??= () {
      final start = head.lengthInBytes + body.length;
      body
        ..add(written[at]!)
        ..add(Uint8List((4 - body.length % 4) % 4));
      return start;
    }();
    head
      ..setUint16(4 + 8 * index, platform)
      ..setUint16(6 + 8 * index, encoding)
      ..setUint32(8 + 8 * index, start);
  }
  return (BytesBuilder()
        ..add(head.buffer.asUint8List())
        ..add(body.toBytes()))
      .toBytes();
}

/// The characters of the first plane and their glyphs, of the format 4 table
/// [at].
Map<int, int> _readFirst(ByteData data, int at) {
  final segments = data.getUint16(at + 6) ~/ 2;
  final ends = at + 14;
  final starts = ends + 2 * segments + 2;
  final deltas = starts + 2 * segments;
  final offsets = deltas + 2 * segments;
  final glyphs = <int, int>{};
  for (var index = 0; index < segments; index++) {
    final start = data.getUint16(starts + 2 * index);
    final delta = data.getUint16(deltas + 2 * index);
    final offset = data.getUint16(offsets + 2 * index);
    for (
      var each = start;
      each <= data.getUint16(ends + 2 * index) && each < 0xFFFF;
      each++
    ) {
      final glyph = offset == 0
          ? each
          : data.getUint16(offsets + 2 * index + offset + 2 * (each - start));
      if (offset != 0 && glyph == 0) continue;
      final drawn = (glyph + delta) & 0xFFFF;
      if (drawn != 0) glyphs[each] = drawn;
    }
  }
  return glyphs;
}

/// Every character and its glyph, of the format 12 table [at].
Map<int, int> _readFull(ByteData data, int at) => {
  for (var index = 0; index < data.getUint32(at + 12); index++)
    for (
      var each = data.getUint32(at + 16 + 12 * index);
      each <= data.getUint32(at + 20 + 12 * index);
      each++
    )
      each:
          data.getUint32(at + 24 + 12 * index) +
          each -
          data.getUint32(at + 16 + 12 * index),
};

/// [glyphs] in runs whose characters and glyphs both follow on, in order.
List<({int first, int last, int glyph})> _runsOf(Map<int, int> glyphs) {
  final runs = <({int first, int last, int glyph})>[];
  for (final each in glyphs.keys.toList()..sort()) {
    final glyph = glyphs[each]!;
    if (runs.lastOrNull case (
      :final first,
      :final last,
      glyph: final from,
    ) when each == last + 1 && glyph == from + each - first) {
      runs.last = (first: first, last: each, glyph: from);
    } else {
      runs.add((first: each, last: each, glyph: glyph));
    }
  }
  return runs;
}

/// [glyphs] as a format 4 table.
Uint8List _writeFirst(Map<int, int> glyphs) {
  final runs = [..._runsOf(glyphs), (first: 0xFFFF, last: 0xFFFF, glyph: 0)];
  final count = runs.length;
  var search = 1;
  var selector = 0;
  while (search * 2 <= count) {
    search *= 2;
    selector++;
  }
  final length = 16 + 8 * count;
  if (length > 0xFFFF) throw StateError('$count runs, too many for format 4');
  final table = ByteData(length)
    ..setUint16(0, 4)
    ..setUint16(2, length)
    ..setUint16(6, 2 * count)
    ..setUint16(8, 2 * search)
    ..setUint16(10, selector)
    ..setUint16(12, 2 * (count - search));
  for (final (index, (:first, :last, :glyph)) in runs.indexed) {
    table
      ..setUint16(14 + 2 * index, last)
      ..setUint16(16 + 2 * (count + index), first)
      ..setUint16(16 + 2 * (2 * count + index), (glyph - first) & 0xFFFF);
  }
  return table.buffer.asUint8List();
}

/// [glyphs] as a format 12 table.
Uint8List _writeFull(Map<int, int> glyphs) {
  final runs = _runsOf(glyphs);
  final table = ByteData(16 + 12 * runs.length)
    ..setUint16(0, 12)
    ..setUint32(4, 16 + 12 * runs.length)
    ..setUint32(12, runs.length);
  for (final (index, (:first, :last, :glyph)) in runs.indexed) {
    table
      ..setUint32(16 + 12 * index, first)
      ..setUint32(20 + 12 * index, last)
      ..setUint32(24 + 12 * index, glyph);
  }
  return table.buffer.asUint8List();
}

/// The format 14 table [at], or a new one with none, with each character of
/// [text] given its glyph before U+FE0E, whatever it gave it there.
Uint8List _writeVariations(ByteData data, int? at, Map<int, int> text) {
  int three(int from) => data.getUint8(from) << 16 | data.getUint16(from + 1);
  final selectors = <int, ({List<(int, int)> plain, Map<int, int> glyphs})>{
    _asText: (plain: [], glyphs: {}),
  };
  for (var index = 0; at != null && index < data.getUint32(at + 6); index++) {
    final record = at + 10 + 11 * index;
    final plain = data.getUint32(record + 3);
    final own = data.getUint32(record + 7);
    selectors[three(record)] = (
      plain: [
        if (plain != 0)
          for (var each = 0; each < data.getUint32(at + plain); each++)
            (
              three(at + plain + 4 + 4 * each),
              data.getUint8(at + plain + 7 + 4 * each),
            ),
      ],
      glyphs: {
        if (own != 0)
          for (var each = 0; each < data.getUint32(at + own); each++)
            three(at + own + 4 + 5 * each): data.getUint16(
              at + own + 7 + 5 * each,
            ),
      },
    );
  }
  final (:plain, :glyphs) = selectors[_asText]!;
  selectors[_asText] = (
    // A character no longer in the map has no plain glyph to give.
    plain: [
      for (final (first, more) in plain)
        for (var each = first; each <= first + more; each++)
          if (!text.containsKey(each)) (each, 0),
    ],
    glyphs: {...glyphs, ...text},
  );
  final sorted = selectors.keys.toList()..sort();
  final head = ByteData(10 + 11 * sorted.length)
    ..setUint16(0, 14)
    ..setUint32(6, sorted.length);
  void putThree(ByteData into, int from, int value) => into
    ..setUint8(from, value >> 16)
    ..setUint16(from + 1, value & 0xFFFF);
  final body = BytesBuilder();
  for (final (index, selector) in sorted.indexed) {
    final (:plain, :glyphs) = selectors[selector]!;
    final record = 10 + 11 * index;
    putThree(head, record, selector);
    if (plain.isNotEmpty) {
      head.setUint32(record + 3, head.lengthInBytes + body.length);
      final table = ByteData(4 + 4 * plain.length)..setUint32(0, plain.length);
      for (final (each, (first, more)) in plain.indexed) {
        putThree(table, 4 + 4 * each, first);
        table.setUint8(7 + 4 * each, more);
      }
      body.add(table.buffer.asUint8List());
    }
    if (glyphs.isNotEmpty) {
      head.setUint32(record + 7, head.lengthInBytes + body.length);
      final table = ByteData(4 + 5 * glyphs.length)
        ..setUint32(0, glyphs.length);
      for (final (each, character) in (glyphs.keys.toList()..sort()).indexed) {
        putThree(table, 4 + 5 * each, character);
        table.setUint16(7 + 5 * each, glyphs[character]!);
      }
      body.add(table.buffer.asUint8List());
    }
  }
  head.setUint32(2, head.lengthInBytes + body.length);
  return (BytesBuilder()
        ..add(head.buffer.asUint8List())
        ..add(body.toBytes()))
      .toBytes();
}

/// [table], a font's names, with JuliaMono's as Ruddr Signs, but for whose
/// it is and its license.
Uint8List _renamed(Uint8List table) {
  final data = ByteData.sublistView(table);
  final count = data.getUint16(2);
  final words = data.getUint16(4);
  final head = ByteData(6 + 12 * count)
    ..setUint16(2, count)
    ..setUint16(4, 6 + 12 * count);
  final body = BytesBuilder();
  for (var index = 0; index < count; index++) {
    final record = 6 + 12 * index;
    if (data.getUint16(0) != 0 || data.getUint16(record) != 3) {
      throw StateError('a name that is not one of Windows');
    }
    for (var each = 0; each < 8; each += 2) {
      head.setUint16(record + each, data.getUint16(record + each));
    }
    final from = words + data.getUint16(record + 10);
    var name = String.fromCharCodes([
      for (var each = 0; each < data.getUint16(record + 8); each += 2)
        data.getUint16(from + each),
    ]);
    name = switch (data.getUint16(record + 6)) {
      // PostScript's holds no space, nor does the font's own id.
      3 || 6 => name.replaceAll('JuliaMono', 'RuddrSigns'),
      1 || 4 || 16 => name.replaceAll('JuliaMono', 'Ruddr Signs'),
      _ => name,
    };
    head
      ..setUint16(record + 8, 2 * name.length)
      ..setUint16(record + 10, body.length);
    for (final unit in name.codeUnits) {
      body
        ..addByte(unit >> 8)
        ..addByte(unit & 0xFF);
    }
  }
  return (BytesBuilder()
        ..add(head.buffer.asUint8List())
        ..add(body.toBytes()))
      .toBytes();
}

_Tables _tablesOf(Uint8List font) {
  final data = ByteData.sublistView(font);
  return {
    for (var index = 0; index < data.getUint16(4); index++)
      latin1.decode(
        font.sublist(12 + 16 * index, 16 + 16 * index),
      ): Uint8List.fromList(
        font.sublist(
          data.getUint32(20 + 16 * index),
          data.getUint32(20 + 16 * index) + data.getUint32(24 + 16 * index),
        ),
      ),
  };
}

/// [tables] as a TrueType file, its sums made again.
Uint8List _sfntOf(_Tables tables) {
  final tags = tables.keys.toList()..sort();
  final count = tags.length;
  var search = 1;
  var selector = 0;
  while (search * 2 <= count) {
    search *= 2;
    selector++;
  }
  final head = ByteData(12 + 16 * count)
    ..setUint32(0, 0x00010000)
    ..setUint16(4, count)
    ..setUint16(6, search * 16)
    ..setUint16(8, selector)
    ..setUint16(10, count * 16 - search * 16);
  ByteData.sublistView(tables['head']!).setUint32(8, 0);
  final body = BytesBuilder();
  late final int whole;
  for (final (index, tag) in tags.indexed) {
    final table = tables[tag]!;
    final at = head.lengthInBytes + body.length;
    if (tag == 'head') whole = at;
    head.buffer.asUint8List().setAll(12 + 16 * index, latin1.encode(tag));
    head
      ..setUint32(16 + 16 * index, _sumOf(table))
      ..setUint32(20 + 16 * index, at)
      ..setUint32(24 + 16 * index, table.length);
    body
      ..add(table)
      ..add(Uint8List((4 - table.length % 4) % 4));
  }
  final font =
      (BytesBuilder()
            ..add(head.buffer.asUint8List())
            ..add(body.toBytes()))
          .toBytes();
  ByteData.sublistView(
    font,
  ).setUint32(whole + 8, (0xB1B0AFBA - _sumOf(font)) & 0xFFFFFFFF);
  return font;
}

/// The sum of [bytes]' 32-bit words, the last filled with zeros.
int _sumOf(Uint8List bytes) {
  final padded = Uint8List((bytes.length + 3) & ~3)..setAll(0, bytes);
  final data = ByteData.sublistView(padded);
  var sum = 0;
  for (var at = 0; at < padded.length; at += 4) {
    sum = (sum + data.getUint32(at)) & 0xFFFFFFFF;
  }
  return sum;
}
