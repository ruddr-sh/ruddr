import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/pager.dart';
import 'package:test/test.dart';

import '../chats/support/compaction_world.dart' show claudePrompt, claudeReply;
import '../chats/support/link_lines.dart' show claudeOutput, claudeToolUse;
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/agent_moves.dart';
import 'support/counted_reads.dart';
import 'support/fixtures.dart' show scratchFolder;

/// A chat's map over the transcripts the chat moved past (S922): a read for a
/// line its agent writes looks at none of them, the chat's opening at each, and
/// a page of its history at those it crosses.
void main() {
  withServerpod(
    'A map of a chat of many sessions',
    (sessionBuilder, endpoints) {
      final made = DateTime.utc(2026, 10);

      /// Noon on the [day]th day after 1 October, and [minute] minutes.
      DateTime at(int day, int minute) =>
          DateTime.utc(2026, 10, 1 + day, 12, minute);

      /// Your message and its reply, on [day], as session [day] holds them.
      List<String> turnOf(int day) => [
        claudePrompt('p$day', 'Plan part $day.', at(day, 0)),
        claudeReply('r$day', 'Planned part $day.', at(day, 1), tokens: 40000),
      ];

      /// Writes the first [sessions] of [moves]' sessions, `0` on, each holding
      /// its [turnOf].
      Future<void> wrote(AgentMoves moves, {required int sessions}) async {
        for (var day = 0; day < sessions; day++) {
          await moves.writes('$day', turnOf(day));
        }
      }

      /// Has chat [chatId] hold the first [sessions] of [moves]' sessions, one
      /// started a day, each but the last cleared.
      Future<void> holds(
        AgentMoves moves,
        int chatId, {
        required int sessions,
      }) => ChatTranscript.db.insert(sessionBuilder.build(), [
        for (var day = 0; day < sessions; day++)
          ChatTranscript(
            chatId: chatId,
            sessionId: '$day',
            path: moves.pathOf('$day'),
            source: day == 0 ? 'startup' : 'clear',
            at: at(day, 0),
            agent: AgentKind.claude,
          ),
      ]);

      /// A Claude chat of no session yet, beside [others], its map kept in a
      /// folder, cut in pages of two items.
      Future<AgentMoves> chatWith({
        Map<String, Chat> others = const {},
      }) async => AgentMoves.start(
        sessionBuilder,
        agent: AgentKind.claude,
        createdAt: made,
        maps: (await scratchFolder()).path,
        others: others,
        pager: (adapter) => TranscriptPager(adapter: adapter, minItems: 2),
      );

      int messagesOf(ChatMap map) =>
          map.stretches.fold(0, (sum, stretch) => sum + stretch.messages);

      /// [map]'s stretches and days, as one text.
      String partsOf(ChatMap map) => [
        for (final stretch in map.stretches) jsonEncode(stretch.toJson()),
        for (final day in map.days) jsonEncode(day.toJson()),
      ].join('\n');

      /// What [moves]' chat's history says, the oldest first: its newest page
      /// and all those above it, read by its map's pieces.
      Future<List<String?>> historyOf(AgentMoves moves) async {
        var page = await moves.service.page(moves.chat.id!);
        final items = [...page.items];
        while (page.before != null) {
          page = await moves.service.page(
            moves.chat.id!,
            before: page.before,
            pieces: true,
          );
          items.insertAll(0, page.items);
        }
        return [for (final item in items) item.text];
      }

      /// The transcripts [moves]' server looks at, in order, as its chat's map
      /// is read for a line.
      Future<List<String>> looksForALine(AgentMoves moves) async {
        final reads = CountedReads(only: (path) => path.endsWith('.jsonl'));
        await reads.run(() => moves.service.mapRead(moves.chat.id!));
        return reads.looks;
      }

      test(
        'Given a Claude chat that cleared 1 session before its newest, its map read, '
        'when its agent writes a line and its map is read for it, '
        'then its newest transcript is looked at, once, and no other.',
        () async {
          final moves = await chatWith();
          await wrote(moves, sessions: 2);
          await holds(moves, moves.chat.id!, sessions: 2);
          await moves.service.map(moves.chat.id!);

          await moves.writes('1', [
            claudePrompt('more', 'And the tides.', at(1, 5)),
          ]);
          final looks = await looksForALine(moves);

          expect(looks, [moves.pathOf('1')]);
        },
      );

      test(
        'Given a Claude chat that cleared 336 sessions before its newest, its map read, '
        'when its agent writes a line and its map is read for it, '
        'then its newest transcript is looked at, once, and no other.',
        () async {
          final moves = await chatWith();
          await wrote(moves, sessions: 337);
          await holds(moves, moves.chat.id!, sessions: 337);
          await moves.service.map(moves.chat.id!);

          await moves.writes('336', [
            claudePrompt('more', 'And the tides.', at(336, 5)),
          ]);
          final looks = await looksForALine(moves);

          expect(looks, [moves.pathOf('336')]);
        },
      );

      group(
        'Given a Claude chat of three sessions, each your message and its reply, the first two cleared, its map read,',
        () {
          late AgentMoves moves;
          late int chat;

          setUp(() async {
            moves = await chatWith();
            chat = moves.chat.id!;
            await wrote(moves, sessions: 3);
            await holds(moves, chat, sessions: 3);
            await moves.service.map(chat);
          });

          group(
            'when its agent replies once more, /clear starts a fourth with your message, and its map is read for that line,',
            () {
              late List<String> looks;
              late ChatMap map;

              setUp(() async {
                await moves.writes('2', [
                  claudeReply('last', 'Done.', at(2, 2), tokens: 40000),
                ]);
                await moves.writes('3', [turnOf(3).first]);
                await moves.labels(
                  AgentKind.claude,
                  '3',
                  source: 'clear',
                  at: at(3, 0),
                );
                looks = await looksForALine(moves);
                map = (await moves.service.mapRead(chat)).map;
              });

              test('then it counts 8 messages, that reply among them.', () {
                expect(messagesOf(map), 8);
              });

              test(
                'then the transcript just cleared and the new one are looked at, each once, and no other.',
                () {
                  expect(looks, [moves.pathOf('2'), moves.pathOf('3')]);
                },
              );
            },
          );

          group(
            'when a reply comes late into its second session, and the chat opens,',
            () {
              late ChatMap map;
              late ChatMap fresh;
              late List<String?> history;

              setUp(() async {
                await moves.writes('1', [
                  claudeReply(
                    'late',
                    'One more thing.',
                    at(1, 2),
                    tokens: 40000,
                  ),
                ]);
                map = await moves.service.map(chat);
                fresh = await moves.mapStartedNow(onItsMaps: false);
                history = await historyOf(moves);
              });

              test(
                'then its map is the one cut from its transcripts as they are, of 7 messages.',
                () {
                  expect(
                    (messagesOf(map), partsOf(map)),
                    (
                      7,
                      partsOf(fresh),
                    ),
                  );
                },
              );

              test(
                'then its history has that reply in its session, before the third.',
                () {
                  expect(history, [
                    'Plan part 0.',
                    'Planned part 0.',
                    'Plan part 1.',
                    'Planned part 1.',
                    'One more thing.',
                    'Plan part 2.',
                    'Planned part 2.',
                  ]);
                },
              );
            },
          );

          group(
            'when your message and three replies come late into its second session, and the chat opens,',
            () {
              late ChatMap map;
              late ChatMap fresh;
              late List<String?> history;

              setUp(() async {
                await moves.writes('1', [
                  claudePrompt('ask', 'And the tides?', at(1, 2)),
                  claudeReply(
                    'late-1',
                    'I read them.',
                    at(1, 3),
                    tokens: 40000,
                  ),
                  claudeReply(
                    'late-2',
                    'I plan them.',
                    at(1, 4),
                    tokens: 40000,
                  ),
                  claudeReply(
                    'late-3',
                    'All planned.',
                    at(1, 5),
                    tokens: 40000,
                  ),
                ]);
                map = await moves.service.map(chat);
                fresh = await moves.mapStartedNow(onItsMaps: false);
                history = await historyOf(moves);
              });

              test(
                'then its map is the one cut from its transcripts as they are, of 10 messages.',
                () {
                  expect(
                    (messagesOf(map), partsOf(map)),
                    (
                      10,
                      partsOf(fresh),
                    ),
                  );
                },
              );

              test(
                'then its history has them in their session, before the third.',
                () {
                  expect(history, [
                    'Plan part 0.',
                    'Planned part 0.',
                    'Plan part 1.',
                    'Planned part 1.',
                    'And the tides?',
                    'I read them.',
                    'I plan them.',
                    'All planned.',
                    'Plan part 2.',
                    'Planned part 2.',
                  ]);
                },
              );
            },
          );

          test(
            'when its first session\'s transcript is taken away, and the chat opens as its map waits to be read for a line, '
            'then both reads count the 4 messages of the other two.',
            () async {
              await File(moves.pathOf('0')).delete();
              final [forALine, opened] = await Future.wait([
                moves.service.mapRead(chat).then((read) => read.map),
                moves.service.map(chat),
              ]);

              expect((messagesOf(forALine), messagesOf(opened)), (4, 4));
            },
          );

          test(
            'when its first session\'s transcript is taken away with no server running, and one starts and reads its map for a line, '
            'then its map counts the 4 messages of the other two.',
            () async {
              await moves.service.close();
              await File(moves.pathOf('0')).delete();
              final (:map, read: _) = await moves.readStartedNow();

              expect(messagesOf(map), 4);
            },
          );
        },
      );

      test(
        'Given a Claude chat of three sessions, each your message and its reply, its map kept, and a server started on it that read a page of its history, '
        'when its newest transcript is written anew, longer, and its map is read for a line, '
        'then its map is the one cut from its transcripts as they are.',
        () async {
          final moves = await chatWith();
          final chat = moves.chat.id!;
          await wrote(moves, sessions: 3);
          await holds(moves, chat, sessions: 3);
          await moves.service.map(chat);
          await moves.service.close();
          final started = moves.startedNow();
          final newest = await started.page(chat);
          await started.page(chat, before: newest.before, pieces: true);

          await File(moves.pathOf('2')).delete();
          await moves.writes('2', [
            claudePrompt('anew', 'Plan the whole harbor again.', at(2, 10)),
            claudeReply('anew-1', 'I read on.', at(2, 11), tokens: 40000),
            claudeReply('anew-2', 'I plan on.', at(2, 12), tokens: 40000),
            claudeReply('anew-3', 'All planned.', at(2, 13), tokens: 40000),
          ]);
          final (:map, read: _, took: _) = await started.mapRead(chat);

          final fresh = await moves.mapStartedNow(onItsMaps: false);
          expect(partsOf(map), partsOf(fresh));
        },
      );

      test(
        'Given a Claude chat of three sessions, each your message and its reply, its map read, then the chat deleted, '
        'when its sessions are brought in to another chat, '
        'then that one\'s map counts their 6 messages.',
        () async {
          final another = await Chat.db.insertRow(
            sessionBuilder.build(),
            Chat(agentKind: AgentKind.claude, cwd: '/atlas', createdAt: made),
          );
          final moves = await chatWith(others: {'another': another});
          await wrote(moves, sessions: 3);
          await holds(moves, moves.chat.id!, sessions: 3);
          await moves.service.map(moves.chat.id!);
          await moves.service.forgetChats([moves.chat.id!]);

          await holds(moves, another.id!, sessions: 3);
          final map = await moves.service.map(another.id!);

          expect(messagesOf(map), 6);
        },
      );

      group(
        'Given a Claude chat, its newest page not kept, whose first session holds your message, its reply and a run of ten calls, its second five of your messages with their replies, and its third yours and its reply, its map read, then the first\'s transcript taken away,',
        () {
          late AgentMoves moves;
          late String above;

          setUp(() async {
            moves = await chatWith();
            moves.service.keepsNewest = (_) => false;
            await moves.writes('0', [
              claudePrompt('p0', 'Run every check.', at(0, 0)),
              claudeReply('r0', 'On it.', at(0, 0), tokens: 40000),
              for (var n = 0; n < 10; n++) ...[
                claudeToolUse('c$n', 'Bash', {'command': 'make $n'}, at(0, 1)),
                claudeOutput('o$n', 'c$n', 'Passed.', at(0, 1)),
              ],
            ]);
            await moves.writes('1', [
              for (var n = 0; n < 5; n++) ...[
                claudePrompt('q$n', 'Plan part $n.', at(1, 2 * n)),
                claudeReply('a$n', 'Planned.', at(1, 2 * n + 1), tokens: 40000),
              ],
            ]);
            await moves.writes('2', turnOf(2));
            await holds(moves, moves.chat.id!, sessions: 3);
            await moves.service.map(moves.chat.id!);
            above = (await moves.service.page(moves.chat.id!)).before!;
            await File(moves.pathOf('0')).delete();
          });

          group(
            'when the history above the third session is read by its map\'s pieces,',
            () {
              late ChatPage page;

              setUp(() async {
                page = await moves.service.page(
                  moves.chat.id!,
                  before: above,
                  pieces: true,
                );
              });

              test(
                'then it holds the second session\'s ten messages, and no rest of the first\'s run.',
                () {
                  expect(
                    [for (final item in page.items) item.kind],
                    [
                      for (var n = 0; n < 5; n++) ...[
                        ChatItemKind.userText,
                        ChatItemKind.assistantText,
                      ],
                    ],
                  );
                },
              );

              test('then nothing is left to read above it.', () {
                expect(page.before, isNull);
              });
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
