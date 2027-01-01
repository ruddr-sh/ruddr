import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/chats/background_views.dart';
import 'package:ruddr_server/src/chats/chat_finds.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../contract/support/kit.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../transcripts/support/fixtures.dart';
import '../transcripts/support/subagent_sessions.dart';
import 'support/background_sessions.dart';
import 'support/chat_world.dart';
import 'support/compaction_world.dart'
    show claudeAgentCall, claudeAgentStarted, claudePrompt, claudeReply;
import 'support/handover_fixtures.dart' show handoverModels;
import 'support/pick_fixtures.dart' show listing;

/// What runs beside a chat's turns, as you look at it (S976; chat.md, *What
/// runs under its agent*): where each subagent is, its run as a thread, and what
/// a command printed so far. On S974's and S975's probes of Claude Code 2.1.358
/// and Codex 0.180.0 (test/contract/kits/README.md).
void main() {
  withServerpod(
    'What runs beside a chat\'s turns',
    (sessionBuilder, _) {
      /// The rest of Claude's own lines of subagent [id], past its line [from].
      List<String> restOf(String id, int from) => Kit.named('claude')
          .lines('transcripts/subagents/subagents/agent-$id.jsonl')
          .skip(from)
          .toList();

      group(
        'Given a Claude chat whose subagent "Count the notes" runs `sleep 15`, "Wait 15 seconds" (its lines 1 to 24),',
        () {
          late ChatWorld world;
          late BackgroundViews views;
          late int chatId;
          late String path;

          setUp(() async {
            world = await ChatWorld.start(
              sessionBuilder,
              models: await listing(handoverModels),
            );
            views = viewsOf(world);
            path = await claudeSession(
              'subagents',
              35,
              cut: {claudeCounts: 24},
            );
            chatId = (await withSession(world, AgentKind.claude, path)).chatId;
            await until(
              () => world.list.rowOf(chatId)?.background?.length == 1,
              what: 'its row to tell of its subagent',
            );
          });

          test(
            'when you look at where its subagents are, '
            'then that one is at its call, with its context\'s tokens so far.',
            () async {
              final heard = Heard(views.watchSubagents(chatId));

              final now = await heard.untilTold(
                (now) => now.subagents.singleOrNull?.step != null,
                'its step',
              );

              final SubagentAt(:id, :step, :tokens, :end) =
                  now.subagents.single;
              expect(
                (id, step?.item?.toolSummary, tokens, end),
                (claudeCounts, 'Wait 15 seconds', 2 + 2046 + 12504, null),
              );
            },
          );

          test(
            'when it ends as you look at where its subagents are, '
            'then it says it\'s done, with the tokens and the time its agent\'s notice tells, and no step.',
            () async {
              final heard = Heard(views.watchSubagents(chatId));
              await heard.untilTold(
                (now) => now.subagents.singleOrNull?.step != null,
                'its step',
              );

              await appendLines(
                claudeSubagentPath(path, claudeCounts),
                restOf(claudeCounts, 24),
              );
              await appendLines(path, [
                fixtureLines('claude/subagents.jsonl')[70],
              ]);
              final now = await heard.untilTold(
                (now) => now.subagents.single.end != null,
                'its end',
              );

              final SubagentAt(:step, :tokens, :end, :took) =
                  now.subagents.single;
              expect(
                (step, end?.how, tokens, took),
                (
                  null,
                  RunEnding.done,
                  14734,
                  const Duration(milliseconds: 22742),
                ),
              );
            },
          );

          test(
            'when you look no more, '
            'then its transcript is followed no more.',
            () async {
              final heard = Heard(views.watchSubagents(chatId));
              await heard.untilTold(
                (now) => now.subagents.singleOrNull?.step != null,
                'its step',
              );

              await heard.stop();

              expect(views.followed, 0);
            },
          );

          test(
            'when you open its run, '
            'then it says what it is, before its newest page.',
            () async {
              final heard = Heard(
                views.watchSubagent(chatId, claudeCounts),
              );
              await until(
                () => heard.told.any((told) => told.page != null),
                what: 'its page',
              );

              final run = heard.told.first.run!;
              expect(
                (
                  run.words,
                  run.agentType,
                  run.model,
                  run.startedBy,
                  run.record,
                  run.end,
                ),
                (
                  'Count the notes',
                  'general-purpose',
                  'Haiku',
                  null,
                  RunRecord.live,
                  null,
                ),
              );
            },
          );

          test(
            'when you open its run, '
            'then its page begins with what it was asked, from its chat\'s agent.',
            () async {
              final heard = Heard(
                views.watchSubagent(chatId, claudeCounts),
              );
              await until(
                () => heard.told.any((told) => told.page != null),
                what: 'its page',
              );

              final page = heard.told.firstWhere((told) => told.page != null);
              final asked = page.page!.items.first;
              expect(
                (asked.kind, asked.fromChatId, asked.text!.split(' ').first),
                (ChatItemKind.fromAgent, chatId, 'First'),
              );
            },
          );

          test(
            'when it answers and ends while its run is open, '
            'then its answer comes, then that it\'s done.',
            () async {
              final heard = Heard(
                views.watchSubagent(chatId, claudeCounts),
              );
              await until(
                () => heard.told.any((told) => told.page != null),
                what: 'its page',
              );

              await appendLines(
                claudeSubagentPath(path, claudeCounts),
                restOf(claudeCounts, 24),
              );
              await appendLines(path, [
                fixtureLines('claude/subagents.jsonl')[70],
              ]);
              await until(
                () => heard.told.any((told) => told.run?.end != null),
                what: 'its end',
              );

              final came = [
                for (final told in heard.told)
                  if (told.event?.items?.any(
                        (item) => item.kind == ChatItemKind.assistantText,
                      ) ??
                      false)
                    'answer'
                  else if (told.run?.end case final end?)
                    end.how.name,
              ];
              expect(came.take(2).join(', '), 'answer, done');
            },
          );

          test(
            'when you look for "sleep" in its run, '
            'then what it was asked is found, named by its chat.',
            () async {
              final finds = ChatFinds(
                transcripts: world.transcripts,
                list: world.list,
                nameOf: (_) => null,
              );
              addTearDown(finds.close);

              final found = await untilDone(
                finds.find(chatId, 'sleep', subagent: claudeCounts).toList(),
                'its search',
              );

              final items = found.expand((told) => told.items);
              expect(
                (items.single.kind, items.single.by),
                (ChatFoundKind.mailIn, world.list.shownNameOf(chatId)),
              );
            },
          );
        },
      );

      group(
        'Given a Claude chat whose subagents ended, each its own way (claude/subagents.jsonl to its end),',
        () {
          late ChatWorld world;
          late BackgroundViews views;
          late int chatId;
          late String path;
          late List<String> log;

          setUp(() async {
            world = await ChatWorld.start(sessionBuilder);
            views = viewsOf(world, log: log = []);
            path = await claudeSession('subagents', 1000);
            chatId = (await withSession(world, AgentKind.claude, path)).chatId;
            await until(
              () => world.list.runsOf(chatId)?.ran.isNotEmpty ?? false,
              what: 'the server to know which subagents it started',
            );
          });

          test(
            'when its page is read, '
            'then each call that started one says its end, in their order.',
            () async {
              final page = await world.transcripts.page(chatId);

              expect(
                [
                  for (final item in page.items)
                    if (item.kind == ChatItemKind.toolCall &&
                        item.toolKind == ToolKind.agent)
                      (item.toolSummary, item.ran?.end?.how),
                ],
                [
                  ('Count the notes', RunEnding.done),
                  ('Read one note', RunEnding.done),
                  ('Wait a long while', RunEnding.restart),
                  ('Stop me', RunEnding.stopped),
                ],
              );
            },
          );

          test(
            'when you open the run of "Read one note", '
            'then it says how it ended, and its page has its answer.',
            () async {
              final heard = Heard(views.watchSubagent(chatId, claudeReads));
              await until(
                () => heard.told.any((told) => told.page != null),
                what: 'its page',
              );

              final page = heard.told.firstWhere((told) => told.page != null);
              expect(
                (
                  heard.told.first.run?.end?.how,
                  page.page!.items.last.kind,
                ),
                (RunEnding.done, ChatItemKind.assistantText),
              );
            },
          );

          test(
            'when you open the run of "Read one note" and Claude let its transcript go, '
            'then it says it\'s gone, with what it was, and brings no page.',
            () async {
              await File(claudeSubagentPath(path, claudeReads)).delete();
              final heard = Heard(views.watchSubagent(chatId, claudeReads));

              final told = await heard.untilTold((_) => true, 'its run');

              expect(
                (told.run?.record, told.run?.words, told.page),
                (RunRecord.gone, 'Read one note', null),
              );
            },
          );

          test(
            'when you open the run of "Read one note" while its transcript can\'t be read, and then it can, '
            'then its page comes, though its agent wrote nothing.',
            () async {
              final transcript = claudeSubagentPath(path, claudeReads);
              await setMode(transcript, '000');
              final heard = Heard(views.watchSubagent(chatId, claudeReads));
              await untilUnread(log);
              await setMode(transcript, '600');

              final told = await heard.untilAnyTold(
                (told) => told.page != null,
                'its page',
              );

              expect(
                told.page!.items.last.kind,
                ChatItemKind.assistantText,
              );
            },
          );

          test(
            'when you look at where its subagents are while the transcript of "Wait a long while" can\'t be read, and then it can, '
            'then how that one ended comes, though its agent wrote nothing.',
            () async {
              final transcript = claudeSubagentPath(path, claudeWaits);
              await setMode(transcript, '000');
              final heard = Heard(views.watchSubagents(chatId));
              await untilUnread(log);
              await setMode(transcript, '600');

              final now = await heard.untilTold((_) => true, 'its subagents');

              final waits = now.subagents.singleWhere(
                (at) => at.id == claudeWaits,
              );
              expect(waits.end?.how, RunEnding.restart);
            },
          );

          test(
            'when a page of a subagent it never had is asked for, by a path out of its folder, '
            'then it\'s refused as none of its.',
            () async {
              await expectLater(
                views.page(chatId, '../../session'),
                throwsA(
                  isA<AgentException>().having(
                    (error) => error.kind,
                    'kind',
                    AgentErrorKind.notFound,
                  ),
                ),
              );
            },
          );
        },
      );

      test(
        'Given a subagent whose run holds 120 replies, more than a page, '
        'when its newest page is read, then the page before it by its cursor, '
        'then the two hold each reply once, in their order.',
        () async {
          final world = await ChatWorld.start(sessionBuilder);
          final views = viewsOf(world);
          final path = await claudeSession('subagents', 35);
          await appendLines(claudeSubagentPath(path, claudeCounts), [
            for (var each = 0; each < 120; each++)
              jsonEncode({
                'isSidechain': true,
                'type': 'assistant',
                'uuid': 'reply-$each',
                'timestamp': '2026-12-29T18:06:55.700Z',
                'message': {
                  'id': 'msg_$each',
                  'content': [
                    // Past what a page reads back at once.
                    {'type': 'text', 'text': '$each ${'word ' * 4000}'},
                  ],
                  'stop_reason': 'end_turn',
                },
              }),
          ]);
          final agent = await withSession(world, AgentKind.claude, path);

          final newest = await views.page(agent.chatId, claudeCounts);
          final before = await views.page(
            agent.chatId,
            claudeCounts,
            before: newest.before,
          );

          final replies = [
            for (final item in [...before.items, ...newest.items])
              if (item.id.startsWith('reply-')) item.id,
          ];
          expect(
            replies,
            [
              for (var each = 120 - replies.length; each < 120; each++)
                'reply-$each',
            ],
          );
        },
      );

      /// Until the record of chat [chatId]'s agent has its process ended: its row
      /// tells that nothing runs before that's stored, when no page can say yet
      /// how what ran there ended.
      Future<void> untilEnded(ChatWorld world, int chatId) => until(
        () => world.agents.recordOf(chatId)?.liveTerminal == null,
        what: 'its record to have its process ended',
      );

      /// Writes what Claude says of "Check the parser", the subagent call a1 of
      /// the session at [path] started, and that it's over where it [isFinished].
      Future<void> writeParserFile(
        String path, {
        required bool isFinished,
      }) async {
        final folder = await Directory(
          '${path.substring(0, path.length - '.jsonl'.length)}/subagents',
        ).create(recursive: true);
        await File('${folder.path}/agent-task-a1.meta.json').writeAsString(
          jsonEncode({
            'agentType': 'Explore',
            'description': 'Check the parser',
            'toolUseId': 'toolu_a1',
            if (isFinished) 'finished': true,
          }),
        );
      }

      group(
        'Given a Claude chat whose agent started "Check the parser" beside its turn and wasn\'t told of its end, its page read as it was at work,',
        () {
          late ChatWorld world;
          late AgentView agent;
          late String path;

          /// The end that the call that started it says, on the newest page.
          Future<RunEnd?> endOnPage() async =>
              (await world.transcripts.page(agent.chatId)).items
                  .singleWhere(
                    (item) =>
                        item.toolCallId == 'toolu_a1' &&
                        item.kind != ChatItemKind.toolResult,
                  )
                  .ran
                  ?.end;

          setUp(() async {
            world = await ChatWorld.start(sessionBuilder);
            path = '${(await scratchFolder()).path}/before.jsonl';
            final at = DateTime.utc(2026, 12, 20, 9);
            await writeLines(path, [
              claudePrompt('u1', 'Have an agent check the parser.', at),
              claudeAgentCall('a1', 'Check the parser', at),
              claudeAgentStarted('a1', at),
            ]);
            await writeParserFile(path, isFinished: false);
            agent = await withSession(world, AgentKind.claude, path);
            await until(
              () => world.list.rowOf(agent.chatId)?.background?.length == 1,
              what: 'its row to tell of its subagent',
            );
            await endOnPage();
          });

          test(
            'when that one\'s own file says it finished and the page is read again, '
            'then the call says that it ended, not how or when.',
            () async {
              await writeParserFile(path, isFinished: true);

              final end = await endOnPage();

              expect((end?.how, end?.at), (RunEnding.unknown, null));
            },
          );

          test(
            'when that one\'s own file says it finished, its agent\'s process ends and the page is read again, '
            'then the call says that it ended, and not that a restart cut it.',
            () async {
              await writeParserFile(path, isFinished: true);
              world.terminals.exit(agent.id);
              await untilEnded(world, agent.chatId);

              final end = await endOnPage();

              expect((end?.how, end?.at), (RunEnding.unknown, null));
            },
          );

          test(
            'when its agent\'s process ends, that one\'s own file saying nothing of an end, and the page is read again, '
            'then the call says that a restart cut it.',
            () async {
              world.terminals.exit(agent.id);
              await untilEnded(world, agent.chatId);

              expect((await endOnPage())?.how, RunEnding.restart);
            },
          );

          test(
            'when its agent\'s process ends as you look at where its subagents are, '
            'then you\'re told that a restart cut that one.',
            () async {
              final heard = Heard(viewsOf(world).watchSubagents(agent.chatId));
              await heard.untilTold(
                (now) =>
                    now.subagents.length == 1 &&
                    now.subagents.single.end == null,
                'it at work',
              );

              world.terminals.exit(agent.id);
              final now = await heard.untilTold(
                (now) => now.subagents.single.end != null,
                'its end',
              );

              expect(now.subagents.single.end?.how, RunEnding.restart);
            },
          );
        },
      );

      test(
        'Given a Claude chat started fresh since its agent started "Check the parser", 130 replies before that one\'s result, no server having kept what ran there, and whose own file says it finished, '
        'when the page that holds the call is read, '
        'then the call says which subagent it started, and that it ended, not how or when.',
        () async {
          final world = await ChatWorld.start(sessionBuilder);
          final path = '${(await scratchFolder()).path}/before.jsonl';
          final at = DateTime.utc(2026, 12, 20, 9);
          await writeLines(path, [
            claudePrompt('u1', 'Have an agent check the parser.', at),
            claudeAgentCall('a1', 'Check the parser', at),
            for (var each = 0; each < 130; each++)
              claudeReply(
                'reply-$each',
                '$each ${'word ' * 4000}',
                at,
                tokens: 20000,
              ),
            claudeAgentStarted('a1', at),
          ]);
          await writeParserFile(path, isFinished: true);
          final agent = await withSession(world, AgentKind.claude, path);
          final next = '${(await scratchFolder()).path}/next.jsonl';
          final later = at.add(const Duration(hours: 1));
          await writeLines(next, [
            claudePrompt('u2', 'Have an agent read the note.', later),
            claudeAgentCall('b1', 'Read the note', later),
            claudeAgentStarted('b1', later),
          ]);
          await world.labelSession(
            agent.id,
            sessionId: 'next',
            path: next,
            source: 'clear',
          );
          await until(
            () =>
                world.list
                    .rowOf(agent.chatId)
                    ?.background
                    ?.any((run) => run.words == 'Read the note') ??
                false,
            what: 'its row to be on its new session',
          );

          var page = await world.transcripts.page(agent.chatId);
          bool holdsIt(ChatItem item) => item.toolCallId == 'toolu_a1';
          while (!page.items.any(
            (item) => holdsIt(item) && item.kind != ChatItemKind.toolResult,
          )) {
            page = await world.transcripts.page(
              agent.chatId,
              before: page.before!,
            );
          }

          final ran = page.items.firstWhere(holdsIt).ran;
          expect(
            (ran?.id, ran?.agentType, ran?.end?.how, ran?.end?.at),
            ('task-a1', 'Explore', RunEnding.unknown, null),
          );
        },
      );

      test(
        'Given a Codex chat whose subagent count_txt begins with a copy of its agent\'s history, '
        'when its run is opened, '
        'then its page holds its own alone: what it was asked, encrypted, then its words.',
        () async {
          final world = await ChatWorld.start(sessionBuilder);
          final path = await codexSession(
            33,
            lines: {codexCounts: 1000, codexLists: 1000},
          );
          final agent = await withSession(
            world,
            AgentKind.codex,
            path,
            sessionId: codexParent,
          );

          final page = await viewsOf(world).page(agent.chatId, codexCounts);

          expect(
            (
              page.items.first.encrypted,
              page.items.first.text,
              page.items.last.text,
              page.before,
            ),
            (true, '', '2', null),
          );
        },
      );

      group(
        'Given a Codex chat whose subagent count_txt has copied its agent\'s history so far, a call of that agent\'s last, and nothing of its own,',
        () {
          late ChatWorld world;
          late AgentView agent;
          late String rollout;

          setUp(() async {
            world = await ChatWorld.start(sessionBuilder);
            final path = await codexSession(21, lines: {codexCounts: 16});
            rollout =
                '${File(path).parent.path}/'
                '${codexRecordingOf(codexCounts).split('/').last}';
            agent = await withSession(
              world,
              AgentKind.codex,
              path,
              sessionId: codexParent,
            );
            await until(
              () =>
                  world.list
                      .rowOf(agent.chatId)
                      ?.background
                      ?.any((run) => run.id == codexCounts) ??
                  false,
              what: 'its row to tell of count_txt',
            );
          });

          test(
            'when you open its run, '
            'then it\'s at no step.',
            () async {
              final heard = Heard(
                viewsOf(world).watchSubagent(agent.chatId, codexCounts),
              );
              final opened = await heard.untilAnyTold(
                (event) => event.run?.record == RunRecord.live,
                'its run',
              );

              expect(opened.run?.step?.item, isNull);
            },
          );

          test(
            'when it copies the rest and calls its own subagent while its run is open, '
            'then the one step it\'s ever at is that call.',
            () async {
              final heard = Heard(
                viewsOf(world).watchSubagent(agent.chatId, codexCounts),
              );
              await heard.untilAnyTold(
                (event) => event.page != null,
                'its page',
              );
              await appendLines(
                rollout,
                Kit.named(
                  'codex',
                ).lines(codexRecordingOf(codexCounts)).sublist(16, 28),
              );
              await until(
                () => heard.told.any((event) => event.run?.step?.item != null),
                what: 'the call it is at',
              );

              expect(
                {
                  for (final event in heard.told)
                    ?event.run?.step?.item?.toolCallId,
                },
                {'call_a34ad42a9b97497890f8552dba241862'},
              );
            },
          );
        },
      );

      group(
        'Given a Codex chat whose subagent count_txt is at work, nothing telling an end of it,',
        () {
          late ChatWorld world;
          late AgentView agent;

          setUp(() async {
            world = await ChatWorld.start(sessionBuilder);
            final path = await codexSession(
              21,
              lines: {codexCounts: 30, codexLists: 36},
            );
            agent = await withSession(
              world,
              AgentKind.codex,
              path,
              sessionId: codexParent,
            );
            await until(
              () =>
                  world.list.rowOf(agent.chatId)?.background?.isNotEmpty ??
                  false,
              what: 'its row to tell what runs',
            );
          });

          test(
            'when its page is read, '
            'then the call that started count_txt says which it started, and no end.',
            () async {
              final page = await world.transcripts.page(agent.chatId);

              final call = page.items.firstWhere(
                (item) => item.toolAsCalled == 'spawn_agent',
              );
              expect((call.ran?.id, call.ran?.end), (codexCounts, null));
            },
          );

          test(
            'when its agent\'s process ends and its page is read, '
            'then the call that started count_txt says that a restart cut it.',
            () async {
              world.terminals.exit(agent.id);
              await untilEnded(world, agent.chatId);

              final page = await world.transcripts.page(agent.chatId);

              final call = page.items.firstWhere(
                (item) => item.toolAsCalled == 'spawn_agent',
              );
              expect(call.ran?.end?.how, RunEnding.restart);
            },
          );
        },
      );

      test(
        'Given a Codex chat whose subagent count_txt failed, its own rollout alone telling so, and which was started fresh since, '
        'when the page of the session before is read, '
        'then the call that started count_txt says that it failed, why, and the tokens it took.',
        () async {
          final world = await ChatWorld.start(sessionBuilder);
          final path = await codexSession(
            21,
            lines: {codexCounts: 30, codexLists: 36},
          );
          final agent = await withSession(
            world,
            AgentKind.codex,
            path,
            sessionId: codexParent,
          );
          await until(
            () =>
                world.list.rowOf(agent.chatId)?.background?.isNotEmpty ?? false,
            what: 'its row to tell what runs',
          );
          final rollout = codexRecordingOf(codexCounts);
          final file = '${File(path).parent.path}/${rollout.split('/').last}';
          await appendLines(file, [
            ...Kit.named('codex').lines(rollout).sublist(30, 50),
            jsonEncode({
              'timestamp': '2026-12-29T18:07:35.244Z',
              'ordinal': 50,
              'type': 'event_msg',
              'payload': {
                'type': 'task_complete',
                'duration_ms': 20408,
                'error': {
                  'message': 'The model is at capacity.',
                  'codex_error_info': 'server_overloaded',
                },
              },
            }),
          ]);
          await world.labelSession(
            agent.id,
            sessionId: 'next',
            path: '${(await scratchFolder()).path}/next.jsonl',
            source: 'clear',
          );
          await until(
            () => world.list.rowOf(agent.chatId)?.background?.isEmpty ?? false,
            what: 'its row to tell that nothing runs',
          );

          final page = await world.transcripts.page(agent.chatId);

          final call = page.items.lastWhere(
            (item) => item.toolAsCalled == 'spawn_agent',
          );
          expect(
            (call.ran?.end?.how, call.ran?.end?.why, call.ran?.tokens),
            (RunEnding.failed, 'The model is at capacity.', 18899),
          );
        },
      );

      test(
        'Given a Codex chat whose subagent count_txt ran to its end, its own rollout alone telling of it, as for one from before the server told subagents, '
        'when you open its run, '
        'then it says that it is done, and when (S990).',
        () async {
          final world = await ChatWorld.start(sessionBuilder);
          final path = await codexSession(20, lines: {codexCounts: 51});
          final agent = await withSession(
            world,
            AgentKind.codex,
            path,
            sessionId: codexParent,
          );

          final heard = Heard(
            viewsOf(world).watchSubagent(agent.chatId, codexCounts),
          );
          final told = await heard.untilAnyTold(
            (event) => event.run?.end != null,
            'its end',
          );

          expect(
            (told.run?.end?.how, told.run?.end?.at),
            (RunEnding.done, DateTime.utc(2026, 12, 29, 18, 7, 35, 244)),
          );
        },
      );

      test(
        'Given a Grok chat whose agent left a subagent running, "Sleep then reply done", '
        'when you open its run, '
        'then it says that none of it can be read.',
        () async {
          final world = await ChatWorld.start(sessionBuilder);
          final path = '${(await scratchFolder()).path}/session.jsonl';
          await writeLines(
            path,
            fixtureLines('grok/background.jsonl').take(25),
          );
          final agent = await withSession(world, AgentKind.grok, path);
          await until(
            () => world.list.rowOf(agent.chatId)?.background?.length == 1,
            what: 'its row to tell of its subagent',
          );
          final id = world.list.rowOf(agent.chatId)!.background!.single.id;

          final heard = Heard(viewsOf(world).watchSubagent(agent.chatId, id));
          final told = await heard.untilTold((_) => true, 'its run');

          expect(
            (told.run?.record, told.run?.words, told.run?.end),
            (RunRecord.unread, 'Sleep then reply done', null),
          );
        },
      );

      group(
        'Given a Claude chat whose agent left its command "Tick three times" running, its file holding "tick 1",',
        () {
          late ChatWorld world;
          late BackgroundViews views;
          late int chatId;
          late String path;
          late File printed;
          late List<String> log;

          setUp(() async {
            world = await ChatWorld.start(sessionBuilder);
            views = viewsOf(world, log: log = []);
            // Where Claude keeps it: its session's folder in its temporary one.
            final temporary = Directory(
              '${Directory.systemTemp.path}/claude-999999',
            );
            addTearDown(() => temporary.delete(recursive: true));
            final tasks = '${temporary.path}/-work-notes/session/tasks';
            await Directory(tasks).create(recursive: true);
            printed = File('$tasks/bt7ayjr6x.output');
            await printed.writeAsString('tick 1\n');
            path = await claudeSession('subagents', 0);
            await writeLines(path, [
              for (final line in fixtureLines(
                'claude/subagents.jsonl',
              ).skip(46).take(2))
                line.replaceAll(
                  RegExp('/tmp/claude-1000/-work-notes/[0-9a-f-]+/tasks'),
                  tasks,
                ),
            ]);
            chatId = (await withSession(world, AgentKind.claude, path)).chatId;
            await until(
              () => world.list.rowOf(chatId)?.background?.length == 1,
              what: 'its row to tell of its command',
            );
          });

          test(
            'when you open it, '
            'then it has its words, its command and what it printed, from byte 0.',
            () async {
              final heard = Heard(views.watchCommand(chatId, 'bt7ayjr6x'));

              final now = await heard.untilTold((_) => true, 'its command');

              expect(
                (now.words, now.command, now.printed, now.from, now.record),
                (
                  'Tick three times',
                  'for i in 1 2 3; do echo tick \$i; sleep 8; done',
                  'tick 1\n',
                  0,
                  RunRecord.live,
                ),
              );
            },
          );

          test(
            'when it prints on while it\'s open, '
            'then what it printed comes whole again.',
            () async {
              final heard = Heard(views.watchCommand(chatId, 'bt7ayjr6x'));
              await heard.untilTold((_) => true, 'its command');

              await printed.writeAsString('tick 2\n', mode: FileMode.append);

              final now = await heard.untilTold(
                (now) => now.printed.length > 'tick 1\n'.length,
                'its second line',
              );
              expect(now.printed, 'tick 1\ntick 2\n');
            },
          );

          test(
            'when its file goes, then is written again, while it\'s open, '
            'then what it holds now comes, though its agent wrote nothing.',
            () async {
              final heard = Heard(views.watchCommand(chatId, 'bt7ayjr6x'));
              await heard.untilTold(
                (now) => now.printed == 'tick 1\n',
                'what it printed',
              );
              await printed.delete();
              await heard.untilTold(
                (now) => now.record == RunRecord.gone,
                'its file gone',
              );
              await printed.writeAsString('tick 2\n');
              final now = await heard.untilTold(
                (now) => now.record == RunRecord.live,
                'its file back',
              );

              expect(now.printed, 'tick 2\n');
            },
          );

          test(
            'when it ends while it\'s open, '
            'then it says so, with its exit code, and keeps what it printed.',
            () async {
              final heard = Heard(views.watchCommand(chatId, 'bt7ayjr6x'));
              await heard.untilTold((_) => true, 'its command');

              await appendLines(path, [
                fixtureLines('claude/subagents.jsonl')[82],
              ]);

              final now = await heard.untilTold(
                (now) => now.end != null,
                'its end',
              );
              expect(
                (now.end?.how, now.end?.exitCode, now.printed),
                (RunEnding.done, 0, 'tick 1\n'),
              );
            },
          );

          test(
            'when it prints on while its file can\'t be read, and then it can, '
            'then what it holds now comes, though its agent wrote nothing.',
            () async {
              final heard = Heard(views.watchCommand(chatId, 'bt7ayjr6x'));
              await heard.untilTold(
                (now) => now.printed == 'tick 1\n',
                'what it printed',
              );
              await printUnread(printed, 'tick 2\n');
              await untilUnread(log);
              await setMode(printed.path, '600');

              final now = await heard.untilTold(
                (now) => now.printed != 'tick 1\n',
                'its second line',
              );
              expect(now.printed, 'tick 1\ntick 2\n');
            },
          );

          test(
            'when it ends once its file can\'t be read any more, '
            'then it says so, with its exit code, and keeps what was read before.',
            () async {
              final heard = Heard(views.watchCommand(chatId, 'bt7ayjr6x'));
              await heard.untilTold(
                (now) => now.printed == 'tick 1\n',
                'what it printed',
              );
              await printUnread(printed, 'tick 2\n');
              await untilUnread(log);

              await appendLines(path, [
                fixtureLines('claude/subagents.jsonl')[82],
              ]);

              final now = await heard.untilTold(
                (now) => now.end != null,
                'its end',
              );
              expect(
                (now.end?.how, now.end?.exitCode, now.printed),
                (RunEnding.done, 0, 'tick 1\n'),
              );
            },
          );

          test(
            'when its last line can\'t be read as it ends, and then it can, '
            'then that line comes too.',
            () async {
              final heard = Heard(views.watchCommand(chatId, 'bt7ayjr6x'));
              await heard.untilTold(
                (now) => now.printed == 'tick 1\n',
                'what it printed',
              );
              await printUnread(printed, 'tick 2\n');
              await appendLines(path, [
                fixtureLines('claude/subagents.jsonl')[82],
              ]);
              await heard.untilTold((now) => now.end != null, 'its end');
              await setMode(printed.path, '600');

              final now = await heard.untilTold(
                (now) => now.printed != 'tick 1\n',
                'its last line',
              );
              expect(now.printed, 'tick 1\ntick 2\n');
            },
          );

          test(
            'when its file goes for good, then it ends, '
            'then it says so, and keeps what was read before.',
            () async {
              final heard = Heard(views.watchCommand(chatId, 'bt7ayjr6x'));
              await heard.untilTold(
                (now) => now.printed == 'tick 1\n',
                'what it printed',
              );
              await printed.delete();
              await heard.untilTold(
                (now) => now.record == RunRecord.gone,
                'its file gone',
              );

              await appendLines(path, [
                fixtureLines('claude/subagents.jsonl')[82],
              ]);

              final now = await heard.untilTold(
                (now) => now.end != null,
                'its end',
              );
              expect(
                (now.end?.how, now.printed),
                (RunEnding.done, 'tick 1\n'),
              );
            },
          );

          test(
            'when a link takes its file\'s place, to a file outside that folder, and you open it, '
            'then none of that file is read.',
            () async {
              final outside = File('${(await scratchFolder()).path}/secret');
              await outside.writeAsString('kept to itself\n');
              await printed.delete();
              await Link(printed.path).create(outside.path);
              final heard = Heard(views.watchCommand(chatId, 'bt7ayjr6x'));

              final now = await heard.untilTold((_) => true, 'its command');

              expect((now.printed, now.record), ('', RunRecord.unread));
            },
          );

          test(
            'when a command it never ran is asked for, '
            'then there\'s none of it.',
            () async {
              final heard = Heard(views.watchCommand(chatId, 'none'));
              await until(
                () => heard.errors.isNotEmpty,
                what: 'its refusal',
              );

              expect(
                (heard.errors.single as AgentException).kind,
                AgentErrorKind.notFound,
              );
            },
          );
        },
      );

      group(
        'Given a Codex chat whose agent left `sleep 10; echo waited` running (codex/background_commands.jsonl, lines 1 to 41),',
        () {
          late ChatWorld world;
          late int chatId;
          late String path;

          setUp(() async {
            world = await ChatWorld.start(sessionBuilder);
            path = '${(await scratchFolder()).path}/session.jsonl';
            await writeLines(
              path,
              fixtureLines('codex/background_commands.jsonl').take(41),
            );
            chatId = (await withSession(world, AgentKind.codex, path)).chatId;
            await until(
              () => world.list.rowOf(chatId)?.background?.length == 1,
              what: 'its row to tell of its command',
            );
          });

          test(
            'when you open it, '
            'then it says that what it prints comes as it ends.',
            () async {
              final heard = Heard(
                viewsOf(world).watchCommand(chatId, '9292'),
              );

              final now = await heard.untilTold((_) => true, 'its command');

              expect(
                (now.printed, now.record, now.end),
                ('', RunRecord.atItsEnd, null),
              );
            },
          );

          test(
            'when it ends while it\'s open (lines 42 to 47), '
            'then all it printed comes, with its end.',
            () async {
              final heard = Heard(
                viewsOf(world).watchCommand(chatId, '9292'),
              );
              await heard.untilTold((_) => true, 'its command');

              await appendLines(
                path,
                fixtureLines('codex/background_commands.jsonl').sublist(41, 47),
              );

              final now = await heard.untilTold(
                (now) => now.end != null,
                'its end',
              );
              expect(
                (now.printed, now.record, now.end?.how),
                ('waited\n', RunRecord.live, RunEnding.done),
              );
            },
          );
        },
      );

      test(
        'Given a chat this server doesn\'t have, '
        'when its subagents are looked at, '
        'then it\'s refused as not there.',
        () async {
          final world = await ChatWorld.start(sessionBuilder);

          final heard = Heard(viewsOf(world).watchSubagents(424242));
          await until(() => heard.errors.isNotEmpty, what: 'its refusal');

          expect(
            (heard.errors.single as AgentException).kind,
            AgentErrorKind.notFound,
          );
        },
      );
    },
    // Each world's services write in the background, beside its test's own
    // calls.
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
