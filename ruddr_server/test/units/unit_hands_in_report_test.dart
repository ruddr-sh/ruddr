import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../integration/test_tools/serverpod_test_tools.dart';
import '../projects/support/folders.dart' show scratchFolder;
import '../team/support/team_support.dart';
import 'support/team_reviews.dart';
import 'support/unit_world.dart';

/// A unit whose result is a report (S794): `ruddr unit done --report` hands
/// that Markdown file in, kept with the unit as it stood, and it goes where a
/// patch goes, with the same rounds and findings. Its pass ends it: it reads
/// as reported wherever one whose patch landed reads as landed, nothing of it
/// enters the land queue, and what waits for its land starts.
void main() {
  withServerpod(
    'A unit that ends in a report',
    (sessionBuilder, _) {
      /// [coordinator]'s kept report of unit [name]'s round [round], by its
      /// path (mechanics only).
      String keptPath(
        UnitWorld world,
        Teammate coordinator,
        String name,
        int round,
      ) =>
          '${world.directory}/units/${coordinator.chatId}/reports/'
          '$name.r$round.md';

      group('Given S79 worked on by the server-implementer,', () {
        late UnitWorld world;
        late Teammate coordinator;
        late Teammate implementer;
        late Teammate reviewer;

        setUpAll(() async {
          (:world, :coordinator, :implementer, :reviewer) = await teamNamed(
            sessionBuilder,
            'Payments',
            settings: quietTeam,
          );
          await world.units.add(
            coordinator.token,
            member: 'server-implementer',
            brief: briefOf('S79', 'How long a start takes'),
            item: 'starts',
          );
          await world.watchWith(implementer, 'unit S79 is yours');
        });

        group('when it hands S79 in with a report and no patch,', () {
          late String report;
          late String printed;
          late List<String> line;
          late String next;
          late StateUnit shown;

          setUpAll(() async {
            report = await world.reportSaying('# Starts\n\n2.1 s.\n');
            printed = await world.units.done(
              implementer.token,
              'S79',
              null,
              'Measured ten times.',
              report: report,
            );
            await world.endTurn(implementer);
            line = await world.watchWith(reviewer, 'unit S79 to review');
            next = await world.units.next(reviewer.token);
            shown = (await world.watching(coordinator)).first.units!.single;
          });

          test(
            'then it prints that it goes to its reviewer, with its report\'s sha256.',
            () {
              expect(
                printed,
                'S79 · to server-reviewer, round 1 · its report\'s sha256 '
                '${shortShaOf(report)} · nothing for you: your queue is empty',
              );
            },
          );

          test('then its report is kept with the unit, by its round.', () {
            expect(
              world.fileOf(coordinator, 'reports/S79.r1.md'),
              '# Starts\n\n2.1 s.\n',
            );
          });

          test('then its reviewer is handed it, as any unit.', () {
            expect(line, [
              'unit S79 to review, round 1, from server-implementer · ruddr '
                  'unit next',
            ]);
          });

          test(
            'then its reviewer\'s next names the kept report, and no patch.',
            () {
              expect(
                next.split('\n'),
                contains(
                  startsWith(
                    'report ${keptPath(world, coordinator, 'S79', 1)} · '
                    'sha256 ${shortShaOf(report)}',
                  ),
                ),
              );
              expect(next, isNot(contains('patch')));
            },
          );

          test(
            'then its coordinator\'s state has it in review, its result a report.',
            () {
              expect(
                (shown.status, shown.reports),
                (UnitStatus.review, true),
              );
            },
          );
        });
      });

      group('Given S79 in review with a report,', () {
        late UnitWorld world;
        late Teammate coordinator;
        late Teammate implementer;
        late Teammate reviewer;
        late String report;

        setUpAll(() async {
          (:world, :coordinator, :implementer, :reviewer) = await teamNamed(
            sessionBuilder,
            'Payments',
            settings: quietTeam,
          );
          await world.units.add(
            coordinator.token,
            member: 'server-implementer',
            brief: briefOf('S79', 'How long a start takes'),
          );
          await world.watchWith(implementer, 'unit S79 is yours');
          report = await world.reportSaying('# Starts\n\n2.1 s.\n');
          await world.units.done(
            implementer.token,
            'S79',
            null,
            '',
            report: report,
          );
          await world.endTurn(implementer);
          await world.watchWith(reviewer, 'unit S79 to review');
        });

        group('when its reviewer gives findings,', () {
          late List<String> line;

          setUpAll(() async {
            await world.units.findings(
              reviewer.token,
              'S79',
              'fix: which start?',
            );
            line = await world.lineIn(implementer, 'unit S79 findings');
          });

          test('then its member is asked for its report again.', () {
            expect(line, [
              'unit S79 findings, round 1, from server-reviewer · fix them, '
                  'then ruddr unit done S79 --report <file>',
              'fix: which start?',
            ]);
          });

          group('and its member hands the same file in, rewritten,', () {
            late String printed;

            setUpAll(() async {
              await File(report).writeAsString('# Starts\n\nCold: 2.1 s.\n');
              printed = await world.units.done(
                implementer.token,
                'S79',
                null,
                '',
                report: report,
              );
            });

            test('then it goes to its reviewer in round 2.', () {
              expect(
                printed,
                startsWith('S79 · to server-reviewer, round 2 · its report'),
              );
            });

            test('then each round\'s report is kept as it was handed in.', () {
              expect(
                [
                  world.fileOf(coordinator, 'reports/S79.r1.md'),
                  world.fileOf(coordinator, 'reports/S79.r2.md'),
                ],
                ['# Starts\n\n2.1 s.\n', '# Starts\n\nCold: 2.1 s.\n'],
              );
            });
          });
        });
      });

      group(
        'Given S79\'s report in review under the item starts, S80 to start after its land, L81 of the light-implementer\'s held until it lands, and its coordinator to be woken once it does,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late Teammate implementer;
          late Teammate reviewer;
          late Teammate light;
          late String kept;

          setUpAll(() async {
            (:world, :coordinator, :implementer, :reviewer) = await teamNamed(
              sessionBuilder,
              'Payments',
              settings: quietTeam,
            );
            light = await world.member(
              coordinator,
              'implementer',
              name: 'light-implementer',
            );
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              brief: briefOf('S79', 'How long a start takes'),
              item: 'starts',
            );
            await world.watchWith(implementer, 'unit S79 is yours');
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              brief: briefOf('S80', 'A quicker start'),
              afterLand: 'S79',
            );
            await world.units.add(
              coordinator.token,
              member: 'light-implementer',
              brief: briefOf('L81', 'A calmer start'),
            );
            await world.watchWith(light, 'unit L81 is yours');
            await world.units.hold(coordinator.token, [
              'L81',
            ], untilLand: 'S79');
            await world.watchWith(light, 'unit L81 is held');
            await world.endTurn(light);
            await world.wakes.land(coordinator.token, 'S79');
            await world.units.done(
              implementer.token,
              'S79',
              null,
              'Measured ten times.\nLeaves: none',
              report: await world.reportSaying('# Starts\n\n2.1 s.\n'),
            );
            await world.endTurn(implementer);
            await world.watchWith(reviewer, 'unit S79 to review');
            kept = keptPath(world, coordinator, 'S79', 1);
          });

          group('when its reviewer passes it,', () {
            late String printed;
            late List<String> coordinatorsLine;
            late List<String> woken;
            late List<String> implementers;
            late List<String> shown;
            late List<String> lights;
            late StateUnit unit;
            late StateBlockView item;

            setUpAll(() async {
              printed = await world.units.pass(
                reviewer.token,
                'S79',
                note: 'flag: one machine alone.',
              );
              coordinatorsLine = await world.lineIn(
                coordinator,
                'unit S79 reported',
              );
              woken = await world.watchWith(coordinator, 'wake ');
              implementers = await world.watchWith(
                implementer,
                'unit S80 is yours',
              );
              shown = (await world.units.show(
                coordinator.token,
                'S79',
              )).split('\n');
              lights = await world.watchWith(light, 'unit L81 is released');
              unit = (await world.watching(
                coordinator,
              )).first.units!.firstWhere((each) => each.name == 'S79');
              item = await world.viewOf(coordinator, 'starts');
            });

            test('then it prints that it reported.', () {
              expect(printed, 'S79 · passed, round 1: reported');
            });

            test('then its coordinator is told, with the kept report.', () {
              expect(coordinatorsLine, [
                'unit S79 reported, round 1, passed by server-reviewer · its '
                    'report $kept',
                'flag: one machine alone.',
              ]);
            });

            test('then who waited for its land is woken, as it reported.', () {
              expect(
                woken.where((line) => line.startsWith('wake ')),
                [endsWith(' · S79 reported')],
              );
            });

            test(
              'then S80 starts, its member asked first to remove what it made for S79.',
              () {
                expect(implementers, [
                  'S79 reported: remove the trees and copies you made for it, '
                      'keeping what you still need.',
                  'unit S80 is yours: A quicker start · ruddr unit next',
                ]);
              },
            );

            test('then L81 is released, as S79 reported.', () {
              expect(lights, [
                'unit L81 is released: S79 reported · put back the work you '
                    'kept, then ruddr unit next',
              ]);
            });

            test(
              'then `unit show` reads that it reported, with its report.',
              () {
                expect(shown.first, contains(' · reported · '));
                expect(shown[1], startsWith('report $kept · sha256 '));
                expect(shown, contains(endsWith('reported by ruddr, round 1')));
              },
            );

            test(
              'then its item is done, its last line a link to the kept report.',
              () {
                expect(
                  (item.droppedAt != null, item.lines.first.text),
                  (true, 'S79 · reported · [its report]($kept)'),
                );
              },
            );

            test(
              'then the state has it landed, as an app from before reads it, its result a report.',
              () {
                expect((unit.status, unit.reports), (UnitStatus.landed, true));
              },
            );
          });
        },
      );

      group('Given S79, which reported,', () {
        late UnitWorld world;
        late Teammate coordinator;
        late Teammate reviewer;
        late String report;

        setUp(() async {
          final Teammate implementer;
          (:world, :coordinator, :implementer, :reviewer) = await teamNamed(
            sessionBuilder,
            'Payments',
            settings: quietTeam,
          );
          await world.units.add(
            coordinator.token,
            member: 'server-implementer',
            brief: briefOf('S79', 'How long a start takes'),
            item: 'starts',
          );
          await world.watchWith(implementer, 'unit S79 is yours');
          report = await world.reportSaying('# Starts\n\n2.1 s.\n');
          await world.units.done(
            implementer.token,
            'S79',
            null,
            '',
            report: report,
          );
          await world.endTurn(implementer);
          await world.watchWith(reviewer, 'unit S79 to review');
          await world.units.pass(reviewer.token, 'S79');
        });

        test(
          'when its member\'s file changes and the server starts again, '
          'then it stands reported, its kept report as it was handed in.',
          () async {
            await world.restart(
              whileDown: () => File(report).writeAsString('# Something else\n'),
            );

            final shown = await world.units.show(coordinator.token, 'S79');

            expect(shown.split('\n').first, contains(' · reported · '));
            expect(
              world.fileOf(coordinator, 'reports/S79.r1.md'),
              '# Starts\n\n2.1 s.\n',
            );
          },
        );

        test(
          'when its coordinator asks to be woken at its land, '
          'then it says that S79 reported already.',
          () async {
            final said = await world.wakes.land(
              coordinator.token,
              'S79',
            );

            expect(said, 'S79 reported already');
          },
        );

        test(
          'when its coordinator lands it, '
          'then it\'s refused, as it reported.',
          () async {
            final refused = await failureOf(
              () => world.units.land(coordinator.token, [
                'S79',
              ], message: 'feat: Starts'),
            );

            expect(
              refused,
              agentError(
                AgentErrorKind.invalid,
                'S79 is reported: a land takes passed units',
              ),
            );
          },
        );
      });

      group('Given L79, a light unit, handed in with a report,', () {
        late UnitWorld world;
        late Teammate coordinator;
        late String kept;
        late List<String> line;

        setUpAll(() async {
          (:world, :coordinator, implementer: _, reviewer: _) = await teamNamed(
            sessionBuilder,
            'Payments',
            settings: quietTeam,
          );
          final light = await world.member(
            coordinator,
            'implementer',
            name: 'light-implementer',
          );
          await world.units.add(
            coordinator.token,
            member: 'light-implementer',
            brief: briefOf('L79', 'Which fonts it loads'),
          );
          await world.watchWith(light, 'unit L79 is yours');
          final report = await world.reportSaying('# Fonts\n\nTwo.\n');
          await world.units.done(
            light.token,
            'L79',
            null,
            'Read them all.',
            report: report,
          );
          kept = keptPath(world, coordinator, 'L79', 1);
          line = await world.lineIn(coordinator, 'unit L79 done');
        });

        group('when its coordinator passes it at its gate,', () {
          late String printed;
          late TeamUnit unit;

          setUpAll(() async {
            printed = await world.units.pass(coordinator.token, 'L79');
            unit = await world.unitOf(coordinator, 'L79');
          });

          test('then it came to the gate with its kept report.', () {
            expect(line.first, contains(' · its report $kept · sha256 '));
          });

          test('then it reported, with nothing to land.', () {
            expect(printed, 'L79 · passed, round 1: reported');
            expect(unit.status, UnitStatus.landed);
          });
        });
      });

      group('Given S79 in review with a patch and a report,', () {
        late UnitWorld world;
        late Teammate implementer;
        late Teammate reviewer;

        setUpAll(() async {
          final Teammate coordinator;
          (:world, :coordinator, :implementer, :reviewer) = await teamNamed(
            sessionBuilder,
            'Payments',
            settings: quietTeam,
          );
          await world.units.add(
            coordinator.token,
            member: 'server-implementer',
            brief: briefOf('S79', 'A quicker start'),
          );
          await world.watchWith(implementer, 'unit S79 is yours');
          await world.units.done(
            implementer.token,
            'S79',
            await world.patchAdding(coordinator, 'from S79'),
            '',
            report: await world.reportSaying('# Starts\n\n2.1 s.\n'),
          );
          await world.endTurn(implementer);
          await world.watchWith(reviewer, 'unit S79 to review');
        });

        group('when its reviewer gives findings,', () {
          late List<String> line;
          late String next;

          setUpAll(() async {
            await world.units.findings(
              reviewer.token,
              'S79',
              'fix: which start?',
            );
            line = await world.lineIn(implementer, 'unit S79 findings');
            next = await world.units.next(implementer.token);
          });

          test('then its member is asked for both again.', () {
            expect(line, [
              'unit S79 findings, round 1, from server-reviewer · fix them, '
                  'then ruddr unit done S79 --patch <file> --report <file>',
              'fix: which start?',
            ]);
          });

          test('then its member\'s next ends in a hand-in of both.', () {
            expect(
              next.split('\n').last,
              startsWith(
                'then: ruddr unit done S79 --patch <file> --report <file> ',
              ),
            );
          });
        });
      });

      group('Given S79 worked on, handed in with a patch and a report,', () {
        late UnitWorld world;
        late Teammate coordinator;
        late Teammate reviewer;
        late String kept;

        setUpAll(() async {
          final Teammate implementer;
          (:world, :coordinator, :implementer, :reviewer) = await teamNamed(
            sessionBuilder,
            'Payments',
            settings: quietTeam,
          );
          await world.units.add(
            coordinator.token,
            member: 'server-implementer',
            brief: briefOf('S79', 'A quicker start'),
            item: 'starts',
          );
          await world.watchWith(implementer, 'unit S79 is yours');
          await world.units.done(
            implementer.token,
            'S79',
            await world.patchAdding(coordinator, 'from S79'),
            '',
            report: await world.reportSaying('# Starts\n\n2.1 s.\n'),
          );
          await world.endTurn(implementer);
          await world.watchWith(reviewer, 'unit S79 to review');
          kept = keptPath(world, coordinator, 'S79', 1);
        });

        group('when its reviewer passes it,', () {
          late String printed;
          late List<String> passed;

          setUpAll(() async {
            printed = await world.units.pass(reviewer.token, 'S79');
            passed = (await world.units.show(
              coordinator.token,
              'S79',
            )).split('\n');
          });

          test('then it\'s passed, to land as a patch does.', () {
            expect(printed, 'S79 · passed, round 1');
            expect(passed.first, contains(' · passed, round 1 · '));
          });

          test('then `unit show` has its patch, then its report.', () {
            expect(passed[1], startsWith('patch '));
            expect(passed[2], startsWith('report $kept · sha256 '));
          });

          group('and its patch lands,', () {
            late String line;

            setUpAll(() async {
              await world.units.landed(coordinator.chatId, [
                'S79',
              ], commit: 'c4c1659');
              line = world.itemLineOf(coordinator, 'starts')!;
            });

            test('then it reads as landed.', () {
              expect(line, 'S79 · landed as c4c1659');
            });
          });
        });
      });

      group(
        'Given S79\'s report in review, and S80, built over it, worked on,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late Teammate implementer;
          late Teammate reviewer;

          setUp(() async {
            (:world, :coordinator, :implementer, :reviewer) = await teamNamed(
              sessionBuilder,
              'Payments',
              settings: quietTeam,
            );
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              brief: briefOf('S79', 'How long a start takes'),
            );
            await world.watchWith(implementer, 'unit S79 is yours');
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              brief: briefOf('S80', 'A quicker start'),
              over: 'S79',
            );
            await world.units.done(
              implementer.token,
              'S79',
              null,
              '',
              report: await world.reportSaying('# Starts\n\n2.1 s.\n'),
            );
            await world.endTurn(implementer);
            await world.watchWith(implementer, 'unit S80 is yours');
            await world.watchWith(reviewer, 'unit S79 to review');
          });

          test(
            'when S80 is handed in with its patch, '
            'then it goes to its reviewer, S79 having no patch under it.',
            () async {
              final printed = await world.units.done(
                implementer.token,
                'S80',
                await world.patchAdding(coordinator, 'from S80'),
                '',
              );

              expect(
                printed,
                startsWith('S80 · to server-reviewer, round 1 · sha256 '),
              );
            },
          );

          test(
            'when S79 is dropped, '
            'then it reads as dropped.',
            () async {
              await world.units.drop(coordinator.token, 'S79');

              final shown = await world.units.show(coordinator.token, 'S79');

              expect(shown.split('\n').first, contains(' · dropped · '));
            },
          );

          test(
            'when its reviewer passes S79 with a tests patch, '
            'then it\'s refused, as a report has no tests.',
            () async {
              final tests = await world.patchAdding(coordinator, 'a test');

              final refused = await failureOf(
                () => world.units.pass(reviewer.token, 'S79', tests: tests),
              );

              expect(
                refused,
                agentError(
                  AgentErrorKind.invalid,
                  'S79 handed in a report, which has no tests: pass it without '
                  '--tests',
                ),
              );
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, S79 passed with its patch, S80, built over S79, reported, and S81, built over S80, worked on,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late Teammate implementer;
          late Teammate reviewer;

          setUpAll(() async {
            (:world, :coordinator, :implementer, :reviewer) = await teamNamed(
              sessionBuilder,
              'Payments',
              settings: '$quietTeam\nprojects:\n  app:\n    branch: main\n',
            );
            for (final (name, title, over) in [
              ('S79', 'A quicker start', null),
              ('S80', 'How long a start takes', 'S79'),
              ('S81', 'A quicker start still', 'S80'),
            ]) {
              await world.units.add(
                coordinator.token,
                member: 'server-implementer',
                brief: briefOf(name, title),
                over: over,
              );
            }
            await world.watchWith(implementer, 'unit S79 is yours');
            await handIn(
              world,
              implementer,
              'S79',
              await world.patchWriting(coordinator, {'start.txt': '2 s\n'}),
            );
            await world.watchWith(reviewer, 'unit S79 to review');
            await world.units.pass(reviewer.token, 'S79');
            await world.endTurn(reviewer);
            await world.watchWith(implementer, 'unit S80 is yours');
            await world.units.done(
              implementer.token,
              'S80',
              null,
              '',
              report: await world.reportSaying('# Starts\n\n2 s.\n'),
            );
            await world.endTurn(implementer);
            await world.watchWith(reviewer, 'unit S80 to review');
            await world.units.pass(reviewer.token, 'S80');
            await world.endTurn(reviewer);
            await world.watchWith(implementer, 'unit S81 is yours');
          });

          group(
            'when S81 is handed in with a patch of the file S79 adds,',
            () {
              late String printed;
              late String next;

              setUpAll(() async {
                printed = await world.units.done(
                  implementer.token,
                  'S81',
                  await world.patchWriting(
                    coordinator,
                    {'start.txt': '1 s\n'},
                    over: {'start.txt': '2 s\n'},
                  ),
                  '',
                );
                await world.endTurn(implementer);
                await world.watchWith(reviewer, 'unit S81 to review');
                next = await world.units.next(reviewer.token);
              });

              test('then it goes to its reviewer.', () {
                expect(
                  printed,
                  startsWith('S81 · to server-reviewer, round 1 · sha256 '),
                );
              });

              test('then its reviewer has it over S79\'s patch.', () {
                expect(
                  next.split('\n'),
                  contains(
                    endsWith(' with S79\'s patch and its patch applied'),
                  ),
                );
              });

              group('and it passes, and its coordinator lands each alone,', () {
                late Object? s81;
                late Object? s79;

                setUpAll(() async {
                  await world.units.pass(reviewer.token, 'S81');
                  s81 = await failureOf(
                    () => world.units.land(coordinator.token, [
                      'S81',
                    ], message: 'feat: Start sooner still'),
                  );
                  s79 = await failureOf(
                    () => world.units.land(coordinator.token, [
                      'S79',
                    ], message: 'feat: Start sooner'),
                  );
                });

                test('then S81 is refused, as S79 lands before it.', () {
                  expect(
                    s81,
                    agentError(
                      AgentErrorKind.invalid,
                      'S81 is built over S79, not landed: land them together, '
                      'ruddr unit land S79 S81',
                    ),
                  );
                });

                test('then S79 is refused, as S81 is built over it.', () {
                  expect(
                    s79,
                    agentError(
                      AgentErrorKind.invalid,
                      'S81 is built over S79: land them together, ruddr unit '
                      'land S79 S81, or pass --alone if S79 stands without it',
                    ),
                  );
                });
              });
            },
          );
        },
      );

      group(
        'Given S79 worked on in a project whose folder is in no repository of git\'s,',
        () {
          late UnitWorld world;
          late Teammate implementer;
          late Teammate reviewer;

          setUpAll(() async {
            world = await UnitWorld.start(sessionBuilder, team: quietTeam);
            final folder = await scratchFolder('notes');
            await world.chats.projects!.make(folder, name: 'Notes');
            final coordinator = await coordinatorIn(world.chats, cwd: folder);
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
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              brief: briefOf('S79', 'How long a start takes'),
            );
            await world.watchWith(implementer, 'unit S79 is yours');
          });

          group('when it\'s handed in with a report,', () {
            late List<String> line;
            late String next;

            setUpAll(() async {
              await world.units.done(
                implementer.token,
                'S79',
                null,
                '',
                report: await world.reportSaying('# Starts\n\n2.1 s.\n'),
              );
              await world.endTurn(implementer);
              line = await world.watchWith(reviewer, 'unit S79 to review');
              next = await world.units.next(reviewer.token);
            });

            test('then its reviewer is handed it, as any unit.', () {
              expect(line, [
                'unit S79 to review, round 1, from server-implementer · ruddr '
                    'unit next',
              ]);
            });

            test(
              'then its reviewer\'s next names the kept report, and no worktree.',
              () {
                expect(next.split('\n'), contains(startsWith('report ')));
                expect(next, isNot(contains('worktree')));
              },
            );
          });
        },
      );

      group(
        'Given S79\'s report parked at its fourth round, S80 to start after its land,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late Teammate implementer;

          setUpAll(() async {
            final Teammate reviewer;
            (:world, :coordinator, :implementer, :reviewer) = await teamNamed(
              sessionBuilder,
              'Payments',
              settings: quietTeam,
            );
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              brief: briefOf('S79', 'How long a start takes'),
            );
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              brief: briefOf('S80', 'A quicker start'),
              afterLand: 'S79',
            );
            await world.watchWith(implementer, 'unit S79 is yours');
            final report = await world.reportSaying('# Starts\n\n2.1 s.\n');
            for (var round = 1; round <= 4; round++) {
              await world.units.done(
                implementer.token,
                'S79',
                null,
                '',
                report: report,
              );
              await world.endTurn(implementer);
              await world.watchWith(
                reviewer,
                'unit S79 to review, round $round',
              );
              await world.units.findings(
                reviewer.token,
                'S79',
                'blocker: which start? meets: they read it.',
              );
              await world.endTurn(reviewer);
              if (round < 4) {
                await world.watchWith(
                  implementer,
                  'unit S79 findings, round $round',
                );
              }
            }
          });

          group(
            'when its coordinator releases it with its findings as flags,',
            () {
              late String printed;
              late List<String> line;

              setUpAll(() async {
                printed = await world.units.release(coordinator.token, [
                  'S79',
                ], flag: true);
                line = await world.watchWith(implementer, 'unit S80 is yours');
              });

              test('then it reported.', () {
                expect(
                  printed,
                  'S79 · passed, its findings kept as flags: reported',
                );
              });

              test('then S80 starts.', () {
                expect(
                  line.last,
                  'unit S80 is yours: A quicker start · ruddr unit next',
                );
              });
            },
          );
        },
      );

      group('Given S79 worked on by the server-implementer, as it ends,', () {
        late UnitWorld world;
        late Teammate implementer;

        setUpAll(() async {
          final Teammate coordinator;
          (:world, :coordinator, :implementer, reviewer: _) = await teamNamed(
            sessionBuilder,
            'Payments',
            settings: quietTeam,
          );
          await world.units.add(
            coordinator.token,
            member: 'server-implementer',
            brief: briefOf('S79', 'How long a start takes'),
          );
          await world.watchWith(implementer, 'unit S79 is yours');
        });

        test(
          'when it hands S79 in with neither a patch nor a report, '
          'then it\'s refused, with both.',
          () async {
            final refused = await failureOf(
              () => world.units.done(implementer.token, 'S79', null, ''),
            );

            expect(
              refused,
              agentError(
                AgentErrorKind.invalid,
                'give its patch, --patch <file>, its report, --report <file>, '
                'or both',
              ),
            );
          },
        );

        test(
          'when it hands S79 in with an empty report, '
          'then it\'s refused, as there\'s none.',
          () async {
            final report = await world.reportSaying('');

            final refused = await failureOf(
              () => world.units.done(
                implementer.token,
                'S79',
                null,
                '',
                report: report,
              ),
            );

            expect(
              refused,
              agentError(AgentErrorKind.invalid, 'no report at $report'),
            );
          },
        );

        test(
          'when it hands S79 in with a report that isn\'t Markdown, '
          'then it\'s refused, as a report is.',
          () async {
            final report = await world.reportSaying('2.1 s\n', name: 'run.log');

            final refused = await failureOf(
              () => world.units.done(
                implementer.token,
                'S79',
                null,
                '',
                report: report,
              ),
            );

            expect(
              refused,
              agentError(
                AgentErrorKind.invalid,
                '$report is no Markdown file, as a report is',
              ),
            );
          },
        );

        test(
          'when it hands S79 in with a report that leaves something to a unit the team hasn\'t, '
          'then it\'s refused, as a patch\'s is.',
          () async {
            final report = await world.reportSaying('# Starts\n');

            final refused = await failureOf(
              () => world.units.done(
                implementer.token,
                'S79',
                null,
                'Leaves: the phone\'s start, to S99',
                report: report,
              ),
            );

            expect(
              refused,
              agentError(
                AgentErrorKind.invalid,
                'S79 leaves "the phone\'s start, to S99" to no unit of the '
                'team: name the unit that takes it, or ask for one with ruddr '
                'unit ask S79; Leaves: none when nothing is left',
              ),
            );
          },
        );
      });
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
