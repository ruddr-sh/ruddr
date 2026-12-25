import 'dart:convert';

import 'package:flutter/services.dart';

import 'drawn_type.dart';

/// Loads every font family the app declares, as its font manifest lists them,
/// which are those its words are read to be in ([DrawnType]).
///
/// Tests otherwise set all text in the test font, whose glyphs are squares.
Future<void> loadAppFonts() async {
  final manifest =
      jsonDecode(await rootBundle.loadString('FontManifest.json'))
          as List<dynamic>;
  for (final family in manifest.cast<Map<String, dynamic>>()) {
    final loader = FontLoader(family['family'] as String);
    for (final font
        in (family['fonts'] as List<dynamic>).cast<Map<String, dynamic>>()) {
      loader.addFont(rootBundle.load(font['asset'] as String));
    }
    await loader.load();
    DrawnType.families.add(family['family'] as String);
  }
}

/// The assets of [family], as the font manifest lists them.
Future<List<String>> fontAssetsOf(String family) async {
  final manifest =
      jsonDecode(await rootBundle.loadString('FontManifest.json'))
          as List<dynamic>;
  return [
    for (final each in manifest.cast<Map<String, dynamic>>())
      if (each['family'] == family)
        for (final font
            in (each['fonts'] as List<dynamic>).cast<Map<String, dynamic>>())
          font['asset'] as String,
  ];
}

/// The glyph [font], a TrueType or OpenType file, draws [character] with, as
/// its character map's Unicode table says: 0, its missing glyph, for one it
/// lacks.
int glyphOf(ByteData font, int character) {
  final cmap = _table(font, 'cmap');
  // The table for all of Unicode (format 12), else the one for its first
  // plane (format 4).
  int? full;
  int? first;
  for (var index = 0; index < font.getUint16(cmap + 2); index++) {
    final record = cmap + 4 + 8 * index;
    final table = cmap + font.getUint32(record + 4);
    switch ((font.getUint16(record), font.getUint16(record + 2))) {
      case (3, 10) || (0, 4) || (0, 6) when font.getUint16(table) == 12:
        full ??= table;
      case (3, 1) || (0, 3) when font.getUint16(table) == 4:
        first ??= table;
    }
  }
  if (full != null) return _glyphOf12(font, full, character);
  if (first != null) return _glyphOf4(font, first, character);
  throw StateError('no Unicode character map');
}

/// The glyph [font] draws [character] with where U+FE0E after it asks for it
/// as text, as its character map's table of variations gives it one of its
/// own: 0 where it gives none.
int textGlyphOf(ByteData font, int character) {
  final cmap = _table(font, 'cmap');
  int three(int at) => font.getUint8(at) << 16 | font.getUint16(at + 1);
  for (var index = 0; index < font.getUint16(cmap + 2); index++) {
    final table = cmap + font.getUint32(cmap + 8 + 8 * index);
    if (font.getUint16(table) != 14) continue;
    for (var each = 0; each < font.getUint32(table + 6); each++) {
      final selector = table + 10 + 11 * each;
      final own = font.getUint32(selector + 7);
      if (three(selector) != 0xFE0E || own == 0) continue;
      for (var at = 0; at < font.getUint32(table + own); at++) {
        final glyph = table + own + 4 + 5 * at;
        if (three(glyph) == character) return font.getUint16(glyph + 3);
      }
    }
  }
  return 0;
}

/// Where the table tagged [tag] starts in [font].
int _table(ByteData font, String tag) {
  final wanted = tag.codeUnits.fold(0, (tagged, unit) => tagged << 8 | unit);
  for (var index = 0; index < font.getUint16(4); index++) {
    final record = 12 + 16 * index;
    if (font.getUint32(record) == wanted) return font.getUint32(record + 8);
  }
  throw StateError('no $tag table');
}

int _glyphOf12(ByteData font, int table, int character) {
  for (var index = 0; index < font.getUint32(table + 12); index++) {
    final group = table + 16 + 12 * index;
    final start = font.getUint32(group);
    if (character >= start && character <= font.getUint32(group + 4)) {
      return font.getUint32(group + 8) + character - start;
    }
  }
  return 0;
}

int _glyphOf4(ByteData font, int table, int character) {
  final segments = font.getUint16(table + 6) ~/ 2;
  final ends = table + 14;
  final starts = ends + 2 * segments + 2;
  final deltas = starts + 2 * segments;
  final offsets = deltas + 2 * segments;
  for (var index = 0; index < segments; index++) {
    final start = font.getUint16(starts + 2 * index);
    if (character > font.getUint16(ends + 2 * index)) continue;
    if (character < start) return 0;
    final delta = font.getInt16(deltas + 2 * index);
    final offset = font.getUint16(offsets + 2 * index);
    if (offset == 0) return (character + delta) & 0xFFFF;
    final at = offsets + 2 * index + offset + 2 * (character - start);
    final glyph = font.getUint16(at);
    return glyph == 0 ? 0 : (glyph + delta) & 0xFFFF;
  }
  return 0;
}
