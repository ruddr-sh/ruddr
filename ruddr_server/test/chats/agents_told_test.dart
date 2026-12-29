import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/agents/model_reads.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../contract/support/kit.dart';
import '../contract/support/player.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../transcripts/support/fixtures.dart' show scratchFolder;
import 'support/pause_world.dart';
import 'support/pick_fixtures.dart' show listing;

/// What an agent can do reaches the apps as it changes, with their chats open
/// (S534): Codex sets a goal only where none of its account's models has a
/// persistent mode, so its list of models read anew may give or take the box's
/// goal.
void main() {
  withServerpod(
    'What an agent can do, as it changes',
    (builder, _) {
      test(
        'Given an app following the chats, Codex keeping a goal there, as its account listed no model with a persistent mode, '
        'when Codex lists its models anew, one with that mode among them, '
        'then the app is told Codex keeps none.',
        () async {
          final kept = '${(await scratchFolder()).path}/models.json';
          await File(kept).writeAsString(
            jsonEncode({
              'codex': [
                {
                  'id': 'gpt-6-luna',
                  'name': 'GPT-6-Luna',
                  'efforts': ['low', 'high'],
                },
              ],
            }),
          );
          final reads = ModelReads(
            keptAt: kept,
            programs: {
              AgentKind.codex: Player(
                Kit.named('codex'),
              ).programTaking('models.jsonl'),
            },
          );
          addTearDown(reads.close);
          final world = await PauseWorld.start(
            builder,
            models: await listing(
              'codex:\n  models:\n    Luna: gpt-6-luna\n',
              reads: reads,
            ),
          );
          final told = <ChatListEvent>[];
          final following = world.list.watchList().listen(told.add);
          addTearDown(following.cancel);
          await until(() => told.isNotEmpty, what: 'the chats told');

          await reads.read(AgentKind.codex);
          await until(
            () => told.any((event) => event.kind == ChatListEventKind.agents),
            what: 'the agents told',
          );

          final codex = told.last.agents!.singleWhere(
            (agent) => agent.kind == AgentKind.codex,
          );
          expect(codex.can, isNot(contains(AgentCan.goals)));
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
