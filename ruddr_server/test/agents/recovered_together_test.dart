import 'dart:async';
import 'dart:io';

import 'package:hc_client/hc_client.dart';
import 'package:ruddr_server/src/agents/agent_machine.dart'
    show
        AgentColumns,
        CompactionAsk,
        CompactionFor,
        CompactionPhase,
        CompactionRec;
import 'package:ruddr_server/src/agents/agent_service.dart';
import 'package:ruddr_server/src/agents/compaction_log.dart';
import 'package:ruddr_server/src/agents/outside_sessions.dart';
import 'package:ruddr_server/src/agents/server_hc.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:serverpod/serverpod.dart' show InternalSession, Server, Session;
import 'package:serverpod_database/serverpod_database.dart'
    show LogQueryFunction;
import 'package:test/test.dart';

import '../chats/support/held_sessions.dart';
import '../hc/support/fake_core.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../support/agent_state.dart';

/// What a server's start recovers of its agents, squared with hc, is stored
/// in one transaction, whatever their number (S713): the list waits for it.
/// One that can't be stored holds up no other, and what a stop kept from
/// being stored is recovered at the next start.
void main() {
  withServerpod(
    'What a start recovers of its agents',
    (builder, _) {
      late FakeHcCore core;
      late Project atlas;

      setUpAll(() async {
        atlas = await Project.db.insertRow(
          builder.build(),
          Project(
            name: 'atlas',
            folder: '/work/atlas',
            palette: ProjectPalette.blue,
            createdAt: DateTime.utc(2026, 12, 24, 8),
          ),
        );
      });

      setUp(() async {
        core = await FakeHcCore.start();
        addTearDown(core.stop);
      });

      /// The rows of [count] Claude chats whose agents run in hc, at rest
      /// unless [state] says otherwise, as a server that stopped left them,
      /// hc running no other; gone with their test. With [resuming], each is
      /// relaunching the session it gives for its place, from 1.
      Future<List<Chat>> agentsRunning(
        int count, {
        String state = 'idle',
        String Function(int place)? resuming,
      }) async {
        final session = builder.build();
        final chats = await Chat.db.insert(session, [
          for (var i = 1; i <= count; i++)
            withState(
              Chat(
                agentKind: AgentKind.claude,
                cwd: '/work/atlas',
                projectId: atlas.id,
                createdAt: DateTime.utc(2026, 12, 24, 8),
                launchKept: true,
                sessionId: resuming?.call(i),
              ),
              AgentColumns(hcAddress: 't$i', relaunching: resuming != null),
            ),
        ]);
        addTearDown(() => Chat.db.delete(builder.build(), chats));
        core.terminals = [
          for (final (index, chat) in chats.indexed)
            terminalRecord(
              't${index + 1}',
              labels: {
                'app': 'ruddr',
                'ruddr.agent': 'claude',
                'ruddr.chat': '${chat.id}',
              },
              status: {'state': state, 'msg': '', 'changed_ms': 1794031257032},
            ),
        ];
        return chats;
      }

      /// The server's agents, each asking the database by [withSession],
      /// saying to [log], their sessions elsewhere read by [outside]; stopped
      /// with their test.
      AgentService server(
        WithSession withSession, {
        void Function(String message)? log,
        OutsideSessions? outside,
      }) {
        final agents = AgentService(
          gateway: HcGateway(
            socketPath: core.socketPath,
            filter: ServerHc.filter,
            requiredFeatures: ServerHc.requiredFeatures,
          ),
          hooksDirectory: '/scratch/hooks',
          withSession: withSession,
          outside: outside,
          log: log,
        );
        addTearDown(agents.close);
        return agents;
      }

      Future<T> plainly<T>(Future<T> Function(Session session) action) =>
          action(builder.build());

      /// The moves [chat]'s log holds, in their order, once [service] wrote
      /// those it owes.
      Future<List<String>> movesOf(AgentService service, Chat chat) async {
        await service.keepLog();
        return [
          for (final row in await AgentLog.db.find(
            builder.build(),
            where: (t) => t.chatId.equals(chat.id!),
            orderBy: (t) => t.id,
          ))
            row.move,
        ];
      }

      /// How many times the start of a server with [agents] agents running
      /// alone asks the database to write, until its state is whole and it
      /// stopped, its log written; they go after.
      Future<int> writesOfAStart({required int agents}) async {
        final chats = await agentsRunning(agents);
        final writes = <String>[];
        final service = server(<T>(action) async {
          final session = _ToldSession(builder.build().server, (query) {
            if (!query.startsWith('SELECT')) writes.add(query);
          });
          try {
            return await action(session);
          } finally {
            await session.close();
          }
        });
        await service.start();
        await service.ready;
        await service.close();
        final asked = writes.length;
        await Chat.db.delete(builder.build(), chats);
        return asked;
      }

      test(
        'Given a server stopped with three agents running, and one with twelve, '
        'when each starts, '
        'then each asks the database for as many writes.',
        () async {
          final ofThree = await writesOfAStart(agents: 3);
          final ofTwelve = await writesOfAStart(agents: 12);

          expect((ofThree > 0, ofTwelve), (true, ofThree));
        },
      );

      group(
        'Given a server stopped with three agents running, and a database that refuses the second one\'s record,',
        () {
          late List<Chat> chats;

          setUp(() async {
            chats = await agentsRunning(3);
            await builder.build().db.unsafeExecute('''
              CREATE TRIGGER refuse_second BEFORE UPDATE OF "agentRecord"
              ON "chat" WHEN NEW.id = ${chats[1].id}
              BEGIN SELECT RAISE(ABORT, 'the disk refuses it'); END;
            ''');
            addTearDown(
              () => builder.build().db.unsafeExecute(
                'DROP TRIGGER IF EXISTS refuse_second',
              ),
            );
          });

          group('when it starts,', () {
            late List<List<String>> moves;
            late List<String> refusals;

            setUp(() async {
              final logs = <String>[];
              final service = server(plainly, log: logs.add);
              await service.start();
              await service.ready;
              moves = [for (final chat in chats) await movesOf(service, chat)];
              refusals = [
                for (final line in logs)
                  if (line.startsWith('could not keep chat ')) line,
              ];
            });

            test('then the other two are stored, each once.', () {
              expect(moves, [
                ['recovered'],
                <String>[],
                ['recovered'],
              ]);
            });

            test('then its log names the second one alone.', () {
              expect(refusals, [
                allOf(
                  startsWith(
                    'could not keep chat ${chats[1].id}\'s recovered: ',
                  ),
                  contains('the disk refuses it'),
                ),
              ]);
            });
          });

          test(
            'when it starts, the database takes that record again, and that agent ends, '
            'then its record is stored with both.',
            () async {
              final service = server(plainly);
              await service.start();
              await service.ready;
              await builder.build().db.unsafeExecute(
                'DROP TRIGGER refuse_second',
              );
              core.push(event(1, 'finished', 't2', {'exit_code': 0}));
              await until(
                () => service.rowOf(chats[1].id!)?.endedAt != null,
                what: 'the second one\'s end',
              );

              expect(await movesOf(service, chats[1]), [
                'recovered',
                'processEnded',
              ]);
            },
          );
        },
      );

      group(
        'Given a server stopped with two agents running, each compacting since 08:05, the first for you and the second for its idle rule, and no history of either kept yet,',
        () {
          late List<Chat> chats;

          setUp(() async {
            CompactionRec since0805(int id, CompactionFor cause, String on) =>
                CompactionRec(
                  id,
                  attempt: 1,
                  asks: [CompactionAsk(cause)],
                  phase: CompactionPhase.typed,
                  terminal: on,
                  typedAt: DateTime.utc(2026, 12, 24, 8, 5),
                  handed: true,
                );
            chats = await agentsRunning(2);
            await Chat.db.update(builder.build(), [
              withCompactionAdded(
                chats[0],
                (id) => since0805(id, CompactionFor.you, 't1'),
              ),
              withCompactionAdded(
                chats[1],
                (id) => since0805(id, CompactionFor.idle, 't2'),
              ),
            ]);
          });

          group('when it starts,', () {
            late CompactionLog history;
            late List<List<CompactionCause>> kept;

            setUp(() async {
              history = CompactionLog(withSession: plainly);
              await history.start();
              final service = server(plainly)..compactionLog = history;
              await service.start();
              await service.ready;
              kept = [
                for (final chat in chats)
                  [
                    for (final row in await Compaction.db.find(
                      builder.build(),
                      where: (t) => t.chatId.equals(chat.id!),
                    ))
                      row.cause,
                  ],
              ];
            });

            test('then each one\'s history has its own, and no other.', () {
              expect(kept, [
                [CompactionCause.you],
                [CompactionCause.idle],
              ]);
            });

            test(
              'then a line of each\'s compaction at 08:06 takes its cause from its own.',
              () {
                final at = DateTime.utc(2026, 12, 24, 8, 6);

                expect(
                  [
                    for (final chat in chats)
                      history.lineAt(chat.id!, at)?.cause,
                  ],
                  [CompactionCause.you, CompactionCause.idle],
                );
              },
            );
          });
        },
      );

      group(
        'Given a server that started with two agents at work, each resuming a Claude session, and the look at whether the second\'s runs elsewhere not over yet,',
        () {
          late List<Chat> chats;
          late _HeldLook look;
          late AgentService service;

          setUp(() async {
            chats = await agentsRunning(
              2,
              state: 'working',
              resuming: (i) => '58c266d9-2222-4111-8111-00000000000$i',
            );
            look = _HeldLook('/scratch/claude/sessions', at: 2);
            addTearDown(look.release);
            service = look.run(
              () => server(
                plainly,
                outside: OutsideSessions(
                  homes: {AgentKind.claude: '/scratch/claude'},
                ),
              ),
            );
            await look.run(service.start);
            await untilDone(look.held, 'the second\'s look');
          });

          test(
            'when the first comes to rest, and the look ends, '
            'then the first is at rest.',
            () async {
              final told = service.gateway.changes.firstWhere(
                (change) => change is HcChanged,
              );
              core.push(
                event(1, 'status', 't1', {
                  'status': {'state': 'idle'},
                  'records': <String, Object?>{},
                  'reported': true,
                }),
              );
              await untilDone(told, 'the server told of its rest');
              look.release();
              await service.ready;

              expect(
                service.recordOf(chats[0].id!)?.liveTerminal?.status,
                AgentState.idle,
              );
            },
          );
        },
      );

      group(
        'Given a server that started with three agents running, and what it recovers of them not stored yet,',
        () {
          late List<Chat> chats;
          late HeldSessions held;
          late AgentService service;

          setUp(() async {
            chats = await agentsRunning(3);
            held = HeldSessions(builder);
            service = server(held.call);
            addTearDown(held.release);
            await service.start();
            held.hold();
            await until(
              () => service.gateway.connected && held.running > 0,
              what: 'what it recovers held as it\'s stored',
            );
          });

          test(
            'when one of them ends, and it\'s stored, '
            'then that one\'s log says it was recovered, then that it ended.',
            () async {
              final told = service.gateway.changes.firstWhere(
                (change) => change is HcChanged && !change.terminal.live,
              );
              core.push(event(1, 'finished', 't2', {'exit_code': 0}));
              await untilDone(told, 'the server told of its end');
              held.release();
              await until(
                () => service.rowOf(chats[1].id!)?.endedAt != null,
                what: 'its end in its record',
              );

              expect(await movesOf(service, chats[1]), [
                'recovered',
                'processEnded',
              ]);
            },
          );

          test(
            'when it stops there, and starts again, '
            'then all three are recovered, each once.',
            () async {
              final again = server(plainly);
              await again.start();
              await again.ready;

              expect(
                [for (final chat in chats) await movesOf(again, chat)],
                [
                  ['recovered'],
                  ['recovered'],
                  ['recovered'],
                ],
              );
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}

/// A session that tells each query it makes, a batch of them once.
final class _ToldSession extends InternalSession {
  _ToldSession(Server server, this._told)
    : super(server: server, enableLogging: false);

  final void Function(String query) _told;

  @override
  LogQueryFunction? get logQuery =>
      ({
        required query,
        required duration,
        required numRowsAffected,
        required error,
        required stackTrace,
      }) => _told(query);
}

/// The looks at the folder at [path], where Claude keeps what it runs, that
/// what [run] starts makes: the one of place [at], from 1, waits for
/// [release], and [held] tells it does. None finds the folder.
final class _HeldLook {
  _HeldLook(this.path, {required this.at});

  final String path;
  final int at;
  final _held = Completer<void>();
  final _released = Completer<void>();
  var _looks = 0;

  Future<void> get held => _held.future;

  void release() {
    if (!_released.isCompleted) _released.complete();
  }

  T run<T>(T Function() body) {
    final outside = Zone.current;
    return IOOverrides.runZoned(
      body,
      createDirectory: (name) =>
          name == path ? _LookedAt(this) : outside.run(() => Directory(name)),
    );
  }

  Future<bool> _exists() async {
    _looks++;
    if (_looks == at) {
      _held.complete();
      await untilDone(_released.future, 'the look let go');
    }
    return false;
  }
}

final class _LookedAt implements Directory {
  _LookedAt(this._look);

  final _HeldLook _look;

  @override
  Future<bool> exists() => _look._exists();

  @override
  Object? noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
