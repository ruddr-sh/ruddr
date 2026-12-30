import 'package:ruddr_server/src/one_line.dart';
import 'package:test/test.dart';

/// A text cut to a line holds whole characters as you read them (L721): an
/// emoji, a flag or a family on the cut stands whole or not at all.
void main() {
  test(
    'Given an answer whose first line with any words is "Built it." and whose next says more, '
    'when its line is read, '
    'then it is "Built it." alone.',
    () {
      final line = oneLine('\n  \n  Built it.  \nIt has 12 tests.');

      expect(line, 'Built it.');
    },
  );

  test(
    'Given a text with no words, '
    'when its line is read, '
    'then it is empty.',
    () {
      final line = oneLine(' \n\n ');

      expect(line, isEmpty);
    },
  );

  group('Given "Ship 🚢 it now", the ship its 6th character,', () {
    const words = 'Ship 🚢 it now';

    test(
      'when it is cut to 7 characters, '
      'then the ship stands whole before the ellipsis.',
      () {
        final line = oneLine(words, max: 7);

        expect(line, 'Ship 🚢…');
      },
    );

    test(
      'when it is cut to 6 characters, '
      'then the ship is left out whole.',
      () {
        final line = oneLine(words, max: 6);

        expect(line, 'Ship …');
      },
    );
  });

  group('Given "In 🇧🇷 today", the flag its 4th character,', () {
    const words = 'In 🇧🇷 today';

    test(
      'when it is cut to 5 characters, '
      'then the flag stands whole before the ellipsis.',
      () {
        final line = oneLine(words, max: 5);

        expect(line, 'In 🇧🇷…');
      },
    );

    test(
      'when it is cut to 4 characters, '
      'then the flag is left out whole.',
      () {
        final line = oneLine(words, max: 4);

        expect(line, 'In …');
      },
    );
  });

  group('Given "Home 👨‍👩‍👧 again", the family its 6th character,', () {
    const words = 'Home 👨‍👩‍👧 again';

    test(
      'when its first 6 characters are taken, '
      'then the family is the last of them, whole.',
      () {
        final start = startOf(words, 6);

        expect(start, 'Home 👨‍👩‍👧');
      },
    );

    test(
      'when as much of it as 8 code units hold is taken, which end inside the family, '
      'then the family is left out whole.',
      () {
        final start = startWithin(words, 8);

        expect(start, 'Home ');
      },
    );

    test(
      'when it is cut to 9 code units, which end inside the family, '
      'then the family is left out whole, the ellipsis in its place.',
      () {
        final line = cutWithin(words, 9);

        expect(line, 'Home …');
      },
    );
  });

  test(
    'Given twelve flags, more code units than a line of 12 characters holds, '
    'when they are cut to 12 characters, '
    'then all twelve stand, with no ellipsis.',
    () {
      final flags = '🇧🇷' * 12;

      final line = oneLine(flags, max: 12);

      expect(line, flags);
    },
  );

  test(
    'Given a message over two lines, with two spaces in the first, '
    'when it is put on one line, '
    'then each break and run of spaces is one space.',
    () {
      final line = onOneLine(' Build  the parser\nand its tests.\n');

      expect(line, 'Build the parser and its tests.');
    },
  );
}
