import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/agents/agent_machine.dart' show AgentColumns;
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../support/agent_state.dart';
import '../transcripts/support/fixtures.dart';
import 'support/compaction_world.dart'
    show claudePermissionMode, claudeReply, claudeTurnEnd;
import 'support/pause_world.dart';

/// A resume comes back as its chat's agent ran (SPEC §8.5): with what its
/// session last ran with, read at its pause (S48), each choice no source
/// names as its launch kept it, or, for a chat paused before chats kept
/// them, what its transcript names: for Claude, its latest reply's model;
/// for Codex, its latest turn's model, effort and approval policy.
void main() {
  withServerpod('Resuming as the chat ran', (builder, _) {
    /// A folder of its own for a chat, gone after the test or group.
    Future<String> workFolder() async {
      final folder = await Directory.systemTemp.createTemp('work.');
      addTearDown(() => folder.delete(recursive: true));
      return folder.path;
    }

    /// A [kind] chat's row in [cwd], paused before chats kept their
    /// launch's model and effort, to resume [session], whose transcript is
    /// at [path].
    Future<Chat> pausedBeforeKept(
      AgentKind kind, {
      required String cwd,
      required String session,
      required String path,
    }) async {
      final chat = await Chat.db.insertRow(
        builder.build(),
        withState(
          Chat(
            agentKind: kind,
            cwd: cwd,
            createdAt: DateTime.now().toUtc(),
            avatarSeed: 'k1k2',
            sessionId: session,
          ),
          AgentColumns(
            pausedAt: DateTime.now().toUtc(),
          ),
        ),
      );
      await ChatTranscript.db.insertRow(
        builder.build(),
        ChatTranscript(
          chatId: chat.id!,
          sessionId: session,
          path: path,
          source: 'startup',
          at: DateTime.now().toUtc(),
        ),
      );
      return chat;
    }

    /// Codex's line of a turn's context, [model] at [effort], at [at].
    String codexTurn(String model, String effort, DateTime at) => jsonEncode({
      'timestamp': at.toIso8601String(),
      'type': 'turn_context',
      'payload': {
        'cwd': '/work',
        'approval_policy': 'on-request',
        'model': model,
        'effort': effort,
        'summary': 'auto',
      },
    });

    group(
      'Given a Claude chat launched with --model haiku --effort low, reporting session "k-haiku", its reply by claude-haiku-5-5, naming no effort, paused,',
      () {
        late PauseWorld world;
        late AgentView paused;

        setUpAll(() async {
          world = await PauseWorld.start(builder);
          paused = await world.agents.launch(
            LaunchRequest(
              kind: AgentKind.claude,
              cwd: await workFolder(),
              model: 'haiku',
              effort: 'low',
            ),
          );
          await until(() => world.agents.agents.containsKey(paused.id));
          final at = DateTime.now().toUtc().subtract(
            const Duration(seconds: 5),
          );
          final path = '${(await scratchFolder()).path}/k-haiku.jsonl';
          await writeLines(path, [
            claudeReply(
              'reply',
              'Ready.',
              at,
              tokens: 40000,
              model: 'claude-haiku-5-5',
            ),
            claudeTurnEnd('end', at),
          ]);
          await world.labelSession(paused.id, sessionId: 'k-haiku', path: path);
          await world.status(paused.id, 'idle');
          await world.pauses.pause(paused.chatId);
        });

        group('when you resume it,', () {
          late List<String> argv;

          setUpAll(() async {
            await world.agents.resume(paused.chatId);
            argv = world.runsOf(paused.chatId).last;
          });

          test(
            'then hc runs Claude on the claude-haiku-5-5 it ran with, at its launch\'s --effort low, on its session.',
            () {
              expect(argv.sublist(10), [
                '--model',
                'claude-haiku-5-5',
                '--effort',
                'low',
                '--resume',
                'k-haiku',
              ]);
            },
          );
        });
      },
    );

    group(
      'Given a Claude chat paused before chats kept their launch, to resume session "k-old", '
      'its transcript\'s replies by claude-opus-5-5, then claude-haiku-5-5, then one Claude made up, in plan permission mode,',
      () {
        late PauseWorld world;
        late Chat paused;

        setUpAll(() async {
          final at = DateTime.now().toUtc().subtract(
            const Duration(minutes: 5),
          );
          final path = '${(await scratchFolder()).path}/k-old.jsonl';
          await writeLines(path, [
            claudePermissionMode('plan'),
            claudeReply(
              'first',
              'Hello.',
              at,
              tokens: 20000,
              model: 'claude-opus-5-5',
            ),
            claudeTurnEnd('first-end', at),
            claudeReply(
              'second',
              'Ready.',
              at.add(const Duration(minutes: 1)),
              tokens: 30000,
              model: 'claude-haiku-5-5',
            ),
            claudeTurnEnd('second-end', at.add(const Duration(minutes: 1))),
            claudeReply(
              'made-up',
              'No response requested.',
              at.add(const Duration(minutes: 2)),
              tokens: 30000,
              model: '<synthetic>',
            ),
          ]);
          paused = await pausedBeforeKept(
            AgentKind.claude,
            cwd: await workFolder(),
            session: 'k-old',
            path: path,
          );
          world = await PauseWorld.start(builder);
        });

        group('when you resume it,', () {
          late List<String> argv;
          late Chat row;

          setUpAll(() async {
            await world.agents.resume(paused.id!);
            argv = world.runsOf(paused.id!).last;
            await until(
              () => world.agents.chat(paused.id!)?.launchKept ?? false,
            );
            row = (await Chat.db.findById(builder.build(), paused.id!))!;
          });

          test(
            'then hc runs Claude with --model claude-haiku-5-5 in plan mode on its session.',
            () {
              expect(argv.sublist(10), [
                '--model',
                'claude-haiku-5-5',
                '--permission-mode',
                'plan',
                '--resume',
                'k-old',
              ]);
            },
          );

          test(
            'then its chat keeps that model and permission mode as its launch\'s.',
            () {
              expect(
                (row.model, row.effort, row.permissionMode, row.launchKept),
                ('claude-haiku-5-5', null, 'plan', true),
              );
            },
          );
        });
      },
    );

    group(
      'Given a Codex chat paused before chats kept their launch, to resume thread "k-codex", '
      'its rollout\'s turns by gpt-6 at medium, then gpt-6-luna at high, both on on-request,',
      () {
        late PauseWorld world;
        late Chat paused;

        setUpAll(() async {
          final at = DateTime.now().toUtc().subtract(
            const Duration(minutes: 5),
          );
          final path = '${(await scratchFolder()).path}/k-codex.jsonl';
          await writeLines(path, [
            codexTurn('gpt-6', 'medium', at),
            codexTurn('gpt-6-luna', 'high', at.add(const Duration(minutes: 1))),
          ]);
          paused = await pausedBeforeKept(
            AgentKind.codex,
            cwd: await workFolder(),
            session: 'k-codex',
            path: path,
          );
          world = await PauseWorld.start(builder);
        });

        group('when you resume it,', () {
          late List<String> argv;

          setUpAll(() async {
            await world.agents.resume(paused.id!);
            argv = world.runsOf(paused.id!).last;
          });

          test(
            'then hc runs Codex with -m gpt-6-luna at effort high, on on-request, on its thread in its folder.',
            () {
              expect(argv.sublist(7), [
                '-m',
                'gpt-6-luna',
                '-c',
                'model_reasoning_effort=high',
                '-a',
                'on-request',
                '-C',
                paused.cwd,
                'resume',
                'k-codex',
              ]);
            },
          );
        });
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
