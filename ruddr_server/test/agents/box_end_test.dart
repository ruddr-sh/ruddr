import 'dart:async';

import 'package:ruddr_server/src/agents/agent_machine.dart' as m;
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../chats/support/compaction_world.dart' show codexPrompt;
import '../chats/support/held_stops.dart' show HeldWrites;
import '../chats/support/pause_chats.dart' show holdNoChat;
import '../chats/support/pause_world.dart';
import '../chats/support/relaunch_fixtures.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../transcripts/support/fixtures.dart' show appendLines;
import 'support/agent_chat.dart';
import 'support/held_messages.dart' show heldOnDisk, untilHeld;
import 'support/pull_world.dart' show claudeScreen;
import 'support/timer_gate.dart';

/// What waits in an agent's box goes with its agent (S798): a message whose
/// agent ends as it waits for a permission's answer is told at once as what
/// couldn't go in, or goes to the agent that starts in its place. So does one
/// typed into it that no line shows it took (S853). No wait of a minute ends in
/// these tests, so what waits one out fails them.
void main() {
  late TimerGate minute;

  /// An id no session of this file had yet: the tests share its database.
  var sessions = 0;
  String newSession() =>
      's798-${DateTime.now().microsecondsSinceEpoch}-${++sessions}';

  /// Has [agent] ask for a permission as the words [asWords] come into its
  /// box, its screen holding them there (mechanics only).
  void asksPermission(
    PauseWorld world,
    AgentView agent, {
    required String asWords,
  }) {
    world.terminals.onPaste = (terminal, words) {
      if (terminal != agent.id || words != asWords) return;
      world.terminals
        ..screens[terminal] = '> $words'
        ..status(terminal, 'blocked', kind: 'permission', turn: 5);
    };
  }

  /// Sends chat [chatId] each of [messages], in order, a minute's wait of
  /// theirs held (mechanics only).
  Future<void> sends(
    PauseWorld world,
    int chatId,
    List<String> messages,
  ) async {
    for (final words in messages) {
      await minute.run(() => world.agents.sendToChat(chatId, words));
    }
  }

  /// Waits until the server keeps that [agent]'s terminal was lost. What waits
  /// for that agent brings it back here, or your next message: these worlds run
  /// no auto resume, which brings back one lost in its turn
  /// (holder_lost_goes_on_test).
  Future<void> loses(PauseWorld world, AgentView agent) => until(
    () =>
        world.agents.recordOf(agent.chatId)!.liveTerminal?.address != agent.id,
    what: 'its terminal kept as lost',
  );

  /// What chat [chatId] shows waiting or Not sent, in order: each one's
  /// words, and why it's Not sent, none while it waits.
  List<(String, String?)> shownIn(PauseWorld world, int chatId) => [
    for (final item in world.agents.heldOf(chatId)) (item.text!, item.notSent),
  ];

  /// What chat [chatId] shows once nothing of it waits.
  Future<List<(String, String?)>> settledIn(
    PauseWorld world,
    int chatId,
  ) async {
    await until(
      () => shownIn(world, chatId).every((shown) => shown.$2 != null),
      what: 'nothing waiting for its agent',
    );
    return shownIn(world, chatId);
  }

  /// The messages hc typed and entered in [terminal], at rest, once both went
  /// in, in order.
  Future<List<String>> bothIn(PauseWorld world, String terminal) async {
    await until(
      () => world.typedInto(terminal).length >= 2,
      what: 'both messages in $terminal',
    );
    return world.typedInto(terminal);
  }

  setUp(() => minute = TimerGate(const Duration(minutes: 1)));

  withServerpod(
    'What waits in an agent\'s box as it ends',
    rollbackDatabase: RollbackDatabase.disabled,
    (builder, _) {
      // No chat an earlier scenario's Pause all held holds this one's.
      setUp(() => holdNoChat(builder));

      group(
        'Given a Claude chat at work whose agent asks for a permission as your "Fix the parser." comes into its box, and your "And its tests." behind it,',
        () {
          late PauseWorld world;
          late AgentView agent;

          setUp(() async {
            world = await PauseWorld.start(builder);
            agent = await claudeIn(world, session: newSession(), state: 'idle');
            await world.status(agent.id, 'working');
            asksPermission(world, agent, asWords: 'Fix the parser.');
            await sends(world, agent.chatId, [
              'Fix the parser.',
              'And its tests.',
            ]);
          });

          test(
            'when its agent ends by itself, '
            'then both are Not sent, as its agent ended.',
            () async {
              world.terminals.exit(agent.id, exitCode: 0);
              final shown = await settledIn(world, agent.chatId);

              expect(shown, [
                ('Fix the parser.', 'its agent ended'),
                ('And its tests.', 'its agent ended'),
              ]);
            },
          );

          test(
            'when its agent crashes, '
            'then both are Not sent, as its agent ended.',
            () async {
              world.terminals.exit(agent.id, exitCode: 1);
              final shown = await settledIn(world, agent.chatId);

              expect(shown, [
                ('Fix the parser.', 'its agent ended'),
                ('And its tests.', 'its agent ended'),
              ]);
            },
          );

          test(
            'when its coordinator stops its agent, '
            'then both are Not sent, as its agent was stopped.',
            () async {
              await world.agents.stop(agent.id);
              final shown = await settledIn(world, agent.chatId);

              expect(shown, [
                ('Fix the parser.', 'its agent was stopped'),
                ('And its tests.', 'its agent was stopped'),
              ]);
            },
          );

          test(
            'when you start its agent afresh, '
            'then both go into the fresh one, in order.',
            () async {
              final fresh = await world.agents.startFresh(agent.chatId);
              await world.status(fresh.id, 'idle');
              final typed = await bothIn(world, fresh.id);

              expect(typed, [
                'Fix the parser.',
                'And its tests.',
              ]);
            },
          );

          test(
            'when its terminal\'s holder dies, and its agent comes back by itself, '
            'then both go into the one that came back, in order.',
            () async {
              world.terminals.finish(agent.id, reason: 'holder_lost');
              final back = await world.readyResumed(agent);
              final typed = await bothIn(world, back.id);

              expect(typed, [
                'Fix the parser.',
                'And its tests.',
              ]);
            },
          );

          test(
            'when the server stops, its terminal\'s holder dies, and the server starts, '
            'then both go into the agent that comes back, in order.',
            () async {
              await world.close();
              world.terminals.finishedAway(agent.id, reason: 'holder_lost');
              final after = await PauseWorld.start(
                builder,
                core: world.core,
                terminals: world.terminals,
                settleAfter: Duration.zero,
              );
              final back = await after.readyResumed(agent);
              final typed = await bothIn(after, back.id);

              expect(typed, [
                'Fix the parser.',
                'And its tests.',
              ]);
            },
          );
        },
      );

      group(
        'Given a Codex chat at work whose agent asks for a permission as your "Fix the parser." comes into its box, and your "And its tests." behind it,',
        () {
          late PauseWorld world;
          late AgentView agent;

          setUp(() async {
            world = await PauseWorld.start(builder);
            agent = await codexIn(world, session: newSession(), state: 'idle');
            await world.status(agent.id, 'working');
            asksPermission(world, agent, asWords: 'Fix the parser.');
            await sends(world, agent.chatId, [
              'Fix the parser.',
              'And its tests.',
            ]);
          });

          test(
            'when its agent ends by itself, '
            'then both are Not sent, as its agent ended.',
            () async {
              world.terminals.exit(agent.id, exitCode: 0);
              final shown = await settledIn(world, agent.chatId);

              expect(shown, [
                ('Fix the parser.', 'its agent ended'),
                ('And its tests.', 'its agent ended'),
              ]);
            },
          );

          test(
            'when its agent crashes, '
            'then both are Not sent, as its agent ended.',
            () async {
              world.terminals.exit(agent.id, exitCode: 1);
              final shown = await settledIn(world, agent.chatId);

              expect(shown, [
                ('Fix the parser.', 'its agent ended'),
                ('And its tests.', 'its agent ended'),
              ]);
            },
          );

          test(
            'when its coordinator stops its agent, '
            'then both are Not sent, as its agent was stopped.',
            () async {
              await world.agents.stop(agent.id);
              final shown = await settledIn(world, agent.chatId);

              expect(shown, [
                ('Fix the parser.', 'its agent was stopped'),
                ('And its tests.', 'its agent was stopped'),
              ]);
            },
          );

          test(
            'when you start its agent afresh, '
            'then both go into the fresh one, in order.',
            () async {
              final fresh = await world.agents.startFresh(agent.chatId);
              await world.status(fresh.id, 'idle');
              final typed = await bothIn(world, fresh.id);

              expect(typed, [
                'Fix the parser.',
                'And its tests.',
              ]);
            },
          );

          test(
            'when its terminal\'s holder dies, and its agent comes back by itself, '
            'then both go into the one that came back, in order.',
            () async {
              world.terminals.finish(agent.id, reason: 'holder_lost');
              final back = await world.readyResumed(agent);
              final typed = await bothIn(world, back.id);

              expect(typed, [
                'Fix the parser.',
                'And its tests.',
              ]);
            },
          );

          test(
            'when the server stops, its terminal\'s holder dies, and the server starts, '
            'then both go into the agent that comes back, in order.',
            () async {
              await world.close();
              world.terminals.finishedAway(agent.id, reason: 'holder_lost');
              final after = await PauseWorld.start(
                builder,
                core: world.core,
                terminals: world.terminals,
                settleAfter: Duration.zero,
              );
              final back = await after.readyResumed(agent);
              final typed = await bothIn(after, back.id);

              expect(typed, [
                'Fix the parser.',
                'And its tests.',
              ]);
            },
          );
        },
      );

      group(
        'Given a Grok chat at work whose agent asks for a permission as your "Fix the parser." comes into its box, and your "And its tests." behind it,',
        () {
          late PauseWorld world;
          late AgentView agent;

          setUp(() async {
            world = await PauseWorld.start(builder);
            agent = await grokIn(world, session: newSession(), state: 'idle');
            await world.status(agent.id, 'working');
            asksPermission(world, agent, asWords: 'Fix the parser.');
            await sends(world, agent.chatId, [
              'Fix the parser.',
              'And its tests.',
            ]);
          });

          test(
            'when its agent ends by itself, '
            'then both are Not sent, as its agent ended.',
            () async {
              world.terminals.exit(agent.id, exitCode: 0);
              final shown = await settledIn(world, agent.chatId);

              expect(shown, [
                ('Fix the parser.', 'its agent ended'),
                ('And its tests.', 'its agent ended'),
              ]);
            },
          );

          test(
            'when its agent crashes, '
            'then both are Not sent, as its agent ended.',
            () async {
              world.terminals.exit(agent.id, exitCode: 1);
              final shown = await settledIn(world, agent.chatId);

              expect(shown, [
                ('Fix the parser.', 'its agent ended'),
                ('And its tests.', 'its agent ended'),
              ]);
            },
          );

          test(
            'when its coordinator stops its agent, '
            'then both are Not sent, as its agent was stopped.',
            () async {
              await world.agents.stop(agent.id);
              final shown = await settledIn(world, agent.chatId);

              expect(shown, [
                ('Fix the parser.', 'its agent was stopped'),
                ('And its tests.', 'its agent was stopped'),
              ]);
            },
          );

          test(
            'when you start its agent afresh, '
            'then both go into the fresh one, in order.',
            () async {
              final fresh = await world.agents.startFresh(agent.chatId);
              await world.status(fresh.id, 'idle');
              final typed = await bothIn(world, fresh.id);

              expect(typed, [
                'Fix the parser.',
                'And its tests.',
              ]);
            },
          );

          test(
            'when its terminal\'s holder dies, and its agent comes back by itself, '
            'then both go into the one that came back, in order.',
            () async {
              world.terminals.finish(agent.id, reason: 'holder_lost');
              final back = await world.readyResumed(agent);
              final typed = await bothIn(world, back.id);

              expect(typed, [
                'Fix the parser.',
                'And its tests.',
              ]);
            },
          );
        },
      );

      group(
        'Given an Antigravity chat at work whose agent asks for a permission as your "Fix the parser." comes into its box, and your "And its tests." behind it,',
        () {
          late PauseWorld world;
          late AgentView agent;

          setUp(() async {
            world = await PauseWorld.start(builder);
            agent = await antigravityIn(
              world,
              session: newSession(),
              model: 'gemini-4-hydrogen',
              effort: 'low',
              state: 'idle',
            );
            await world.status(agent.id, 'working');
            asksPermission(world, agent, asWords: 'Fix the parser.');
            await sends(world, agent.chatId, [
              'Fix the parser.',
              'And its tests.',
            ]);
          });

          test(
            'when its agent ends by itself, '
            'then both are Not sent, as its agent ended.',
            () async {
              world.terminals.exit(agent.id, exitCode: 0);
              final shown = await settledIn(world, agent.chatId);

              expect(shown, [
                ('Fix the parser.', 'its agent ended'),
                ('And its tests.', 'its agent ended'),
              ]);
            },
          );

          test(
            'when its agent crashes, '
            'then both are Not sent, as its agent ended.',
            () async {
              world.terminals.exit(agent.id, exitCode: 1);
              final shown = await settledIn(world, agent.chatId);

              expect(shown, [
                ('Fix the parser.', 'its agent ended'),
                ('And its tests.', 'its agent ended'),
              ]);
            },
          );

          test(
            'when its coordinator stops its agent, '
            'then both are Not sent, as its agent was stopped.',
            () async {
              await world.agents.stop(agent.id);
              final shown = await settledIn(world, agent.chatId);

              expect(shown, [
                ('Fix the parser.', 'its agent was stopped'),
                ('And its tests.', 'its agent was stopped'),
              ]);
            },
          );

          test(
            'when you start its agent afresh, '
            'then both go into the fresh one, in order.',
            () async {
              final fresh = await world.agents.startFresh(agent.chatId);
              await world.status(fresh.id, 'idle');
              final typed = await bothIn(world, fresh.id);

              expect(typed, [
                'Fix the parser.',
                'And its tests.',
              ]);
            },
          );

          test(
            'when its terminal\'s holder dies, and its agent comes back by itself, '
            'then both go into the one that came back, in order.',
            () async {
              world.terminals.finish(agent.id, reason: 'holder_lost');
              final back = await world.readyResumed(agent);
              final typed = await bothIn(world, back.id);

              expect(typed, [
                'Fix the parser.',
                'And its tests.',
              ]);
            },
          );
        },
      );

      group(
        'Given a Codex chat at work that your "Fix the parser." was typed into, no line of it in its transcript,',
        () {
          late PauseWorld world;
          late AgentView agent;
          late String transcript;

          setUp(() async {
            world = await PauseWorld.start(builder);
            agent = await codexIn(world, session: newSession(), state: 'idle');
            transcript = transcriptOf(world, agent);
            await world.status(agent.id, 'working');
            await world.agents.sendToChat(
              agent.chatId,
              'Fix the parser.',
              sendId: 's853-${agent.chatId}',
            );
          });

          /// Writes its line, as Codex does once it takes it.
          Future<void> writesItsLine() => appendLines(transcript, [
            codexPrompt('its-line', 'Fix the parser.', DateTime.now().toUtc()),
          ]);

          test(
            'when its agent crashes, '
            'then it\'s Not sent, as its agent ended.',
            () async {
              world.terminals.exit(agent.id, exitCode: 1);
              await until(
                () => shownIn(world, agent.chatId).isNotEmpty,
                what: 'what came of it',
              );
              final shown = await settledIn(world, agent.chatId);

              expect(shown, [('Fix the parser.', 'its agent ended')]);
            },
          );

          test(
            'when its line is written as its agent crashes, '
            'then it\'s known as sent, by that line.',
            () async {
              await writesItsLine();
              world.terminals.exit(agent.id, exitCode: 1);
              late SendFate fate;
              await until(
                () async {
                  fate = await world.agents.sendOnce.fateOf(
                    's853-${agent.chatId}',
                  );
                  return fate.kind != SendFateKind.saved;
                },
                what: 'what came of it',
              );

              expect(fate.kind, SendFateKind.typed);
            },
          );

          test(
            'when you start its agent afresh, '
            'then it goes into the fresh one.',
            () async {
              final fresh = await world.agents.startFresh(agent.chatId);
              await world.status(fresh.id, 'idle');
              await until(
                () => world.typedInto(fresh.id).isNotEmpty,
                what: 'what goes into the fresh one',
              );

              expect(world.typedInto(fresh.id), ['Fix the parser.']);
            },
          );

          test(
            'when its terminal\'s holder dies, and its agent comes back by itself, '
            'then it goes into the one that came back.',
            () async {
              world.terminals.finish(agent.id, reason: 'holder_lost');
              final back = await world.readyResumed(agent);
              await until(
                () => world.typedInto(back.id).contains('Fix the parser.'),
                what: 'it in the agent that came back',
              );

              expect(shownIn(world, agent.chatId), [
                ('Fix the parser.', null),
              ]);
            },
          );

          test(
            'when its line is written as its terminal\'s holder dies, and you send "And its tests.", which the agent that comes back takes, '
            'then it isn\'t typed again.',
            () async {
              await writesItsLine();
              world.terminals.finish(agent.id, reason: 'holder_lost');
              await loses(world, agent);
              await world.agents.sendToChat(agent.chatId, 'And its tests.');
              final back = await world.readyResumed(agent);
              await until(
                () => world.typedInto(back.id).contains('And its tests.'),
                what: 'your next message in',
              );

              expect(
                world.typedInto(back.id),
                isNot(contains('Fix the parser.')),
              );
            },
          );

          test(
            'when the server stops, its terminal\'s holder dies, and the server starts, '
            'then it goes into the agent that comes back.',
            () async {
              await world.close();
              world.terminals.finishedAway(agent.id, reason: 'holder_lost');
              final after = await PauseWorld.start(
                builder,
                core: world.core,
                terminals: world.terminals,
                settleAfter: Duration.zero,
              );
              final back = await after.readyResumed(agent);
              await until(
                () => after.typedInto(back.id).contains('Fix the parser.'),
                what: 'it in the agent that came back',
              );

              expect(shownIn(after, agent.chatId), [
                ('Fix the parser.', null),
              ]);
            },
          );
        },
      );

      group(
        'Given a Codex chat at work that your "Fix the parser." was typed into, '
        'and its line written as its terminal\'s holder died, the server yet to keep it for the agent that comes back,',
        () {
          late PauseWorld world;
          late AgentView agent;
          late HeldWrites writes;

          setUp(() async {
            writes = HeldWrites(builder);
            world = await PauseWorld.start(builder, agentSessions: writes.call);
            agent = await codexIn(world, session: newSession(), state: 'idle');
            final transcript = transcriptOf(world, agent);
            await world.status(agent.id, 'working');
            await world.agents.sendToChat(
              agent.chatId,
              'Fix the parser.',
              sendId: 's853-${agent.chatId}',
            );
            writes.hold<HeldMessage>();
            world.terminals.finish(agent.id, reason: 'holder_lost');
            await untilDone(writes.reached, 'the server keeping it');
            await appendLines(transcript, [
              codexPrompt(
                'its-line',
                'Fix the parser.',
                DateTime.now().toUtc(),
              ),
            ]);
          });

          test(
            'when that line is read, and its agent comes back by itself and takes your "And its tests.", '
            'then it isn\'t typed again.',
            () async {
              await world.agents.readLate(agent.chatId);
              await until(
                () async =>
                    (await world.agents.sendOnce.fateOf(
                      's853-${agent.chatId}',
                    )).kind ==
                    SendFateKind.typed,
                what: 'its line read',
              );
              writes.release();
              await until(
                () => world.logLines.any(
                  (line) => line.startsWith('chat ${agent.chatId} paused'),
                ),
                what: 'what waits for the agent that comes back',
              );
              final back = await world.readyResumed(agent);
              await world.agents.sendToChat(agent.chatId, 'And its tests.');
              await until(
                () => world.typedInto(back.id).contains('And its tests.'),
                what: 'your next message in',
              );

              expect(
                world.typedInto(back.id),
                isNot(contains('Fix the parser.')),
              );
            },
          );
        },
      );

      group(
        'Given a Codex chat at work that your "Fix the parser." was typed into, '
        'and its line written as its terminal\'s holder died, the server yet to keep that it did,',
        () {
          late PauseWorld world;
          late AgentView agent;
          late HeldWrites writes;
          late ({Future<void> reached, void Function() release}) ending;

          setUp(() async {
            writes = HeldWrites(builder);
            world = await PauseWorld.start(builder, agentSessions: writes.call);
            agent = await codexIn(world, session: newSession(), state: 'idle');
            final transcript = transcriptOf(world, agent);
            await world.status(agent.id, 'working');
            await world.agents.sendToChat(agent.chatId, 'Fix the parser.');
            await until(
              () => world.agents
                  .recordOf(agent.chatId)!
                  .liveAsks
                  .any((it) => it.phase == m.AskPhase.typed),
              what: 'it kept as typed',
            );
            ending = writes.hold<Chat>();
            world.terminals.finish(agent.id, reason: 'holder_lost');
            await untilDone(ending.reached, 'the server keeping its end');
            await appendLines(transcript, [
              codexPrompt(
                'its-line',
                'Fix the parser.',
                DateTime.now().toUtc(),
              ),
            ]);
          });

          test(
            'when that line is read then, its end is kept before the line is, and you send "And its tests.", which the agent that comes back takes, '
            'then it isn\'t typed again.',
            () async {
              world.agents.proveAll(
                agent.chatId,
                await world.transcripts.readSince(agent.chatId, after: null),
              );
              final telling = writes.hold<Chat>();
              ending.release();
              await untilDone(telling.reached, 'the server keeping its line');
              // Whatever its end wrote is on disk before this is read.
              await heldOnDisk(builder, agent.chatId);
              telling.release();
              await loses(world, agent);
              await world.agents.sendToChat(agent.chatId, 'And its tests.');
              final back = await world.readyResumed(agent);
              await until(
                () => world.typedInto(back.id).contains('And its tests.'),
                what: 'your next message in',
              );

              expect(
                world.typedInto(back.id),
                isNot(contains('Fix the parser.')),
              );
            },
          );
        },
      );

      group(
        'Given a Codex chat that keeps your "Fix the parser." for the agent that comes back, as its terminal\'s holder died, and your "And its tests." sent since, the server yet to keep that it came,',
        () {
          late PauseWorld world;
          late AgentView agent;
          late String transcript;
          late HeldWrites writes;

          /// What each read back of its transcript waits for, as a slow one's
          /// disk; [readBack]'s, from its terminal's end on.
          late Future<void> reads;
          late Completer<void> readBack;
          late ({Future<void> reached, void Function() release}) coming;
          late Future<bool> sent;

          setUp(() async {
            writes = HeldWrites(builder);
            readBack = Completer();
            addTearDown(() {
              if (!readBack.isCompleted) readBack.complete();
            });
            reads = Future.value();
            world = await PauseWorld.start(builder, agentSessions: writes.call);
            final read = world.agents.readSince!;
            world.agents.readSince = (chatId, {required after}) async {
              await reads;
              return read(chatId, after: after);
            };
            agent = await codexIn(world, session: newSession(), state: 'idle');
            transcript = transcriptOf(world, agent);
            await world.status(agent.id, 'working');
            await world.agents.sendToChat(agent.chatId, 'Fix the parser.');
            // What it didn't take waits to be typed again once this is read.
            reads = readBack.future;
            world.terminals.finish(agent.id, reason: 'holder_lost');
            await until(
              () => world.agents
                  .recordOf(agent.chatId)!
                  .asks
                  .any((ask) => ask.held != null),
              what: 'it kept for the agent that comes back',
            );
            coming = writes.hold<Chat>();
            sent = world.agents.sendToChat(agent.chatId, 'And its tests.');
            await untilDone(coming.reached, 'the server keeping that it came');
          });

          test(
            'when the first\'s line is read then, and kept once your second is, and its agent comes back by itself, '
            'then your second goes into it.',
            () async {
              await appendLines(transcript, [
                codexPrompt(
                  'its-line',
                  'Fix the parser.',
                  DateTime.now().toUtc(),
                ),
              ]);
              reads = Future.value();
              await world.agents.readLate(agent.chatId);
              await untilHeld(builder, agent.chatId, []);
              final line = writes.hold<Chat>();
              coming.release();
              await untilDone(line.reached, 'the server keeping its line');
              await untilHeld(builder, agent.chatId, [
                ('And its tests.', HeldState.waiting),
              ]);
              line.release();
              readBack.complete();
              await untilDone(sent, 'your second message taken');
              final back = await world.readyResumed(agent);
              await until(
                () => world.typedInto(back.id).isNotEmpty,
                what: 'what goes into the agent that came back',
              );

              expect(world.typedInto(back.id), ['And its tests.']);
            },
          );
        },
      );

      test(
        'Given a Codex chat at work that another chat\'s agent sent "The parser is fixed.", no line of it in its transcript, '
        'when its agent crashes, '
        'then its sender is told that it didn\'t go in.',
        () async {
          final world = await PauseWorld.start(builder);
          final sender = await codexIn(
            world,
            session: newSession(),
            state: 'idle',
          );
          final agent = await codexIn(
            world,
            session: newSession(),
            state: 'idle',
          );
          await world.status(agent.id, 'working');
          await world.agents.sendToChat(
            agent.chatId,
            'The parser is fixed.',
            caller: sender.id,
          );
          world.terminals.exit(agent.id, exitCode: 1);
          await until(
            () => world.agents.notSentOwedTo(sender.chatId).isNotEmpty,
            what: 'the line its sender is owed',
          );

          expect(
            world.agents.notSentOwedTo(sender.chatId).single.line,
            allOf(
              contains('didn\'t go in, its agent ended'),
              contains('"The parser is fixed."'),
            ),
          );
        },
      );

      group(
        'Given a Codex chat at work whose agent asks for a permission as the server\'s note "Main moved." comes into its box, and your "Fix the parser." behind it,',
        () {
          late PauseWorld world;
          late AgentView agent;
          late Future<Object?> note;

          setUp(() async {
            world = await PauseWorld.start(builder);
            agent = await codexIn(world, session: newSession(), state: 'idle');
            await world.status(agent.id, 'working');
            asksPermission(world, agent, asWords: 'Main moved.');
            note = minute.run(
              () => world.agents
                  .typeFor(agent.chatId, 'Main moved.')
                  .then<Object?>((took) => took, onError: (error) => error),
            );
            await until(
              () => world.logLines.contains(
                '${agent.id}\'s message waits in its box: no look was clear',
              ),
              what: 'the note to wait in its box',
            );
            await sends(world, agent.chatId, ['Fix the parser.']);
          });

          test(
            'when its agent crashes, '
            'then the note is refused, as its terminal has ended, and yours is Not sent.',
            () async {
              world.terminals.exit(agent.id, exitCode: 1);
              final told = await untilDone(note, 'what became of the note');
              final shown = await settledIn(world, agent.chatId);

              expect(
                [told, shown],
                [
                  isA<AgentException>().having(
                    (error) => error.kind,
                    'kind',
                    AgentErrorKind.stopped,
                  ),
                  [('Fix the parser.', 'its agent ended')],
                ],
              );
            },
          );
        },
      );

      group(
        'Given a Codex chat at work whose agent ends as the words "Fix the parser." come into its box, before their Enter,',
        () {
          late PauseWorld world;
          late AgentView agent;

          setUp(() async {
            world = await PauseWorld.start(builder);
            agent = await codexIn(world, session: newSession(), state: 'idle');
            await world.status(agent.id, 'working');
            world.terminals.onPaste = (terminal, _) =>
                world.terminals.exit(terminal);
          });

          test(
            'when you send it that, '
            'then the send fails, as its terminal has ended, with no Enter pressed and nothing left waiting.',
            () async {
              final told = await untilDone(
                world.agents
                    .sendToChat(agent.chatId, 'Fix the parser.')
                    .then<Object?>((waits) => waits, onError: (error) => error),
                'what became of it',
              );

              expect(
                [
                  told,
                  world.terminals.typed,
                  shownIn(world, agent.chatId),
                ],
                [
                  isA<AgentException>().having(
                    (error) => error.message,
                    'message',
                    'the agent\'s terminal has ended',
                  ),
                  ['${agent.id} paste Fix the parser.'],
                  isEmpty,
                ],
              );
            },
          );
        },
      );

      group(
        'Given a Claude chat at work that watches each message go in for up to 10 minutes, and has read your "Fix the parser.", with the id s798-watched, in its box since its Enter went, its next read still to come,',
        () {
          late AgentChat chat;

          setUp(() async {
            chat = await agentChat(
              builder,
              AgentKind.claude,
              state: 'working',
              session: newSession(),
              pasteHold: const Duration(minutes: 10),
            );
            final terminals = chat.chats.terminals;
            terminals.onPaste = (terminal, words) =>
                terminals.screens[terminal] = claudeScreen(words);
            // The wait before each of its reads ends only as it's told to.
            final beforeRead = TimerGate(chat.chats.agents.pasteEvery);
            await beforeRead.run(
              () => chat.chats.agents.sendToChat(
                chat.agent.chatId,
                'Fix the parser.',
                sendId: 's798-watched',
              ),
            );
            await until(
              () => beforeRead.pending,
              what: 'the wait before its box\'s first read',
            );
            beforeRead.fire();
            await until(
              () => beforeRead.pending,
              what: 'the wait before its box\'s next read',
            );
          });

          test(
            'when its agent crashes, '
            'then the message has no fate but Not sent, as its box held it.',
            () async {
              chat.chats.terminals.exit(chat.agent.id, exitCode: 1);
              final fate = await untilDone(
                chat.chats.agents.sendOnce.fateOf('s798-watched'),
                'its fate',
              );

              expect(fate.kind, SendFateKind.none);
            },
          );
        },
      );
    },
  );
}
