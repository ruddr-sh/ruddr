import 'dart:io';

import 'package:ruddr_client/text_way.dart';
import 'package:ruddr_server/src/agents/agent_machine.dart' show ResumeCause;
import 'package:ruddr_server/src/agents/launch_recipe.dart';
import 'package:ruddr_server/src/agents/taught_skills.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/machine/subscriptions.dart';
import 'package:test/test.dart';

import '../agents/support/outside_homes.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../machine/support/subscriptions.dart';
import '../team/support/team_support.dart' show teamRoles;
import '../transcripts/support/fixtures.dart';
import 'support/compaction_world.dart'
    show claudePrompt, claudeReply, claudeTurnEnd;
import 'support/handover_fixtures.dart';
import 'support/pause_world.dart';
import 'support/pick_fixtures.dart';
import 'support/relaunch_fixtures.dart';

/// A session with nothing in it is begun again, a new one, never resumed
/// (S770; the coordinator's 2026-12-25: a reviewer its role had started
/// fresh, moved to another subscription before its first message, never
/// came back). What a Start fresh left stays left (S218), and Undo brings
/// it back.
void main() {
  withServerpod(
    'A session with nothing in it',
    (builder, _) {
      /// The services, reading Claude's sessions in scratch homes of their
      /// own (mechanics only).
      Future<PauseWorld> started({
        Subscriptions? subscriptions,
        String? credentials,
        Duration sessionWithin = const Duration(minutes: 1),
      }) async => PauseWorld.start(
        builder,
        outside: (await OutsideHomes.create()).sessions,
        subscriptions: subscriptions,
        credentials: credentials,
        sessionWithin: sessionWithin,
      );

      /// The session chat [chatId]'s latest launch resumed; null for one it
      /// began anew.
      String? resumedBy(PauseWorld world, int chatId) => LaunchRecipe.resumedIn(
        AgentKind.claude,
        world.runsOf(chatId).last,
      );

      /// Chat [chatId]'s fresh Claude names its session [session] at its
      /// start, as Claude does, with no file of it, and rests.
      Future<void> namesEmpty(
        PauseWorld world,
        int chatId,
        String session,
      ) async {
        final agent = world.agentOf(chatId)!;
        await world.labelSession(
          agent.id,
          sessionId: session,
          path: '${(await scratchFolder()).path}/$session.jsonl',
        );
        await world.status(agent.id, 'idle');
      }

      /// Pauses chat [chatId]'s agent, at rest, until it's paused.
      Future<void> paused(PauseWorld world, int chatId) async {
        await world.pauses.pause(chatId);
        await until(
          () => world.stateOf(chatId).pausedAt != null,
          what: 'chat $chatId paused',
        );
      }

      group(
        'Given a paused Claude chat on Main whose session "s770-whole" holds its turns, resumed as a unit waits, started fresh by its role, and moved to Second, picked before its fresh session "s770-empty" was named,',
        () {
          late PauseWorld world;
          late int chatId;
          late int second;

          setUp(() async {
            final subscriptions = await keptSubscriptions(builder);
            second = (await subscriptions.add('Second', 'second-made-up')).id!;
            world = await started(
              subscriptions: subscriptions,
              credentials: '${(await scratchFolder()).path}/credentials',
            );
            final whole = await claudeIn(
              world,
              session: 's770-whole',
              state: 'idle',
            );
            chatId = whole.chatId;
            final path = transcriptOf(world, whole);
            await paused(world, chatId);
            await world.agents.resume(chatId, why: ResumeCause.unit);
            final back = world.agentOf(chatId)!;
            await world.labelSession(
              back.id,
              sessionId: 's770-whole',
              path: path,
              source: 'resume',
            );
            await world.status(back.id, 'idle');
            await world.agents.startFreshByRole(chatId);
            await world.agents.pickSubscription(
              chatId,
              second,
              by: 'coordinator',
            );
          });

          test(
            'when that session is named, with nothing in it, and the move goes, '
            'then it begins a new session on Second, and resumes none.',
            () async {
              await namesEmpty(world, chatId, 's770-empty');
              await until(
                () => world.runsOf(chatId).length == 4,
                what: 'its launch on Second',
              );

              expect(
                (
                  resumedBy(world, chatId),
                  world.agents.chat(chatId)!.subscriptionId,
                ),
                (null, second),
              );
            },
          );

          test(
            'when the move\'s program ends before its first message, and so does the next one\'s, resumed, '
            'then the third begins a new session too.',
            () async {
              await namesEmpty(world, chatId, 's770-empty');
              await until(
                () => world.runsOf(chatId).length == 4,
                what: 'its launch on Second',
              );
              for (var ended = 0; ended < 2; ended++) {
                await until(
                  () => world.agentOf(chatId)?.live ?? false,
                  what: 'its new terminal',
                );
                world.terminals.exit(world.agentOf(chatId)!.id);
                await until(
                  () => world.agents.endedComingBack(chatId),
                  what: 'its end',
                );
                await world.agents.resume(chatId);
              }

              expect(
                (world.runsOf(chatId).length, resumedBy(world, chatId)),
                (6, null),
              );
            },
          );
        },
      );

      group(
        'Given a Claude chat that left session "s770-left" for a fresh one, "s770-pc", named with nothing in it, as its PC stopped,',
        () {
          late PauseWorld before;
          late int chatId;

          setUp(() async {
            before = await started();
            final left = await claudeIn(
              before,
              session: 's770-left',
              state: 'idle',
            );
            chatId = left.chatId;
            await before.agents.startFresh(chatId);
            await namesEmpty(before, chatId, 's770-pc');
            await before.close();
            before.terminals.finishedAway(
              before.agentOf(chatId)!.id,
              reason: 'stopped_by_restart',
            );
          });

          test(
            'when the PC is back and you send it "Go on", '
            'then it begins a new session, and resumes neither.',
            () async {
              final after = await PauseWorld.start(
                builder,
                core: before.core,
                terminals: before.terminals,
                outside: (await OutsideHomes.create()).sessions,
              );
              await until(
                () => after.stateOf(chatId).pausedAt != null,
                what: 'its chat paused with its PC',
              );
              await after.agents.sendToChat(chatId, 'Go on');
              await until(
                () => after.runsOf(chatId).length == 3,
                what: 'its launch for your message',
              );

              expect(resumedBy(after, chatId), null);
            },
          );
        },
      );

      group(
        'Given a Codex chat that left session "s770-codex-left" for a fresh one, at rest with no message as its PC stopped,',
        () {
          late PauseWorld after;
          late int chatId;

          setUp(() async {
            final before = await started();
            final left = await codexIn(
              before,
              session: 's770-codex-left',
              state: 'idle',
            );
            chatId = left.chatId;
            await before.agents.startFresh(chatId);
            await before.status(before.agentOf(chatId)!.id, 'idle');
            await before.close();
            before.terminals.restartedPc();
            after = await PauseWorld.start(
              builder,
              core: before.core,
              terminals: before.terminals,
              outside: (await OutsideHomes.create()).sessions,
            );
          });

          test(
            'when the PC is back, and you resume it, '
            'then it was paused with its PC, and begins a new session.',
            () async {
              await until(
                () => after.stateOf(chatId).pausedAt != null,
                what: 'its chat paused with its PC',
              );
              await after.agents.resume(chatId);

              expect(
                (
                  after.runsOf(chatId).length,
                  LaunchRecipe.resumedIn(
                    AgentKind.codex,
                    after.runsOf(chatId).last,
                  ),
                ),
                (3, null),
              );
            },
          );
        },
      );

      group(
        'Given a Claude chat on session "s770-first", which held its turns, started fresh twice with nothing said between, its fresh sessions "s770-second" and "s770-third",',
        () {
          late PauseWorld world;
          late int chatId;

          setUp(() async {
            world = await started();
            final first = await claudeIn(
              world,
              session: 's770-first',
              state: 'idle',
            );
            chatId = first.chatId;
            await world.agents.startFresh(chatId);
            await namesEmpty(world, chatId, 's770-second');
            await world.agents.startFresh(chatId);
            await namesEmpty(world, chatId, 's770-third');
          });

          group('when its last fresh start is undone,', () {
            setUp(() => world.agents.undoFresh(chatId));

            test(
              'then it resumes "s770-first", the last with something in it.',
              () {
                expect(resumedBy(world, chatId), 's770-first');
              },
            );

            test('then neither fresh start\'s line is left in its chat.', () {
              expect(world.agents.freshLinesOf(chatId), isEmpty);
            });
          });

          test(
            'when its last fresh start is undone, its program ends before it is in, and you send it "Go on", '
            'then it resumes "s770-first" again.',
            () async {
              await world.agents.undoFresh(chatId);
              world.terminals.exit(world.agentOf(chatId)!.id);
              await until(
                () => world.agents.endedComingBack(chatId),
                what: 'its end',
              );
              final launched = world.runsOf(chatId).length;
              await world.agents.sendToChat(chatId, 'Go on');
              await until(
                () => world.runsOf(chatId).length > launched,
                what: 'its launch for your message',
              );

              expect(resumedBy(world, chatId), 's770-first');
            },
          );
        },
      );

      group(
        'Given a Claude chat its role started fresh, its session "s770-by-role" named with nothing in it, that you start fresh too, its session "s770-by-you",',
        () {
          late PauseWorld world;
          late int chatId;

          setUp(() async {
            world = await started();
            final whole = await claudeIn(
              world,
              session: 's770-before-role',
              state: 'idle',
            );
            chatId = whole.chatId;
            await world.agents.startFreshByRole(chatId);
            await namesEmpty(world, chatId, 's770-by-role');
            await world.agents.startFresh(chatId);
            await namesEmpty(world, chatId, 's770-by-you');
          });

          test(
            'when your start is undone, '
            'then it begins a new session, as yours left none with anything in it.',
            () async {
              await world.agents.undoFresh(chatId);

              expect(resumedBy(world, chatId), null);
            },
          );

          test(
            'when your start is undone, that session is named "s770-undone" with nothing in it, and it is paused and resumed, '
            'then it begins a new session again.',
            () async {
              await world.agents.undoFresh(chatId);
              await namesEmpty(world, chatId, 's770-undone');
              await paused(world, chatId);
              await world.agents.resume(chatId);

              expect(resumedBy(world, chatId), null);
            },
          );
        },
      );

      group(
        'Given a Claude chat that left session "s770-between" for a fresh one, "s770-once", named with nothing in it, whose resume\'s program ended before its first message, and its PC restarted since,',
        () {
          late PauseWorld after;
          late int chatId;

          setUp(() async {
            final before = await started();
            final left = await claudeIn(
              before,
              session: 's770-between',
              state: 'idle',
            );
            chatId = left.chatId;
            await before.agents.startFresh(chatId);
            await namesEmpty(before, chatId, 's770-once');
            await paused(before, chatId);
            await before.agents.resume(chatId);
            before.terminals.exit(before.agentOf(chatId)!.id);
            await until(
              () => before.agents.endedComingBack(chatId),
              what: 'its first end',
            );
            await before.close();
            after = await PauseWorld.start(
              builder,
              core: before.core,
              terminals: before.terminals,
              outside: (await OutsideHomes.create()).sessions,
            );
          });

          test(
            'when your message "Go on" resumes it, that program ends at once too, and "And now?" resumes it again, '
            'then it begins a new session, "And now?" alone waiting for it.',
            () async {
              await after.agents.sendToChat(chatId, 'Go on');
              await until(
                () => after.agentOf(chatId)?.live ?? false,
                what: 'its second terminal',
              );
              after.terminals.exit(after.agentOf(chatId)!.id);
              await until(
                () => after.agents.endedComingBack(chatId),
                what: 'its second end',
              );
              await after.agents.sendToChat(chatId, 'And now?');
              await until(
                () => after.runsOf(chatId).length == 5,
                what: 'its launch for your second message',
              );

              expect(
                (resumedBy(after, chatId), after.agents.waitingCount(chatId)),
                (null, 1),
              );
            },
          );
        },
      );

      group(
        'Given a Claude chat that left session "s770-earlier" for a fresh one, "s770-one", named as it started,',
        () {
          late PauseWorld world;
          late int chatId;
          late String earlierPath;
          late String path;

          setUp(() async {
            world = await started();
            final earlier = await claudeIn(
              world,
              session: 's770-earlier',
              state: 'idle',
            );
            chatId = earlier.chatId;
            earlierPath = transcriptOf(world, earlier);
            await world.agents.startFresh(chatId);
            final fresh = world.agentOf(chatId)!;
            path = '${(await scratchFolder()).path}/s770-one.jsonl';
            await world.labelSession(
              fresh.id,
              sessionId: 's770-one',
              path: path,
            );
            await world.status(fresh.id, 'idle');
          });

          test(
            'when one message goes into it, its turn ends, and it is paused and resumed, '
            'then it resumes "s770-one", its own from then on.',
            () async {
              final at = DateTime.now().toUtc();
              await writeLines(path, [
                claudePrompt('p1', 'Read the parser.', at),
                claudeReply('r1', 'Read.', at, tokens: 40000),
                claudeTurnEnd('e1', at),
              ]);
              await rowRead(
                world.list,
                chatId,
                (row) => row.lastTurnEndedAt == at,
              );
              await paused(world, chatId);
              await world.agents.resume(chatId);

              expect(resumedBy(world, chatId), 's770-one');
            },
          );

          test(
            'when it is stopped with nothing in it, and you send it "Go on", '
            'then it begins a new session, and never goes back to "s770-earlier".',
            () async {
              await world.agents.stop(world.agentOf(chatId)!.id);
              await until(
                () => world.stateOf(chatId).endedAt != null,
                what: 'its end',
              );
              await world.agents.sendToChat(chatId, 'Go on');
              await until(
                () => world.runsOf(chatId).length == 3,
                what: 'its launch for your message',
              );

              expect(resumedBy(world, chatId), null);
            },
          );

          test(
            'when its fresh start is undone, '
            'then it resumes "s770-earlier".',
            () async {
              await world.agents.undoFresh(chatId);

              expect(resumedBy(world, chatId), 's770-earlier');
            },
          );

          test(
            'when the file of "s770-earlier" goes, and its fresh start is undone, '
            'then it resumes "s770-earlier" still: one that held turns is never begun again unsaid.',
            () async {
              await File(earlierPath).delete();
              await world.agents.undoFresh(chatId);

              expect(resumedBy(world, chatId), 's770-earlier');
            },
          );
        },
      );

      test(
        'Given a Claude chat started fresh, its session "s770-unread" named with nothing in it, and a server that can\'t read Claude\'s sessions, '
        'when it is paused and resumed, '
        'then it resumes "s770-unread": what can\'t be told counts as holding something.',
        () async {
          final world = await PauseWorld.start(builder);
          final old = await claudeIn(
            world,
            session: 's770-before-unread',
            state: 'idle',
          );
          await world.agents.startFresh(old.chatId);
          await namesEmpty(world, old.chatId, 's770-unread');

          await paused(world, old.chatId);
          await world.agents.resume(old.chatId);

          expect(resumedBy(world, old.chatId), 's770-unread');
        },
      );

      group(
        'Given a chat moved to Codex from a Claude started fresh, its session "s770-unsaid" named with nothing in it, with Claude picked again,',
        () {
          late PauseWorld world;
          late int chatId;

          setUp(() async {
            world = await PauseWorld.start(
              builder,
              outside: (await OutsideHomes.create()).sessions,
              roles: await teamRoles(),
              models: await listing(handoverModels),
            );
            final whole = await claudeIn(
              world,
              session: 's770-said',
              state: 'idle',
            );
            chatId = whole.chatId;
            await world.agents.startFresh(chatId);
            await namesEmpty(world, chatId, 's770-unsaid');
            await moveTo(
              world,
              chatId,
              left: world.agentOf(chatId)!,
              kind: AgentKind.codex,
              message: 'First.',
              session: 's770-codex-moved',
              path: await newTranscript('s770-codex-moved'),
            );
            await world.agents.pickAgent(
              chatId,
              NextAgent(agentKind: AgentKind.claude),
            );
          });

          test(
            'when your message "Second." goes, '
            'then Claude begins a new session: it left nothing to go back to.',
            () async {
              final launched = world.runsOf(chatId).length;
              await world.agents.sendToChat(chatId, 'Second.');
              await until(
                () => world.runsOf(chatId).length > launched,
                what: 'Claude\'s launch',
              );

              expect(resumedBy(world, chatId), null);
            },
          );
        },
      );

      group(
        'Given a paused Claude chat whose session "s770-gone" held a turn, its file gone since,',
        () {
          late PauseWorld world;
          late int chatId;

          setUp(() async {
            world = await started();
            final agent = await claudeIn(
              world,
              session: 's770-gone',
              state: 'idle',
            );
            chatId = agent.chatId;
            final path = transcriptOf(world, agent);
            await paused(world, chatId);
            await File(path).delete();
          });

          test(
            'when you resume it, and its program ends with code 1 at once, '
            'then it resumed that session, and says that its file is missing.',
            () async {
              world.terminals.onRun = (address) =>
                  world.terminals.exit(address);
              await world.agents.resume(chatId);
              await until(
                () => world.agents.endedComingBack(chatId),
                what: 'its end',
              );

              expect(
                (
                  resumedBy(world, chatId),
                  await world.agents.whyNotBack(chatId),
                ),
                (
                  's770-gone',
                  'couldn\'t resume: its session\'s file is missing',
                ),
              );
            },
          );
        },
      );

      group(
        'Given a Codex chat that left session "s770-codex" for a fresh one, at rest with no message, so with no session named,',
        () {
          late PauseWorld world;
          late int chatId;

          /// The session its latest launch resumed, as Codex names it.
          String? codexResumed() => LaunchRecipe.resumedIn(
            AgentKind.codex,
            world.runsOf(chatId).last,
          );

          setUp(() async {
            world = await started(sessionWithin: Duration.zero);
            final old = await codexIn(
              world,
              session: 's770-codex',
              state: 'idle',
            );
            chatId = old.chatId;
            await world.agents.startFresh(chatId);
            await world.status(world.agentOf(chatId)!.id, 'idle');
          });

          test(
            'when it is stopped, and you send it "Go on", '
            'then it begins a new session, and never goes back to "s770-codex".',
            () async {
              await world.agents.stop(world.agentOf(chatId)!.id);
              await until(
                () => world.stateOf(chatId).endedAt != null,
                what: 'its end',
              );
              await world.agents.sendToChat(chatId, 'Go on');
              await until(
                () => world.runsOf(chatId).length == 3,
                what: 'its launch for your message',
              );

              expect(codexResumed(), null);
            },
          );

          test(
            'when it is paused, started fresh once more, stopped before its agent is in, and you send it "Go on", '
            'then it begins a new session.',
            () async {
              await paused(world, chatId);
              await world.agents.startFresh(chatId);
              await world.agents.stop(world.agentOf(chatId)!.id);
              await until(
                () => world.stateOf(chatId).endedAt != null,
                what: 'its end',
              );
              final launched = world.runsOf(chatId).length;
              await world.agents.sendToChat(chatId, 'Go on');
              await until(
                () => world.runsOf(chatId).length > launched,
                what: 'its launch for your message',
              );

              expect(codexResumed(), null);
            },
          );

          test(
            'when it is paused, no session named within its pause\'s wait, and resumed, '
            'then it begins a new session, and never goes back to "s770-codex".',
            () async {
              await paused(world, chatId);
              await world.agents.resume(chatId);

              expect(codexResumed(), null);
            },
          );

          test(
            'when it is paused, Ruddr\'s skills change, and it is resumed, '
            'then its chat holds the skills its new session was given.',
            () async {
              const skills = TaughtSkills(
                ruddr: '## ruddr: Team.\n\nUse ruddr.',
                quiet: '## quiet: Quiet.\n\nWork quietly.',
              );
              await paused(world, chatId);
              world.agents.taughtSkills = skills;
              await world.agents.resume(chatId);

              expect(
                world.chatOf(chatId).skillsHash,
                TaughtSkills.hashOf(
                  skills.textFor(quiet: true, way: TextWay.file),
                ),
              );
            },
          );

          test(
            'when it is paused, started fresh once more, and that one undone once it rests, '
            'then it resumes "s770-codex", the last it said anything in.',
            () async {
              await paused(world, chatId);
              await world.agents.startFresh(chatId);
              await world.status(world.agentOf(chatId)!.id, 'idle');
              await world.agents.undoFresh(chatId);

              expect(codexResumed(), 's770-codex');
            },
          );
        },
      );

      group(
        'Given a Codex chat on session "s770-codex-role" that its role started fresh, stopped with no message since, and that you started fresh too,',
        () {
          late PauseWorld world;
          late int chatId;

          setUp(() async {
            world = await started();
            final old = await codexIn(
              world,
              session: 's770-codex-role',
              state: 'idle',
            );
            chatId = old.chatId;
            await world.agents.startFreshByRole(chatId);
            await world.status(world.agentOf(chatId)!.id, 'idle');
            await world.agents.stop(world.agentOf(chatId)!.id);
            await until(
              () => world.stateOf(chatId).endedAt != null,
              what: 'its end',
            );
            await world.agents.startFresh(chatId);
            await world.status(world.agentOf(chatId)!.id, 'idle');
          });

          test(
            'when your start is undone, '
            'then it begins a new session: what its role left stays left (S125).',
            () async {
              await world.agents.undoFresh(chatId);

              expect(
                LaunchRecipe.resumedIn(
                  AgentKind.codex,
                  world.runsOf(chatId).last,
                ),
                null,
              );
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
