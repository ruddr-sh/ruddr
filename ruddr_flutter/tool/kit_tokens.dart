/// Writes the kit's colour tokens from the app's palette, light and dark
/// (L303; fidelity/p1 A; pages.md, *A drawing stays true to the app*: "The
/// kit's tokens are made from the app's theme, never typed").
///
/// Two files hold them, each between its markers:
/// ruddr_client/lib/page_kit.dart, which every agent's page bakes, takes the
/// ones it has always had ([kitTokenNames]); the design pages' app.css, which
/// they draw the app with and which is kept apart from the app, takes every
/// colour of [Palette] but code's inks. A token the palette has no field for
/// stays typed outside the markers.
///
/// Run it from ruddr_flutter, as Flutter's engine draws the palette's
/// colours: `flutter test tool/kit_tokens.dart`, which writes page_kit.dart,
/// and app.css too where its path is named, as
/// `--dart-define=APP_CSS=<path>`. The check
/// (test/theme/kit_tokens_test.dart), which takes the same path, fails while
/// a file it covers differs from what the tool writes, naming each token.
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/theme/css.dart';
import 'package:ruddr_flutter/src/theme/palette.dart';

/// The palette's colours as custom properties, in the palette's order:
/// `--ink-3` is [Palette.ink3].
final Map<String, String Function(Palette)> paletteTokens = {
  '--page': (p) => cssColour(p.page),
  '--surface': (p) => cssColour(p.surface),
  '--hover': (p) => cssColour(p.hover),
  '--hover-raised': (p) => cssColour(p.hoverRaised),
  '--well': (p) => cssColour(p.well),
  '--line': (p) => cssColour(p.line),
  '--line-2': (p) => cssColour(p.line2),
  '--ink': (p) => cssColour(p.ink),
  '--ink-2': (p) => cssColour(p.ink2),
  '--ink-3': (p) => cssColour(p.ink3),
  '--ink-4': (p) => cssColour(p.ink4),
  '--accent': (p) => cssColour(p.accent),
  '--on-accent': (p) => cssColour(p.onAccent),
  '--accent-soft': (p) => cssColour(p.accentSoft),
  '--flash': (p) => cssColour(p.flash),
  '--negative': (p) => cssColour(p.negative),
  '--on-negative': (p) => cssColour(p.onNegative),
  '--negative-soft': (p) => cssColour(p.negativeSoft),
  '--positive': (p) => cssColour(p.positive),
  '--positive-soft': (p) => cssColour(p.positiveSoft),
  '--level-ok': (p) => cssColour(p.levelOk),
  '--level-warn': (p) => cssColour(p.levelWarn),
  '--level-bad': (p) => cssColour(p.levelBad),
  '--kind-1': (p) => cssColour(p.kind1),
  '--kind-2': (p) => cssColour(p.kind2),
  '--kind-3': (p) => cssColour(p.kind3),
  '--kind-4': (p) => cssColour(p.kind4),
  '--me': (p) => cssColour(p.me),
  '--code': (p) => cssColour(p.code),
  '--scrim': (p) => cssColour(p.scrim),
  '--shadow-1': (p) => cssShadow(p.shadow1),
  '--shadow-2': (p) => cssShadow(p.shadow2),
  '--knob': (p) => cssColour(p.knob),
  '--screen-bg': (p) => cssColour(p.screenBg),
  '--screen-ink': (p) => cssColour(p.screenInk),
  '--screen-dim': (p) => cssColour(p.screenDim),
  '--screen-hi': (p) => cssColour(p.screenHi),
  '--screen-sel': (p) => cssColour(p.screenSel),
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

/// A file the tool writes, its path from ruddr_flutter.
enum KitFile {
  appCss('app.css', String.fromEnvironment('APP_CSS')),
  pageKit(
    'ruddr_client/lib/page_kit.dart',
    '../ruddr_client/lib/page_kit.dart',
  );

  const KitFile(this.label, this.path);

  /// How a difference names it.
  final String label;

  /// Empty for app.css where none is named.
  final String path;

  /// The files this run covers: page_kit.dart, and app.css where it's named.
  static List<KitFile> get covered => [
    for (final file in values)
      if (file.path.isNotEmpty) file,
  ];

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
            file: label,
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
          throw StateError('$label:${i + 1}: a block in a block');
        }
        first = i;
      } else if (lines[i].contains(_ends)) {
        if (first == null) throw StateError('$label:${i + 1}: an end alone');
        regions.add((first: first, last: i));
        first = null;
      }
    }
    if (first != null) throw StateError('$label:${first + 1}: a block unended');
    if (regions.isEmpty) throw StateError('$label: no block of the palette');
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

void main() {
  test("writes the kit's tokens from palette.dart", () {
    for (final file in KitFile.covered) {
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
