import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/material.dart';
import 'package:ruddr_flutter/src/shell/window_place.dart';

import '../support/system_window.dart';
import 'window_frame_test.dart' show reportWindow;

// Windows counts in real pixels, one count over all its screens, each at a
// scale of its own. Ruddr's window opens at the very pixels you left it at
// (A548), on the screen you left it on, wherever that one stands now, and as
// big as it was, whatever that one's scale is now.

/// The places Ruddr keeps once its window, on [screens], was moved to [at],
/// and maximized there or not, and Ruddr quit.
Future<KeptPlaces> _leaves(
  WidgetTester tester,
  Rect at, {
  required List<SystemScreen> screens,
  bool maximized = false,
}) async {
  final places = KeptPlaces(null);
  final window = SystemWindow(screens: screens);
  final frame = await openWindow(tester, window, places);
  window.bounds = at;
  if (maximized) window.maximize();
  await tester.binding.handleRequestAppExit();
  frame.dispose();
  return places;
}

void main() {
  final windows = TargetPlatformVariant.only(TargetPlatform.windows);

  testWidgets(
    'Given a window left on a second screen at 150%, beside a main one at 100%, '
    'when Ruddr opens again, '
    'then it stands at the pixels it was left at.',
    (tester) async {
      const screens = [
        SystemScreen('main', Rect.fromLTWH(0, 0, 1920, 1080)),
        SystemScreen('second', Rect.fromLTWH(1920, 0, 3840, 2160), scale: 1.5),
      ];
      const left = Rect.fromLTWH(2101, 121, 1801, 1101);
      final places = await _leaves(tester, left, screens: screens);

      final window = SystemWindow(screens: screens);
      await openWindow(tester, window, places);

      expect(window.bounds, left);
    },
    variant: windows,
  );

  testWidgets(
    'Given a window left on a second screen at 100%, beside a main one at 150%, '
    'when Ruddr opens again, '
    'then it stands at the pixels it was left at.',
    (tester) async {
      const screens = [
        SystemScreen('main', Rect.fromLTWH(0, 0, 3840, 2160), scale: 1.5),
        SystemScreen('second', Rect.fromLTWH(3840, 0, 1920, 1080)),
      ];
      const left = Rect.fromLTWH(4001, 101, 1281, 801);
      final places = await _leaves(tester, left, screens: screens);

      final window = SystemWindow(screens: screens);
      await openWindow(tester, window, places);

      expect(window.bounds, left);
    },
    variant: windows,
  );

  testWidgets(
    'Given a window left on a second screen at 175%, beside a main one at 125%, '
    'when Ruddr opens again, '
    'then it stands at the pixels it was left at.',
    (tester) async {
      const screens = [
        SystemScreen('main', Rect.fromLTWH(0, 0, 2560, 1440), scale: 1.25),
        SystemScreen('second', Rect.fromLTWH(2560, 0, 3840, 2160), scale: 1.75),
      ];
      const left = Rect.fromLTWH(2701, 131, 2101, 1303);
      final places = await _leaves(tester, left, screens: screens);

      final window = SystemWindow(screens: screens);
      await openWindow(tester, window, places);

      expect(window.bounds, left);
    },
    variant: windows,
  );

  testWidgets(
    'Given a window left on a second screen at 125%, beside a main one at 175%, '
    'when Ruddr opens again, '
    'then it stands at the pixels it was left at.',
    (tester) async {
      const screens = [
        SystemScreen('main', Rect.fromLTWH(0, 0, 3840, 2160), scale: 1.75),
        SystemScreen('second', Rect.fromLTWH(3840, 0, 2560, 1440), scale: 1.25),
      ];
      const left = Rect.fromLTWH(3901, 77, 1601, 1001);
      final places = await _leaves(tester, left, screens: screens);

      final window = SystemWindow(screens: screens);
      await openWindow(tester, window, places);

      expect(window.bounds, left);
    },
    variant: windows,
  );

  testWidgets(
    'Given a window left on a second screen at 150%, to the left of the main one and above it, '
    'when Ruddr opens again, '
    'then it stands at the pixels it was left at, before 0 both ways.',
    (tester) async {
      const screens = [
        SystemScreen('main', Rect.fromLTWH(0, 0, 1920, 1080)),
        SystemScreen(
          'second',
          Rect.fromLTWH(-3840, -900, 3840, 2160),
          scale: 1.5,
        ),
      ];
      const left = Rect.fromLTWH(-3001, -701, 1801, 1101);
      final places = await _leaves(tester, left, screens: screens);

      final window = SystemWindow(screens: screens);
      await openWindow(tester, window, places);

      expect(window.bounds, left);
    },
    variant: windows,
  );

  testWidgets(
    'Given a window left maximized on a second screen at 150%, beside a main one at 100%, '
    'when Ruddr opens again, '
    'then it is maximized there, and restores to the pixels it was left at.',
    (tester) async {
      const screens = [
        SystemScreen('main', Rect.fromLTWH(0, 0, 1920, 1080)),
        SystemScreen('second', Rect.fromLTWH(1920, 0, 3840, 2160), scale: 1.5),
      ];
      const left = Rect.fromLTWH(2101, 121, 1801, 1101);
      final places = await _leaves(
        tester,
        left,
        screens: screens,
        maximized: true,
      );

      final window = SystemWindow(screens: screens);
      await openWindow(tester, window, places);

      expect((window.bounds, window.restores), (screens.last.work, left));
    },
    variant: windows,
  );

  testWidgets(
    'Given a window left on the left half of a screen, where Win and the left arrow put it, its edges Windows draws nothing of past the screen, '
    'when Ruddr opens again, '
    'then it stands at the pixels it was left at.',
    (tester) async {
      const screens = [SystemScreen('main', Rect.fromLTWH(0, 0, 1920, 1080))];
      const left = Rect.fromLTRB(-7, 48, 967, 1087);
      final places = await _leaves(tester, left, screens: screens);

      final window = SystemWindow(screens: screens);
      await openWindow(tester, window, places);

      expect(window.bounds, left);
    },
    variant: windows,
  );

  group(
    'Given a window left 180 from the left and 121 from the top of a second screen at 150%, 1800 by 1200,',
    () {
      const main = SystemScreen('main', Rect.fromLTWH(0, 0, 1920, 1080));
      const second = SystemScreen(
        'second',
        Rect.fromLTWH(1920, 0, 3840, 2160),
        scale: 1.5,
      );
      const left = Rect.fromLTWH(2100, 121, 1800, 1200);

      testWidgets('when Ruddr opens with that screen made the main one, '
          'then it stands as far from its corner.', (tester) async {
        final places = await _leaves(tester, left, screens: [main, second]);

        final window = SystemWindow(
          screens: const [
            SystemScreen('second', Rect.fromLTWH(0, 0, 3840, 2160), scale: 1.5),
            SystemScreen('main', Rect.fromLTWH(-1920, 0, 1920, 1080)),
          ],
        );
        await openWindow(tester, window, places);

        expect(window.bounds, const Rect.fromLTWH(180, 121, 1800, 1200));
      }, variant: windows);

      testWidgets(
        'when Ruddr opens with that screen at 100%, '
        'then it stands as far from its corner, as big to the eye as it was.',
        (tester) async {
          final places = await _leaves(tester, left, screens: [main, second]);

          final window = SystemWindow(
            screens: const [
              main,
              SystemScreen('second', Rect.fromLTWH(1920, 0, 3840, 2160)),
            ],
          );
          await openWindow(tester, window, places);

          expect(window.bounds, const Rect.fromLTWH(2100, 121, 1200, 800));
        },
        variant: windows,
      );

      testWidgets('when Ruddr opens with that screen away, '
          'then it stands inside the main one, as big to the eye as it was.', (
        tester,
      ) async {
        final places = await _leaves(tester, left, screens: [main, second]);

        final window = SystemWindow(screens: [main]);
        await openWindow(tester, window, places);

        expect(window.bounds.size, const Size(1200, 800));
        expect(main.room.intersect(window.bounds), window.bounds);
      }, variant: windows);

      testWidgets(
        'when Ruddr opens with that screen away, and you drag its window to 300, 200, '
        'then it is kept there, on the main one.',
        (tester) async {
          final places = await _leaves(tester, left, screens: [main, second]);

          final window = SystemWindow(screens: [main]);
          await openWindow(tester, window, places);
          window.bounds = const Rect.fromLTWH(300, 200, 1200, 800);
          await reportWindow(tester, 'moved');
          await tester.pump();

          expect(
            places.written.last,
            WindowPlace(
              const Rect.fromLTWH(300, 200, 1200, 800),
              screen: main.mark,
            ),
          );
        },
        variant: windows,
      );

      testWidgets(
        'when Ruddr opens with that screen away, quits with its window untouched, and opens with it back, '
        'then it stands at the pixels it was left at.',
        (tester) async {
          final places = await _leaves(tester, left, screens: [main, second]);

          final away = await openWindow(
            tester,
            SystemWindow(screens: [main]),
            places,
          );
          await tester.binding.handleRequestAppExit();
          away.dispose();
          final window = SystemWindow(screens: [main, second]);
          await openWindow(tester, window, places);

          expect(window.bounds, left);
        },
        variant: windows,
      );
    },
  );

  testWidgets(
    'Given a window opened on a second screen, 180 from its left and 121 from its top, '
    'when that screen is moved up beside the main one, its window at the pixels it was at, and Ruddr quits and opens again, '
    'then it stands at those pixels.',
    (tester) async {
      const main = SystemScreen('main', Rect.fromLTWH(0, 0, 1920, 1080));
      const second = SystemScreen('second', Rect.fromLTWH(1920, 0, 3840, 2160));
      const moved = SystemScreen(
        'second',
        Rect.fromLTWH(1920, -300, 3840, 2160),
      );
      const left = Rect.fromLTWH(2100, 121, 1800, 1200);
      final places = await _leaves(tester, left, screens: [main, second]);
      final screens = [main, second];
      final open = await openWindow(
        tester,
        SystemWindow(screens: screens),
        places,
      );

      screens[1] = moved;
      await tester.binding.handleRequestAppExit();
      open.dispose();
      final window = SystemWindow(screens: [main, moved]);
      await openWindow(tester, window, places);

      expect(window.bounds, left);
    },
    variant: windows,
  );

  testWidgets(
    'Given a window opened maximized on a second screen at 100%, which restores to 1800 by 1200, '
    'when that screen goes to 150%, what it restores to as it was, and Ruddr quits and opens again, '
    'then it still restores to those pixels.',
    (tester) async {
      const main = SystemScreen('main', Rect.fromLTWH(0, 0, 1920, 1080));
      const second = SystemScreen('second', Rect.fromLTWH(1920, 0, 3840, 2160));
      const scaled = SystemScreen(
        'second',
        Rect.fromLTWH(1920, 0, 3840, 2160),
        scale: 1.5,
      );
      const left = Rect.fromLTWH(2100, 121, 1800, 1200);
      final places = await _leaves(
        tester,
        left,
        screens: [main, second],
        maximized: true,
      );
      final screens = [main, second];
      final open = await openWindow(
        tester,
        SystemWindow(screens: screens),
        places,
      );

      screens[1] = scaled;
      await tester.binding.handleRequestAppExit();
      open.dispose();
      final window = SystemWindow(screens: [main, scaled]);
      await openWindow(tester, window, places);

      expect(window.restores, left);
    },
    variant: windows,
  );

  testWidgets(
    'Given a window at 100, 101 on a screen at 150%, left and opened there, '
    'when it is maximized, then restored where it stood, and rests a second each time, '
    'then the place it was left at is the one it restores to and opens at.',
    (tester) async {
      const screen = SystemScreen(
        'main',
        Rect.fromLTWH(0, 0, 3840, 2160),
        scale: 1.5,
      );
      final left = WindowPlace(
        const Rect.fromLTWH(100, 101, 1801, 1101),
        screen: screen.mark,
      );
      final window = SystemWindow(screens: [screen]);
      final places = KeptPlaces(left);
      await openWindow(tester, window, places);

      window.maximize();
      await reportWindow(tester, 'maximize');
      await tester.pump(const Duration(seconds: 1));
      window.restore();
      await reportWindow(tester, 'unmaximize');
      await tester.pump(const Duration(seconds: 1));

      expect(places.written, [left.as(maximized: true), left]);
    },
    variant: windows,
  );

  testWidgets(
    'Given a window left on a second screen at 150% by a Ruddr that kept its place in its own pixels, 1400, 80, 1200 by 800, '
    'when this one opens, '
    'then it stands where it was left.',
    (tester) async {
      final places = KeptPlaces(
        const WindowPlace(Rect.fromLTWH(1400, 80, 1200, 800)),
      );

      final window = SystemWindow(
        screens: const [
          SystemScreen('main', Rect.fromLTWH(0, 0, 1920, 1080)),
          SystemScreen(
            'second',
            Rect.fromLTWH(1920, 0, 3840, 2160),
            scale: 1.5,
          ),
        ],
      );
      await openWindow(tester, window, places);

      expect(window.bounds, const Rect.fromLTWH(2100, 120, 1800, 1200));
    },
    variant: windows,
  );

  testWidgets(
    'Given no place kept, as on the first start, on a screen at 150%, '
    'when Ruddr opens, '
    'then its window is as big to the eye as on one at 100%, in the middle of it.',
    (tester) async {
      const screen = SystemScreen(
        'main',
        Rect.fromLTWH(0, 0, 3840, 2160),
        scale: 1.5,
      );

      final window = SystemWindow(screens: [screen]);
      await openWindow(tester, window, KeptPlaces(null));

      expect(window.bounds.size, firstWindow * 1.5);
      expect(window.bounds.center, screen.room.center);
    },
    variant: windows,
  );
}
