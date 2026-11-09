import 'package:ruddr_flutter/src/theme/theme.dart';
import 'package:ruddr_flutter/src/theme/tokens.dart';
import 'package:flutter/painting.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fonts.dart';

/// The glyphs Claude's terminal draws that Geist Mono lacks: ❯ marks the
/// line its cursor is on, ⏺ a step, ⎿ its output, ⏵⏵ its mode, and the rest
/// its spinner's frames.
const claudeGlyphs = '❯⏺⎿⏵✻✽✶✳✢';

/// The width [text] takes in [style].
double widthOf(String text, TextStyle style) {
  final painter = TextPainter(
    text: TextSpan(text: text, style: style),
    textDirection: TextDirection.ltr,
  )..layout();
  addTearDown(painter.dispose);
  return painter.width;
}

void main() {
  group('Given the fonts the app bundles,', () {
    test('when narrow and wide letters are set in Geist, '
        'then the narrow ones take less room.', () {
      const geist = TextStyle(fontFamily: Fonts.ui, fontSize: FontSizes.m);

      final narrow = widthOf('iiii', geist);
      final wide = widthOf('MMMM', geist);

      expect(narrow, lessThan(wide));
    });

    test('when a word is set in Geist at 400, 500 and 600, '
        'then each weight sets it wider than the one before.', () {
      const geist = TextStyle(fontFamily: Fonts.ui, fontSize: FontSizes.l);

      final regular = widthOf(
        'Search',
        geist.copyWith(fontWeight: FontWeight.w400),
      );
      final medium = widthOf(
        'Search',
        geist.copyWith(fontWeight: FontWeight.w500),
      );
      final semiBold = widthOf(
        'Search',
        geist.copyWith(fontWeight: FontWeight.w600),
      );

      expect(regular, lessThan(medium));
      expect(medium, lessThan(semiBold));
    });

    test('when narrow and wide letters are set in Geist Mono, '
        'then both take the same room, less than an em a letter.', () {
      const mono = TextStyle(fontFamily: Fonts.mono, fontSize: FontSizes.s);

      final narrow = widthOf('iiii', mono);
      final wide = widthOf('MMMM', mono);

      expect(wide, narrow);
      expect(narrow, lessThan(4 * FontSizes.s));
    });

    test('when narrow and wide letters are set in JetBrains Mono, '
        'then both take the same room, less than an em a letter.', () {
      const code = TextStyle(fontFamily: Fonts.code, fontSize: FontSizes.s);

      final narrow = widthOf('iiii', code);
      final wide = widthOf('MMMM', code);

      expect(wide, narrow);
      expect(narrow, lessThan(4 * FontSizes.s));
    });

    test('when narrow and wide letters are set in Literata italic, '
        'then the narrow ones take less room.', () {
      const read = TextStyle(
        fontFamily: Fonts.read,
        fontStyle: FontStyle.italic,
        fontSize: FontSizes.s,
      );

      final narrow = widthOf('iiii', read);
      final wide = widthOf('MMMM', read);

      expect(narrow, lessThan(wide));
    });

    test(
      'when the fallback\'s character map is read, '
      'then it has a glyph for each of Claude\'s ❯ ⏺ ⎿ ⏵ and its spinner\'s ✻ ✽ ✶ ✳ ✢.',
      () async {
        final fallback = await rootBundle.load(
          (await fontAssetsOf(Fonts.fallback.single)).single,
        );

        final missing = [
          for (final glyph in claudeGlyphs.runes)
            if (glyphOf(fallback, glyph) == 0) String.fromCharCode(glyph),
        ];

        expect(missing, isEmpty);
      },
    );

    test('when Claude\'s glyphs are set in the window\'s mono style, '
        'then each takes one cell of it, as a letter does.', () {
      final mono = AppTheme.light.textTheme.bodyMedium!.merge(
        const TextStyle(fontFamily: Fonts.mono, fontSize: FontSizes.s),
      );

      final glyphs = widthOf(claudeGlyphs, mono);
      final letters = widthOf('M' * claudeGlyphs.runes.length, mono);

      expect(glyphs, moreOrLessEquals(letters, epsilon: .01));
    });
  });
}
