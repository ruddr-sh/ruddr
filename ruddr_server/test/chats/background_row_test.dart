import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../antigravity/support/antigravity_steps.dart';
import '../contract/support/kit.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../transcripts/support/fixtures.dart';
import 'support/chat_world.dart';
import 'support/compaction_world.dart'
    show claudeBackgroundCall, claudeTaskStarted;
import 'support/handover_fixtures.dart' show handoverModels;
import 'support/pick_fixtures.dart' show listing;
import 'support/relaunch_fixtures.dart' show antigravityStep;
import 'support/running_transcripts.dart';

/// All that runs under a chat's agent, on its row (S975; chat.md, *What runs
/// under its agent*): each command it left running and each subagent at work,
/// the oldest first, from its start to its end, and gone with the process that
/// ran it. What an app from before reads stands as it did (S58, S898), in
/// `background_running_test.dart`.
void main() {
  withServerpod(
    'All that runs under a chat\'s agent',
    (sessionBuilder, _) {
      /// Before any of the probes' lines: the terminal that wrote them.
      final beforeProbes = DateTime.utc(2026, 12);

      const counts = 'aa6c4256a683a5907';

      /// Puts what Claude keeps of its subagents [ids] beside its session at
      /// [path], each as its kit has it to its line 17, at work still
      /// (mechanics only).
      Future<void> keepsSubagents(String path, List<String> ids) async {
        final folder = await Directory(
          '${path.substring(0, path.length - '.jsonl'.length)}/subagents',
        ).create(recursive: true);
        final kit = Kit.named('claude');
        for (final id in ids) {
          for (final file in ['agent-$id.jsonl', 'agent-$id.meta.json']) {
            await writeLines(
              '${folder.path}/$file',
              kit.lines('transcripts/subagents/subagents/$file').take(17),
            );
          }
        }
      }

      /// Waits until [chatId]'s row in [world] tells of [count] things that
      /// run.
      Future<void> untilRuns(ChatWorld world, int chatId, int count) => until(
        () => world.list.rowOf(chatId)?.background?.length == count,
        what: 'its row to tell of $count that run',
      );

      List<BackgroundRun> runsOf(ChatWorld world, AgentView agent) =>
          world.list.rowOf(agent.chatId)!.background!;

      group(
        'Given a Claude chat whose agent left its subagent "Count the notes" and its command "Tick three times" running, and waits for its subagent "Read one note", as "Count the notes" waits for "List the notes",',
        () {
          late ChatWorld world;
          late AgentView agent;
          late String path;

          setUp(() async {
            world = await ChatWorld.start(
              sessionBuilder,
              models: await listing(handoverModels),
            );
            (agent, path) = await withTranscript(
              world,
              AgentKind.claude,
              fixtureLines('claude/subagents.jsonl').take(53).toList(),
              created: beforeProbes,
            );
            await keepsSubagents(path, [
              counts,
              'a92726c14af24843d',
              'a05810039ea15bd36',
            ]);
            await untilRuns(world, agent.chatId, 4);
          });

          test(
            'when its row is read, '
            'then it lists all four, the oldest first, each by its words and whose it is.',
            () {
              expect(
                [
                  for (final run in runsOf(world, agent))
                    (run.kind, run.words, run.startedBy),
                ],
                [
                  (BackgroundRunKind.subagent, 'Count the notes', null),
                  (BackgroundRunKind.command, 'Tick three times', null),
                  (BackgroundRunKind.subagent, 'Read one note', null),
                  (BackgroundRunKind.subagent, 'List the notes', counts),
                ],
              );
            },
          );

          test(
            'when its row is read, '
            'then a subagent has its id, its kind and its model by its name, since its call.',
            () {
              final run = runsOf(world, agent).first;
              expect(
                (run.id, run.agentType, run.model, run.code, run.since),
                (
                  counts,
                  'general-purpose',
                  'Haiku',
                  false,
                  DateTime.utc(2026, 12, 29, 18, 6, 32, 957),
                ),
              );
            },
          );

          test(
            'when its row is read, '
            'then its running command is the newest that runs still, its turn\'s own call, as an app from before reads it.',
            () {
              expect(
                world.list.rowOf(agent.chatId)?.runningCommand,
                'Read one note',
              );
            },
          );

          test(
            'when the result of "Read one note" comes, and the notice of "Count the notes" (lines 54 to 71), '
            'then the command runs alone, "List the notes" gone with the one that started it.',
            () async {
              await appendLines(
                path,
                fixtureLines('claude/subagents.jsonl').sublist(53, 71),
              );
              await untilRuns(world, agent.chatId, 1);

              expect(runsOf(world, agent).single.words, 'Tick three times');
            },
          );

          test(
            'when hc reports its agent at work, '
            'then its step is its call that waits, naming "Read one note" by its id in that list.',
            () async {
              world.terminals.status(agent.id, 'working');
              await rowRead(
                world.list,
                agent.chatId,
                (row) => row.step?.kind == ChatStepKind.call,
              );

              final step = world.list.rowOf(agent.chatId)!.step;
              expect(
                (step?.item?.toolSummary, step?.runId),
                ('Read one note', 'a05810039ea15bd36'),
              );
            },
          );

          test(
            'when the result of "Read one note" comes as its agent works (lines 54 to 59), '
            'then no step names that subagent, as the list has it no more.',
            () async {
              world.terminals.status(agent.id, 'working');
              await rowRead(
                world.list,
                agent.chatId,
                (row) => row.step?.runId != null,
              );

              await appendLines(
                path,
                fixtureLines('claude/subagents.jsonl').sublist(53, 59),
              );
              await untilRuns(world, agent.chatId, 3);

              expect(world.list.rowOf(agent.chatId)?.step?.runId, null);
            },
          );

          test(
            'when its agent is stopped, '
            'then nothing runs.',
            () async {
              await world.agents.stop(agent.id);
              await untilRuns(world, agent.chatId, 0);

              expect(runsOf(world, agent), isEmpty);
            },
          );

          test(
            'when you clear its session, '
            'then nothing runs.',
            () async {
              await world.labelSession(
                agent.id,
                sessionId: 'next',
                path: '$path.next',
                source: 'clear',
              );
              await untilRuns(world, agent.chatId, 0);

              expect(runsOf(world, agent), isEmpty);
            },
          );

          test(
            'when the server starts again, its agent at work still, '
            'then its row lists the four again.',
            () async {
              await world.close();
              final after = await ChatWorld.start(
                sessionBuilder,
                core: world.core,
                terminals: world.terminals,
              );
              await untilRuns(after, agent.chatId, 4);

              expect(
                [for (final run in runsOf(after, agent)) run.words],
                [
                  'Count the notes',
                  'Tick three times',
                  'Read one note',
                  'List the notes',
                ],
              );
            },
          );
        },
      );

      test(
        'Given a Claude session resumed in a new process with a subagent and a command left running in its earlier process, '
        'when the new process starts a command, '
        'then only the new process\'s command is listed.',
        () async {
          final world = await ChatWorld.start(sessionBuilder);
          final resumed = DateTime.utc(2026, 12, 30);
          final (agent, path) = await withTranscript(
            world,
            AgentKind.claude,
            fixtureLines('claude/subagents.jsonl').take(53).toList(),
            created: resumed,
          );
          final started = resumed.add(const Duration(seconds: 1));
          await appendLines(path, [
            claudeBackgroundCall(
              'count-again',
              'sleep 1',
              started,
              description: 'Count one more time',
            ),
            claudeTaskStarted('count-again', started),
          ]);
          await until(
            () =>
                world.list
                    .rowOf(agent.chatId)
                    ?.background
                    ?.any((run) => run.since == started) ??
                false,
            what: 'its row to list the command from the new process',
          );

          expect(
            [for (final run in runsOf(world, agent)) run.words],
            ['Count one more time'],
          );
        },
      );

      group(
        'Given a Codex chat whose agent started its subagent count_txt and left a command running (lines 1 to 27),',
        () {
          late ChatWorld world;
          late AgentView agent;
          late String path;

          setUp(() async {
            world = await ChatWorld.start(sessionBuilder);
            (agent, path) = await withTranscript(
              world,
              AgentKind.codex,
              fixtureLines('codex/subagents.jsonl').take(27).toList(),
              created: beforeProbes,
            );
            await untilRuns(world, agent.chatId, 2);
          });

          test(
            'when its row is read, '
            'then it lists the subagent by its short name, then the command.',
            () {
              expect(
                [
                  for (final run in runsOf(world, agent))
                    (
                      run.kind,
                      run.kind == BackgroundRunKind.subagent
                          ? run.words
                          : run.id,
                    ),
                ],
                [
                  (BackgroundRunKind.subagent, 'count_txt'),
                  (BackgroundRunKind.command, '45693'),
                ],
              );
            },
          );

          test(
            'when count_txt completes (lines 28 to 33), '
            'then the command runs alone.',
            () async {
              await appendLines(
                path,
                fixtureLines('codex/subagents.jsonl').sublist(27, 33),
              );
              await untilRuns(world, agent.chatId, 1);

              expect(
                runsOf(world, agent).single.kind,
                BackgroundRunKind.command,
              );
            },
          );
        },
      );

      test(
        'Given a Grok chat whose agent left a subagent running in the background, "Sleep then reply done", '
        'when its row is read, '
        'then it lists that subagent on its model, its kind not told, as none was asked for.',
        () async {
          final world = await ChatWorld.start(sessionBuilder);
          final (agent, _) = await withTranscript(
            world,
            AgentKind.grok,
            fixtureLines('grok/background.jsonl').take(25).toList(),
            created: beforeProbes,
          );
          await untilRuns(world, agent.chatId, 1);

          final run = runsOf(world, agent).single;
          expect(
            (run.kind, run.words, run.model, run.agentType),
            (
              BackgroundRunKind.subagent,
              'Sleep then reply done',
              'grok-4.7-low',
              null,
            ),
          );
        },
      );

      test(
        'Given an Antigravity chat whose agent left `sleep 25; echo tide` running, its task c1/task-2, '
        'when its row is read, '
        'then it lists that command, as code.',
        () async {
          final world = await ChatWorld.start(sessionBuilder);
          final asked = DateTime.utc(2026, 12, 29, 9);
          final (agent, _) = await withTranscript(
            world,
            AgentKind.antigravity,
            [
              antigravityStep(0, 'USER_INPUT', asked, content: 'Check it.'),
              antigravityRuns(1, 'sleep 25; echo tide', asked),
              antigravityGoesOn(
                2,
                'sleep 25; echo tide',
                asked,
                task: 'c1/task-2',
              ),
            ],
            created: beforeProbes,
          );
          await untilRuns(world, agent.chatId, 1);

          final run = runsOf(world, agent).single;
          expect(
            (run.kind, run.id, run.words, run.code),
            (
              BackgroundRunKind.command,
              'c1/task-2',
              'sleep 25; echo tide',
              true,
            ),
          );
        },
      );
    },
    // Each world's services write in the background, beside its test's own
    // calls.
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
