import 'dart:async';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/unit_world.dart';

/// The compaction before a unit (S79; design page 10, the policies are
/// settings): a reviewer compacted before each new unit's review, an
/// implementer before its next once its context is over the settings'
/// threshold, each `/compact` typed in before the unit's line, and the
/// line once the compaction ended. A member rests once its transcript marks
/// its turn's end (SPEC §22), whatever hc says; a unit moved meanwhile goes
/// to its new member; and `unit next` within a turn hands none it compacts
/// before.
void main() {
  withServerpod(
    'The compaction before a unit',
    (sessionBuilder, _) {
      group(
        'Given settings that compact a reviewer before each unit, S79 worked on by its server-implementer, and its server-reviewer resting after a turn,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late Teammate implementer;
          late Teammate reviewer;

          setUpAll(() async {
            world = await UnitWorld.start(
              sessionBuilder,
              team: quietTeam.replaceFirst(
                'reviewer: never',
                'reviewer: before each unit',
              ),
            );
            world.compactOnCommand();
            coordinator = await world.coordinator();
            implementer = await world.member(
              coordinator,
              'implementer',
              name: 'server-implementer',
            );
            reviewer = await world.member(
              coordinator,
              'reviewer',
              name: 'server-reviewer',
            );
            await world.endTurn(reviewer, tokens: 50000);
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              brief: briefOf('S79', 'The first'),
            );
            await world.watchWith(implementer, 'unit S79 is yours');
          });

          group('when S79\'s done comes,', () {
            setUpAll(() async {
              await world.units.done(
                implementer.token,
                'S79',
                await world.patchAdding(coordinator, 'from S79'),
                '',
              );
              await world.watchWith(reviewer, 'unit S79 to review');
            });

            test(
              'then the reviewer is typed /compact, then S79\'s line.',
              () {
                expect(world.typedInto(reviewer).skip(1).toList(), [
                  '/compact',
                  '<ruddr-watch>\n'
                      'unit S79 to review, round 1, from server-implementer · '
                      'ruddr unit next\n'
                      '</ruddr-watch>',
                ]);
              },
            );
          });
        },
      );

      group(
        'Given settings that compact an implementer over 100k before its next, and its server-implementer resting after a turn with 150k tokens of context,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late Teammate implementer;

          setUpAll(() async {
            world = await UnitWorld.start(
              sessionBuilder,
              team: quietTeam.replaceFirst(
                'implementer: never',
                'implementer: before its next, over 100k',
              ),
            );
            world.compactOnCommand();
            coordinator = await world.coordinator();
            implementer = await world.member(
              coordinator,
              'implementer',
              name: 'server-implementer',
            );
            await world.member(
              coordinator,
              'reviewer',
              name: 'server-reviewer',
            );
            await world.endTurn(implementer, tokens: 150000);
          });

          group('when S79 is added for it,', () {
            setUpAll(() async {
              await world.units.add(
                coordinator.token,
                member: 'server-implementer',
                brief: briefOf('S79', 'The first'),
              );
              await world.watchWith(implementer, 'unit S79 is yours');
            });

            test(
              'then the implementer is typed /compact, then S79\'s line.',
              () {
                expect(world.typedInto(implementer).skip(1).toList(), [
                  '/compact',
                  '<ruddr-watch>\n'
                      'unit S79 is yours: The first · ruddr unit next\n'
                      '</ruddr-watch>',
                ]);
              },
            );
          });
        },
      );

      group(
        'Given settings that compact an implementer over 100k before its next, and its server-implementer resting after a turn with 80k tokens of context,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late Teammate implementer;

          setUpAll(() async {
            world = await UnitWorld.start(
              sessionBuilder,
              team: quietTeam.replaceFirst(
                'implementer: never',
                'implementer: before its next, over 100k',
              ),
            );
            world.compactOnCommand();
            coordinator = await world.coordinator();
            implementer = await world.member(
              coordinator,
              'implementer',
              name: 'server-implementer',
            );
            await world.member(
              coordinator,
              'reviewer',
              name: 'server-reviewer',
            );
            await world.endTurn(implementer, tokens: 80000);
          });

          group('when S79 is added for it,', () {
            setUpAll(() async {
              await world.units.add(
                coordinator.token,
                member: 'server-implementer',
                brief: briefOf('S79', 'The first'),
              );
              await world.watchWith(implementer, 'unit S79 is yours');
            });

            test('then the implementer is typed S79\'s line alone.', () {
              expect(world.typedInto(implementer).skip(1).toList(), [
                '<ruddr-watch>\n'
                    'unit S79 is yours: The first · ruddr unit next\n'
                    '</ruddr-watch>',
              ]);
            });
          });
        },
      );

      group(
        'Given settings that compact an implementer over 100k before its next, its server-implementer at 150k tokens of context, working on a message typed into it after its last turn\'s end, and S79 added for it,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late Teammate implementer;

          setUpAll(() async {
            world = await UnitWorld.start(
              sessionBuilder,
              team: quietTeam.replaceFirst(
                'implementer: never',
                'implementer: before its next, over 100k',
              ),
            );
            world.compactOnCommand();
            coordinator = await world.coordinator();
            implementer = await world.member(
              coordinator,
              'implementer',
              name: 'server-implementer',
            );
            await world.member(
              coordinator,
              'reviewer',
              name: 'server-reviewer',
            );
            await world.endTurn(implementer, tokens: 150000);
            await world.status(implementer, 'working');
            await world.chats.agents.sendToChat(
              implementer.chatId,
              'Finish the current work.',
            );
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              brief: briefOf('S79', 'The first'),
            );
          });

          group('when hc says it is idle, and then its turn ends,', () {
            late DateTime turnEnd;
            late List<Compaction> records;

            setUpAll(() async {
              await world.status(implementer, 'idle');
              turnEnd = await world.endTurn(implementer, tokens: 150000);
              await world.watchWith(implementer, 'unit S79 is yours');
              records = await Compaction.db.find(
                sessionBuilder.build(),
                where: (t) => t.chatId.equals(implementer.chatId),
              );
            });

            test(
              'then its /compact waited for that turn\'s end, recorded no sooner.',
              () {
                expect(records, hasLength(1));
                expect(records.single.at.isBefore(turnEnd), isFalse);
              },
            );
          });
        },
      );

      group(
        'Given settings that compact an implementer over 100k before its next, S79 added for its server-implementer at 150k tokens of context, whose /compact went in with hc\'s answer held, and the light-implementer working,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late Teammate implementer;
          late Completer<void> answer;

          setUpAll(() async {
            world = await UnitWorld.start(
              sessionBuilder,
              team: quietTeam.replaceFirst(
                'implementer: never',
                'implementer: before its next, over 100k',
              ),
            );
            coordinator = await world.coordinator();
            implementer = await world.member(
              coordinator,
              'implementer',
              name: 'server-implementer',
            );
            await world.member(
              coordinator,
              'reviewer',
              name: 'server-reviewer',
            );
            final light = await world.member(
              coordinator,
              'implementer',
              name: 'light-implementer',
            );
            await world.status(light, 'working');
            await world.endTurn(implementer, tokens: 150000);
            final compacting = Completer<void>();
            answer = Completer<void>();
            addTearDown(() {
              if (!answer.isCompleted) answer.complete();
            });
            world.chats.terminals.answeringSend = (terminal, text) async {
              if (terminal == implementer.agent.id && text == '/compact') {
                compacting.complete();
                await answer.future;
              }
            };
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              brief: briefOf('S79', 'Moved'),
            );
            await untilDone(compacting.future, '/compact typed');
          });

          group(
            'when S79 moves to the light-implementer, S80 is added for the server-implementer, and its compaction ends at 50k tokens,',
            () {
              late TeamUnit moved;

              setUpAll(() async {
                await world.units.move(
                  coordinator.token,
                  'S79',
                  to: 'light-implementer',
                );
                await world.units.add(
                  coordinator.token,
                  member: 'server-implementer',
                  brief: briefOf('S80', 'Second'),
                );
                answer.complete();
                await until(
                  () =>
                      world.chats.list
                          .rowOf(implementer.chatId)
                          ?.compactingSince !=
                      null,
                );
                await world.endTurn(implementer, tokens: 50000);
                await world.status(implementer, 'working');
                await world.status(implementer, 'idle');
                await world.watchWith(implementer, 'unit S80 is yours');
                moved = await world.unitOf(coordinator, 'S79');
              });

              test(
                'then the server-implementer is typed S80\'s line alone.',
                () {
                  expect(world.watchesOf(implementer), [
                    ['unit S80 is yours: Second · ruddr unit next'],
                  ]);
                },
              );

              test(
                'then S79 waits in the light-implementer\'s queue, not handed.',
                () {
                  expect(
                    (moved.member, moved.status, moved.handedAt),
                    ('light-implementer', UnitStatus.queued, null),
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given settings that compact an implementer over 100k before its next, its server-implementer at 150k tokens of context working on a message, and S79 added for it,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late Teammate implementer;

          setUpAll(() async {
            world = await UnitWorld.start(
              sessionBuilder,
              team: quietTeam.replaceFirst(
                'implementer: never',
                'implementer: before its next, over 100k',
              ),
            );
            coordinator = await world.coordinator();
            implementer = await world.member(
              coordinator,
              'implementer',
              name: 'server-implementer',
            );
            await world.member(
              coordinator,
              'reviewer',
              name: 'server-reviewer',
            );
            await world.endTurn(implementer, tokens: 150000);
            await world.status(implementer, 'working');
            await world.chats.agents.sendToChat(
              implementer.chatId,
              'Finish the current work.',
            );
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              brief: briefOf('S79', 'The first'),
            );
          });

          // Every caller waits for the record's one end (compaction.md, One
          // path): the unit's line, for the compaction's proof.
          group(
            'when its turn ends, its /compact goes in, and its compaction line then comes,',
            () {
              late List<String> typedBeforeTheLine;
              late DateTime? handedBeforeTheLine;
              late List<String> typed;
              late List<(CompactionCause?, String?)> lines;

              setUpAll(() async {
                await world.status(implementer, 'idle');
                await world.endTurn(implementer, tokens: 150000);
                await until(
                  () => world.typedInto(implementer).contains('/compact'),
                );
                await until(
                  () =>
                      world.chats.list
                          .rowOf(implementer.chatId)
                          ?.compactingSince !=
                      null,
                );
                typedBeforeTheLine = world.typedInto(implementer);
                handedBeforeTheLine = (await world.unitOf(
                  coordinator,
                  'S79',
                )).handedAt;
                await world.compactionLine(
                  implementer,
                  before: 150000,
                  after: 30000,
                );
                await world.watchWith(implementer, 'unit S79 is yours');
                typed = world.typedInto(implementer);
                lines = [
                  for (final item in (await world.chats.streams.page(
                    implementer.chatId,
                  )).items)
                    if (item.kind == ChatItemKind.compaction)
                      (item.compactionCause, item.compactionUnit),
                ];
              });

              test(
                'then S79 isn\'t handed before its compaction\'s proof.',
                () {
                  expect(
                    [typedBeforeTheLine.last, handedBeforeTheLine],
                    ['/compact', null],
                  );
                },
              );

              test('then S79\'s line goes in once its compaction ended.', () {
                expect(typed.skip(typed.indexOf('/compact') + 1).toList(), [
                  '<ruddr-watch>\n'
                      'unit S79 is yours: The first · ruddr unit next\n'
                      '</ruddr-watch>',
                ]);
              });

              test('then its compaction line is the unit\'s, for S79.', () {
                expect(lines, [(CompactionCause.unit, 'S79')]);
              });
            },
          );
        },
      );

      group(
        'Given settings that compact an implementer over 100k before its next, its server-implementer on Codex at 150k tokens of context, its compaction switch on, running a long command, and S79 added for it,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late Teammate implementer;

          setUpAll(() async {
            world = await UnitWorld.start(
              sessionBuilder,
              team: quietTeam.replaceFirst(
                'implementer: never',
                'implementer: before its next, over 100k',
              ),
              codex: {'implementer'},
            );
            coordinator = await world.coordinator();
            implementer = await world.member(
              coordinator,
              'implementer',
              name: 'server-implementer',
            );
            await world.member(
              coordinator,
              'reviewer',
              name: 'server-reviewer',
            );
            // A Codex chat's switch is off unless set on (compaction-path/p3
            // A).
            await world.chats.agents.setAutoCompact(implementer.chatId, true);
            await until(
              () =>
                  world.chats.list.rowOf(implementer.chatId)?.autoCompact ==
                  true,
            );
            await world.endTurn(implementer, tokens: 150000);
            await world.status(implementer, 'working');
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              brief: briefOf('S79', 'The first'),
            );
          });

          // Its `/compact` waits for its turn's end, and the unit for the
          // compaction's proof, here its rest after its work (compaction.md,
          // One path).
          group(
            'when its command\'s turn ends, its /compact goes in, and it works on it and then rests,',
            () {
              late List<String> typedBeforeTheProof;
              late DateTime? handedBeforeTheProof;
              late List<String> typed;

              setUpAll(() async {
                await world.endTurn(implementer, tokens: 150000);
                await world.status(implementer, 'idle');
                await until(
                  () => world.typedInto(implementer).contains('/compact'),
                );
                await until(
                  () =>
                      world.chats.list
                          .rowOf(implementer.chatId)
                          ?.compactingSince !=
                      null,
                );
                typedBeforeTheProof = world.typedInto(implementer);
                handedBeforeTheProof = (await world.unitOf(
                  coordinator,
                  'S79',
                )).handedAt;
                await world.status(implementer, 'working');
                await world.status(implementer, 'idle');
                await world.watchWith(implementer, 'unit S79 is yours');
                typed = world.typedInto(implementer);
              });

              test(
                'then S79 isn\'t handed before its compaction\'s proof.',
                () {
                  expect(
                    [typedBeforeTheProof.last, handedBeforeTheProof],
                    ['/compact', null],
                  );
                },
              );

              test('then S79\'s line goes in once its compaction ended.', () {
                expect(typed.skip(typed.indexOf('/compact') + 1).toList(), [
                  '<ruddr-watch>\n'
                      'unit S79 is yours: The first · ruddr unit next\n'
                      '</ruddr-watch>',
                ]);
              });
            },
          );
        },
      );

      group(
        'Given settings that compact a reviewer before each unit, S79 done for its review, and its server-reviewer working,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late Teammate reviewer;

          setUpAll(() async {
            world = await UnitWorld.start(
              sessionBuilder,
              team: quietTeam.replaceFirst(
                'reviewer: never',
                'reviewer: before each unit',
              ),
            );
            world.compactOnCommand();
            coordinator = await world.coordinator();
            final implementer = await world.member(
              coordinator,
              'implementer',
              name: 'server-implementer',
            );
            reviewer = await world.member(
              coordinator,
              'reviewer',
              name: 'server-reviewer',
            );
            await world.status(reviewer, 'working');
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              brief: briefOf('S79', 'The first'),
            );
            await world.watchWith(implementer, 'unit S79 is yours');
            await world.units.done(
              implementer.token,
              'S79',
              await world.patchAdding(coordinator, 'from S79'),
              '',
            );
          });

          group('when the reviewer calls unit next in its turn,', () {
            late String printed;
            late TeamUnit unit;

            setUpAll(() async {
              printed = await world.units.next(reviewer.token);
              unit = await world.unitOf(coordinator, 'S79');
            });

            test(
              'then it prints that S79 comes as a line once it is compacted.',
              () {
                expect(
                  printed,
                  'unit S79 is your next, after your compaction: end your '
                  'turn, and it comes as a line once you\'re compacted',
                );
              },
            );

            test('then S79 isn\'t handed, and no /compact went in.', () {
              expect(unit.handedAt, isNull);
              expect(world.typedInto(reviewer), isNot(contains('/compact')));
            });
          });
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
