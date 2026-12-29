import 'package:ruddr_server/src/agents/agent_machine.dart' as m;
import 'package:ruddr_server/src/generated/protocol.dart' show ChatListRow;
import 'package:ruddr_server/src/roles/roles.dart' show Roles;
import 'package:test/test.dart';

import '../hc/support/waits.dart' show untilDone;
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart' show teamRoles;
import '../transcripts/support/held_reads.dart' show HeldReads;
import 'support/compaction_world.dart'
    show
        claudeBackgroundCall,
        claudeCommandCall,
        claudeCommandEnded,
        claudeInterrupt,
        claudePrompt,
        claudeReply,
        claudeTaskStarted,
        claudeTurnEnd,
        claudeWakeCall,
        claudeWakeSet;
import 'support/pause_chats.dart' show noEarlierChats;
import 'support/pull_world.dart';

/// An agent with nothing under way has nothing to resume (S783; startup.md,
/// The agents after a restart; shell.md, A handbrake, not a button): Pause
/// all or a restart of this PC ends its process, and neither Resume all nor
/// that restart starts it again. It reads as it did before, at rest, with no
/// line of it in its chat, and starts as work comes for it or as you resume
/// it. So does one whose turn ended by itself as its pause ended its process
/// (S852). One you paused by itself stays paused. The machine's own cases are
/// agent_machine_at_rest_test's, a unit's unit_at_rest_member_test's, and a
/// pause that compacts first is pause_compacts_first_test's.
void main() {
  final startedAt = DateTime.utc(2026, 12, 24, 18, 40);
  final pulledAt = DateTime.utc(2026, 12, 24, 18, 42);
  final restartedAt = DateTime.utc(2026, 12, 24, 18, 50);
  final backAt = DateTime.utc(2026, 12, 24, 18, 55);

  /// The lines of a turn on [prompt] that ends with nothing running.
  List<String> restsAfter(String prompt) => [
    claudePrompt('u1', prompt, startedAt),
    claudeReply('r1', 'Done.', startedAt, tokens: 40000),
    claudeTurnEnd('e1', startedAt),
  ];

  /// The lines of a turn on [prompt] that ends with [command] left running.
  List<String> leaves(String prompt, String command) => [
    claudePrompt('u1', prompt, startedAt),
    claudeBackgroundCall('b1', command, startedAt),
    claudeTaskStarted('b1', startedAt),
    claudeTurnEnd('e1', startedAt),
  ];

  withServerpod(
    'Agents at rest as all resume',
    (builder, _) {
      late Roles roles;
      late PullWorld world;

      setUpAll(() async => roles = await teamRoles());

      setUp(() async {
        await noEarlierChats(builder);
        world = await PullWorld.start(builder, at: startedAt, roles: roles);
      });

      /// How [agent] reads at rest with no process: its row, what `ruddr
      /// agent ls` calls it, and how many lines of pauses its chat has
      /// (mechanics only).
      Future<(bool?, bool?, String, int)> readsAs(PulledAgent agent) async {
        final ChatListRow(:asleep, :inPauseAll) = await world.rowOf(
          agent,
          (row) => row.asleep ?? false,
        );
        final lines = await world.pauseLinesOf(agent);
        return (asleep, inPauseAll, world.listedAs(agent), lines.length);
      }

      group(
        'Given a coordinator and its members "parser" and "docs", each with `sleep 600` left running, and its members "lexer" and "header" at rest,',
        () {
          late PulledAgent lead;
          late PulledAgent parser;
          late PulledAgent lexer;
          late PulledAgent docs;
          late PulledAgent header;

          setUp(() async {
            lead = await world.atRest(
              's783-lead',
              lines: leaves('Build the team.', 'sleep 600'),
              leftRunning: 1,
            );
            parser = await world.memberAtRest(
              lead,
              's783-parser',
              name: 'parser',
              task: 'Fix the parser',
              lines: leaves('Fix the parser', 'sleep 600'),
              leftRunning: 1,
            );
            lexer = await world.memberAtRest(
              lead,
              's783-lexer',
              name: 'lexer',
              task: 'Fix the lexer',
              lines: restsAfter('Fix the lexer'),
            );
            docs = await world.memberAtRest(
              lead,
              's783-docs',
              name: 'docs',
              task: 'Fix the docs',
              lines: leaves('Fix the docs', 'sleep 600'),
              leftRunning: 1,
            );
            header = await world.memberAtRest(
              lead,
              's783-header',
              name: 'header',
              task: 'Fix the header',
              lines: restsAfter('Fix the header'),
            );
          });

          /// Pause all, pulled at 18:42, once all five are paused.
          Future<void> allPaused() async {
            await world.pullAt(pulledAt);
            for (final agent in [lead, parser, lexer, docs, header]) {
              await world.untilPaused(agent);
            }
          }

          /// Waits until the three at work are back at rest, and the two
          /// others took all they were told, and returns whom hc was asked
          /// to run since its first [calls] calls: the coordinator first,
          /// its members together, in either order.
          Future<List<int>> ranOnceBack(int calls) async {
            for (final agent in [lead, parser, docs]) {
              await world.backUp(agent);
              await world.untilBack(agent);
            }
            await world.runsInTime(lexer);
            await world.runsInTime(header);
            return world.ranSince(calls);
          }

          group('when you pull Pause all and then Resume all,', () {
            late List<int> answered;
            late List<int> returning;
            late List<int> ran;
            late List<(bool?, bool?, String, int)> reads;

            setUp(() async {
              await allPaused();
              final calls = world.calls;
              answered = await world.resumeAll();
              returning = (await world.sheetNow()).returning;
              ran = await ranOnceBack(calls);
              reads = [await readsAs(lexer), await readsAs(header)];
            });

            test(
              'then only the three at work start, the coordinator first.',
              () {
                expect(ran.first, lead.chatId);
                expect(
                  ran.skip(1),
                  unorderedEquals([parser.chatId, docs.chatId]),
                );
              },
            );

            test('then the two others read at rest with no pause line.', () {
              expect(reads, [
                (true, false, 'idle', 0),
                (true, false, 'idle', 0),
              ]);
            });

            test(
              'then Resume all answers that it brings back the three at work.',
              () {
                expect(
                  answered,
                  unorderedEquals([lead.chatId, parser.chatId, docs.chatId]),
                );
              },
            );

            test(
              'then the sheet is told that the three at work come back.',
              () {
                expect(
                  returning,
                  unorderedEquals([lead.chatId, parser.chatId, docs.chatId]),
                );
              },
            );
          });

          group(
            'when you pull Pause all, the server restarts, and you pull Resume all,',
            () {
              late List<int> ran;
              late List<(bool?, bool?, String, int)> reads;

              setUp(() async {
                await allPaused();
                await world.restart();
                final calls = world.calls;
                await world.resumeAll();
                ran = await ranOnceBack(calls);
                reads = [await readsAs(lexer), await readsAs(header)];
              });

              test(
                'then only the three at work start, the coordinator first.',
                () {
                  expect(ran.first, lead.chatId);
                  expect(
                    ran.skip(1),
                    unorderedEquals([parser.chatId, docs.chatId]),
                  );
                },
              );

              test('then the two others read at rest with no pause line.', () {
                expect(reads, [
                  (true, false, 'idle', 0),
                  (true, false, 'idle', 0),
                ]);
              });
            },
          );

          group(
            'when you pull Pause all and then Resume all, and the server restarts before the coordinator is back,',
            () {
              late List<int> ran;
              late List<(bool?, bool?, String, int)> reads;

              setUp(() async {
                await allPaused();
                final calls = world.calls;
                await world.resumeAll();
                await world.untilJoining(lead);
                await world.restart();
                ran = await ranOnceBack(calls);
                reads = [await readsAs(lexer), await readsAs(header)];
              });

              test(
                'then only the three at work start, the coordinator first.',
                () {
                  expect(ran.first, lead.chatId);
                  expect(
                    ran.skip(1),
                    unorderedEquals([parser.chatId, docs.chatId]),
                  );
                },
              );

              test('then the two others read at rest with no pause line.', () {
                expect(reads, [
                  (true, false, 'idle', 0),
                  (true, false, 'idle', 0),
                ]);
              });
            },
          );

          group('when you pull Pause all and this PC restarts at 18:50,', () {
            late List<int> ran;
            late List<(bool?, bool?, String, int)> reads;

            setUp(() async {
              await allPaused();
              final calls = world.calls;
              await world.restartPc(at: restartedAt);
              ran = await ranOnceBack(calls);
              reads = [await readsAs(lexer), await readsAs(header)];
            });

            test(
              'then only the three at work start, the coordinator first.',
              () {
                expect(ran.first, lead.chatId);
                expect(
                  ran.skip(1),
                  unorderedEquals([parser.chatId, docs.chatId]),
                );
              },
            );

            test('then the two others read at rest with no pause line.', () {
              expect(reads, [
                (true, false, 'idle', 0),
                (true, false, 'idle', 0),
              ]);
            });
          });

          test(
            'when this PC restarts at 18:50 with no Pause all, '
            'then the three at work alone start, and the two others read at rest with no line of it.',
            () async {
              final calls = world.calls;
              await world.restartPc(at: restartedAt);
              for (final agent in [lead, parser, docs]) {
                await world.triedBack(agent);
              }
              final ran = await ranOnceBack(calls);
              final reads = [await readsAs(lexer), await readsAs(header)];

              expect(
                ran,
                unorderedEquals([lead.chatId, parser.chatId, docs.chatId]),
              );
              expect(reads, [
                (true, false, 'idle', 0),
                (true, false, 'idle', 0),
              ]);
            },
          );

          test(
            'when this PC restarts at 18:50 with no Pause all, and its server alone starts again, '
            'then the two others read at rest still, with no line of it.',
            () async {
              await world.restartPc(at: restartedAt);
              await readsAs(lexer);
              await readsAs(header);
              await world.restart();
              final reads = [await readsAs(lexer), await readsAs(header)];

              expect(reads, [
                (true, false, 'idle', 0),
                (true, false, 'idle', 0),
              ]);
            },
          );
        },
      );

      test(
        'Given two chats at rest that Pause all paused, '
        'when you write "And the lexer." to the first, '
        'then it alone starts and gets your message, and Pause all holds the second (S696).',
        () async {
          final first = await world.atRest(
            's783-yours',
            lines: restsAfter('Read the notes.'),
          );
          final second = await world.atRest(
            's783-held',
            lines: restsAfter('Check the parser.'),
          );
          await world.pullAt(pulledAt);
          await world.untilPaused(first);
          await world.untilPaused(second);

          await world.write(first, 'And the lexer.');
          final told = await world.toldBack(first, count: 1);
          final runs = [
            await world.runsInTime(first),
            await world.runsInTime(second),
          ];
          final row = await world.rowOf(second, (row) => row.pausedAt != null);

          expect(
            [told, runs, row.inPauseAll],
            [
              ['And the lexer.'],
              [2, 1],
              true,
            ],
          );
        },
      );

      group(
        'Given a chat at rest and another in its turn, as Pause all was pulled at 18:42,',
        () {
          late PulledAgent resting;
          late PulledAgent other;

          setUp(() async {
            resting = await world.atRest(
              's783-written',
              lines: restsAfter('Read the notes.'),
            );
            other = await world.inTurn(
              's783-writes',
              lines: [claudePrompt('u1', 'Check the parser.', startedAt)],
            );
            await world.pullAt(pulledAt);
            await world.untilPaused(resting);
          });

          test(
            'when the other\'s agent writes "And the lexer." to it, '
            'then the message waits, and nothing starts it.',
            () async {
              await world.write(resting, 'And the lexer.', from: other);
              final runs = await world.runsInTime(resting);

              expect(
                [runs, world.waitingIn(resting)],
                [
                  1,
                  [contains('And the lexer.')],
                ],
              );
            },
          );

          test(
            'when the other\'s agent writes "And the lexer." to it, and you pull Resume all, '
            'then it starts once, and the message goes in.',
            () async {
              await world.write(resting, 'And the lexer.', from: other);
              await world.resumeAll();
              final told = await world.toldBack(resting, count: 1);
              final runs = await world.runsInTime(resting);

              expect(
                [runs, told],
                [
                  2,
                  [contains('And the lexer.')],
                ],
              );
            },
          );

          test(
            'when the other\'s agent writes "And the lexer." to it, the server restarts, and you pull Resume all, '
            'then it starts once, and the message goes in.',
            () async {
              await world.write(resting, 'And the lexer.', from: other);
              await world.restart();
              await world.resumeAll();
              final told = await world.toldBack(resting, count: 1);
              final runs = await world.runsInTime(resting);

              expect(
                [runs, told],
                [
                  2,
                  [contains('And the lexer.')],
                ],
              );
            },
          );
        },
      );

      group(
        'Given a chat at rest that Resume all let go of, with no process,',
        () {
          late PulledAgent resting;

          setUp(() async {
            resting = await world.atRest(
              's783-asleep',
              lines: restsAfter('Read the notes.'),
            );
            await world.pullAt(pulledAt);
            await world.untilPaused(resting);
            await world.resumeAll();
            await world.rowOf(resting, (row) => row.asleep ?? false);
          });

          test(
            'when you write "Where were we?" to it, '
            'then it starts once, and your message alone goes in.',
            () async {
              await world.write(resting, 'Where were we?');
              final told = await world.toldBack(resting, count: 1);
              final runs = await world.runsInTime(resting);

              expect(
                [runs, told],
                [
                  2,
                  ['Where were we?'],
                ],
              );
            },
          );

          test(
            'when you write "Where were we?" to it and it starts, '
            'then no row on its way up reads as paused.',
            () async {
              final rows = await world.rowsAs(resting, () async {
                await world.write(resting, 'Where were we?');
                await world.toldBack(resting, count: 1);
              });

              expect(
                [
                  rows.any((row) => row.resuming ?? false),
                  rows.any(
                    (row) => row.pausedAt != null && !(row.asleep ?? false),
                  ),
                ],
                [true, false],
              );
            },
          );

          test(
            'when another chat\'s agent writes "And the lexer." to it, '
            'then it starts once, and the message goes in.',
            () async {
              final other = await world.atRest(
                's783-asks',
                lines: restsAfter('Check the parser.'),
              );
              await world.write(resting, 'And the lexer.', from: other);
              final told = await world.toldBack(resting, count: 1);
              final runs = await world.runsInTime(resting);

              expect(
                [runs, told],
                [
                  2,
                  [contains('And the lexer.')],
                ],
              );
            },
          );

          test(
            'when the server restarts, and you write "Where were we?" to it, '
            'then it starts once, and your message alone goes in.',
            () async {
              await world.restart();
              await world.write(resting, 'Where were we?');
              final told = await world.toldBack(resting, count: 1);
              final runs = await world.runsInTime(resting);

              expect(
                [runs, told],
                [
                  2,
                  ['Where were we?'],
                ],
              );
            },
          );

          test(
            'when you resume it, as opening its terminal does, '
            'then it starts, at rest no longer without a process.',
            () async {
              await world.resume(resting);
              await world.backUp(resting);
              await world.untilBack(resting);
              final row = await world.rowOf(
                resting,
                (row) => row.pausedAt == null,
              );

              expect(row.asleep, isFalse);
            },
          );

          test(
            'when you pause it, '
            'then it reads paused, with its line in its chat.',
            () async {
              await world.pause(resting);
              final row = await world.rowOf(
                resting,
                (row) => !(row.asleep ?? false),
              );
              final lines = await world.pauseLinesOf(resting, count: 1);

              expect(
                [row.pausedAt != null, world.listedAs(resting), lines.length],
                [true, 'paused', 1],
              );
            },
          );

          test(
            'when you pull Pause all again and then Resume all, '
            'then it isn\'t started, and reads at rest with no line of it.',
            () async {
              await world.pullAt(backAt);
              await world.resumeAll();
              final runs = await world.runsInTime(resting);
              final reads = await readsAs(resting);

              expect([runs, reads], [1, (true, false, 'idle', 0)]);
            },
          );
        },
      );

      group(
        'Given a chat at rest that Pause all was stopping as this PC restarted at 18:50, with automatic resume off and its transcript unread,',
        () {
          late PulledAgent resting;
          late HeldReads reads;

          setUp(() async {
            resting = await world.atRest(
              's783-unread',
              lines: restsAfter('Read the notes.'),
            );
            await world.resumesAfterRestart(false);
            await world.pullStopping(resting, pulledAt);
            reads = HeldReads(resting.path)..hold();
            addTearDown(reads.release);
            await world.restartPc(at: restartedAt, reads: reads);
            await world.untilLostUnread(resting);
          });

          test(
            'when you pull Resume all and the transcript is then read, '
            'then it stays at rest with no launch or pause line.',
            () async {
              await world.resumeAll();
              final runsUnread = await world.runsInTime(resting);
              reads.release();
              final reading = await readsAs(resting);
              final runs = await world.runsInTime(resting);

              expect(
                (runsUnread, runs, reading),
                (1, 1, (true, false, 'idle', 0)),
              );
            },
          );
        },
      );

      group(
        'Given a chat running `dart analyze` in its turn, which Pause all, pulled at 18:42, stops as that command ends,',
        () {
          late PulledAgent working;
          late HeldReads reads;
          final result = claudeCommandEnded('c1', 'No issues found!', pulledAt);
          final itsEnd = [
            claudeReply('r1', 'Nothing to fix.', pulledAt, tokens: 40000),
            claudeTurnEnd('e1', pulledAt),
          ];

          setUp(() async {
            working = await world.inTurn(
              's852-ends',
              lines: [
                claudePrompt('u1', 'Check the parser.', startedAt),
                claudeCommandCall('c1', 'dart analyze', startedAt),
              ],
              screen:
                  '❯ Check the parser.\n\n✢ Pondering… (3s · ↓ 45 tokens)\n',
            );
            reads = HeldReads(working.path);
            addTearDown(reads.release);
            await reads.run(world.restart);
            await world.pullAt(pulledAt);
          });

          test(
            'when its agent ends its turn as its process ends, and you pull Resume all, '
            'then it isn\'t started, and reads at rest with no line of it.',
            () async {
              world.writesAsItEnds(working, itsEnd);
              await world.writes(working, [result]);
              await world.untilPaused(working);
              final answered = await world.resumeAll();
              final reading = await readsAs(working);
              final runs = await world.runsInTime(working);

              expect(
                [answered, runs, reading],
                [isEmpty, 1, (true, false, 'idle', 0)],
              );
            },
          );

          test(
            'when its agent ends its turn as its process ends, and you pull Resume all before the server has read that, '
            'then it says once that is read that it brings back nobody, and starts none.',
            () async {
              world.writesAsItEnds(working, itsEnd, unread: reads);
              await world.writes(working, [result]);
              await world.untilLostUnread(working);
              final answering = world.resumeAll();
              final runsUnread = await world.runsInTime(working);
              reads.release();
              final answered = await untilDone(
                answering,
                'Resume all to answer',
              );
              final reading = await readsAs(working);
              final runs = await world.runsInTime(working);

              expect(
                [runsUnread, answered, runs, reading],
                [1, isEmpty, 1, (true, false, 'idle', 0)],
              );
            },
          );

          test(
            'when an interrupt\'s line ends its turn as its process ends, and you pull Resume all, '
            'then it comes back.',
            () async {
              world.writesAsItEnds(working, [claudeInterrupt('i1', pulledAt)]);
              await world.writes(working, [result]);
              await world.untilPaused(working);
              await world.resumeAll();
              await world.backUp(working);
              await world.untilBack(working);

              expect(world.standOf(working), isA<m.Running>());
            },
          );
        },
      );

      group(
        'Given a chat Pause all cut in its turn at 18:42, how that turn ended not read yet, and another it still waits for, in `flutter test`,',
        () {
          late PulledAgent cut;
          late PulledAgent testing;
          late HeldReads reads;

          setUp(() async {
            cut = await world.inTurn(
              's852-cut',
              lines: [
                claudePrompt('u1', 'Check the parser.', startedAt),
                claudeCommandCall('c1', 'dart analyze', startedAt),
              ],
              screen:
                  '❯ Check the parser.\n\n✢ Pondering… (3s · ↓ 45 tokens)\n',
            );
            testing = await world.inTurn(
              's852-testing',
              lines: [
                claudePrompt('u1', 'Test the parser.', startedAt),
                claudeCommandCall('c1', 'flutter test', startedAt),
              ],
              screen: '❯ Test the parser.\n\n✢ Pondering… (3s · ↓ 45 tokens)\n',
            );
            reads = HeldReads(cut.path);
            addTearDown(reads.release);
            await reads.run(world.restart);
            await world.pullAt(pulledAt);
            world.writesAsItEnds(cut, [
              claudeReply('r1', 'Nothing to fix.', pulledAt, tokens: 40000),
              claudeTurnEnd('e1', pulledAt),
            ], unread: reads);
            await world.writes(cut, [
              claudeCommandEnded('c1', 'No issues found!', pulledAt),
            ]);
            await world.untilLostUnread(cut);
          });

          test(
            'when you pull Resume all, '
            'then the one in `flutter test` runs on before the other\'s turn is read.',
            () async {
              final answering = world.resumeAll();
              await world.untilBack(testing);
              final stands = [world.standOf(cut), world.standOf(testing)];
              final runs = await world.runsInTime(testing);
              reads.release();
              await untilDone(answering, 'Resume all to answer');

              expect(
                [stands, runs],
                [
                  [isA<m.Paused>(), isA<m.Running>()],
                  1,
                ],
              );
            },
          );
        },
      );

      group(
        'Given a chat at rest whose agent set itself a wake for 19:30, that Pause all paused at 18:42,',
        () {
          late PulledAgent waking;

          setUp(() async {
            waking = await world.atRest(
              's783-wakes',
              lines: [
                claudePrompt('u1', 'Watch the tides.', startedAt),
                claudeWakeCall('w1', '/loop watch the tides', startedAt),
                claudeWakeSet(
                  'w1',
                  DateTime.utc(2026, 12, 24, 19, 30),
                  startedAt,
                ),
                claudeTurnEnd('e1', startedAt),
              ],
              wakes: 1,
            );
            await world.pullAt(pulledAt);
            await world.untilPaused(waking);
          });

          test(
            'when you pull Resume all, '
            'then it comes back.',
            () async {
              await world.resumeAll();
              await world.backUp(waking);
              await world.untilBack(waking);

              expect(world.standOf(waking), isA<m.Running>());
            },
          );
        },
      );

      group(
        'Given a chat at rest that you paused at 18:42, and Pause all pulled since,',
        () {
          late PulledAgent yours;

          setUp(() async {
            yours = await world.atRest(
              's783-yours',
              lines: restsAfter('Read the notes.'),
            );
            // Another that Pause all takes, so that it stands.
            await world.atRest(
              's783-beside',
              lines: restsAfter('Check the parser.'),
            );
            world.moveTo(pulledAt);
            await world.pause(yours);
            await world.untilPaused(yours);
            await world.pullAt(restartedAt);
          });

          test(
            'when you pull Resume all, '
            'then it stays paused since 18:42, with its line.',
            () async {
              await world.resumeAll();
              final runs = await world.runsInTime(yours);
              final lines = await world.pauseLinesOf(yours);

              expect(
                [
                  runs,
                  world.pausedAtOf(yours),
                  world.listedAs(yours),
                  lines.length,
                ],
                [1, pulledAt, 'paused', 1],
              );
            },
          );

          test(
            'when this PC restarts, '
            'then it stays paused since 18:42, with its line.',
            () async {
              await world.restartPc(at: backAt);
              final runs = await world.runsInTime(yours);
              final lines = await world.pauseLinesOf(yours);

              expect(
                [
                  runs,
                  world.pausedAtOf(yours),
                  world.listedAs(yours),
                  lines.length,
                ],
                [1, pulledAt, 'paused', 1],
              );
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
