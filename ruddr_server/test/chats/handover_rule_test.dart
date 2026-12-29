import 'dart:async';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/adapter.dart' show resumeNote;
import 'package:test/test.dart';

import '../hc/support/fake_core.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../machine/support/given_accounts.dart';
import '../team/support/team_support.dart' show teamRoles, tokenOf;
import 'support/fake_clock.dart';
import 'support/handover_fixtures.dart';
import 'support/limit_world.dart';
import 'support/pause_world.dart';
import 'support/pick_fixtures.dart';
import 'support/relaunch_fixtures.dart';

/// What comes to a chat with another agent picked for it moves the chat
/// on that agent's yes alone, asked once, as it comes (S650; the
/// coordinator's ruling): a no, an error while asking, or a launch that
/// fails after a yes leaves what came to the chat's own agent, as with
/// none picked, the pick standing; your message refused goes back to its
/// box (other-agents.md, *A move that fails*). One table: your answer and
/// another agent's mail, by the state the chat stands in, with Codex
/// picked but not installed, its check unreadable, or its launch refused
/// by hc; another agent's mail to a chat its usage limit holds, beside
/// the same with none picked; your @ message; and one of each moving, as
/// before.
void main() {
  withServerpod(
    'A move to the agent picked, asked as what comes comes',
    rollbackDatabase: RollbackDatabase.disabled,
    (builder, _) {
      /// The watch line that your answer A, "Go left.", to Claude's "Which
      /// way?" types into an agent.
      const answerLine =
          '<ruddr-watch>\n'
          'way/p1 answer n1: A · “Go left.” · '
          'ruddr decision settle way/p1 A\n'
          '</ruddr-watch>';

      /// A new world with Claude in a chat on session [session], hc saying
      /// [state], its question "Which way?" open, and Codex picked to take
      /// it over on terra · high. Returns the world, Claude and the
      /// question's id (mechanics only).
      Future<(PauseWorld, AgentView, int)> claudeAsking(
        String session, {
        required String state,
      }) async {
        final world = await PauseWorld.start(
          builder,
          roles: await teamRoles(),
          models: await listing(handoverModels),
          decisions: true,
        );
        final claude = await claudeIn(world, session: session, state: state);
        await world.decisions!.open(
          tokenOf(world.core, claude.chatId),
          topic: 'way',
          kind: DecisionKind.one,
          waits: true,
          markdown: '# Which way?\n## A. Left {rec}\n## B. Right',
        );
        final question = (await Decision.db.find(
          builder.build(),
          where: (t) => t.chatId.equals(claude.chatId),
        )).single.id!;
        await world.agents.pickAgent(
          claude.chatId,
          NextAgent(
            agentKind: AgentKind.codex,
            runsOn: RunsOn(model: 'terra', effort: 'high'),
          ),
        );
        return (world, claude, question);
      }

      /// Codex, as [world]'s version read says, isn't installed.
      void codexNotInstalled(PauseWorld world) =>
          world.agents.installedVersion = (kind) =>
              kind == AgentKind.codex ? null : '2.1.330';

      /// [world]'s version read fails for Codex, as a list that can't be
      /// read does.
      void codexUnreadable(PauseWorld world) =>
          world.agents.installedVersion = (kind) => kind == AgentKind.codex
          ? throw StateError('no version list')
          : '2.1.330';

      /// hc refuses every run of Codex in [world], "no room for it".
      void codexRunsRefused(PauseWorld world) {
        final answer = world.core.onCall;
        world.core.onCall = (method, params) =>
            method == 'terminal.run' &&
                (params['argv'] as List?)?.contains('codex') == true
            ? throw FakeHcError('refused', 'no room for it')
            : answer(method, params);
      }

      /// Whether [world] asked hc to run Codex for chat [chatId].
      bool codexAsked(PauseWorld world, int chatId) =>
          world.runsOf(chatId).any((argv) => argv.contains('codex'));

      /// Your answer A, "Go left.", to [question].
      Future<void> answerLeft(PauseWorld world, int question) =>
          world.decisions!.answer(
            question,
            version: 1,
            options: ['A'],
            note: 'Go left.',
          );

      /// Another agent's mail [text] to chat [chatId], sent from an agent
      /// launched for it, whose terminal it gives.
      Future<String> mail(PauseWorld world, int chatId, String text) async {
        final other = await world.launch();
        await world.agents.sendToChat(chatId, text, caller: other.id);
        return other.id;
      }

      /// Holds hc's answer to `terminal.kill` until [release] completes, so
      /// a pause stands at its mark.
      void holdKills(PauseWorld world, Future<void> release) {
        final answer = world.core.onCall;
        world.core.onCall = (method, params) => method == 'terminal.kill'
            ? release.then((_) => answer(method, params))
            : answer(method, params);
      }

      /// Claude, [claude], typed something once it's back on its session:
      /// its resumed agent, reported ready.
      Future<AgentView> backTyped(PauseWorld world, AgentView claude) async {
        final back = await world.readyResumed(claude);
        await until(
          () => world.typedInto(back.id).isNotEmpty,
          what: 'Claude\'s typing once it\'s back',
        );
        return back;
      }

      group(
        'Given Claude idle after a turn on session "s650-t1", its question "Which way?" open, and Codex picked to take it over,',
        () {
          late PauseWorld world;
          late AgentView claude;
          late int question;

          setUp(() async {
            (world, claude, question) = await claudeAsking(
              's650-t1',
              state: 'idle',
            );
          });

          test(
            'when you answer it A, "Go left.", '
            'then Codex comes in on its own session and is typed your answer, as before.',
            () async {
              await answerLeft(world, question);
              final codex = await movedAgentIn(
                world,
                claude.chatId,
                left: claude,
                session: 's650-t1-codex',
                path: await newTranscript('s650-t1-codex'),
              );
              await until(
                () => world.typedInto(codex.id).isNotEmpty,
                what: 'Codex\'s first message',
              );

              expect(
                [
                  world.chatOf(claude.chatId).agentKind,
                  world.typedInto(codex.id).last,
                ],
                [AgentKind.codex, endsWith(answerLine)],
              );
            },
          );

          test(
            'when another agent\'s mail "The release is cut." comes, '
            'then Codex comes in on its own session and is typed it, as before.',
            () async {
              final other = await mail(
                world,
                claude.chatId,
                'The release is cut.',
              );
              final codex = await movedAgentIn(
                world,
                claude.chatId,
                left: claude,
                session: 's650-t1-mail',
                path: await newTranscript('s650-t1-mail'),
              );
              await until(
                () => world.typedInto(codex.id).isNotEmpty,
                what: 'Codex\'s first message',
              );

              expect(
                [
                  world.chatOf(claude.chatId).agentKind,
                  world.typedInto(codex.id).last,
                ],
                [
                  AgentKind.codex,
                  allOf(
                    startsWith('<hc from="$other">'),
                    endsWith('The release is cut.</hc>'),
                  ),
                ],
              );
            },
          );

          group('but not installed here,', () {
            setUp(() => codexNotInstalled(world));

            test(
              'when you answer it A, "Go left.", '
              'then Claude is typed your answer, Codex never asked for, as with none picked.',
              () async {
                await answerLeft(world, question);
                await until(
                  () => world.typedInto(claude.id).isNotEmpty,
                  what: 'Claude typed your answer',
                );

                expect(
                  [
                    codexAsked(world, claude.chatId),
                    world.typedInto(claude.id),
                  ],
                  [
                    false,
                    [answerLine],
                  ],
                );
              },
            );

            test(
              'when another agent\'s mail "The release is cut." comes, '
              'then Claude is typed it, Codex never asked for, as with none picked.',
              () async {
                final other = await mail(
                  world,
                  claude.chatId,
                  'The release is cut.',
                );
                await until(
                  () => world.typedInto(claude.id).isNotEmpty,
                  what: 'Claude typed the mail',
                );

                expect(
                  [
                    codexAsked(world, claude.chatId),
                    world.typedInto(claude.id),
                  ],
                  [
                    false,
                    ['<hc from="$other">The release is cut.</hc>'],
                  ],
                );
              },
            );
          });

          group('whose check can\'t be read,', () {
            setUp(() => codexUnreadable(world));

            test(
              'when you answer it A, "Go left.", '
              'then Claude is typed your answer, Codex never asked for, as with none picked.',
              () async {
                await answerLeft(world, question);
                await until(
                  () => world.typedInto(claude.id).isNotEmpty,
                  what: 'Claude typed your answer',
                );

                expect(
                  [
                    codexAsked(world, claude.chatId),
                    world.typedInto(claude.id),
                  ],
                  [
                    false,
                    [answerLine],
                  ],
                );
              },
            );

            test(
              'when another agent\'s mail "The release is cut." comes, '
              'then Claude is typed it, Codex never asked for, as with none picked.',
              () async {
                final other = await mail(
                  world,
                  claude.chatId,
                  'The release is cut.',
                );
                await until(
                  () => world.typedInto(claude.id).isNotEmpty,
                  what: 'Claude typed the mail',
                );

                expect(
                  [
                    codexAsked(world, claude.chatId),
                    world.typedInto(claude.id),
                  ],
                  [
                    false,
                    ['<hc from="$other">The release is cut.</hc>'],
                  ],
                );
              },
            );
          });

          group('whose run hc refuses,', () {
            setUp(() => codexRunsRefused(world));

            test(
              'when you answer it A, "Go left.", '
              'then Claude, back on its session "s650-t1" once Codex\'s run is refused, is typed your answer.',
              () async {
                await answerLeft(world, question);
                final back = await backTyped(world, claude);

                expect(
                  [
                    codexAsked(world, claude.chatId),
                    world.runsOf(claude.chatId).last,
                    world.typedInto(back.id),
                  ],
                  [
                    true,
                    allOf(contains('claude'), contains('s650-t1')),
                    [answerLine],
                  ],
                );
              },
            );

            test(
              'when another agent\'s mail "The release is cut." comes, '
              'then Claude, back on its session "s650-t1" once Codex\'s run is refused, is typed it.',
              () async {
                final other = await mail(
                  world,
                  claude.chatId,
                  'The release is cut.',
                );
                final back = await backTyped(world, claude);

                expect(
                  [
                    codexAsked(world, claude.chatId),
                    world.runsOf(claude.chatId).last,
                    world.typedInto(back.id),
                  ],
                  [
                    true,
                    allOf(contains('claude'), contains('s650-t1')),
                    ['<hc from="$other">The release is cut.</hc>'],
                  ],
                );
              },
            );
          });
        },
      );

      group(
        'Given Claude at work on a turn on session "s650-t2", its question "Which way?" open, and Codex picked to take it over,',
        () {
          late PauseWorld world;
          late AgentView claude;
          late int question;

          setUp(() async {
            (world, claude, question) = await claudeAsking(
              's650-t2',
              state: 'working',
            );
          });

          group('but not installed here,', () {
            setUp(() => codexNotInstalled(world));

            test(
              'when you answer it A, "Go left.", '
              'then Claude is typed your answer as it works, Codex never asked for, as with none picked.',
              () async {
                await answerLeft(world, question);
                await until(
                  () => world.typedInto(claude.id).isNotEmpty,
                  what: 'Claude typed your answer',
                );

                expect(
                  [
                    codexAsked(world, claude.chatId),
                    world.typedInto(claude.id),
                  ],
                  [
                    false,
                    [answerLine],
                  ],
                );
              },
            );

            test(
              'when another agent\'s mail "The release is cut." comes, '
              'then Claude is typed it as it works, Codex never asked for, as with none picked.',
              () async {
                final other = await mail(
                  world,
                  claude.chatId,
                  'The release is cut.',
                );
                await until(
                  () => world.typedInto(claude.id).isNotEmpty,
                  what: 'Claude typed the mail',
                );

                expect(
                  [
                    codexAsked(world, claude.chatId),
                    world.typedInto(claude.id),
                  ],
                  [
                    false,
                    ['<hc from="$other">The release is cut.</hc>'],
                  ],
                );
              },
            );
          });

          group('whose check can\'t be read,', () {
            setUp(() => codexUnreadable(world));

            test(
              'when you answer it A, "Go left.", '
              'then Claude is typed your answer as it works, Codex never asked for, as with none picked.',
              () async {
                await answerLeft(world, question);
                await until(
                  () => world.typedInto(claude.id).isNotEmpty,
                  what: 'Claude typed your answer',
                );

                expect(
                  [
                    codexAsked(world, claude.chatId),
                    world.typedInto(claude.id),
                  ],
                  [
                    false,
                    [answerLine],
                  ],
                );
              },
            );

            test(
              'when another agent\'s mail "The release is cut." comes, '
              'then Claude is typed it as it works, Codex never asked for, as with none picked.',
              () async {
                final other = await mail(
                  world,
                  claude.chatId,
                  'The release is cut.',
                );
                await until(
                  () => world.typedInto(claude.id).isNotEmpty,
                  what: 'Claude typed the mail',
                );

                expect(
                  [
                    codexAsked(world, claude.chatId),
                    world.typedInto(claude.id),
                  ],
                  [
                    false,
                    ['<hc from="$other">The release is cut.</hc>'],
                  ],
                );
              },
            );
          });

          group('whose run hc refuses,', () {
            setUp(() => codexRunsRefused(world));

            test(
              'when you answer it A, "Go left.", and Claude\'s turn ends, '
              'then Claude, back on its session "s650-t2" once Codex\'s run is refused, is typed your answer.',
              () async {
                await answerLeft(world, question);
                await world.status(claude.id, 'idle');
                final back = await backTyped(world, claude);

                expect(
                  [
                    codexAsked(world, claude.chatId),
                    world.runsOf(claude.chatId).last,
                    world.typedInto(back.id),
                  ],
                  [
                    true,
                    allOf(contains('claude'), contains('s650-t2')),
                    [answerLine],
                  ],
                );
              },
            );

            test(
              'when another agent\'s mail "The release is cut." comes, and Claude\'s turn ends, '
              'then Claude, back on its session "s650-t2" once Codex\'s run is refused, is typed it.',
              () async {
                final other = await mail(
                  world,
                  claude.chatId,
                  'The release is cut.',
                );
                await world.status(claude.id, 'idle');
                final back = await backTyped(world, claude);

                expect(
                  [
                    codexAsked(world, claude.chatId),
                    world.runsOf(claude.chatId).last,
                    world.typedInto(back.id),
                  ],
                  [
                    true,
                    allOf(contains('claude'), contains('s650-t2')),
                    ['<hc from="$other">The release is cut.</hc>'],
                  ],
                );
              },
            );
          });
        },
      );

      group(
        'Given Claude paused after a turn on session "s650-t3", its question "Which way?" open, and Codex picked to take it over,',
        () {
          late PauseWorld world;
          late AgentView claude;
          late int question;

          setUp(() async {
            (world, claude, question) = await claudeAsking(
              's650-t3',
              state: 'idle',
            );
            await world.pauses.pause(claude.chatId);
          });

          group('but not installed here,', () {
            setUp(() => codexNotInstalled(world));

            test(
              'when you answer it A, "Go left.", '
              'then Claude resumes its session "s650-t3" for it and is typed your answer, Codex never asked for, as with none picked.',
              () async {
                await answerLeft(world, question);
                final back = await backTyped(world, claude);

                expect(
                  [
                    codexAsked(world, claude.chatId),
                    world.runsOf(claude.chatId).last,
                    world.typedInto(back.id),
                  ],
                  [
                    false,
                    allOf(contains('claude'), contains('s650-t3')),
                    [answerLine],
                  ],
                );
              },
            );

            test(
              'when another agent\'s mail "The release is cut." comes, '
              'then Claude resumes its session "s650-t3" for it and is typed it, Codex never asked for, as with none picked.',
              () async {
                final other = await mail(
                  world,
                  claude.chatId,
                  'The release is cut.',
                );
                final back = await backTyped(world, claude);

                expect(
                  [
                    codexAsked(world, claude.chatId),
                    world.runsOf(claude.chatId).last,
                    world.typedInto(back.id),
                  ],
                  [
                    false,
                    allOf(contains('claude'), contains('s650-t3')),
                    ['<hc from="$other">The release is cut.</hc>'],
                  ],
                );
              },
            );
          });

          group('whose check can\'t be read,', () {
            setUp(() => codexUnreadable(world));

            test(
              'when you answer it A, "Go left.", '
              'then Claude resumes its session "s650-t3" for it and is typed your answer, Codex never asked for, as with none picked.',
              () async {
                await answerLeft(world, question);
                final back = await backTyped(world, claude);

                expect(
                  [
                    codexAsked(world, claude.chatId),
                    world.runsOf(claude.chatId).last,
                    world.typedInto(back.id),
                  ],
                  [
                    false,
                    allOf(contains('claude'), contains('s650-t3')),
                    [answerLine],
                  ],
                );
              },
            );

            test(
              'when another agent\'s mail "The release is cut." comes, '
              'then Claude resumes its session "s650-t3" for it and is typed it, Codex never asked for, as with none picked.',
              () async {
                final other = await mail(
                  world,
                  claude.chatId,
                  'The release is cut.',
                );
                final back = await backTyped(world, claude);

                expect(
                  [
                    codexAsked(world, claude.chatId),
                    world.runsOf(claude.chatId).last,
                    world.typedInto(back.id),
                  ],
                  [
                    false,
                    allOf(contains('claude'), contains('s650-t3')),
                    ['<hc from="$other">The release is cut.</hc>'],
                  ],
                );
              },
            );
          });

          group('whose run hc refuses,', () {
            setUp(() => codexRunsRefused(world));

            test(
              'when you answer it A, "Go left.", '
              'then Claude, once Codex\'s run is refused, resumes its session "s650-t3" for it and is typed your answer, as it would with none picked (the coordinator\'s ruling, point 5).',
              () async {
                await answerLeft(world, question);
                final back = await backTyped(world, claude);

                expect(
                  [
                    codexAsked(world, claude.chatId),
                    world.runsOf(claude.chatId).last,
                    world.typedInto(back.id),
                  ],
                  [
                    true,
                    allOf(contains('claude'), contains('s650-t3')),
                    [answerLine],
                  ],
                );
              },
            );

            test(
              'when another agent\'s mail "The release is cut." comes, '
              'then Claude, once Codex\'s run is refused, resumes its session "s650-t3" for it and is typed it, as it would with none picked (the coordinator\'s ruling, point 5).',
              () async {
                final other = await mail(
                  world,
                  claude.chatId,
                  'The release is cut.',
                );
                final back = await backTyped(world, claude);

                expect(
                  [
                    codexAsked(world, claude.chatId),
                    world.runsOf(claude.chatId).last,
                    world.typedInto(back.id),
                  ],
                  [
                    true,
                    allOf(contains('claude'), contains('s650-t3')),
                    ['<hc from="$other">The release is cut.</hc>'],
                  ],
                );
              },
            );
          });
        },
      );

      group(
        'Given Claude idle after a turn on session "s650-t4", its question "Which way?" open, Codex picked to take it over, and its pause at its mark, its terminal\'s end held,',
        () {
          late PauseWorld world;
          late AgentView claude;
          late int question;
          late Completer<void> release;

          setUp(() async {
            (world, claude, question) = await claudeAsking(
              's650-t4',
              state: 'idle',
            );
            release = Completer<void>();
            addTearDown(() {
              if (!release.isCompleted) release.complete();
            });
            holdKills(world, release.future);
            unawaited(
              world.pauses
                  .pause(claude.chatId)
                  .then<void>((_) {}, onError: (Object _) {}),
            );
            await until(
              () => world.stateOf(claude.chatId).pausing,
              what: 'Claude\'s pause at its mark',
            );
          });

          group('but not installed here,', () {
            setUp(() => codexNotInstalled(world));

            test(
              'when you answer it A, "Go left.", and its terminal ends, '
              'then Claude resumes its session "s650-t4" once paused and is typed your answer, Codex never asked for, as with none picked.',
              () async {
                await answerLeft(world, question);
                release.complete();
                final back = await backTyped(world, claude);

                expect(
                  [
                    codexAsked(world, claude.chatId),
                    world.runsOf(claude.chatId).last,
                    world.typedInto(back.id),
                  ],
                  [
                    false,
                    allOf(contains('claude'), contains('s650-t4')),
                    [answerLine],
                  ],
                );
              },
            );

            test(
              'when another agent\'s mail "The release is cut." comes, and its terminal ends, '
              'then Claude stays paused, the mail held for it, Codex never asked for, as with none picked.',
              () async {
                await mail(
                  world,
                  claude.chatId,
                  'The release is cut.',
                );
                release.complete();
                await until(
                  () => world.stateOf(claude.chatId).pausedAt != null,
                  what: 'Claude paused',
                );

                expect(
                  [
                    codexAsked(world, claude.chatId),
                    world.agentOf(claude.chatId),
                    [
                      for (final held in world.agents.heldOf(claude.chatId))
                        held.text,
                    ],
                  ],
                  [
                    false,
                    isNull,
                    ['The release is cut.'],
                  ],
                );
              },
            );
          });

          group('whose check can\'t be read,', () {
            setUp(() => codexUnreadable(world));

            test(
              'when you answer it A, "Go left.", and its terminal ends, '
              'then Claude resumes its session "s650-t4" once paused and is typed your answer, Codex never asked for, as with none picked.',
              () async {
                await answerLeft(world, question);
                release.complete();
                final back = await backTyped(world, claude);

                expect(
                  [
                    codexAsked(world, claude.chatId),
                    world.runsOf(claude.chatId).last,
                    world.typedInto(back.id),
                  ],
                  [
                    false,
                    allOf(contains('claude'), contains('s650-t4')),
                    [answerLine],
                  ],
                );
              },
            );

            test(
              'when another agent\'s mail "The release is cut." comes, and its terminal ends, '
              'then Claude stays paused, the mail held for it, Codex never asked for, as with none picked.',
              () async {
                await mail(
                  world,
                  claude.chatId,
                  'The release is cut.',
                );
                release.complete();
                await until(
                  () => world.stateOf(claude.chatId).pausedAt != null,
                  what: 'Claude paused',
                );

                expect(
                  [
                    codexAsked(world, claude.chatId),
                    world.agentOf(claude.chatId),
                    [
                      for (final held in world.agents.heldOf(claude.chatId))
                        held.text,
                    ],
                  ],
                  [
                    false,
                    isNull,
                    ['The release is cut.'],
                  ],
                );
              },
            );
          });

          group('whose run hc refuses,', () {
            setUp(() => codexRunsRefused(world));

            test(
              'when you answer it A, "Go left.", and its terminal ends, '
              'then Claude, once Codex\'s run is refused, resumes its session "s650-t4" and is typed your answer.',
              () async {
                await answerLeft(world, question);
                release.complete();
                final back = await backTyped(world, claude);

                expect(
                  [
                    codexAsked(world, claude.chatId),
                    world.runsOf(claude.chatId).last,
                    world.typedInto(back.id),
                  ],
                  [
                    true,
                    allOf(contains('claude'), contains('s650-t4')),
                    [answerLine],
                  ],
                );
              },
            );

            test(
              'when another agent\'s mail "The release is cut." comes, and its terminal ends, '
              'then Claude stays paused, the mail held for it, Codex never asked for, as another agent\'s mail wakes no pause it marked.',
              () async {
                await mail(
                  world,
                  claude.chatId,
                  'The release is cut.',
                );
                release.complete();
                await until(
                  () => world.stateOf(claude.chatId).pausedAt != null,
                  what: 'Claude paused',
                );

                expect(
                  [
                    codexAsked(world, claude.chatId),
                    world.agentOf(claude.chatId),
                    [
                      for (final held in world.agents.heldOf(claude.chatId))
                        held.text,
                    ],
                  ],
                  [
                    false,
                    isNull,
                    ['The release is cut.'],
                  ],
                );
              },
            );
          });
        },
      );

      group(
        'Given Claude stopped after a turn on session "s650-t5", so it ended, its question "Which way?" open, and Codex picked to take it over,',
        () {
          late PauseWorld world;
          late AgentView claude;
          late int question;

          setUp(() async {
            (world, claude, question) = await claudeAsking(
              's650-t5',
              state: 'idle',
            );
            await world.transcripts.transcriptsOf(claude.chatId);
            await world.agents.stop(claude.id);
            await until(
              () => world.stateOf(claude.chatId).endedAt != null,
              what: 'Claude\'s chat ended',
            );
          });

          group('but not installed here,', () {
            setUp(() => codexNotInstalled(world));

            test(
              'when you answer it A, "Go left.", '
              'then Claude resumes its session "s650-t5" for it and is typed your answer, Codex never asked for, as with none picked.',
              () async {
                await answerLeft(world, question);
                final back = await backTyped(world, claude);

                expect(
                  [
                    codexAsked(world, claude.chatId),
                    world.runsOf(claude.chatId).last,
                    world.typedInto(back.id),
                  ],
                  [
                    false,
                    allOf(contains('claude'), contains('s650-t5')),
                    [answerLine],
                  ],
                );
              },
            );

            test(
              'when another agent\'s mail "The release is cut." comes, '
              'then it\'s refused, as no agent runs, Codex never asked for, as with none picked.',
              () async {
                Object? refused;
                try {
                  await mail(world, claude.chatId, 'The release is cut.');
                } on AgentException catch (error) {
                  refused = error.kind;
                }

                expect(
                  [codexAsked(world, claude.chatId), refused],
                  [false, AgentErrorKind.stopped],
                );
              },
            );
          });

          group('whose check can\'t be read,', () {
            setUp(() => codexUnreadable(world));

            test(
              'when you answer it A, "Go left.", '
              'then Claude resumes its session "s650-t5" for it and is typed your answer, Codex never asked for, as with none picked.',
              () async {
                await answerLeft(world, question);
                final back = await backTyped(world, claude);

                expect(
                  [
                    codexAsked(world, claude.chatId),
                    world.runsOf(claude.chatId).last,
                    world.typedInto(back.id),
                  ],
                  [
                    false,
                    allOf(contains('claude'), contains('s650-t5')),
                    [answerLine],
                  ],
                );
              },
            );

            test(
              'when another agent\'s mail "The release is cut." comes, '
              'then it\'s refused, as no agent runs, Codex never asked for, as with none picked.',
              () async {
                Object? refused;
                try {
                  await mail(world, claude.chatId, 'The release is cut.');
                } on AgentException catch (error) {
                  refused = error.kind;
                }

                expect(
                  [codexAsked(world, claude.chatId), refused],
                  [false, AgentErrorKind.stopped],
                );
              },
            );
          });

          group('whose run hc refuses,', () {
            setUp(() => codexRunsRefused(world));

            test(
              'when you answer it A, "Go left.", '
              'then Claude, once Codex\'s run is refused, resumes its session "s650-t5" for it and is typed your answer, as it would with none picked (the coordinator\'s ruling, point 5).',
              () async {
                await answerLeft(world, question);
                final back = await backTyped(world, claude);

                expect(
                  [
                    codexAsked(world, claude.chatId),
                    world.runsOf(claude.chatId).last,
                    world.typedInto(back.id),
                  ],
                  [
                    true,
                    allOf(contains('claude'), contains('s650-t5')),
                    [answerLine],
                  ],
                );
              },
            );

            test(
              'when another agent\'s mail "The release is cut." comes, '
              'then it\'s refused, as no agent runs, Codex never asked for, as with none picked.',
              () async {
                Object? refused;
                try {
                  await mail(world, claude.chatId, 'The release is cut.');
                } on AgentException catch (error) {
                  refused = error.kind;
                }

                expect(
                  [codexAsked(world, claude.chatId), refused],
                  [false, AgentErrorKind.stopped],
                );
              },
            );
          });
        },
      );

      group(
        'Given Claude on Main, its turn stopped on Main\'s week, resetting Dec 27 at 14:00, with no other subscription, and another chat of Main\'s at rest,',
        () {
          final at = DateTime.utc(2026, 12, 23, 9);
          final weekBack = DateTime.utc(2026, 12, 27, 14);
          late LimitWorld world;
          late ({String agentId, int chatId, String path}) claude;
          late String other;

          setUp(() async {
            world = await LimitWorld.start(
              builder,
              clock: FakeClock(at),
              main: [weekWindow(used: 50, resetsAt: weekBack)],
              models: await listing(handoverModels),
            );
            other = (await world.chatOn('Main', 's650-t6-other')).agentId;
            claude = await world.chatOn('Main', 's650-t6');
            await world.limitOf(
              claude,
              id: 'limit',
              at: at,
              resetsAt: weekBack,
              rateLimitType: 'seven_day',
            );
          });

          /// Codex picked to take Claude's chat over, on its own default.
          Future<void> pickCodex() => world.chats.chats.agents.pickAgent(
            claude.chatId,
            NextAgent(agentKind: AgentKind.codex),
          );

          /// Whether hc was asked to run Codex for Claude's chat.
          bool codexRan() => world.chats
              .runsFor(claude.chatId)
              .any((argv) => argv.contains('codex'));

          /// The other chat's mail "The release is cut." to Claude's chat.
          Future<void> mailCut() => world.chats.chats.agents.sendToChat(
            claude.chatId,
            'The release is cut.',
            caller: other,
          );

          /// What goes into Claude once its week is back and it goes on with
          /// its turn, the resume and what waited, in order.
          Future<List<String>> typedOnceBack() async {
            world.clock.moveTo(weekBack.add(const Duration(minutes: 1)));
            await until(
              () => world.chats.typedInto(claude.agentId).isNotEmpty,
              what: 'its resume at the reset',
            );
            await world.chats.status(claude.agentId, 'working');
            await until(
              () => world.chats.typedInto(claude.agentId).length > 1,
              what: 'Claude typed the mail',
            );
            return world.chats.typedInto(claude.agentId);
          }

          test(
            'with none picked, when the other\'s mail "The release is cut." comes, and Claude goes on at its reset, '
            'then the mail waited for that, and Claude is typed it after its resume (S818).',
            () async {
              await mailCut();
              final atItsLimit = world.chats.typedInto(claude.agentId).toList();
              final typed = await typedOnceBack();

              expect(
                [codexRan(), atItsLimit, typed],
                [
                  false,
                  isEmpty,
                  [
                    resumeNote,
                    '<hc from="$other">The release is cut.</hc>',
                  ],
                ],
              );
            },
          );

          test(
            'and Codex picked to take it over, but not installed here, when the other\'s mail "The release is cut." comes, and Claude goes on at its reset, '
            'then the mail waited for that, and Claude is typed it after its resume, Codex never asked for, as with none picked (S818).',
            () async {
              await pickCodex();
              world.chats.chats.agents.installedVersion = (kind) =>
                  kind == AgentKind.codex ? null : '2.1.330';
              await mailCut();
              final atItsLimit = world.chats.typedInto(claude.agentId).toList();
              final typed = await typedOnceBack();

              expect(
                [codexRan(), atItsLimit, typed],
                [
                  false,
                  isEmpty,
                  [
                    resumeNote,
                    '<hc from="$other">The release is cut.</hc>',
                  ],
                ],
              );
            },
          );

          test(
            'and Codex picked to take it over, whose check can\'t be read, when the other\'s mail "The release is cut." comes, and Claude goes on at its reset, '
            'then the mail waited for that, and Claude is typed it after its resume, Codex never asked for, as with none picked (S818).',
            () async {
              await pickCodex();
              world.chats.chats.agents.installedVersion = (kind) =>
                  kind == AgentKind.codex
                  ? throw StateError('no version list')
                  : '2.1.330';
              await mailCut();
              final atItsLimit = world.chats.typedInto(claude.agentId).toList();
              final typed = await typedOnceBack();

              expect(
                [codexRan(), atItsLimit, typed],
                [
                  false,
                  isEmpty,
                  [
                    resumeNote,
                    '<hc from="$other">The release is cut.</hc>',
                  ],
                ],
              );
            },
          );
        },
      );

      group(
        'Given a coordinator, Claude, idle after a turn on session "s650-t7", Codex picked to take it over, and its member "implementer" paused,',
        () {
          late PauseWorld world;
          late AgentView lead;
          late Chat member;

          setUp(() async {
            world = await PauseWorld.start(
              builder,
              roles: await teamRoles(),
              models: await listing(handoverModels),
            );
            lead = await claudeIn(world, session: 's650-t7', state: 'idle');
            member = await world.pausedMember(
              lead,
              name: 'implementer',
              session: 's650-t7-m',
            );
            await world.agents.pickAgent(
              lead.chatId,
              NextAgent(
                agentKind: AgentKind.codex,
                runsOn: RunsOn(model: 'terra', effort: 'high'),
              ),
            );
          });

          test(
            'when your message "Ask @implementer for it" goes, and the implementer is back and ready, '
            'then Codex comes in for it, and Claude is typed nothing.',
            () async {
              await world.agents.sendToChat(
                lead.chatId,
                'Ask @implementer for it',
              );
              await until(
                () => world.agentOf(member.id!) != null,
                what: 'the implementer resumed',
              );
              await world.status(world.agentOf(member.id!)!.id, 'idle');
              final codex = await movedAgentIn(
                world,
                lead.chatId,
                left: lead,
                session: 's650-t7-codex',
                path: await newTranscript('s650-t7-codex'),
              );
              await until(
                () => world.typedInto(codex.id).isNotEmpty,
                what: 'Codex\'s first message',
              );

              expect(
                [world.typedInto(lead.id), world.typedInto(codex.id).last],
                [isEmpty, endsWith('Ask @implementer for it')],
              );
            },
          );

          test(
            'when hc refuses Codex\'s run, your message "Ask @implementer for it" goes, and the implementer is back and ready, '
            'then Claude, back on its session "s650-t7" once Codex\'s run is refused, is typed it, as one sent with no id has no box to go back to.',
            () async {
              codexRunsRefused(world);
              await world.agents.sendToChat(
                lead.chatId,
                'Ask @implementer for it',
              );
              final back = await world.readyResumed(lead);
              await until(
                () => world.agentOf(member.id!) != null,
                what: 'the implementer resumed',
              );
              await world.status(world.agentOf(member.id!)!.id, 'idle');
              await until(
                () => world.typedInto(back.id).isNotEmpty,
                what: 'Claude\'s typing once it\'s back',
              );

              expect(
                [
                  codexAsked(world, lead.chatId),
                  world.runsOf(lead.chatId).last,
                  world.typedInto(back.id),
                ],
                [
                  true,
                  allOf(contains('claude'), contains('s650-t7')),
                  ['Ask @implementer for it'],
                ],
              );
            },
          );

          test(
            'when Codex isn\'t installed here, and your message "Ask @implementer for it" goes, '
            'then it\'s refused, saying Codex isn\'t installed here, and the implementer stays paused.',
            () async {
              codexNotInstalled(world);
              String? refused;
              try {
                await world.agents.sendToChat(
                  lead.chatId,
                  'Ask @implementer for it',
                );
              } on AgentException catch (error) {
                refused = error.message;
              }

              expect(
                [refused, world.agentOf(member.id!), world.typedInto(lead.id)],
                ['Codex isn\'t installed here', isNull, isEmpty],
              );
            },
          );

          test(
            'when Codex\'s check can\'t be read, and your message "Ask @implementer for it" goes, '
            'then it\'s refused, saying the agent picked couldn\'t be asked, and the implementer stays paused.',
            () async {
              codexUnreadable(world);
              String? refused;
              try {
                await world.agents.sendToChat(
                  lead.chatId,
                  'Ask @implementer for it',
                );
              } on AgentException catch (error) {
                refused = error.message;
              }

              expect(
                [refused, world.agentOf(member.id!), world.typedInto(lead.id)],
                [
                  'the agent picked couldn\'t be asked: Bad state: no version '
                      'list',
                  isNull,
                  isEmpty,
                ],
              );
            },
          );
        },
      );
    },
  );
}
