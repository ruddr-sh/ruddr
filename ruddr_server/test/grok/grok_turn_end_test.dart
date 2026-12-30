import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/agents/agent_programs.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/transcript_mirror.dart';
import 'package:test/test.dart';

import '../chats/support/chat_world.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../transcripts/support/fixtures.dart';
import '../transcripts/support/mirror_lists.dart';
import 'support/grok_lines.dart';
import 'support/grok_mirrors.dart';

/// A Grok chat's rest ends the turn that just ended (S435; other-agents.md:
/// "A turn ends at hc's done", "Each turn's model and tokens come from its
/// session's `usage.json`"): Grok's own messages begin turns of their own
/// (S429), several of which its `usage.json` may end between two rests,
/// and the rest's line ends at the newest of them, with what those turns
/// ran, so a chat at rest reads at rest.
void main() {
  final mirror = programOf(AgentKind.grok)!.mirror!;
  const session = 'c0ffee00-0000-4000-8000-000000000435';
  DateTime at(int minute, int second) =>
      DateTime.utc(2026, 12, 11, 13, minute, second);

  withServerpod(
    'A Grok chat\'s turn\'s end',
    (builder, _) {
      /// A Grok chat in [world] whose transcript holds [written], as its
      /// reader and its rests wrote them, its session labelled once they're
      /// written, hc saying it's idle: its agent and its transcript's path
      /// (mechanics only).
      Future<(AgentView, String)> grokChat(
        ChatWorld world,
        List<String> written,
      ) async {
        // Its terminal made before its lines, so its process wrote them
        // (S239).
        world.terminals.createdAt = at(0, 0).subtract(const Duration(hours: 1));
        final agent = await world.launch(kind: AgentKind.grok);
        final path = '${(await scratchFolder()).path}/$session.jsonl';
        await writeLines(path, written);
        await world.labelSession(agent.id, sessionId: session, path: path);
        world.terminals.status(agent.id, 'idle');
        return (agent, path);
      }

      /// Appends to [agent]'s transcript at [path] the lines its mirror
      /// adds at its rest at [restAt], hc's done, its session's
      /// `usage.json` [usage], after the server's own lines the transcript
      /// holds, its messages as the transcript tells them; waits until its
      /// record took the turn's end they tell, and returns them (mechanics
      /// only).
      Future<List<Map<String, Object?>>> rests(
        ChatWorld world,
        AgentView agent,
        String path,
        DateTime restAt,
        String usage,
      ) async {
        final transcript = File(path).readAsLinesSync();
        final lines = mirror.linesFor(
          session,
          written: [
            for (final line in transcript)
              if (line.contains('"grok":')) line,
          ],
          rest: MirrorRest(
            state: 'done',
            at: restAt,
            sent: mirror.sentIn(transcript),
            files: {'usage.json': usage},
          ),
        );
        await appendLines(path, lines);
        final wrote = [
          for (final line in lines) jsonDecode(line) as Map<String, Object?>,
        ];
        final ended = DateTime.parse(
          wrote.singleWhere((line) => line['grok'] == 'turn')['at']! as String,
        );
        await until(
          () =>
              world.agents.recordOf(agent.chatId)?.liveTerminal?.endedAt ==
              ended,
          what: 'its record to take its turn\'s end',
        );
        await world.agents.versionLinesWritten(agent.chatId);
        return wrote;
      }

      group(
        'Given a Grok chat, hc saying it\'s idle, whose transcript holds your message at 13:00:00, Grok\'s reply and its turn\'s end at 13:00:05, after which Grok\'s own messages at 13:01:00, 13:01:10 and 13:01:20, each answered, with no rest between them, so it reads at work,',
        () {
          late ChatWorld world;
          late AgentView agent;
          late String path;

          setUpAll(() async {
            world = await ChatWorld.start(builder);
            (agent, path) = await grokChat(world, [
              grokUser(
                session,
                0,
                'Run the parser tests in the background.',
                at(0, 0),
              ),
              grokReply(session, 1, 'Started.', at(0, 4)),
              grokTurn(session, 1, at(0, 5)),
              grokNotice(session, 2, 'Parser tests', at(1, 0)),
              grokReply(session, 3, 'The parser tests passed.', at(1, 2)),
              grokNotice(session, 4, 'Lint', at(1, 10)),
              grokReply(session, 5, 'Lint is clean.', at(1, 13)),
              grokNotice(session, 6, 'Build', at(1, 20)),
              grokReply(session, 7, 'The build passed.', at(1, 24)),
            ]);
            await rowRead(
              world.list,
              agent.chatId,
              (row) => row.atWork == true,
              what: 'its row to read it at work',
            );
          });

          group(
            'when its rest at 13:01:26 writes its lines, its usage.json ending four turns: at 13:00:05, at 13:01:03 on gpt-6-luna, one call of 21,000 tokens, at 13:01:14 on grok-4.7, two calls of 44,000, and at 13:01:25 on grok-4.7, one call of 23,000,',
            () {
              late List<Map<String, Object?>> lines;

              setUpAll(() async {
                lines = await rests(
                  world,
                  agent,
                  path,
                  at(1, 26),
                  grokUsage([
                    (
                      number: 1,
                      ended: at(0, 5),
                      model: 'gpt-6-luna',
                      calls: 2,
                      tokens: 20000,
                    ),
                    (
                      number: 2,
                      ended: at(1, 3),
                      model: 'gpt-6-luna',
                      calls: 1,
                      tokens: 21000,
                    ),
                    (
                      number: 3,
                      ended: at(1, 14),
                      model: 'grok-4.7',
                      calls: 2,
                      tokens: 44000,
                    ),
                    (
                      number: 4,
                      ended: at(1, 25),
                      model: 'grok-4.7',
                      calls: 1,
                      tokens: 23000,
                    ),
                  ]),
                );
              });

              test(
                'then its turn\'s end is its second line, after the four messages through 13:01:20, at the newest turn\'s end, 13:01:25.',
                () {
                  expect(
                    [
                      for (final line in lines)
                        if (line['grok'] == 'turn')
                          (line['turn'], line['sent'], line['at']),
                    ],
                    [(2, 4, '2026-12-11T13:01:25.000Z')],
                  );
                },
              );

              test(
                'then it carries what the three turns since its first line ran: grok-4.7, the newest\'s model, and their 88,000 tokens over 4 calls.',
                () {
                  expect(
                    [
                      for (final line in lines)
                        if (line['grok'] == 'turn')
                          (line['model'], line['tokens'], line['calls']),
                    ],
                    [('grok-4.7', 88000, 4)],
                  );
                },
              );

              test(
                'then its context comes before it, the newest turn\'s, of one call: 23,000 tokens on grok-4.7, at 13:01:25.',
                () {
                  expect(
                    [
                      for (final line in lines)
                        if (line['grok'] == 'context')
                          (line['tokens'], line['model'], line['at'])
                        else
                          line['grok'],
                    ],
                    [(23000, 'grok-4.7', '2026-12-11T13:01:25.000Z'), 'turn'],
                  );
                },
              );

              test('then the chat reads at rest.', () {
                expect(world.list.rowOf(agent.chatId)!.atWork, isFalse);
              });
            },
          );
        },
      );

      group(
        'Given a Grok chat, hc saying it\'s idle, whose transcript holds your message at 13:00:00 and Grok\'s own at 13:01:00 and 13:01:10, each answered, '
        'and its rest\'s line after them ending its first turn at 13:00:05, before the messages it follows,',
        () {
          late ChatWorld world;
          late AgentView agent;
          late String path;

          setUpAll(() async {
            world = await ChatWorld.start(builder);
            (agent, path) = await grokChat(world, [
              grokUser(
                session,
                0,
                'Run the parser tests in the background.',
                at(0, 0),
              ),
              grokReply(session, 1, 'Started.', at(0, 4)),
              grokNotice(session, 2, 'Parser tests', at(1, 0)),
              grokReply(session, 3, 'The parser tests passed.', at(1, 2)),
              grokNotice(session, 4, 'Lint', at(1, 10)),
              grokReply(session, 5, 'Lint is clean.', at(1, 13)),
              grokTurn(session, 1, at(0, 5), sent: 3),
            ]);
            await rowRead(
              world.list,
              agent.chatId,
              (row) => row.latestMessage == 'Lint is clean.',
              what: 'its row to read its last reply',
            );
          });

          group(
            'when your message "Now the docs." goes in at 13:05:00, Grok answers it by 13:05:08, '
            'and its rest at 13:05:10 writes its lines, its usage.json ending four turns: at 13:00:05, 13:01:03, 13:01:14 and 13:05:09,',
            () {
              late List<Map<String, Object?>> lines;

              setUpAll(() async {
                await appendLines(path, [
                  grokUser(session, 6, 'Now the docs.', at(5, 0)),
                  grokReply(session, 7, 'The docs are updated.', at(5, 8)),
                ]);
                lines = await rests(
                  world,
                  agent,
                  path,
                  at(5, 10),
                  grokUsage([
                    (
                      number: 1,
                      ended: at(0, 5),
                      model: 'grok-4.7',
                      calls: 2,
                      tokens: 20000,
                    ),
                    (
                      number: 2,
                      ended: at(1, 3),
                      model: 'grok-4.7',
                      calls: 1,
                      tokens: 21000,
                    ),
                    (
                      number: 3,
                      ended: at(1, 14),
                      model: 'grok-4.7',
                      calls: 1,
                      tokens: 22000,
                    ),
                    (
                      number: 4,
                      ended: at(5, 9),
                      model: 'grok-4.7',
                      calls: 2,
                      tokens: 48000,
                    ),
                  ]),
                );
              });

              test(
                'then its turn\'s end is its second line, after the four messages through yours, at the newest turn\'s end, 13:05:09.',
                () {
                  expect(
                    [
                      for (final line in lines)
                        if (line['grok'] == 'turn')
                          (line['turn'], line['sent'], line['at']),
                    ],
                    [(2, 4, '2026-12-11T13:05:09.000Z')],
                  );
                },
              );

              test('then the chat reads at rest.', () {
                expect(world.list.rowOf(agent.chatId)!.atWork, isFalse);
              });
            },
          );
        },
      );

      test(
        'Given a Grok chat, hc saying it\'s working, whose transcript holds your message at 13:00:00, its reply, and your next message at 13:00:06, '
        'when its rest\'s line of 13:00:05, ending the first one\'s turn, comes after them, '
        'then the chat reads at work on the next (S674).',
        () async {
          final world = await ChatWorld.start(builder);
          final written = [
            grokUser(session, 0, 'Count the files.', at(0, 0)),
            grokReply(session, 1, 'There are two.', at(0, 4)),
            grokUser(session, 2, 'And the folders.', at(0, 6)),
          ];
          final (agent, path) = await grokChat(world, written);
          world.terminals.status(agent.id, 'working');
          final end =
              jsonDecode(grokTurn(session, 1, at(0, 5), sent: 1))
                  as Map<String, Object?>;
          await appendLines(path, [
            jsonEncode(
              mirror.placed(
                end,
                held: null,
                sent: mirror.sentIn(written).length,
              ),
            ),
          ]);
          await rowRead(
            world.list,
            agent.chatId,
            (row) => row.lastTurnEndedAt == at(0, 5),
            what: 'its row to read its first turn\'s end',
          );

          expect(world.agents.atWorkOf(agent.chatId), isTrue);
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
