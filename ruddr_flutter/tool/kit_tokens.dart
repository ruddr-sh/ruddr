/// Writes the kit's colour tokens from the app's palette, light and dark
/// (L303; fidelity/p1 A; pages.md, *A drawing stays true to the app*: "The
/// kit's tokens are made from the app's theme, never typed").
///
/// Two files hold them, each between its markers: design/shell/app.css,
/// which the design pages draw the app with, takes every colour of
/// [Palette] but code's inks; ruddr_client/lib/page_kit.dart, which every
/// agent's page bakes, takes the ones it has always had ([kitTokenNames]).
/// A token the palette has no field for stays typed outside the markers.
///
/// Run it from ruddr_flutter, as Flutter's engine draws the palette's
/// colours: `flutter test tool/kit_tokens.dart`. The check
/// (test/theme/kit_tokens_test.dart) fails while either file differs from
/// what it writes, naming each token.
library;

import 'dart:io';

import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/theme/palette.dart';

/// The palette's colours as custom properties, in the palette's order:
/// `--ink-3` is [Palette.ink3].
final Map<String, String Function(Palette)> paletteTokens = {
  '--page': (p) => _colour(p.page),
  '--surface': (p) => _colour(p.surface),
  '--hover': (p) => _colour(p.hover),
  '--hover-raised': (p) => _colour(p.hoverRaised),
  '--well': (p) => _colour(p.well),
  '--line': (p) => _colour(p.line),
  '--line-2': (p) => _colour(p.line2),
  '--ink': (p) => _colour(p.ink),
  '--ink-2': (p) => _colour(p.ink2),
  '--ink-3': (p) => _colour(p.ink3),
  '--ink-4': (p) => _colour(p.ink4),
  '--accent': (p) => _colour(p.accent),
  '--on-accent': (p) => _colour(p.onAccent),
  '--accent-soft': (p) => _colour(p.accentSoft),
  '--flash': (p) => _colour(p.flash),
  '--negative': (p) => _colour(p.negative),
  '--on-negative': (p) => _colour(p.onNegative),
  '--negative-soft': (p) => _colour(p.negativeSoft),
  '--positive': (p) => _colour(p.positive),
  '--positive-soft': (p) => _colour(p.positiveSoft),
  '--level-ok': (p) => _colour(p.levelOk),
  '--level-warn': (p) => _colour(p.levelWarn),
  '--level-bad': (p) => _colour(p.levelBad),
  '--kind-1': (p) => _colour(p.kind1),
  '--kind-2': (p) => _colour(p.kind2),
  '--kind-3': (p) => _colour(p.kind3),
  '--kind-4': (p) => _colour(p.kind4),
  '--me': (p) => _colour(p.me),
  '--code': (p) => _colour(p.code),
  '--scrim': (p) => _colour(p.scrim),
  '--shadow-1': (p) => _shadow(p.shadow1),
  '--shadow-2': (p) => _shadow(p.shadow2),
  '--knob': (p) => _colour(p.knob),
  '--screen-bg': (p) => _colour(p.screenBg),
  '--screen-ink': (p) => _colour(p.screenInk),
  '--screen-dim': (p) => _colour(p.screenDim),
  '--screen-hi': (p) => _colour(p.screenHi),
  '--screen-sel': (p) => _colour(p.screenSel),
};

/// The palette's tokens the page kit takes: those it had when it was
/// typed, as every page bakes the kit, and no page outside design/ draws
/// the app's kinds, levels or screens.
const kitTokenNames = [
  '--page',
  '--surface',
  '--hover',
  '--hover-raised',
  '--well',
  '--line',
  '--line-2',
  '--ink',
  '--ink-2',
  '--ink-3',
  '--ink-4',
  '--accent',
  '--on-accent',
  '--accent-soft',
  '--negative',
  '--negative-soft',
  '--positive',
  '--positive-soft',
  '--code',
  '--shadow-1',
  '--shadow-2',
];

/// A file the tool writes, from ruddr_flutter.
enum KitFile {
  appCss('../design/shell/app.css'),
  pageKit('../ruddr_client/lib/page_kit.dart');

  const KitFile(this.path);

  final String path;

  /// The tokens it takes.
  List<String> get tokens =>
      this == appCss ? paletteTokens.keys.toList() : kitTokenNames;

  /// [source] with its markers' blocks written from [light] and [dark].
  String write(String source, {required Palette light, required Palette dark}) {
    final lines = source.split('\n');
    final written = <String>[];
    var at = 0;
    for (final region in _regions(lines)) {
      written
        ..addAll(lines.sublist(at, region.first + 1))
        ..addAll(_block(region, lines, light: light, dark: dark))
        ..add(lines[region.last]);
      at = region.last + 1;
    }
    return [...written, ...lines.sublist(at)].join('\n');
  }

  /// Where [source]'s tokens differ from what [light] and [dark] give, by
  /// token.
  List<TokenDifference> differences(
    String source, {
    required Palette light,
    required Palette dark,
  }) {
    final lines = source.split('\n');
    return [
      for (final region in _regions(lines))
        for (final (theme, written) in _tokensIn(region, lines))
          ..._compare(written, theme, theme == 'light' ? light : dark),
    ];
  }

  List<TokenDifference> _compare(
    Map<String, String> written,
    String theme,
    Palette palette,
  ) {
    final given = {
      for (final token in tokens) token: paletteTokens[token]!(palette),
    };
    return [
      for (final token in {...given.keys, ...written.keys})
        if (written[token] != given[token])
          (
            file: path.substring('../'.length),
            theme: theme,
            token: token,
            written: written[token],
            palette: given[token],
          ),
    ];
  }

  /// Each block's first and last lines, its markers.
  List<({int first, int last})> _regions(List<String> lines) {
    final regions = <({int first, int last})>[];
    int? first;
    for (var i = 0; i < lines.length; i++) {
      if (lines[i].contains(_begins)) {
        if (first != null) {
          throw StateError('$path:${i + 1}: a block in a block');
        }
        first = i;
      } else if (lines[i].contains(_ends)) {
        if (first == null) throw StateError('$path:${i + 1}: an end alone');
        regions.add((first: first, last: i));
        first = null;
      }
    }
    if (first != null) throw StateError('$path:${first + 1}: a block unended');
    if (regions.isEmpty) throw StateError('$path: no block of the palette');
    return regions;
  }

  /// The tokens each theme's part of [region] holds.
  List<(String, Map<String, String>)> _tokensIn(
    ({int first, int last}) region,
    List<String> lines,
  ) {
    final themes = <(String, Map<String, String>)>[];
    for (final line in lines.sublist(region.first, region.last)) {
      final theme = RegExp('(light|dark)( c|C)olours').firstMatch(line);
      if (theme != null) themes.add((theme[1]!, {}));
      final token = RegExp(r'^\s*(--[\w-]+):\s*(.*);$').firstMatch(line);
      if (token != null) themes.last.$2[token[1]!] = token[2]!;
    }
    return themes;
  }

  /// The lines between [region]'s markers.
  List<String> _block(
    ({int first, int last}) region,
    List<String> lines, {
    required Palette light,
    required Palette dark,
  }) {
    String tokenLines(Palette palette, String indent) => [
      for (final token in tokens)
        '$indent$token: ${paletteTokens[token]!(palette)};',
    ].join('\n');
    switch (this) {
      case appCss:
        final marker = lines[region.first];
        final indent = RegExp(r'^\s*').firstMatch(marker)![0]!;
        final theme = marker.contains('dark colours') ? dark : light;
        return tokenLines(theme, indent).split('\n');
      case pageKit:
        return '''
/// The light theme's colours, from the app's palette.
const _lightColours = \'\'\'
${tokenLines(light, '  ')}
\'\'\';

/// The dark theme's colours, from the app's palette.
const _darkColours = \'\'\'
${tokenLines(dark, '    ')}
\'\'\';'''
            .split('\n');
    }
  }

  Pattern get _begins => this == appCss
      ? RegExp(r"^\s*/\* palette\.dart's (light|dark) colours")
      : RegExp(r"^// palette\.dart's colours");

  Pattern get _ends => this == appCss
      ? RegExp(r"^\s*/\* end of palette\.dart's colours")
      : RegExp(r"^// End of palette\.dart's colours");
}

/// A token a file writes otherwise than the palette gives it: [written] or
/// [palette] null when only the other has it.
typedef TokenDifference = ({
  String file,
  String theme,
  String token,
  String? written,
  String? palette,
});

/// [colour] as CSS writes it: `#RRGGBB` when opaque, else `rgba()`.
String _colour(Color colour) {
  int channel(double value) => (value * 255).round();
  final (r, g, b) = (channel(colour.r), channel(colour.g), channel(colour.b));
  if (colour.a == 1) {
    return '#${[r, g, b].map((c) => c.toRadixString(16).padLeft(2, '0')).join().toUpperCase()}';
  }
  final alpha = ((colour.a * 1000).round() / 1000).toString();
  return 'rgba($r, $g, $b, ${alpha.startsWith('0.') ? alpha.substring(1) : alpha})';
}

/// [shadows] as CSS writes them, each blur as `_cssShadow` took it.
String _shadow(List<BoxShadow> shadows) => [
  for (final shadow in shadows)
    [
      _length(shadow.offset.dx),
      _length(shadow.offset.dy),
      _length(2 * (shadow.blurRadius * 0.57735 + 0.5)),
      if (shadow.spreadRadius != 0) _length(shadow.spreadRadius),
      _colour(shadow.color),
    ].join(' '),
].join(', ');

String _length(double value) {
  final rounded = (value * 100).round() / 100;
  if (rounded == 0) return '0';
  final text = rounded == rounded.roundToDouble()
      ? rounded.toInt().toString()
      : rounded.toString();
  return '${text}px';
}

void main() {
  test("writes the kit's tokens from palette.dart", () {
    for (final file in KitFile.values) {
      final disk = File(file.path);
      final source = disk.readAsStringSync();
      final written = file.write(
        source,
        light: Palette.light,
        dark: Palette.dark,
      );
      if (written != source) disk.writeAsStringSync(written);
      // ignore: avoid_print
      print('${file.path}: ${written == source ? 'as it was' : 'written'}');
    }
  });
}
