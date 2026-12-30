import 'dart:async';

import 'package:ruddr_server/src/agents/queue_pulls.dart';
import 'package:ruddr_server/src/chats/chat_images.dart';
import 'package:ruddr_server/src/decisions/ask_sent.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/chat_tail.dart' show TailDequeued;
import 'package:test/test.dart';

import '../agents/support/fleet_shows.dart';
import '../agents/support/held_messages.dart';
import '../chats/support/held_sessions.dart';
import '../hc/support/unsure_answers.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart' show agentError, failureOf;
import '../transcripts/image_paths_test.dart' show png;
import '../transcripts/support/fixtures.dart';
import 'support/queueing_claude.dart';
import 'support/thread_world.dart';

/// ↑ in a box takes back what you queued in that box alone, a chat's composer
/// its messages and a thread's box its replies, and the rest stays queued
/// (S934; shell.md, Up takes the queue back). Claude gives its queue whole, so
/// the rest goes out with it and back in, in its order: shown as queued all the
/// while, and in once, whatever comes between.
void main() {
  withServerpod(
    'Up in one box of a chat',
    (builder, _) {
      const typo = 'Fix the typo.';
      const fixes = 'Do they list the fixes?';
      const docs = 'And the docs?';
      const fixesTyped = '[thread t1 · Release notes] $fixes';
      const docsTyped = '[thread t2 · Docs] $docs';

      late ThreadWorld world;
      late ThreadChat chat;
      late QueueingClaude claude;
      late QueuePulls pulls;

      // The agents' own writes, which a test holds.
      late HeldSessions writes;

      /// The services of a world with a Claude at work, its queue empty.
      Future<void> claudeAtWork({ChatImages? images}) async {
        writes = HeldSessions(builder);
        addTearDown(writes.release);
        world = await ThreadWorld.start(
          builder,
          images: images,
          agentSessions: writes.call,
          settleAfter: const Duration(milliseconds: 100),
        );
        chat = await world.claudeChat();
        claude = await QueueingClaude.atWork(world, chat);
        pulls = QueuePulls(
          agents: world.chats.agents,
          transcripts: world.chats.transcripts,
        );
      }

      /// Your [text] sent from the chat's composer, and queued.
      Future<void> fromComposer(String text) async {
        final queued = claude.queue.length;
        await world.chats.agents.sendToChat(chat.chatId, text);
        await claude.showsQueued(queued + 1);
      }

      /// Your [text] sent from a review's sheet, with that review's address, and
      /// queued.
      Future<void> fromReview(String text) async {
        final queued = claude.queue.length;
        final (:yours, :after) = askSent(
          text,
          boxes: const {},
          rest: ['https://github.com/acme/harbor/pull/11'],
        );
        await world.chats.agents.sendToChat(chat.chatId, yours, after: after);
        await claude.showsQueued(queued + 1);
      }

      /// Your [text] sent as the first message of a new thread on [topic], and
      /// queued; answers the thread.
      Future<ChatThread> inThread(
        String topic,
        String text, {
        List<ChatImage> images = const [],
      }) async {
        final queued = claude.queue.length;
        final thread = await world.threads.begin(
          chat.chatId,
          text,
          topic: topic,
          images: images,
        );
        await claude.showsQueued(queued + 1);
        return thread;
      }

      /// Whether a call presses keys (mechanics only).
      bool pressing(String method, Map<String, Object?> params) =>
          method == 'terminal.keys';

      /// The words of [answer], in order.
      List<String> words(List<PulledMessage> answer) => [
        for (final message in answer) message.text,
      ];

      group(
        'Given a working Claude chat whose queue holds your "Fix the typo." from its composer, your "Do they list the fixes?" from thread t1 and your "And the docs?" from thread t2,',
        () {
          late ChatThread first;
          late ChatThread second;
          late QueueShown device;

          setUp(() async {
            await claudeAtWork();
            await fromComposer(typo);
            first = await inThread('Release notes', fixes);
            second = await inThread('Docs', docs);
            device = await QueueShown.on(world, chat);
          });

          test(
            'when you press ↑ in the composer, '
            'then "Fix the typo." alone comes back, by the id it was queued under.',
            () async {
              final id = device.idOf(typo);

              final answer = await pulls.pullOf(chat.chatId);

              expect(
                [for (final message in answer) (message.id, message.text)],
                [(id, typo)],
              );
            },
          );

          test(
            'when you press ↑ in the composer, '
            'then Claude\'s queue holds the two replies again, in their order.',
            () async {
              await pulls.pullOf(chat.chatId);
              await claude.allBack();

              expect(claude.queue, [fixesTyped, docsTyped]);
            },
          );

          test(
            'when you press ↑ in the composer, '
            'then a device shows each reply queued once at every change.',
            () async {
              final before = device.changes.length;

              await pulls.pullOf(chat.chatId);
              await claude.allBack();
              await until(
                () => device.now.every((item) => item.was != null),
                what: 'both queued again',
              );

              expect(
                [
                  for (final shown in device.changes.skip(before))
                    [
                      for (final item in shown)
                        if (item.text != typo) (item.text, item.threadId),
                    ]..sort((a, b) => a.$2!.compareTo(b.$2!)),
                ],
                everyElement([(fixes, first.id), (docs, second.id)]),
              );
            },
          );

          test(
            'when you press ↑ in the composer, '
            'then each reply, queued again, names the id it stood under.',
            () async {
              final ids = [device.idOf(fixes), device.idOf(docs)];

              await pulls.pullOf(chat.chatId);
              await claude.allBack();
              await until(
                () => device.now.every((item) => item.was != null),
                what: 'both queued again',
              );

              expect([for (final item in device.now) item.was], ids);
            },
          );

          test(
            'when you press ↑ in the composer, and both replies are in Claude\'s queue again, '
            'then the server holds none of them.',
            () async {
              await pulls.pullOf(chat.chatId);
              await claude.allBack();
              await untilHeld(builder, chat.chatId, []);

              expect(world.chats.agents.heldOf(chat.chatId), isEmpty);
            },
          );

          group(
            'when you press ↑ in the composer, and Claude takes "Do they list the fixes?" into its turn as the server writes down what stays queued,',
            () {
              late List<PulledMessage> answer;
              late List<(String, HeldState)> held;

              setUp(() async {
                writes.holdAnswer((rows) => rows is List<HeldMessage>);
                final pulling = pulls.pullOf(chat.chatId);
                await untilDone(writes.held, 'the two replies written down');
                await claude.takes(fixesTyped);
                await world.chats.agents.until(
                  chat.chatId,
                  (record) => record.asks.any((ask) => ask.takenAt != null),
                  timeout: hangAfter,
                );
                writes.release();
                answer = await pulling;
                await claude.allBack();
                await until(
                  () => device.now.any(
                    (item) => item.text == docs && item.was != null,
                  ),
                  what: 'the other reply queued again',
                );
                await until(
                  () async => (await heldOnDisk(builder, chat.chatId)).every(
                    (row) => row.$1 != docsTyped,
                  ),
                  what: 'the other reply let go of',
                );
                held = await heldOnDisk(builder, chat.chatId);
              });

              test(
                'then "Fix the typo." alone comes back to its box (S1002).',
                () {
                  expect(words(answer), [typo]);
                },
              );

              test('then "And the docs?" alone is queued again (S1002).', () {
                expect(claude.queue, [docsTyped]);
              });

              test(
                'then the server keeps none of them to go in again (S1002).',
                () {
                  expect(held, isEmpty);
                },
              );

              test(
                'then a device shows "And the docs?" alone waiting (S1002).',
                () {
                  expect([for (final item in device.now) item.text], [docs]);
                },
              );
            },
          );

          test(
            'when you press ↑ in t1\'s box, '
            'then its "Do they list the fixes?" alone comes back, and the others are queued again in their order.',
            () async {
              final answer = await pulls.pullOf(
                chat.chatId,
                threadId: first.id,
              );
              await claude.allBack();

              expect(
                (words(answer).join('\n'), claude.queue.join('\n')),
                (fixes, '$typo\n$docsTyped'),
              );
            },
          );

          test(
            'when you press ↑ in t2\'s box, '
            'then its "And the docs?" alone comes back, and the others are queued again in their order.',
            () async {
              final answer = await pulls.pullOf(
                chat.chatId,
                threadId: second.id,
              );
              await claude.allBack();

              expect(
                (words(answer).join('\n'), claude.queue.join('\n')),
                (docs, '$typo\n$fixesTyped'),
              );
            },
          );

          test(
            'when you press ↑ in the composer and in t1\'s box at once, '
            'then each box gets its own, and "And the docs?" is queued once.',
            () async {
              final answers = await Future.wait([
                pulls.pullOf(chat.chatId),
                pulls.pullOf(chat.chatId, threadId: first.id),
              ]);
              await claude.allBack();

              expect(
                [for (final answer in answers) ...words(answer)],
                [typo, fixes],
              );
              expect(claude.queue, [docsTyped]);
            },
          );

          test(
            'when you press ↑ in the composer, in t1\'s box and in t2\'s, each once the one before is over, '
            'then "And the docs?" comes back with the two ids it stood under before its own, the oldest first.',
            () async {
              final oldest = device.idOf(docs);
              await pulls.pullOf(chat.chatId);
              await claude.allBack();
              await until(
                () => device.idOf(docs) != oldest,
                what: 'it queued again',
              );
              final next = device.idOf(docs);
              await pulls.pullOf(chat.chatId, threadId: first.id);
              await claude.allBack();

              final answer = await pulls.pullOf(
                chat.chatId,
                threadId: second.id,
              );

              expect(
                [for (final message in answer) message.was],
                [
                  [oldest, next],
                ],
              );
            },
          );

          test(
            'when you press ↑ in t1\'s box on two devices at once, '
            'then the first gets its reply, the second nothing.',
            () async {
              final answers = await Future.wait([
                pulls.pullOf(chat.chatId, threadId: first.id),
                pulls.pullOf(chat.chatId, threadId: first.id),
              ]);

              expect(
                [for (final answer in answers) words(answer)],
                [
                  [fixes],
                  <String>[],
                ],
              );
            },
          );

          test(
            'when you press ↑ in the composer, and hc presses it and loses its answer, '
            'then "Fix the typo." comes back still, and both replies are queued again.',
            () async {
              nextUnsure(world.chats.core, pressing, does: true);

              final answer = await pulls.pullOf(chat.chatId);
              await claude.allBack();

              expect(words(answer), [typo]);
              expect(claude.queue, [fixesTyped, docsTyped]);
            },
          );

          test(
            'when you press ↑ in t1\'s box, which hc never presses and loses its answer, and then in the composer, '
            'then the first says its answer was lost, and the second leaves the two replies alone queued, with nothing held for Claude.',
            () async {
              nextUnsure(world.chats.core, pressing, does: false);
              final lost = await failureOf(
                () => pulls.pullOf(chat.chatId, threadId: first.id),
              );
              await claude.allBack();

              await pulls.pullOf(chat.chatId);
              await claude.allBack();
              await untilHeld(builder, chat.chatId, []);

              expect(
                lost,
                agentError(
                  AgentErrorKind.unavailable,
                  'its answer was lost, so it may have gone through',
                ),
              );
              expect(claude.queue, [fixesTyped, docsTyped]);
            },
          );

          test(
            'when an app from before asks for the whole queue, '
            'then all three come back, and Claude\'s queue is empty.',
            () async {
              final answer = await pulls.pull(chat.chatId);

              expect(
                (answer?.text, claude.queue.length),
                ('$typo\n$fixes\n$docs', 0),
              );
            },
          );

          test(
            'when you press ↑ in the composer, and Claude takes "Do they list the fixes?" into its turn as Up goes in, '
            'then only "And the docs?" is queued again.',
            () async {
              claude.asUp = () => claude.takes(fixesTyped);

              await pulls.pullOf(chat.chatId);
              await claude.allBack();

              expect(claude.queue, [docsTyped]);
            },
          );

          test(
            'when you press ↑ in the composer, and Claude takes "Fix the typo." into its turn as Up goes in, '
            'then nothing comes back, and both replies are queued again.',
            () async {
              claude.asUp = () => claude.takes(typo);

              final answer = await pulls.pullOf(chat.chatId);
              await claude.allBack();

              expect(words(answer), isEmpty);
              expect(claude.queue, [fixesTyped, docsTyped]);
            },
          );

          test(
            'when you press ↑ in the composer, and a device opens the chat before Claude has a reply again, '
            'then that device shows both replies queued.',
            () async {
              claude.holdsTyping();
              await pulls.pullOf(chat.chatId);

              final opened = await QueueShown.on(world, chat);

              expect(
                [
                  for (final item in opened.changes.first)
                    (item.text, item.threadId, item.held),
                ],
                [(fixes, first.id, false), (docs, second.id, false)],
              );
            },
          );

          test(
            'when you press ↑ in the composer and send "And run the tests." with hc\'s answer to the first reply still to come, '
            'then it\'s queued after both.',
            () async {
              claude.holdsTyping();
              await pulls.pullOf(chat.chatId);
              await claude.isOwed(1);

              final sent = world.chats.agents.sendToChat(
                chat.chatId,
                'And run the tests.',
              );
              await claude.isOwed(2);
              claude.takesTyping();
              await sent;
              await claude.showsQueued(3);

              expect(claude.queue, [
                fixesTyped,
                docsTyped,
                'And run the tests.',
              ]);
            },
          );
        },
      );

      group(
        'Given a working Claude chat whose queue holds your "Do they list the fixes?" from thread t1 alone,',
        () {
          setUpAll(() async {
            await claudeAtWork();
            await inThread('Release notes', fixes);
          });

          group('when you press ↑ in the composer,', () {
            late List<PulledMessage> answer;

            setUpAll(() async {
              answer = await pulls.pullOf(chat.chatId);
            });

            test('then nothing comes back.', () {
              expect(answer, isEmpty);
            });

            test('then no key is pressed in its terminal.', () {
              expect(world.chats.terminals.pressed, isEmpty);
            });

            test('then the reply is queued as it was.', () {
              expect(claude.queue, [fixesTyped]);
            });
          });
        },
      );

      group(
        'Given a working Claude chat whose queue holds your "Look at the moorings.", asked of it on a review, alone,',
        () {
          late String typed;

          setUpAll(() async {
            await claudeAtWork();
            await fromReview('Look at the moorings.');
            typed = claude.queue.single;
          });

          group('when you press ↑ in the composer,', () {
            late List<PulledMessage> answer;

            setUpAll(() async {
              answer = await pulls.pullOf(chat.chatId);
            });

            test('then nothing comes back.', () {
              expect(answer, isEmpty);
            });

            test('then no key is pressed in its terminal.', () {
              expect(world.chats.terminals.pressed, isEmpty);
            });

            test('then the ask is queued as it was.', () {
              expect(claude.queue, [typed]);
            });
          });
        },
      );

      group(
        'Given a working Claude chat whose queue holds your "Look at the moorings.", asked of it on a review, and your "Fix the typo." from its composer,',
        () {
          late String typed;

          setUp(() async {
            await claudeAtWork();
            await fromReview('Look at the moorings.');
            typed = claude.queue.single;
            await fromComposer(typo);
          });

          test(
            'when you press ↑ in the composer, '
            'then "Fix the typo." alone comes back.',
            () async {
              final answer = await pulls.pullOf(chat.chatId);

              expect(words(answer), [typo]);
            },
          );

          test(
            'when a device opens the chat, '
            'then the ask alone says that it is one.',
            () async {
              final device = await QueueShown.on(world, chat);

              expect(
                [for (final item in device.now) (item.text, item.fromAsk)],
                [('Look at the moorings.', true), (typo, null)],
              );
            },
          );

          test(
            'when you press ↑ in the composer, and Claude asks for a permission before the ask is back, '
            'then the ask waits, and says still that it is one.',
            () async {
              claude.onceOut = () async {
                world.chats.terminals.refuseSend = 'blocked';
                await statusShown(
                  world.chats.agents,
                  world.chats.terminals,
                  chat.agent.id,
                  'blocked',
                );
              };

              await pulls.pullOf(chat.chatId);
              await claude.allBack();

              expect(
                [
                  for (final item in world.chats.agents.heldOf(chat.chatId))
                    (item.text, item.held, item.fromAsk),
                ],
                [('Look at the moorings.', true, true)],
              );
            },
          );

          test(
            'when you press ↑ in the composer, '
            'then the ask is queued again whole, all that went with it too.',
            () async {
              await pulls.pullOf(chat.chatId);
              await claude.allBack();

              expect(claude.queue, [typed]);
            },
          );

          test(
            'when an app from before asks for the whole queue, '
            'then the words of both come back, as they did.',
            () async {
              final answer = await pulls.pull(chat.chatId);

              expect(answer?.text, 'Look at the moorings.\n$typo');
            },
          );
        },
      );

      group(
        'Given a working Claude chat whose queue holds your "Fix the typo." from its composer and another agent\'s "The parser is fixed.",',
        () {
          const mail = 'The parser is fixed.';
          late ThreadChat mate;
          late String typed;

          setUp(() async {
            await claudeAtWork();
            mate = await world.claudeChat(session: 'mate-session');
            await fromComposer(typo);
            await world.chats.agents.sendToChat(
              chat.chatId,
              mail,
              caller: mate.agent.id,
            );
            await claude.hasQueued(2);
            typed = claude.queue.last;
          });

          test(
            'when you press ↑ in the composer, '
            'then the mail is queued again as it was, its sender\'s name with it.',
            () async {
              await pulls.pullOf(chat.chatId);
              await claude.allBack();

              expect(claude.queue, [typed]);
            },
          );

          test(
            'when you press ↑ in the composer, '
            'then the chat shows the mail no more than it did.',
            () async {
              final before = world.chats.agents.heldOf(chat.chatId);

              await pulls.pullOf(chat.chatId);
              await claude.allBack();

              expect(
                [before, world.chats.agents.heldOf(chat.chatId)],
                everyElement(isEmpty),
              );
            },
          );

          test(
            'when you press ↑ in the composer, the mail goes back, and the server restarts with Claude at work, '
            'then the chat, opened again, shows the mail no more than it did.',
            () async {
              await pulls.pullOf(chat.chatId);
              await claude.allBack();
              await world.close();
              final after = await ThreadWorld.start(
                builder,
                directory: world.directory,
                hcTerminals: world.chats.terminals.records.values.toList(),
              );
              await until(
                () => after.chats.list.transcriptsRead(chat.chatId),
                what: 'its transcript read',
              );

              final opened = await QueueShown.on(after, chat);

              expect(
                [...opened.now, ...after.chats.agents.heldOf(chat.chatId)],
                isEmpty,
              );
            },
          );

          test(
            'when you press ↑ in the composer, the mail goes back, and Claude ends with it in its queue, the server restarted in between, '
            'then its sender is told that it didn\'t go in.',
            () async {
              await pulls.pullOf(chat.chatId);
              await claude.allBack();
              await world.close();
              final after = await ThreadWorld.start(
                builder,
                directory: world.directory,
                hcTerminals: world.chats.terminals.records.values.toList(),
              );
              await until(
                () => after.chats.list.transcriptsRead(chat.chatId),
                what: 'its transcript read',
              );

              after.chats.terminals.exit(chat.agent.id);
              await until(
                () => after.chats.agents.notSentOwedTo(mate.chatId).isNotEmpty,
                what: 'the line its sender is owed',
              );

              expect(
                after.chats.agents.notSentOwedTo(mate.chatId).single.line,
                allOf(contains('didn\'t go in, '), contains('"$mail"')),
              );
            },
          );

          test(
            'when you press ↑ in the composer, and Claude ends before the mail is back, '
            'then its sender is told that it didn\'t go in.',
            () async {
              claude.onceOut = () async => world.chats.terminals
                ..refuseSend = 'finished'
                ..exit(chat.agent.id);

              await pulls.pullOf(chat.chatId);
              await until(
                () => world.chats.agents.notSentOwedTo(mate.chatId).isNotEmpty,
                what: 'the line its sender is owed',
              );

              expect(
                world.chats.agents.notSentOwedTo(mate.chatId).single.line,
                allOf(contains('didn\'t go in, '), contains('"$mail"')),
              );
            },
          );
        },
      );

      group(
        'Given a working Claude chat whose queue holds your "Do they list the fixes?" with chart.png from thread t1, and your "Fix the typo." from its composer,',
        () {
          late QueueShown device;
          late List<String>? images;
          late List<String> typed;

          setUpAll(() async {
            await claudeAtWork(
              images: ChatImages(
                directory: '${(await scratchFolder()).path}/images',
              ),
            );
            await inThread(
              'Release notes',
              fixes,
              images: [ChatImage(name: 'chart.png', bytes: png)],
            );
            await fromComposer(typo);
            device = await QueueShown.on(world, chat);
            images = device.now.first.images;
            typed = world.typedInto(chat);
          });

          group('when you press ↑ in the composer,', () {
            setUpAll(() async {
              await pulls.pullOf(chat.chatId);
              await claude.allBack();
              await until(
                () => device.now.every((item) => item.was != null),
                what: 'the reply queued again',
              );
            });

            test('then the reply goes in again as it was typed first.', () {
              expect(world.typedInto(chat).skip(2), [typed.first]);
            });

            test('then it shows queued with chart.png still.', () {
              expect(
                [
                  for (final item in device.now)
                    (item.text, item.images?.first),
                ],
                [(fixes, images!.single)],
              );
            });
          });
        },
      );

      group(
        'Given a working Claude chat whose queue held your "Fix the typo." from its composer and your "Do they list the fixes?" from thread t1, you pressing ↑ in the composer, and Claude asking for a permission before the reply was back,',
        () {
          late ChatThread thread;
          late String id;
          late List<PulledMessage> answer;

          setUp(() async {
            await claudeAtWork();
            await fromComposer(typo);
            thread = await inThread('Release notes', fixes);
            id = (await QueueShown.on(world, chat)).idOf(fixes);
            claude.onceOut = () async {
              world.chats.terminals.refuseSend = 'blocked';
              await statusShown(
                world.chats.agents,
                world.chats.terminals,
                chat.agent.id,
                'blocked',
              );
            };
            answer = await pulls.pullOf(chat.chatId);
            await claude.allBack();
          });

          test(
            'when you look at the chat, '
            'then "Fix the typo." is back, and the reply waits in its thread, naming the id it stood under.',
            () {
              final waiting = world.chats.agents.heldOf(chat.chatId);

              expect(words(answer), [typo]);
              expect(
                [
                  for (final item in waiting)
                    (item.text, item.threadId, item.held, item.was),
                ],
                [(fixes, thread.id, true, id)],
              );
            },
          );

          test(
            'when you answer it and Claude ends its turn, '
            'then the reply goes in once.',
            () async {
              world.chats.terminals.refuseSend = null;
              await statusShown(
                world.chats.agents,
                world.chats.terminals,
                chat.agent.id,
                'working',
              );
              await claude.rests();
              await until(() => claude.taken.isNotEmpty, what: 'the reply in');
              await untilHeld(builder, chat.chatId, []);

              expect(claude.taken, [fixesTyped]);
            },
          );
        },
      );

      group(
        'Given a working Claude chat whose queue holds your "Fix the typo." from its composer and your "Do they list the fixes?" from thread t1,',
        () {
          late ChatThread thread;
          late QueueShown device;

          setUp(() async {
            await claudeAtWork();
            await fromComposer(typo);
            thread = await inThread('Release notes', fixes);
            device = await QueueShown.on(world, chat);
          });

          test(
            'when you press ↑ in the composer, and Claude ends before the reply is back, '
            'then the reply stands Not sent in its thread, in place of what was queued.',
            () async {
              final id = device.idOf(fixes);
              claude.onceOut = () async => world.chats.terminals
                ..refuseSend = 'finished'
                ..exit(chat.agent.id);

              await pulls.pullOf(chat.chatId);
              await until(
                () => device.now.any((item) => item.notSent != null),
                what: 'the reply Not sent',
              );

              expect(
                [
                  for (final item in device.now)
                    if (item.text == fixes)
                      (item.threadId, item.held, item.was),
                ],
                [(thread.id, true, id)],
              );
            },
          );

          group(
            'when you press ↑ in the composer, the server stops with Up\'s answer still to come, and Claude ends its turn before it starts again,',
            () {
              late List<String> taken;
              late List<(String, HeldState)> held;
              late List<ChatItem> waiting;

              setUp(() async {
                final out = Completer<void>();
                final answered = Completer<void>();
                addTearDown(answered.complete);
                claude.onceOut = () {
                  out.complete();
                  return answered.future;
                };
                pulls.pullOf(chat.chatId).ignore();
                await untilDone(out.future, 'Up');
                await until(
                  () => world.told.any(
                    (told) => switch (told.event) {
                      TailDequeued(:final pulled, :final message) =>
                        pulled && message.text == fixesTyped,
                      _ => false,
                    },
                  ),
                  what: 'the reply out of the queue',
                );
                await world.close();
                await claude.endsTurn();
                final after = await ThreadWorld.start(
                  builder,
                  directory: world.directory,
                  hcTerminals: world.chats.terminals.records.values.toList(),
                  settleAfter: const Duration(milliseconds: 100),
                );
                final again = QueueingClaude.goingOn(after, chat, atRest: true);
                await again.tellsRest();
                await until(() => again.taken.isNotEmpty, what: 'the reply in');
                await untilHeld(builder, chat.chatId, []);
                taken = [...again.taken];
                held = await heldOnDisk(builder, chat.chatId);
                waiting = (await QueueShown.on(after, chat)).now;
              });

              test('then the reply goes in once (S1005).', () {
                expect(taken, [fixesTyped]);
              });

              test('then the server keeps it no more (S1005).', () {
                expect(held, isEmpty);
              });

              test('then a device shows nothing waiting (S1005).', () {
                expect(waiting, isEmpty);
              });
            },
          );

          test(
            'when you press ↑ in the composer, and the server restarts with Up\'s answer still to come, '
            'then the reply goes in once, as Claude rests.',
            () async {
              final out = Completer<void>();
              final answered = Completer<void>();
              addTearDown(answered.complete);
              claude.onceOut = () {
                out.complete();
                return answered.future;
              };
              pulls.pullOf(chat.chatId).ignore();
              await untilDone(out.future, 'Up');
              await until(
                () => world.told.any(
                  (told) => switch (told.event) {
                    TailDequeued(:final pulled, :final message) =>
                      pulled && message.text == fixesTyped,
                    _ => false,
                  },
                ),
                what: 'the reply out of the queue',
              );
              await world.close();
              final after = await ThreadWorld.start(
                builder,
                directory: world.directory,
                hcTerminals: world.chats.terminals.records.values.toList(),
                settleAfter: const Duration(milliseconds: 100),
              );
              final again = QueueingClaude.goingOn(after, chat);

              await again.rests();
              await until(() => again.taken.isNotEmpty, what: 'the reply in');
              await untilHeld(builder, chat.chatId, []);

              expect(again.taken, [fixesTyped]);
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
