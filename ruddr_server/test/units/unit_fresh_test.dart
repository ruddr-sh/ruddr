import 'dart:async';
import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../reviews/support/review_repos.dart' show HeldGit;
import '../roles/support/held_role_read.dart';
import '../team/support/team_support.dart';
import '../transcripts/support/fixtures.dart' show fixtureLines;
import 'support/unit_world.dart';

/// Starting fresh between units (S125; agents.md, Starts fresh): a member
/// whose role says `between-units` starts fresh, by Start fresh's own
/// path, before a unit's first review reaches it, or a unit it starts, in
/// the compaction's place; its line in its chat, its coordinator owed none;
/// then the unit's line, in the fresh session. A later round comes into the
/// session as it stands, an agent with no turn yet isn't started fresh, one
/// asking within its turn is told its unit comes there, and one hc doesn't
/// start fresh is handed its unit all the same.
void main() {
  withServerpod(
    'Starting fresh between units',
    (sessionBuilder, _) {
      group(
        'Given settings that compact a reviewer before each unit, a reviewer role that starts its agents fresh between units, its server-reviewer resting after a turn, and S79 worked on by its server-implementer,',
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
            await _startsFreshIn(world, 'reviewer', 'between-units');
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
            _comesUpIdle(world);
          });

          group('when S79\'s done comes,', () {
            late Teammate fresh;

            setUpAll(() async {
              await world.units.done(
                implementer.token,
                'S79',
                await world.patchAdding(coordinator, 'from S79'),
                '',
              );
              fresh = await _freshOf(world, reviewer);
              await world.watchWith(fresh, 'unit S79 to review');
            });

            test(
              'then the reviewer\'s earlier session is typed nothing more, no /compact and no line.',
              () {
                expect(world.typedInto(reviewer).skip(1).toList(), <String>[]);
              },
            );

            test('then S79\'s line goes into the fresh session alone.', () {
              expect(world.typedInto(fresh), [
                '<ruddr-watch>\n'
                    'unit S79 to review, round 1, from server-implementer · '
                    'ruddr unit next\n'
                    '</ruddr-watch>',
              ]);
            });

            test('then the reviewer\'s chat shows the Start fresh line.', () {
              expect(
                [
                  for (final line in world.chats.agents.freshLinesOf(
                    reviewer.chatId,
                  ))
                    if (line.toChatId == null) line.kind,
                ],
                [ChatItemKind.startedFresh],
              );
            });

            test('then its coordinator is owed no line of it.', () {
              expect(
                world.chats.agents.freshOwedTo(coordinator.chatId),
                isEmpty,
              );
            });
          });
        },
      );

      group(
        'Given a reviewer role that starts its agents fresh between units, its server-reviewer resting after a turn that left a background task running, and S79\'s done come from its server-implementer while that task ran, its review waiting for the reviewer\'s fresh start (S239: chat 9\'s queue),',
        () {
          late UnitWorld world;
          late Teammate reviewer;

          setUpAll(() async {
            world = await UnitWorld.start(sessionBuilder, team: quietTeam);
            await _startsFreshIn(world, 'reviewer', 'between-units');
            final coordinator = await world.coordinator();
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
            await world.endTurn(reviewer);
            await world.taskStarts(
              reviewer,
              'review-test',
              command: 'dart test',
            );
            await until(
              () =>
                  world.chats.agents
                      .recordOf(reviewer.chatId)
                      ?.liveTerminal
                      ?.tasks
                      .isNotEmpty ??
                  false,
              what: 'the reviewer\'s record to hold its task',
            );
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              brief: briefOf('S79', 'The first'),
            );
            await world.watchWith(implementer, 'unit S79 is yours');
            _comesUpIdle(world);
            await world.units.done(
              implementer.token,
              'S79',
              await world.patchAdding(coordinator, 'from S79'),
              '',
            );
            await until(
              () => world.logLines.contains(
                'chat ${reviewer.chatId} didn\'t rest to start fresh: its '
                'unit waits for its next rest',
              ),
              what: 'S79\'s review to wait for the fresh start',
            );
          });

          group(
            'when the task ends while the server is down, and the server starts again,',
            () {
              late Teammate fresh;

              setUpAll(() async {
                await world.restartServer(
                  whileDown: () => world.taskEnds(reviewer, 'review-test'),
                );
                fresh = await _freshOf(world, reviewer);
                await world.watchWith(fresh, 'unit S79 to review');
              });

              test('then S79\'s line goes into the fresh session alone.', () {
                expect(world.typedInto(fresh), [
                  '<ruddr-watch>\n'
                      'unit S79 to review, round 1, from server-implementer · '
                      'ruddr unit next\n'
                      '</ruddr-watch>',
                ]);
              });

              test(
                'then the reviewer\'s earlier session is typed nothing more.',
                () {
                  expect(
                    world.typedInto(reviewer).skip(1).toList(),
                    <String>[],
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given a reviewer role that starts its agents fresh between units, a git that notes each call it runs, its server-reviewer resting after a turn that left a background task running, and S79\'s done come from its server-implementer while that task ran, its review waiting for the reviewer\'s fresh start (S368: chat 9\'s hold),',
        () {
          late UnitWorld world;
          late HeldGit git;
          late HeldRoleRead read;
          late Teammate reviewer;

          setUpAll(() async {
            git = await HeldGit.make();
            read = HeldRoleRead();
            addTearDown(read.release);
            world = await read.run(
              () => UnitWorld.start(
                sessionBuilder,
                team: quietTeam,
                reviewGit: git.git,
                reviewGitEnvironment: git.environment,
              ),
            );
            await _startsFreshIn(world, 'reviewer', 'between-units');
            final coordinator = await world.coordinator();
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
            await world.endTurn(reviewer);
            await world.taskStarts(
              reviewer,
              'review-test',
              command: 'dart test',
            );
            await until(
              () =>
                  world.chats.agents
                      .recordOf(reviewer.chatId)
                      ?.liveTerminal
                      ?.tasks
                      .isNotEmpty ??
                  false,
              what: 'the reviewer\'s record to hold its task',
            );
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              brief: briefOf('S79', 'The first'),
            );
            await world.watchWith(implementer, 'unit S79 is yours');
            _comesUpIdle(world);
            await world.units.done(
              implementer.token,
              'S79',
              await world.patchAdding(coordinator, 'from S79'),
              '',
            );
            await until(
              () => world.logLines.contains(
                'chat ${reviewer.chatId} didn\'t rest to start fresh: its '
                'unit waits for its next rest',
              ),
              what: 'S79\'s review to wait for the fresh start',
            );
          });

          group(
            'when hc reports the reviewer idle twice more while that task runs, each a look at S79\'s hand, and then the task ends,',
            () {
              late int madeWhileHeld;
              late int askedWhileHeld;
              late Teammate fresh;
              late int made;

              setUpAll(() async {
                // The second look's read of its role holds: the first look
                // is done by then, as the units look at one member at a
                // time. A move while a look runs gives it one look after
                // it, however many come, so the second idle comes once the
                // first look has read the role: it's a look of its own,
                // whatever look an earlier move still ran (L434).
                read.arm(
                  '${world.chats.agents.roles!.directory}/reviewer.md',
                  passing: 1,
                );
                world.chats.terminals.status(reviewer.agent.id, 'idle');
                await until(
                  () => read.passed == 1,
                  what: 'the first look to read the reviewer\'s role',
                );
                world.chats.terminals.status(reviewer.agent.id, 'idle');
                await until(
                  () => read.reached,
                  what: 'the second look to read the reviewer\'s role',
                );
                madeWhileHeld = _reviewTreesMade(await git.calls());
                askedWhileHeld = world.logLines
                    .where(
                      (line) =>
                          line ==
                          'chat ${reviewer.chatId} didn\'t rest to start '
                              'fresh: its unit waits for its next rest',
                    )
                    .length;
                read.release();
                await world.taskEnds(reviewer, 'review-test');
                fresh = await _freshOf(world, reviewer);
                await world.watchWith(fresh, 'unit S79 to review');
                made = _reviewTreesMade(await git.calls());
              });

              test(
                'then S79\'s review worktree wasn\'t made while the fresh start waited.',
                () {
                  expect(madeWhileHeld, 0);
                },
              );

              test(
                'then the reviewer\'s fresh start was asked once while it waited.',
                () {
                  expect(askedWhileHeld, 1);
                },
              );

              test('then S79\'s line goes into the fresh session alone.', () {
                expect(world.typedInto(fresh), [
                  '<ruddr-watch>\n'
                      'unit S79 to review, round 1, from server-implementer · '
                      'ruddr unit next\n'
                      '</ruddr-watch>',
                ]);
              });

              test('then S79\'s review worktree was made once.', () {
                expect(made, 1);
              });
            },
          );
        },
      );

      group(
        'Given a reviewer role on Codex that starts its agents fresh between units, its server-reviewer resting after a turn whose cell left `sleep 30; echo finished > done.txt` running (the Codex kit\'s cell_left_running.jsonl), its record holding that command, '
        'and S79 worked on by its server-implementer (S368: chat 9\'s hold),',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late Teammate implementer;
          late Teammate reviewer;

          setUpAll(() async {
            world = await UnitWorld.start(
              sessionBuilder,
              team: quietTeam,
              codex: {'reviewer'},
            );
            await _startsFreshIn(world, 'reviewer', 'between-units');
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
            final leftRunning = fixtureLines('codex/cell_left_running.jsonl');
            await world.recordedLines(reviewer, [
              for (final line in [16, 18, 24, 26]) leftRunning[line - 1],
            ]);
            await world.endTurn(reviewer);
            await until(
              () =>
                  world.chats.agents
                      .recordOf(reviewer.chatId)
                      ?.liveTerminal
                      ?.tasks
                      .isNotEmpty ??
                  false,
              what: 'the reviewer\'s record to hold its command',
            );
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              brief: briefOf('S79', 'The first'),
            );
            await world.watchWith(implementer, 'unit S79 is yours');
            _comesUpIdle(world);
          });

          group('when S79\'s done comes,', () {
            late Teammate fresh;

            setUpAll(() async {
              await world.units.done(
                implementer.token,
                'S79',
                await world.patchAdding(coordinator, 'from S79'),
                '',
              );
              fresh = await _freshOf(world, reviewer);
              await world.watchWith(fresh, 'unit S79 to review');
            });

            test('then S79\'s line goes into the fresh session alone.', () {
              expect(world.typedInto(fresh), [
                '<ruddr-watch>\n'
                    'unit S79 to review, round 1, from server-implementer · '
                    'ruddr unit next\n'
                    '</ruddr-watch>',
              ]);
            });

            test(
              'then the reviewer\'s earlier session is typed nothing more.',
              () {
                expect(
                  world.typedInto(reviewer).skip(1).toList(),
                  <String>[],
                );
              },
            );
          });
        },
      );

      group(
        'Given a reviewer role on Codex that starts its agents fresh between units, its server-reviewer after a turn whose cell left `sleep 30; echo finished > done.txt` running (the Codex kit\'s cell_left_running.jsonl), its record holding that command, '
        'and S79\'s done come from its server-implementer while the reviewer worked in a later turn, its review waiting for the reviewer\'s rest (S360\'s restart, S368),',
        () {
          late UnitWorld world;
          late Teammate reviewer;

          setUpAll(() async {
            world = await UnitWorld.start(
              sessionBuilder,
              team: quietTeam,
              codex: {'reviewer'},
            );
            await _startsFreshIn(world, 'reviewer', 'between-units');
            final coordinator = await world.coordinator();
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
            final leftRunning = fixtureLines('codex/cell_left_running.jsonl');
            await world.recordedLines(reviewer, [
              for (final line in [16, 18, 24, 26]) leftRunning[line - 1],
            ]);
            await world.endTurn(reviewer);
            await until(
              () =>
                  world.chats.agents
                      .recordOf(reviewer.chatId)
                      ?.liveTerminal
                      ?.tasks
                      .isNotEmpty ??
                  false,
              what: 'the reviewer\'s record to hold its command',
            );
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              brief: briefOf('S79', 'The first'),
            );
            await world.watchWith(implementer, 'unit S79 is yours');
            _comesUpIdle(world);
            await world.status(reviewer, 'working');
            await world.units.done(
              implementer.token,
              'S79',
              await world.patchAdding(coordinator, 'from S79'),
              '',
            );
          });

          group(
            'when that turn\'s end lands while the server is down, and the server starts again,',
            () {
              late Teammate fresh;

              setUpAll(() async {
                await world.restartServer(
                  whileDown: () async {
                    await world.turnEnds(reviewer);
                    world.chats.terminals.status(reviewer.agent.id, 'idle');
                  },
                );
                fresh = await _freshOf(world, reviewer);
                await world.watchWith(fresh, 'unit S79 to review');
              });

              test('then S79\'s line goes into the fresh session alone.', () {
                expect(world.typedInto(fresh), [
                  '<ruddr-watch>\n'
                      'unit S79 to review, round 1, from server-implementer · '
                      'ruddr unit next\n'
                      '</ruddr-watch>',
                ]);
              });

              test(
                'then the reviewer\'s earlier session is typed nothing more.',
                () {
                  expect(
                    world.typedInto(reviewer).skip(1).toList(),
                    <String>[],
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given an implementer role that starts its agents fresh between units, and its server-implementer resting after a turn,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late Teammate implementer;

          setUpAll(() async {
            world = await UnitWorld.start(sessionBuilder, team: quietTeam);
            await _startsFreshIn(world, 'implementer', 'between-units');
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
            _comesUpIdle(world);
          });

          group('when S79 is added for it,', () {
            late Teammate fresh;

            setUpAll(() async {
              await world.units.add(
                coordinator.token,
                member: 'server-implementer',
                brief: briefOf('S79', 'The first'),
              );
              fresh = await _freshOf(world, implementer);
              await world.watchWith(fresh, 'unit S79 is yours');
            });

            test(
              'then a new agent runs in the implementer\'s chat, on a new session.',
              () {
                expect(
                  [
                    fresh.agent.id != implementer.agent.id,
                    (runOf(world.chats.core, implementer.chatId)['argv']!
                            as List)
                        .contains('--resume'),
                  ],
                  [true, false],
                );
              },
            );

            test(
              'then the implementer\'s earlier session is typed nothing more.',
              () {
                expect(
                  world.typedInto(implementer).skip(1).toList(),
                  <String>[],
                );
              },
            );

            test('then S79\'s line goes into the fresh session alone.', () {
              expect(world.typedInto(fresh), [
                '<ruddr-watch>\n'
                    'unit S79 is yours: The first · ruddr unit next\n'
                    '</ruddr-watch>',
              ]);
            });
          });
        },
      );

      group(
        'Given an implementer role that starts its agents fresh between units, its server-implementer resting after a turn, and that role\'s file\'s read to start it fresh held,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late Teammate implementer;
          late HeldRoleRead read;

          setUpAll(() async {
            read = HeldRoleRead();
            addTearDown(read.release);
            world = await read.run(
              () => UnitWorld.start(sessionBuilder, team: quietTeam),
            );
            await _startsFreshIn(world, 'implementer', 'between-units');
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
            // S79's add reads it first, for its lane and reviewer.
            read.arm(
              '${world.chats.agents.roles!.directory}/implementer.md',
              passing: 1,
            );
          });

          group(
            'when S79 is added for it, and your message "Finish the new task." goes in and its agent works before that read ends,',
            () {
              late List<Object?> after;
              late TeamUnit unit;

              setUpAll(() async {
                await _addedAsItWorks(
                  world,
                  read,
                  coordinator,
                  implementer,
                  member: 'server-implementer',
                  brief: briefOf('S79', 'The first'),
                  message: 'Finish the new task.',
                );
                after = [
                  world.typedInto(implementer).skip(1).toList(),
                  world.chats.agents.agentOf(implementer.chatId)?.id,
                ];
                unit = await world.unitOf(coordinator, 'S79');
              });

              test(
                'then its agent goes on in the session it ran, typed your message alone.',
                () {
                  expect(after, [
                    ['Finish the new task.'],
                    implementer.agent.id,
                  ]);
                },
              );

              test('then S79 isn\'t handed to it yet.', () {
                expect(
                  [unit.status, unit.handedAt],
                  [UnitStatus.queued, null],
                );
              });
            },
          );
        },
      );

      group(
        'Given an implementer role that starts its agents fresh between units, its server-implementer resting after a turn, and S79 added for it as your message "Finish the new task." went in and its agent worked, while that role\'s file was read to start it fresh,',
        () {
          late UnitWorld world;
          late Teammate implementer;

          setUpAll(() async {
            final read = HeldRoleRead();
            addTearDown(read.release);
            world = await read.run(
              () => UnitWorld.start(sessionBuilder, team: quietTeam),
            );
            await _startsFreshIn(world, 'implementer', 'between-units');
            final coordinator = await world.coordinator();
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
            // S79's add reads it first, for its lane and reviewer.
            read.arm(
              '${world.chats.agents.roles!.directory}/implementer.md',
              passing: 1,
            );
            await _addedAsItWorks(
              world,
              read,
              coordinator,
              implementer,
              member: 'server-implementer',
              brief: briefOf('S79', 'The first'),
              message: 'Finish the new task.',
            );
            _comesUpIdle(world);
          });

          group('when its turn ends,', () {
            late Teammate fresh;

            setUpAll(() async {
              await world.status(implementer, 'idle');
              await world.endTurn(implementer);
              fresh = await _freshOf(world, implementer);
              await world.watchWith(fresh, 'unit S79 is yours');
            });

            test('then S79\'s line goes into a fresh session alone.', () {
              expect(world.typedInto(fresh), [
                '<ruddr-watch>\n'
                    'unit S79 is yours: The first · ruddr unit next\n'
                    '</ruddr-watch>',
              ]);
            });

            test(
              'then its earlier session was typed your message alone.',
              () {
                expect(world.typedInto(implementer).skip(1).toList(), [
                  'Finish the new task.',
                ]);
              },
            );
          });
        },
      );

      group(
        'Given S79\'s first review given back with findings by its server-reviewer, resting since, and the reviewer role since starting its agents fresh between units,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late Teammate implementer;
          late Teammate reviewer;

          setUpAll(() async {
            world = await UnitWorld.start(sessionBuilder, team: quietTeam);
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
            await world.inReview(
              coordinator,
              implementer,
              reviewer,
              'S79',
              round: 1,
            );
            await world.units.findings(reviewer.token, 'S79', 'fix: round 1.');
            await world.endTurn(reviewer);
            await world.watchWith(implementer, 'unit S79 findings, round 1');
            await _startsFreshIn(world, 'reviewer', 'between-units');
          });

          test(
            'when S79\'s second round is done, '
            'then its review comes into the reviewer\'s session as it stands, with no fresh start.',
            () async {
              await world.units.done(
                implementer.token,
                'S79',
                await world.patchAdding(coordinator, 'S79 round 2'),
                '',
              );
              await world.watchWith(reviewer, 'unit S79 to review, round 2');

              expect(
                [
                  world.chats.agents.agentOf(reviewer.chatId)?.id,
                  world.chats.agents.freshLinesOf(reviewer.chatId),
                ],
                [reviewer.agent.id, isEmpty],
              );
            },
          );
        },
      );

      group(
        'Given an implementer role that starts its agents fresh between units, its server-implementer in its first turn, its first message in, and S79 added for it,',
        () {
          late UnitWorld world;
          late Teammate implementer;

          setUpAll(() async {
            world = await UnitWorld.start(sessionBuilder, team: quietTeam);
            await _startsFreshIn(world, 'implementer', 'between-units');
            final coordinator = await world.coordinator();
            implementer = await startIn(
              world.chats,
              coordinator,
              'implementer',
              name: 'server-implementer',
            );
            await readyIn(world.chats, implementer);
            await world.member(
              coordinator,
              'reviewer',
              name: 'server-reviewer',
            );
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              brief: briefOf('S79', 'The first'),
            );
          });

          test(
            'when the implementer asks for its next within that turn, '
            'then S79 is handed to it in the session it has, with no fresh start.',
            () async {
              final answer = await world.units.next(implementer.token);

              expect(
                [
                  answer.split('\n').first,
                  world.chats.agents.agentOf(implementer.chatId)?.id,
                  world.chats.agents.freshLinesOf(implementer.chatId),
                ],
                [
                  startsWith('unit S79 · The first · working'),
                  implementer.agent.id,
                  isEmpty,
                ],
              );
            },
          );
        },
      );

      group(
        'Given a reviewer role that starts its agents fresh between units, its server-reviewer working in a turn after an earlier one, and S79\'s done come meanwhile,',
        () {
          late UnitWorld world;
          late Teammate reviewer;

          setUp(() async {
            world = await UnitWorld.start(sessionBuilder, team: quietTeam);
            await _startsFreshIn(world, 'reviewer', 'between-units');
            final coordinator = await world.coordinator();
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
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              brief: briefOf('S79', 'The first'),
            );
            await world.watchWith(implementer, 'unit S79 is yours');
            _comesUpIdle(world);
            await world.status(reviewer, 'working');
            await world.units.done(
              implementer.token,
              'S79',
              await world.patchAdding(coordinator, 'from S79'),
              '',
            );
          });

          test(
            'when the reviewer asks for its next within that turn, '
            'then it\'s told S79 comes as a line in a fresh session once it ends its turn.',
            () async {
              expect(
                await world.units.next(reviewer.token),
                'unit S79 is your next, in a fresh session, as your role '
                'says: end your turn, and it comes there as a line',
              );
            },
          );

          test(
            'when the reviewer asks for its next within that turn, and then ends it, '
            'then S79\'s line goes into a fresh session alone.',
            () async {
              await world.units.next(reviewer.token);
              await world.endTurn(reviewer);
              await world.status(reviewer, 'idle');
              final fresh = await _freshOf(world, reviewer);
              await world.watchWith(fresh, 'unit S79 to review');

              expect(world.typedInto(fresh), [
                '<ruddr-watch>\n'
                    'unit S79 to review, round 1, from server-implementer · '
                    'ruddr unit next\n'
                    '</ruddr-watch>',
              ]);
            },
          );

          test(
            'when its turn ends, '
            'then S79\'s line goes into a fresh session alone.',
            () async {
              await world.endTurn(reviewer);
              await world.status(reviewer, 'idle');
              final fresh = await _freshOf(world, reviewer);
              await world.watchWith(fresh, 'unit S79 to review');

              expect(world.typedInto(fresh), [
                '<ruddr-watch>\n'
                    'unit S79 to review, round 1, from server-implementer · '
                    'ruddr unit next\n'
                    '</ruddr-watch>',
              ]);
            },
          );
        },
      );

      group(
        'Given an implementer role that starts its agents fresh between units, its server-implementer resting after a turn, and an hc that refuses to run an agent from now on,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late Teammate implementer;

          setUpAll(() async {
            world = await UnitWorld.start(sessionBuilder, team: quietTeam);
            await _startsFreshIn(world, 'implementer', 'between-units');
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
            world.chats.terminals.refuseRun = 'spawn_failed';
          });

          test(
            'when S79 is added for it, '
            'then its fresh start fails, which is logged, and S79 is handed to it all the same, its line owed to it.',
            () async {
              await world.units.add(
                coordinator.token,
                member: 'server-implementer',
                brief: briefOf('S79', 'The first'),
              );
              await until(() => world.units.owes(implementer.chatId));
              final unit = await world.unitOf(coordinator, 'S79');

              expect(
                [
                  unit.status,
                  unit.handedAt != null,
                  world.logLines.any(
                    (line) => line.startsWith(
                      'chat ${implementer.chatId} didn\'t start fresh before '
                      'its unit:',
                    ),
                  ),
                  [
                    for (final owed in world.units.owedTo(implementer.chatId))
                      owed.line,
                  ],
                ],
                [
                  UnitStatus.working,
                  true,
                  true,
                  ['unit S79 is yours: The first · ruddr unit next'],
                ],
              );
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}

/// Writes [role]'s file in [world]'s roles, on the agent and with the body
/// UnitWorld wrote it, its `starts-fresh:` [startsFresh].
Future<void> _startsFreshIn(
  UnitWorld world,
  String role,
  String startsFresh,
) async {
  final file = File('${world.chats.agents.roles!.directory}/$role.md');
  final agent = RegExp(
    r'^agent: (\w+)$',
    multiLine: true,
  ).firstMatch(await file.readAsString())![1];
  await file.writeAsString(
    '---\nagent: $agent\nstarts-fresh: $startsFresh\n---\nYou are the $role.\n',
  );
}

/// Adds [brief]'s unit for [member], [teammate], its role's file's read
/// held by [read], and has your [message] go in and its agent work before
/// that read ends; then waits for that hand's end: its agent didn't rest
/// to start fresh, as logged, or a fresh one runs.
Future<void> _addedAsItWorks(
  UnitWorld world,
  HeldRoleRead read,
  Teammate coordinator,
  Teammate teammate, {
  required String member,
  required String brief,
  required String message,
}) async {
  await read.run(
    () => world.units.add(coordinator.token, member: member, brief: brief),
  );
  await until(() => read.reached);
  await world.chats.agents.sendToChat(teammate.chatId, message);
  await world.status(teammate, 'working');
  read.release();
  await until(
    () =>
        world.logLines.contains(
          'chat ${teammate.chatId} didn\'t rest to start fresh: its unit '
          'waits for its next rest',
        ) ||
        world.chats.agents.agents.values.any(
          (agent) =>
              agent.chatId == teammate.chatId && agent.id != teammate.agent.id,
        ),
  );
}

/// Has each agent hc runs from now on come up idle once the fleet shows
/// it, as one starting fresh does (mechanics only).
void _comesUpIdle(UnitWorld world) {
  world.chats.terminals.onRun = (terminal) => unawaited(() async {
    await until(() => world.chats.agents.agents.containsKey(terminal));
    world.chats.terminals.status(terminal, 'idle');
  }());
}

/// [teammate]'s chat once a fresh agent runs there: that agent, and the
/// token its launch gave it.
Future<Teammate> _freshOf(UnitWorld world, Teammate teammate) async {
  AgentView? fresh() => world.chats.agents.agents.values
      .where(
        (agent) =>
            agent.chatId == teammate.chatId &&
            agent.id != teammate.agent.id &&
            agent.live,
      )
      .firstOrNull;
  await until(() => fresh() != null);
  return (
    agent: fresh()!,
    chatId: teammate.chatId,
    token: tokenOf(world.chats.core, teammate.chatId),
  );
}

/// How many times [calls], a git's, each in order, made or reset a
/// review's worktree, as ReviewWorktrees.prepare does: its `worktree add`,
/// then a `reset --hard` in it each time again (mechanics only).
int _reviewTreesMade(List<String> calls) => [
  for (final call in calls)
    if (call.contains('/review-') &&
        (call.contains(' worktree add ') || call.contains(' reset -q --hard ')))
      call,
].length;
