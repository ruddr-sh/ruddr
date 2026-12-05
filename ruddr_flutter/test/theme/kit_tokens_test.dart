import 'dart:io';

import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/theme/palette.dart';

import '../../tool/kit_tokens.dart';

// The kit's tokens are the app's theme's, written by a tool, never typed
// (L303; fidelity/p1 A): app.css and page_kit.dart hold palette.dart's
// colours between their markers, as tool/kit_tokens.dart writes them.

/// What [KitFile.differences] finds in each of [sources] against [light]
/// and [dark], the files in order.
List<TokenDifference> differencesIn(
  Map<KitFile, String> sources, {
  required Palette light,
  required Palette dark,
}) => [
  for (final MapEntry(key: file, value: source) in sources.entries)
    ...file.differences(source, light: light, dark: dark),
];

/// Each of [sources] as the tool writes it from [light] and [dark].
Map<KitFile, String> writtenFrom(
  Map<KitFile, String> sources, {
  required Palette light,
  required Palette dark,
}) => {
  for (final MapEntry(key: file, value: source) in sources.entries)
    file: file.write(source, light: light, dark: dark),
};

/// The lines [after] holds otherwise than [before], each as its two
/// versions.
List<(String, String)> changedLines(String before, String after) {
  final (old, now) = (before.split('\n'), after.split('\n'));
  if (now.length != old.length) {
    return [('${old.length} lines', '${now.length} lines')];
  }
  return [
    for (var i = 0; i < old.length; i++)
      if (old[i] != now[i]) (old[i], now[i]),
  ];
}

void main() {
  group("Given the repository's app.css and page_kit.dart,", () {
    late Map<KitFile, String> sources;

    setUpAll(() {
      sources = {
        for (final file in KitFile.values)
          file: File(file.path).readAsStringSync(),
      };
    });

    test("when they are compared with palette.dart's light and dark colours, "
        'then no token differs.', () {
      final differences = differencesIn(
        sources,
        light: Palette.light,
        dark: Palette.dark,
      );

      expect(differences, isEmpty);
    });

    test(
      "when palette.dart's light ink turns #000000 and the tool doesn't run, "
      "then the check names each file's light --ink, as written and as the palette gives it.",
      () {
        final differences = differencesIn(
          sources,
          light: Palette.light.copyWith(ink: const Color(0xFF000000)),
          dark: Palette.dark,
        );

        expect(differences, [
          (
            file: 'design/shell/app.css',
            theme: 'light',
            token: '--ink',
            written: '#191A1E',
            palette: '#000000',
          ),
          (
            file: 'ruddr_client/lib/page_kit.dart',
            theme: 'light',
            token: '--ink',
            written: '#191A1E',
            palette: '#000000',
          ),
        ]);
      },
    );

    group(
      'when the tool writes them from a palette whose light ink is #000000,',
      () {
        late Map<KitFile, String> written;
        final inked = Palette.light.copyWith(ink: const Color(0xFF000000));

        setUpAll(() {
          written = writtenFrom(sources, light: inked, dark: Palette.dark);
        });

        test('then they agree with that palette, token by token.', () {
          expect(
            differencesIn(written, light: inked, dark: Palette.dark),
            isEmpty,
          );
        });

        test("then app.css's light --ink line alone changes.", () {
          expect(
            changedLines(sources[KitFile.appCss]!, written[KitFile.appCss]!),
            [('  --ink: #191A1E;', '  --ink: #000000;')],
          );
        });

        test("then page_kit.dart's light --ink line alone changes.", () {
          expect(
            changedLines(sources[KitFile.pageKit]!, written[KitFile.pageKit]!),
            [('  --ink: #191A1E;', '  --ink: #000000;')],
          );
        });
      },
    );

    test(
      "when the tool writes them from palette.dart's colours, then again from what it wrote, "
      'then the second writing is the first.',
      () {
        final first = writtenFrom(
          sources,
          light: Palette.light,
          dark: Palette.dark,
        );

        final second = writtenFrom(
          first,
          light: Palette.light,
          dark: Palette.dark,
        );

        expect(second, first);
      },
    );
  });
}
