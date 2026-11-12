import 'dart:convert';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/pager.dart';
import 'package:test/test.dart';

import '../approvals/support/approval_world.dart'
    show claudeBashCall, claudeCallResult;
import '../integration/test_tools/serverpod_test_tools.dart';
import '../transcripts/support/fixtures.dart';
import 'support/chat_world.dart';
import 'support/compaction_world.dart' show claudePrompt, claudeReply;

/// Each page of a chat carries its lead (S74; SPEC §9.2): what the app's
/// thread holds as it reaches the page's first item, by entriesOf's names
/// (thread.dart), read from the lines before it. Whether the turn is yours:
/// your message starts a turn of yours; another agent's mail, or your note
/// on a decision, right after the agent's words starts one you didn't
/// start; a finished job's notice there starts one of yours when the call
/// that left the job running was made in one. Whether the turn ended: the
/// agent's latest step was its words. And the calls made in turns of yours
/// that the page's notices name.
void main() {
  withServerpod('A page\'s lead', (sessionBuilder, _) {
    /// The chats' recorded lines, by chat, as the server's records give
    /// its pages.
    final recorded = <int, List<ChatItem>>{};
    late ChatWorld world;

    setUpAll(() async {
      world = await ChatWorld.start(
        sessionBuilder,
        now: () => DateTime.utc(2026, 11, 11, 9),
        recordedLines: (chatId) => recorded[chatId] ?? const [],
        pager: (adapter) => TranscriptPager(
          adapter: adapter,
          window: 64,
          minItems: 1,
        ),
      );
    });

    /// [minute]:[second] past 10:00 on the day the chats were made, at 9:00.
    DateTime at(int minute, [int second = 0]) =>
        DateTime.utc(2026, 11, 11, 10, minute, second);

    /// A chat of [kind] whose one transcript is [lines].
    Future<AgentView> chatOf(AgentKind kind, List<String> lines) async {
      final agent = await world.launch(kind: kind);
      final path = '${(await scratchFolder()).path}/session.jsonl';
      await writeLines(path, lines);
      await world.labelSession(agent.id, sessionId: 'session', path: path);
      return agent;
    }

    /// [page]'s lead by entriesOf's names, or null when it has none.
    Map<String, Object>? leadOf(ChatPage page) => switch (page.lead) {
      final lead? => {
        'yours': lead.yours,
        'turnEnded': lead.turnEnded,
        'yourCalls': lead.yourCalls,
      },
      null => null,
    };

    /// [count] calls of Bash on `ls lib/src`, each with its result, from
    /// [minute] past 10:00 on.
    List<String> claudeCalls(int count, int minute) => [
      for (var i = 0; i < count; i++) ...[
        claudeBashCall('call-$i', 'toolu_ls$i', 'ls lib/src', at(minute, i)),
        claudeCallResult('result-$i', 'toolu_ls$i', at(minute, i)),
      ],
    ];

    /// Claude's line for a finished job's notice that names its call
    /// [callId], as Claude takes one at rest.
    String claudeJobNotice(String id, String callId, DateTime time) =>
        jsonEncode({
          'type': 'user',
          'uuid': id,
          'timestamp': time.toIso8601String(),
          'message': {
            'role': 'user',
            'content':
                '<task-notification>\n'
                '<task-id>b4vxvosu8</task-id>\n'
                '<tool-use-id>$callId</tool-use-id>\n'
                '<status>completed</status>\n'
                '<summary>Background command "dart test" completed (exit '
                'code 0)</summary>\n'
                '</task-notification>',
          },
          'origin': {'kind': 'task-notification', 'producer': 'session-task'},
        });

    /// Codex's line for a message that went in, [text].
    String codexMessage(String id, String text, DateTime time) => jsonEncode({
      'timestamp': time.toIso8601String(),
      'type': 'event_msg',
      'payload': {
        'type': 'item_completed',
        'item': {
          'type': 'UserMessage',
          'id': id,
          'content': [
            {'text': text},
          ],
        },
      },
    });

    /// Codex's line for its words [text].
    String codexReply(String id, String text, DateTime time) => jsonEncode({
      'timestamp': time.toIso8601String(),
      'type': 'event_msg',
      'payload': {
        'type': 'item_completed',
        'item': {
          'type': 'AgentMessage',
          'id': id,
          'content': [
            {'type': 'Text', 'text': text},
          ],
        },
      },
    });

    /// [count] commands `ls lib/src` Codex ran, from [minute] past 10:00 on.
    List<String> codexCommands(int count, int minute) => [
      for (var i = 0; i < count; i++)
        jsonEncode({
          'timestamp': at(minute, i).toIso8601String(),
          'type': 'event_msg',
          'payload': {
            'type': 'item_completed',
            'item': {
              'type': 'CommandExecution',
              'id': 'command-$i',
              'command': 'ls lib/src',
              'aggregated_output': 'pager.dart\n',
            },
          },
        }),
    ];

    group(
      'Given a Claude chat whose turn of yours, "Check the parser.", runs 10 calls of Bash, '
      'after the agent\'s answer to another agent\'s mail,',
      () {
        late AgentView agent;

        setUpAll(() async {
          agent = await chatOf(AgentKind.claude, [
            claudePrompt(
              'mail',
              '<hc from="t4n reviewer">Review the parser.</hc>',
              at(0),
            ),
            claudeReply('reviewed', 'Reviewed.', at(1), tokens: 20000),
            claudePrompt('yours', 'Check the parser.', at(2)),
            ...claudeCalls(10, 3),
          ]);
        });

        test(
          'when its newest page is read, '
          'then its lead is in your turn, which goes on, with no calls.',
          () async {
            final page = await world.streams.page(agent.chatId);

            expect(leadOf(page), {
              'yours': true,
              'turnEnded': false,
              'yourCalls': <String>[],
            });
          },
        );
      },
    );

    group(
      'Given a Claude chat whose turn another agent\'s mail "Review the parser." started, after the agent\'s answer to you, '
      'runs 10 calls of Bash,',
      () {
        late AgentView agent;

        setUpAll(() async {
          agent = await chatOf(AgentKind.claude, [
            claudePrompt('yours', 'Check the parser.', at(0)),
            claudeReply('checked', 'Checked.', at(1), tokens: 20000),
            claudePrompt(
              'mail',
              '<hc from="t4n reviewer">Review the parser.</hc>',
              at(2),
            ),
            ...claudeCalls(10, 3),
          ]);
        });

        test(
          'when its newest page is read, '
          'then its lead is in a turn you didn\'t start, which goes on.',
          () async {
            final page = await world.streams.page(agent.chatId);

            expect(leadOf(page), {
              'yours': false,
              'turnEnded': false,
              'yourCalls': <String>[],
            });
          },
        );
      },
    );

    group(
      'Given two Claude chats whose last line is another agent\'s mail "Inspect the tests." after your turn "Inspect the parser.", '
      'the first\'s right after the agent\'s words, the second\'s after its call of Bash and the call\'s result,',
      () {
        late AgentView words;
        late AgentView call;

        setUpAll(() async {
          words = await chatOf(AgentKind.claude, [
            claudePrompt('yours', 'Inspect the parser.', at(0)),
            claudeReply('inspected', 'I inspected it.', at(1), tokens: 20000),
            claudePrompt(
              'mail',
              '<hc from="t77 reviewer">Inspect the tests.</hc>',
              at(4),
            ),
          ]);
          call = await chatOf(AgentKind.claude, [
            claudePrompt('yours', 'Inspect the parser.', at(0)),
            claudeReply('inspected', 'I inspected it.', at(1), tokens: 20000),
            claudeBashCall('ls', 'toolu_ls', 'ls lib', at(2)),
            claudeCallResult('ls-result', 'toolu_ls', at(2)),
            claudePrompt(
              'mail',
              '<hc from="t77 reviewer">Inspect the tests.</hc>',
              at(4),
            ),
          ]);
        });

        test(
          'when their newest pages, each that mail alone, are read, '
          'then the first\'s lead says your turn ended, so the mail starts one, '
          'and the second\'s that it goes on, so the mail comes within it.',
          () async {
            final afterWords = await world.streams.page(words.chatId);
            final afterCall = await world.streams.page(call.chatId);

            expect(
              [afterWords.items.single.id, afterCall.items.single.id],
              ['mail', 'mail'],
            );
            expect(
              [leadOf(afterWords), leadOf(afterCall)],
              [
                {'yours': true, 'turnEnded': true, 'yourCalls': <String>[]},
                {'yours': true, 'turnEnded': false, 'yourCalls': <String>[]},
              ],
            );
          },
        );
      },
    );

    group(
      'Given a Claude chat whose turn the notice of a job "dart test" started, '
      'the job left running by its call of Bash in your turn "Run the suite in the background.", '
      'after another agent\'s mail and the agent\'s words ending your turn, '
      'runs 10 calls of Bash,',
      () {
        late AgentView agent;

        setUpAll(() async {
          agent = await chatOf(AgentKind.claude, [
            claudePrompt(
              'mail',
              '<hc from="t4n reviewer">Review the parser.</hc>',
              at(0),
            ),
            claudeReply('reviewed', 'Reviewed.', at(1), tokens: 20000),
            claudePrompt('yours', 'Run the suite in the background.', at(2)),
            claudeBashCall('suite', 'toolu_suite', 'dart test', at(3)),
            claudeCallResult('suite-result', 'toolu_suite', at(3)),
            claudeReply(
              'started',
              'It runs; I will say when it ends.',
              at(4),
              tokens: 21000,
            ),
            claudeJobNotice('notice', 'toolu_suite', at(5)),
            ...claudeCalls(10, 6),
          ]);
        });

        test(
          'when its newest page is read, '
          'then its lead is in a turn of yours, which goes on.',
          () async {
            final page = await world.streams.page(agent.chatId);

            expect(leadOf(page), {
              'yours': true,
              'turnEnded': false,
              'yourCalls': <String>[],
            });
          },
        );
      },
    );

    group(
      'Given a Claude chat whose last line is the notice of a job "dart test", '
      'after the agent\'s words ending the turn another agent\'s mail started, '
      'the job left running by its call of Bash toolu_suite in your turn "Run the suite in the background." before the mail,',
      () {
        late AgentView agent;

        setUpAll(() async {
          agent = await chatOf(AgentKind.claude, [
            claudePrompt('yours', 'Run the suite in the background.', at(0)),
            claudeBashCall('suite', 'toolu_suite', 'dart test', at(1)),
            claudeCallResult('suite-result', 'toolu_suite', at(1)),
            claudeReply(
              'started',
              'It runs; I will say when it ends.',
              at(2),
              tokens: 21000,
            ),
            claudePrompt(
              'mail',
              '<hc from="t4n reviewer">Review the parser.</hc>',
              at(3),
            ),
            ...claudeCalls(4, 4),
            claudeReply(
              'reviewed',
              'Reviewed: the parser reads each line once, and keeps nothing '
                  'it does not draw.',
              at(5),
              tokens: 22000,
            ),
            claudeJobNotice('notice', 'toolu_suite', at(6)),
          ]);
        });

        test(
          'when its newest page, that notice alone, is read, '
          'then its lead is in the turn you didn\'t start, which ended, '
          'and names toolu_suite as made in a turn of yours.',
          () async {
            final page = await world.streams.page(agent.chatId);

            expect(page.items.single.id, 'notice');
            expect(leadOf(page), {
              'yours': false,
              'turnEnded': true,
              'yourCalls': ['toolu_suite'],
            });
          },
        );
      },
    );

    group(
      'Given a Claude chat whose agent\'s words ended your turn "Check the parser.", '
      'then your note on its decision, then 10 calls of Bash,',
      () {
        late AgentView agent;

        setUpAll(() async {
          agent = await chatOf(AgentKind.claude, [
            claudePrompt('yours', 'Check the parser.', at(0)),
            claudeReply('checked', 'Checked.', at(1), tokens: 20000),
            ...claudeCalls(10, 3),
          ]);
          recorded[agent.chatId] = [
            ChatItem(
              id: 'decision:7:n1',
              kind: ChatItemKind.decisionLine,
              truncated: false,
              running: false,
              queued: false,
              decisionId: 7,
              entry: DecisionEntry(
                id: 'n1',
                kind: DecisionEntryKind.note,
                at: at(2),
                pin: 'A',
                text: 'Too small',
              ),
              at: at(2),
            ),
          ];
        });

        test(
          'when its newest page is read, '
          'then its lead is in a turn you didn\'t start, which goes on.',
          () async {
            final page = await world.streams.page(agent.chatId);

            expect(leadOf(page), {
              'yours': false,
              'turnEnded': false,
              'yourCalls': <String>[],
            });
          },
        );
      },
    );

    group(
      'Given a Claude chat whose last line is your message "Check the parser.", '
      'after the agent\'s long answer to another agent\'s mail,',
      () {
        late AgentView agent;

        setUpAll(() async {
          agent = await chatOf(AgentKind.claude, [
            claudePrompt(
              'mail',
              '<hc from="t4n reviewer">Review the parser.</hc>',
              at(0),
            ),
            claudeReply(
              'reviewed',
              'Reviewed: the parser reads each line once, and keeps nothing '
                  'it does not draw.',
              at(1),
              tokens: 20000,
            ),
            claudePrompt('yours', 'Check the parser.', at(2)),
          ]);
        });

        test(
          'when its newest page, that message alone, is read, '
          'then its lead is in the turn the mail started, which ended.',
          () async {
            final page = await world.streams.page(agent.chatId);

            expect(page.items.single.text, 'Check the parser.');
            expect(leadOf(page), {
              'yours': false,
              'turnEnded': true,
              'yourCalls': <String>[],
            });
          },
        );
      },
    );

    group(
      'Given a Claude chat that began with another agent\'s mail "Review the parser.", '
      'then the agent\'s answer,',
      () {
        late AgentView agent;

        setUpAll(() async {
          agent = await chatOf(AgentKind.claude, [
            claudePrompt(
              'mail',
              '<hc from="t4n reviewer">Review the parser.</hc>',
              at(0),
            ),
            claudeReply('reviewed', 'Reviewed.', at(1), tokens: 20000),
          ]);
        });

        test(
          'when its pages are read back to the chat\'s start, '
          'then the oldest, which begins with that mail, leads as the chat begins: '
          'in a turn of yours that ended, with no calls.',
          () async {
            var page = await world.streams.page(agent.chatId);
            while (page.before != null) {
              page = await world.streams.page(
                agent.chatId,
                before: page.before,
              );
            }

            expect(page.items.first.kind, ChatItemKind.fromAgent);
            expect(leadOf(page), {
              'yours': true,
              'turnEnded': true,
              'yourCalls': <String>[],
            });
          },
        );
      },
    );

    group(
      'Given a Claude chat whose turn of yours, "Plan the parser.", ran a call of Bash and ended with the agent\'s words, '
      'then another agent\'s mail "Review the parser." started a turn of 4 calls of Bash,',
      () {
        late AgentView agent;

        setUpAll(() async {
          agent = await chatOf(AgentKind.claude, [
            claudePrompt('plan', 'Plan the parser.', at(0)),
            claudeBashCall('plan-call', 'toolu_plan', 'ls lib', at(0, 30)),
            claudeCallResult('plan-result', 'toolu_plan', at(0, 30)),
            claudeReply('planned', 'Planned.', at(1), tokens: 20000),
            claudePrompt(
              'mail',
              '<hc from="t4n reviewer">Review the parser.</hc>',
              at(2),
            ),
            ...claudeCalls(4, 3),
          ]);
        });

        test(
          'when its pages are read back to the chat\'s start, '
          'then each leads as entriesOf stands before its first item: '
          'in your turn up to the mail, ended once the agent\'s words came, and in the mail\'s turn after it.',
          () async {
            final pages = [await world.streams.page(agent.chatId)];
            while (pages.last.before != null) {
              pages.add(
                await world.streams.page(
                  agent.chatId,
                  before: pages.last.before,
                ),
              );
            }

            // What entriesOf holds before each item, by the item's id.
            Map<String, Object> lead(bool yours, bool turnEnded) => {
              'yours': yours,
              'turnEnded': turnEnded,
              'yourCalls': <String>[],
            };
            final before = {
              'plan': lead(true, true),
              'plan-call': lead(true, false),
              'plan-result': lead(true, false),
              'planned': lead(true, false),
              'mail': lead(true, true),
              for (var i = 0; i < 4; i++) ...{
                'call-$i': lead(false, false),
                'result-$i': lead(false, false),
              },
            };
            expect(
              [
                for (final page in pages)
                  {'begins': page.items.first.id, 'lead': leadOf(page)},
              ],
              [
                for (final page in pages)
                  {
                    'begins': page.items.first.id,
                    'lead': before[page.items.first.id],
                  },
              ],
            );
          },
        );
      },
    );

    group(
      'Given a Codex chat whose turn of yours, "Check the parser.", runs 10 commands, '
      'after the agent\'s answer to another agent\'s mail,',
      () {
        late AgentView agent;

        setUpAll(() async {
          agent = await chatOf(AgentKind.codex, [
            codexMessage(
              'mail',
              '<hc from="t4n reviewer">Review the parser.</hc>',
              at(0),
            ),
            codexReply('reviewed', 'Reviewed.', at(1)),
            codexMessage('yours', 'Check the parser.', at(2)),
            ...codexCommands(10, 3),
          ]);
        });

        test(
          'when its newest page is read, '
          'then its lead is in your turn, which goes on, with no calls.',
          () async {
            final page = await world.streams.page(agent.chatId);

            expect(leadOf(page), {
              'yours': true,
              'turnEnded': false,
              'yourCalls': <String>[],
            });
          },
        );
      },
    );

    group(
      'Given a Codex chat whose turn another agent\'s mail "Review the parser." started, after the agent\'s answer to you, '
      'runs 10 commands,',
      () {
        late AgentView agent;

        setUpAll(() async {
          agent = await chatOf(AgentKind.codex, [
            codexMessage('yours', 'Check the parser.', at(0)),
            codexReply('checked', 'Checked.', at(1)),
            codexMessage(
              'mail',
              '<hc from="t4n reviewer">Review the parser.</hc>',
              at(2),
            ),
            ...codexCommands(10, 3),
          ]);
        });

        test(
          'when its newest page is read, '
          'then its lead is in a turn you didn\'t start, which goes on.',
          () async {
            final page = await world.streams.page(agent.chatId);

            expect(leadOf(page), {
              'yours': false,
              'turnEnded': false,
              'yourCalls': <String>[],
            });
          },
        );
      },
    );

    group(
      'Given a Codex chat whose last line is your message "Check the parser.", '
      'after the agent\'s long answer to another agent\'s mail,',
      () {
        late AgentView agent;

        setUpAll(() async {
          agent = await chatOf(AgentKind.codex, [
            codexMessage(
              'mail',
              '<hc from="t4n reviewer">Review the parser.</hc>',
              at(0),
            ),
            codexReply(
              'reviewed',
              'Reviewed: the parser reads each line once, and keeps nothing '
                  'it does not draw, so a page of it is drawn as it comes.',
              at(1),
            ),
            codexMessage('yours', 'Check the parser.', at(2)),
          ]);
        });

        test(
          'when its newest page, that message alone, is read, '
          'then its lead is in the turn the mail started, which ended.',
          () async {
            final page = await world.streams.page(agent.chatId);

            expect(page.items.single.text, 'Check the parser.');
            expect(leadOf(page), {
              'yours': false,
              'turnEnded': true,
              'yourCalls': <String>[],
            });
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);

  withServerpod('A page\'s lead, past the scan', (sessionBuilder, _) {
    group(
      'Given a server whose pages stop scanning once past 4096 bytes, '
      'and a Claude chat whose turn another agent\'s mail started, after the agent\'s answer to you, '
      'runs 40 calls of Bash, more than 4096 bytes of them,',
      () {
        late ChatWorld world;
        late AgentView agent;

        setUpAll(() async {
          world = await ChatWorld.start(
            sessionBuilder,
            now: () => DateTime.utc(2026, 11, 11, 9),
            pager: (adapter) => TranscriptPager(
              adapter: adapter,
              window: 64,
              minItems: 1,
              maxScan: 4096,
            ),
          );
          agent = await world.launch();
          final path = '${(await scratchFolder()).path}/session.jsonl';
          await writeLines(path, [
            claudePrompt(
              'yours',
              'Check the parser.',
              DateTime.utc(2026, 11, 11, 10),
            ),
            claudeReply(
              'checked',
              'Checked.',
              DateTime.utc(2026, 11, 11, 10, 1),
              tokens: 20000,
            ),
            claudePrompt(
              'mail',
              '<hc from="t4n reviewer">Review the parser.</hc>',
              DateTime.utc(2026, 11, 11, 10, 2),
            ),
            for (var i = 0; i < 40; i++) ...[
              claudeBashCall(
                'call-$i',
                'toolu_ls$i',
                'ls lib/src',
                DateTime.utc(2026, 11, 11, 10, 3, i),
              ),
              claudeCallResult(
                'result-$i',
                'toolu_ls$i',
                DateTime.utc(2026, 11, 11, 10, 3, i),
              ),
            ],
          ]);
          await world.labelSession(agent.id, sessionId: 'session', path: path);
        });

        test(
          'when its newest page is read, '
          'then it has no lead: what tells it lies further back than a page scans.',
          () async {
            final page = await world.streams.page(agent.chatId);

            expect(page.lead, isNull);
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
