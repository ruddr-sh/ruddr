import 'dart:io';

import 'package:ruddr_server/src/agents/agent_service.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/kept_scans.dart';
import 'package:test/test.dart';

import '../contract/support/kit.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../transcripts/support/counted_reads.dart';
import '../transcripts/support/fixtures.dart';
import '../transcripts/support/subagent_sessions.dart';
import 'support/background_sessions.dart';
import 'support/chat_world.dart';
import 'support/compaction_world.dart'
    show claudeBackgroundCall, claudePrompt, claudeTaskStarted, claudeTurnEnd;

/// A live chat's transcript's scan across a restart, as `run` keeps it
/// (S354; startup.md, *It keeps each transcript's scan too*): kept as it
/// moves and as the server stops, and the next start reads the transcript
/// on from there, its tasks as its scan found them, never reading it whole. What
/// a subagent's own transcript told of its end is kept with it (S1016).
void main() {
  withServerpod(
    'A live chat\'s transcript\'s scan across a restart',
    (builder, _) {
      /// The background tasks chat [chatId]'s record holds on its live
      /// terminal in [world].
      Set<String> tasksOf(ChatWorld world, int chatId) =>
          world.agents.recordOf(chatId)?.liveTerminal?.tasks ?? const {};

      group(
        'Given a live Claude chat on a server keeping its transcripts\' scans, whose agent started the background task "Wait five minutes", '
        'and the server stopped,',
        () {
          late ChatWorld before;
          late AgentView agent;
          late String path;
          late DateTime startedAt;

          setUpAll(() async {
            before = await ChatWorld.start(builder, keepsScans: true);
            agent = await before.launch();
            startedAt = DateTime.now().toUtc();
            path = await before.recordFor(agent, [
              claudePrompt('p1', 'Wait for the build.', startedAt),
              claudeBackgroundCall(
                'b1',
                'sleep 300',
                startedAt,
                description: 'Wait five minutes',
              ),
              claudeTaskStarted('b1', startedAt),
              claudeTurnEnd('e1', startedAt),
            ], session: 'kept-scan-task');
            await until(
              () => tasksOf(before, agent.chatId).isNotEmpty,
              what: 'its record to hold its task',
            );
            await before.close();
          });

          group('when the server starts again,', () {
            final logs = <String>[];
            late ChatWorld after;
            late KeptScan? kept;

            setUpAll(() async {
              after = await ChatWorld.start(
                builder,
                core: before.core,
                terminals: before.terminals,
                keepsScans: true,
                log: logs.add,
              );
              await until(
                () => tasksOf(after, agent.chatId).isNotEmpty,
                what: 'its record to hold its task again',
              );
              kept = await DatabaseScanKeeps(after.withSession).load(path);
            });

            test(
              'then its transcript\'s scan is kept where it stopped, at its end.',
              () {
                expect(kept?.readTo, File(path).lengthSync());
              },
            );

            test(
              'then its record holds the task "Wait five minutes", as its kept scan found it.',
              () {
                expect(tasksOf(after, agent.chatId), {
                  AgentService.taskOf((
                    command: 'Wait five minutes',
                    code: false,
                    since: startedAt,
                  )),
                });
              },
            );

            test('then it reads none of its transcript whole.', () {
              expect(
                logs.where((line) => line.startsWith('reading $path whole')),
                isEmpty,
              );
            });
          });
        },
      );

      group(
        'Given a live Claude chat on a server keeping its transcripts\' scans, whose agent started the background task "Wait five minutes", the description of its Bash call, '
        'and the server stopped, its scan kept as a server before S426 kept it, the task\'s command with no mark,',
        () {
          late ChatWorld before;
          late AgentView agent;
          late String path;

          setUpAll(() async {
            before = await ChatWorld.start(builder, keepsScans: true);
            agent = await before.launch();
            final startedAt = DateTime.now().toUtc();
            path = await before.recordFor(agent, [
              claudePrompt('p1', 'Wait for the build.', startedAt),
              claudeBackgroundCall(
                'b1',
                'sleep 300',
                startedAt,
                description: 'Wait five minutes',
              ),
              claudeTaskStarted('b1', startedAt),
              claudeTurnEnd('e1', startedAt),
            ], session: 'kept-scan-unmarked');
            await until(
              () => tasksOf(before, agent.chatId).isNotEmpty,
              what: 'its record to hold its task',
            );
            await before.close();
            final keeps = DatabaseScanKeeps(before.withSession);
            final kept = (await keeps.load(path))!;
            await keeps.keep([
              kept.copyWith(
                commands: [
                  for (final command in kept.commands)
                    command.copyWith(code: null),
                ],
              ),
            ]);
          });

          group('when the server starts again,', () {
            final logs = <String>[];
            late ChatWorld after;

            setUpAll(() async {
              after = await ChatWorld.start(
                builder,
                core: before.core,
                terminals: before.terminals,
                keepsScans: true,
                log: logs.add,
              );
              await until(
                () => after.list.rows.any(
                  (row) =>
                      row.chatId == agent.chatId &&
                      row.runningCommand == 'Wait five minutes',
                ),
                what: 'its row to show its task running',
              );
            });

            test(
              'then its row shows "Wait five minutes" running as words, as its call marks it, for its line to read in Geist (S426).',
              () {
                final row = after.list.rows.singleWhere(
                  (row) => row.chatId == agent.chatId,
                );
                expect(
                  (row.runningCommand, row.runningCommandCode),
                  ('Wait five minutes', false),
                );
              },
            );

            test(
              'then it reads its transcript whole, its scan kept before the mark of the command it holds running.',
              () {
                expect(
                  logs,
                  contains(
                    'reading $path whole: kept before the marks of the commands it holds running',
                  ),
                );
              },
            );
          });
        },
      );

      group(
        'Given a live Codex chat on a server keeping its transcripts\' scans, whose subagent count_txt failed, as its own rollout alone told, '
        'and the server stopped once that was kept,',
        () {
          late ChatWorld before;
          late AgentView agent;
          late String path;
          late CountedReads reads;

          setUp(() async {
            before = await ChatWorld.start(builder, keepsScans: true);
            path = await codexSession(
              21,
              lines: {codexCounts: 51, codexLists: 45},
            );
            agent = await withSession(before, AgentKind.codex, path);
            final keeps = DatabaseScanKeeps(before.withSession);
            await until(
              () async =>
                  (await keeps.load(
                    path,
                  ))?.ran?.runs.any((run) => run.overAt != null) ??
                  false,
              what: 'its end to be kept',
            );
            await before.close();
            reads = CountedReads(
              only: (path) => path.endsWith('-$codexCounts.jsonl'),
            );
          });

          /// The server started again, each read of count_txt's rollout
          /// counted, once it knows what the chat's agent runs.
          Future<ChatWorld> startedAgain() async {
            final after = await reads.run(
              () => ChatWorld.start(
                builder,
                core: before.core,
                terminals: before.terminals,
                keepsScans: true,
              ),
            );
            await until(
              () => after.list.runsOf(agent.chatId)?.ran.isNotEmpty ?? false,
              what: 'what its agent runs to be read',
            );
            return after;
          }

          test(
            'when the server starts again, '
            'then count_txt isn\'t at work, and its rollout isn\'t opened.',
            () async {
              final after = await startedAgain();

              expect(
                (
                  after.list.runsOf(agent.chatId)!.atWork.length,
                  reads.opened.length,
                ),
                (0, 0),
              );
            },
          );

          test(
            'when its agent gives count_txt another task (subagent_again.jsonl, lines 31 and 33), and the server starts again, '
            'then count_txt is at work since that task.',
            () async {
              final again = fixtureLines('codex/subagent_again.jsonl');
              await appendLines(path, [
                again[30],
                swapped(again[32], {codexCountsAgain: codexCounts}),
              ]);
              final after = await startedAgain();

              final run = after.list.runsOf(agent.chatId)!.atWork.single;
              expect(
                (run.id, run.since),
                (codexCounts, DateTime.utc(2026, 12, 29, 18, 29, 56, 672)),
              );
            },
          );
        },
      );

      test(
        'Given a live Codex chat on a server keeping its transcripts\' scans, whose subagent count_txt was at work as the server stopped, and failed since, as its own rollout alone tells, '
        'when the server starts again, '
        'then count_txt isn\'t at work.',
        () async {
          final before = await ChatWorld.start(builder, keepsScans: true);
          final path = await codexSession(
            21,
            lines: {codexCounts: 30, codexLists: 45},
          );
          final agent = await withSession(before, AgentKind.codex, path);
          await until(
            () => before.agents.backgroundRunning(agent.chatId).isNotEmpty,
            what: 'its record to count its subagent',
          );
          await before.close();
          final rollout = codexRecordingOf(codexCounts);
          await appendLines(
            '${File(path).parent.path}/${rollout.split('/').last}',
            Kit.named('codex').lines(rollout).skip(30),
          );

          final after = await ChatWorld.start(
            builder,
            core: before.core,
            terminals: before.terminals,
            keepsScans: true,
          );
          await until(
            () => after.list.runsOf(agent.chatId)?.ran.isNotEmpty ?? false,
            what: 'what its agent runs to be read',
          );

          expect(after.list.runsOf(agent.chatId)!.atWork, isEmpty);
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
