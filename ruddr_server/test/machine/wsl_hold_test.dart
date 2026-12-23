@TestOn('linux')
library;

import 'dart:io';

import 'package:ruddr_server/src/machine/wsl_hold.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import 'support/wsl_stand_in.dart';

/// The server keeps its WSL distro up while it runs (S644): WSL stops a
/// distro 15 s after the last `wsl.exe` of Windows' that runs something in
/// it ended, so the server runs one that waits, again whenever it ends, and
/// lets go of it as it stops.
void main() {
  group(
    'Given the server in WSL\'s distro harbor, on a Windows whose wsl.exe runs what it\'s told,',
    () {
      late WindowsStandIn windows;
      late List<String> said;
      late WslHold hold;

      setUp(() async {
        windows = await WindowsStandIn.make(
          does: WindowsStandIn.runsWhatItsTold,
        );
        said = [];
        hold = WslHold(
          distro: 'harbor',
          windowsDrive: () async => windows.drive,
          shortest: const Duration(milliseconds: 10),
          log: said.add,
        );
        addTearDown(hold.close);
      });

      test(
        'when it starts, '
        'then one wsl.exe holds harbor, with nothing said.',
        () async {
          hold.start();
          await until(() => windows.holding.isNotEmpty, what: 'a wsl.exe');

          expect(windows.asked, ['harbor']);
          expect(said, isEmpty);
        },
      );

      group(
        'when the wsl.exe that holds it ends, as WSL\'s update ends it,',
        () {
          late int ended;

          setUp(() async {
            hold.start();
            await until(() => windows.holding.isNotEmpty, what: 'a wsl.exe');
            ended = windows.holding.single;
            Process.killPid(ended, ProcessSignal.sigkill);
            await until(
              () => windows.asked.length == 2 && windows.holding.isNotEmpty,
              what: 'another wsl.exe',
            );
          });

          test('then another holds harbor, alone.', () {
            expect(windows.asked, ['harbor', 'harbor']);
            expect(windows.holding, [isNot(ended)]);
          });

          test('then the log says so once.', () {
            expect(said, [
              'nothing keeps harbor up but the terminals open on Windows: '
                  'its wsl.exe ended with -9; tried again until it holds',
            ]);
          });
        },
      );

      group('when the server stops while one holds it,', () {
        setUp(() async {
          hold.start();
          await until(() => windows.holding.isNotEmpty, what: 'a wsl.exe');
          await untilDone(hold.close(), 'the server to let go');
        });

        test('then no wsl.exe holds harbor.', () {
          expect(windows.holding, isEmpty);
        });

        test('then none ran after it.', () {
          expect(windows.asked, ['harbor']);
        });
      });
    },
  );

  group(
    'Given the server in WSL\'s distro harbor, whose waiting shell ends once it heard none of 20 beats, and a wsl.exe that counts the beats it hears,',
    () {
      late WindowsStandIn windows;
      late File beats;

      setUp(() async {
        final folder = await Directory.systemTemp.createTemp('wsl-beats.');
        addTearDown(() => folder.delete(recursive: true));
        beats = File('${folder.path}/beats');
        windows = await WindowsStandIn.make(
          does:
              'while [ "\$1" != --exec ]; do shift; done\n'
              'shift\n'
              'tee \'${beats.path}\' | "\$@"\n',
        );
        final hold = WslHold(
          distro: 'harbor',
          windowsDrive: () async => windows.drive,
          beat: const Duration(milliseconds: 250),
          missed: 20,
        );
        addTearDown(hold.close);
        hold.start();
      });

      test(
        'when the server ran on for 24 beats, longer than the shell waits for one, '
        'then the same wsl.exe holds harbor still.',
        () async {
          await until(
            () => beats.existsSync() && beats.lengthSync() >= 24,
            what: '24 beats',
          );

          expect(windows.asked, ['harbor']);
          expect(windows.holding, hasLength(1));
        },
      );
    },
  );

  group(
    'Given a wsl.exe that ends at once, saying "No distribution of that name", its next run 50 ms after its first end, then twice as long each time, up to 200 ms,',
    () {
      late WindowsStandIn windows;
      late List<String> said;
      late WslHold hold;

      setUp(() async {
        windows = await WindowsStandIn.make(
          does: 'echo "No distribution of that name"\nexit 255\n',
        );
        said = [];
        hold = WslHold(
          distro: 'harbor',
          windowsDrive: () async => windows.drive,
          shortest: const Duration(milliseconds: 50),
          longest: const Duration(milliseconds: 200),
          log: said.add,
        );
        addTearDown(hold.close);
      });

      group('when the server ran it 5 times,', () {
        late List<Duration> apart;

        setUp(() async {
          hold.start();
          await until(() => windows.asked.length >= 5, what: 'its 5th run');
          apart = windows.apart.take(4).toList();
        });

        test('then the log says why once, in its own words.', () {
          expect(said, [
            'nothing keeps harbor up but the terminals open on Windows: '
                'its wsl.exe ended with 255, "No distribution of that name"; '
                'tried again until it holds',
          ]);
        });

        test('then each run came no sooner than its step.', () {
          expect(apart, [
            greaterThanOrEqualTo(const Duration(milliseconds: 50)),
            greaterThanOrEqualTo(const Duration(milliseconds: 100)),
            greaterThanOrEqualTo(const Duration(milliseconds: 200)),
            greaterThanOrEqualTo(const Duration(milliseconds: 200)),
          ]);
        });
      });
    },
  );

  group('Given a wsl.exe that ends with 255 after 250 ms,', () {
    late WindowsStandIn windows;
    late List<String> said;

    setUp(() async {
      windows = await WindowsStandIn.make(does: 'sleep 0.25\nexit 255\n');
      said = [];
    });

    test(
      'when a server that counts one that ran for a minute as having held, and waits up to 100 ms for the next, ran it 4 times, '
      'then the log says once that it ended.',
      () async {
        final hold = WslHold(
          distro: 'harbor',
          windowsDrive: () async => windows.drive,
          shortest: const Duration(milliseconds: 50),
          longest: const Duration(milliseconds: 100),
          heldFor: const Duration(minutes: 1),
          log: said.add,
        );
        addTearDown(hold.close);
        hold.start();
        await until(() => windows.asked.length >= 4, what: 'its 4th run');

        expect(said, [
          'nothing keeps harbor up but the terminals open on Windows: '
              'its wsl.exe ended with 255; tried again until it holds',
        ]);
      },
    );

    test(
      'when a server that counts one that ran for 200 ms as having held ran it 3 times, '
      'then the log says of each of the first two that it ended.',
      () async {
        final hold = WslHold(
          distro: 'harbor',
          windowsDrive: () async => windows.drive,
          shortest: const Duration(milliseconds: 50),
          heldFor: const Duration(milliseconds: 200),
          log: said.add,
        );
        addTearDown(hold.close);
        hold.start();
        await until(() => windows.asked.length >= 3, what: 'its 3rd run');

        // The third may have ended too by now.
        expect(said.take(2), [
          'nothing keeps harbor up but the terminals open on Windows: '
              'its wsl.exe ended with 255; tried again until it holds',
          'nothing keeps harbor up but the terminals open on Windows: '
              'its wsl.exe ended with 255; tried again until it holds',
        ]);
      },
    );
  });

  group('Given a Windows whose drive C: holds no wsl.exe,', () {
    late WindowsStandIn windows;
    late List<String> said;
    late int looked;
    late WslHold hold;

    setUp(() async {
      windows = await WindowsStandIn.make(does: null);
      said = [];
      looked = 0;
      hold = WslHold(
        distro: 'harbor',
        windowsDrive: () async {
          looked++;
          return windows.drive;
        },
        shortest: const Duration(milliseconds: 10),
        log: said.add,
      );
      addTearDown(hold.close);
    });

    test(
      'when the server looked for it 3 times, '
      'then the log says once that it didn\'t run.',
      () async {
        hold.start();
        await until(() => looked >= 3, what: 'its 3rd look');

        expect(said, [
          allOf(
            startsWith(
              'nothing keeps harbor up but the terminals open on Windows: '
              '${windows.drive}/Windows/System32/wsl.exe didn\'t run: ',
            ),
            endsWith('; tried again until it holds'),
          ),
        ]);
      },
    );
  });

  group('Given a WSL that names no folder for Windows\' drive C:,', () {
    late List<String> said;
    late int looked;

    setUp(() {
      said = [];
      looked = 0;
    });

    test(
      'when the server looked for it 3 times, '
      'then the log says so once.',
      () async {
        final hold = WslHold(
          distro: 'harbor',
          windowsDrive: () async {
            looked++;
            return null;
          },
          shortest: const Duration(milliseconds: 10),
          log: said.add,
        );
        addTearDown(hold.close);
        hold.start();
        await until(() => looked >= 3, what: 'its 3rd look');

        expect(said, [
          'nothing keeps harbor up but the terminals open on Windows: '
              'WSL names no folder for Windows\' drive C:; '
              'tried again until it holds',
        ]);
      },
    );

    test(
      'when the server stops with its next look an hour away, '
      'then it stops at once, and looks no more.',
      () async {
        final hold = WslHold(
          distro: 'harbor',
          windowsDrive: () async {
            looked++;
            return null;
          },
          shortest: const Duration(hours: 1),
          longest: const Duration(hours: 1),
          log: said.add,
        );
        hold.start();
        await until(() => said.isNotEmpty, what: 'its first look');
        await untilDone(hold.close(), 'the server to stop');

        expect(looked, 1);
      },
    );
  });
}
