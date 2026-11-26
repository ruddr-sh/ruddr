import 'dart:async';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../transcripts/support/fixtures.dart';
import 'support/compaction_world.dart' show claudeCompaction;
import 'support/pause_world.dart';
import 'support/pick_fixtures.dart';
import 'support/relaunch_fixtures.dart';

/// Claude's Haiku and Opus, at low and high.
const listed = '''
claude:
  models:
    Haiku: claude-haiku-5-5
    Opus: claude-opus-5-5
  efforts: [low, high]
''';

/// A pick's compaction is its record's (S190; compaction.md, Each
/// compactor): its line says it was for a pick, and the chat's compaction
/// switch off leaves it out (compaction-path/p3 A).
void main() {
  withServerpod('A pick\'s compaction', (builder, _) {
    /// Has [agent]'s Claude answer a pick's commands on its status line,
    /// and its `/compact` with its compaction line in [path], from 40,000
    /// tokens to 8,000 (mechanics only).
    void answers(PauseWorld world, AgentView agent, String path) {
      world.terminals.answeringSend = (terminal, text) {
        if (text == '/compact') {
          unawaited(
            appendLines(path, [
              claudeCompaction(
                'c-pick',
                DateTime.now().toUtc(),
                trigger: 'manual',
                before: 40000,
                after: 8000,
              ),
            ]),
          );
        }
        if (text.startsWith('/model ')) {
          world.terminals.label(terminal, {
            'ruddr.model': text.substring('/model '.length),
          });
        }
        if (text.startsWith('/effort ')) {
          world.terminals.label(terminal, {
            'ruddr.effort': text.substring('/effort '.length),
          });
        }
      };
    }

    /// Launches Claude on Haiku · low in [world], reporting [session],
    /// idle, its compaction switch [on] or off; returns it and its
    /// transcript's path.
    Future<(AgentView, String)> idleOn(
      PauseWorld world, {
      required String session,
      required bool on,
    }) async {
      final agent = await claudeIn(
        world,
        session: session,
        model: 'claude-haiku-5-5',
        effort: 'low',
        state: 'idle',
      );
      await statusLine(world, agent, model: 'claude-haiku-5-5', effort: 'low');
      if (!on) {
        await world.agents.setAutoCompact(agent.chatId, false);
        await until(() => world.list.rowOf(agent.chatId)?.autoCompact == false);
      }
      final path =
          world.agents.gateway.terminals[agent.id]!.labels['ruddr.transcript']!;
      return (agent, path);
    }

    group(
      'Given an idle Claude chat on Haiku · low, reporting session "s190-pick", whose Claude compacts on /compact with its line,',
      () {
        late PauseWorld world;
        late AgentView agent;

        setUpAll(() async {
          world = await PauseWorld.start(
            builder,
            models: await listing(listed),
            picking: picking,
          );
          final String path;
          (agent, path) = await idleOn(world, session: 's190-pick', on: true);
          answers(world, agent, path);
        });

        group('when you pick Opus at high,', () {
          late List<String> typed;
          late List<CompactionCause?> causes;

          setUpAll(() async {
            await world.picks!.pick(
              agent.chatId,
              model: 'Opus',
              effort: 'high',
            );
            await until(
              () => world.agents.pickLinesOf(agent.chatId).isNotEmpty,
            );
            typed = world.typedInto(agent.id);
            causes = [
              for (final item in (await world.streams.page(agent.chatId)).items)
                if (item.kind == ChatItemKind.compaction) item.compactionCause,
            ];
          });

          test('then its /compact goes in before its commands.', () {
            expect(typed, [
              '/compact',
              '/model claude-opus-5-5',
              '/effort high',
            ]);
          });

          test('then its compaction line says it was for a pick.', () {
            expect(causes, [CompactionCause.pick]);
          });
        });
      },
    );

    group(
      'Given an idle Claude chat on Haiku · low, reporting session "s190-pick-off", its compaction switch off,',
      () {
        late PauseWorld world;
        late AgentView agent;

        setUpAll(() async {
          world = await PauseWorld.start(
            builder,
            models: await listing(listed),
            picking: picking,
          );
          final String path;
          (agent, path) = await idleOn(
            world,
            session: 's190-pick-off',
            on: false,
          );
          answers(world, agent, path);
        });

        group('when you pick Opus at high,', () {
          late List<String> typed;

          setUpAll(() async {
            await world.picks!.pick(
              agent.chatId,
              model: 'Opus',
              effort: 'high',
            );
            await until(
              () => world.agents.pickLinesOf(agent.chatId).isNotEmpty,
            );
            typed = world.typedInto(agent.id);
          });

          test('then only its commands go in, no /compact before them.', () {
            expect(typed, ['/model claude-opus-5-5', '/effort high']);
          });
        });
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
