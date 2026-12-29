import 'dart:async';
import 'dart:io';

import 'package:ruddr_server/src/agents/agent_service.dart' show AgentService;
import 'package:ruddr_server/src/calls/fcm_sender.dart'
    show PushData, PushWords;
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/machine/disk_note.dart';
import 'package:ruddr_server/src/machine/disk_troubles.dart';
import 'package:ruddr_server/src/machine/disk_writes.dart';
import 'package:ruddr_server/src/transcripts/last_words.dart';
import 'package:serverpod/serverpod.dart' show DatabaseQueryException, Session;
import 'package:test/test.dart';

import '../chats/support/chat_world.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../support/scratch_files.dart' show newScratch;
import 'support/machine_world.dart';

/// What Ruddr tells of your PC's disk (S749; loading.md, *A disk that takes
/// no writes*): your phone is called once as each trouble begins, and the
/// call goes as it's over; the drive it's low on is the one your agents'
/// work stands on; and a full drive under WSL's disk is told as full. What a
/// whole server does on such a disk is disk_refuses_server_test.dart's.
void main() {
  withServerpod('Your PC\'s disk', (sessionBuilder, _) {
    late AgentService agents;

    setUp(() async {
      agents = (await ChatWorld.start(sessionBuilder)).agents;
    });

    /// Its troubles, on a disk of their own, as a server starts them
    /// (mechanics only).
    Future<_Told> troubles({String? noteIn, List<int> reaches = const []}) =>
        _Told.start(
          sessionBuilder,
          agents,
          noteIn: noteIn,
          reaches: reaches,
        );

    group('Given WSL\'s disk growing on C:, with 40 GB left there,', () {
      late _Told told;

      setUp(() async {
        told = await troubles();
        told.troubles.left(40 * gib, drive: 'C:', growsHere: true);
      });

      group('when it has 9 GB left, then 8,', () {
        setUp(() async {
          told.troubles.left(9 * gib, drive: 'C:', growsHere: true);
          await until(() => told.calls.isNotEmpty, what: 'the call');
          told.troubles.left(8 * gib, drive: 'C:', growsHere: true);
          await told.settled();
        });

        test('then your app is told it\'s low, with 8 GB left on C:.', () {
          final now = told.troubles.now!;
          expect(
            [now.kind, now.drive, now.left, now.growsHere],
            [DiskTroubleKind.low, 'C:', 8 * gib, true],
          );
        });

        test('then your phone was called once, of the 9 GB.', () {
          expect(
            [
              for (final (:data, :words, id: _) in told.calls)
                [data.type, words?.heading, words?.title],
            ],
            [
              [
                CallType.disk,
                'C: has 9 GB left',
                'WSL\'s disk grows on it, and your agents stop once it\'s full.',
              ],
            ],
          );
        });
      });

      test(
        'when it has none left and a write of WSL\'s disk ends with an input/output error, '
        'then your app is told it\'s full.',
        () async {
          told.troubles.left(0, drive: 'C:', growsHere: true);
          told.endsWritesWith(5);
          await until(
            () => told.disk.stop != null,
            what: 'the disk found to take no writes',
          );

          expect(told.troubles.now?.kind, DiskTroubleKind.full);
        },
      );
    });

    group(
      'Given C: with 9 GB left, your phone called of it on the device 3,',
      () {
        late _Told told;

        setUp(() async {
          told = await troubles(reaches: [3]);
          told.troubles.left(9 * gib, drive: 'C:', growsHere: true);
          await until(() => told.calls.isNotEmpty, what: 'the call');
          await told.settled();
        });

        group('when it has 12 GB left again,', () {
          setUp(() async {
            told.troubles.left(12 * gib, drive: 'C:', growsHere: true);
            await until(() => told.gones.isNotEmpty, what: 'the call gone');
          });

          test('then your app is told nothing is wrong.', () {
            expect(told.troubles.now, isNull);
          });

          test('then that call goes from the device 3.', () {
            expect(
              [
                for (final (:id, :to) in told.gones) [id, ...to],
              ],
              [
                [told.calls.single.id, 3],
              ],
            );
          });
        });

        test(
          'when it has 10.5 GB left, then 9 again, '
          'then your phone isn\'t called again.',
          () async {
            told.troubles.left(21 * gib ~/ 2, drive: 'C:', growsHere: true);
            told.troubles.left(9 * gib, drive: 'C:', growsHere: true);
            await told.settled();

            expect(told.calls, hasLength(1));
          },
        );

        test(
          'when Ruddr restarts, C: as it was, '
          'then your phone isn\'t called again.',
          () async {
            await told.stop();
            final again = await troubles(reaches: [3]);
            again.troubles.left(9 * gib, drive: 'C:', growsHere: true);
            await again.settled();

            expect(
              [again.troubles.now?.kind, again.calls],
              [DiskTroubleKind.low, isEmpty],
            );
          },
        );
      },
    );

    test(
      'Given a disk that takes what the server writes, '
      'when a write of the server\'s ends with an input/output error, and so does the try after it, '
      'then your phone is called, in words that say what it means for you.',
      () async {
        final told = await troubles();
        told.endsWritesWith(5);
        await until(() => told.calls.isNotEmpty, what: 'the call');

        final words = told.calls.single.words;
        expect(
          [words?.heading, words?.title],
          [
            'Your PC\'s disk takes no writes',
            'Your agents stop where they are. Nothing you send is kept until it\'s back.',
          ],
        );
      },
    );

    test(
      'Given a disk that can only be read, '
      'when the server starts on it, nothing of its own written yet, '
      'then your app is told that it takes no writes.',
      () async {
        final told = await _Told.start(
          sessionBuilder,
          agents,
          startsOn: const FileSystemException('', null, OSError('', 30)),
        );
        await until(() => told.disk.stop != null, what: 'the trouble told');

        expect(told.troubles.now?.kind, DiskTroubleKind.refuses);
      },
    );

    test(
      'Given a disk that takes what the server writes, '
      'when one write of the server\'s ends with an input/output error, and the try after it goes through, '
      'then your app is told nothing is wrong, and your phone isn\'t called.',
      () async {
        final told = await troubles();
        told.endsWritesWith(5);
        told.takesWrites();
        await told.disk.look();
        await told.settled();

        expect([told.troubles.now, told.calls], [isNull, isEmpty]);
      },
    );

    test(
      'Given a disk that takes files, the server\'s database alone one that can only be read, '
      'when the server writes to it and tries it again and again, '
      'then your app is told that nothing is kept, and the server never starts again for it.',
      () async {
        final told = await troubles();
        told.databaseIsReadOnly();
        await until(() => told.disk.stop != null, what: 'the trouble told');
        await told.disk.look();
        await told.disk.look();

        expect(
          [told.troubles.now?.kind, told.restarts],
          [DiskTroubleKind.refuses, 0],
        );
      },
    );

    group(
      'Given a disk that takes no writes, your phone called of it on the device 3,',
      () {
        late String off;
        late _Told told;

        setUp(() async {
          off = await newScratch('off-the-disk');
          told = await troubles(noteIn: off, reaches: [3]);
          told.endsWritesWith(5);
          await until(() => told.calls.isNotEmpty, what: 'the call');
          await told.settled();
        });

        test(
          'when Ruddr restarts with the disk as it was, then the disk is back, '
          'then your phone isn\'t called again, and the call goes from the device 3.',
          () async {
            await told.stop();
            final again = await troubles(noteIn: off, reaches: [3]);
            again.endsWritesWith(5);
            await again.disk.look();
            again.takesWrites();
            await until(() => again.gones.isNotEmpty, what: 'the call gone');

            expect(
              [
                again.calls,
                [
                  for (final (:id, :to) in again.gones) [id, ...to],
                ],
              ],
              [
                isEmpty,
                [
                  [told.calls.single.id, 3],
                ],
              ],
            );
          },
        );

        test(
          'when a loop of the server\'s fails to write three times, '
          'then its log says it once.',
          () {
            final logged = <String>[];
            final log = told.disk.once(logged.add);
            for (var turn = 0; turn < 3; turn++) {
              log('could not keep the models');
            }

            expect(logged, ['could not keep the models']);
          },
        );
      },
    );

    test(
      'Given WSL\'s disk on D:, with 9 GB left there and 400 GB on C:, '
      'when the machine is read, '
      'then your app is told that D: is low, with 9 GB left.',
      () async {
        final told = await troubles();
        final machine = await MachineWorld.start(
          windows: [
            windowsLine(
              cpu: 20,
              ramTotal: 80,
              available: 27,
              vm: 22,
              diskTotal: 930,
              diskFree: 400,
              image: r'D:\WSL\Ubuntu\ext4.vhdx',
              imageDriveFree: 9,
            ),
          ],
          meminfo: meminfoOf(total: 60, available: 47),
          beforeStart: (machine) => machine.troubles = told.troubles,
        );
        final events = machine.watching();
        await until(
          () => events.lastOrNull?.machine?.diskTrouble != null,
          what: 'the trouble in a reading',
        );

        final low = events.last.machine!.diskTrouble!;
        expect(
          [low.kind, low.drive, low.left, low.growsHere],
          [DiskTroubleKind.low, 'D:', 9 * gib, true],
        );
      },
    );

    test(
      'Given a Linux machine whose main disk has 9 GB left, '
      'when it\'s read, '
      'then your app is told that it\'s low, WSL\'s disk growing on none.',
      () async {
        final told = await troubles();
        final machine = await MachineWorld.start(
          vm: null,
          os: 'Ubuntu 26.04',
          mainDisk: (total: 500 * gib, used: 491 * gib, free: 9 * gib),
          meminfo: meminfoOf(total: 60, available: 47),
          beforeStart: (machine) => machine.troubles = told.troubles,
        );
        final events = machine.watching();
        await until(
          () => events.lastOrNull?.machine?.diskTrouble != null,
          what: 'the trouble in a reading',
        );

        final low = events.last.machine!.diskTrouble!;
        expect(
          [low.kind, low.left, low.growsHere],
          [DiskTroubleKind.low, 9 * gib, false],
        );
      },
    );
  });
}

/// The disk's troubles as a server has them, on a disk of the test's: what
/// they called your phone of, and what went (mechanics only).
final class _Told {
  _Told._(this.disk, this.troubles, this._words);

  static Future<_Told> start(
    TestSessionBuilder sessionBuilder,
    AgentService agents, {
    String? noteIn,
    List<int> reaches = const [],
    Exception? startsOn,
  }) async {
    Future<T> withSession<T>(Future<T> Function(Session) action) =>
        action(sessionBuilder.build());
    late final _Told told;
    final data = await newScratch('disk-data');
    final disk = DiskWrites(
      folder: data,
      every: const Duration(milliseconds: 20),
      log: printOnFailure,
    );
    disk.restart = () async => told.restarts++;
    final words = LastWords(
      disk: disk,
      agents: agents,
      withSession: withSession,
      newestOf: (_) async => const [],
      log: printOnFailure,
    );
    final troubles = DiskTroubles(
      disk: disk,
      lastWords: words,
      agents: agents,
      withSession: withSession,
      note: noteIn == null
          ? null
          : DiskNote(
              dataFolder: '/srv/ruddr',
              folders: () async => [noteIn],
              log: printOnFailure,
            ),
      push: (call, data, words) async {
        told.calls.add((id: call, data: data, words: words));
        return (reached: reaches, owed: false);
      },
      gone: (call, _, to) async => told.gones.add((id: call, to: to)),
      log: printOnFailure,
    );
    told = _Told._(disk, troubles, words).._error = startsOn;
    disk.tries.add(() async {
      if (told._error case final error?) throw error;
    });
    await words.start(const Stream.empty());
    await troubles.start();
    addTearDown(told.stop);
    return told;
  }

  final DiskWrites disk;
  final DiskTroubles troubles;
  final LastWords _words;
  Exception? _error;

  /// How often the server was to start again.
  var restarts = 0;
  var _stopped = false;

  final calls = <({int id, PushData data, PushWords? words})>[];
  final gones = <({int id, List<int> to})>[];

  /// From now on each write ends with the system's error [number], and one
  /// of the server's just did.
  void endsWritesWith(int number) {
    _error = FileSystemException('', null, OSError('', number));
    disk.failed(_error!);
  }

  /// From now on each write of the database's ends with SQLite's READONLY,
  /// while the disk takes files, and one of the server's just did.
  void databaseIsReadOnly() {
    _error = DatabaseQueryException(
      'attempt to write a readonly database',
      code: '8',
    );
    disk.failed(_error!);
  }

  /// From now on writes go through.
  void takesWrites() => _error = null;

  /// Once what was begun of the calls is done.
  Future<void> settled() => troubles.settled;

  Future<void> stop() async {
    if (_stopped) return;
    _stopped = true;
    await troubles.close();
    await _words.close();
    await disk.close();
  }
}
