import 'dart:io';
import 'dart:ui';

import 'package:ruddr_flutter/src/shell/window_place.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/windows_programs.dart';
import '../support/wsl.dart' show said, timeUp;

/// A 1920 by 1080 screen, under a taskbar 48 px tall at its top.
const underTopTaskbar = DesktopScreen(Rect.fromLTRB(0, 48, 1920, 1080));

/// A second screen, to the first's right.
const second = DesktopScreen(Rect.fromLTRB(1920, 0, 3840, 1040));

void main() {
  group('Given no place kept, as on the first start,', () {
    test('when the window is placed on a screen larger than it opens, '
        "then it is centred in the primary screen's work area.", () {
      final place = placeOf(
        null,
        screens: [underTopTaskbar, second],
        primary: underTopTaskbar,
      );

      expect(place.bounds.center, underTopTaskbar.room.center);
    });

    test('when the window is placed on a screen larger than it opens, '
        'then it opens at its first size, not maximized.', () {
      final place = placeOf(
        null,
        screens: [underTopTaskbar, second],
        primary: underTopTaskbar,
      );

      expect((place.bounds.size, place.maximized), (firstWindow, false));
    });

    test('when the window is placed on a screen smaller than it opens, '
        'then it takes the work area whole.', () {
      const small = DesktopScreen(Rect.fromLTRB(0, 40, 1024, 768));

      final place = placeOf(null, screens: [small], primary: small);

      expect(place.bounds, small.room);
    });
  });

  test("Given a place kept under the screen's taskbar at its top, "
      'when the window is placed, '
      'then it comes down to the top of the work area, as wide and tall.', () {
    const kept = WindowPlace(Rect.fromLTWH(10, 10, 1280, 800));

    final place = placeOf(
      kept,
      screens: [underTopTaskbar],
      primary: underTopTaskbar,
    );

    expect(
      place.bounds,
      Rect.fromLTWH(10, underTopTaskbar.room.top, 1280, 800),
    );
  });

  test('Given a place kept inside the work area, '
      'when the window is placed, '
      'then it opens there.', () {
    const kept = WindowPlace(Rect.fromLTWH(200, 120, 1100, 700));

    final place = placeOf(
      kept,
      screens: [underTopTaskbar],
      primary: underTopTaskbar,
    );

    expect(place, kept);
  });

  test('Given a place kept taller than the work area, '
      'when the window is placed, '
      'then it fits the work area, from its top.', () {
    const kept = WindowPlace(Rect.fromLTWH(100, 0, 1200, 1080));

    final place = placeOf(
      kept,
      screens: [underTopTaskbar],
      primary: underTopTaskbar,
    );

    expect(
      place.bounds,
      Rect.fromLTRB(
        100,
        underTopTaskbar.room.top,
        1300,
        underTopTaskbar.room.bottom,
      ),
    );
  });

  test('Given a place kept on a second screen, '
      'when the window is placed, '
      'then it opens there.', () {
    const kept = WindowPlace(Rect.fromLTWH(2100, 100, 1280, 800));

    final place = placeOf(
      kept,
      screens: [underTopTaskbar, second],
      primary: underTopTaskbar,
    );

    expect(place, kept);
  });

  test(
    'Given a place kept on a screen no longer there, '
    'when the window is placed, '
    "then it opens inside the primary screen's work area, as wide and tall.",
    () {
      const kept = WindowPlace(Rect.fromLTWH(2100, 100, 1280, 800));

      final place = placeOf(
        kept,
        screens: [underTopTaskbar],
        primary: underTopTaskbar,
      );

      expect(
        (
          underTopTaskbar.room.intersect(place.bounds) == place.bounds,
          place.bounds.size,
        ),
        (true, kept.bounds.size),
      );
    },
  );

  test('Given a maximized place kept, '
      'when the window is placed, '
      'then it opens maximized, restoring to where it was.', () {
    const kept = WindowPlace(
      Rect.fromLTWH(200, 120, 1100, 700),
      maximized: true,
    );

    final place = placeOf(
      kept,
      screens: [underTopTaskbar],
      primary: underTopTaskbar,
    );

    expect(place, kept);
  });

  group('Given a place file in a folder of its own,', () {
    late Directory folder;
    late PlaceFile places;

    setUp(() async {
      folder = await Directory.systemTemp.createTemp('ruddr-place');
      places = PlaceFile(File('${folder.path}/ruddr/window.json'));
    });

    tearDown(() => folder.delete(recursive: true));

    test('with nothing kept in it, '
        'when it is read, '
        'then it gives no place.', () async {
      final place = await places.read();

      expect(place, isNull);
    });

    test('when a place is kept and read back, '
        'then it gives that place.', () async {
      const kept = WindowPlace(
        Rect.fromLTWH(200.5, 120, 1100, 700),
        maximized: true,
      );

      await places.write(kept);
      final place = await places.read();

      expect(place, kept);
    });

    test("when a place on one of Windows' screens is kept and read back, "
        'then it gives that place, on that screen.', () async {
      const kept = WindowPlace(
        Rect.fromLTWH(-3000, -500, 1800, 1100),
        screen: ScreenMark(
          r'\\?\DISPLAY#ATL0001#4&1a2b3c&0&UID4352',
          corner: Offset(-3840, -700),
          scale: 1.5,
        ),
      );

      await places.write(kept);
      final place = await places.read();

      expect(place, kept);
    });

    test('holding what is no place, '
        'when it is read, '
        'then it gives no place.', () async {
      await places.file.parent.create(recursive: true);
      await places.file.writeAsString('{"x": 1');

      final place = await places.read();

      expect(place, isNull);
    });
  });

  test(
    'Given a computer whose chmod never answers, '
    'when a file for you alone is written, and its 30 s are up, '
    'then the write fails, with nothing kept that others could read (A683).',
    () async {
      final programs = await WindowsPrograms.scratch();
      final pid = File(programs.pathOf('pid'));
      await programs.put('chmod', 'echo \$\$ > "${pid.path}"; exec sleep 600');
      final file = File(programs.pathOf('pairing.json'));
      Object? failed;

      try {
        await timeUp(
          const Duration(seconds: 30),
          once: () => said(pid),
          run: () => writeWhole(
            file,
            'token-1',
            yoursAlone: true,
            chmod: programs.pathOf('chmod'),
          ),
        );
      } on FileSystemException catch (error) {
        failed = error.message;
      }

      expect(
        (
          failed: failed,
          kept: file.existsSync(),
          beside: File('${file.path}.new').readAsStringSync(),
        ),
        (failed: 'chmod 600: no answer', kept: false, beside: ''),
      );
    },
  );
}
