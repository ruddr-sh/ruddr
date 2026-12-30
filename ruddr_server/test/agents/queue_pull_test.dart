import 'dart:io';
import 'dart:typed_data';

import 'package:ruddr_server/src/chats/chat_images.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/reads_aside.dart' show ReadsOver;
import 'package:test/test.dart';

import '../chats/support/compaction_world.dart'
    show claudeEnqueue, claudePasted, claudePopAll, claudeRemove, claudeReply;
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart' show agentError, failureOf;
import '../transcripts/support/counted_reads.dart';
import '../transcripts/support/fixtures.dart';
import '../support/picture_ids.dart';
import 'support/held_messages.dart';
import 'support/pull_world.dart';

/// Up takes the queue back (S57): a pull presses Up in Claude's empty box
/// and empties it in one keys call, and answers your messages Up pulled
/// back, as the transcript's `popAll` lines name them.
void main() {
  withServerpod('A pull of a chat\'s queue', (sessionBuilder, _) {
    final at = DateTime.utc(2026, 11, 10, 18);
    DateTime second(int n) => at.add(Duration(seconds: n));

    group(
      'Given a working Claude chat with your "Fix the typo." and your pasted list of colours queued, its box empty,',
      () {
        late PullWorld world;

        setUpAll(() async {
          world = await PullWorld.start(
            sessionBuilder,
            typedByRuddr: typedThroughHcIn,
          );
          await appendLines(world.path, [
            claudeEnqueue('Fix the typo.', second(1)),
            claudeEnqueue(claudePasted('Colours:\nred\ngreen'), second(2)),
          ]);
          world.showBox('Press up to edit queued messages');
        });

        group('when you pull its queue, and Up pulls both back,', () {
          late PulledMessages? answer;

          setUpAll(() async {
            world.onUp([
              claudePopAll('Fix the typo.', second(3)),
              claudePopAll(claudePasted('Colours:\nred\ngreen'), second(3)),
            ]);
            answer = await world.pulls.pull(world.agent.chatId);
          });

          test(
            'then it answers both as you sent them, oldest first, joined with a line break.',
            () {
              expect(answer?.text, 'Fix the typo.\nColours:\nred\ngreen');
            },
          );

          test(
            'then Up and the emptying go in one keys call: Ctrl+U and Backspace for their two lines in the box and six more.',
            () {
              expect(world.pressed, ['up${' ctrl+u backspace' * 8}']);
            },
          );

          test('then nothing is typed back.', () {
            expect(world.typed, isEmpty);
          });
        });
      },
    );

    group(
      'Given a working Claude chat with your "Fix the typo." queued, its box empty, and its tail held as it reads the reply it wrote since,',
      () {
        late PullWorld world;

        setUpAll(() async {
          world = await PullWorld.start(
            sessionBuilder,
            typedByRuddr: typedThroughHcIn,
            holdsReads: true,
          );
          await appendLines(world.path, [
            claudeEnqueue('Fix the typo.', second(1)),
          ]);
          await world.chats.readThrough(world.agent.chatId, world.path);
          world.showBox('Press up to edit queued messages');
          world.reads.hold();
          await appendLines(world.path, [
            claudeReply('r1', 'Still running.', second(2), tokens: 1000),
          ]);
          await world.reads.held;
        });

        group(
          'when you pull its queue, and the server stops before that is read,',
          () {
            late Object? answer;

            setUpAll(() async {
              final pulling = world.pulls
                  .pull(world.agent.chatId)
                  .then<Object?>(
                    (pulled) => pulled,
                    onError: (Object error) => error,
                  );
              // It waits for the tail by then.
              await pumpEventQueue();
              world.chats.transcripts.stopReading();
              answer = await pulling;
            });

            test(
              'then it is let go at once, as no more is read (S828).',
              () {
                expect(answer, isA<ReadsOver>());
              },
            );

            test('then nothing is pressed in its terminal.', () {
              expect(world.pressed, isEmpty);
            });
          },
        );
      },
    );

    group(
      'Given a working Claude chat with your "Fix the typo." queued, '
      'and its tail following its transcript to its end, its box empty,',
      () {
        late PullWorld world;
        late int reach;

        setUpAll(() async {
          world = await PullWorld.start(
            sessionBuilder,
            typedByRuddr: typedThroughHcIn,
          );
          await appendLines(world.path, [
            claudeEnqueue('Fix the typo.', second(1)),
          ]);
          await world.chats.readThrough(world.agent.chatId, world.path);
          reach = File(world.path).lengthSync();
          world.showBox('Press up to edit queued messages');
        });

        group('when you pull its queue, what it reads counted, '
            'and Up pulls it back,', () {
          late PulledMessages? answer;
          late List<({String path, int start, int end})> read;

          setUpAll(() async {
            world.onUp([claudePopAll('Fix the typo.', second(2))]);
            final counted = CountedReads(only: (path) => path == world.path);
            answer = await counted.run(
              () => world.pulls.pull(world.agent.chatId),
            );
            read = [...counted.ranges];
          });

          test('then it answers "Fix the typo.".', () {
            expect(answer?.text, 'Fix the typo.');
          });

          test(
            'then nothing it reads is of the transcript its tail had read (S520).',
            () {
              expect(read.where((range) => range.start < reach), isEmpty);
            },
          );
        });
      },
    );

    group(
      'Given a working Claude chat with your "Fix the typo." queued, followed by another agent\'s "Check the logs.",',
      () {
        late PullWorld world;

        setUpAll(() async {
          world = await PullWorld.start(
            sessionBuilder,
            typedByRuddr: typedThroughHcIn,
          );
          await appendLines(world.path, [
            claudeEnqueue('Fix the typo.', second(1)),
            claudeEnqueue(
              '<hc from="t9 helper">Check the logs.</hc>',
              second(2),
            ),
          ]);
          world.showBox('Press up to edit queued messages');
        });

        group('when you pull its queue, and Up pulls both back,', () {
          late PulledMessages? answer;

          setUpAll(() async {
            world.onUp([
              claudePopAll('Fix the typo.', second(3)),
              claudePopAll(
                '<hc from="t9 helper">Check the logs.</hc>',
                second(3),
              ),
            ]);
            answer = await world.pulls.pull(world.agent.chatId);
          });

          test('then it answers yours alone.', () {
            expect(answer?.text, 'Fix the typo.');
          });

          test(
            'then the other agent\'s message is typed back as it was, wrapper and all.',
            () {
              expect(world.typed, [
                '<hc from="t9 helper">Check the logs.</hc>',
              ]);
            },
          );
        });
      },
    );

    group(
      'Given a working Claude chat with your "Fix the typo." queued, followed by Claude\'s own "/rate-limit-options", Ruddr typing yours alone, its box empty,',
      () {
        late PullWorld world;

        setUpAll(() async {
          world = await PullWorld.start(
            sessionBuilder,
            typedByRuddr: typedByRuddrIn({'Fix the typo.'}),
          );
          await appendLines(world.path, [
            claudeEnqueue('Fix the typo.', second(1)),
            claudeEnqueue('/rate-limit-options', second(2)),
          ]);
          world.showBox('Press up to edit queued messages');
        });

        group('when you pull its queue, and Up pulls both back,', () {
          late PulledMessages? answer;

          setUpAll(() async {
            world.onUp([
              claudePopAll('Fix the typo.', second(3)),
              claudePopAll('/rate-limit-options', second(3)),
            ]);
            answer = await world.pulls.pull(world.agent.chatId);
          });

          test('then it answers yours alone.', () {
            expect(answer?.text, 'Fix the typo.');
          });

          test(
            'then nothing is typed back: Claude\'s own command goes with Up.',
            () {
              expect(world.typed, isEmpty);
            },
          );
        });
      },
    );

    group(
      'Given a working Claude chat with your "Fix the typo." queued, followed by Claude\'s notice that a background task ended, its box empty,',
      () {
        late PullWorld world;

        setUpAll(() async {
          world = await PullWorld.start(
            sessionBuilder,
            typedByRuddr: typedThroughHcIn,
          );
          await appendLines(world.path, [
            claudeEnqueue('Fix the typo.', second(1)),
            claudeEnqueue(
              '<task-notification>\n<task-id>b1</task-id>\n'
              '<status>completed</status>\n'
              '<summary>Background command "Sleep 2 seconds" completed '
              '(exit code 0)</summary>\n</task-notification>',
              second(2),
            ),
          ]);
          world.showBox('Press up to edit queued messages');
        });

        group('when you pull its queue, and Up pulls yours back,', () {
          late PulledMessages? answer;

          setUpAll(() async {
            world.onUp([claudePopAll('Fix the typo.', second(3))]);
            answer = await world.pulls.pull(world.agent.chatId);
          });

          test('then it answers yours.', () {
            expect(answer?.text, 'Fix the typo.');
          });

          test(
            'then nothing is typed back, as the notice stays in Claude\'s queue.',
            () {
              expect(world.typed, isEmpty);
            },
          );
        });
      },
    );

    group(
      'Given a working Claude chat with your "First." and "Second." queued, its box empty,',
      () {
        late PullWorld world;

        setUpAll(() async {
          world = await PullWorld.start(
            sessionBuilder,
            typedByRuddr: typedThroughHcIn,
          );
          await appendLines(world.path, [
            claudeEnqueue('First.', second(1)),
            claudeEnqueue('Second.', second(2)),
          ]);
          world.showBox('Press up to edit queued messages');
        });

        test(
          'when you pull its queue, and the agent takes "First." mid-turn before Up pulls "Second." back, '
          'then it answers "Second." alone.',
          () async {
            world.onUp([
              claudeRemove('First.', second(3)),
              claudePopAll('Second.', second(3)),
            ]);

            final answer = await world.pulls.pull(world.agent.chatId);

            expect(answer?.text, 'Second.');
          },
        );
      },
    );

    group(
      'Given a working Claude chat with your "Only." queued, its box empty, and its pulls waiting 100 ms for what Up pulled,',
      () {
        late PullWorld world;

        setUpAll(() async {
          world = await PullWorld.start(
            sessionBuilder,
            accountWait: const Duration(milliseconds: 100),
            typedByRuddr: typedThroughHcIn,
          );
          await appendLines(world.path, [claudeEnqueue('Only.', second(1))]);
          world.showBox('Press up to edit queued messages');
        });

        test(
          'when you pull its queue, and Up writes no line for it, '
          'then it counts "Only." as pulled once the wait is up, and answers it.',
          () async {
            world.onUp([]);

            final answer = await world.pulls.pull(world.agent.chatId);

            expect(answer?.text, 'Only.');
          },
        );
      },
    );

    group(
      'Given a Claude chat with your "Only." queued, whose agent ends as Up goes in,',
      () {
        late PullWorld world;

        setUpAll(() async {
          // Up would wait ten minutes for its line.
          world = await PullWorld.start(
            sessionBuilder,
            accountWait: const Duration(minutes: 10),
            typedByRuddr: typedThroughHcIn,
          );
          await appendLines(world.path, [claudeEnqueue('Only.', second(1))]);
          world.showBox('Press up to edit queued messages');
          world.chats.terminals.onKeys = (terminal, _) =>
              world.chats.terminals.exit(terminal);
        });

        test(
          'when you pull its queue, '
          'then "Only." is back in your box at once.',
          () async {
            final answer = await untilDone(
              world.pulls.pull(world.agent.chatId),
              'the pull',
            );

            expect(answer?.text, 'Only.');
          },
        );
      },
    );

    group(
      'Given a working Claude chat with your "Fix the typo." queued, its box empty, and Up pulling it back,',
      () {
        late PullWorld world;

        setUpAll(() async {
          world = await PullWorld.start(
            sessionBuilder,
            typedByRuddr: typedThroughHcIn,
          );
          await appendLines(world.path, [
            claudeEnqueue('Fix the typo.', second(1)),
          ]);
          world.showBox('Press up to edit queued messages');
          world.onUp([claudePopAll('Fix the typo.', second(2))]);
        });

        group('when two pulls of its queue go at once,', () {
          late List<PulledMessages?> answers;

          setUpAll(() async {
            answers = await Future.wait([
              world.pulls.pull(world.agent.chatId),
              world.pulls.pull(world.agent.chatId),
            ]);
          });

          test('then the first answers it, and the second nothing.', () {
            expect(
              [for (final answer in answers) answer?.text],
              ['Fix the typo.', null],
            );
          });

          test('then Up goes in once.', () {
            expect(world.pressed, ['up${' ctrl+u backspace' * 7}']);
          });
        });
      },
    );

    group(
      'Given a working Claude chat with another agent\'s "Check the logs." queued, and nothing of yours,',
      () {
        late PullWorld world;

        setUpAll(() async {
          world = await PullWorld.start(sessionBuilder);
          await appendLines(world.path, [
            claudeEnqueue(
              '<hc from="t9 helper">Check the logs.</hc>',
              second(1),
            ),
          ]);
          world.showBox('Press up to edit queued messages');
        });

        group('when you pull its queue,', () {
          late PulledMessages? answer;

          setUpAll(() async {
            answer = await world.pulls.pull(world.agent.chatId);
          });

          test('then it answers nothing.', () {
            expect(answer?.text, isNull);
          });

          test('then no key is pressed.', () {
            expect(world.pressed, isEmpty);
          });
        });
      },
    );

    group('Given a working Codex chat,', () {
      late PullWorld world;

      setUpAll(() async {
        world = await PullWorld.start(sessionBuilder, kind: AgentKind.codex);
      });

      test(
        'when you pull its queue, '
        'then it is refused: Codex\'s queue isn\'t verified.',
        () async {
          final refusal = await failureOf(
            () => world.pulls.pull(world.agent.chatId),
          );

          expect(
            refusal,
            agentError(
              AgentErrorKind.invalid,
              'Codex\'s queue isn\'t verified: Up takes nothing back yet',
            ),
          );
        },
      );
    });

    group(
      'Given a Claude chat with your "Fix the typo." queued, its agent blocked on a dialog,',
      () {
        late PullWorld world;

        setUpAll(() async {
          world = await PullWorld.start(
            sessionBuilder,
            typedByRuddr: typedThroughHcIn,
          );
          await appendLines(world.path, [
            claudeEnqueue('Fix the typo.', second(1)),
          ]);
          world.showBox('Press up to edit queued messages');
          world.chats.terminals.status(world.agent.id, 'blocked');
          await until(
            () =>
                world.chats.agents.agents[world.agent.id]?.status?.state ==
                AgentState.blocked,
          );
        });

        group('when you pull its queue,', () {
          late Object? refusal;

          setUpAll(() async {
            refusal = await failureOf(
              () => world.pulls.pull(world.agent.chatId),
            );
          });

          test(
            'then it is refused, as Up would move the dialog\'s choice.',
            () {
              expect(
                refusal,
                agentError(
                  AgentErrorKind.blocked,
                  'a dialog is open in ${world.agent.id}: Up would move its '
                  'choice',
                ),
              );
            },
          );

          test('then no key is pressed.', () {
            expect(world.pressed, isEmpty);
          });
        });
      },
    );

    group(
      'Given a working Claude chat with your "Fix the typo." queued, its box holding "draft" typed in its terminal,',
      () {
        late PullWorld world;

        setUpAll(() async {
          world = await PullWorld.start(
            sessionBuilder,
            typedByRuddr: typedThroughHcIn,
          );
          await appendLines(world.path, [
            claudeEnqueue('Fix the typo.', second(1)),
          ]);
          world.showBox('draft');
        });

        group('when you pull its queue,', () {
          late Object? refusal;

          setUpAll(() async {
            refusal = await failureOf(
              () => world.pulls.pull(world.agent.chatId),
            );
          });

          test('then it is refused: the box holds text.', () {
            expect(
              refusal,
              agentError(
                AgentErrorKind.failed,
                'Claude\'s box holds text typed in its terminal',
              ),
            );
          });

          test('then no key is pressed.', () {
            expect(world.pressed, isEmpty);
          });
        });
      },
    );

    group(
      'Given a working Claude chat with your "Fix the typo." queued, its box holding "Next." as hc just typed it, until Claude takes it at the second read of its screen,',
      () {
        late PullWorld world;

        setUpAll(() async {
          world = await PullWorld.start(
            sessionBuilder,
            typedByRuddr: typedThroughHcIn,
          );
          await appendLines(world.path, [
            claudeEnqueue('Fix the typo.', second(1)),
          ]);
          world.showBox('Next.');
          var reads = 0;
          world.chats.terminals.onRead = (terminal) {
            if (++reads == 2) world.showBox('Press up to edit queued messages');
          };
        });

        test(
          'when you pull its queue, and Up pulls it back, '
          'then it answers "Fix the typo." once the box is empty.',
          () async {
            world.onUp([claudePopAll('Fix the typo.', second(2))]);

            final answer = await world.pulls.pull(world.agent.chatId);

            expect(answer?.text, 'Fix the typo.');
          },
        );
      },
    );

    group(
      'Given a working Claude chat with your "Fix the typo." queued, followed by another agent\'s "Check the logs.", and hc refusing what is typed in, as for a dialog that just opened,',
      () {
        late PullWorld world;

        setUpAll(() async {
          world = await PullWorld.start(
            sessionBuilder,
            typedByRuddr: typedThroughHcIn,
          );
          await appendLines(world.path, [
            claudeEnqueue('Fix the typo.', second(1)),
            claudeEnqueue(
              '<hc from="t9 helper">Check the logs.</hc>',
              second(2),
            ),
          ]);
          world.showBox('Press up to edit queued messages');
          world.chats.terminals.refuseSend = 'blocked';
        });

        group('when you pull its queue, and Up pulls both back,', () {
          late PulledMessages? answer;
          late List<HeldMessage> waiting;
          late List<ChatItem> shown;

          setUpAll(() async {
            world.onUp([
              claudePopAll('Fix the typo.', second(3)),
              claudePopAll(
                '<hc from="t9 helper">Check the logs.</hc>',
                second(3),
              ),
            ]);
            answer = await world.pulls.pull(world.agent.chatId);
            waiting = await HeldMessage.db.find(
              sessionBuilder.build(),
              where: (t) => t.chatId.equals(world.agent.chatId),
            );
            shown = world.chats.agents.heldOf(world.agent.chatId);
          });

          test('then it answers yours.', () {
            expect(answer?.text, 'Fix the typo.');
          });

          test(
            'then the other agent\'s message waits for the agent, pulled back.',
            () {
              expect(
                [for (final held in waiting) (held.text, held.pulledBack)],
                [('<hc from="t9 helper">Check the logs.</hc>', true)],
              );
            },
          );

          test('then the chat shows nothing waiting.', () {
            expect(shown, isEmpty);
          });
        });
      },
    );

    group(
      'Given an older member message pulled back with yours and held after hc refused its restoration,',
      () {
        late PullWorld world;

        setUpAll(() async {
          world = await PullWorld.start(
            sessionBuilder,
            typedByRuddr: typedThroughHcIn,
          );
          await appendLines(world.path, [
            claudeEnqueue('Fix the typo.', second(1)),
            claudeEnqueue(
              '<hc from="t9 helper">Check the logs.</hc>',
              second(2),
            ),
          ]);
          world.showBox('Press up to edit queued messages');
          world.chats.terminals.refuseSend = 'blocked';
          world.onUp([
            claudePopAll('Fix the typo.', second(3)),
            claudePopAll(
              '<hc from="t9 helper">Check the logs.</hc>',
              second(3),
            ),
          ]);
          await world.pulls.pull(world.agent.chatId);
        });

        group('when hc takes input again and the agent is idle,', () {
          late List<String> typedAgain;

          setUpAll(() async {
            final before = world.typed.length;
            world.chats.terminals.refuseSend = null;
            world.chats.terminals.status(world.agent.id, 'idle');
            await untilHeld(sessionBuilder, world.agent.chatId, []);
            typedAgain = world.typed.skip(before).toList();
          });

          test('then the other agent\'s message is typed back as it was.', () {
            expect(typedAgain, [
              '<hc from="t9 helper">Check the logs.</hc>',
            ]);
          });
        });
      },
    );

    group(
      'Given a working Claude chat whose agent was typed "Look" with blue.png at 18:00, which Claude queued, its box empty,',
      () {
        late PullWorld world;

        setUpAll(() async {
          world = await PullWorld.start(
            sessionBuilder,
            images: ChatImages(
              directory: '${(await scratchFolder()).path}/images',
              now: () => at,
            ),
            now: () => at,
          );
          await world.chats.agents.sendToChat(
            world.agent.chatId,
            'Look',
            images: [
              ChatImage(
                name: 'blue.png',
                bytes: ByteData.sublistView(
                  Uint8List.fromList([0x89, 0x50, 0x4E, 0x47, 13, 10, 26, 10]),
                ),
              ),
            ],
          );
          await appendLines(world.path, [
            claudeEnqueue('[Image #1]Look', second(1)),
          ]);
          await until(
            () =>
                world.chats.transcripts.queueEmpty(world.agent.chatId) == false,
          );
          world.showBox('Press up to edit queued messages');
        });

        group('when you pull its queue, and Up pulls it back,', () {
          late PulledMessages? answer;

          setUpAll(() async {
            world.onUp([claudePopAll('[Image #1]Look', second(2))]);
            answer = await world.pulls.pull(world.agent.chatId);
          });

          test(
            'then it answers its words, without Claude\'s placeholder, and blue.png.',
            () {
              expect(
                [answer?.text, answer?.images],
                [
                  'Look',
                  [
                    pictureId(
                      '20261110T180000.000Z',
                      'blue.png',
                      [0x89, 0x50, 0x4E, 0x47, 13, 10, 26, 10],
                    ),
                  ],
                ],
              );
            },
          );
        });
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
