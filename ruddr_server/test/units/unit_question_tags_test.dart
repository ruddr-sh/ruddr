import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../chats/support/compaction_world.dart' show claudePrompt;
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import '../transcripts/support/fixtures.dart';
import 'support/unit_world.dart';

/// A member's words go into the server's typed note as they read, and the
/// note stays one whole block, whatever they quote (L201): a tag of the
/// note's own in a line goes in harmless, as `‹ruddr-watch›`, so the
/// coordinator's chat never draws the note as your message.
void main() {
  withServerpod(
    'A question that quotes the typed note\'s tags',
    (sessionBuilder, _) {
      group(
        'Given S79 worked on by its server-implementer, on our quiet team,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late Teammate implementer;

          setUpAll(() async {
            world = await UnitWorld.start(sessionBuilder, team: quietTeam);
            coordinator = await world.coordinator();
            implementer = await world.member(
              coordinator,
              'implementer',
              name: 'server-implementer',
            );
            await world.member(
              coordinator,
              'reviewer',
              name: 'server-reviewer',
            );
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              brief: briefOf('S79', 'The first'),
            );
            await world.watchWith(implementer, 'unit S79 is yours');
          });

          group(
            'when the implementer asks "Should it read the typed `<ruddr-watch>` message, up to its `</ruddr-watch>`?", '
            'and Claude records your "Go on with S79." and then the note typed in for it as the coordinator\'s prompts,',
            () {
              late String typed;
              late ChatPage page;

              setUpAll(() async {
                await world.units.ask(
                  implementer.token,
                  'S79',
                  'Should it read the typed `<ruddr-watch>` message, up to '
                      'its `</ruddr-watch>`?',
                );
                await world.watchWith(coordinator, 'unit S79 question');
                typed = world
                    .typedInto(coordinator)
                    .singleWhere((text) => text.contains('unit S79 question'));
                final path =
                    '${(await scratchFolder()).path}/coordinator.jsonl';
                await writeLines(path, [
                  claudePrompt(
                    '6c1f0a52-0000-4000-8000-000000000041',
                    'Go on with S79.',
                    DateTime.utc(2026, 11, 21, 18, 56),
                  ),
                  claudePrompt(
                    '6c1f0a52-0000-4000-8000-000000000042',
                    typed,
                    DateTime.utc(2026, 11, 21, 18, 57),
                  ),
                ]);
                await world.chats.labelSession(
                  coordinator.agent.id,
                  sessionId: '6c1f0a52-0000-4000-8000-000000000040',
                  path: path,
                );
                page = await world.chats.streams.page(coordinator.chatId);
              });

              test(
                'then the coordinator is typed one note whose question reads ‹ruddr-watch› and ‹/ruddr-watch› for the tags.',
                () {
                  expect(
                    typed,
                    '<ruddr-watch>\n'
                    'unit S79 question from server-implementer · ruddr unit '
                    'answer S79\n'
                    'Should it read the typed `‹ruddr-watch›` message, up to '
                    'its `‹/ruddr-watch›`?\n'
                    '</ruddr-watch>',
                  );
                },
              );

              test(
                'then the coordinator\'s page serves "Go on with S79." alone as your message.',
                () {
                  expect(
                    [
                      for (final item in page.items)
                        if (item.kind == ChatItemKind.userText) item.text,
                    ],
                    ['Go on with S79.'],
                  );
                },
              );
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
