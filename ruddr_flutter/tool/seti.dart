/// Writes Seti, VS Code's own file icons (review.md, *File icons*;
/// review-r5/p1 A), from what a VS Code install ships:
///
/// - its font, `extensions/theme-seti/icons/seti.woff`, as
///   `assets/fonts/seti/seti.ttf`, its tables as they come, unpacked from
///   WOFF, which Flutter doesn't read on every platform;
/// - its notice, `extensions/theme-seti/ThirdPartyNotices.txt`, beside it;
/// - its map, `extensions/theme-seti/icons/vs-seti-icon-theme.json`, and the
///   languages VS Code's built-in extensions name it by
///   (`extensions/*/package.json`), as lib/src/model/seti_map.dart, with
///   Seti's notice and VS Code's at its head.
///
/// Run it from ruddr_flutter with the folder of the install's
/// `resources/app`: `dart run tool/seti.dart <resources/app>`.
library;

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

/// Seti's inks by the names seti-ui gives them (`styles/ui-variables.less`),
/// by their dark colour in VS Code's map.
const _inks = {
  '#519aba': 'blue',
  '#4d5a5e': 'grey',
  '#6d8086': 'greyLight',
  '#8dc149': 'green',
  '#e37933': 'orange',
  '#f55385': 'pink',
  '#a074c4': 'purple',
  '#cc3e44': 'red',
  '#d4d7d6': 'white',
  '#cbcb41': 'yellow',
  '#41535b': 'ignore',
};

void main(List<String> args) {
  if (args.length != 1) {
    stderr.writeln('usage: dart run tool/seti.dart <VS Code resources/app>');
    exit(64);
  }
  final app = args.single;
  final theme = '$app/extensions/theme-seti';
  final vscode = _json('$app/package.json')['version'] as String;
  final map = _json('$theme/icons/vs-seti-icon-theme.json');

  Directory('assets/fonts/seti').createSync(recursive: true);
  File(
    'assets/fonts/seti/seti.ttf',
  ).writeAsBytesSync(_sfntOf(File('$theme/icons/seti.woff').readAsBytesSync()));
  File(
    '$theme/ThirdPartyNotices.txt',
  ).copySync('assets/fonts/seti/ThirdPartyNotices.txt');

  final seti = RegExp(r'commit/(\w{7})').firstMatch('${map['version']}')![1];
  final out = StringBuffer()
    ..write(_headOf(vscode, seti!, '$theme/ThirdPartyNotices.txt'))
    ..writeln()
    ..writeln("import 'dart:ui' show Color;")
    ..writeln();
  _writeIcons(out, map);
  _writeLanguages(out, app);
  File('lib/src/model/seti_map.dart').writeAsStringSync(out.toString());
  final format = Process.runSync('dart', [
    'format',
    'lib/src/model/seti_map.dart',
  ]);
  if (format.exitCode != 0) throw StateError('${format.stderr}');
  stdout.writeln('Seti of VS Code $vscode, seti-ui at $seti, written');
}

Map<String, Object?> _json(String path) =>
    jsonDecode(File(path).readAsStringSync()) as Map<String, Object?>;

/// Each mark, its inks dark and light, and what names a file's mark: its
/// light theme's map is its dark one's, each mark's `_light` twin in the
/// same glyph, which this checks.
void _writeIcons(StringBuffer out, Map<String, Object?> map) {
  final icons = map['iconDefinitions'] as Map<String, Object?>;
  final light = map['light'] as Map<String, Object?>;
  final lights = <String, String>{};
  final marks = <String, (int, String?)>{};
  for (final MapEntry(key: id, value: icon as Map) in icons.entries) {
    if (id.endsWith('_light')) continue;
    final glyph = int.parse(
      (icon['fontCharacter'] as String).substring(1),
      radix: 16,
    );
    final dark = (icon['fontColor'] as String?)?.toLowerCase();
    final ink = dark == null ? null : _inks[dark];
    if (dark != null && ink == null) throw StateError('$id: ink $dark');
    marks[id] = (glyph, ink);
    if (icons['${id}_light'] case final Map twin) {
      if (twin['fontCharacter'] != icon['fontCharacter']) {
        throw StateError('${id}_light: another glyph');
      }
      final colour = (twin['fontColor'] as String).toLowerCase();
      if ((lights[dark!] ??= colour) != colour) {
        throw StateError('${id}_light: $dark lightens to two colours');
      }
    }
  }
  for (final kind in ['fileExtensions', 'fileNames', 'languageIds']) {
    final dark = map[kind] as Map<String, Object?>;
    for (final MapEntry(:key, :value) in (light[kind] as Map).entries) {
      if (value != '${dark[key]}_light') throw StateError('$kind $key');
    }
  }
  if (light['file'] != '${map['file']}_light') throw StateError('file');

  String colour(String hex) => 'Color(0xFF${hex.substring(1).toUpperCase()})';
  out
    ..writeln("/// Seti's inks, by the names seti-ui gives them.")
    ..writeln('enum SetiInk { ${_inks.values.join(', ')} }')
    ..writeln()
    ..writeln("/// Seti's inks in a dark theme, in [SetiInk]'s order.")
    ..writeln('const setiDark = <Color>[');
  for (final dark in _inks.keys) {
    out.writeln('  ${colour(dark)},');
  }
  out
    ..writeln('];')
    ..writeln()
    ..writeln("/// Seti's inks in a light theme, in [SetiInk]'s order.")
    ..writeln('const setiLight = <Color>[');
  for (final dark in _inks.keys) {
    out.writeln('  ${colour(lights[dark]!)},');
  }
  out
    ..writeln('];')
    ..writeln()
    ..writeln("/// A mark of Seti's: its [glyph] in Seti's font, in its [ink];")
    ..writeln("/// none for one in its label's colour.")
    ..writeln('typedef SetiIcon = ({int glyph, SetiInk? ink});')
    ..writeln()
    ..writeln("/// Seti's marks, by their ids.")
    ..writeln('const setiIcons = <String, SetiIcon>{');
  for (final MapEntry(key: id, value: (glyph, ink)) in marks.entries) {
    out.writeln(
      "  '$id': (glyph: 0x${glyph.toRadixString(16).toUpperCase()}, "
      'ink: ${ink == null ? 'null' : 'SetiInk.$ink'}),',
    );
  }
  out
    ..writeln('};')
    ..writeln()
    ..writeln("/// The mark of a file Seti doesn't know: its plain one.")
    ..writeln("const setiFile = '${map['file']}';")
    ..writeln();
  _writeMap(
    out,
    'setiFileNames',
    "Seti's mark of a file by its whole name, in lower case.",
    map['fileNames'] as Map<String, Object?>,
  );
  _writeMap(
    out,
    'setiFileExtensions',
    "Seti's mark of a file by an extension, in lower case and without its "
        'first dot: `spy.yaml` or `yaml`.',
    map['fileExtensions'] as Map<String, Object?>,
  );
  _writeMap(
    out,
    'setiLanguageIds',
    "Seti's mark of a file by its language, VS Code's id for it.",
    map['languageIds'] as Map<String, Object?>,
  );
}

/// The languages VS Code's built-in extensions contribute, by each
/// extension's folder in order, a later one's taking a name, a pattern or
/// an extension an earlier one gave, as VS Code's last registered does.
void _writeLanguages(StringBuffer out, String app) {
  final names = <String, String>{};
  final patterns = <String, String>{};
  final extensions = <String, String>{};
  final folders =
      Directory('$app/extensions').listSync().whereType<Directory>().toList()
        ..sort((a, b) => a.path.compareTo(b.path));
  for (final folder in folders) {
    final manifest = File('${folder.path}/package.json');
    if (!manifest.existsSync()) continue;
    final contributes = _json(manifest.path)['contributes'];
    if (contributes is! Map) continue;
    for (final language in (contributes['languages'] as List?) ?? const []) {
      final id = language['id'] as String;
      for (final name in (language['filenames'] as List?) ?? const []) {
        names[(name as String).toLowerCase()] = id;
      }
      for (final pattern
          in (language['filenamePatterns'] as List?) ?? const []) {
        patterns[(pattern as String).toLowerCase()] = id;
      }
      for (final extension in (language['extensions'] as List?) ?? const []) {
        extensions[(extension as String).toLowerCase()] = id;
      }
    }
  }
  _writeMap(
    out,
    'languageNames',
    "VS Code's language of a file by its whole name, in lower case.",
    names,
  );
  _writeMap(
    out,
    'languagePatterns',
    "VS Code's language of a file by a pattern, in lower case: on its path "
        'when the pattern has a `/`, else on its name.',
    patterns,
  );
  _writeMap(
    out,
    'languageExtensions',
    "VS Code's language of a file by the end of its name, in lower case: "
        'an extension such as `.dart`, or a name such as '
        '`language-configuration.json`.',
    extensions,
  );
}

/// seti_map.dart's head: what it is, of VS Code [vscode] and seti-ui at
/// [seti], and Seti's notice, from VS Code's [notices] file for it, then
/// VS Code's.
String _headOf(String vscode, String seti, String notices) =>
    _comment(
      '//',
      "Seti's map, as VS Code $vscode ships it (seti-ui at $seti), and the "
          'languages its built-in extensions name it by: written by '
          "tool/seti.dart, never typed. Seti's notice, MIT, which also ships "
          'beside its font (assets/fonts/seti/ThirdPartyNotices.txt), then '
          "VS Code's, MIT:",
    ) +
    _noticeOf(_setiNotice(notices)) +
    _noticeOf(_vsCodeNotice);

/// Seti's notice in VS Code's [notices] file for it: from its copyright's
/// line to the file's end, its lines as they are.
String _setiNotice(String notices) {
  final lines = File(
    notices,
  ).readAsStringSync().replaceAll('\r\n', '\n').trimRight().split('\n');
  final from = lines.indexWhere((line) => line.startsWith('Copyright'));
  if (from < 0) throw StateError('$notices holds no copyright');
  return lines.sublist(from).join('\n');
}

/// VS Code's notice: its repository's LICENSE.txt.
const _vsCodeNotice = '''
MIT License

Copyright (c) 2015 - present Microsoft Corporation

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.''';

/// [notice] as comment lines, as it's written, after an empty one.
String _noticeOf(String notice) {
  final out = StringBuffer()..writeln('//');
  for (final line in notice.split('\n')) {
    out.writeln(line.isEmpty ? '//' : '// $line');
  }
  return out.toString();
}

/// [text] as comment lines opening with [mark], none longer than 80.
String _comment(String mark, String text) {
  final out = StringBuffer();
  var line = mark;
  for (final word in text.split(' ')) {
    if (line.length + 1 + word.length > 80) {
      out.writeln(line);
      line = mark;
    }
    line = '$line $word';
  }
  return (out..writeln(line)).toString();
}

void _writeMap(
  StringBuffer out,
  String name,
  String doc,
  Map<String, Object?> map,
) {
  out
    ..write(_comment('///', doc))
    ..writeln('const $name = <String, String>{');
  for (final MapEntry(:key, :value) in map.entries) {
    out.writeln(
      '  ${jsonEncode(key).replaceAll(r'$', r'\$')}: '
      "'$value',",
    );
  }
  out
    ..writeln('};')
    ..writeln();
}

/// [woff]'s font as an sfnt: its header, its table directory, then each
/// table, inflated where WOFF packed it, at four-byte bounds, as the
/// directory says (W3C's WOFF 1.0, section 5).
Uint8List _sfntOf(Uint8List woff) {
  final source = ByteData.sublistView(woff);
  if (source.getUint32(0) != 0x774F4646) throw StateError('not a WOFF');
  final flavor = source.getUint32(4);
  final count = source.getUint16(12);
  final tables = <(int, int, Uint8List)>[];
  for (var at = 0; at < count; at++) {
    final entry = 44 + at * 20;
    final tag = source.getUint32(entry);
    final offset = source.getUint32(entry + 4);
    final packed = source.getUint32(entry + 8);
    final length = source.getUint32(entry + 12);
    final checksum = source.getUint32(entry + 16);
    final bytes = woff.sublist(offset, offset + packed);
    final table = packed == length
        ? bytes
        : Uint8List.fromList(zlib.decode(bytes));
    if (table.length != length) throw StateError('table $tag: $length');
    tables.add((tag, checksum, table));
  }
  var search = 1;
  var selector = 0;
  while (search * 2 <= count) {
    search *= 2;
    selector++;
  }
  final out = BytesBuilder();
  final header = ByteData(12 + 16 * count)
    ..setUint32(0, flavor)
    ..setUint16(4, count)
    ..setUint16(6, search * 16)
    ..setUint16(8, selector)
    ..setUint16(10, count * 16 - search * 16);
  var offset = 12 + 16 * count;
  for (final (at, (tag, checksum, table)) in tables.indexed) {
    header
      ..setUint32(12 + at * 16, tag)
      ..setUint32(16 + at * 16, checksum)
      ..setUint32(20 + at * 16, offset)
      ..setUint32(24 + at * 16, table.length);
    offset += (table.length + 3) & ~3;
  }
  out.add(header.buffer.asUint8List());
  for (final (_, _, table) in tables) {
    out
      ..add(table)
      ..add(Uint8List((4 - table.length % 4) % 4));
  }
  return out.toBytes();
}
