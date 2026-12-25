import 'dart:ui' show AppExitResponse;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/window_frame.dart';
import 'package:ruddr_flutter/src/shell/window_place.dart';

import '../support/system_window.dart';
import 'window_frame_test.dart' show reportWindow;

// The window opens where you left it, at the size it had, however it got it
// (A540): by your drag, a window tool, or the system's own tiling, on every
// system. One nobody moved keeps the place it was left at, and so does one in
// full screen, or back from it.

/// Opens Ruddr's window, which the system has as [window], where [places]
/// has it left, and lets it rest.
Future<void> _opens(
  WidgetTester tester,
  SystemWindow window,
  KeptPlaces places,
) async {
  window.answers(tester);
  addTearDown(tester.view.reset);
  final frame = await DesktopFrame.start(places: places);
  addTearDown(frame.dispose);
  await tester.pumpWidget(const SizedBox());
  await frame.show();
  await tester.pump(const Duration(seconds: 1));
}

/// Has the system give [window] these [bounds], with no word but its view's
/// new size.
void _gives(WidgetTester tester, SystemWindow window, Rect bounds) {
  window.bounds = bounds;
  tester.view.physicalSize = bounds.size;
}

void main() {
  group('Given a window left at 100, 100, 1280 by 800, and opened there,', () {
    late SystemWindow window;
    late KeptPlaces places;

    setUp(() {
      window = SystemWindow();
      places = KeptPlaces(
        const WindowPlace(Rect.fromLTWH(100, 100, 1280, 800)),
      );
    });

    testWidgets(
      'when a window tool makes it 960 by 640 where it stands, and it rests a second, '
      'then it is kept at that size.',
      (tester) async {
        await _opens(tester, window, places);

        _gives(tester, window, const Rect.fromLTWH(100, 100, 960, 640));
        await tester.pump(const Duration(seconds: 1));

        expect(places.written, const [
          WindowPlace(Rect.fromLTWH(100, 100, 960, 640)),
        ]);
      },
      variant: TargetPlatformVariant.desktop(),
    );

    testWidgets(
      'when a drag of its edge takes it through 1200 and 1100 to 1000 wide, and it rests a second, '
      'then the last size alone is kept.',
      (tester) async {
        await _opens(tester, window, places);

        _gives(tester, window, const Rect.fromLTWH(100, 100, 1200, 800));
        await tester.pump(const Duration(milliseconds: 16));
        _gives(tester, window, const Rect.fromLTWH(100, 100, 1100, 800));
        await tester.pump(const Duration(milliseconds: 16));
        _gives(tester, window, const Rect.fromLTWH(100, 100, 1000, 800));
        await tester.pump(const Duration(seconds: 1));

        expect(places.written, const [
          WindowPlace(Rect.fromLTWH(100, 100, 1000, 800)),
        ]);
      },
      variant: TargetPlatformVariant.desktop(),
    );

    testWidgets(
      'when Linux moves it to 300, 200, telling each step of the move, and it rests a second, '
      'then it is kept there.',
      (tester) async {
        await _opens(tester, window, places);

        window.bounds = const Rect.fromLTWH(200, 150, 1280, 800);
        await reportWindow(tester, 'move');
        window.bounds = const Rect.fromLTWH(300, 200, 1280, 800);
        await reportWindow(tester, 'move');
        await tester.pump(const Duration(seconds: 1));

        expect(places.written, const [
          WindowPlace(Rect.fromLTWH(300, 200, 1280, 800)),
        ]);
      },
      variant: TargetPlatformVariant.only(TargetPlatform.linux),
    );

    testWidgets('when it takes the whole screen, and rests a second, '
        'then its place stays as it was.', (tester) async {
      await _opens(tester, window, places);

      window.fullScreen = true;
      _gives(tester, window, const Rect.fromLTWH(0, 0, 1920, 1080));
      await reportWindow(tester, 'moved');
      await tester.pump(const Duration(seconds: 1));

      expect(places.written, isEmpty);
    }, variant: TargetPlatformVariant.desktop());

    testWidgets('when it takes the whole screen, and Ruddr quits in it, '
        'then its place stays as it was.', (tester) async {
      await _opens(tester, window, places);

      window.fullScreen = true;
      _gives(tester, window, const Rect.fromLTWH(0, 0, 1920, 1080));
      await tester.binding.handleRequestAppExit();

      expect(places.written, isEmpty);
    }, variant: TargetPlatformVariant.desktop());

    testWidgets(
      'when it takes the whole screen, comes back where it stood, and rests a second, '
      'then its place stays as it was.',
      (tester) async {
        await _opens(tester, window, places);

        window.fullScreen = true;
        _gives(tester, window, const Rect.fromLTWH(0, 0, 1920, 1080));
        await tester.pump(const Duration(seconds: 1));
        window.fullScreen = false;
        _gives(tester, window, const Rect.fromLTWH(100, 100, 1280, 800));
        await reportWindow(tester, 'leave-full-screen');
        await tester.pump(const Duration(seconds: 1));

        expect(places.written, isEmpty);
      },
      variant: TargetPlatformVariant.desktop(),
    );

    testWidgets(
      'when it leaves the whole screen for 40, 60, 960 by 640, a second after it took that size, '
      'then it is kept there.',
      (tester) async {
        await _opens(tester, window, places);

        window.fullScreen = true;
        _gives(tester, window, const Rect.fromLTWH(0, 0, 1920, 1080));
        await tester.pump(const Duration(seconds: 1));
        _gives(tester, window, const Rect.fromLTWH(40, 60, 960, 640));
        await tester.pump(const Duration(seconds: 1));
        window.fullScreen = false;
        await reportWindow(tester, 'leave-full-screen');
        await tester.pump(const Duration(seconds: 1));

        expect(places.written, const [
          WindowPlace(Rect.fromLTWH(40, 60, 960, 640)),
        ]);
      },
      variant: TargetPlatformVariant.desktop(),
    );

    testWidgets(
      "when Windows' keys put it on another screen at its own size, and Ruddr quits, "
      'then it is kept there before Ruddr ends.',
      (tester) async {
        await _opens(tester, window, places);

        window.bounds = const Rect.fromLTWH(2020, 100, 1280, 800);
        final ends = await tester.binding.handleRequestAppExit();

        expect(places.written, const [
          WindowPlace(Rect.fromLTWH(2020, 100, 1280, 800)),
        ]);
        expect(ends, AppExitResponse.exit);
      },
      variant: TargetPlatformVariant.only(TargetPlatform.windows),
    );
  });

  testWidgets(
    'Given a window left on a second screen that is away now, so that it opens on the first, '
    'when Ruddr quits with the window untouched, '
    'then its place on the second screen stays kept.',
    (tester) async {
      final places = KeptPlaces(
        const WindowPlace(Rect.fromLTWH(2020, 101, 1280, 800)),
      );
      await _opens(tester, SystemWindow(), places);

      await tester.binding.handleRequestAppExit();

      expect(places.written, isEmpty);
    },
    variant: TargetPlatformVariant.desktop(),
  );

  testWidgets(
    'Given a window left on a second screen that is away now, so that it opens 30 lower than asked on the first, '
    'when Ruddr quits with the window untouched, '
    'then its place on the second screen stays kept.',
    (tester) async {
      final places = KeptPlaces(
        const WindowPlace(Rect.fromLTWH(2020, 101, 1280, 800)),
      );
      await _opens(tester, SystemWindow(lowersAsItShows: 30), places);

      await tester.binding.handleRequestAppExit();

      expect(places.written, isEmpty);
    },
    variant: TargetPlatformVariant.desktop(),
  );

  group(
    'Given a window left on a second screen that is away now, so that it opens on the first at 150%, on whole pixels of it,',
    () {
      late SystemWindow window;
      late KeptPlaces places;

      setUp(() {
        window = SystemWindow(scale: 1.5);
        places = KeptPlaces(
          const WindowPlace(Rect.fromLTWH(2020, 101, 1280, 800)),
        );
      });

      testWidgets('when Ruddr quits with the window untouched, '
          'then its place on the second screen stays kept.', (tester) async {
        await _opens(tester, window, places);

        await tester.binding.handleRequestAppExit();

        expect(places.written, isEmpty);
      }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

      testWidgets('when you drag it to 300, 200, '
          'then it is kept there.', (tester) async {
        await _opens(tester, window, places);

        window.bounds = const Rect.fromLTWH(300, 200, 1280, 800);
        await reportWindow(tester, 'moved');
        await tester.pump();

        expect(places.written, const [
          WindowPlace(Rect.fromLTWH(300, 200, 1280, 800)),
        ]);
      }, variant: TargetPlatformVariant.only(TargetPlatform.windows));
    },
  );

  testWidgets(
    'Given a window left at 100, 101 on a screen at 150%, and opened there, on whole pixels of it, '
    'when it is maximized, then restored where it stood, '
    'then the place it was left at is the one it restores to and opens at.',
    (tester) async {
      final window = SystemWindow(scale: 1.5);
      final places = KeptPlaces(
        const WindowPlace(Rect.fromLTWH(100, 101, 1280, 800)),
      );
      await _opens(tester, window, places);

      window.maximized = true;
      await reportWindow(tester, 'maximize');
      await tester.pump();
      window.maximized = false;
      await reportWindow(tester, 'unmaximize');
      await tester.pump();

      expect(places.written, const [
        WindowPlace(Rect.fromLTWH(100, 101, 1280, 800), maximized: true),
        WindowPlace(Rect.fromLTWH(100, 101, 1280, 800)),
      ]);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.windows),
  );

  testWidgets(
    'Given a window left maximized over 100, 100, 1280 by 800, and opened so, '
    'when Win and the left arrow give it the left half of the screen, and it rests a second, '
    'then it is kept there, maximized no more.',
    (tester) async {
      final window = SystemWindow();
      final places = KeptPlaces(
        const WindowPlace(Rect.fromLTWH(100, 100, 1280, 800), maximized: true),
      );
      await _opens(tester, window, places);

      window.maximized = false;
      _gives(tester, window, const Rect.fromLTWH(0, 48, 960, 1032));
      await reportWindow(tester, 'unmaximize');
      await tester.pump(const Duration(seconds: 1));

      expect(places.written, const [
        WindowPlace(Rect.fromLTWH(0, 48, 960, 1032)),
      ]);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.windows),
  );
}
