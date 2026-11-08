import 'dart:async';

import 'package:command_server/src/agents/agent_service.dart';
import 'package:command_server/src/agents/outside_sessions.dart';
import 'package:command_server/src/generated/protocol.dart';
import 'package:command_server/src/hc/gateway.dart';
import 'package:test/test.dart';

import '../hc/support/fake_core.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/fake_terminals.dart';
import 'support/outside_homes.dart';
import 'support/timer_gate.dart';

/// Bringing a session in again, as often as it's asked (SPEC §8.5): a
/// session already in is that chat's agent, and nothing else is done; a
/// chat whose launch hc never answered, with nothing telling it ran, goes
/// again in the same chat; and never two agents on one session.
void main() {
  withServerpod('Bringing a session in again', (sessionBuilder, _) {
    var sessions = 0;

    /// A session id of its own for each scenario: the database is shared.
    String newSession() =>
        '0b0e5d9c-1717-4a1a-8a1a-${'${++sessions}'.padLeft(12, '0')}';

    /// The services on a new fake core, reading scratch homes, whose hc
    /// takes the first `terminal.run` without answering until the test
    /// runs it: a launch's answer lost.
    Future<_World> start() async {
      final homes = await OutsideHomes.create();
      final core = await FakeHcCore.start();
      addTearDown(core.stop);
      final terminals = FakeTerminals(core);
      final normal = core.onCall;
      final world = _World(homes, core, terminals, normal);
      core.onCall = (method, params) {
        if (method == 'terminal.run' && world.loseFirstRun) {
          world.loseFirstRun = false;
          world.firstRun = Map.of(params);
          return FakeHcCore.noReply;
        }
        return normal(method, params);
      };
      world.agents = AgentService(
        gateway: HcGateway(
          socketPath: core.socketPath,
          minBackoff: const Duration(milliseconds: 10),
          maxBackoff: const Duration(milliseconds: 40),
        ),
        hooksDirectory: '/srv/command/hooks',
        withSession: <T>(action) async {
          if (world.holdNextCall case final release?) {
            world.holdNextCall = null;
            world.heldCall = true;
            await release.future;
          }
          world.databaseCalls++;
          return action(sessionBuilder.build());
        },
        outside: OutsideSessions(
          claudeHome: homes.claude,
          codexHome: homes.codex,
        ),
        runTimeout: world.answer.delay,
        attentionAfter: world.wait.delay,
        stopWait: const Duration(seconds: 2),
      );
      addTearDown(world.agents.close);
      await world.agents.start();
      await until(() => world.agents.gateway.connected);
      return world;
    }

    /// Brings [session] in through [world], its launch's answer lost and
    /// its wait for the terminal run out, so its chat ends holding it:
    /// stuck. Returns the chat's id.
    Future<int> stuck(_World world, String session, String folder) async {
      world.loseFirstRun = true;
      final launching = world.wait.run(
        () => world.answer.run(
          () => _outcome(
            world.agents.bringIn(
              LaunchRequest(
                kind: AgentKind.claude,
                cwd: folder,
                session: session,
              ),
            ),
          ),
        ),
      );
      await until(() => world.firstRun != null);
      world.answer.fire();
      await launching;
      await until(() => world.wait.pending);
      world.wait.fire();
      final chatId = int.parse(
        (world.firstRun!['labels'] as Map)['command.chat'] as String,
      );
      await until(() => world.agents.chat(chatId)?.endedAt != null);
      return chatId;
    }

    group('Given a Claude session brought in, its agent running,', () {
      late _World world;
      late String folder;
      late String session;
      late BringInResult first;

      setUpAll(() async {
        world = await start();
        folder = await world.homes.folder('running');
        session = newSession();
        await world.homes.claudeSession(session, cwd: folder);
        first = await world.agents.bringIn(
          LaunchRequest(kind: AgentKind.claude, cwd: folder, session: session),
        );
        await until(() => world.agents.agents.containsKey(first.agent.id));
      });

      group('when it is brought in again,', () {
        late BringInResult again;
        late int chats;
        late int runs;

        setUpAll(() async {
          final chatsBefore = world.agents.chats.length;
          final runsBefore = world.runs;
          again = await world.agents.bringIn(
            LaunchRequest(
              kind: AgentKind.claude,
              cwd: folder,
              session: session,
            ),
          );
          chats = world.agents.chats.length - chatsBefore;
          runs = world.runs - runsBefore;
        });

        test('then the first came in as brought in.', () {
          expect(first.outcome, BringInOutcome.broughtIn);
        });

        test('then it is already in, the same chat and agent.', () {
          expect(
            (again.outcome, again.agent.id, again.agent.chatId),
            (BringInOutcome.alreadyIn, first.agent.id, first.agent.chatId),
          );
        });

        test('then nothing else is done: no chat, no launch.', () {
          expect((chats, runs), (0, 0));
        });
      });
    });

    group('Given a Claude session whose launch hc took and never answered, '
        'its chat ended waiting for its terminal, '
        'no process running it,', () {
      late _World world;
      late String folder;
      late String session;
      late int chatId;

      setUpAll(() async {
        world = await start();
        folder = await world.homes.folder('stuck');
        session = newSession();
        await world.homes.claudeSession(session, cwd: folder);
        chatId = await stuck(world, session, folder);
      });

      group('when it is brought in again,', () {
        late BringInResult again;
        late Map<String, Object?> replay;
        late int chats;
        late Chat? row;

        setUpAll(() async {
          final chatsBefore = world.agents.chats.length;
          again = await world.agents.bringIn(
            LaunchRequest(
              kind: AgentKind.claude,
              cwd: folder,
              session: session,
            ),
          );
          replay = world.core.calls
              .lastWhere((call) => call.$1 == 'terminal.run')
              .$2;
          chats = world.agents.chats.length - chatsBefore;
          row = await Chat.db.findById(sessionBuilder.build(), chatId);
        });

        test('then it is replayed, in the same chat.', () {
          expect(
            (again.outcome, again.agent.chatId, chats),
            (BringInOutcome.replayed, chatId, 0),
          );
        });

        test('then hc ran it again with the same labels, argv and folder.', () {
          final first = world.firstRun!;

          expect(replay['labels'], first['labels']);
          expect(replay['argv'], first['argv']);
          expect(replay['cwd'], first['cwd']);
        });

        test(
          'then the chat has the new agent, live again, the hold settled.',
          () {
            expect(
              (row?.hcAddress, row?.endedAt, row?.launchUnanswered),
              (again.agent.id, null, false),
            );
          },
        );

        group('and hc runs the first launch after all,', () {
          late String late;
          late List<String> stopped;
          late List<String> lines;
          late Chat? kept;
          late List<int> running;

          setUpAll(() async {
            lines = [];
            final told = world.agents.liveLines.listen((line) {
              if (line.chatId == chatId) lines.add(line.line.text ?? '');
            });
            addTearDown(told.cancel);
            final record = world.normal('terminal.run', world.firstRun!)!;
            late = (record as Map)['address'] as String;
            await until(
              () => world.core.calls.any(
                (call) =>
                    call.$1 == 'terminal.rm' && call.$2['terminal'] == late,
              ),
            );
            stopped = [
              for (final (method, params) in world.core.calls)
                if (params['terminal'] == late &&
                    (method == 'terminal.kill' || method == 'terminal.rm'))
                  method,
            ];
            kept = world.agents.chat(chatId);
            running = [
              for (final agent in world.agents.agents.values)
                if (agent.live) agent.chatId,
            ];
          });

          test('then the late one is stopped and removed.', () {
            expect(stopped, ['terminal.kill', 'terminal.rm']);
          });

          test('then the chat keeps its agent, and isn\'t ended.', () {
            expect(
              (kept?.hcAddress, kept?.endedAt),
              (again.agent.id, null),
            );
            expect(running, [chatId]);
          });

          test('then the chat is told.', () {
            expect(lines, [
              'A second agent started on this session and was stopped: '
                  'this chat keeps its own',
            ]);
          });
        });
      });
    });

    group('Given a Claude session whose launch hc took and never answered, '
        'its chat still waiting for its terminal,', () {
      late _World world;
      late String folder;
      late String session;
      late int chatId;

      setUpAll(() async {
        world = await start();
        folder = await world.homes.folder('waiting');
        session = newSession();
        await world.homes.claudeSession(session, cwd: folder);
        world.loseFirstRun = true;
        final launching = world.wait.run(
          () => world.answer.run(
            () => _outcome(
              world.agents.bringIn(
                LaunchRequest(
                  kind: AgentKind.claude,
                  cwd: folder,
                  session: session,
                ),
              ),
            ),
          ),
        );
        await until(() => world.firstRun != null);
        world.answer.fire();
        await launching;
        await until(() => world.wait.pending);
        chatId = int.parse(
          (world.firstRun!['labels'] as Map)['command.chat'] as String,
        );
      });

      group('when it is brought in again, '
          'the wait running out while hc runs it, '
          'the chat\'s end slow to write,', () {
        late BringInResult again;
        late Chat? row;
        late Chat? shown;
        late int writesBeforeEnd;

        setUpAll(() async {
          final ended = <Chat>[];
          final changes = world.agents.chatChanges.listen((chat) {
            if (chat.id == chatId && chat.endedAt != null) ended.add(chat);
          });
          addTearDown(changes.cancel);
          final answering = Completer<void>();
          world.core.onCall = (method, params) => method == 'terminal.run'
              ? answering.future.then((_) => world.normal(method, params))
              : world.normal(method, params);
          final bringing = world.agents.bringIn(
            LaunchRequest(
              kind: AgentKind.claude,
              cwd: folder,
              session: session,
            ),
          );
          await until(() => world.runs == 2);
          final writing = Completer<void>();
          world.holdNextCall = writing;
          world.wait.fire();
          await until(() => world.heldCall);
          final calls = world.databaseCalls;
          answering.complete();
          await until(
            () => world.agents.gateway.terminals.values.any(
              (terminal) => terminal.labels['command.chat'] == '$chatId',
            ),
          );
          final terminal = world.agents.gateway.terminals.values.firstWhere(
            (terminal) => terminal.labels['command.chat'] == '$chatId',
          );
          // Its run answer precedes this round trip. Let its continuations
          // reach the held end, without depending on a wall-clock delay.
          await world.agents.gateway.get(terminal.address);
          await pumpEventQueue();
          writesBeforeEnd = world.databaseCalls - calls;
          writing.complete();
          again = await bringing;
          await until(() => ended.isNotEmpty);
          await pumpEventQueue();
          row = await Chat.db.findById(sessionBuilder.build(), chatId);
          shown = world.agents.chat(chatId);
        });

        test('then it is replayed, in the same chat.', () {
          expect(
            (again.outcome, again.agent.chatId),
            (BringInOutcome.replayed, chatId),
          );
        });

        test('then no revival write starts ahead of the held end.', () {
          expect(writesBeforeEnd, 0);
        });

        test('then its row has the new agent, live.', () {
          expect((row?.hcAddress, row?.endedAt), (again.agent.id, null));
        });

        test('then the server shows it with the new agent, live.', () {
          expect((shown?.hcAddress, shown?.endedAt), (again.agent.id, null));
        });
      });
    });

    group('Given a stuck Claude session whose first launch hc then reports, '
        'running,', () {
      late _World world;
      late String folder;
      late String session;
      late int chatId;
      late String reported;

      setUpAll(() async {
        world = await start();
        folder = await world.homes.folder('stuck-then-reported');
        session = newSession();
        await world.homes.claudeSession(session, cwd: folder);
        chatId = await stuck(world, session, folder);
        reported =
            (world.normal('terminal.run', world.firstRun!)! as Map)['address']
                as String;
        await until(() => world.agents.chat(chatId)?.hcAddress == reported);
      });

      test(
        'when it is brought in again, '
        'then it is already in, with that terminal, and nothing is launched.',
        () async {
          final runsBefore = world.runs;

          final again = await world.agents.bringIn(
            LaunchRequest(
              kind: AgentKind.claude,
              cwd: folder,
              session: session,
            ),
          );

          expect(
            (again.outcome, again.agent.id, world.runs - runsBefore),
            (BringInOutcome.alreadyIn, reported, 0),
          );
        },
      );
    });

    group('Given a stuck Claude session that a live process\'s record names, '
        'hc showing nothing of it,', () {
      late _World world;
      late String folder;
      late String session;
      late OutsideProcess outside;

      setUpAll(() async {
        world = await start();
        folder = await world.homes.folder('stuck-running');
        session = newSession();
        await world.homes.claudeSession(session, cwd: folder);
        await stuck(world, session, folder);
        outside = await OutsideProcess.start();
        await world.homes.record(
          outside.pid,
          sessionId: session,
          procStart: outside.procStart,
        );
      });

      group('when it is brought in again with stop,', () {
        late Object again;
        late int runs;

        setUpAll(() async {
          final runsBefore = world.runs;
          again = await _outcome(
            world.agents.bringIn(
              LaunchRequest(
                kind: AgentKind.claude,
                cwd: folder,
                session: session,
                stop: true,
              ),
            ),
          );
          runs = world.runs - runsBefore;
        });

        test('then it is refused as held, and nothing is launched.', () {
          expect(
            again,
            isA<AgentException>().having(
              (error) => error.kind,
              'kind',
              AgentErrorKind.invalid,
            ),
          );
          expect(runs, 0);
        });

        test('then the process is never signalled.', () {
          expect(outside.running, isTrue);
        });
      });
    });

    group('Given a stuck Claude session whose label a terminal of the app '
        'carries, that terminal ended,', () {
      late _World world;
      late String folder;
      late String session;

      setUpAll(() async {
        world = await start();
        folder = await world.homes.folder('stuck-labelled');
        session = newSession();
        await world.homes.claudeSession(session, cwd: folder);
        await stuck(world, session, folder);
        final other = await world.agents.launch(
          LaunchRequest(kind: AgentKind.claude, cwd: folder),
        );
        world.terminals.label(other.id, {
          'command.s.$session':
              '{"path":"/scratch/$session.jsonl","source":"resume","at":1}',
        });
        await world.agents.gateway.kill(other.id);
        await until(
          () =>
              world.agents.gateway.terminals[other.id]?.live == false &&
              world.agents.gateway.terminals[other.id]!.labels.containsKey(
                'command.s.$session',
              ),
        );
      });

      test(
        'when it is brought in again, '
        'then it is refused as held, and nothing is launched.',
        () async {
          final runsBefore = world.runs;

          final again = await _outcome(
            world.agents.bringIn(
              LaunchRequest(
                kind: AgentKind.claude,
                cwd: folder,
                session: session,
              ),
            ),
          );

          expect(
            again,
            isA<AgentException>().having(
              (error) => error.kind,
              'kind',
              AgentErrorKind.invalid,
            ),
          );
          expect(world.runs - runsBefore, 0);
        },
      );
    });
  }, rollbackDatabase: RollbackDatabase.disabled);
}

/// A server's agents on a fake core, with scratch homes.
final class _World {
  _World(this.homes, this.core, this.terminals, this.normal);

  final OutsideHomes homes;
  final FakeHcCore core;
  final FakeTerminals terminals;

  /// The fake core's own answer to a call, as hc would give it.
  final Object? Function(String method, Map<String, Object?> params) normal;
  late final AgentService agents;

  /// The launch's wait for hc's answer, and then for its terminal.
  final answer = TimerGate(const Duration(hours: 1));
  final wait = TimerGate(const Duration(hours: 2));

  /// Whether hc takes the next `terminal.run` without answering it, and
  /// what that run asked.
  var loseFirstRun = false;
  Map<String, Object?>? firstRun;

  /// How many times hc was asked to run a terminal.
  int get runs => core.calls.where((call) => call.$1 == 'terminal.run').length;

  /// What holds the server's next database call until it completes, and
  /// whether one was held.
  Completer<void>? holdNextCall;
  var heldCall = false;

  /// How many database calls the server made.
  var databaseCalls = 0;
}

/// What [action] came to: its value, or the error it threw.
Future<Object> _outcome(Future<Object> action) async {
  try {
    return await action;
  } on Object catch (error) {
    return error;
  }
}
