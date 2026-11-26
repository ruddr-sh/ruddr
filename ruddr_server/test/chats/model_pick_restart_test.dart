import 'dart:io';

import 'package:ruddr_server/src/agents/model_lists.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../transcripts/support/fixtures.dart';
import 'support/compaction_world.dart'
    show claudePrompt, claudeReply, claudeTurnEnd;
import 'support/pause_world.dart';
import 'support/relaunch_fixtures.dart';

/// A pick that waits while the server is away is typed in once it starts
/// again (S85; picker.md, When a pick applies, p9 D).
void main() {
  withServerpod('A pick waiting across a restart', (builder, _) {
    group(
      'Given a Claude chat on Haiku · low, reporting session "s85-restart", hc saying it works, picked to run on Opus at high, its server stopped and its turn ended since, idle, whose Claude does nothing on /compact and names on its status line what /model and /effort set,',
      () {
        late PauseWorld before;
        late AgentView agent;
        late ModelLists models;

        setUpAll(() async {
          final file = File('${(await scratchFolder()).path}/models.yaml');
          await file.writeAsString(
            'claude:\n  models:\n    Haiku: claude-haiku-5-5\n    Opus: claude-opus-5-5\n  efforts: [low, high]\n',
          );
          models = ModelLists(path: file.path);
          before = await PauseWorld.start(
            builder,
            models: models,
            picking: (
              compactionLimit: const Duration(milliseconds: 300),
              takeWithin: const Duration(milliseconds: 300),
            ),
          );
          agent = await claudeIn(
            before,
            session: 's85-restart',
            model: 'claude-haiku-5-5',
            effort: 'low',
            state: 'working',
          );
          before.terminals.label(agent.id, {
            'ruddr.model': 'claude-haiku-5-5',
            'ruddr.effort': 'low',
          });
          await before.picks!.pick(
            agent.chatId,
            model: 'Opus',
            effort: 'high',
          );
          await before.close();
          final ended = DateTime.now().toUtc();
          await appendLines(transcriptOf(before, agent), [
            claudePrompt('next', 'Go on', ended),
            claudeReply('went', 'Went on.', ended, tokens: 41000),
            claudeTurnEnd('went-end', ended),
          ]);
          before.terminals.status(agent.id, 'idle');
          before.terminals.answeringSend = (terminal, text) {
            if (text.startsWith('/model ')) {
              before.terminals.label(terminal, {
                'ruddr.model': text.substring('/model '.length),
              });
            }
            if (text.startsWith('/effort ')) {
              before.terminals.label(terminal, {
                'ruddr.effort': text.substring('/effort '.length),
              });
            }
          };
        });

        group('when the server starts again,', () {
          late PauseWorld after;

          setUpAll(() async {
            after = await PauseWorld.start(
              builder,
              core: before.core,
              terminals: before.terminals,
              models: models,
              picking: (
                compactionLimit: const Duration(milliseconds: 300),
                takeWithin: const Duration(milliseconds: 300),
              ),
            );
            await until(
              () => after.agents.pickLinesOf(agent.chatId).isNotEmpty,
            );
          });

          test(
            'then its agent is typed /compact, then /model claude-opus-5-5, then /effort high.',
            () {
              expect(after.typedInto(agent.id), [
                '/compact',
                '/model claude-opus-5-5',
                '/effort high',
              ]);
            },
          );

          test('then its row runs on Opus · high, with no pick waiting.', () {
            final row = after.list.rowOf(agent.chatId);

            expect(
              (row?.runsOn?.model, row?.runsOn?.effort, row?.pick),
              ('Opus', 'high', null),
            );
          });
        });
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
