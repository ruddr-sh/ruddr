import 'dart:async';
import 'dart:io';

import 'package:ruddr_server/src/machine/disk_service.dart';
import 'package:ruddr_server/src/machine/programs.dart';
import 'package:ruddr_server/src/starts/starts.dart';
import 'package:ruddr_server/src/units/landing.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart' show until, untilDone;
import '../support/lost_spawner.dart';
import '../support/scratch_files.dart' show newScratch;
import '../support/server_process.dart' show compiledServer;

/// What the server starts to read what it says goes through its spawner
/// (S825), which can end, killed or crashed, while the program runs: the
/// program ends with it, and what asked hears that it was killed, never a
/// part of its words as the whole, and never waits on.
void main() {
  group('Given a program that printed "half" and goes on,', () {
    late File program;

    setUp(() async {
      program = await putWaiting(
        '${await newScratch('lost')}/program',
        says: 'half',
      );
    });

    test(
      'when the server runs it for its words, and its spawner is killed, '
      'then it hears that the program was killed, and why.',
      () async {
        final running = runWithin(
          program.path,
          const [],
          timeout: const Duration(hours: 1),
        );
        await endSpawnerOf(program);
        final ran = await untilDone(running, 'the run\'s end');

        expect(ran?.code, -ProcessSignal.sigkill.signalNumber);
        expect(ran?.err.trim(), 'its spawner ended before it did');
      },
    );
  });

  group('Given a du that told one folder of two, and goes on,', () {
    late String folder;
    late File du;

    setUp(() async {
      folder = await newScratch('lost');
      du = await putWaiting(
        '$folder/du',
        says:
            r'64\t1798000000\t'
            '$folder/one'
            r'\0',
      );
    });

    test(
      'when the disk measures both, and its spawner is killed, '
      'then the measure fails, as du was killed, rather than tell the one.',
      () async {
        final failed = expectLater(
          Du(command: [du.path]).measure(['$folder/one', '$folder/two']),
          throwsA(
            isA<ProcessException>().having(
              (error) => error.errorCode,
              'its exit',
              -ProcessSignal.sigkill.signalNumber,
            ),
          ),
        );
        await endSpawnerOf(du);

        await untilDone(failed, 'the measure\'s end');
      },
    );
  });

  group('Given a gh that never ends,', () {
    late String folder;
    late File gh;

    setUp(() async {
      folder = await newScratch('lost');
      gh = await putWaiting('$folder/gh', says: 'cancelling');
    });

    test(
      'when a land has it cancel a run, and its spawner is killed, '
      'then the land is told that gh ended with its spawner.',
      () async {
        final landing = Landing(gh: gh.path, runner: const []);
        final cancelled = expectLater(
          landing.cancelRun(folder, '7'),
          throwsA(
            isA<LandException>().having(
              (error) => error.message,
              'its words',
              'its spawner ended before it did',
            ),
          ),
        );
        await endSpawnerOf(gh);

        await untilDone(cancelled, 'the land\'s gh');
      },
    );
  });

  group('Given a gh that downloads a run\'s artifact, and goes on,', () {
    late String folder;
    late File gh;

    setUp(() async {
      folder = await newScratch('lost');
      gh = await putWaiting('$folder/gh', says: 'downloading');
    });

    group('when its spawner is killed,', () {
      late Object? told;
      late bool runsOn;
      late List<Object> escaped;

      setUp(() async {
        escaped = [];
        await runZonedGuarded(() async {
          final landing = Landing(gh: gh.path, runner: const []);
          final fetching = landing
              .fetchArtifact(folder, '7', (
                name: 'checks',
                bytes: 1,
                madeAt: DateTime.utc(2026, 12, 27),
              ), '$folder/checks')
              .then<Object?>((_) => null, onError: (Object error) => error);
          final own = await endSpawnerOf(gh);
          told = await untilDone(fetching, 'the download\'s end');
          runsOn = isThere(own);
        }, (error, _) => escaped.add(error));
      });

      test('then the land is told that gh ended with its spawner.', () {
        expect(
          told,
          isA<LandException>().having(
            (error) => error.message,
            'its words',
            'its spawner ended before it did',
          ),
        );
      });

      test(
        'then gh runs no more by then, so it writes nothing where the next download goes.',
        () {
          expect(runsOn, isFalse);
        },
      );

      test('then no error escapes the download.', () {
        expect(escaped, isEmpty);
      });
    });
  });

  group(
    'Given a land\'s check that goes on until it\'s stopped, and a server whose spawner ends as it\'s first asked for a program,',
    () {
      late Landing landing;
      late LandFiles files;
      late int check;

      setUp(() async {
        final folder = await newScratch('lost');
        var spawners = 0;
        final starts = Starts(
          () async => spawners++ == 0
              // It reads the first byte of what it's asked, and ends.
              ? ['/bin/sh', '-c', 'head -c 1 > /dev/null']
              : await Starts.spawnerHere(),
        );
        addTearDown(starts.close);
        landing = Landing(
          runner: [await compiledServer(target: 'bin/land_run.dart')],
          serverEnvironment: {...Platform.environment, 'HOME': folder},
          starts: starts,
        );
        files = (
          lock: '$folder/run.lock',
          status: '$folder/run.exit',
          output: '$folder/run.log',
        );
        await landing.start(
          folder,
          r'echo $$ > pid.part && mv pid.part pid && exec tail -f /dev/null',
          [],
          files,
        );
        final noted = File('$folder/pid');
        await until(noted.existsSync, what: 'the check to start');
        check = int.parse(noted.readAsStringSync().trim());
        addTearDown(() => Process.killPid(check, ProcessSignal.sigkill));
      });

      test(
        'when the land stops it, '
        'then it runs no more.',
        () async {
          await untilDone(landing.stop(files), 'the check\'s stop');
          final left = await Process.run('ps', ['-o', 'stat=', '-p', '$check']);

          // One that ended, its parent yet to read so, is a Z.
          expect('${left.stdout}'.trim(), anyOf(isEmpty, startsWith('Z')));
        },
      );
    },
  );
}
