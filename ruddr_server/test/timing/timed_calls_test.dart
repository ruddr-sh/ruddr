import 'dart:async';
import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/machine/disk_writes.dart';
import 'package:ruddr_server/src/reads_aside.dart' show ReadsOver;
import 'package:ruddr_server/src/serial.dart';
import 'package:ruddr_server/src/timing/call_time.dart';
import 'package:ruddr_server/src/timing/call_times.dart';
import 'package:ruddr_server/src/timing/call_timing.dart';
import 'package:ruddr_server/src/timing/loop_watch.dart';
import 'package:ruddr_server/src/timing/timed_database.dart';
import 'package:ruddr_server/src/timing/timed_endpoints.dart';
import 'package:ruddr_server/src/transcripts/launch_reads.dart' show readApart;
import 'package:serverpod/serverpod.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../transcripts/support/fixtures.dart';
import '../transcripts/support/large_transcripts.dart' show holdReadsApart;

/// Every call timed (S155): its time kept as its endpoint's and method's,
/// and a call of 100 ms or more telling its session's log, which
/// Serverpod writes as a slow session's, where that time went; and where it
/// went kept beside it (S629): the lock it waited for, a long read's turn
/// (L589), the database's writer, and the event loop, each by its name; of
/// a chat's call, which chat's; and who held the writer in a long wait for
/// it (L598). And one that ends with a file's error is answered in your PC's
/// disk's words only where that disk is what refuses (S749), and a stream whose
/// read the server's stop cut tells nothing of it (S968).
void main() {
  /// How long a call is held in these tests: far over what one takes here
  /// with nothing in its way.
  const holds = Duration(milliseconds: 100);

  /// The call [name], timed in [folder]'s records, that runs [work], the
  /// event loop watched by [loop] (mechanics only).
  Future<CallTime> Function() timedCall(
    String folder,
    Future<void> Function() work, {
    LoopWatch? loop,
    String name = 'asks.one',
  }) {
    final [endpoint, method] = name.split('.');
    final endpoints = _Endpoints({
      endpoint: {
        method: (session, params) => work(),
      },
    });
    final times = CallTimes(folder: folder);
    addTearDown(times.close);
    timeCalls(endpoints, times, loop: loop);
    final call =
        endpoints.connectors[endpoint]!.methodConnectors[method]!
            as MethodConnector;
    return () async {
      final session = _Session();
      await call.call(session, {});
      await session.closeNow();
      await times.flush();
      final kept = await CallTimes.readCalls(
        folder,
        since: DateTime.utc(2000),
      );
      return kept.single.call;
    };
  }

  group('Given the units\' lock held by another call\'s write,', () {
    late String folder;
    late Serial lock;
    late Completer<void> held;

    setUpAll(() async {
      folder = (await scratchFolder()).path;
      lock = Serial('units');
      held = Completer<void>();
      unawaited(lock.run(() => held.future));
    });

    test(
      'when a call waits 100 ms for it, '
      'then its record names the units\' lock, with that time, and no other part.',
      () async {
        final call = timedCall(folder, () => lock.run(() async {}));
        final answered = call();
        final waited = Stopwatch()..start();
        await until(() => waited.elapsed >= holds, what: '100 ms to pass');
        held.complete();
        final kept = await answered;

        expect(
          [
            kept.locks.keys.toList(),
            kept.locks['units']! >= holds,
            kept.parts,
          ],
          [
            ['units'],
            true,
            <CallPart, Duration>{},
          ],
        );
      },
    );
  });

  group('Given as many long reads going on as run at once,', () {
    late String folder;
    late Future<void> Function() endThem;

    setUpAll(() async {
      folder = (await scratchFolder()).path;
      endThem = await holdReadsApart();
    });

    test(
      'when a call waits 100 ms for its own long read\'s turn, '
      'then its record names the long read\'s turn, with that time, and no lock nor other part.',
      () async {
        final call = timedCall(folder, () => readApart(() {}));
        final answered = call();
        final waited = Stopwatch()..start();
        await until(() => waited.elapsed >= holds, what: '100 ms to pass');
        await endThem();
        final kept = await answered;

        expect(
          [
            kept.locks,
            kept.parts.keys.toList(),
            kept.of(CallPart.longRead) >= holds,
          ],
          [
            <String, Duration>{},
            [CallPart.longRead],
            true,
          ],
        );
      },
    );
  });

  group(
    'Given chat.links and chats.archive timed, the calls\' times kept in a scratch folder,',
    () {
      late String folder;
      late CallTimes times;
      late _Endpoints endpoints;

      setUp(() async {
        folder = (await scratchFolder()).path;
        endpoints = _Endpoints({
          'chat': {'links': (session, params) async {}},
          'chats': {'archive': (session, params) async {}},
        });
        times = CallTimes(folder: folder);
        addTearDown(times.close);
        timeCalls(endpoints, times);
      });

      /// The call kept once [endpoint]'s [name] was called for chat
      /// [chatId] (mechanics only).
      Future<CallTime> called(
        String endpoint,
        String name, {
        required int chatId,
      }) async {
        final call =
            endpoints.connectors[endpoint]!.methodConnectors[name]!
                as MethodConnector;
        final session = _Session();
        await call.call(session, {'chatId': chatId});
        await session.closeNow();
        await times.flush();
        final kept = await CallTimes.readCalls(
          folder,
          since: DateTime.utc(2000),
        );
        return kept.single.call;
      }

      test(
        'when chat 26\'s links are asked for, '
        'then the call\'s record names chat 26.',
        () async {
          final kept = await called('chat', 'links', chatId: 26);

          expect((kept.call, kept.chat), ('chat.links', 26));
        },
      );

      test(
        'when chat 26 is archived, '
        'then the call\'s record names no chat.',
        () async {
          final kept = await called('chats', 'archive', chatId: 26);

          expect((kept.call, kept.chat), ('chats.archive', null));
        },
      );
    },
  );

  group('Given the event loop watched every 10 ms,', () {
    late String folder;
    late LoopWatch loop;

    setUp(() async {
      folder = (await scratchFolder()).path;
      loop = LoopWatch(every: const Duration(milliseconds: 10))..start();
      addTearDown(loop.stop);
    });

    test(
      'when a call runs as other work holds the loop for 100 ms, '
      'then its record says how long the loop was held.',
      () async {
        final call = timedCall(folder, () async {
          Timer.run(() => _holdTheLoop(holds));
          await pumpEventQueue();
        }, loop: loop);

        final kept = await call();

        expect(kept.loop, greaterThanOrEqualTo(holds - loop.every));
      },
    );

    test(
      'when the loop was held for half a second before a call came, '
      'then the call\'s record holds none of it.',
      () async {
        final call = timedCall(folder, () async {}, loop: loop);
        _holdTheLoop(holds * 5);
        final whole = Stopwatch()..start();
        final kept = await call();
        whole.stop();

        // No more than the call took, whatever else the machine does: what
        // came before it would be more (S957).
        expect(kept.loop, lessThanOrEqualTo(whole.elapsed));
      },
    );
  });

  test(
    'Given the event loop watched every 10 ms, its stalls kept with the calls\' times, '
    'when the server\'s own work holds it for 100 ms with no call running, '
    'then the stall is kept by itself, with how long it lasted.',
    () async {
      final folder = (await scratchFolder()).path;
      final times = CallTimes(folder: folder);
      addTearDown(times.close);
      final told = Completer<void>();
      final loop = LoopWatch(
        every: const Duration(milliseconds: 10),
        stall: holds ~/ 2,
        onStall: (took) {
          times.recordStall(took);
          if (!told.isCompleted) told.complete();
        },
      )..start();
      addTearDown(loop.stop);

      _holdTheLoop(holds);
      await untilDone(told.future, 'the stall told');
      loop.stop();
      await times.flush();
      final kept = await CallTimes.readStalls(
        folder,
        since: DateTime.utc(2000),
      );

      expect(kept.first.took, greaterThanOrEqualTo(holds - loop.every));
    },
  );

  var writer = WriterTurns();

  withServerpod(
    'A call that writes to the database',
    (builder, _) {
      /// A project's row, to write (mechanics only).
      Project project(String name) => Project(
        name: name,
        folder: '/srv/$name',
        palette: ProjectPalette.values.first,
        createdAt: DateTime.utc(2026, 12, 23),
      );

      group(
        'Given the database\'s writer held by a transaction of the server\'s own,',
        () {
          late String folder;
          late Completer<void> held;
          late Future<void> holding;

          setUp(() async {
            folder = (await scratchFolder()).path;
            held = Completer<void>();
            addTearDown(() {
              if (!held.isCompleted) held.complete();
            });
            final begun = Completer<void>();
            holding = builder.build().db.transaction((_) {
              begun.complete();
              return held.future;
            });
            await untilDone(begun.future, 'the transaction begun');
          });

          /// [call]'s record, the writer let go 100 ms after it was asked.
          Future<CallTime> heldFor100Ms(
            Future<CallTime> Function() call,
          ) async {
            final answered = call();
            final waited = Stopwatch()..start();
            await until(() => waited.elapsed >= holds, what: '100 ms to pass');
            held.complete();
            await holding;
            return answered;
          }

          test(
            'when a call that inserts a row waits 100 ms for it, '
            'then its record says how long it waited for the writer, apart from its own statement.',
            () async {
              final kept = await heldFor100Ms(
                timedCall(
                  folder,
                  () => Project.db.insertRow(builder.build(), project('tide')),
                ),
              );

              final writer = kept.of(CallPart.writer);
              expect(
                [
                  writer >= holds,
                  writer + kept.of(CallPart.database) <= kept.took,
                ],
                [true, true],
              );
            },
          );

          test(
            'when a call that writes two rows in a transaction waits 100 ms for it, '
            'then its record says how long it waited for the writer, apart from its own statements.',
            () async {
              final kept = await heldFor100Ms(
                timedCall(folder, () {
                  final session = builder.build();
                  return session.db.transaction((tx) async {
                    for (final name in ['atlas', 'harbor']) {
                      await Project.db.insertRow(
                        session,
                        project(name),
                        transaction: tx,
                      );
                    }
                  });
                }),
              );

              final writer = kept.of(CallPart.writer);
              expect(
                [
                  writer >= holds,
                  writer + kept.of(CallPart.database) <= kept.took,
                ],
                [true, true],
              );
            },
          );

          test(
            'when a call that inserts two rows in one statement waits 100 ms for it, '
            'then its record says how long it waited for the writer once.',
            () async {
              final kept = await heldFor100Ms(
                timedCall(
                  folder,
                  () => Project.db.insert(builder.build(), [
                    project('cove'),
                    project('reef'),
                  ]),
                ),
              );

              final writer = kept.of(CallPart.writer);
              expect(
                [
                  writer >= holds,
                  writer + kept.of(CallPart.database) <= kept.took,
                ],
                [true, true],
              );
            },
          );

          test(
            'when a call only reads, '
            'then it\'s answered while the writer is held, its record naming no wait for it.',
            () async {
              final kept = await untilDone(
                timedCall(
                  folder,
                  () => Project.db.count(builder.build()),
                )(),
                'the read',
              );

              expect(kept.of(CallPart.writer), Duration.zero);
            },
          );
        },
      );

      group('Given a call timed that inserts a project\'s row,', () {
        late String folder;
        late Future<CallTime> Function() inserts;

        setUp(() async {
          folder = (await scratchFolder()).path;
          // No row of another test's: a project's folder is its alone.
          await Project.db.deleteWhere(
            builder.build(),
            where: (t) => Constant.bool(true),
          );
          writer = WriterTurns();
          inserts = timedCall(
            folder,
            () => Project.db.insertRow(builder.build(), project('tide')),
          );
        });

        /// A transaction that has the writer until it's let go
        /// ([_Held.letGo]), asked for through [ask] (mechanics only).
        _Held holdsTheWriter(
          Future<void> Function(Future<void> Function() transaction) ask, {
          Future<void> Function(Session session, Transaction tx)? writes,
        }) {
          final held = _Held();
          addTearDown(held.letGo);
          held.ended = ask(() {
            final session = builder.build();
            return session.db.transaction((tx) async {
              await writes?.call(session, tx);
              held.begun.complete();
              return held._gone.future;
            });
          });
          return held;
        }

        /// Lets [held] go 100 ms from now, and waits for its end.
        Future<void> letGoAfter100Ms(_Held held) async {
          final waited = Stopwatch()..start();
          await until(() => waited.elapsed >= holds, what: '100 ms to pass');
          held.letGo();
          await untilDone(held.ended, 'the write ended');
        }

        test(
          'when it waits 100 ms behind a write of chats.seen\'s, '
          'then its record says chats.seen held the writer for that long.',
          () async {
            final other = (await scratchFolder()).path;
            final seen = holdsTheWriter(
              (transaction) =>
                  timedCall(other, transaction, name: 'chats.seen')(),
            );
            await untilDone(seen.begun.future, 'the write begun');

            final answered = inserts();
            await letGoAfter100Ms(seen);
            final kept = await answered;

            expect(
              {
                for (final MapEntry(key: name, value: hold)
                    in kept.holds.entries)
                  name: hold.held >= holds,
              },
              {'chats.seen': true},
            );
          },
        );

        test(
          'when it waits behind a write of the server\'s own, the threads\', for 100 ms, '
          'then its record says threads held the writer for that long.',
          () async {
            final own = holdsTheWriter(
              (transaction) => WriterTurns.as('threads', transaction),
            );
            await untilDone(own.begun.future, 'the write begun');

            final answered = inserts();
            await letGoAfter100Ms(own);
            final kept = await answered;

            expect(
              {
                for (final MapEntry(key: name, value: hold)
                    in kept.holds.entries)
                  name: hold.held >= holds,
              },
              {'threads': true},
            );
          },
        );

        test(
          'when it waits behind two writes, chats.seen\'s for 100 ms and then the threads\' for 100 ms, '
          'then its record says how long each held the writer, together no longer than it waited.',
          () async {
            final other = (await scratchFolder()).path;
            final seen = holdsTheWriter(
              (transaction) =>
                  timedCall(other, transaction, name: 'chats.seen')(),
            );
            await untilDone(seen.begun.future, 'the first write begun');
            final own = holdsTheWriter(
              (transaction) => WriterTurns.as('threads', transaction),
            );

            final answered = inserts();
            await letGoAfter100Ms(seen);
            await untilDone(own.begun.future, 'the second write begun');
            await letGoAfter100Ms(own);
            final kept = await answered;

            final together = kept.holds.values.fold(
              Duration.zero,
              (sum, hold) => sum + hold.held,
            );
            expect(
              (
                chatsSeen: kept.holds['chats.seen']!.held >= holds,
                threads: kept.holds['threads']!.held >= holds,
                names: kept.holds.length,
                withinItsWait: together <= kept.of(CallPart.writer),
              ),
              (chatsSeen: true, threads: true, names: 2, withinItsWait: true),
            );
          },
        );

        test(
          'when it waits behind what chats.seen handed on to the threads and replied, '
          'then its record says threads held the writer.',
          () async {
            final other = (await scratchFolder()).path;
            final replied = Completer<void>();
            late final _Held own;
            await timedCall(other, () async {
              own = holdsTheWriter(
                (transaction) => replied.future.then(
                  (_) => WriterTurns.as('threads', transaction),
                ),
              );
            }, name: 'chats.seen')();
            replied.complete();
            await untilDone(own.begun.future, 'the write begun');

            final answered = inserts();
            await letGoAfter100Ms(own);
            final kept = await answered;

            expect(kept.holds.keys, ['threads']);
          },
        );

        test(
          'when its wait is shorter than the least one named, '
          'then its record says how long it waited, and names no one.',
          () async {
            writer = WriterTurns(named: const Duration(hours: 1));
            final own = holdsTheWriter(
              (transaction) => WriterTurns.as('threads', transaction),
            );
            await untilDone(own.begun.future, 'the write begun');

            final answered = inserts();
            await letGoAfter100Ms(own);
            final kept = await answered;

            expect(
              [kept.of(CallPart.writer) >= holds, kept.holds],
              [true, isEmpty],
            );
          },
        );

        test(
          'when the event loop is held for 100 ms as it waits behind the threads\' write, '
          'then its record says how long the loop was held beside the threads\' hold.',
          () async {
            final loop = LoopWatch(every: const Duration(milliseconds: 10))
              ..start();
            addTearDown(loop.stop);
            writer = WriterTurns(loop: loop);
            final own = holdsTheWriter(
              (transaction) => WriterTurns.as('threads', transaction),
            );
            await untilDone(own.begun.future, 'the write begun');

            final answered = inserts();
            _holdTheLoop(holds);
            own.letGo();
            final kept = await answered;

            expect(
              kept.holds['threads']!.loop,
              greaterThanOrEqualTo(holds - loop.every),
            );
          },
        );

        test(
          'when it waits behind the threads\' write of a project named harbor, '
          'then its line holds neither harbor nor the row\'s table.',
          () async {
            final own = holdsTheWriter(
              (transaction) => WriterTurns.as('threads', transaction),
              writes: (session, tx) => Project.db.insertRow(
                session,
                project('harbor'),
                transaction: tx,
              ),
            );
            await untilDone(own.begun.future, 'the write begun');

            final answered = inserts();
            await letGoAfter100Ms(own);
            await answered;
            final lines = [
              for (final file in Directory(folder).listSync())
                (file as File).readAsStringSync(),
            ].join();

            expect(
              [
                for (final word in ['threads', 'harbor', 'project'])
                  lines.contains(word),
              ],
              [true, false, false],
            );
          },
        );
      });
    },
    rollbackDatabase: RollbackDatabase.disabled,
    databaseInterceptor: (_, database) => TimedDatabase(database, writer),
  );

  group(
    'Given decisions.answer timed, the calls\' times kept in a scratch folder, its call waiting 120 ms for the units\' lock,',
    () {
      late String folder;
      late CallTimes times;
      late MethodConnector answer;
      late Duration took;

      setUp(() async {
        folder = (await scratchFolder()).path;
        final endpoints = _Endpoints({
          'decisions': {
            'answer': (session, params) async {
              CallTiming.addLock('units', const Duration(milliseconds: 120));
              return 'answered';
            },
          },
        });
        times = CallTimes(folder: folder);
        addTearDown(times.close);
        timeCalls(endpoints, times, watch: () => _Watch(() => took));
        answer =
            endpoints.connectors['decisions']!.methodConnectors['answer']!
                as MethodConnector;
      });

      test(
        'when it\'s called, taking 150 ms in all, '
        'then its log says where its time went: lock units 120 ms · the rest 30 ms.',
        () async {
          took = const Duration(milliseconds: 150);
          final session = _Session();

          await answer.call(session, {});
          await session.closeNow();

          expect(session.logged, [
            'where its time went: lock units 120 ms · the rest 30 ms',
          ]);
        },
      );

      test(
        'when it\'s called, taking 50 ms in all, '
        'then its log says nothing, and its 50 ms are kept as decisions.answer\'s.',
        () async {
          took = const Duration(milliseconds: 50);
          final session = _Session();

          await answer.call(session, {});
          await session.closeNow();
          await times.flush();
          final kept = await CallTimes.read(
            folder,
            since: DateTime.utc(2000),
          );

          expect(
            [session.logged, kept],
            [
              <String>[],
              {
                'decisions.answer': [50.0],
              },
            ],
          );
        },
      );
    },
  );

  group(
    'Given files.save, which writes to a drive that can only be read, and your PC\'s disk taking what the server writes,',
    () {
      late DiskWrites disk;
      late MethodConnector save;

      setUp(() async {
        disk = DiskWrites(folder: (await scratchFolder()).path);
        addTearDown(disk.close);
        final endpoints = _Endpoints({
          'files': {
            'save': (session, params) async => throw _onlyRead,
          },
        });
        refuseOnDisk(endpoints, disk, chatOf: (_) async => null);
        save =
            endpoints.connectors['files']!.methodConnectors['save']!
                as MethodConnector;
      });

      test(
        'when it\'s called, '
        'then it ends with that drive\'s own error, and your PC\'s disk isn\'t said to refuse.',
        () async {
          final ended = await _failureOf(() => save.call(_Session(), {}));

          expect([ended, disk.stop], [_onlyRead, null]);
        },
      );
    },
  );

  test(
    'Given chat.watch, whose read the server\'s stop cuts once it told "ebb", '
    'when a device follows it, '
    'then it hears "ebb", and neither an error nor an end.',
    () async {
      final watched = StreamController<String>()
        ..add('ebb')
        ..addError(ReadsOver());
      unawaited(watched.close());

      final heard = await _heardOf(watched);

      expect(heard, ['ebb']);
    },
  );

  test(
    'Given chat.watch, which can\'t read a file once it told "ebb", '
    'when a device follows it, '
    'then it hears "ebb", that error, and its end.',
    () async {
      final watched = StreamController<String>()
        ..add('ebb')
        ..addError(_onlyRead);
      unawaited(watched.close());

      final heard = await _heardOf(watched);

      expect(heard, ['ebb', _onlyRead, 'over']);
    },
  );
}

/// Follows chat.watch, whose method gives [watched], as a server gives it to a
/// device; what it hears, "over" its end, comes once [watched] is told whole
/// (mechanics only).
Future<List<Object?>> _heardOf(StreamController<String> watched) async {
  final endpoints = _Endpoints(
    const {},
    streams: {
      'chat': {'watch': (session, params, streams) => watched.stream},
    },
  );
  endWithReads(endpoints);
  final watch =
      endpoints.connectors['chat']!.methodConnectors['watch']!
          as MethodStreamConnector;
  final heard = <Object?>[];
  final Stream<Object?> events = watch.call(_Session(), {}, {});
  final follows = events.listen(
    heard.add,
    onError: heard.add,
    onDone: () => heard.add('over'),
  );
  addTearDown(follows.cancel);
  await untilDone(watched.done, 'all of it told');
  await pumpEventQueue();
  return heard;
}

/// A file's error on a drive that can only be read, as Linux gives it.
const _onlyRead = FileSystemException(
  'Cannot open file',
  '/mnt/stick/dock.txt',
  OSError('Read-only file system', 30),
);

/// What [call] ended with; null when it went (mechanics only).
Future<Object?> _failureOf(Future<Object?> Function() call) async {
  try {
    await call();
    return null;
  } on Object catch (error) {
    return error;
  }
}

/// A write that has the database's writer until it's let go.
final class _Held {
  /// Done once it has the writer.
  final begun = Completer<void>();
  final _gone = Completer<void>();

  /// Done once it ended.
  late final Future<void> ended;

  void letGo() {
    if (!_gone.isCompleted) _gone.complete();
  }
}

/// Holds the event loop for [time], as work that never lets go of it does
/// (mechanics only).
void _holdTheLoop(Duration time) {
  final watch = Stopwatch()..start();
  while (watch.elapsed < time) {}
}

/// Endpoints of [methods], each by its endpoint's name and its own.
final class _Endpoints extends EndpointDispatch {
  _Endpoints(
    Map<String, Map<String, MethodCall>> methods, {
    Map<String, Map<String, MethodStream>> streams = const {},
  }) {
    for (final MapEntry(key: name, value: calls) in streams.entries) {
      connectors[name] = EndpointConnector(
        name: name,
        endpoint: _Endpoint(),
        methodConnectors: {
          for (final MapEntry(key: method, value: call) in calls.entries)
            method: MethodStreamConnector(
              name: method,
              params: {},
              streamParams: {},
              returnType: MethodStreamReturnType.streamType,
              call: call,
            ),
        },
      );
    }
    for (final MapEntry(key: name, value: calls) in methods.entries) {
      connectors[name] = EndpointConnector(
        name: name,
        endpoint: _Endpoint(),
        methodConnectors: {
          for (final MapEntry(key: method, value: call) in calls.entries)
            method: MethodConnector(name: method, params: {}, call: call),
        },
      );
    }
  }

  @override
  void initializeEndpoints(Server server) {}
}

final class _Endpoint extends Endpoint {}

/// A call's watch whose time is [elapsedNow]'s, however long it ran.
final class _Watch implements Stopwatch {
  _Watch(this.elapsedNow);

  final Duration Function() elapsedNow;

  @override
  Duration get elapsed => elapsedNow();

  @override
  void start() {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// A call's session as the timing sees it: what it was told to log, and
/// its listeners to its close.
final class _Session implements Session {
  final logged = <String>[];
  final _closing = <WillCloseListener>[];

  @override
  void addWillCloseListener(WillCloseListener listener) =>
      _closing.add(listener);

  @override
  void log(
    String message, {
    LogLevel? level,
    dynamic exception,
    StackTrace? stackTrace,
    Map<String, Object?>? metadata,
  }) => logged.add(message);

  /// Closes it, as Serverpod does once the call replied.
  Future<void> closeNow() async {
    for (final listener in _closing) {
      await listener(this);
    }
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
