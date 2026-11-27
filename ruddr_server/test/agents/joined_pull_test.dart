import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../chats/support/compaction_world.dart'
    show claudeEnqueue, claudePopAll;
import '../integration/test_tools/serverpod_test_tools.dart';
import '../transcripts/support/fixtures.dart';
import 'support/pull_world.dart';

/// Up takes back a message of yours that Claude's box joined to another
/// agent's mail (L103): your words come back to the composer, and the mail
/// is typed back into the agent, as one alone is (S57).
void main() {
  withServerpod(
    'Taking back a message joined to a mail',
    (builder, _) {
      group(
        'Given a working Claude chat that queued your "Look" and t7\'s mail typed after it as one message,',
        () {
          late PullWorld world;
          const mail = '<hc from="t7 reviewer">Check the logs.</hc>';
          final at = DateTime.utc(2026, 11, 13, 18);

          setUpAll(() async {
            world = await PullWorld.start(
              builder,
              typedByRuddr: typedThroughHcIn,
            );
            await appendLines(world.path, [claudeEnqueue('Look$mail', at)]);
            world.showBox('Press up to edit queued messages');
          });

          group('when you take the queue back with Up,', () {
            late PulledMessages? answer;

            setUpAll(() async {
              world.onUp([
                claudePopAll('Look$mail', at.add(const Duration(seconds: 1))),
              ]);
              answer = await world.pulls.pull(world.agent.chatId);
            });

            test('then your "Look" alone comes back to the composer.', () {
              expect(answer?.text, 'Look');
            });

            test('then t7\'s mail is typed back into the agent.', () {
              expect(world.typed, [mail]);
            });
          });
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
