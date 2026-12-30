import 'dart:async';

import 'package:ruddr_server/src/chats/chat_images.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/team/fresh_lines.dart';
import 'package:test/test.dart';

import '../decisions/support/decision_world.dart' show pngImage;
import '../hc/support/fake_core.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart' show teamRoles, tokenOf;
import '../support/cut_reads.dart';
import '../transcripts/support/fixtures.dart';
import 'support/compaction_world.dart'
    show claudePrompt, claudeReply, claudeTurnEnd;
import 'support/pull_world.dart';
import 'support/handover_fixtures.dart';
import 'support/held_sessions.dart';
import 'support/pause_chats.dart' show holdNoChat, idleChat;
import 'support/pause_world.dart';
import 'support/pick_fixtures.dart';
import 'support/picks.dart';
import 'support/relaunch_fixtures.dart' show claudeIn, transcriptOf;
import 'support/sends.dart' show holdPull, turnAsked;

/// A message held for an agent that ends before it goes in (S766): it's
/// never gone. Yours stands in its chat as Not sent, saying why, on every
/// device and after a restart, and goes only by your hand; another agent's
/// is told to who sent it.
void main() {
  /// What chat [chatId] shows waiting or Not sent, in order: each one's
  /// words, and why it's Not sent, none while it waits.
  List<(String, String?)> shownIn(PauseWorld world, int chatId) => [
    for (final item in world.agents.heldOf(chatId)) (item.text!, item.notSent),
  ];

  /// Waits until chat [chatId]'s one message is Not sent (mechanics only).
  Future<ChatItem> notSentIn(PauseWorld world, int chatId) async {
    await until(
      () => world.agents.heldOf(chatId).any((item) => item.notSent != null),
      what: 'a message Not sent',
    );
    return world.agents
        .heldOf(chatId)
        .singleWhere((item) => item.notSent != null);
  }

  /// An id no send of this file went with yet, as the app makes one
  /// (mechanics only): the server takes each once, and the tests share its
  /// database.
  var sends = 0;
  String newSendId() => 'app-${++sends}';

  /// The agent that comes back for [paused]'s chat ends by itself, before
  /// it's ready, and its record has it (mechanics only).
  Future<void> crashes(PauseWorld world, AgentView paused) async {
    await until(
      () => world.resumedAgentOf(paused) != null,
      what: 'its next agent',
    );
    world.terminals.exit(world.resumedAgentOf(paused)!.id, exitCode: 1);
    await until(
      () => world.agents.endedComingBack(paused.chatId),
      what: 'its end',
    );
  }

  /// [agent]'s agent asks you something, and its record has it (mechanics
  /// only).
  Future<void> asks(PauseWorld world, AgentView agent) async {
    world.terminals.status(agent.id, 'blocked', kind: 'question');
    await world.agents.until(
      agent.chatId,
      (record) => record.liveTerminal?.blockedOnYou ?? false,
      timeout: hangAfter,
    );
  }

  /// The server stopped and started again, on the same core (mechanics
  /// only).
  Future<PauseWorld> restarted(
    TestSessionBuilder builder,
    PauseWorld before, {
    ChatImages? images,
  }) async {
    await before.close();
    return PauseWorld.start(
      builder,
      core: before.core,
      terminals: before.terminals,
      images: images,
    );
  }

  withServerpod(
    'A message whose agent ends first',
    rollbackDatabase: RollbackDatabase.disabled,
    (builder, _) {
      // No chat an earlier scenario's Pause all held holds this one's.
      setUp(() => holdNoChat(builder));

      group(
        'Given a Claude chat at its own question, and your message "Fix the parser." waiting for your answer,',
        () {
          late PauseWorld world;
          late AgentView agent;
          late String sendId;

          setUp(() async {
            sendId = newSendId();
            world = await PauseWorld.start(builder);
            agent = await claudeIn(world, session: 's766-asks', state: 'idle');
            await asks(world, agent);
            await world.agents.sendToChat(
              agent.chatId,
              'Fix the parser.',
              sendId: sendId,
            );
          });

          test(
            'when a device reads it, '
            'then it waits, by the id it was sent with.',
            () {
              final item = world.agents.heldOf(agent.chatId).single;

              expect([item.notSent, item.sendId], [null, sendId]);
            },
          );

          test(
            'when its coordinator stops its agent, '
            'then it\'s Not sent, as its agent was stopped.',
            () async {
              await world.agents.stop(agent.id);
              await notSentIn(world, agent.chatId);

              expect(shownIn(world, agent.chatId), [
                ('Fix the parser.', 'its agent was stopped'),
              ]);
            },
          );

          test(
            'when its agent crashes, '
            'then it\'s Not sent, as its agent ended.',
            () async {
              world.terminals.exit(agent.id, exitCode: 1);
              await notSentIn(world, agent.chatId);

              expect(shownIn(world, agent.chatId), [
                ('Fix the parser.', 'its agent ended'),
              ]);
            },
          );

          test(
            'when its agent crashes, and the server restarts, '
            'then it\'s Not sent still, by the same item and send.',
            () async {
              world.terminals.exit(agent.id, exitCode: 1);
              final item = await notSentIn(world, agent.chatId);
              final after = await restarted(builder, world);
              await after.agents.ready;
              final still = after.agents.heldOf(agent.chatId).single;

              expect(
                [still.id, still.text, still.notSent, still.sendId],
                [item.id, 'Fix the parser.', 'its agent ended', sendId],
              );
            },
          );

          test(
            'when its agent crashes while the server is stopped, and the server starts, '
            'then it\'s Not sent.',
            () async {
              await world.close();
              world.terminals.finishedAway(agent.id, reason: 'exited');
              final after = await PauseWorld.start(
                builder,
                core: world.core,
                terminals: world.terminals,
              );
              await notSentIn(after, agent.chatId);

              expect(shownIn(after, agent.chatId), [
                ('Fix the parser.', 'its agent ended'),
              ]);
            },
          );

          test(
            'when its agent ends, and the app that lost its answer sends it again by itself, '
            'then nothing starts, and it\'s Not sent still.',
            () async {
              world.terminals.exit(agent.id, exitCode: 1);
              await notSentIn(world, agent.chatId);
              final runs = world.runsOf(agent.chatId).length;
              await world.agents.sendToChat(
                agent.chatId,
                'Fix the parser.',
                sendId: sendId,
              );

              expect(
                [
                  world.runsOf(agent.chatId).length,
                  shownIn(world, agent.chatId),
                ],
                [
                  runs,
                  [('Fix the parser.', 'its agent ended')],
                ],
              );
            },
          );

          test(
            'when its terminal\'s holder dies, and its agent comes back by itself, '
            'then it goes in, and never was Not sent.',
            () async {
              final told = <String?>[];
              final listening = world.agents.liveLines.listen(
                (live) => told.add(live.line.notSent),
              );
              addTearDown(listening.cancel);
              world.terminals.finish(agent.id, reason: 'holder_lost');
              final back = await world.readyResumed(agent);
              await until(
                () => world.typedInto(back.id).isNotEmpty,
                what: 'its words typed',
              );

              expect(
                [world.typedInto(back.id), told.nonNulls.toList()],
                [
                  ['Fix the parser.'],
                  <String>[],
                ],
              );
            },
          );

          test(
            'when you start its agent afresh, '
            'then it goes into the fresh one, and never was Not sent.',
            () async {
              final told = <String?>[];
              final listening = world.agents.liveLines.listen(
                (live) => told.add(live.line.notSent),
              );
              addTearDown(listening.cancel);
              final fresh = await world.agents.startFresh(agent.chatId);
              await world.status(fresh.id, 'idle');
              await until(
                () => world.typedInto(fresh.id).isNotEmpty,
                what: 'its words typed',
              );

              expect(
                [world.typedInto(fresh.id), told.nonNulls.toList()],
                [
                  ['Fix the parser.'],
                  <String>[],
                ],
              );
            },
          );
        },
      );

      test(
        'Given a Claude chat that asks you to allow a push, and your message "Fix the parser.", sent with no id by an app from before, waiting for your answer, '
        'when its agent crashes, and the server restarts, '
        'then it\'s Not sent, by an id of its own it keeps.',
        () async {
          final world = await PauseWorld.start(builder);
          final agent = await claudeIn(
            world,
            session: 's766-allow',
            state: 'working',
          );
          world.terminals.status(agent.id, 'blocked', kind: 'permission');
          await world.agents.until(
            agent.chatId,
            (record) => record.liveTerminal?.blockedOnYou ?? false,
            timeout: hangAfter,
          );
          await world.agents.sendToChat(agent.chatId, 'Fix the parser.');

          world.terminals.exit(agent.id, exitCode: 1);
          final item = await notSentIn(world, agent.chatId);
          final after = await restarted(builder, world);
          await after.agents.ready;
          final still = after.agents.heldOf(agent.chatId).single;

          expect(item.sendId, isNotNull);
          expect(
            [still.notSent, still.sendId],
            ['its agent ended', item.sendId],
          );
        },
      );

      test(
        'Given a Claude chat at 160,000 tokens that compacts as it comes back for your message "Fix the parser.", more than an hour after its last request, '
        'when its agent crashes, '
        'then it\'s Not sent, as its agent ended.',
        () async {
          final startedAt = DateTime.utc(2026, 12, 25, 9);
          final world = await PullWorld.start(builder, at: startedAt);
          final agent = await world.atRest(
            's766-compacts',
            lines: [
              claudePrompt('u1', 'Check the parser.', startedAt),
              claudeReply('r1', 'It reads.', startedAt, tokens: 160000),
              claudeTurnEnd('e1', startedAt),
            ],
          );
          world.moveTo(startedAt.add(const Duration(minutes: 2)));
          await world.pause(agent);
          await world.untilPaused(agent);
          world.moveTo(startedAt.add(const Duration(minutes: 62)));
          await world.write(agent, 'Fix the parser.');
          final back = await world.backUp(agent);
          await world.told(back, count: 1);

          world.crashes(back);
          final notSent = await world.notSentIn(agent);

          expect(notSent, ('Fix the parser.', 'its agent ended'));
        },
      );

      test(
        'Given a paused Claude chat, and your message "Fix the parser." waiting in it since hc refused to resume it, '
        'when you archive it, and reopen it, '
        'then it\'s Not sent still, as its chat was archived, and nothing is typed.',
        () async {
          final world = await PauseWorld.start(builder);
          final (paused, _) = await world.pausedChat('s766-archived');
          world.terminals.refuseRun = 'spawn_failed';
          await world.agents.sendToChat(paused.chatId, 'Fix the parser.');
          await until(
            () =>
                world.runsOf(paused.chatId).length == 2 &&
                !world.stateOf(paused.chatId).resuming,
            what: 'its resume refused',
          );
          world.terminals.refuseRun = null;

          await world.pauses.archive(paused.chatId);
          await notSentIn(world, paused.chatId);
          await world.pauses.reopen(paused.chatId);
          final back = await world.readyResumed(paused);
          await pumpEventQueue();

          expect(
            [shownIn(world, paused.chatId), world.typedInto(back.id)],
            [
              [('Fix the parser.', 'its chat was archived')],
              <String>[],
            ],
          );
        },
      );

      test(
        'Given a new Claude chat that still starts, your message "Fix the parser." waiting for it, '
        'when its agent crashes, '
        'then it\'s Not sent, as its agent ended.',
        () async {
          final world = await PauseWorld.start(builder);
          final agent = await world.launch(task: 'Fix the parser.');

          world.terminals.exit(agent.id, exitCode: 1);
          await notSentIn(world, agent.chatId);

          expect(shownIn(world, agent.chatId), [
            ('Fix the parser.', 'its agent ended'),
          ]);
        },
      );

      test(
        'Given a new Claude chat hc refused to start, with your first message "Fix the parser.", '
        'when you start another, with no message, '
        'then nothing of the first shows in it.',
        () async {
          final world = await PauseWorld.start(builder);
          world.terminals.refuseRun = 'spawn_failed';
          await expectLater(
            world.launch(task: 'Fix the parser.'),
            throwsA(isA<AgentException>()),
          );
          world.terminals.refuseRun = null;

          final next = await world.launch();

          expect(shownIn(world, next.chatId), isEmpty);
        },
      );

      test(
        'Given a planner, '
        'when it starts a member with the task "Look at the parser.", and hc refuses it, '
        'then its start alone tells it so, and it\'s owed no line.',
        () async {
          final world = await PauseWorld.start(
            builder,
            roles: await teamRoles(),
          );
          final planner = await world.launch();
          await world.status(planner.id, 'idle');
          final lines = NotSentLines(world.agents);
          final owed = <int>[];
          final following = lines.owed.listen(owed.add);
          addTearDown(following.cancel);
          world.terminals.refuseRun = 'spawn_failed';

          final told = await world.team
              .start(
                tokenOf(world.core, planner.chatId),
                role: 'implementer',
                name: 'app',
                task: 'Look at the parser.',
              )
              .then<Object>((id) => id, onError: (Object error) => error);

          expect(
            [told, owed, lines.owedTo(planner.chatId)],
            [isA<Exception>(), isEmpty, isEmpty],
          );
        },
      );

      test(
        'Given a Claude chat that ended, which you start afresh, and your message "Fix the parser." waiting for it, '
        'when hc refuses the start, '
        'then it\'s Not sent, as it didn\'t start.',
        () async {
          final world = await PauseWorld.start(builder);
          final agent = await claudeIn(
            world,
            session: 's766-afresh',
            state: 'idle',
          );
          await world.agents.stop(agent.id);
          final refusing = Completer<void>();
          final answer = world.core.onCall;
          world.core.onCall = (method, params) async {
            if (method != 'terminal.run') return answer(method, params);
            await untilDone(refusing.future, 'your message held');
            throw FakeHcError('spawn_failed', 'no such folder');
          };
          unawaited(
            world.agents
                .startFresh(agent.chatId)
                .then<void>((_) {}, onError: (Object _) {}),
          );
          await until(
            () => world.runsOf(agent.chatId).length == 2,
            what: 'its fresh start asked of hc',
          );
          await world.agents.sendToChat(agent.chatId, 'Fix the parser.');

          refusing.complete();
          await notSentIn(world, agent.chatId);

          expect(shownIn(world, agent.chatId), [
            (
              'Fix the parser.',
              'It didn\'t start. Check that its program runs in a terminal.',
            ),
          ]);
        },
      );

      test(
        'Given a Claude chat that ended, which you start afresh, and a planner\'s message "Look at the parser." waiting for it, '
        'when hc refuses the start, as there\'s no such folder, '
        'then the planner is owed one line saying its own didn\'t go in, in hc\'s words.',
        () async {
          final world = await PauseWorld.start(builder);
          final planner = await world.launch();
          await world.status(planner.id, 'idle');
          final agent = await claudeIn(
            world,
            session: 's839-planner',
            state: 'idle',
          );
          await world.agents.rename(agent.chatId, 'reviewer');
          await world.agents.stop(agent.id);
          final refusing = Completer<void>();
          final answer = world.core.onCall;
          world.core.onCall = (method, params) async {
            if (method != 'terminal.run') return answer(method, params);
            await untilDone(refusing.future, 'the planner\'s message held');
            throw FakeHcError('spawn_failed', 'no such folder');
          };
          unawaited(
            world.agents
                .startFresh(agent.chatId)
                .then<void>((_) {}, onError: (Object _) {}),
          );
          await until(
            () => world.runsOf(agent.chatId).length == 2,
            what: 'its fresh start asked of hc',
          );
          await world.agents.sendToChat(
            agent.chatId,
            'Look at the parser.',
            caller: planner.id,
          );
          final told = NotSentLines(world.agents).owed.first;

          refusing.complete();
          await untilDone(told, 'the planner owed a line');

          expect(
            [
              for (final owed in NotSentLines(
                world.agents,
              ).owedTo(planner.chatId))
                owed.line,
            ],
            [
              'your message to reviewer didn\'t go in, no such folder: '
                  '"Look at the parser."',
            ],
          );
        },
      );

      test(
        'Given Claude at work, Codex picked to take its chat over, and your message "Fix the parser." waiting for its turn, '
        'when its turn ends, and Codex takes the chat over, '
        'then it goes to Codex, and never was Not sent.',
        () async {
          final world = await PauseWorld.start(
            builder,
            roles: await teamRoles(),
            models: await listing(handoverModels),
          );
          final claude = await claudeIn(
            world,
            session: 's766-turn',
            state: 'working',
          );
          await world.agents.pickAgent(
            claude.chatId,
            NextAgent(agentKind: AgentKind.codex),
          );
          await world.agents.sendToChat(claude.chatId, 'Fix the parser.');

          await appendLines(transcriptOf(world, claude), [
            claudeTurnEnd('end-s766-turn', DateTime.now().toUtc()),
          ]);
          await world.status(claude.id, 'idle');
          final codex = await movedAgentIn(
            world,
            claude.chatId,
            left: claude,
            session: 's766-turn-codex',
            path: await newTranscript('s766-turn-codex'),
          );
          await until(
            () => world.typedInto(codex.id).isNotEmpty,
            what: 'Codex\'s first words',
          );

          expect(
            world.typedInto(codex.id).first,
            endsWith('\n\nFix the parser.'),
          );
        },
      );

      test(
        'Given a paused Claude chat that comes back for your message "Fix the parser.", '
        'when its agent crashes before it\'s ready, '
        'then it\'s Not sent, as its agent ended.',
        () async {
          final world = await PauseWorld.start(builder);
          final (paused, _) = await world.pausedChat('s766-back');
          await world.agents.sendToChat(paused.chatId, 'Fix the parser.');
          await until(
            () => world.resumedAgentOf(paused) != null,
            what: 'its next agent',
          );

          world.terminals.exit(world.resumedAgentOf(paused)!.id, exitCode: 1);
          await notSentIn(world, paused.chatId);

          expect(shownIn(world, paused.chatId), [
            ('Fix the parser.', 'its agent ended'),
          ]);
        },
      );

      test(
        'Given a paused Claude chat named reviewer, '
        'when a planner sends it "Look at the parser.", and its agent comes back and crashes before the server hears that the message is written, '
        'then the planner is owed one line saying its message didn\'t go in.',
        () async {
          final sessions = HeldSessions(builder);
          addTearDown(sessions.release);
          final world = await PauseWorld.start(
            builder,
            agentSessions: sessions.call,
          );
          final planner = await world.launch();
          await world.status(planner.id, 'idle');
          final (paused, _) = await world.pausedChat('s978-crashes');
          await world.agents.rename(paused.chatId, 'reviewer');

          sessions.holdAnswer((answer) => answer is HeldMessage);
          final sent = world.agents.sendToChat(
            paused.chatId,
            'Look at the parser.',
            caller: planner.id,
          );
          await untilDone(sessions.held, 'its message written');
          await crashes(world, paused);
          await until(
            () => world.agents.waitingCount(paused.chatId) == 0,
            what: 'nothing waiting',
          );
          sessions.release();
          await sent;

          expect(
            [
              for (final owed in NotSentLines(
                world.agents,
              ).owedTo(planner.chatId))
                owed.line,
            ],
            [
              'your message to reviewer didn\'t go in, its agent ended: '
                  '"Look at the parser."',
            ],
          );
        },
      );

      group(
        'Given a paused Claude chat that comes back for your message "Fix the parser.", a planner\'s message "Look at the parser." and your "And its tests." sent meanwhile,',
        () {
          late PauseWorld world;
          late AgentView planner;
          late AgentView paused;

          /// The lines the planner is owed now.
          List<String> owed() => [
            for (final line in NotSentLines(
              world.agents,
            ).owedTo(planner.chatId))
              line.line,
          ];

          /// What was typed into the chat's agents since its pause, in
          /// order.
          List<String> typed() => [
            for (final id in {
              for (final agent in world.agents.agents.values)
                if (agent.chatId == paused.chatId && agent.id != paused.id)
                  agent.id,
            })
              ...world.typedInto(id),
          ];

          setUp(() async {
            world = await PauseWorld.start(builder);
            planner = await world.launch();
            await world.status(planner.id, 'idle');
            (paused, _) = await world.pausedChat('s766-meanwhile');
            await world.agents.rename(paused.chatId, 'reviewer');
            await world.agents.sendToChat(paused.chatId, 'Fix the parser.');
            await world.agents.sendToChat(
              paused.chatId,
              'Look at the parser.',
              caller: planner.id,
            );
            await world.agents.sendToChat(paused.chatId, 'And its tests.');
          });

          test(
            'when its agent crashes before it\'s ready, '
            'then both of yours are Not sent, in order, and nothing waits.',
            () async {
              await crashes(world, paused);
              await until(
                () => world.agents.waitingCount(paused.chatId) == 0,
                what: 'nothing waiting',
              );

              expect(shownIn(world, paused.chatId), [
                ('Fix the parser.', 'its agent ended'),
                ('And its tests.', 'its agent ended'),
              ]);
            },
          );

          test(
            'when its agent crashes before it\'s ready, '
            'then the planner is owed one line saying its own didn\'t go in.',
            () async {
              final told = NotSentLines(world.agents).owed.first;
              await crashes(world, paused);
              await untilDone(told, 'the planner owed a line');

              expect(owed(), [
                'your message to reviewer didn\'t go in, its agent ended: '
                    '"Look at the parser."',
              ]);
            },
          );

          test(
            'when its agent crashes before it\'s ready, and you send "Try once more.", '
            'then its agent comes back for that one alone.',
            () async {
              await crashes(world, paused);
              await world.agents.sendToChat(paused.chatId, 'Try once more.');
              await world.readyResumed(paused);
              await until(() => typed().isNotEmpty, what: 'its words typed');

              final left = [
                for (final shown in shownIn(world, paused.chatId))
                  if (shown.$2 != null) shown,
              ];
              expect(
                [typed(), left],
                [
                  ['Try once more.'],
                  [
                    ('Fix the parser.', 'its agent ended'),
                    ('And its tests.', 'its agent ended'),
                  ],
                ],
              );
            },
          );

          test(
            'when its agent crashes while the server is stopped, and the server starts, '
            'then both of yours are Not sent, and its agent isn\'t started again.',
            () async {
              await until(
                () => world.resumedAgentOf(paused) != null,
                what: 'its next agent',
              );
              final runs = world.runsOf(paused.chatId).length;
              final next = world.resumedAgentOf(paused)!.id;
              await world.close();
              world.terminals.finishedAway(next, reason: 'exited');
              final after = await PauseWorld.start(
                builder,
                core: world.core,
                terminals: world.terminals,
              );
              await after.pauses.start();
              await until(
                () => shownIn(after, paused.chatId).length == 2,
                what: 'the planner\'s gone',
              );

              expect(
                [
                  shownIn(after, paused.chatId),
                  after.runsOf(paused.chatId).length,
                ],
                [
                  [
                    ('Fix the parser.', 'its agent ended'),
                    ('And its tests.', 'its agent ended'),
                  ],
                  runs,
                ],
              );
            },
          );

          test(
            'when Pause all is pulled, its agent crashes before it\'s ready, and Resume all brings it back, '
            'then all three go in, and none was Not sent.',
            () async {
              final told = <String?>[];
              final listening = world.agents.liveLines.listen(
                (live) => told.add(live.line.notSent),
              );
              addTearDown(listening.cancel);
              await until(
                () => world.resumedAgentOf(paused) != null,
                what: 'its next agent',
              );
              final next = world.resumedAgentOf(paused)!.id;
              unawaited(world.pauses.pauseAll());
              await world.agents.until(
                paused.chatId,
                (record) => record.openPause != null,
                timeout: hangAfter,
              );
              world.terminals.exit(next, exitCode: 1);
              await until(
                () => world.agents.heldByAll(paused.chatId),
                what: 'its chat held by Pause all',
              );
              await world.pauses.resumeAll();
              await world.readyResumed(paused);
              await until(() => typed().length == 3, what: 'all three typed');

              expect(
                [typed(), told.nonNulls.toList()],
                [
                  [
                    'Fix the parser.',
                    '<hc from="${planner.id}">Look at the parser.</hc>',
                    'And its tests.',
                  ],
                  <String>[],
                ],
              );
            },
          );
        },
      );

      group(
        'Given a Claude chat Pause all holds, which your message "Fix the parser." brings back,',
        () {
          late PauseWorld world;
          late AgentView held;

          setUp(() async {
            world = await PauseWorld.start(builder);
            (held, _) = await idleChat(world, 's766-held');
            await world.pauses.pauseAll();
            await until(
              () => world.agents.heldByAll(held.chatId),
              what: 'its chat held by Pause all',
            );
            await world.agents.sendToChat(held.chatId, 'Fix the parser.');
          });

          test(
            'when its agent crashes before it\'s ready, '
            'then it couldn\'t come back, and the message waits for Resume all.',
            () async {
              await crashes(world, held);

              expect(
                await world.agents.whyNotBack(held.chatId),
                'couldn\'t resume: it ended as it started, code 1; '
                '1 message waits for it',
              );
            },
          );

          test(
            'when its agent crashes before it\'s ready, and Resume all brings it back, ready, '
            'then the message goes in.',
            () async {
              await crashes(world, held);
              await world.pauses.resumeAll();
              final back = await world.readyResumed(held);
              await until(
                () => world.typedInto(back.id).isNotEmpty,
                what: 'its message typed',
              );

              expect(world.typedInto(back.id), ['Fix the parser.']);
            },
          );
        },
      );

      group(
        'Given "Fix the parser." going into a Claude chat back from its pause, hc\'s answer lost,',
        () {
          late PauseWorld world;
          late AgentView agent;
          late String path;
          late String sendId;

          setUp(() async {
            sendId = newSendId();
            world = await PauseWorld.start(builder);
            final (paused, transcript) = await world.pausedChat('s766-going');
            path = transcript;
            final answer = world.core.onCall;
            world.core.onCall = (method, params) =>
                method == 'terminal.send' && params['text'] == 'Fix the parser.'
                ? FakeHcCore.noReply
                : answer(method, params);
            await world.agents.sendToChat(
              paused.chatId,
              'Fix the parser.',
              sendId: sendId,
            );
            agent = await world.readyResumed(paused);
            await world.labelSession(
              agent.id,
              sessionId: 's766-going',
              path: path,
              source: 'resume',
            );
            await until(
              () => world.typedInto(agent.id).contains('Fix the parser.'),
              what: 'its words typed',
            );
          });

          test(
            'when its transcript has it, and its agent ends in the same moment, '
            'then it went in, and nothing is Not sent.',
            () async {
              final proved = world.agents.sendOnce.typings.first;
              await appendLines(path, [
                claudePrompt('p1', 'Fix the parser.', DateTime.now().toUtc()),
              ]);
              world.terminals.exit(agent.id, exitCode: 1);
              final typed = await untilDone(proved, 'its line proving it in');

              expect(
                [typed.sendId, shownIn(world, agent.chatId)],
                [sendId, <(String, String?)>[]],
              );
            },
          );

          test(
            'when its agent ends before its transcript has it, '
            'then it\'s Not sent, once.',
            () async {
              world.terminals.exit(agent.id, exitCode: 1);
              await notSentIn(world, agent.chatId);

              expect(shownIn(world, agent.chatId), [
                ('Fix the parser.', 'its agent ended'),
              ]);
            },
          );

          test(
            'when its agent takes it and ends, and the server\'s stop cuts the read that tells so, '
            'then the next server finds it went in, and nothing is Not sent.',
            () async {
              world.transcripts.stopReading();
              await appendLines(path, [
                claudePrompt('p1', 'Fix the parser.', DateTime.now().toUtc()),
              ]);
              await withReadsCut(() async {
                final cut = Completer<void>();
                final read = world.agents.readSince!;
                world.agents.readSince = (chatId, {required after}) =>
                    read(chatId, after: after).whenComplete(() {
                      if (!cut.isCompleted) cut.complete();
                    });
                world.terminals.exit(agent.id, exitCode: 1);
                await untilDone(cut.future, 'the read cut');
                await world.agents.recordHeard(agent.chatId);
                await world.close();
              });
              final next = await restarted(builder, world);
              await until(
                () => next.agents.heldOf(agent.chatId).isEmpty,
                what: 'the next server\'s own read of it',
              );

              expect(shownIn(next, agent.chatId), isEmpty);
            },
          );
        },
      );

      group(
        'Given your message "Use test on docs/my notes.md" Not sent in a Claude chat whose agent was stopped, with a picture, the skill and the file picked,',
        () {
          late PauseWorld world;
          late AgentView agent;
          late ChatItem item;
          late String sendId;
          late ChatImages images;

          /// Until it's Not sent since hc didn't start it
          /// (mechanics only).
          Future<void> refusedAgain() => until(
            () =>
                shownIn(
                  world,
                  agent.chatId,
                ).any(
                  (shown) =>
                      shown.$2 ==
                      'It didn\'t start. Check that its program runs in a terminal.',
                ),
            what: 'its agent not started',
          );

          setUp(() async {
            sendId = newSendId();
            const words = 'Use test on docs/my notes.md';
            images = ChatImages(directory: (await scratchFolder()).path);
            world = await PauseWorld.start(builder, images: images);
            agent = await claudeIn(world, session: 's766-again', state: 'idle');
            await asks(world, agent);
            await world.agents.sendToChat(
              agent.chatId,
              words,
              images: [pngImage('box.png')],
              chips: [
                skillPicked(words, 'test'),
                filePicked(words, 'docs/my notes.md'),
              ],
              sendId: sendId,
            );
            await world.agents.stop(agent.id);
            item = await notSentIn(world, agent.chatId);
          });

          test(
            'when a device reads it, '
            'then it has its picture, and what you picked where it stands in its words.',
            () {
              final text = item.text!;

              expect(
                [
                  item.images?.length,
                  for (final chip in item.chips!)
                    text.substring(chip.start, chip.end),
                ],
                [1, '/test', '@"docs/my notes.md"'],
              );
            },
          );

          test(
            'when you send it again, '
            'then its agent starts again, takes it once with its picture, and nothing is Not sent.',
            () async {
              final waits = await world.agents.sendAgain(agent.chatId, item.id);
              final back = await world.readyResumed(agent);
              await until(
                () => world.typedInto(back.id).isNotEmpty,
                what: 'its words typed',
              );
              final typed = world.typedInto(back.id);
              final notSent = [
                for (final (_, why) in shownIn(world, agent.chatId)) ?why,
              ];

              expect([waits, notSent, typed.length], [true, <String>[], 1]);
              expect(
                typed.single,
                allOf(
                  startsWith('Use /test on @"docs/my notes.md"\n'),
                  endsWith('/${item.images!.single}'),
                ),
              );
            },
          );

          test(
            'when two devices send it again at once, '
            'then one goes, and the other finds none.',
            () async {
              final answers = await Future.wait([
                for (var device = 0; device < 2; device++)
                  world.agents
                      .sendAgain(agent.chatId, item.id)
                      .then<Object>(
                        (waits) => waits,
                        onError: (Object error) =>
                            (error as AgentException).kind,
                      ),
              ]);

              expect(answers, [true, AgentErrorKind.notFound]);
            },
          );

          test(
            'when you send it again, and hc refuses to start its agent, '
            'then it\'s Not sent still, as it didn\'t start.',
            () async {
              final answer = world.core.onCall;
              world.core.onCall = (method, params) => method == 'terminal.run'
                  ? throw FakeHcError('spawn_failed', 'no such folder')
                  : answer(method, params);
              await world.agents
                  .sendAgain(agent.chatId, item.id)
                  .then<void>((_) {}, onError: (Object _) {});
              await refusedAgain();

              expect(shownIn(world, agent.chatId), [
                (
                  item.text!,
                  'It didn\'t start. Check that its program runs in a terminal.',
                ),
              ]);
            },
          );

          test(
            'when you send it again, hc refuses to start its agent, and the app sends it again by itself, '
            'then nothing starts for that one, and it\'s Not sent still.',
            () async {
              final answer = world.core.onCall;
              world.core.onCall = (method, params) => method == 'terminal.run'
                  ? throw FakeHcError('spawn_failed', 'no such folder')
                  : answer(method, params);
              await world.agents
                  .sendAgain(agent.chatId, item.id)
                  .then<void>((_) {}, onError: (Object _) {});
              await refusedAgain();
              world.core.onCall = answer;
              final runs = world.runsOf(agent.chatId).length;
              await world.agents.sendToChat(
                agent.chatId,
                item.text!,
                sendId: sendId,
              );

              expect(
                [
                  world.runsOf(agent.chatId).length,
                  shownIn(world, agent.chatId),
                ],
                [
                  runs,
                  [
                    (
                      item.text!,
                      'It didn\'t start. Check that its program runs in a terminal.',
                    ),
                  ],
                ],
              );
            },
          );

          test(
            'when you send it again, hc refuses to start its agent, and the server restarts, '
            'then nothing starts by itself, and it\'s Not sent still.',
            () async {
              final answer = world.core.onCall;
              world.core.onCall = (method, params) => method == 'terminal.run'
                  ? throw FakeHcError('spawn_failed', 'no such folder')
                  : answer(method, params);
              await world.agents
                  .sendAgain(agent.chatId, item.id)
                  .then<void>((_) {}, onError: (Object _) {});
              await refusedAgain();
              world.core.onCall = answer;
              final runs = world.runsOf(agent.chatId).length;
              final after = await restarted(
                builder,
                world,
                images: images,
              );
              await after.agents.ready;
              await pumpEventQueue();

              expect(
                [
                  after.runsOf(agent.chatId).length,
                  shownIn(after, agent.chatId),
                ],
                [
                  runs,
                  [
                    (
                      item.text!,
                      'It didn\'t start. Check that its program runs in a terminal.',
                    ),
                  ],
                ],
              );
            },
          );

          group('when its agent is back for your "Go on.", and rests,', () {
            late AgentView back;

            /// hc refuses to type anything, "no room" (mechanics only).
            void refusesTyping() {
              final answer = world.core.onCall;
              world.core.onCall = (method, params) => method == 'terminal.send'
                  ? throw FakeHcError('internal', 'no room')
                  : answer(method, params);
            }

            /// What [world]'s chat shows Not sent, "Go on." being typed
            /// (mechanics only).
            List<(String, String?)> notSentNow(PauseWorld world) => [
              for (final shown in shownIn(world, agent.chatId))
                if (shown.$2 != null) shown,
            ];

            /// What [world]'s chat shows Not sent, and how many bytes its
            /// picture has there, none for one gone (mechanics only).
            Future<List<Object?>> standingIn(PauseWorld world) async {
              final notSent = notSentNow(world);
              final read = await images
                  .read(agent.chatId, item.images!.single)
                  .then((bytes) => bytes.lengthInBytes, onError: (_) => 0);
              return [notSent, read];
            }

            /// The server stops as you send it again, once it's taken and
            /// waits its turn to be typed (mechanics only).
            Future<void> stopsBeforeTyped() async {
              final (:release) = await holdPull(world.agents, back.id);
              final going = world.agents
                  .sendAgain(agent.chatId, item.id)
                  .then<void>((_) {}, onError: (Object _) {});
              await turnAsked(world.agents, agent.chatId);
              await world.close();
              await release();
              await going;
            }

            setUp(() async {
              await world.agents.sendToChat(agent.chatId, 'Go on.');
              back = await world.readyResumed(agent);
              await until(
                () => world.typedInto(back.id).isNotEmpty,
                what: '"Go on." typed',
              );
              await world.status(back.id, 'idle');
            });

            test(
              'and you send it again, which hc refuses to type, '
              'then it\'s Not sent still, as its terminal didn\'t answer, with its picture.',
              () async {
                refusesTyping();
                await world.agents
                    .sendAgain(agent.chatId, item.id)
                    .then<void>((_) {}, onError: (Object _) {});
                final standing = await standingIn(world);

                expect(standing, [
                  [
                    (
                      item.text!,
                      'Its agent\'s terminal didn\'t answer. Try again.',
                    ),
                  ],
                  greaterThan(0),
                ]);
              },
            );

            test(
              'and you send it again, and take it out to edit it before hc answers, '
              'then Edit is refused, and it goes in once.',
              () async {
                final asked = Completer<void>();
                final answers = Completer<void>();
                final answer = world.core.onCall;
                world.core.onCall = (method, params) async {
                  if (method == 'terminal.send') {
                    asked.complete();
                    await untilDone(answers.future, 'Edit refused');
                  }
                  return answer(method, params);
                };
                final going = world.agents.sendAgain(agent.chatId, item.id);
                await untilDone(asked.future, 'hc asked to type it');
                final edited = await world.agents
                    .cancelHeld(agent.chatId, item.id)
                    .then<Object>(
                      (_) => 'taken out',
                      onError: (Object error) => (error as AgentException).kind,
                    );
                answers.complete();
                await going;

                expect(
                  [
                    edited,
                    world.typedInto(back.id),
                    notSentNow(world),
                  ],
                  [
                    AgentErrorKind.invalid,
                    ['Go on.', startsWith('Use /test on')],
                    <(String, String?)>[],
                  ],
                );
              },
            );

            test(
              'and the server stops as you send it again, before it\'s typed, and starts again, '
              'then it goes in once, and nothing is Not sent.',
              () async {
                await stopsBeforeTyped();
                final after = await restarted(builder, world, images: images);
                await until(
                  () => notSentNow(after).isEmpty,
                  what: 'nothing Not sent',
                );

                expect(after.typedInto(back.id), [
                  'Go on.',
                  startsWith('Use /test on'),
                ]);
              },
            );

            test(
              'and the server stops as you send it again, before it\'s typed, and starts again, hc refusing to type it, and the app sends it again by itself, '
              'then hc isn\'t asked again, and it\'s Not sent still, as its terminal didn\'t answer, with its picture.',
              () async {
                await stopsBeforeTyped();
                final answer = world.core.onCall;
                refusesTyping();
                final after = await restarted(builder, world, images: images);
                await until(
                  () =>
                      shownIn(
                        after,
                        agent.chatId,
                      ).any(
                        (shown) =>
                            shown.$2 ==
                            'Its agent\'s terminal didn\'t answer. Try again.',
                      ),
                  what: 'its terminal not answering',
                );
                after.core.onCall = answer;
                await after.agents.sendToChat(
                  agent.chatId,
                  item.text!,
                  sendId: sendId,
                );
                final standing = await standingIn(after);

                // What hc was asked to type: it once, refused.
                expect(
                  [after.typedInto(back.id), ...standing],
                  [
                    ['Go on.', startsWith('Use /test on')],
                    [
                      (
                        item.text!,
                        'Its agent\'s terminal didn\'t answer. Try again.',
                      ),
                    ],
                    greaterThan(0),
                  ],
                );
              },
            );
          });

          test(
            'when you archive its chat, and send it again, '
            'then it\'s refused, and Not sent still, as its chat is archived.',
            () async {
              await world.pauses.archive(agent.chatId);
              final refused = await world.agents
                  .sendAgain(agent.chatId, item.id)
                  .then<String?>(
                    (_) => null,
                    onError: (Object error) =>
                        (error as AgentException).message,
                  );

              expect(
                [refused, shownIn(world, agent.chatId)],
                [
                  'its chat is archived',
                  [(item.text!, 'its chat is archived')],
                ],
              );
            },
          );

          test(
            'when two devices take it out to edit it, '
            'then one has it, and the other finds none.',
            () async {
              final answers = [
                for (var device = 0; device < 2; device++)
                  await world.agents
                      .cancelHeld(agent.chatId, item.id)
                      .then<Object?>(
                        (_) => 'taken out',
                        onError: (Object error) =>
                            (error as AgentException).kind,
                      ),
              ];

              expect(
                [answers, shownIn(world, agent.chatId)],
                [
                  ['taken out', AgentErrorKind.notFound],
                  <(String, String?)>[],
                ],
              );
            },
          );

          test(
            'when you send another message, "And its tests.", '
            'then its agent starts for that one alone.',
            () async {
              await world.agents.sendToChat(agent.chatId, 'And its tests.');
              final back = await world.readyResumed(agent);
              await until(
                () => world.typedInto(back.id).isNotEmpty,
                what: 'its words typed',
              );

              expect(
                [
                  world.typedInto(back.id),
                  [
                    for (final (_, why) in shownIn(world, agent.chatId)) ?why,
                  ],
                ],
                [
                  ['And its tests.'],
                  ['its agent was stopped'],
                ],
              );
            },
          );
        },
      );

      group(
        'Given a new Claude chat named reviewer that still starts, your first message "Check the tests." waiting for it, and a planner\'s message "Look at the parser." behind it,',
        () {
          late PauseWorld world;
          late AgentView planner;
          late AgentView reviewer;

          /// The lines the planner is owed now.
          List<String> owed(PauseWorld world) => [
            for (final line in NotSentLines(
              world.agents,
            ).owedTo(planner.chatId))
              line.line,
          ];

          setUp(() async {
            world = await PauseWorld.start(builder);
            planner = await world.launch();
            await world.status(planner.id, 'idle');
            reviewer = await world.launch(task: 'Check the tests.');
            await world.agents.rename(reviewer.chatId, 'reviewer');
            await world.agents.sendToChat(
              reviewer.chatId,
              'Look at the parser.',
              caller: planner.id,
            );
          });

          test(
            'when the reviewer\'s agent crashes, '
            'then the planner is owed one line saying so, and the chat shows yours alone Not sent.',
            () async {
              final told = NotSentLines(world.agents).owed.first;
              world.terminals.exit(reviewer.id, exitCode: 1);
              await untilDone(told, 'the planner owed a line');

              expect(
                [owed(world), shownIn(world, reviewer.chatId)],
                [
                  [
                    'your message to reviewer didn\'t go in, its agent ended: '
                        '"Look at the parser."',
                  ],
                  [('Check the tests.', 'its agent ended')],
                ],
              );
            },
          );

          test(
            'when the reviewer\'s agent crashes, the planner is told, and the server restarts, '
            'then the planner is owed no line.',
            () async {
              final lines = NotSentLines(world.agents);
              final told = lines.owed.first;
              world.terminals.exit(reviewer.id, exitCode: 1);
              await untilDone(told, 'the planner owed a line');
              await lines.given([
                for (final line in lines.owedTo(planner.chatId)) line.id,
              ]);
              final after = await restarted(builder, world);

              expect(owed(after), isEmpty);
            },
          );

          test(
            'when the planner\'s agent ends, and then the reviewer\'s crashes, '
            'then nobody is owed a line.',
            () async {
              await world.agents.stop(planner.id);
              await until(
                () => world.stateOf(planner.chatId).endedAt != null,
                what: 'the planner ended',
              );
              world.terminals.exit(reviewer.id, exitCode: 1);
              await until(
                () => shownIn(world, reviewer.chatId).length == 1,
                what: 'its message gone',
              );
              await notSentIn(world, reviewer.chatId);

              expect(owed(world), isEmpty);
            },
          );
        },
      );
    },
  );
}
