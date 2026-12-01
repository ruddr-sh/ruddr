import 'package:ruddr_server/src/transcripts/pager.dart';
import 'package:test/test.dart';

import '../approvals/support/approval_world.dart'
    show claudeBashCall, claudeCallResult;
import '../integration/test_tools/serverpod_test_tools.dart';
import '../transcripts/support/fixtures.dart' show appendLines;
import 'support/chat_world.dart';
import 'support/compaction_world.dart'
    show claudePrompt, claudeReply, claudeTaskNotice;

/// A page's lead is read from the items before it as before, the chat's map
/// (A171) telling only what they leave untold: a lead they tell whole, its
/// turns, the calls of yours its notices name and the turn its cursor
/// carries, is theirs (SPEC §9.2; quiet.md, a finished job's notice).
void main() {
  withServerpod(
    'A page\'s lead beside the chat\'s map',
    (sessionBuilder, _) {
      late ChatWorld world;

      setUpAll(() async {
        world = await ChatWorld.start(
          sessionBuilder,
          now: () => at(0),
          pager: (adapter) =>
              TranscriptPager(adapter: adapter, window: 64, minItems: 1),
        );
      });

      group(
        'Given your message "Run the suite in the background.", its call toolu_suite and the agent\'s reply "The suite is running.", the chat\'s map read, '
        'then the job\'s notice and the agent\'s reply "All tests passed." written after,',
        () {
          late int chatId;

          setUpAll(() async {
            final agent = await world.launch();
            chatId = agent.chatId;
            final path = await world.recordFor(agent, [
              claudePrompt('yours', 'Run the suite in the background.', at(1)),
              claudeBashCall('suite', 'toolu_suite', 'dart test', at(2)),
              claudeCallResult('suite-result', 'toolu_suite', at(3)),
              claudeReply('started', 'The suite is running.', at(4), tokens: 1),
            ], session: 'job');
            await world.transcripts.map(chatId);
            await appendLines(path, [
              claudeTaskNotice(
                'notice',
                'Background command "dart test" completed (exit code 0)',
                at(5),
                call: 'toolu_suite',
              ),
              claudeReply('done', 'All tests passed.', at(6), tokens: 2),
            ]);
          });

          test(
            'when the newest page is read, '
            'then it holds the agent\'s reply alone, in a turn of yours, as the job\'s call was made in one.',
            () async {
              final page = await world.transcripts.page(chatId);

              expect(
                [page.items.map((item) => item.id).toList(), page.lead?.yours],
                [
                  ['done'],
                  true,
                ],
              );
            },
          );
        },
      );

      group(
        'Given your message "Run the suite in the background.", its call toolu_suite, the agent\'s reply "The suite is running." and the job\'s notice, the chat\'s map read, '
        'then your message "Run these checks." and 1,001 calls of yours written after, and the map read again,',
        () {
          late int chatId;
          late String beforeLaterCalls;

          setUpAll(() async {
            final agent = await world.launch();
            chatId = agent.chatId;
            final path = await world.recordFor(agent, [
              claudePrompt('yours', 'Run the suite in the background.', at(1)),
              claudeBashCall('suite', 'toolu_suite', 'dart test', at(2)),
              claudeCallResult('suite-result', 'toolu_suite', at(3)),
              claudeReply('started', 'The suite is running.', at(4), tokens: 1),
              claudeTaskNotice(
                'notice',
                'Background command "dart test" completed (exit code 0)',
                at(5),
                call: 'toolu_suite',
              ),
            ], session: 'job');
            await world.transcripts.map(chatId);
            await appendLines(path, [
              claudePrompt('later', 'Run these checks.', at(6)),
              for (var n = 0; n < 1001; n++) ...[
                claudeBashCall(
                  'later-$n',
                  'toolu_later$n',
                  'echo $n',
                  at(7 + 2 * n),
                ),
                claudeCallResult('out-$n', 'toolu_later$n', at(8 + 2 * n)),
              ],
            ]);
            final map = await world.transcripts.map(chatId);
            beforeLaterCalls = map.stretches
                .singleWhere(
                  (stretch) => stretch.from == at(5) && stretch.to == at(5),
                )
                .cursor!;
          });

          test(
            'when the page of the job\'s notice is read through the map\'s cursor, '
            'then its lead names the job\'s call as one of yours.',
            () async {
              final page = await world.transcripts.page(
                chatId,
                before: beforeLaterCalls,
              );

              expect(
                [
                  page.items.map((item) => item.id).toList(),
                  page.lead?.yourCalls,
                ],
                [
                  ['notice'],
                  ['toolu_suite'],
                ],
              );
            },
          );
        },
      );

      group(
        'Given three turns, each your message "Check case n.", its call and the agent\'s reply "Case n passed.", read in pages of one item, each page\'s lead told by the items before it,',
        () {
          late int chatId;

          /// Each page of the chat, from its newest back to its first, each
          /// read with the cursor the one after it gave: its lead and its own
          /// cursor.
          Future<List<List<Object?>>> pagesBack() async {
            final pages = <List<Object?>>[];
            String? before;
            do {
              final page = await world.transcripts.page(chatId, before: before);
              pages.add([page.lead?.toJson(), page.before]);
              before = page.before;
            } while (before != null);
            return pages;
          }

          setUpAll(() async {
            final agent = await world.launch();
            chatId = agent.chatId;
            await world.recordFor(agent, [
              for (var n = 1; n <= 3; n++) ...[
                claudePrompt('p$n', 'Check case $n.', at(10 * n)),
                claudeBashCall('c$n', 'toolu_c$n', 'make test', at(10 * n + 1)),
                claudeCallResult('o$n', 'toolu_c$n', at(10 * n + 2)),
                claudeReply(
                  'r$n',
                  'Case $n passed.',
                  at(10 * n + 3),
                  tokens: n,
                ),
              ],
            ], session: 'cases');
          });

          test(
            'when its pages are read back with no map, then with its map read, '
            'then each page\'s lead and cursor, the turn it carries among them, are the same both times.',
            () async {
              final withoutMap = await pagesBack();
              await world.transcripts.map(chatId);
              final withMap = await pagesBack();

              expect(withMap, withoutMap);
            },
          );
        },
      );

      group(
        'Given your message "Run the suite in the background.", forty calls of yours, its call toolu_suite and the agent\'s reply "The suite is running.", read with each page\'s lead read back 2 KB at most, less than the calls, the chat\'s map read, '
        'then the job\'s notice and the agent\'s reply "All tests passed." written after,',
        () {
          late ChatWorld shortLeads;
          late int chatId;

          setUpAll(() async {
            shortLeads = await ChatWorld.start(
              sessionBuilder,
              now: () => at(0),
              pager: (adapter) => TranscriptPager(
                adapter: adapter,
                window: 64,
                minItems: 1,
                maxScan: 2048,
              ),
            );
            final agent = await shortLeads.launch();
            chatId = agent.chatId;
            final path = await shortLeads.recordFor(agent, [
              claudePrompt('yours', 'Run the suite in the background.', at(1)),
              for (var n = 1; n <= 40; n++) ...[
                claudeBashCall('f$n', 'toolu_f$n', 'echo $n', at(2 * n)),
                claudeCallResult('f$n-result', 'toolu_f$n', at(2 * n + 1)),
              ],
              claudeBashCall('suite', 'toolu_suite', 'dart test', at(82)),
              claudeCallResult('suite-result', 'toolu_suite', at(83)),
              claudeReply(
                'started',
                'The suite is running.',
                at(84),
                tokens: 1,
              ),
            ], session: 'job');
            await shortLeads.transcripts.map(chatId);
            await appendLines(path, [
              claudeTaskNotice(
                'notice',
                'Background command "dart test" completed (exit code 0)',
                at(85),
                call: 'toolu_suite',
              ),
              claudeReply('done', 'All tests passed.', at(86), tokens: 2),
            ]);
          });

          test(
            'when the newest page is read, '
            'then its lead is left untold, never the agent\'s own turn: the turn of the job\'s call lies further back than a lead reads, and the map keeps no call\'s turn.',
            () async {
              final page = await shortLeads.transcripts.page(chatId);

              expect(
                [page.items.map((item) => item.id).toList(), page.lead],
                [
                  ['done'],
                  isNull,
                ],
              );
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}

/// 10:00 on 30 November, [seconds] seconds on.
DateTime at(int seconds) => DateTime.utc(2026, 11, 30, 10, 0, seconds);
