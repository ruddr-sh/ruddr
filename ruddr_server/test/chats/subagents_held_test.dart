import 'dart:io';

import 'package:ruddr_server/src/agents/agent_machine.dart' as m;
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../contract/support/kit.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../transcripts/support/fixtures.dart';
import '../transcripts/support/subagent_sessions.dart';
import 'support/background_sessions.dart';
import 'support/chat_world.dart';

/// Every subagent at work beside its agent's turns counts among what that agent
/// left running (S977; chat.md, *What runs under its agent*, held/p1 A and
/// held/p2 A): a launch at its rest waits for it, and its end lets the launch
/// go, wherever that end is told. On S974's and S975's probes of Claude Code
/// 2.1.358 and Codex 0.180.0 (test/contract/kits/README.md).
void main() {
  withServerpod(
    'A subagent at work holds its agent\'s launch',
    (sessionBuilder, _) {
      /// The names of what chat [chatId]'s record counts running on its live
      /// terminal, oldest first.
      List<String> countedBy(ChatWorld world, int chatId) =>
          world.agents.backgroundRunning(chatId);

      group(
        'Given a Codex chat at rest whose subagent count_txt is at work, as is ls_count, which that one started,',
        () {
          late ChatWorld world;
          late AgentView agent;
          late String path;

          /// Codex's own line that says so of count_txt: [line] of the probe
          /// that gave it another task and stopped it.
          String saidOfIt(int line) => swapped(
            fixtureLines('codex/subagent_again.jsonl')[line - 1],
            {'01a2c310-d9b3-7cb0-917d-ab21cac536d9': codexCounts},
          );

          setUp(() async {
            world = await ChatWorld.start(sessionBuilder);
            path = await codexSession(
              21,
              lines: {codexCounts: 30, codexLists: 36},
            );
            // Its turn is over (line 46).
            await appendLines(path, [
              fixtureLines('codex/subagents.jsonl')[45],
            ]);
            agent = await withSession(world, AgentKind.codex, path);
            world.terminals.status(agent.id, 'idle');
            await until(
              () => countedBy(world, agent.chatId).isNotEmpty,
              what: 'its record to count its subagent',
            );
          });

          test(
            'when what its record counts is read, '
            'then that\'s count_txt alone: ls_count is count_txt\'s.',
            () {
              expect(countedBy(world, agent.chatId), ['count_txt']);
            },
          );

          test(
            'when its role is to start fresh, '
            'then that waits.',
            () async {
              await world.agents.startFreshByRole(agent.chatId);

              expect(world.agents.recordOf(agent.chatId)!.openMove, null);
            },
          );

          test(
            'when count_txt completes as its role is to start fresh (line 33), '
            'then it starts fresh.',
            () async {
              await world.agents.startFreshByRole(agent.chatId);

              await appendLines(path, [
                fixtureLines('codex/subagents.jsonl')[32],
              ]);
              final record = await world.agents.until(
                agent.chatId,
                (record) => record.openMove?.kind == m.MoveKind.fresh,
                timeout: hangAfter,
              );

              expect(
                record?.cause,
                const m.Cause(m.Asker.server, 'its role starts fresh'),
              );
            },
          );

          test(
            'when its agent stops count_txt, '
            'then its record counts nothing.',
            () async {
              await appendLines(path, [saidOfIt(79)]);
              await until(
                () => countedBy(world, agent.chatId).isEmpty,
                what: 'its end',
              );

              expect(
                world.agents.recordOf(agent.chatId)!.liveTerminal!.leftRunning,
                false,
              );
            },
          );

          test(
            'when count_txt fails as its role is to start fresh, its own rollout alone telling so, '
            'then it starts fresh.',
            () async {
              await world.agents.startFreshByRole(agent.chatId);

              final rollout = codexRecordingOf(codexCounts);
              await appendLines(
                '${File(path).parent.path}/${rollout.split('/').last}',
                Kit.named('codex').lines(rollout).skip(30),
              );
              final record = await world.agents.until(
                agent.chatId,
                (record) => record.openMove?.kind == m.MoveKind.fresh,
                timeout: hangAfter,
              );

              expect(
                record?.cause,
                const m.Cause(m.Asker.server, 'its role starts fresh'),
              );
            },
          );

          test(
            'when count_txt fails so and its agent gives it another task, '
            'then its record counts it again.',
            () async {
              final rollout = codexRecordingOf(codexCounts);
              await appendLines(
                '${File(path).parent.path}/${rollout.split('/').last}',
                Kit.named('codex').lines(rollout).skip(30),
              );
              await until(
                () => countedBy(world, agent.chatId).isEmpty,
                what: 'its end',
              );

              await appendLines(path, [
                fixtureLines('codex/subagent_again.jsonl')[30],
                saidOfIt(33),
              ]);
              await until(
                () => countedBy(world, agent.chatId).isNotEmpty,
                what: 'its new task',
              );

              expect(countedBy(world, agent.chatId), ['count_txt']);
            },
          );
        },
      );

      group(
        'Given a Claude chat whose subagent "Read one note", ended, was started again by a message (claude/subagent_again.jsonl to line 83),',
        () {
          late ChatWorld world;
          late AgentView agent;
          late String path;

          setUp(() async {
            world = await ChatWorld.start(sessionBuilder);
            path = await claudeSession('subagent_again', 83);
            agent = await withSession(world, AgentKind.claude, path);
            await until(
              () =>
                  world.list.rowOf(agent.chatId)?.background?.isNotEmpty ??
                  false,
              what: 'its row to tell of its subagent',
            );
          });

          test(
            'when what its record counts is read, '
            'then that\'s "Read one note", by its words.',
            () {
              expect(countedBy(world, agent.chatId), ['Read one note']);
            },
          );

          test(
            'when it ends again (line 97), '
            'then its record counts nothing.',
            () async {
              await appendLines(
                path,
                fixtureLines('claude/subagent_again.jsonl').sublist(83, 97),
              );
              await until(
                () =>
                    world.list.rowOf(agent.chatId)?.background?.isEmpty ??
                    false,
                what: 'its end on its row',
              );

              expect(countedBy(world, agent.chatId), isEmpty);
            },
          );
        },
      );

      test(
        'Given a Claude chat whose turn waits for "Read one note", with "Count the notes" and a command in the background, '
        'when what its record counts is read, '
        'then "Read one note" isn\'t in it: that one is its turn\'s.',
        () async {
          final world = await ChatWorld.start(sessionBuilder);
          final path = await claudeSession(
            'subagents',
            53,
            cut: {claudeCounts: 17, claudeLists: 17, claudeReads: 16},
          );
          final agent = await withSession(world, AgentKind.claude, path);
          await until(
            () => world.list.rowOf(agent.chatId)?.background?.length == 4,
            what: 'its row to tell of all four',
          );

          expect(countedBy(world, agent.chatId), [
            'Count the notes',
            'Tick three times',
          ]);
        },
      );
    },
    // Each world's services write in the background, beside its test's own
    // calls.
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
