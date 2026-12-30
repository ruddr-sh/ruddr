import 'dart:typed_data';

import 'package:ruddr_server/src/agents/agent_machine.dart' as m;
import 'package:ruddr_server/src/chats/chat_images.dart';
import 'package:ruddr_server/src/generated/protocol.dart'
    show ChatImage, HeldMessage;
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../support/picture_ids.dart';
import '../transcripts/support/fixtures.dart' show scratchFolder;
import 'support/compaction_world.dart'
    show
        claudeAgentCall,
        claudeBackgroundCall,
        claudeCommandCall,
        claudeCommandEnded,
        claudeEnqueue,
        claudePrompt,
        claudeRemove,
        claudeReply,
        claudeTakenMidTurn,
        claudeTaskStarted,
        claudeTurnEnd;
import 'support/held_sessions.dart';
import 'support/pull_world.dart';

/// Where a Claude stands as Pause all is pulled, by how it comes back (S699;
/// handbrake/p1 A; SPEC §21): one at work stops at the end of its step, a
/// command it runs or a message it writes, and a minute after the pull at
/// the latest, whatever it's at; one that thinks, or rests, stops at once.
/// Each then goes on from there, by Resume all, its own Resume or a message
/// of yours: one line tells it that it was paused, when, and which of its
/// commands ended with it, and one at rest is told nothing. The machine's
/// own cases are agent_machine_step_test's, and what each agent's screen
/// says agent_steps_test's; the other agents' are pause_steps_agents_test's,
/// and a server that restarts midway is pause_server_restart_test's.
void main() {
  final startedAt = DateTime.utc(2026, 12, 24, 18, 40);
  final pulledAt = DateTime.utc(2026, 12, 24, 18, 42);
  final minuteAt = DateTime.utc(2026, 12, 24, 18, 43);
  final backAt = DateTime.utc(2026, 12, 24, 20, 5);

  /// Claude's screen as it thinks: its working row stands.
  const thinking = '❯ Check the parser.\n\n✢ Pondering… (3s · ↓ 45 tokens)\n';

  /// Claude's screen as it writes: that row is gone.
  const writing = '❯ Check the parser.\n\n● The parser reads each line\n';

  /// Claude's screen as it writes the call its message ends in: that row is
  /// back, under the message's words.
  const writingItsCall =
      '❯ Check the parser.\n\n● The parser reads each line.\n\n'
      '✢ Pondering… (3s · ↓ 45 tokens)\n';

  withServerpod(
    'A pause at a step',
    (builder, _) {
      late PullWorld world;

      // The agents' own writes, which a test holds.
      late HeldSessions writes;

      /// The folder the server keeps your pictures in, each named by when it
      /// was sent.
      late String pictures;

      setUp(() async {
        pictures = (await scratchFolder()).path;
        writes = HeldSessions(builder);
        addTearDown(writes.release);
        world = await PullWorld.start(
          builder,
          at: startedAt,
          images: ChatImages(directory: pictures, now: () => startedAt),
          agentSessions: writes.call,
        );
      });

      /// A message of yours with receipt.png, and the picture, by the id the
      /// server keeps it by, sent at 18:40.
      const receipt = 'Describe this receipt.';
      const receiptBytes = [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 2];
      final receiptImage = ChatImage(
        name: 'receipt.png',
        bytes: ByteData.sublistView(Uint8List.fromList(receiptBytes)),
      );
      final receiptId = pictureId(
        '20261224T184000.000Z',
        'receipt.png',
        receiptBytes,
      );

      /// The lines of a turn on your "Check the parser.", at 18:40, that
      /// goes on with [steps] (mechanics only).
      List<String> turnOf([List<String> steps = const []]) => [
        claudePrompt('u1', 'Check the parser.', startedAt),
        ...steps,
      ];

      group('Given a Claude chat running `dart analyze` in its turn,', () {
        late PulledAgent agent;

        setUp(() async {
          agent = await world.inTurn(
            's699-ends',
            lines: turnOf([claudeCommandCall('c1', 'dart analyze', startedAt)]),
            screen: thinking,
          );
        });

        test(
          'when Pause all is pulled, the command running still, '
          'then it isn\'t stopped.',
          () async {
            await world.pullAt(pulledAt);
            final isStopped = await world.stopped(agent);

            expect(isStopped, false);
          },
        );

        test(
          'when Pause all is pulled and that command\'s result comes 5 seconds later, '
          'then it\'s paused there, 55 seconds before its minute.',
          () async {
            await world.pullAt(pulledAt);
            world.moveTo(pulledAt.add(const Duration(seconds: 5)));
            await world.writes(agent, [
              claudeCommandEnded(
                'c1',
                'No issues found!',
                pulledAt.add(const Duration(seconds: 5)),
              ),
            ]);
            await world.untilPaused(agent);

            expect(
              world.pausedAtOf(agent),
              pulledAt.add(const Duration(seconds: 5)),
            );
          },
        );
      });

      group(
        'Given a Claude chat Pause all paused at 18:42 as its `dart analyze` ended, in its turn,',
        () {
          const line =
              'You were paused at 18:42, ending your turn: continue where '
              'you stopped.';
          late PulledAgent agent;

          setUp(() async {
            agent = await world.inTurn(
              's699-command',
              lines: turnOf([
                claudeCommandCall('c1', 'dart analyze', startedAt),
              ]),
              screen: thinking,
            );
            await world.pullAt(pulledAt);
            await world.writes(agent, [
              claudeCommandEnded('c1', 'No issues found!', pulledAt),
            ]);
            await world.untilPaused(agent);
            world.moveTo(backAt);
          });

          test(
            'when Resume all brings it back and it rests, '
            'then one line tells it that it was paused at 18:42 in its turn, no command with it.',
            () async {
              await world.resumeAll();
              final told = await world.toldBack(agent, count: 1);

              expect(told, [line]);
            },
          );

          test(
            'when you resume it and it rests, '
            'then one line tells it that it was paused at 18:42 in its turn, no command with it.',
            () async {
              await world.resume(agent);
              final told = await world.toldBack(agent, count: 1);

              expect(told, [line]);
            },
          );

          test(
            'when you write "Where were we?" to it and it rests, '
            'then your message goes in right after that line.',
            () async {
              await world.write(agent, 'Where were we?');
              final told = await world.toldBack(agent, count: 2);

              expect(told, [line, 'Where were we?']);
            },
          );
        },
      );

      group(
        'Given a Claude chat running `sleep 600` in its turn as Pause all was pulled at 18:42,',
        () {
          const line =
              'You were paused at 18:43, ending your turn and the command you '
              'had running, `sleep 600`: look at what it had done before you '
              'run it again, then continue where you stopped.';
          late PulledAgent agent;

          setUp(() async {
            agent = await world.inTurn(
              's699-long',
              lines: turnOf([claudeCommandCall('c1', 'sleep 600', startedAt)]),
              screen: thinking,
            );
            await world.pullAt(pulledAt);
          });

          test(
            'when 59 seconds pass, '
            'then it isn\'t stopped.',
            () async {
              world.moveTo(pulledAt.add(const Duration(seconds: 59)));
              final isStopped = await world.stopped(agent);

              expect(isStopped, false);
            },
          );

          test(
            'when its minute is over and Resume all brings it back, at rest, '
            'then one line tells it that it was paused at 18:43, and `sleep 600` with it.',
            () async {
              world.moveTo(minuteAt);
              await world.untilPaused(agent);
              world.moveTo(backAt);
              await world.resumeAll();
              final told = await world.toldBack(agent, count: 1);

              expect(told, [line]);
            },
          );

          test(
            'when its minute is over and you resume it, at rest, '
            'then one line tells it that it was paused at 18:43, and `sleep 600` with it.',
            () async {
              world.moveTo(minuteAt);
              await world.untilPaused(agent);
              world.moveTo(backAt);
              await world.resume(agent);
              final told = await world.toldBack(agent, count: 1);

              expect(told, [line]);
            },
          );

          test(
            'when its minute is over and you write "Where were we?" to it, at rest, '
            'then your message goes in right after that line.',
            () async {
              world.moveTo(minuteAt);
              await world.untilPaused(agent);
              world.moveTo(backAt);
              await world.write(agent, 'Where were we?');
              final told = await world.toldBack(agent, count: 2);

              expect(told, [line, 'Where were we?']);
            },
          );
        },
      );

      group(
        'Given a Claude chat writing a message in its turn as Pause all was pulled at 18:42,',
        () {
          const line =
              'You were paused at 18:42, ending your turn: continue where you '
              'stopped.';
          late PulledAgent agent;

          setUp(() async {
            agent = await world.inTurn(
              's699-writing',
              lines: turnOf(),
              screen: writing,
            );
            await world.pullAt(pulledAt);
          });

          /// Its message whole in its transcript, its turn going on, and it
          /// paused there (mechanics only).
          Future<void> landsAndPauses() async {
            await world.writes(agent, [
              claudeReply(
                'r1',
                'The parser reads each line.',
                pulledAt,
                tokens: 40000,
              ),
            ]);
            await world.untilPaused(agent);
            world.moveTo(backAt);
          }

          test(
            'when it writes still, '
            'then it isn\'t stopped.',
            () async {
              final isStopped = await world.stopped(agent);

              expect(isStopped, false);
            },
          );

          test(
            'when its message is whole and Resume all brings it back, at rest, '
            'then one line tells it that it was paused at 18:42 in its turn.',
            () async {
              await landsAndPauses();
              await world.resumeAll();
              final told = await world.toldBack(agent, count: 1);

              expect(told, [line]);
            },
          );

          test(
            'when its message is whole and you resume it, at rest, '
            'then one line tells it that it was paused at 18:42 in its turn.',
            () async {
              await landsAndPauses();
              await world.resume(agent);
              final told = await world.toldBack(agent, count: 1);

              expect(told, [line]);
            },
          );

          test(
            'when its message is whole and you write "Where were we?" to it, at rest, '
            'then your message goes in right after that line.',
            () async {
              await landsAndPauses();
              await world.write(agent, 'Where were we?');
              final told = await world.toldBack(agent, count: 2);

              expect(told, [line, 'Where were we?']);
            },
          );

          test(
            'when it writes the call that message ends in, its working row back, its transcript holding none of it yet, '
            'then it isn\'t stopped.',
            () async {
              final writing = await world.stopped(agent);
              await world.shows(agent, writingItsCall);
              final itsCall = await world.stopped(agent);

              expect([writing, itsCall], [false, false]);
            },
          );

          test(
            'when it writes the call that message ends in, its working row back, and both are in its transcript, that call\'s result too, '
            'then it\'s stopped there.',
            () async {
              await world.stopped(agent);
              await world.shows(agent, writingItsCall);
              await world.stopped(agent);
              await world.writes(agent, [
                claudeReply(
                  'r1',
                  'I\'ll run the tests.',
                  pulledAt,
                  tokens: 40000,
                ),
                claudeCommandCall('c1', 'dart test', pulledAt),
                claudeCommandEnded('c1', 'All tests passed!', pulledAt),
              ]);
              await world.untilPaused(agent);

              expect(world.pausedAtOf(agent), pulledAt);
            },
          );

          test(
            'when that message ends in a call of `dart test`, '
            'then it isn\'t stopped until that command\'s result is in.',
            () async {
              await world.writes(agent, [
                claudeReply(
                  'r1',
                  'I\'ll run the tests.',
                  pulledAt,
                  tokens: 40000,
                ),
                claudeCommandCall('c1', 'dart test', pulledAt),
              ]);
              final withCall = await world.stopped(agent);
              await world.writes(agent, [
                claudeCommandEnded('c1', 'All tests passed!', pulledAt),
              ]);
              await world.untilPaused(agent);
              final atResult = await world.stopped(agent);

              expect([withCall, atResult], [false, true]);
            },
          );
        },
      );

      group('Given a Claude chat thinking in its turn,', () {
        const line =
            'You were paused at 18:42, ending your turn: continue where you '
            'stopped.';
        late PulledAgent agent;

        setUp(() async {
          agent = await world.inTurn(
            's699-thinking',
            lines: turnOf(),
            screen: thinking,
          );
        });

        test(
          'when Pause all is pulled at 18:42 and brings it back by Resume all, at rest, '
          'then one line tells it that it was paused at 18:42 in its turn.',
          () async {
            await world.pullAt(pulledAt);
            await world.untilPaused(agent);
            world.moveTo(backAt);
            await world.resumeAll();
            final told = await world.toldBack(agent, count: 1);

            expect(told, [line]);
          },
        );

        test(
          'when Pause all is pulled at 18:42 and you resume it, at rest, '
          'then one line tells it that it was paused at 18:42 in its turn.',
          () async {
            await world.pullAt(pulledAt);
            await world.untilPaused(agent);
            world.moveTo(backAt);
            await world.resume(agent);
            final told = await world.toldBack(agent, count: 1);

            expect(told, [line]);
          },
        );

        test(
          'when Pause all is pulled at 18:42 and you write "Where were we?" to it, at rest, '
          'then your message goes in right after that line.',
          () async {
            await world.pullAt(pulledAt);
            await world.untilPaused(agent);
            world.moveTo(backAt);
            await world.write(agent, 'Where were we?');
            final told = await world.toldBack(agent, count: 2);

            expect(told, [line, 'Where were we?']);
          },
        );
      });

      group(
        'Given a Claude chat whose turn waits on its subagent\'s run "Check the lexer" as Pause all was pulled at 18:42,',
        () {
          const line =
              'You were paused at 18:43, ending your turn and the subagent you '
              'had at work, `Check the lexer`: look at what it had done '
              'before you start it again, then continue where you stopped.';
          late PulledAgent agent;

          setUp(() async {
            agent = await world.inTurn(
              's699-subagent',
              lines: turnOf([
                claudeAgentCall(
                  'a1',
                  'Check the lexer',
                  startedAt,
                  background: false,
                ),
              ]),
              screen: thinking,
            );
            await world.pullAt(pulledAt);
          });

          test(
            'when it runs still at 18:42, '
            'then its chat isn\'t stopped: that run is one step.',
            () async {
              final isStopped = await world.stopped(agent);

              expect(isStopped, false);
            },
          );

          test(
            'when its minute is over and Resume all brings it back, at rest, '
            'then one line tells it that it was paused at 18:43, and that run with it.',
            () async {
              world.moveTo(minuteAt);
              await world.untilPaused(agent);
              world.moveTo(backAt);
              await world.resumeAll();
              final told = await world.toldBack(agent, count: 1);

              expect(told, [line]);
            },
          );

          test(
            'when its minute is over and you resume it, at rest, '
            'then one line tells it that it was paused at 18:43, and that run with it.',
            () async {
              world.moveTo(minuteAt);
              await world.untilPaused(agent);
              world.moveTo(backAt);
              await world.resume(agent);
              final told = await world.toldBack(agent, count: 1);

              expect(told, [line]);
            },
          );

          test(
            'when its minute is over and you write "Where were we?" to it, at rest, '
            'then your message goes in right after that line.',
            () async {
              world.moveTo(minuteAt);
              await world.untilPaused(agent);
              world.moveTo(backAt);
              await world.write(agent, 'Where were we?');
              final told = await world.toldBack(agent, count: 2);

              expect(told, [line, 'Where were we?']);
            },
          );
        },
      );

      group(
        'Given a Claude chat at rest, its `/compact` typed by you running as Pause all was pulled at 18:42,',
        () {
          late PulledAgent agent;

          setUp(() async {
            agent = await world.atRest(
              's699-compacting',
              lines: turnOf([
                claudeReply(
                  'r1',
                  'It reads each line.',
                  startedAt,
                  tokens: 40000,
                ),
                claudeTurnEnd('e1', startedAt),
              ]),
            );
            await world.compactsNow(agent);
            await world.pullAt(pulledAt);
          });

          test(
            'when it compacts still at 18:42, '
            'then it isn\'t stopped.',
            () async {
              final isStopped = await world.stopped(agent);

              expect(isStopped, false);
            },
          );

          test(
            'when its minute cuts it and Resume all brings it back, at rest, '
            'then it\'s told nothing.',
            () async {
              world.moveTo(minuteAt);
              await world.untilPaused(agent);
              world.moveTo(backAt);
              await world.resumeAll();
              final told = await world.toldBack(agent, count: 0);

              expect(told, isEmpty);
            },
          );

          test(
            'when its minute cuts it and you resume it, at rest, '
            'then it\'s told nothing.',
            () async {
              world.moveTo(minuteAt);
              await world.untilPaused(agent);
              world.moveTo(backAt);
              await world.resume(agent);
              final told = await world.toldBack(agent, count: 0);

              expect(told, isEmpty);
            },
          );

          test(
            'when its minute cuts it and you write "Where were we?" to it, at rest, '
            'then your message alone goes in.',
            () async {
              world.moveTo(minuteAt);
              await world.untilPaused(agent);
              world.moveTo(backAt);
              await world.write(agent, 'Where were we?');
              final told = await world.toldBack(agent, count: 1);

              expect(told, ['Where were we?']);
            },
          );
        },
      );

      group(
        'Given a Claude chat at rest that you paused and resumed, its `/compact` typed by you running since as Pause all was pulled at 18:42,',
        () {
          late PulledAgent agent;

          setUp(() async {
            final before = await world.atRest(
              's852-compacting',
              lines: turnOf([
                claudeReply(
                  'r1',
                  'It reads each line.',
                  startedAt,
                  tokens: 40000,
                ),
                claudeTurnEnd('e1', startedAt),
              ]),
            );
            await world.pause(before);
            await world.untilPaused(before);
            await world.resume(before);
            agent = await world.backUp(before);
            await world.untilBack(agent);
            await world.namesItsSession(agent);
            await world.compactsNow(agent);
            await world.pullAt(pulledAt);
          });

          test(
            'when its minute cuts it and you pull Resume all, '
            'then it comes back.',
            () async {
              world.moveTo(minuteAt);
              await world.untilPaused(agent);
              world.moveTo(backAt);
              await world.resumeAll();
              final back = await world.backUp(agent, runs: 3);
              await world.untilBack(back);

              expect(world.standOf(back), isA<m.Running>());
            },
          );
        },
      );

      group('Given a Claude chat at rest that Pause all paused at 18:42,', () {
        late PulledAgent agent;

        setUp(() async {
          agent = await world.atRest(
            's699-rest',
            lines: turnOf([
              claudeReply(
                'r1',
                'It reads each line.',
                startedAt,
                tokens: 40000,
              ),
              claudeTurnEnd('e1', startedAt),
            ]),
          );
          await world.pullAt(pulledAt);
          await world.untilPaused(agent);
          world.moveTo(backAt);
        });

        test(
          'when you pull Resume all, '
          'then it isn\'t started again (S783).',
          () async {
            await world.resumeAll();
            final runs = await world.runsInTime(agent);

            expect(runs, 1);
          },
        );

        test(
          'when you resume it and it rests, '
          'then it\'s told nothing.',
          () async {
            await world.resume(agent);
            final told = await world.toldBack(agent, count: 0);

            expect(told, isEmpty);
          },
        );

        test(
          'when you write "Where were we?" to it and it rests, '
          'then your message alone goes in.',
          () async {
            await world.write(agent, 'Where were we?');
            final told = await world.toldBack(agent, count: 1);

            expect(told, ['Where were we?']);
          },
        );
      });

      group(
        'Given a Claude chat at rest with `sleep 300` left running that Pause all paused at 18:42,',
        () {
          const line =
              'You were paused at 18:42, ending the command you had running, '
              '`sleep 300`: look at what it had done before you run it again, '
              'and go on from there.';
          late PulledAgent agent;

          setUp(() async {
            agent = await world.atRest(
              's699-left',
              lines: turnOf([
                claudeBackgroundCall('b1', 'sleep 300', startedAt),
                claudeTaskStarted('b1', startedAt),
                claudeTurnEnd('e1', startedAt),
              ]),
              leftRunning: 1,
            );
            await world.pullAt(pulledAt);
            await world.untilPaused(agent);
            world.moveTo(backAt);
          });

          test(
            'when Resume all brings it back and it rests, '
            'then one line tells it that it was paused at 18:42, and `sleep 300` with it.',
            () async {
              await world.resumeAll();
              final told = await world.toldBack(agent, count: 1);

              expect(told, [line]);
            },
          );

          test(
            'when you resume it and it rests, '
            'then one line tells it that it was paused at 18:42, and `sleep 300` with it.',
            () async {
              await world.resume(agent);
              final told = await world.toldBack(agent, count: 1);

              expect(told, [line]);
            },
          );

          test(
            'when you write "Where were we?" to it and it rests, '
            'then your message goes in right after that line.',
            () async {
              await world.write(agent, 'Where were we?');
              final told = await world.toldBack(agent, count: 2);

              expect(told, [line, 'Where were we?']);
            },
          );
        },
      );

      group(
        'Given two Claude chats in their turns, one running `sleep 600` and one thinking,',
        () {
          late PulledAgent running;
          late PulledAgent thinks;

          setUp(() async {
            running = await world.inTurn(
              's699-two-running',
              lines: turnOf([claudeCommandCall('c1', 'sleep 600', startedAt)]),
              screen: thinking,
            );
            thinks = await world.inTurn(
              's699-two-thinking',
              lines: turnOf(),
              screen: thinking,
            );
          });

          test(
            'when Pause all is pulled, '
            'then the one thinking stops at once, the other running its command still.',
            () async {
              await world.pullAt(pulledAt);
              await world.untilPaused(thinks);
              final isStopped = await world.stopped(running);

              expect(isStopped, false);
            },
          );

          test(
            'when Pause all is pulled and its minute is over, '
            'then both are paused.',
            () async {
              await world.pullAt(pulledAt);
              world.moveTo(minuteAt);
              await world.untilPaused(thinks);
              await world.untilPaused(running);

              expect(
                [
                  for (final chat in [running, thinks]) world.standOf(chat),
                ],
                [
                  const m.Paused(m.PauseCause.pauseAll),
                  const m.Paused(m.PauseCause.pauseAll),
                ],
              );
            },
          );
        },
      );

      group(
        'Given a Claude chat running `sleep 600` in its turn, "And the lexer." from another chat\'s agent waiting in its queue,',
        () {
          late PulledAgent agent;
          late PulledAgent other;

          setUp(() async {
            other = await world.atRest(
              's699-queue-other',
              lines: turnOf([claudeTurnEnd('e1', startedAt)]),
            );
            agent = await world.inTurn(
              's699-queue',
              lines: turnOf([claudeCommandCall('c1', 'sleep 600', startedAt)]),
              screen: thinking,
            );
            await world.write(agent, 'And the lexer.', from: other);
            await world.typedInto(agent, count: 1);
          });

          test(
            'when Pause all\'s minute cuts it and Resume all brings it back, at rest, '
            'then the message goes in again after its line, never lost.',
            () async {
              await world.pullAt(pulledAt);
              world.moveTo(minuteAt);
              await world.untilPaused(agent);
              world.moveTo(backAt);
              await world.resumeAll();
              final told = await world.toldBack(agent, count: 2);

              expect(
                [told.first, told.last.contains('And the lexer.')],
                [
                  'You were paused at 18:43, ending your turn and the '
                      'command you had running, `sleep 600`: look at what it '
                      'had done before you run it again, then continue where '
                      'you stopped.',
                  true,
                ],
              );
            },
          );
        },
      );

      group(
        'Given a Claude chat that another chat\'s agent brought back from its pause with "And the lexer.", which waits in its queue as it runs `sleep 600`,',
        () {
          late PulledAgent agent;

          setUp(() async {
            final other = await world.atRest(
              's878-other',
              lines: turnOf([claudeTurnEnd('e1', startedAt)]),
            );
            final paused = await world.atRest(
              's878-held',
              lines: turnOf([claudeTurnEnd('e1', startedAt)]),
            );
            await world.pause(paused);
            await world.untilPaused(paused);
            await world.write(paused, 'And the lexer.', from: other);
            agent = await world.backUp(paused);
            await world.namesItsSession(agent);
            await world.typedInto(agent, count: 1);
            await world.shows(agent, thinking);
            await world.writes(agent, [
              claudePrompt('u2', 'Check the lines.', startedAt),
              claudeCommandCall('c2', 'sleep 600', startedAt),
              claudeEnqueue(
                '<hc from="${other.agentId}">And the lexer.</hc>',
                startedAt,
              ),
            ]);
            await world.untilOneQueues(agent);
          });

          test(
            'when Pause all\'s minute cuts it and Resume all brings it back, at rest, '
            'then the message goes in again once.',
            () async {
              await world.pullAt(pulledAt);
              await world.stopped(agent);
              world.moveTo(minuteAt);
              await world.untilPaused(agent);
              world.moveTo(backAt);
              await world.resumeAll();
              final told = await world.toldAllBack(agent, count: 2, runs: 3);

              expect(
                [for (final words in told) words.contains('And the lexer.')],
                [false, true],
              );
            },
          );
        },
      );

      group(
        'Given a Claude chat running `sleep 600` in its turn, your "And the lexer." waiting in its own queue, that Pause all\'s minute cut at 18:43,',
        () {
          late PulledAgent agent;

          setUp(() async {
            agent = await world.inTurn(
              's699-queued',
              lines: turnOf([claudeCommandCall('c1', 'sleep 600', startedAt)]),
              screen: thinking,
            );
            await world.write(agent, 'And the lexer.');
            await world.typedInto(agent, count: 1);
            await world.writes(agent, [
              claudeEnqueue('And the lexer.', startedAt),
            ]);
            await world.pullAt(pulledAt);
            await world.stopped(agent);
            world.moveTo(minuteAt);
            await world.untilPaused(agent);
          });

          test(
            'when you look at its chat, '
            'then your message shows as waiting for it.',
            () {
              final waiting = world.waitingIn(agent);

              expect(waiting, ['And the lexer.']);
            },
          );

          test(
            'when Resume all brings it back, at rest, '
            'then your message goes in once, right after its line.',
            () async {
              world.moveTo(backAt);
              await world.resumeAll();
              final told = await world.toldBack(agent, count: 2);

              expect(told, [
                'You were paused at 18:43, ending your turn and the '
                    'command you had running, `sleep 600`: look at what it '
                    'had done before you run it again, then continue where '
                    'you stopped.',
                'And the lexer.',
              ]);
            },
          );
        },
      );

      test(
        'Given a Claude chat running `sleep 600` in its turn, your "And the lexer." waiting in its own queue, '
        'when Pause all\'s minute cuts it at 18:43, Claude taking your message as the server writes it down for its resume, and Resume all brings it back, '
        'then it isn\'t told your message again (S1002).',
        () async {
          final agent = await world.inTurn(
            's1002-taken',
            lines: turnOf([claudeCommandCall('c1', 'sleep 600', startedAt)]),
            screen: thinking,
          );
          await world.write(agent, 'And the lexer.');
          await world.typedInto(agent, count: 1);
          await world.writes(agent, [
            claudeEnqueue('And the lexer.', startedAt),
          ]);
          await world.pullAt(pulledAt);
          await world.stopped(agent);
          writes.holdAnswer((answer) => answer is HeldMessage);
          world.moveTo(minuteAt);
          await untilDone(writes.held, 'your message written down');
          await world.writes(agent, [
            claudeRemove('And the lexer.', minuteAt),
            claudeTakenMidTurn('m1', 'And the lexer.', minuteAt),
          ]);
          await world.untilOneTaken(agent);
          writes.release();
          await world.untilPaused(agent);
          world.moveTo(backAt);
          await world.resumeAll();
          final told = await world.toldAllBack(agent, count: 1, runs: 2);

          expect(told, isNot(contains('And the lexer.')));
        },
      );

      group(
        'Given a Claude chat running `sleep 600` in its turn, your "And the lexer." and another agent\'s "Merge it." waiting in its own queue,',
        () {
          late PulledAgent other;
          late PulledAgent agent;
          late List<String> typed;

          setUp(() async {
            other = await world.atRest(
              's934-other',
              lines: turnOf([claudeTurnEnd('e1', startedAt)]),
            );
            agent = await world.inTurn(
              's934-queued',
              lines: turnOf([claudeCommandCall('c1', 'sleep 600', startedAt)]),
              screen: thinking,
            );
            await world.write(agent, 'And the lexer.');
            await world.write(agent, 'Merge it.', from: other);
            typed = await world.told(agent, count: 2);
            await world.writes(agent, [
              for (final (index, text) in typed.indexed)
                claudeEnqueue(
                  text,
                  startedAt.add(Duration(milliseconds: index)),
                ),
            ]);
            await world.untilQueued(agent, 'And the lexer.');
          });

          test(
            'when you press ↑ in its composer, Pause all pulled before "Merge it." is back, its minute cuts it, and Resume all brings it back, '
            'then "Merge it." goes in once, after its line (S934).',
            () async {
              await world.pressUp(
                agent,
                queue: typed,
                then: () => world.pullAt(pulledAt),
              );
              await world.stopped(agent);
              world.moveTo(minuteAt);
              await world.untilPaused(agent);
              world.moveTo(backAt);
              await world.resumeAll();
              final told = await world.toldBack(agent, count: 2);

              // From its chat, whose terminal the pause ended (S684).
              expect(told.skip(1), [
                '<hc from="chat:${other.chatId}">Merge it.</hc>',
              ]);
            },
          );
        },
      );

      group(
        'Given a Claude chat running `sleep 600` in its turn, your "Describe this receipt." with receipt.png waiting alone in its own queue, that Pause all\'s minute cut at 18:43,',
        () {
          late PulledAgent agent;

          setUp(() async {
            agent = await world.inTurn(
              's919-alone',
              lines: turnOf([claudeCommandCall('c1', 'sleep 600', startedAt)]),
              screen: thinking,
            );
            await world.write(agent, receipt, images: [receiptImage]);
            await world.writes(agent, [
              claudeEnqueue('[Image #1]$receipt', startedAt),
            ]);
            await world.untilQueued(agent, receipt);
            await world.pullAt(pulledAt);
            await world.stopped(agent);
            world.moveTo(minuteAt);
            await world.untilPaused(agent);
          });

          test(
            'when Resume all brings it back, at rest, '
            'then your message goes in once, with receipt.png, after its line (S919).',
            () async {
              world.moveTo(backAt);
              await world.resumeAll();
              final told = await world.toldBack(agent, count: 2);

              expect(told.skip(1), [
                '$receipt\n$pictures/${agent.chatId}/$receiptId',
              ]);
            },
          );
        },
      );

      group(
        'Given a Claude chat running `sleep 600` in its turn, your "And the lexer.", "Describe this receipt." with receipt.png and "And the parser." waiting in its own queue, that Pause all\'s minute cut at 18:43,',
        () {
          late PulledAgent agent;

          setUp(() async {
            agent = await world.inTurn(
              's919-between',
              lines: turnOf([claudeCommandCall('c1', 'sleep 600', startedAt)]),
              screen: thinking,
            );
            await world.write(agent, 'And the lexer.');
            await world.write(agent, receipt, images: [receiptImage]);
            await world.write(agent, 'And the parser.');
            await world.writes(agent, [
              for (final (index, recorded) in [
                'And the lexer.',
                '[Image #1]$receipt',
                'And the parser.',
              ].indexed)
                claudeEnqueue(
                  recorded,
                  startedAt.add(Duration(milliseconds: index)),
                ),
            ]);
            await world.untilQueued(agent, 'And the parser.');
            await world.pullAt(pulledAt);
            await world.stopped(agent);
            world.moveTo(minuteAt);
            await world.untilPaused(agent);
          });

          test(
            'when Resume all brings it back, at rest, '
            'then each goes in once, in that order, receipt.png with its words, after its line (S919).',
            () async {
              world.moveTo(backAt);
              await world.resumeAll();
              final told = await world.toldBack(agent, count: 4);

              expect(told.skip(1), [
                'And the lexer.',
                '$receipt\n$pictures/${agent.chatId}/$receiptId',
                'And the parser.',
              ]);
            },
          );
        },
      );

      group(
        'Given Claude running a command and a pictured loop waiting in its queue,',
        () {
          late PulledAgent agent;
          const loop = '/loop 5m Compare them';
          const png = [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 1];
          final first = pictureId('20261224T184000.000Z', 'first.png', png);

          setUp(() async {
            agent = await world.inTurn(
              's790-queued',
              lines: turnOf([claudeCommandCall('c1', 'sleep 600', startedAt)]),
              screen: thinking,
            );
            await world.write(
              agent,
              loop,
              images: [
                ChatImage(
                  name: 'first.png',
                  bytes: ByteData.sublistView(
                    Uint8List.fromList(png),
                  ),
                ),
              ],
            );
            await world.writes(agent, [
              claudeEnqueue(
                '$loop\n[image 1]: $pictures/${agent.chatId}/$first',
                startedAt,
              ),
            ]);
            await world.untilQueued(agent, loop);
          });

          test(
            'when Pause all cuts the turn, '
            'then Ruddr holds the same loop and its picture once.',
            () async {
              await world.pullAt(pulledAt);
              await world.stopped(agent);
              world.moveTo(minuteAt);
              await world.untilPaused(agent);

              expect(
                world
                    .heldIn(agent)
                    .map(
                      (item) =>
                          (item.goalLine?.typedAs, item.images?.join(' ')),
                    ),
                [(loop, first)],
              );
            },
          );
        },
      );

      test(
        'Given a Claude chat running `sleep 600` in its turn on your prompt, '
        'when you pause that chat alone at 18:42 and its minute is over, '
        'then it\'s paused, cut there.',
        () async {
          final agent = await world.inTurn(
            's699-one',
            lines: turnOf([claudeCommandCall('c1', 'sleep 600', startedAt)]),
            screen: thinking,
          );
          world.moveTo(pulledAt);
          await world.pause(agent);
          world.moveTo(minuteAt);
          await world.untilPaused(agent);

          expect(
            world.standOf(agent),
            const m.Paused(m.PauseCause.you),
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
