import 'dart:async';
import 'dart:io';

import 'package:ruddr_server/src/agents/agent_machine.dart' as m;
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/transcript_place.dart';
import 'package:test/test.dart';

import '../agents/support/held_messages.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../transcripts/support/fixtures.dart';
import 'support/compaction_world.dart' hide codexTurnEnd;
import 'support/fake_clock.dart';
import 'support/pause_world.dart';
import 'support/resume_world.dart';

/// A chat on a computer whose clock steps back between what the server does
/// and its agent's lines, or between two of those lines (S674): it rests as
/// its turn ends, what was sent to it is known by its line, and its row
/// shows its newest words, whatever each is dated.
void main() {
  withServerpod(
    'A chat on a clock that steps back',
    (builder, _) {
      const yours = 'Fix the parser';
      final sentAt = DateTime.utc(2026, 11, 26, 17);
      // 2.4 s back as the message went in.
      final tookAt = DateTime.utc(2026, 11, 26, 16, 59, 57, 700);
      final endedAt = DateTime.utc(2026, 11, 26, 16, 59, 58, 700);

      group(
        'Given a resting Claude agent your message "Fix the parser" went into at 17:00:00, hc answering,',
        () {
          late ResumeWorld world;
          late ({String agentId, int chatId, String path}) agent;

          setUp(() async {
            world = await ResumeWorld.start(builder, clock: FakeClock(sentAt));
            agent = await world.idleAgent('s674-taken');
            await world.chats.agents.sendToChat(agent.chatId, yours);
          });

          test(
            'when its transcript shows it taken at 16:59:57.7 and its turn ended at 16:59:58.7, '
            'then it rests.',
            () async {
              await world.writes(agent.path, [
                claudePrompt('prompt-1', yours, tookAt),
                claudeTurnEnd('end-1', endedAt),
              ]);

              final record = await world.chats.agents.until(
                agent.chatId,
                (record) => record.phase == m.AgentPhase.resting,
                timeout: hangAfter,
              );

              expect(record?.phase, m.AgentPhase.resting);
            },
          );

          test(
            'when the server stops, its transcript shows it taken at 16:59:57.7 and its turn ended at 16:59:58.7 meanwhile, and the server starts again, '
            'then it rests.',
            () async {
              await world.close();
              await world.writes(agent.path, [
                claudePrompt('prompt-1', yours, tookAt),
                claudeTurnEnd('end-1', endedAt),
              ]);
              final again = await ResumeWorld.start(
                builder,
                clock: world.clock,
                core: world.chats.core,
                terminals: world.chats.terminals,
              );

              final record = await again.chats.agents.until(
                agent.chatId,
                (record) => record.phase == m.AgentPhase.resting,
                timeout: hangAfter,
              );

              expect(record?.phase, m.AgentPhase.resting);
            },
          );

          test(
            'when Claude queues it at 16:59:57.7, '
            'then it shows queued as yours.',
            () async {
              await world.writes(agent.path, [claudeEnqueue(yours, tookAt)]);
              await world.readThrough(agent.chatId, agent.path);

              expect(
                [
                  for (final item in world.chats.transcripts.queuedOf(
                    agent.chatId,
                  ))
                    (item.kind, item.text),
                ],
                [(ChatItemKind.userText, yours)],
              );
            },
          );
        },
      );

      group(
        'Given a Claude chat whose reply "Reading it." came at 17:00:05,',
        () {
          late ResumeWorld world;
          late ({String agentId, int chatId, String path}) agent;

          setUp(() async {
            world = await ResumeWorld.start(builder, clock: FakeClock(sentAt));
            agent = await world.idleAgent('s674-words');
            await world.writes(agent.path, [
              claudePrompt('prompt-1', yours, sentAt),
              claudeReply(
                'reply-1',
                'Reading it.',
                DateTime.utc(2026, 11, 26, 17, 0, 5),
                tokens: 20000,
              ),
            ]);
            await world.readThrough(agent.chatId, agent.path);
          });

          group(
            'when its reply "Fixed." is dated 17:00:03, and its turn\'s end 17:00:04,',
            () {
              late ChatListRow row;
              late bool atWork;

              setUp(() async {
                await world.writes(agent.path, [
                  claudeReply(
                    'reply-2',
                    'Fixed.',
                    DateTime.utc(2026, 11, 26, 17, 0, 3),
                    tokens: 31000,
                  ),
                  claudeTurnEnd('end-1', DateTime.utc(2026, 11, 26, 17, 0, 4)),
                ]);
                await world.readThrough(agent.chatId, agent.path);
                await world.chats.agents.until(
                  agent.chatId,
                  (record) => !record.atWork,
                  timeout: absentFor,
                );
                row = world.chats.list.rowOf(agent.chatId)!;
                atWork = world.chats.agents.atWorkOf(agent.chatId);
              });

              test('then its row shows "Fixed." as its latest.', () {
                expect(
                  (row.latestMessage, row.line?.text),
                  ('Fixed.', 'Fixed.'),
                );
              });

              test('then its row shows the context of that reply.', () {
                expect(row.contextTokens, 31000);
              });

              test('then its row shows it at rest since that end.', () {
                expect(
                  (
                    atWork,
                    row.lastTurnEndedAt,
                    row.answeredAt,
                  ),
                  (
                    false,
                    DateTime.utc(2026, 11, 26, 17, 0, 4),
                    DateTime.utc(2026, 11, 26, 17, 0, 4),
                  ),
                );
              });
            },
          );

          test(
            'when a `/clear` moves it to another transcript, begun at 17:00:01, and it replies "Started." there at 17:00:03, '
            'then its row shows "Started." as its latest.',
            () async {
              await clearedTo(
                world,
                agent,
                began: DateTime.utc(2026, 11, 26, 17, 0, 1),
                replies: 'Started.',
                at: DateTime.utc(2026, 11, 26, 17, 0, 3),
              );

              expect(
                world.chats.list.rowOf(agent.chatId)?.latestMessage,
                'Started.',
              );
            },
          );
        },
      );

      group(
        'Given a Claude chat whose reply "Reading it." came at 17:00:05, its transcript\'s end not read for its row yet,',
        () {
          late ResumeWorld world;
          late ({String agentId, int chatId, String path}) agent;

          setUp(() async {
            final opens = Completer<void>();
            final reads = Completer<void>();
            world = await ResumeWorld.start(
              builder,
              clock: FakeClock(sentAt),
              tailPace: (_) => opens.future,
            );
            addTearDown(reads.complete);
            world.chats.list.catchUp = (_, _) => reads.future;
            agent = await world.idleAgent('s674-unread');
            opens.complete();
            await until(
              () => world.chats.list.follows(agent.chatId),
              what: 'its tail, on its transcript',
            );
            await world.writes(agent.path, [
              claudeReply(
                'reply-1',
                'Reading it.',
                DateTime.utc(2026, 11, 26, 17, 0, 5),
                tokens: 20000,
              ),
            ]);
            await world.chats.list.readToEnd(agent.chatId);
          });

          test(
            'when a `/clear` moves it to another transcript, begun at 17:00:01, and it replies "Started." there at 17:00:03, '
            'then its row shows "Started." as its latest.',
            () async {
              await clearedTo(
                world,
                agent,
                began: DateTime.utc(2026, 11, 26, 17, 0, 1),
                replies: 'Started.',
                at: DateTime.utc(2026, 11, 26, 17, 0, 3),
              );

              expect(
                world.chats.list.rowOf(agent.chatId)?.latestMessage,
                'Started.',
              );
            },
          );
        },
      );

      group(
        'Given a Claude chat whose turn ended at 17:00:05,',
        () {
          late ResumeWorld world;
          late ({String agentId, int chatId, String path}) agent;

          setUp(() async {
            world = await ResumeWorld.start(builder, clock: FakeClock(sentAt));
            agent = await world.idleAgent('s674-ended');
            final ended = DateTime.utc(2026, 11, 26, 17, 0, 5);
            await world.writes(agent.path, [
              claudePrompt('ended-1', 'Read it.', ended),
              claudeTurnEnd('ended-2', ended),
            ]);
            await rowRead(
              world.chats.list,
              agent.chatId,
              (row) => row.lastTurnEndedAt == ended,
            );
          });

          test(
            'when a `/clear` moves it to another transcript, begun at 17:00:01, and it replies "Started." there at 17:00:03, '
            'then its turn there is known to be under way.',
            () async {
              await clearedTo(
                world,
                agent,
                began: DateTime.utc(2026, 11, 26, 17, 0, 1),
                replies: 'Started.',
                at: DateTime.utc(2026, 11, 26, 17, 0, 3),
              );

              expect(world.chats.list.wroteSinceEnd(agent.chatId), isTrue);
            },
          );

          test(
            'when you stop its next turn, on a line dated 17:00:03, '
            'then its row says its newest turn was over then.',
            () async {
              final stopped = DateTime.utc(2026, 11, 26, 17, 0, 3);
              await world.writes(agent.path, [
                claudePrompt('next-1', 'Go on.', stopped),
                claudeInterrupt('next-2', stopped),
              ]);
              await world.chats.agents.until(
                agent.chatId,
                (record) => record.turnOverAt == stopped,
                timeout: hangAfter,
              );

              expect(
                world.chats.list.rowOf(agent.chatId)?.turnOverAt,
                stopped,
              );
            },
          );
        },
      );

      test(
        'Given a Claude agent at work on "Read it.", '
        'when its reply "Reading it." is read, '
        'then what is done from there stands past that reply\'s line.',
        () async {
          final world = await ResumeWorld.start(
            builder,
            clock: FakeClock(sentAt),
          );
          final agent = await world.idleAgent('s674-placed');
          await world.writes(agent.path, [
            claudePrompt('placed-1', 'Read it.', sentAt),
          ]);
          final reply = TranscriptPlace(
            agent.path,
            File(agent.path).lengthSync(),
          );

          await world.writes(agent.path, [
            claudeReply('placed-2', 'Reading it.', sentAt, tokens: 9000),
          ]);
          await world.chats.list.readToEnd(agent.chatId);

          expect(
            world.chats.agents.placeNow(agent.chatId).isAfter(reply),
            isTrue,
          );
        },
      );

      group(
        'Given two messages "Same" typed into a resumed Claude agent, the first in its queue,',
        () {
          late PauseWorld world;
          late AgentView paused;
          late String path;
          late DateTime queued;

          setUp(() async {
            world = await PauseWorld.start(builder);
            (paused, path) = await world.pausedChat('s674-queue');
            await world.agents.sendToChat(paused.chatId, 'Same');
            await world.agents.sendToChat(paused.chatId, 'Same');
            final resumed = await world.readyResumed(paused);
            await untilHeld(builder, paused.chatId, [
              ('Same', HeldState.typed),
              ('Same', HeldState.typed),
            ]);
            await world.labelSession(
              resumed.id,
              sessionId: 's674-queue',
              path: path,
              source: 'resume',
            );
            await world.untilTailReads(paused.chatId, path);
            queued = DateTime.now().toUtc();
            await appendLines(path, [claudeEnqueue('Same', queued)]);
            await untilHeld(builder, paused.chatId, [
              ('Same', HeldState.typed),
            ]);
          });

          test(
            'when its queue gives the first back on a line dated 2.4 s before, '
            'then the second still waits for its own line.',
            () async {
              final at = queued.subtract(const Duration(milliseconds: 2400));
              await appendLines(path, [
                claudeDequeue(at),
                claudePrompt('dequeued', 'Same', at),
              ]);
              await world.list.readToEnd(paused.chatId);

              expect(
                [
                  for (final item in world.agents.heldOf(paused.chatId))
                    item.text,
                ],
                ['Same'],
              );
            },
          );
        },
      );

      group(
        'Given a paused Claude chat your "Next" was sent to, typed into its resumed agent,',
        () {
          late PauseWorld world;
          late AgentView resumed;
          late String path;

          setUp(() async {
            world = await PauseWorld.start(builder);
            final (paused, transcript) = await world.pausedChat('s674-held');
            path = transcript;
            await world.agents.sendToChat(paused.chatId, 'Next');
            resumed = await world.readyResumed(paused);
            await untilHeld(builder, paused.chatId, [
              ('Next', HeldState.typed),
            ]);
          });

          test(
            'when its transcript shows it taken, dated 2.4 s before it was typed, '
            'then it waits for the chat no more.',
            () async {
              await world.labelSession(
                resumed.id,
                sessionId: 's674-held',
                path: path,
                source: 'resume',
              );
              await appendLines(path, [
                claudePrompt(
                  'next-1',
                  'Next',
                  DateTime.now().toUtc().subtract(
                    const Duration(milliseconds: 2400),
                  ),
                ),
              ]);

              await untilHeld(builder, resumed.chatId, []);

              expect(world.agents.heldOf(resumed.chatId), isEmpty);
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}

/// Moves [agent]'s chat to another transcript, as its `/clear` does: begun
/// at [began] on your message, its tail on it, and then its reply [replies]
/// there, dated [at], told.
Future<void> clearedTo(
  ResumeWorld world,
  ({String agentId, int chatId, String path}) agent, {
  required DateTime began,
  required String replies,
  required DateTime at,
}) async {
  final cleared = '${(await scratchFolder()).path}/cleared.jsonl';
  await writeLines(cleared, [
    claudePrompt('cleared-1', 'Start over.', began),
  ]);
  await world.chats.labelSession(
    agent.agentId,
    sessionId: 'cleared-${agent.chatId}',
    path: cleared,
    source: 'clear',
    at: 1794034800000,
  );
  await until(
    () => world.chats.list.rowOf(agent.chatId)?.sessionSince == began,
    what: 'its session, begun on the cleared transcript',
  );
  await world.writes(cleared, [
    claudeReply('cleared-2', replies, at, tokens: 9000),
  ]);
  await world.chats.list.readToEnd(agent.chatId);
}
