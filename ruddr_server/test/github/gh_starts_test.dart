import 'dart:async';
import 'dart:io';

import 'package:ruddr_server/src/units/landing.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart' show until, untilDone;
import '../support/executables.dart' show writeExecutable;
import '../support/scratch_files.dart' show newScratch;
import 'support/fake_github.dart';

/// The server's gh starts through its spawner (S867), so none forks the
/// server, however often a land waiting on GitHub asks; one whose spawner
/// ends while it runs fails the land's ask as a gh that didn't run, and
/// goes on no more.
void main() {
  test(
    'Given gh logged in as "octo-owner", '
    'when the server asks it for its login and for its token, '
    'then the server started neither itself.',
    () async {
      final fake = await FakeGitHub.start(
        token: 'gho_fake-1',
        login: 'octo-owner',
      );
      final gh = await FakeGh.make(token: 'gho_fake-1', login: 'octo-owner');
      final client = clientOf(
        fake,
        gh,
        now: () => DateTime.utc(2026, 12, 28, 12),
        log: [],
      );

      final named = await client.loginHere();
      final login = await client.login();

      expect((named, login), ('octo-owner', 'octo-owner'));
      expect(gh.startedBy, [isNot(pid), isNot(pid)]);
    },
  );

  group('Given a gh that never ends,', () {
    late String folder;
    late File started;
    late Landing landing;

    setUp(() async {
      folder = await newScratch('gh');
      started = File('$folder/started');
      final gh = writeExecutable(
        '$folder/gh',
        '#!/bin/sh\n'
            'echo "\$PPID \$\$" > "$folder/part" && mv "$folder/part" "${started.path}"\n'
            'exec tail -f /dev/null\n',
      );
      landing = Landing(gh: gh.path, runner: const []);
    });

    group(
      'when a land has it cancel a run, and the server\'s spawner that started it is killed,',
      () {
        late Object? told;
        late bool runsOn;

        setUp(() async {
          final cancelling = landing
              .cancelRun(folder, '7')
              .then<Object?>((_) => null, onError: (Object error) => error);
          await until(started.existsSync, what: 'gh to start');
          final own = _killSpawnerOf(started);
          told = await untilDone(cancelling, 'the land\'s gh');
          await until(() => !_runs(own), what: 'gh to end');
          runsOn = _runs(own);
        });

        test('then the land is told that gh didn\'t run.', () {
          expect(
            told,
            isA<LandException>().having(
              (error) => error.message,
              'its words',
              'gh didn\'t run: its spawner ended before it did',
            ),
          );
        });

        test('then gh goes on no more.', () {
          expect(runsOn, isFalse);
        });
      },
    );

    group(
      'when a try downloads its report, and the server\'s spawner that started it is killed,',
      () {
        late Object? told;
        late List<Object> unheard;

        setUp(() async {
          unheard = [];
          final downloading = Completer<Object?>();
          runZonedGuarded(
            () => unawaited(
              landing
                  .fetchArtifact(folder, '7', (
                    name: 'try-result',
                    bytes: 1024,
                    madeAt: DateTime.utc(2026, 12, 28, 12),
                  ), '$folder/report')
                  .then<void>(
                    (_) => downloading.complete(null),
                    onError: downloading.complete,
                  ),
            ),
            (error, _) => unheard.add(error),
          );
          await until(started.existsSync, what: 'gh to start');
          _killSpawnerOf(started);
          told = await untilDone(downloading.future, 'the try\'s download');
        });

        test('then the try is told that gh didn\'t run.', () {
          expect(
            told,
            isA<LandException>().having(
              (error) => error.message,
              'its words',
              'gh didn\'t run: its spawner ended before it did',
            ),
          );
        });

        test('then no error is left that nothing hears.', () {
          expect(unheard, isEmpty);
        });
      },
    );
  });
}

/// Kills the spawner of the gh that noted its parent's pid and its own in
/// [started], and that gh after the test; returns the gh's pid.
int _killSpawnerOf(File started) {
  final [spawner, own] = [
    for (final word in started.readAsStringSync().trim().split(' '))
      int.parse(word),
  ];
  addTearDown(() => Process.killPid(own, ProcessSignal.sigkill));
  // A gh of this process's own would make this kill it.
  if (spawner == pid) throw StateError('gh has no spawner');
  Process.killPid(spawner, ProcessSignal.sigkill);
  return own;
}

/// Whether process [id] still runs: one that ended and waits for its parent
/// to read so doesn't. Asked of `ps`, which has nothing for one that's gone.
bool _runs(int id) {
  final asked = Process.runSync('ps', ['-o', 'stat=', '-p', '$id']);
  final state = '${asked.stdout}'.trim();
  return state.isNotEmpty && !state.startsWith('Z');
}
