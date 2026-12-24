import 'dart:io';

import 'package:flutter/foundation.dart' show FlutterError;
import 'package:flutter/services.dart' show PlatformException;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/linux_web_kit.dart';

import '../support/linux_web_kit.dart';

// The WebKit the app carries on Linux (A485; platform.md, *How people get
// it*): a page's sandbox is tried as the app starts, through the program
// WebKit starts it with, and WebKit starts only where it holds, since it ends
// the whole app where it's refused.

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late LinuxPc pc;

  setUp(() async {
    pc = await LinuxPc.make();
  });

  group('Given a Linux whose sandbox holds,', () {
    group('when Ruddr starts,', () {
      late PagesRefused? refused;

      setUp(() async {
        refused = await pc.start().tried();
      });

      test('then it starts the WebKit it carries.', () {
        expect(
          [refused, pc.loaded],
          [
            null,
            ['${pc.app}/webkit-1'],
          ],
        );
      });

      test('then the sandbox it tried shares nothing but files to read.', () {
        expect(
          File('${pc.root}/ran').readAsStringSync(),
          '--ro-bind / / --proc /proc --dev /dev --unshare-all '
          '/usr/bin/xdg-dbus-proxy --version\n',
        );
      });

      test("then its pages keep their sign-ins in Ruddr's own folder.", () {
        expect(
          [for (final made in pc.environments) made['userDataFolder']],
          ['${pc.home}/.local/state/ruddr/pages'],
        );
      });
    });

    test('when Ruddr starts and its pages are asked for twice, '
        'then WebKit starts once.', () async {
      final webKit = pc.start();

      await Future.wait([webKit.tried(), webKit.answer]);
      await webKit.tried();

      expect(pc.loaded, hasLength(1));
    });
  });

  group('Given an Ubuntu that refuses a program a sandbox,', () {
    setUp(() => pc.asUbuntu());

    group('when Ruddr starts,', () {
      late PagesRefused? refused;

      setUp(() async {
        refused = await pc.start().tried();
      });

      test('then it says so, with the one command that allows it.', () {
        expect(
          (refused?.words, refused?.command),
          (
            "Ubuntu doesn't let Ruddr draw pages yet. "
                'Run this once in a terminal:',
            'sudo sh ~/.local/share/ruddr-app/allow-pages.sh',
          ),
        );
      });

      test('then no WebKit starts.', () {
        expect(pc.loaded, isEmpty);
      });
    });

    test('when it allows the sandbox between two starts of Ruddr, '
        'then the second starts WebKit.', () async {
      await pc.start().tried();
      await pc.sandbox(holds: true);

      final refused = await pc.start().tried();

      expect(
        [refused, pc.loaded],
        [
          null,
          ['${pc.app}/webkit-1'],
        ],
      );
    });

    test('when it allows the sandbox while Ruddr runs and is tried again, '
        'then WebKit starts, for each page that waited.', () async {
      final webKit = pc.start();
      final environment = webKit.environment;
      await webKit.tried();
      await pc.sandbox(holds: true);

      await webKit.tried();

      expect([webKit.refused.value, await environment], [null, isNotNull]);
    });
  });

  group('Given a Linux with apt and no bubblewrap,', () {
    setUp(() async {
      await pc.has(['apt-get']);
      await pc.lacks(['bwrap']);
    });

    group('when Ruddr starts,', () {
      late PagesRefused? refused;

      setUp(() async {
        refused = await pc.start().tried();
      });

      test('then it names it, with the command that adds it.', () {
        expect(
          (refused?.words, refused?.command),
          (
            'This Linux lacks bubblewrap, which Ruddr draws pages with. '
                'Add it with:',
            'sudo apt-get install bubblewrap',
          ),
        );
      });

      test('then no WebKit starts.', () {
        expect(pc.loaded, isEmpty);
      });
    });
  });

  test('Given a Linux with pacman and neither bubblewrap nor xdg-dbus-proxy, '
      'when Ruddr starts, '
      'then it names both, with one command that adds them.', () async {
    await pc.has(['pacman']);
    await pc.lacks(['bwrap', 'xdg-dbus-proxy']);

    final refused = await pc.start().tried();

    expect(
      (refused?.words, refused?.command),
      (
        'This Linux lacks bubblewrap and xdg-dbus-proxy, '
            'which Ruddr draws pages with. Add them with:',
        'sudo pacman -S bubblewrap xdg-dbus-proxy',
      ),
    );
  });

  test('Given a Linux with no package manager Ruddr knows and no bubblewrap, '
      'when Ruddr starts, '
      'then it names it alone.', () async {
    await pc.lacks(['bwrap']);

    final refused = await pc.start().tried();

    expect(
      (refused?.words, refused?.command),
      ('This Linux lacks bubblewrap, which Ruddr draws pages with.', null),
    );
  });

  group(
    'Given a Linux that refuses the sandbox with no AppArmor of its own,',
    () {
      setUp(() => pc.sandbox(holds: false));

      group('when Ruddr starts,', () {
        late PagesRefused? refused;

        setUp(() async {
          refused = await pc.start().tried();
        });

        test('then it says that this Linux draws none, with no command.', () {
          expect(
            (refused?.words, refused?.command),
            ("This Linux doesn't let Ruddr draw pages.", null),
          );
        });

        test('then no WebKit starts.', () {
          expect(pc.loaded, isEmpty);
        });
      });
    },
  );

  group(
    'Given a Linux whose sandbox holds, with a library of WebKit missing,',
    () {
      setUp(() => pc.loads = 'libwoff2dec.so.1.0.2: cannot open shared object');

      group('when Ruddr starts,', () {
        final reported = <Object>[];
        late PagesRefused? refused;

        setUp(() async {
          reported.clear();
          final told = FlutterError.onError;
          FlutterError.onError = (details) => reported.add(details.exception);
          try {
            refused = await pc.start().tried();
          } finally {
            FlutterError.onError = told;
          }
        });

        test('then it says that this Linux draws none, with no command.', () {
          expect(
            (refused?.words, refused?.command),
            ("This Linux doesn't let Ruddr draw pages.", null),
          );
        });

        test('then it reports what was missing.', () {
          expect(reported, [
            isA<PlatformException>().having(
              (error) => error.message,
              'message',
              'libwoff2dec.so.1.0.2: cannot open shared object',
            ),
          ]);
        });
      });
    },
  );

  test("Given an update cut short, whose link names a WebKit that isn't there, "
      'when Ruddr starts, '
      'then it draws no pages, with nothing to say of it.', () async {
    await Directory('${pc.app}/webkit-1').delete(recursive: true);

    final refused = await pc.start().tried();

    expect((refused, refused?.words), (const PagesNotCarried(), null));
  });

  test('Given a build of Ruddr that carries no WebKit, '
      'when it starts, '
      'then it draws no pages, with nothing to say of it.', () async {
    await Link('${pc.app}/webkit').delete();

    final refused = await pc.start().tried();

    expect((refused, refused?.words), (const PagesNotCarried(), null));
  });
}
