import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../agents/support/timer_gate.dart';
import '../chats/support/compaction_world.dart' show claudePrompt;
import '../chats/support/link_lines.dart';
import '../github/support/harbor_pulls.dart';
import '../github/support/pull_shapes.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/chat_ons.dart';

/// What the chats in front of a device ask of GitHub for what they're on (S1027):
/// nothing beside the cards' one question a repository a minute (S1022). GitHub is
/// a stand-in with made-up pull requests of harbor-dev/harbor.
void main() {
  withServerpod(
    'What the chats in front ask GitHub',
    (sessionBuilder, _) {
      group(
        'Given ten chats that a device shows since 12:00, in each of which you linked another of harbor\'s open PRs #21 to #30, all read,',
        () {
          late DateTime clock;
          late TimerGate minutes;
          late HarborPulls harbor;
          late int asked;

          setUp(() async {
            const every = Duration(minutes: 1);
            clock = DateTime.utc(2026, 12, 10, 12);
            minutes = TimerGate(every, periodic: true);
            harbor = await minutes.run(
              () => harborPulls(
                sessionBuilder,
                typesNotes: true,
                pullEvery: every,
                now: () => clock,
              ),
            );
            final numbers = [for (var at = 21; at <= 30; at++) at];
            await harbor.putMany(numbers, updated: DateTime.utc(2026, 12, 9));
            for (final number in numbers) {
              final chat = await harbor.world.coordinatorInRepository(
                harbor.checkout,
              );
              await harbor.world.recordFor(chat, [
                claudePrompt(
                  'links-$number',
                  'https://github.com/harbor-dev/harbor/pull/$number',
                  DateTime.utc(2026, 12, 10, 9),
                ),
              ], session: 's1027-asks-$number');
              final told = await minutes.run(
                () => followingOn(harbor.world, chat.chatId),
              );
              await until(
                () => told.last.pulls.firstOrNull?.pull?.checks != null,
                what: '#$number\'s checks',
              );
            }
            asked = harbor.github.requests.length;
          });

          test(
            'when the minutes of 12:02 and 12:03 come, '
            'then GitHub is asked twice, of all ten each time, and nothing else.',
            () async {
              List<List<int>> questions() =>
                  harbor.github.pullsAsked('PullCards', past: asked);
              clock = DateTime.utc(2026, 12, 10, 12, 2);
              minutes.fireEach();
              await until(
                () => questions().length == 1,
                what: 'the first minute\'s question',
              );
              clock = DateTime.utc(2026, 12, 10, 12, 3);
              minutes.fireEach();
              await until(
                () => questions().length == 2,
                what: 'the second minute\'s question',
              );

              expect(
                [
                  for (final question in questions()) [...question]..sort(),
                  harbor.github.requests.length - asked,
                ],
                [
                  [21, 22, 23, 24, 25, 26, 27, 28, 29, 30],
                  [21, 22, 23, 24, 25, 26, 27, 28, 29, 30],
                  2,
                ],
              );
            },
          );
        },
      );

      group(
        'Given a chat whose agent, in one call on December 4, opened harbor\'s issue #8 with gh and read #9, which you opened on December 1, shown on a device that has it on #8 alone,',
        () {
          late HarborPulls harbor;
          late int chatId;

          setUp(() async {
            harbor = await harborPulls(sessionBuilder, typesNotes: true);
            for (final (number, day) in const [(8, 4), (9, 1)]) {
              harbor.putIssueWhole(
                issueShape(
                  repository: HarborPulls.repository,
                  number: number,
                  title: 'Oil the crane',
                  author: 'sam',
                  at: DateTime.utc(2026, 12, day, 12),
                ),
              );
            }
            final chat = await harbor.world.coordinatorInRepository(
              harbor.checkout,
            );
            chatId = chat.chatId;
            await harbor.world.recordFor(chat, [
              claudeToolUse('toolu_both', 'Bash', {
                'command':
                    'gh issue create --title "Oil the crane" --body "" && '
                    'gh issue view 9 --json url -q .url',
              }, DateTime.utc(2026, 12, 4, 12)),
              claudeOutput(
                'both',
                'toolu_both',
                'https://github.com/harbor-dev/harbor/issues/8\n'
                    'https://github.com/harbor-dev/harbor/issues/9',
                DateTime.utc(2026, 12, 4, 12),
              ),
            ], session: 's1027-asked-once');
            final told = await followingOn(harbor.world, chatId);
            await untilOn(told, issues: [8]);
          });

          test(
            'when the server starts again, and a device shows the chat, '
            'then it is on #8 at once, and GitHub is not asked for #9 again.',
            () async {
              final asked = harbor.github.questions('PullCards').length;
              await harbor.restart();
              final told = await followingOn(harbor.world, chatId);
              await until(
                () => harbor.github.questions('PullCards').length > asked,
                what: '#8 asked for again',
              );

              expect(
                [
                  linesOn(told.first),
                  harbor.github
                      .questions('PullCards')
                      .skip(asked)
                      .any((question) => question.body.contains('number: 9')),
                ],
                [
                  ['#8 Oil the crane · open · opened here'],
                  false,
                ],
              );
            },
          );
        },
      );

      group(
        'Given a chat in which you linked harbor\'s issue #7, and GitHub that answers no question for it,',
        () {
          late HarborPulls harbor;
          late int chatId;

          setUp(() async {
            harbor = await harborPulls(sessionBuilder, typesNotes: true);
            harbor.github.stops = (question, _) => question == 'PullCards';
            addTearDown(() => harbor.github.stops = null);
            final chat = await harbor.world.coordinatorInRepository(
              harbor.checkout,
            );
            chatId = chat.chatId;
            await harbor.world.recordFor(chat, [
              claudePrompt(
                'links',
                'https://github.com/harbor-dev/harbor/issues/7',
                DateTime.utc(2026, 12, 10, 9),
              ),
            ], session: 's1027-unread');
          });

          test(
            'when a device shows the chat, '
            'then it is on #7, by its address alone.',
            () async {
              final told = await followingOn(harbor.world, chatId);
              await untilOn(told, issues: [7]);
              final ChatIssue(:repository, :number, :title, :open) =
                  told.last.issues.single;

              expect(
                [repository, number, title, open],
                ['harbor-dev/harbor', 7, null, null],
              );
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
