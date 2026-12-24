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

      group(
        'Given a working Claude chat that queued your "Look" and the mails of t7 and t8 typed after it as one message,',
        () {
          late PullWorld world;
          const first = '<hc from="t7 reviewer">Check the logs.</hc>';
          const second = '<hc from="t8 builder">The build is done.</hc>';
          final at = DateTime.utc(2026, 12, 24, 9);

          setUpAll(() async {
            world = await PullWorld.start(
              builder,
              typedByRuddr: typedThroughHcIn,
            );
            await appendLines(world.path, [
              claudeEnqueue('Look$first$second', at),
            ]);
            world.showBox('Press up to edit queued messages');
          });

          group('when you take the queue back with Up,', () {
            late PulledMessages? answer;

            setUpAll(() async {
              world.onUp([
                claudePopAll(
                  'Look$first$second',
                  at.add(const Duration(seconds: 1)),
                ),
              ]);
              answer = await world.pulls.pull(world.agent.chatId);
            });

            test(
              'then your "Look" alone comes back to the composer (S697).',
              () {
                expect(answer?.text, 'Look');
              },
            );

            test(
              'then each mail is typed back into the agent by itself (S697).',
              () {
                expect(world.typed, [first, second]);
              },
            );
          });
        },
      );

      group(
        'Given a working Claude chat that queued your "Look", then a wake\'s note and a unit\'s, typed one after the other, as one message,',
        () {
          late PullWorld world;
          const wake = '<ruddr-watch>\nwake w1 · try 1 passed\n</ruddr-watch>';
          const step =
              '<ruddr-watch>\nunit U2 · passed, round 1\n</ruddr-watch>';
          final at = DateTime.utc(2026, 12, 24, 9);

          setUpAll(() async {
            world = await PullWorld.start(
              builder,
              typedByRuddr: typedThroughHcIn,
            );
            await appendLines(world.path, [
              claudeEnqueue('Look', at),
              claudeEnqueue('$wake$step', at.add(const Duration(seconds: 1))),
            ]);
            world.showBox('Press up to edit queued messages');
          });

          group('when you take the queue back with Up,', () {
            late PulledMessages? answer;

            setUpAll(() async {
              final pulledAt = at.add(const Duration(seconds: 2));
              world.onUp([
                claudePopAll('Look', pulledAt),
                claudePopAll('$wake$step', pulledAt),
              ]);
              answer = await world.pulls.pull(world.agent.chatId);
            });

            test('then your "Look" comes back to the composer.', () {
              expect(answer?.text, 'Look');
            });

            test(
              'then each note is typed back into the agent by itself (S697).',
              () {
                expect(world.typed, [wake, step]);
              },
            );
          });
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
