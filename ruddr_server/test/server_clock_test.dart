import 'package:ruddr_server/src/server_clock.dart';
import 'package:test/test.dart';

/// The server's one clock over a computer's that steps (S674): what it does
/// is dated in the order it does it, by the wall's clock again once that
/// caught up.
void main() {
  group(
    'Given the server\'s clock read at 9:00:10 on a computer whose clock then steps back by 2.4 s,',
    () {
      late DateTime wall;
      late Duration steady;
      late ServerClock clock;
      late DateTime before;

      setUp(() {
        wall = DateTime.utc(2026, 11, 21, 9, 0, 10);
        steady = const Duration(minutes: 5);
        clock = ServerClock(wall: () => wall, steady: () => steady);
        before = clock.now();
        wall = wall.subtract(const Duration(milliseconds: 2400));
      });

      test(
        'when it\'s read a millisecond later, '
        'then it gives a later moment than before.',
        () {
          wall = wall.add(const Duration(milliseconds: 1));
          steady += const Duration(milliseconds: 1);

          final after = clock.now();

          expect(after.isAfter(before), isTrue);
        },
      );

      test(
        'when it\'s read a second later, and a second after that, '
        'then the second moment is the later.',
        () {
          wall = wall.add(const Duration(seconds: 1));
          steady += const Duration(seconds: 1);
          final first = clock.now();
          wall = wall.add(const Duration(seconds: 1));
          steady += const Duration(seconds: 1);

          final second = clock.now();

          expect(second.isAfter(first), isTrue);
        },
      );

      test(
        'when it\'s read once 6 s passed, '
        'then it gives the computer\'s clock again.',
        () {
          wall = wall.add(const Duration(seconds: 6));
          steady += const Duration(seconds: 6);

          final after = clock.now();

          expect(after, wall);
        },
      );
    },
  );

  test(
    'Given the server\'s clock read at 9:00:10, '
    'when the computer\'s clock steps on by 2.4 s, '
    'then the server\'s steps on with it.',
    () {
      var wall = DateTime.utc(2026, 11, 21, 9, 0, 10);
      final clock = ServerClock(
        wall: () => wall,
        steady: () => const Duration(minutes: 5),
      )..now();
      wall = wall.add(const Duration(milliseconds: 2400));

      final after = clock.now();

      expect(after, DateTime.utc(2026, 11, 21, 9, 0, 12, 400));
    },
  );
}
