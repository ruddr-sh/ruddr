import 'dart:convert';

import 'package:ruddr_server/src/agents/agent_machine.dart' as m;
import 'package:ruddr_server/src/agents/taught_skills.dart';
import 'package:ruddr_server/src/chats/chat_images.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../agents/send_images_test.dart' show png;
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../transcripts/support/fixtures.dart' show scratchFolder;
import 'support/compaction_world.dart' hide codexTurnEnd;
import 'support/fake_clock.dart';
import 'support/resume_world.dart';

/// A message of yours is known as its agent took it, whatever the server put
/// around your words as it typed them and however its agent recorded it
/// (S740): a thread on words, with an image, queued while it works, or read
/// back after a restart; your words that read as a tag; a skill, a command
/// file or a command Claude runs itself. So its chat rests as its turn ends,
/// and Pause takes it at once. Another message proves none of them.
void main() {
  withServerpod(
    'A message of yours is known as its agent takes it',
    (builder, _) {
      final answeredAt = DateTime.utc(2026, 12, 24, 16, 59);
      final sentAt = DateTime.utc(2026, 12, 24, 17);
      final tookAt = DateTime.utc(2026, 12, 24, 17, 0, 1);
      final endedAt = DateTime.utc(2026, 12, 24, 17, 0, 5);
      final againAt = DateTime.utc(2026, 12, 24, 17, 0, 10);
      final againEndedAt = DateTime.utc(2026, 12, 24, 17, 0, 15);

      /// Waits for chat [chatId]'s record to rest in [world], and gives its
      /// phase then, as it is when the wait runs out (mechanics only).
      Future<m.AgentPhase?> phaseOnceResting(
        ResumeWorld world,
        int chatId,
      ) async {
        await world.chats.agents.until(
          chatId,
          (record) => record.phase == m.AgentPhase.resting,
          timeout: hangAfter,
        );
        return world.chats.agents.recordOf(chatId)?.phase;
      }

      /// Waits for chat [chatId]'s record in [world] to hear its turn ended at
      /// [end], and gives its phase then (mechanics only).
      Future<m.AgentPhase?> phaseOnceEnded(
        ResumeWorld world,
        int chatId,
        DateTime end,
      ) async => (await world.chats.agents.until(
        chatId,
        (record) => record.liveTerminal?.endedAt == end,
        timeout: hangAfter,
      ))?.phase;

      group(
        'Given a resting Codex chat, its session given no skills yet,',
        () {
          late ResumeWorld world;
          late ({String agentId, int chatId, String path}) agent;

          setUp(() async {
            world = await ResumeWorld.start(
              builder,
              clock: FakeClock(sentAt),
              images: ChatImages(
                directory: '${(await scratchFolder()).path}/images',
              ),
            );
            world.chats.agents.taughtSkills = TaughtSkills(
              ruddr: '## ruddr: Run your team.',
              quiet: '## quiet: Work quietly.',
            );
            agent = await world.idleAgent(
              's782-image',
              kind: AgentKind.codex,
            );
          });

          test(
            'when you send it blue.png with no words, its skills going in ahead of it, and its transcript shows it taken and its turn ended, '
            'then it rests.',
            () async {
              await world.chats.agents.sendToChat(
                agent.chatId,
                '',
                images: [
                  ChatImage(name: 'blue.png', bytes: png([1])),
                ],
              );
              final [typed] = world.typedInto(agent.agentId);
              final path = typed.trimRight().split('\n').last;
              await world.writes(agent.path, [
                jsonEncode({
                  'timestamp': tookAt.toIso8601String(),
                  'type': 'event_msg',
                  'payload': {
                    'type': 'item_completed',
                    'item': {
                      'type': 'UserMessage',
                      'id': 'prompt-1',
                      'content': [
                        {
                          'type': 'text',
                          'text': typed.replaceFirst(path, '[Image #1]'),
                        },
                        {'type': 'local_image', 'path': path},
                      ],
                    },
                  },
                }),
                codexTurnEnd(endedAt),
              ]);
              final phase = await phaseOnceResting(world, agent.chatId);

              expect(phase, m.AgentPhase.resting);
            },
          );
        },
      );

      group(
        'Given a resting Claude chat whose agent answered "The answer is in.",',
        () {
          late ResumeWorld world;
          late ({String agentId, int chatId, String path}) agent;

          /// Starts a thread on "answer", at 4 of that answer, with [text]
          /// and [images].
          Future<ChatThread> startOnAnswer(
            String text, {
            List<ChatImage> images = const [],
          }) => world.threads!.begin(
            agent.chatId,
            text,
            topic: 'The answer',
            fromItem: 'answer-1',
            words: QuotedWords(text: 'answer', start: 4),
            images: images,
          );

          setUp(() async {
            world = await ResumeWorld.start(
              builder,
              clock: FakeClock(sentAt),
              threads: true,
              images: ChatImages(
                directory: '${(await scratchFolder()).path}/images',
              ),
            );
            agent = await world.idleAgent('s740-thread');
            await world.writes(agent.path, [
              claudePrompt('ask-1', 'Is it in?', answeredAt),
              claudeReply(
                'answer-1',
                'The answer is in.',
                answeredAt,
                tokens: 9,
              ),
              claudeTurnEnd('end-0', answeredAt),
            ]);
            await world.readThrough(agent.chatId, agent.path);
          });

          test(
            'when you start a thread on its word "answer" with "Which answer came?", and its transcript shows it taken and its turn ended, '
            'then it rests.',
            () async {
              await startOnAnswer('Which answer came?');
              await world.writes(agent.path, [
                claudePrompt(
                  'prompt-1',
                  '[thread t1 · The answer] Which answer came?\n\n'
                      'on the words “answer”',
                  tookAt,
                ),
                claudeTurnEnd('end-1', endedAt),
              ]);
              final phase = await phaseOnceResting(world, agent.chatId);

              expect(phase, m.AgentPhase.resting);
            },
          );

          test(
            'when you start a thread on its word "answer" with "Which answer came?", its turn ends and you pause it, '
            'then it\'s paused.',
            () async {
              await startOnAnswer('Which answer came?');
              await world.writes(agent.path, [
                claudePrompt(
                  'prompt-1',
                  '[thread t1 · The answer] Which answer came?\n\n'
                      'on the words “answer”',
                  tookAt,
                ),
                claudeTurnEnd('end-1', endedAt),
              ]);
              await phaseOnceEnded(world, agent.chatId, endedAt);
              await untilDone(
                world.pauses.pause(agent.chatId),
                'its pause',
              );

              expect(
                world.chats.agents.recordOf(agent.chatId)?.stand,
                isA<m.Paused>(),
              );
            },
          );

          test(
            'when you start a thread on its word "answer" with "Which one is this?" and blue.png, and its transcript shows it taken, its image first and its blank line gone, and its turn ended, '
            'then it rests.',
            () async {
              await startOnAnswer(
                'Which one is this?',
                images: [
                  ChatImage(name: 'blue.png', bytes: png([1])),
                ],
              );
              await world.writes(agent.path, [
                claudeImagePrompt(
                  'prompt-1',
                  '[Image #1] [thread t1 · The answer] Which one is this?\n'
                      'on the words “answer”',
                  tookAt,
                  images: 1,
                ),
                claudeTurnEnd('end-1', endedAt),
              ]);
              final phase = await phaseOnceResting(world, agent.chatId);

              expect(phase, m.AgentPhase.resting);
            },
          );

          test(
            'when you start a thread on its word "answer" with "Which answer came?", and its transcript shows another message taken and its turn ended, '
            'then it is still at work: yours never went in.',
            () async {
              await startOnAnswer('Which answer came?');
              await world.writes(agent.path, [
                claudePrompt(
                  'prompt-1',
                  '[thread t1 · The answer] Something else\n\n'
                      'on the words “answer”',
                  tookAt,
                ),
                claudeTurnEnd('end-1', endedAt),
              ]);
              final phase = await phaseOnceEnded(world, agent.chatId, endedAt);

              expect(phase, m.AgentPhase.working);
            },
          );

          test(
            'when you start a thread on nothing with "[thread t9 · Old] says so", words that read as a tag, and its transcript shows it taken and its turn ended, '
            'then it rests.',
            () async {
              await world.threads!.begin(
                agent.chatId,
                '[thread t9 · Old] says so',
                topic: 'Tags',
              );
              await world.writes(agent.path, [
                claudePrompt(
                  'prompt-1',
                  '[thread t1 · Tags] [thread t9 · Old] says so',
                  tookAt,
                ),
                claudeTurnEnd('end-1', endedAt),
              ]);
              final phase = await phaseOnceResting(world, agent.chatId);

              expect(phase, m.AgentPhase.resting);
            },
          );

          test(
            'when you start a thread on its word "answer" with "Which one is this?" and blue.png while it works, and Claude queues it, takes it into the turn under way and that turn ends, '
            'then it rests.',
            () async {
              const recorded =
                  '[Image #1] [thread t1 · The answer] Which one is this?\n'
                  'on the words “answer”';
              await world.status(agent.agentId, 'working');
              await startOnAnswer(
                'Which one is this?',
                images: [
                  ChatImage(name: 'blue.png', bytes: png([1])),
                ],
              );
              await world.writes(agent.path, [
                claudeEnqueue(recorded, tookAt),
              ]);
              await world.chats.agents.until(
                agent.chatId,
                (record) => record.liveAsks.any((it) => it.waiting),
                timeout: hangAfter,
              );

              await world.writes(agent.path, [
                claudeRemove(recorded, endedAt),
                takenWithImage('taken-1', recorded, endedAt),
                claudeTurnEnd('end-1', againAt),
              ]);
              await world.status(agent.agentId, 'idle');
              final phase = await phaseOnceResting(world, agent.chatId);

              expect(phase, m.AgentPhase.resting);
            },
          );

          group(
            'when you start a thread on its word "answer" with "Which answer came?", and the server stops, its transcript shows it taken and its turn ended meanwhile, and the server starts again,',
            () {
              late ResumeWorld again;
              late m.AgentPhase? phase;

              setUp(() async {
                await startOnAnswer('Which answer came?');
                await world.close();
                await world.writes(agent.path, [
                  claudePrompt(
                    'prompt-1',
                    '[thread t1 · The answer] Which answer came?\n\n'
                        'on the words “answer”',
                    tookAt,
                  ),
                  claudeTurnEnd('end-1', endedAt),
                ]);
                again = await ResumeWorld.start(
                  builder,
                  clock: world.clock,
                  core: world.chats.core,
                  terminals: world.chats.terminals,
                  threads: true,
                );
                phase = await phaseOnceResting(again, agent.chatId);
              });

              test('then it rests.', () {
                expect(phase, m.AgentPhase.resting);
              });

              test('then its message is proven by its line.', () {
                expect(
                  again.chats.agents
                      .recordOf(agent.chatId)
                      ?.asks
                      .where((it) => it.phase == m.AskPhase.unproven),
                  isEmpty,
                );
              });
            },
          );
        },
      );

      group(
        'Given a Claude chat whose agent answered "The answer is in.", and your two threads on its word "answer", each started with "Which answer came?", the first taken and the second waiting in Claude\'s queue,',
        () {
          late ResumeWorld world;
          late ({String agentId, int chatId, String path}) agent;
          const second =
              '[thread t2 · The answer] Which answer came?\n\n'
              'on the words “answer”';

          setUp(() async {
            world = await ResumeWorld.start(
              builder,
              clock: FakeClock(sentAt),
              threads: true,
            );
            agent = await world.idleAgent('s740-twice');
            await world.writes(agent.path, [
              claudePrompt('ask-1', 'Is it in?', answeredAt),
              claudeReply(
                'answer-1',
                'The answer is in.',
                answeredAt,
                tokens: 9,
              ),
              claudeTurnEnd('end-0', answeredAt),
            ]);
            await world.readThrough(agent.chatId, agent.path);
            await world.threads!.begin(
              agent.chatId,
              'Which answer came?',
              topic: 'The answer',
              fromItem: 'answer-1',
              words: QuotedWords(text: 'answer', start: 4),
            );
            await world.threads!.begin(
              agent.chatId,
              'Which answer came?',
              topic: 'The answer',
              fromItem: 'answer-1',
              words: QuotedWords(text: 'answer', start: 4),
            );
            await world.writes(agent.path, [
              claudePrompt(
                'prompt-1',
                '[thread t1 · The answer] Which answer came?\n\n'
                    'on the words “answer”',
                tookAt,
              ),
              claudeEnqueue(second, tookAt),
            ]);
            await world.chats.agents.until(
              agent.chatId,
              (record) => record.liveAsks.any((it) => it.waiting),
              timeout: hangAfter,
            );
          });

          test(
            'when the first\'s turn ends, '
            'then it is still at work: the second is to come.',
            () async {
              await world.writes(agent.path, [claudeTurnEnd('end-1', endedAt)]);
              final phase = await phaseOnceEnded(world, agent.chatId, endedAt);

              expect(phase, m.AgentPhase.working);
            },
          );

          test(
            'when the first\'s turn ends, Claude takes the second and its turn ends too, '
            'then it rests.',
            () async {
              await world.writes(agent.path, [
                claudeTurnEnd('end-1', endedAt),
                claudeDequeue(againAt),
                claudePrompt('prompt-2', second, againAt),
                claudeTurnEnd('end-2', againEndedAt),
              ]);
              final phase = await phaseOnceResting(world, agent.chatId);

              expect(phase, m.AgentPhase.resting);
            },
          );
        },
      );

      test(
        'Given a resting Codex chat whose agent answered "The answer is in.", '
        'when you start a thread on its word "answer" with "Which answer came?", and its transcript shows it taken and its turn ended, '
        'then it rests.',
        () async {
          final world = await ResumeWorld.start(
            builder,
            clock: FakeClock(sentAt),
            threads: true,
          );
          final agent = await world.idleAgent(
            's740-codex',
            kind: AgentKind.codex,
          );
          await world.writes(agent.path, [
            codexPrompt('ask-1', 'Is it in?', answeredAt),
            codexReply('answer-1', 'The answer is in.', answeredAt),
            codexTurnEnd(answeredAt),
          ]);
          await world.readThrough(agent.chatId, agent.path);

          await world.threads!.begin(
            agent.chatId,
            'Which answer came?',
            topic: 'The answer',
            fromItem: 'answer-1',
            words: QuotedWords(text: 'answer', start: 4),
          );
          await world.writes(agent.path, [
            codexPrompt(
              'prompt-1',
              '[thread t1 · The answer] Which answer came?\n\n'
                  'on the words “answer”',
              tookAt,
            ),
            codexTurnEnd(endedAt),
          ]);
          final phase = await phaseOnceResting(world, agent.chatId);

          expect(phase, m.AgentPhase.resting);
        },
      );

      group('Given a resting Claude chat,', () {
        late ResumeWorld world;
        late ({String agentId, int chatId, String path}) agent;

        setUp(() async {
          world = await ResumeWorld.start(builder, clock: FakeClock(sentAt));
          agent = await world.idleAgent('s740-commands');
        });

        group(
          'when you send "Ada" to its skill greet, and its transcript shows Claude taking the skill on, answering "Hello, Ada" and its turn ended,',
          () {
            late m.AgentPhase? phase;
            late List<String?> yours;

            setUp(() async {
              await world.chats.agents.sendToChat(
                agent.chatId,
                r'$greet Ada',
                chips: [
                  MessageChip(
                    kind: MessageChipKind.skill,
                    value: 'greet',
                    start: 0,
                    end: 6,
                  ),
                ],
              );
              await world.writes(agent.path, [
                claudeSkillCommand('prompt-1', 'greet', tookAt, args: 'Ada'),
                claudeReply('reply-1', 'Hello, Ada', tookAt, tokens: 9),
                claudeTurnEnd('end-1', endedAt),
              ]);
              phase = await phaseOnceResting(world, agent.chatId);
              final page = await world.chats.transcripts.page(agent.chatId);
              yours = [
                for (final item in page.items)
                  if (item.kind == ChatItemKind.userText) item.text,
              ];
            });

            test('then it rests.', () {
              expect(phase, m.AgentPhase.resting);
            });

            test('then its thread holds "/greet Ada" as your message.', () {
              expect(yours, ['/greet Ada']);
            });

            test('then its row says its agent answered you.', () {
              expect(
                world.chats.list.rowOf(agent.chatId)?.answeredAt,
                endedAt,
              );
            });
          },
        );

        test(
          'when you send "/context", which Claude runs itself, its line in the transcript with no turn, '
          'then it rests.',
          () async {
            await world.chats.agents.sendToChat(agent.chatId, '/context');
            await world.writes(agent.path, [
              claudeOwnCommand('command-1', 'context', tookAt),
            ]);
            final phase = await phaseOnceResting(world, agent.chatId);

            expect(phase, m.AgentPhase.resting);
          },
        );

        test(
          'when you send "/compact", and its transcript shows it compacted, its command\'s line after, with no turn, '
          'then it rests.',
          () async {
            await world.chats.agents.sendToChat(agent.chatId, '/compact');
            await world.writes(agent.path, [
              claudeCompaction(
                'compacted-1',
                tookAt,
                trigger: 'manual',
                before: 60000,
                after: 5000,
              ),
              claudeCompactCommand('command-1', endedAt),
            ]);
            final phase = await phaseOnceResting(world, agent.chatId);

            expect(phase, m.AgentPhase.resting);
          },
        );

        group(
          'when you send "/greet Ada" and the server stops, its transcript shows Claude taking the skill on and its turn ended meanwhile, and the server starts again,',
          () {
            late ResumeWorld again;
            late m.AgentPhase? phase;

            setUp(() async {
              await world.chats.agents.sendToChat(agent.chatId, '/greet Ada');
              await world.close();
              await world.writes(agent.path, [
                claudeSkillCommand('prompt-1', 'greet', tookAt, args: 'Ada'),
                claudeTurnEnd('end-1', endedAt),
              ]);
              again = await ResumeWorld.start(
                builder,
                clock: world.clock,
                core: world.chats.core,
                terminals: world.chats.terminals,
              );
              phase = await phaseOnceResting(again, agent.chatId);
            });

            test('then it rests.', () {
              expect(phase, m.AgentPhase.resting);
            });

            test('then its message is proven by its line.', () {
              expect(
                again.chats.agents
                    .recordOf(agent.chatId)
                    ?.asks
                    .where((it) => it.phase == m.AskPhase.unproven),
                isEmpty,
              );
            });
          },
        );
      });

      test(
        'Given a Claude chat at work, Claude\'s queue holding your "/greet Bob", '
        'when the turn under way ends, Claude takes the skill on and that turn ends, '
        'then it rests.',
        () async {
          final world = await ResumeWorld.start(
            builder,
            clock: FakeClock(sentAt),
          );
          final agent = await world.idleAgent('s740-skill-queued');
          await world.status(agent.agentId, 'working');
          await world.chats.agents.sendToChat(agent.chatId, '/greet Bob');
          await world.writes(agent.path, [
            claudeEnqueue('/greet Bob', tookAt),
          ]);
          await world.chats.agents.until(
            agent.chatId,
            (record) => record.liveAsks.any((it) => it.waiting),
            timeout: hangAfter,
          );

          await world.writes(agent.path, [
            claudeDequeue(endedAt),
            claudeTurnEnd('end-0', endedAt),
            claudeSkillCommand('prompt-1', 'greet', againAt, args: 'Bob'),
            claudeTurnEnd('end-1', againEndedAt),
          ]);
          await world.status(agent.agentId, 'idle');
          final phase = await phaseOnceResting(world, agent.chatId);

          expect(phase, m.AgentPhase.resting);
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
