import 'dart:io';
import 'dart:typed_data';
import 'dart:ui';

import 'package:ruddr_flutter/src/backend/device_pictures.dart';
import 'package:ruddr_flutter/src/shell/window_place.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/iroh.dart' show until;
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
    'Given the app\'s own folder from a version before, open to all, with a message it couldn\'t send yet in it, '
    'when the app starts, '
    'then the folder is yours alone, the message still in it.',
    () async {
      final root = await Directory.systemTemp.createTemp('ruddr-own');
      addTearDown(() => root.delete(recursive: true));
      final own = await Directory('${root.path}/ruddr').create();
      final sends = File('${own.path}/sends.json');
      await sends.writeAsString('["Moor the ferry"]');
      await Process.run('chmod', ['755', own.path]);

      await closeToOthers([own]);

      expect(
        (_modeOf(own), sends.readAsStringSync()),
        ('700', '["Moor the ferry"]'),
      );
    },
  );

  test(
    'Given none of the app\'s own folders there, as at its first start, '
    'when the app starts, '
    'then each is there, yours alone, before anything is kept in it.',
    () async {
      final root = await Directory.systemTemp.createTemp('ruddr-own');
      addTearDown(() => root.delete(recursive: true));
      final state = Directory('${root.path}/state/ruddr');
      final cache = Directory('${root.path}/cache/ruddr');

      await closeToOthers([state, cache]);

      expect((_modeOf(state), _modeOf(cache)), ('700', '700'));
    },
  );

  test(
    'Given the app\'s own folder open to all, and a chmod slow to close it, '
    'when the app starts and keeps a picture, '
    'then the picture is put there once the folder is yours alone.',
    () async {
      final programs = await WindowsPrograms.scratch();
      final asked = File(programs.pathOf('asked'));
      final goes = File(programs.pathOf('goes'));
      await programs.put(
        'chmod',
        'touch "${asked.path}"\n'
            'while [ ! -e "${goes.path}" ]; do sleep 0.01; done\n'
            'exec /bin/chmod "\$@"',
      );
      final root = await Directory.systemTemp.createTemp('ruddr-own');
      addTearDown(() => root.delete(recursive: true));
      final own = await Directory('${root.path}/ruddr').create();
      await Process.run('chmod', ['755', own.path]);
      final pictures = DevicePictures(
        folder: Directory('${own.path}/pictures'),
      );

      final started = onceYoursAlone([own], () async {
        final mode = _modeOf(own);
        pictures.keep('p1', (bytes: Uint8List(4), whole: null));
        await pictures.written;
        return mode;
      }, chmod: programs.pathOf('chmod'));
      await until(asked.existsSync, what: 'chmod to be asked');
      final keptMeanwhile = pictures.folder!.existsSync();
      await goes.create();
      final modeAsItStarted = await started;

      expect(
        (
          keptMeanwhile: keptMeanwhile,
          modeAsItStarted: modeAsItStarted,
          kept: pictures.folder!.listSync().length,
        ),
        (keptMeanwhile: false, modeAsItStarted: '700', kept: 1),
      );
    },
  );

  test(
    'Given a folder that chmod can\'t close, before one that isn\'t there yet, '
    'when the app starts, '
    'then it goes on, the first as it was and the second there.',
    () async {
      final programs = await WindowsPrograms.scratch();
      await programs.put('chmod', 'echo "not permitted" >&2; exit 1');
      final root = await Directory.systemTemp.createTemp('ruddr-own');
      addTearDown(() => root.delete(recursive: true));
      final first = await Directory('${root.path}/first').create();
      await Process.run('chmod', ['755', first.path]);
      final second = Directory('${root.path}/second');

      await closeToOthers([first, second], chmod: programs.pathOf('chmod'));

      expect((_modeOf(first), second.existsSync()), ('755', true));
    },
  );

  test(
    'Given the app\'s two own folders open to all, on a computer with no chmod, '
    'when the app starts, '
    'then it goes on, and says of each that others can open it.',
    () async {
      final programs = await WindowsPrograms.scratch();
      final root = await Directory.systemTemp.createTemp('ruddr-own');
      addTearDown(() => root.delete(recursive: true));
      final state = await Directory('${root.path}/state').create();
      final cache = await Directory('${root.path}/cache').create();
      await Process.run('chmod', ['755', state.path, cache.path]);
      final said = <String>[];

      await closeToOthers(
        [state, cache],
        chmod: programs.pathOf('chmod'),
        log: said.add,
      );

      expect(
        [for (final line in said) line.split(': ').first],
        [
          'Other accounts can open ${state.path}',
          'Other accounts can open ${cache.path}',
        ],
      );
    },
  );

  test(
    'Given the app\'s own folder open to all, on a drive that takes a mode and keeps its own, '
    'when the app starts, '
    'then it says that others can open the folder, and why.',
    () async {
      final programs = await WindowsPrograms.scratch();
      await programs.put('chmod', 'exit 0');
      final root = await Directory.systemTemp.createTemp('ruddr-own');
      addTearDown(() => root.delete(recursive: true));
      final own = await Directory('${root.path}/ruddr').create();
      await Process.run('chmod', ['755', own.path]);
      final said = <String>[];

      await closeToOthers(
        [own],
        chmod: programs.pathOf('chmod'),
        log: said.add,
      );

      expect(said, [
        'Other accounts can open ${own.path}: its drive keeps no modes',
      ]);
    },
  );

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

/// Who may do what with [folder], as `chmod` writes it.
String _modeOf(Directory folder) =>
    (folder.statSync().mode & 0x1ff).toRadixString(8);
