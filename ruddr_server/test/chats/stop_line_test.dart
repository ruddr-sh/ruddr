import 'package:ruddr_server/src/agents/agent_machine.dart' as m;
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:serverpod/serverpod.dart' show Constant;
import 'package:test/test.dart';

import '../agents/support/fake_terminals.dart';
import '../hc/support/fake_core.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../transcripts/support/fixtures.dart' show appendLines;
import 'support/chat_world.dart';
import 'support/compaction_world.dart'
    show claudePrompt, claudeReply, claudeTurnEnd;
import 'support/fake_clock.dart';
import 'support/handover_fixtures.dart';
import 'support/pause_world.dart';
import 'support/pick_fixtures.dart';
import 'support/relaunch_fixtures.dart';
import 'support/resume_world.dart';

/// What a stop's line says: why its agent stopped, which agent it was, from
/// when, and until when.
typedef _Line = ({
  AgentStop? why,
  AgentKind? agent,
  DateTime from,
  DateTime? until,
});

/// Where an agent stopped, its chat says so on every device, and after a
/// restart (S747; chat.md): the server keeps each stop, from when it began
/// until its agent went on, and its line stands there in its chat's pages, as
/// a device that watched it was told it. One that still stands is its row's
/// alone, and one over within 2 s leaves nothing.
void main() {
  /// A clock that runs from now, to the second, as hc dates its words by its
  /// own.
  FakeClock fromNow() => FakeClock(
    DateTime.fromMillisecondsSinceEpoch(
      DateTime.now().millisecondsSinceEpoch ~/ 1000 * 1000,
      isUtc: true,
    ),
  );

  /// Moves [clock] on by [minutes] and [seconds]; returns what it says then.
  DateTime later(FakeClock clock, {int minutes = 0, int seconds = 0}) {
    clock.moveTo(clock.now().add(Duration(minutes: minutes, seconds: seconds)));
    return clock.now();
  }

  withServerpod(
    'A stop\'s line',
    rollbackDatabase: RollbackDatabase.disabled,
    (builder, _) {
      /// The chats' services on [clock], as `run` wires them, on [core] and
      /// its [terminals] as another server left them when given; a start that
      /// tells nothing is called after [startLimit].
      Future<ChatWorld> serverOn(
        FakeClock clock, {
        FakeHcCore? core,
        FakeTerminals? terminals,
        Duration startLimit = m.AgentMachine.noStatusAfter,
      }) async {
        late final ChatWorld world;
        return world = await ChatWorld.start(
          builder,
          core: core,
          terminals: terminals,
          now: clock.now,
          startLimit: startLimit,
          recordedLines: (chatId) => world.agents.stopLinesOf(chatId),
        );
      }

      /// hc says [agent] is in [state], and its record took it; returns when
      /// hc dates it from (mechanics only).
      Future<DateTime> says(
        ChatWorld world,
        AgentView agent,
        String state, {
        String? kind,
      }) async {
        world.terminals.status(agent.id, state, kind: kind);
        await until(
          () =>
              world.agents
                  .recordOf(agent.chatId)
                  ?.terminalAt(agent.id)
                  ?.status
                  .name ==
              state,
          what: 'its record in $state',
        );
        return DateTime.fromMillisecondsSinceEpoch(
          world.agents.gateway.terminals[agent.id]!.statusMs!,
          isUtc: true,
        );
      }

      /// Waits until chat [chatId]'s row says [stop], or none (mechanics
      /// only).
      Future<void> reads(ChatWorld world, int chatId, AgentStop? stop) => until(
        () => world.list.rowOf(chatId)?.stopped == stop,
        what: 'its row reading $stop',
      );

      /// A Claude chat on [session] whose turn, "Run the suite.", began 2
      /// minutes before [world]'s [clock] and ended a minute before it
      /// (mechanics only).
      Future<AgentView> ranItsTurn(
        ChatWorld world,
        FakeClock clock,
        String session,
      ) async {
        final asked = clock.now().subtract(const Duration(minutes: 2));
        final ended = clock.now().subtract(const Duration(minutes: 1));
        final agent = await world.launch();
        await world.recordFor(agent, [
          claudePrompt('$session-asked', 'Run the suite.', asked),
          claudeReply(
            '$session-said',
            'Running it.',
            ended,
            tokens: 2000,
          ),
          claudeTurnEnd('$session-ended', ended),
        ], session: session);
        return agent;
      }

      /// The stops' lines among [items].
      List<_Line> linesIn(Iterable<ChatItem> items) => [
        for (final item in items)
          if (item case ChatItem(
            kind: ChatItemKind.stopped,
            :final stop,
            :final at,
            :final wentAt,
          ))
            (why: stop?.kind, agent: stop?.agentKind, from: at, until: wentAt),
      ];

      /// What a device that watches chat [chatId] is told from now on, as it
      /// comes, until the test's or group's end.
      List<ChatItem> watched(ChatWorld world, int chatId) {
        final told = <ChatItem>[];
        final watching = world.agents.liveLines
            .where((live) => live.chatId == chatId)
            .listen((live) => told.add(live.line));
        addTearDown(watching.cancel);
        return told;
      }

      /// The stops' lines a device that opens chat [chatId] now reads.
      Future<List<_Line>> opened(ChatWorld world, int chatId) async =>
          linesIn((await world.streams.page(chatId)).items);

      group(
        'Given a Claude chat stopped on an error, and a device that watches it,',
        () {
          late FakeClock clock;
          late ChatWorld world;
          late AgentView agent;
          late DateTime stoppedAt;
          final told = <ChatItem>[];

          setUpAll(() async {
            clock = fromNow();
            world = await serverOn(clock);
            agent = await ranItsTurn(world, clock, 's747-error');
            var hears = false;
            final watching = world.streams.watch(agent.chatId).listen((event) {
              hears = true;
              told.addAll(event.items ?? const []);
            });
            addTearDown(watching.cancel);
            await until(() => hears, what: 'the device\'s first event');
            stoppedAt = await says(world, agent, 'error');
            await reads(world, agent.chatId, AgentStop.error);
          });

          group('when another device opens it as it stands,', () {
            late List<_Line> page;
            late ChatListRow row;

            setUpAll(() async {
              page = await opened(world, agent.chatId);
              row = world.list.rowOf(agent.chatId)!;
            });

            test('then its row says since when.', () {
              expect(
                (row.stopped, row.stoppedAt),
                (AgentStop.error, stoppedAt),
              );
            });

            test('then its page has no line of it yet.', () {
              expect(page, isEmpty);
            });
          });

          group('when it goes on 5 minutes later, on your "Go on.",', () {
            late DateTime wentAt;
            late List<ChatItem> page;
            late ChatListRow row;

            setUpAll(() async {
              wentAt = later(clock, minutes: 5);
              final labels =
                  world.terminals.records[agent.id]!['labels']! as Map;
              await appendLines(labels['ruddr.transcript']! as String, [
                claudePrompt('s747-error-on', 'Go on.', wentAt),
              ]);
              await says(world, agent, 'working');
              await reads(world, agent.chatId, null);
              await until(
                () => told.any((item) => item.text == 'Go on.'),
                what: 'the device told your message',
              );
              page = (await world.streams.page(agent.chatId)).items;
              row = world.list.rowOf(agent.chatId)!;
            });

            test(
              'then the device that watched is told one line, Claude\'s error, from when it stopped until it went on.',
              () {
                expect(linesIn(told), [
                  (
                    why: AgentStop.error,
                    agent: AgentKind.claude,
                    from: stoppedAt,
                    until: wentAt,
                  ),
                ]);
              },
            );

            test('then a device that opens it then reads that same line.', () {
              expect(linesIn(page), linesIn(told));
            });

            test(
              'then the line stands under the agent\'s last words and above your message.',
              () {
                expect(
                  [for (final item in page) (item.kind, item.text)],
                  [
                    (ChatItemKind.userText, 'Run the suite.'),
                    (ChatItemKind.assistantText, 'Running it.'),
                    (ChatItemKind.stopped, null),
                    (ChatItemKind.userText, 'Go on.'),
                  ],
                );
              },
            );

            test(
              'then both devices know the line by when its row said it stopped, as a window knows its card.',
              () {
                List<String> idsIn(List<ChatItem> items) => [
                  for (final item in items)
                    if (item.kind == ChatItemKind.stopped) item.id,
                ];

                final card = 'stop:${stoppedAt.millisecondsSinceEpoch}';
                expect(idsIn(told), [card]);
                expect(idsIn(page), [card]);
              },
            );

            test('then its row says no stop.', () {
              expect((row.stopped, row.stoppedAt), (null, null));
            });
          });
        },
      );

      group('Given a Claude chat,', () {
        late FakeClock clock;
        late ChatWorld world;
        late AgentView agent;
        late List<ChatItem> told;

        setUp(() async {
          clock = fromNow();
          world = await serverOn(clock);
          agent = await ranItsTurn(world, clock, 's747-reasons');
          told = watched(world, agent.chatId);
        });

        test(
          'when its program exits with code 1, and you resume it 5 minutes later, '
          'then a device that watched and one that opens it then both read that its program exited, for those 5 minutes.',
          () async {
            final exitedAt = clock.now();
            world.terminals.exit(agent.id, exitCode: 1);
            await reads(world, agent.chatId, AgentStop.exited);
            final resumedAt = later(clock, minutes: 5);
            await world.agents.resume(agent.chatId);
            await reads(world, agent.chatId, null);

            final line = (
              why: AgentStop.exited,
              agent: AgentKind.claude,
              from: exitedAt,
              until: resumedAt,
            );
            expect(
              [linesIn(told), await opened(world, agent.chatId)],
              [
                [line],
                [line],
              ],
            );
          },
        );

        test(
          'when you end it by its own /exit, its program exiting with code 0, '
          'then a device that watched and one that opens it then both read at once that its program exited.',
          () async {
            final exitedAt = clock.now();
            world.terminals.exit(agent.id, exitCode: 0);
            await reads(world, agent.chatId, AgentStop.exited);

            final line = (
              why: AgentStop.exited,
              agent: AgentKind.claude,
              from: exitedAt,
              until: exitedAt,
            );
            expect(
              [linesIn(told), await opened(world, agent.chatId)],
              [
                [line],
                [line],
              ],
            );
          },
        );

        test(
          'when you end it by its own /exit, its program exiting with code 0, '
          'then its row has the moment its line has, for its card to give way to it.',
          () async {
            final exitedAt = clock.now();
            world.terminals.exit(agent.id, exitCode: 0);
            await reads(world, agent.chatId, AgentStop.exited);

            expect(world.list.rowOf(agent.chatId)?.stoppedAt, exitedAt);
          },
        );

        test(
          'when you end it by its own /exit, hc lets its terminal go, and you resume it 5 minutes later, '
          'then its chat has that one line still.',
          () async {
            final exitedAt = clock.now();
            world.terminals.exit(agent.id, exitCode: 0);
            await reads(world, agent.chatId, AgentStop.exited);
            world.terminals.remove(agent.id);
            await reads(world, agent.chatId, null);
            later(clock, minutes: 5);
            await world.agents.resume(agent.chatId);
            await world.cameBack(agent.chatId);

            final line = (
              why: AgentStop.exited,
              agent: AgentKind.claude,
              from: exitedAt,
              until: exitedAt,
            );
            expect(
              [linesIn(told), await opened(world, agent.chatId)],
              [
                [line],
                [line],
              ],
            );
          },
        );

        test(
          'when it stops on an error, and you end it 5 minutes later by its own /exit, '
          'then its page says so in one line, that its program exited, from the error until that end.',
          () async {
            final stoppedAt = await says(world, agent, 'error');
            await reads(world, agent.chatId, AgentStop.error);
            final exitedAt = later(clock, minutes: 5);
            world.terminals.exit(agent.id, exitCode: 0);
            await reads(world, agent.chatId, AgentStop.exited);

            expect(await opened(world, agent.chatId), [
              (
                why: AgentStop.exited,
                agent: AgentKind.claude,
                from: stoppedAt,
                until: exitedAt,
              ),
            ]);
          },
        );

        test(
          'when it blocks on its own question, answered 5 minutes later, '
          'then a device that watched and one that opens it then both read that it blocked at its own dialog, until it was answered.',
          () async {
            final askedAt = await says(
              world,
              agent,
              'blocked',
              kind: 'question',
            );
            await reads(world, agent.chatId, AgentStop.ownDialog);
            final answeredAt = later(clock, minutes: 5);
            await says(world, agent, 'working');
            await reads(world, agent.chatId, null);

            final line = (
              why: AgentStop.ownDialog,
              agent: AgentKind.claude,
              from: askedAt,
              until: answeredAt,
            );
            expect(
              [linesIn(told), await opened(world, agent.chatId)],
              [
                [line],
                [line],
              ],
            );
          },
        );

        test(
          'when it stops on an error that\'s over a second later, '
          'then neither a device that watched nor one that opens it then reads a line of it.',
          () async {
            await says(world, agent, 'error');
            await reads(world, agent.chatId, AgentStop.error);
            later(clock, seconds: 1);
            await says(world, agent, 'working');
            await reads(world, agent.chatId, null);

            expect(
              [...linesIn(told), ...await opened(world, agent.chatId)],
              isEmpty,
            );
          },
        );

        test(
          'when it stops on an error, its program exits 3 minutes later without going on, and you resume it after 2 more, '
          'then its page says so in one line, that its program exited, from the error until you resumed it.',
          () async {
            final stoppedAt = await says(world, agent, 'error');
            await reads(world, agent.chatId, AgentStop.error);
            later(clock, minutes: 3);
            world.terminals.exit(agent.id, exitCode: 1);
            await reads(world, agent.chatId, AgentStop.exited);
            final resumedAt = later(clock, minutes: 2);
            await world.agents.resume(agent.chatId);
            await reads(world, agent.chatId, null);

            expect(await opened(world, agent.chatId), [
              (
                why: AgentStop.exited,
                agent: AgentKind.claude,
                from: stoppedAt,
                until: resumedAt,
              ),
            ]);
          },
        );

        test(
          'when it stops on an error for 5 minutes, goes on, and stops on its own question for 5 more, '
          'then its page has a line of each.',
          () async {
            await says(world, agent, 'error');
            await reads(world, agent.chatId, AgentStop.error);
            later(clock, minutes: 5);
            await says(world, agent, 'working');
            await reads(world, agent.chatId, null);
            await says(world, agent, 'blocked', kind: 'question');
            await reads(world, agent.chatId, AgentStop.ownDialog);
            later(clock, minutes: 5);
            await says(world, agent, 'working');
            await reads(world, agent.chatId, null);

            expect(
              [for (final line in await opened(world, agent.chatId)) line.why],
              unorderedEquals([AgentStop.error, AgentStop.ownDialog]),
            );
          },
        );

        test(
          'when Ruddr ends it, and you resume it 5 minutes later, '
          'then its page has no line: its program didn\'t exit by itself.',
          () async {
            await world.agents.stop(agent.id);
            await until(
              () => world.agents.rowOf(agent.chatId)?.endedAt != null,
              what: 'its end',
            );
            later(clock, minutes: 5);
            await world.agents.resume(agent.chatId);
            await world.cameBack(agent.chatId);

            expect(await opened(world, agent.chatId), isEmpty);
          },
        );
      });

      test(
        'Given a server that gives a start a second, '
        'when a Claude agent it starts tells nothing for that long, and comes in 5 minutes later, '
        'then a device that watched and one that opens its chat then both read that it had no status a second after its launch, until it came in.',
        () async {
          final clock = fromNow();
          final world = await serverOn(
            clock,
            startLimit: const Duration(seconds: 1),
          );
          final calledAt = clock.now();
          final agent = await world.launch();
          final told = watched(world, agent.chatId);
          await reads(world, agent.chatId, AgentStop.noStatus);
          final inAt = later(clock, minutes: 5);
          await says(world, agent, 'idle');
          await reads(world, agent.chatId, null);

          final page = (await world.streams.page(agent.chatId)).items;
          expect(
            [
              for (final item in [...told, ...page])
                (
                  item.stop?.kind,
                  item.stop?.startLimitSeconds,
                  item.at,
                  item.wentAt,
                ),
            ],
            [
              (AgentStop.noStatus, 1, calledAt, inAt),
              (AgentStop.noStatus, 1, calledAt, inAt),
            ],
          );
        },
      );

      group(
        'Given a Claude chat stopped on an error, and the server stopped as it stands,',
        () {
          late FakeClock clock;
          late ChatWorld before;
          late AgentView agent;
          late DateTime stoppedAt;

          setUp(() async {
            clock = fromNow();
            before = await serverOn(clock);
            agent = await ranItsTurn(before, clock, 's747-restart');
            stoppedAt = await says(before, agent, 'error');
            await reads(before, agent.chatId, AgentStop.error);
            await before.close();
          });

          test(
            'when it starts again 3 minutes later with the error still there, and the agent goes on after 2 more, '
            'then its page has one line, from when it stopped until it went on.',
            () async {
              later(clock, minutes: 3);
              final world = await serverOn(
                clock,
                core: before.core,
                terminals: before.terminals,
              );
              await reads(world, agent.chatId, AgentStop.error);
              final wentAt = later(clock, minutes: 2);
              await says(world, agent, 'working');
              await reads(world, agent.chatId, null);

              expect(await opened(world, agent.chatId), [
                (
                  why: AgentStop.error,
                  agent: AgentKind.claude,
                  from: stoppedAt,
                  until: wentAt,
                ),
              ]);
            },
          );

          test(
            'when the agent goes on while it\'s down, and it starts again 10 minutes later, '
            'then its page has the line, from when it stopped until the server started.',
            () async {
              before.terminals.status(agent.id, 'working');
              final startedAt = later(clock, minutes: 10);
              final world = await serverOn(
                clock,
                core: before.core,
                terminals: before.terminals,
              );
              await until(
                () =>
                    world.list.rowOf(agent.chatId)?.status?.state ==
                    AgentState.working,
                what: 'its row working',
              );
              await reads(world, agent.chatId, null);

              expect(await opened(world, agent.chatId), [
                (
                  why: AgentStop.error,
                  agent: AgentKind.claude,
                  from: stoppedAt,
                  until: startedAt,
                ),
              ]);
            },
          );
        },
      );

      group(
        'Given a Claude chat whose program exited, on a server that kept no record of its stop, as one from before S747,',
        () {
          late FakeClock clock;
          late ChatWorld before;
          late AgentView agent;
          late DateTime exitedAt;

          setUp(() async {
            clock = fromNow();
            before = await serverOn(clock);
            agent = await ranItsTurn(before, clock, 's747-unkept');
            exitedAt = clock.now();
            before.terminals.exit(agent.id, exitCode: 1);
            await reads(before, agent.chatId, AgentStop.exited);
            await before.close();
            await ChatStop.db.deleteWhere(
              builder.build(),
              where: (_) => Constant.bool(true),
            );
          });

          test(
            'when the server starts again 3 minutes later, '
            'then its row says since when, as its line will.',
            () async {
              later(clock, minutes: 3);
              final world = await serverOn(
                clock,
                core: before.core,
                terminals: before.terminals,
              );
              await reads(world, agent.chatId, AgentStop.exited);

              expect(world.list.rowOf(agent.chatId)?.stoppedAt, exitedAt);
            },
          );

          test(
            'when the server starts again 3 minutes later, and you resume the agent after 2 more, '
            'then its page has the line, from its program\'s exit until you resumed it.',
            () async {
              later(clock, minutes: 3);
              final world = await serverOn(
                clock,
                core: before.core,
                terminals: before.terminals,
              );
              await reads(world, agent.chatId, AgentStop.exited);
              final resumedAt = later(clock, minutes: 2);
              await world.agents.resume(agent.chatId);
              await reads(world, agent.chatId, null);

              expect(await opened(world, agent.chatId), [
                (
                  why: AgentStop.exited,
                  agent: AgentKind.claude,
                  from: exitedAt,
                  until: resumedAt,
                ),
              ]);
            },
          );
        },
      );

      test(
        'Given a Claude chat that stopped on an error for 5 minutes, then went on, '
        'when the server restarts after it, '
        'then its page has the line still.',
        () async {
          final clock = fromNow();
          final before = await serverOn(clock);
          final agent = await ranItsTurn(before, clock, 's747-after');
          final stoppedAt = await says(before, agent, 'error');
          await reads(before, agent.chatId, AgentStop.error);
          final wentAt = later(clock, minutes: 5);
          await says(before, agent, 'working');
          await reads(before, agent.chatId, null);

          await before.close();
          final world = await serverOn(
            clock,
            core: before.core,
            terminals: before.terminals,
          );

          expect(await opened(world, agent.chatId), [
            (
              why: AgentStop.error,
              agent: AgentKind.claude,
              from: stoppedAt,
              until: wentAt,
            ),
          ]);
        },
      );

      group(
        'Given a Claude chat you ended by its own /exit, its program exiting with code 0,',
        () {
          late FakeClock clock;
          late ChatWorld world;
          late AgentView agent;
          late _Line line;

          setUp(() async {
            clock = fromNow();
            world = await serverOn(clock);
            agent = await ranItsTurn(world, clock, 's747-clean');
            final exitedAt = clock.now();
            world.terminals.exit(agent.id, exitCode: 0);
            await reads(world, agent.chatId, AgentStop.exited);
            line = (
              why: AgentStop.exited,
              agent: AgentKind.claude,
              from: exitedAt,
              until: exitedAt,
            );
          });

          test(
            'when you archive it 5 minutes later, '
            'then its page has that one line still.',
            () async {
              later(clock, minutes: 5);
              await world.agents.ask(agent.chatId, const m.Archive());

              expect(world.agents.rowOf(agent.chatId)?.archivedAt, isNotNull);
              expect(await opened(world, agent.chatId), [line]);
            },
          );

          test(
            'when the server restarts, and you resume it 5 minutes later, '
            'then its page has that one line still.',
            () async {
              await world.close();
              final after = await serverOn(
                clock,
                core: world.core,
                terminals: world.terminals,
              );
              await reads(after, agent.chatId, AgentStop.exited);
              later(clock, minutes: 5);
              await after.agents.resume(agent.chatId);
              await after.cameBack(agent.chatId);
              await reads(after, agent.chatId, null);

              expect(await opened(after, agent.chatId), [line]);
            },
          );
        },
      );

      test(
        'Given a Claude chat stopped on an error, with Codex picked to take it over, '
        'when your message moves it to Codex 5 minutes later, '
        'then its page\'s line of that stop names Claude.',
        () async {
          final clock = fromNow();
          final world = await PauseWorld.start(
            builder,
            now: clock.now,
            models: await listing(handoverModels),
          );
          final claude = await claudeIn(
            world,
            session: 's747-moved',
            state: 'idle',
          );
          world.terminals.status(claude.id, 'error');
          await until(
            () => world.list.rowOf(claude.chatId)?.stopped == AgentStop.error,
            what: 'its stop',
          );
          later(clock, minutes: 5);

          await moveTo(
            world,
            claude.chatId,
            left: claude,
            kind: AgentKind.codex,
            message: 'Go on with Codex.',
            session: 's747-codex',
            path: await newTranscript('s747-codex'),
          );

          final page = (await world.streams.page(claude.chatId)).items;
          expect(
            [for (final line in linesIn(page)) (line.why, line.agent)],
            [(AgentStop.error, AgentKind.claude)],
          );
        },
      );

      group(
        'Given a Claude agent whose turn a lost connection stopped at 17:00, its first try failing at 17:01, and which Ruddr gave up on after 3 minutes,',
        () {
          DateTime at(int hour, int minute) =>
              DateTime.utc(2026, 11, 20, hour, minute);
          late ResumeWorld world;
          late ({String agentId, int chatId, String path}) agent;

          setUp(() async {
            world = await ResumeWorld.start(
              builder,
              clock: FakeClock(at(17, 0)),
              giveUpAfter: const Duration(minutes: 3),
            );
            agent = await world.idleAgent('s747-gave-up');
            await world.writes(agent.path, [
              claudeApiError(
                's747-lost',
                'API Error: Connection refused',
                at(17, 0),
                error: 'server_error',
                apiError: 'connection_failed',
              ),
            ]);
            await world.status(agent.agentId, 'error');
            await until(
              () => world.interruptionOf(agent.chatId) != null,
              what: 'its interruption',
            );
            world.clock.moveTo(at(17, 1));
            await until(
              () => world.typedInto(agent.agentId).isNotEmpty,
              what: 'its first try',
            );
            await world.writes(agent.path, [
              claudeApiError(
                's747-lost-again',
                'API Error: Connection refused',
                at(17, 1),
                error: 'server_error',
                apiError: 'connection_failed',
              ),
            ]);
            await until(
              () => world.interruptionOf(agent.chatId)?.lastAt == at(17, 1),
              what: 'its try\'s failure',
            );
            world.clock.moveTo(at(17, 10));
            await until(
              () =>
                  world.interruptionOf(agent.chatId)?.waitsForYouSince != null,
              what: 'its wait for you',
            );
          });

          test(
            'when you resume it, '
            'then its page has its run\'s line alone, given up, and no stop\'s.',
            () async {
              world.clock.moveTo(at(17, 20));
              await world.resume.resumeNow(agent.chatId);
              await until(
                () =>
                    world.interruptionOf(agent.chatId)?.waitsForYouSince ==
                    null,
                what: 'its wait for you over',
              );
              final page = (await world.chats.streams.page(agent.chatId)).items;

              expect(
                (
                  stops: linesIn(page).length,
                  run: page
                      .firstWhere((item) => item.lostConnection != null)
                      .lostConnection
                      ?.endedFor,
                ),
                (stops: 0, run: LostConnectionEnd.gaveUp),
              );
            },
          );
        },
      );
    },
  );
}
