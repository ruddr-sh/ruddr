import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../chats/support/compaction_world.dart'
    show claudeEnqueue, claudePopAll;
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart' show agentError, failureOf;
import '../transcripts/support/fixtures.dart';
import 'support/pull_world.dart';

void main() {
  withServerpod('Pulling across other input', (sessionBuilder, _) {
    final at = DateTime.utc(2026, 11, 10, 18);

    group(
      'Given your "Run tests." and "Check lint." queued in a working Claude chat with an empty box,',
      () {
        late PullWorld world;

        setUpAll(() async {
          world = await PullWorld.start(
            sessionBuilder,
            typedByRuddr: typedThroughHcIn,
          );
          await appendLines(world.path, [
            claudeEnqueue('Run tests.', at),
            claudeEnqueue('Check lint.', at.add(const Duration(seconds: 1))),
          ]);
          world.showBox('Press up to edit queued messages');
        });

        test(
          'when Up empties the box and a new member message quotes "Run tests." while the pull reads its transcript, '
          'then both of your messages return to the composer.',
          () async {
            world.onUp([
              claudePopAll('Run tests.', at.add(const Duration(seconds: 2))),
              claudePopAll('Check lint.', at.add(const Duration(seconds: 2))),
              claudeEnqueue(
                '<hc from="t9 helper">I finished "Run tests."; waiting for review.</hc>',
                at.add(const Duration(seconds: 3)),
              ),
            ]);

            final answer = await world.pulls.pull(world.agent.chatId);

            expect(answer?.text, 'Run tests.\nCheck lint.');
          },
        );
      },
    );

    group(
      'Given your "Fix it." queued and Claude blocked on its permission dialog with no input box visible,',
      () {
        late PullWorld world;

        setUpAll(() async {
          world = await PullWorld.start(
            sessionBuilder,
            typedByRuddr: typedThroughHcIn,
          );
          await appendLines(world.path, [claudeEnqueue('Fix it.', at)]);
          world.chats.terminals.screens[world.agent.id] =
              'Do you want to proceed?\n❯ 1. Yes\n  2. No';
          world.chats.terminals.status(world.agent.id, 'blocked');
          await until(
            () =>
                world.chats.agents.agentOf(world.agent.chatId)?.status?.state ==
                AgentState.blocked,
          );
        });

        group('when you pull its queue,', () {
          late Object? refusal;
          late List<String> pressed;

          setUpAll(() async {
            refusal = await failureOf(
              () => world.pulls.pull(world.agent.chatId),
            );
            pressed = world.pressed;
          });

          test(
            'then it is refused as blocked because Up would move the dialog choice.',
            () {
              expect(
                refusal,
                agentError(
                  AgentErrorKind.blocked,
                  'a dialog is open in ${world.agent.id}: Up would move its choice',
                ),
              );
            },
          );

          test('then no key is pressed.', () {
            expect(pressed, isEmpty);
          });
        });
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
