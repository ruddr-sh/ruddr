import 'package:command_flutter/src/theme/tokens.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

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
  });
}
