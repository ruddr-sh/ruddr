import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/languages/languages.dart';
import 'package:ruddr_server/src/services.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../languages/support/fake_languages.dart';
import '../reviews/support/review_repos.dart'
    show HeldGit, commitChanges, gitIn, numberedLines;
import '../reviews/support/staged_reads.dart';
import '../reviews/support/work_events.dart';
import '../team/support/team_support.dart';
import 'support/unit_world.dart';
import '../support/sessions.dart';

/// A team's work is one review, on its coordinator (S131; review.md, Round
/// 3): a source for each unit not landed that has a patch, its latest round
/// applied at its base, a new round keeping the marks of what it didn't
/// touch, a landed unit leaving; Landed since main, what landed on the
/// coordinator's branch beyond main; its reviewer's findings as threads on
/// their lines, the reviewer's alone, resolved once the unit passes; your
/// notes on a unit's lines going to the coordinator; and the team's row of
/// its project's work.
void main() {
  withServerpod('A team\'s review', (sessionBuilder, endpoints) {
    /// A world of its own with [settings] as team.yaml, its coordinator in
    /// app named [name], with its server-implementer and server-reviewer;
    /// its decisions running [git] when given, and reading a review's code
    /// in [languages], none unless given.
    Future<
      ({
        UnitWorld world,
        Teammate coordinator,
        Teammate implementer,
        Teammate reviewer,
      })
    >
    teamNamed(
      String name, {
      required String settings,
      HeldGit? git,
      Languages languages = Languages.none,
    }) async {
      final world = await UnitWorld.start(
        sessionBuilder,
        team: settings,
        git: git?.git ?? 'git',
        gitEnvironment: git?.environment ?? const {},
        languages: languages,
      );
      final coordinator = await world.coordinator();
      await world.chats.agents.rename(coordinator.chatId, name);
      final implementer = await world.member(
        coordinator,
        'implementer',
        name: 'server-implementer',
      );
      final reviewer = await world.member(
        coordinator,
        'reviewer',
        name: 'server-reviewer',
      );
      return (
        world: world,
        coordinator: coordinator,
        implementer: implementer,
        reviewer: reviewer,
      );
    }

    /// Hands [unit] in for [implementer] with [patch], its turn ended.
    Future<void> handIn(
      UnitWorld world,
      Teammate implementer,
      String unit,
      String patch,
    ) async {
      await world.units.done(implementer.token, unit, patch, '');
      await world.endTurn(implementer);
    }

    /// Follows review [pageId] as a device does until the test or group
    /// ends, its snapshot waited for: what it was told.
    Future<List<ReviewEvent>> following(UnitWorld world, int pageId) async {
      final events = <ReviewEvent>[];
      final subscription = world.decisions.reviews
          .get(pageId)
          .listen(events.add);
      addTearDown(subscription.cancel);
      await until(() => events.isNotEmpty);
      return events;
    }

    /// The latest view [events] told.
    ReviewView viewOf(List<ReviewEvent> events) =>
        events.lastWhere((event) => event.view != null).view!;

    /// The units of the latest view [events] told, by name and round.
    List<(String, int)> unitsOf(List<ReviewEvent> events) => [
      for (final unit in viewOf(events).units ?? const <ReviewUnitView>[])
        (unit.name, unit.round),
    ];

    group(
      'Given Payments\'s team, its server-implementer\'s S1 handed in with a patch writing a.txt as "a" and notes.txt as "first", "S1 round 1", '
      'then its S2 with one writing b.txt as "b"; their review opened from Payments\'s chat, a device following it, and S1\'s two changes marked,',
      () {
        late UnitWorld world;
        late Teammate coordinator;
        late Teammate implementer;
        late Teammate reviewer;
        late List<ReviewEvent> events;

        setUpAll(() async {
          final team = await teamNamed('Payments', settings: quietTeam);
          (:world, :coordinator, :implementer, :reviewer) = team;
          for (final (unit, title) in [('S1', 'Write a'), ('S2', 'Write b')]) {
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              brief: briefOf(unit, title),
            );
          }
          await world.watchWith(implementer, 'unit S1 is yours');
          await handIn(
            world,
            implementer,
            'S1',
            await world.patchWriting(coordinator, {
              'a.txt': 'a\n',
              'notes.txt': 'first\nS1 round 1\n',
            }),
          );
          await world.watchWith(implementer, 'unit S2 is yours');
          await handIn(
            world,
            implementer,
            'S2',
            await world.patchWriting(coordinator, {'b.txt': 'b\n'}),
          );
          await world.watchWith(reviewer, 'unit S1 to review, round 1');
          final pageId = (await world.decisions.reviews.openForChat(
            coordinator.chatId,
          )).id!;
          events = await following(world, pageId);
          await until(
            () => viewOf(events).files.length == 3,
          );
          for (final path in ['S1/a.txt', 'S1/notes.txt']) {
            await world.decisions.reviews.markFile(pageId, path, marked: true);
          }
        });

        group(
          'when its server-reviewer gives S1 findings, and its server-implementer hands in its round 2, '
          'its patch writing a.txt as before and notes.txt as "first", "S1 round 2",',
          () {
            late ReviewView view;
            late ReviewState state;

            setUpAll(() async {
              await world.units.findings(
                reviewer.token,
                'S1',
                'fix: notes.txt:2 — name its round.',
              );
              await world.endTurn(reviewer);
              await world.watchWith(implementer, 'unit S1 findings, round 1');
              await handIn(
                world,
                implementer,
                'S1',
                await world.patchWriting(coordinator, {
                  'a.txt': 'a\n',
                  'notes.txt': 'first\nS1 round 2\n',
                }),
              );
              await until(
                () => unitsOf(events).contains(('S1', 2)),
              );
              view = viewOf(events);
              state = events.lastWhere((event) => event.state != null).state!;
            });

            test(
              'then the device is told its units, S1 at its round 2 and S2 at its round 1.',
              () {
                expect(unitsOf(events), [('S1', 2), ('S2', 1)]);
              },
            );

            test(
              'then the review holds S1\'s a.txt and notes.txt, then S2\'s b.txt.',
              () {
                expect(
                  [for (final file in view.files) file.path],
                  ['S1/a.txt', 'S1/notes.txt', 'S2/b.txt'],
                );
              },
            );

            test(
              'then S1\'s change of a.txt, which round 2 didn\'t touch, stays marked, and its change of notes.txt doesn\'t.',
              () {
                final changeOf = {
                  for (final file in view.files)
                    file.path: file.changes.single.id,
                };

                expect(
                  [
                    state.marked.contains(changeOf['S1/a.txt']),
                    state.marked.contains(changeOf['S1/notes.txt']),
                  ],
                  [true, false],
                );
              },
            );

            test(
              'then the review keeps S1\'s round 1 commit as replaced, under a push of S1\'s from its round 1 to its round 2.',
              () {
                final roundOne = [
                  for (final commit
                      in events
                          .lastWhere(
                            (event) =>
                                event.view?.units?.any(
                                  (unit) =>
                                      unit.name == 'S1' && unit.round == 1,
                                ) ??
                                false,
                          )
                          .view!
                          .commits)
                    if (commit.folder == 'S1') commit.sha,
                ];
                final roundTwo = [
                  for (final commit in view.commits)
                    if (commit.folder == 'S1') commit.sha,
                ];

                expect(
                  [
                    for (final push in view.pushes!)
                      [
                        push.folder,
                        push.was,
                        push.head,
                        [for (final commit in push.replaced) commit.sha],
                      ],
                  ],
                  [
                    ['S1', roundOne.single, roundTwo.single, roundOne],
                  ],
                );
              },
            );
          },
        );
      },
    );

    group(
      'Given Payments\'s team landing on projects, a branch of app from main its folder is on; '
      'S1 handed in with a patch writing a.txt as "a" and given findings back; S2 with one writing b.txt as "b", passed; '
      'and their review opened from Payments\'s chat, a device following it,',
      () {
        late UnitWorld world;
        late Teammate coordinator;
        late String repository;
        late int pageId;
        late List<ReviewEvent> events;

        setUpAll(() async {
          final team = await teamNamed(
            'Payments',
            settings:
                '$quietTeam\n'
                'projects:\n'
                '  app:\n'
                '    branch: projects\n',
          );
          final Teammate implementer;
          final Teammate reviewer;
          (:world, :coordinator, :implementer, :reviewer) = team;
          repository = world.repositoryOf(coordinator);
          await world.git(repository, ['switch', '-q', '-c', 'projects']);
          for (final (unit, title) in [('S1', 'Write a'), ('S2', 'Write b')]) {
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              brief: briefOf(unit, title),
            );
          }
          await world.watchWith(implementer, 'unit S1 is yours');
          await handIn(
            world,
            implementer,
            'S1',
            await world.patchWriting(coordinator, {'a.txt': 'a\n'}),
          );
          await world.watchWith(implementer, 'unit S2 is yours');
          await handIn(
            world,
            implementer,
            'S2',
            await world.patchWriting(coordinator, {'b.txt': 'b\n'}),
          );
          await world.watchWith(reviewer, 'unit S1 to review, round 1');
          await world.units.findings(
            reviewer.token,
            'S1',
            'fix: a.txt:1 — say more.',
          );
          await world.endTurn(reviewer);
          await world.watchWith(reviewer, 'unit S2 to review, round 1');
          await world.units.pass(reviewer.token, 'S2');
          pageId = (await world.decisions.reviews.openForChat(
            coordinator.chatId,
          )).id!;
          events = await following(world, pageId);
          await until(
            () => unitsOf(events).length == 2,
          );
        });

        group('when Payments lands S2 as "feat: Write b",', () {
          late ReviewView view;

          setUpAll(() async {
            await world.units.land(coordinator.token, [
              'S2',
            ], message: 'feat: Write b');
            await world.units.lands;
            await until(
              () =>
                  unitsOf(events).length == 1 &&
                  viewOf(events).commits.any((commit) => commit.folder == ''),
            );
            view = viewOf(events);
          });

          test('then the device is told its units are S1 alone.', () {
            expect(unitsOf(events), [('S1', 1)]);
          });

          test(
            'then Landed since main holds that commit, with its file, b.txt.',
            () {
              expect(
                [
                  for (final commit in view.commits)
                    if (commit.folder == '') [commit.subject, commit.files],
                ],
                [
                  [
                    'feat: Write b',
                    ['b.txt'],
                  ],
                ],
              );
            },
          );

          test('then S2\'s worktree in app\'s .ruddr is gone.', () {
            expect(
              Directory('$repository/.ruddr/team-$pageId-s2').existsSync(),
              isFalse,
            );
          });
        });
      },
    );

    /// Payments's team landing on projects, whose head has [head]'s files
    /// over main's, with [main]'s first when given, and [units] added for
    /// its server-implementer, each handed in in turn
    /// with a patch writing its patch's files, then reviewed in turn: given
    /// its findings back, or passed for none; their review opened and
    /// followed, sled served by the fake server (mechanics only).
    Future<
      ({
        UnitWorld world,
        Teammate coordinator,
        String repository,
        Page page,
        List<ReviewEvent> events,
      })
    >
    sledTeam({
      Map<String, String> main = const {},
      required Map<String, String> head,
      required List<
        ({
          String unit,
          String title,
          Map<String, String> patch,
          String? findings,
        })
      >
      units,
    }) async {
      final scratch = await Directory.systemTemp.createTemp('sled.');
      addTearDown(() => scratch.delete(recursive: true));
      final team = await teamNamed(
        'Payments',
        settings:
            '$quietTeam\n'
            'projects:\n'
            '  app:\n'
            '    branch: projects\n',
        languages: Languages([sledLanguage('${scratch.path}/server.log')]),
      );
      final (:world, :coordinator, :implementer, :reviewer) = team;
      final repository = world.repositoryOf(coordinator);
      if (main.isNotEmpty) {
        await commitChanges(
          repository,
          'chore: Lay the brakes out',
          branch: 'main',
          at: '2026-11-15T07:00:00Z',
          files: main,
        );
      }
      await commitChanges(
        repository,
        'chore: Lay the sled out',
        branch: 'projects',
        at: '2026-11-15T08:00:00Z',
        files: head,
      );
      for (final (:unit, :title, patch: _, findings: _) in units) {
        await world.units.add(
          coordinator.token,
          member: 'server-implementer',
          brief: briefOf(unit, title),
        );
      }
      for (final (:unit, title: _, :patch, findings: _) in units) {
        await world.watchWith(implementer, 'unit $unit is yours');
        await handIn(
          world,
          implementer,
          unit,
          await world.patchWriting(coordinator, patch),
        );
      }
      for (final (:unit, title: _, patch: _, :findings) in units) {
        await world.watchWith(reviewer, 'unit $unit to review, round 1');
        if (findings == null) {
          await world.units.pass(reviewer.token, unit);
        } else {
          await world.units.findings(reviewer.token, unit, findings);
        }
        if (unit != units.last.unit) await world.endTurn(reviewer);
      }
      final page = await world.decisions.reviews.openForChat(
        coordinator.chatId,
      );
      final events = await following(world, page.id!);
      await until(
        () => unitsOf(events).length == units.length,
      );
      return (
        world: world,
        coordinator: coordinator,
        repository: repository,
        page: page,
        events: events,
      );
    }

    /// The names in team's review [pageId]'s bases' folder of [world],
    /// sorted.
    List<String> basesOf(UnitWorld world, int pageId) {
      final bases = Directory('${world.directory}/reviews/bases/$pageId');
      if (!bases.existsSync()) return const [];
      return [
        for (final entry in bases.listSync())
          entry.path.substring(bases.path.length + 1),
      ]..sort();
    }

    /// Hovers on [path]'s first name at its base in team's review [pageId],
    /// as the app does, which reads it in its base's folder (mechanics
    /// only).
    Future<void> readAtBase(UnitWorld world, int pageId, String path) =>
        world.decisions.reviews.hover(pageId, path, ReviewSide.base, 1, 3);

    group(
      'Given Payments\'s team, a.sled and b.sled returning 1, S1 handed in making a.sled return 2 and given findings back, S2 making b.sled return 2, passed, '
      'and their review followed, S1\'s a.sled read at its base, then S2\'s b.sled at its,',
      () {
        late UnitWorld world;
        late Teammate coordinator;
        late int pageId;
        late List<ReviewEvent> events;
        late List<String> s1Read;
        late List<String> bothRead;

        setUpAll(() async {
          final Page page;
          (
            :world,
            :coordinator,
            repository: _,
            :page,
            :events,
          ) = await sledTeam(
            head: {
              'lib/a.sled': 'fn fast(grip) {\n  return 1\n}\n',
              'lib/b.sled': 'fn slow(grip) {\n  return 1\n}\n',
            },
            units: [
              (
                unit: 'S1',
                title: 'Return 2 fast',
                patch: {'lib/a.sled': 'fn fast(grip) {\n  return 2\n}\n'},
                findings: 'fix: a.sled:2 — 3.',
              ),
              (
                unit: 'S2',
                title: 'Return 2',
                patch: {'lib/b.sled': 'fn slow(grip) {\n  return 2\n}\n'},
                findings: null,
              ),
            ],
          );
          pageId = page.id!;
          await readAtBase(world, pageId, 'S1/lib/a.sled');
          s1Read = basesOf(world, pageId);
          await readAtBase(world, pageId, 'S2/lib/b.sled');
          bothRead = basesOf(world, pageId);
        });

        group('when Payments lands S2,', () {
          late List<String> bases;

          setUpAll(() async {
            await world.units.land(coordinator.token, [
              'S2',
            ], message: 'feat: Return 2');
            await world.units.lands;
            await until(
              () => unitsOf(events).length == 1,
            );
            await until(
              () => basesOf(world, pageId).length == s1Read.length,
              what: 'S2\'s bases to go',
            );
            bases = basesOf(world, pageId);
          });

          test(
            'then its bases\' folder holds S1\'s bases alone, S2\'s gone with it.',
            () {
              expect(
                [bothRead.length, bases],
                [s1Read.length + 1, s1Read],
              );
            },
          );
        });
      },
    );

    group(
      'Given Payments\'s team, a.sled and b.sled returning 1, S1 handed in making a.sled return 2 and given findings back, S2 making b.sled return 2, passed, '
      'and their review followed, S1\'s and S2\'s files read at their bases, S2 landed, '
      'and what an older server left while it was down: S2\'s worktree in app\'s .ruddr, a folder\'s bases no unit holds, and a base cut off as it was exported,',
      () {
        late UnitWorld world;
        late String repository;
        late int pageId;
        late List<String> s1Read;
        late String s1Tree;
        late String s2Tree;

        setUpAll(() async {
          final Teammate coordinator;
          final List<ReviewEvent> events;
          final Page page;
          (:world, :coordinator, :repository, :page, :events) = await sledTeam(
            head: {
              'lib/a.sled': 'fn fast(grip) {\n  return 1\n}\n',
              'lib/b.sled': 'fn slow(grip) {\n  return 1\n}\n',
            },
            units: [
              (
                unit: 'S1',
                title: 'Return 2 fast',
                patch: {'lib/a.sled': 'fn fast(grip) {\n  return 2\n}\n'},
                findings: 'fix: a.sled:2 — 3.',
              ),
              (
                unit: 'S2',
                title: 'Return 2',
                patch: {'lib/b.sled': 'fn slow(grip) {\n  return 2\n}\n'},
                findings: null,
              ),
            ],
          );
          pageId = page.id!;
          await readAtBase(world, pageId, 'S1/lib/a.sled');
          s1Read = basesOf(world, pageId);
          await readAtBase(world, pageId, 'S2/lib/b.sled');
          await world.units.land(coordinator.token, [
            'S2',
          ], message: 'feat: Return 2');
          await world.units.lands;
          await until(
            () =>
                unitsOf(events).length == 1 &&
                basesOf(world, pageId).length == s1Read.length,
          );
          s1Tree = '$repository/.ruddr/team-$pageId-s1';
          s2Tree = '$repository/.ruddr/team-$pageId-s2';
        });

        group('when the server restarts,', () {
          late List<String> bases;
          late List<bool> trees;
          late String worktrees;

          setUpAll(() async {
            final folder = '${world.directory}/reviews/bases/$pageId';
            await world.restart(
              whileDown: () async {
                await world.git(repository, [
                  'worktree',
                  'add',
                  '-q',
                  '--detach',
                  s2Tree,
                  'HEAD',
                ]);
                await File(
                  '$folder/folder-000000000000/0123456789/lib/b.sled',
                ).create(recursive: true);
                await File(
                  '$folder/0123456789.part/lib/b.sled',
                ).create(recursive: true);
              },
            );
            await world.decisions.reviews.leftoversCleared;
            bases = basesOf(world, pageId);
            trees = [
              Directory(s1Tree).existsSync(),
              Directory(s2Tree).existsSync(),
            ];
            worktrees = await world.git(repository, ['worktree', 'list']);
          });

          test(
            'then its bases\' folder holds S1\'s bases alone, the folder no unit holds and the base cut off gone.',
            () {
              expect(bases, s1Read);
            },
          );

          test(
            'then S1\'s worktree stays, and S2\'s is gone, from git\'s list too.',
            () {
              expect(
                [...trees, worktrees.contains(s2Tree)],
                [true, false, false],
              );
            },
          );
        });
      },
    );

    group(
      'Given Payments\'s team, a.sled and b.sled returning 1, S1 handed in making a.sled return 2 and given findings back, S2 making b.sled return 2, passed, '
      'and their review followed, then dropped,',
      () {
        late UnitWorld world;
        late Teammate coordinator;
        late String repository;
        late String s1Tree;
        late String s2Tree;
        late List<bool> made;

        setUpAll(() async {
          final Page page;
          (
            :world,
            :coordinator,
            :repository,
            :page,
            events: _,
          ) = await sledTeam(
            head: {
              'lib/a.sled': 'fn fast(grip) {\n  return 1\n}\n',
              'lib/b.sled': 'fn slow(grip) {\n  return 1\n}\n',
            },
            units: [
              (
                unit: 'S1',
                title: 'Return 2 fast',
                patch: {'lib/a.sled': 'fn fast(grip) {\n  return 2\n}\n'},
                findings: 'fix: a.sled:2 — 3.',
              ),
              (
                unit: 'S2',
                title: 'Return 2',
                patch: {'lib/b.sled': 'fn slow(grip) {\n  return 2\n}\n'},
                findings: null,
              ),
            ],
          );
          s1Tree = '$repository/.ruddr/team-${page.id}-s1';
          s2Tree = '$repository/.ruddr/team-${page.id}-s2';
          made = [
            Directory(s1Tree).existsSync(),
            Directory(s2Tree).existsSync(),
          ];
          await world.decisions.pages.drop(
            coordinator.token,
            topic: page.topic,
          );
        });

        group('when Payments lands S2,', () {
          late List<bool> trees;
          late String worktrees;

          setUpAll(() async {
            await world.units.land(coordinator.token, [
              'S2',
            ], message: 'feat: Return 2');
            await world.units.lands;
            await until(
              () => !Directory(s2Tree).existsSync(),
              what: 'S2\'s worktree to go',
            );
            trees = [
              Directory(s1Tree).existsSync(),
              Directory(s2Tree).existsSync(),
            ];
            worktrees = await world.git(repository, ['worktree', 'list']);
          });

          test(
            'then S1\'s worktree stays, and S2\'s is gone, from git\'s list too.',
            () {
              expect(
                [made, trees, worktrees.contains(s2Tree)],
                [
                  [true, true],
                  [true, false],
                  false,
                ],
              );
            },
          );
        });
      },
    );

    group(
      'Given Payments\'s team, a.sled and b.sled returning 1, S1 handed in making a.sled return 2 and given findings back, S2 making b.sled return 2, passed, '
      'and their review followed, then dropped, S2 dropped and its worktree gone,',
      () {
        late UnitWorld world;
        late Teammate coordinator;
        late int pageId;

        setUpAll(() async {
          final String repository;
          final Page page;
          (
            :world,
            :coordinator,
            :repository,
            :page,
            events: _,
          ) = await sledTeam(
            head: {
              'lib/a.sled': 'fn fast(grip) {\n  return 1\n}\n',
              'lib/b.sled': 'fn slow(grip) {\n  return 1\n}\n',
            },
            units: [
              (
                unit: 'S1',
                title: 'Return 2 fast',
                patch: {'lib/a.sled': 'fn fast(grip) {\n  return 2\n}\n'},
                findings: 'fix: a.sled:2 — 3.',
              ),
              (
                unit: 'S2',
                title: 'Return 2',
                patch: {'lib/b.sled': 'fn slow(grip) {\n  return 2\n}\n'},
                findings: null,
              ),
            ],
          );
          pageId = page.id!;
          await world.decisions.pages.drop(
            coordinator.token,
            topic: page.topic,
          );
          await world.units.drop(coordinator.token, 'S2');
          await until(
            () => !Directory(
              '$repository/.ruddr/team-$pageId-s2',
            ).existsSync(),
            what: 'S2\'s worktree to go',
          );
        });

        group('when Payments opens its review again,', () {
          late List<(String, int)> units;
          late List<String> files;

          setUpAll(() async {
            await world.decisions.reviews.openForChat(coordinator.chatId);
            final events = await following(world, pageId);
            await until(
              () => unitsOf(events).length == 1,
              what: 'S1 alone among its units',
            );
            units = unitsOf(events);
            files = [
              for (final file in viewOf(events).files)
                if (file.path.startsWith('S')) file.path,
            ];
          });

          test('then it shows S1 alone, its file and none of S2\'s.', () {
            expect(
              [units, files],
              [
                [('S1', 1)],
                ['S1/lib/a.sled'],
              ],
            );
          });
        });
      },
    );

    group(
      'Given Payments\'s team, a.sled and b.sled returning 1, S1 handed in making a.sled return 2 and given findings back, S2 making b.sled return 2, passed, '
      'and their review followed, then dropped, S2 landed, '
      'and what an older server left while it was down: S2\'s row in the review, and its worktree in app\'s .ruddr,',
      () {
        late UnitWorld world;
        late String repository;
        late String s1Tree;
        late String s2Tree;

        setUpAll(() async {
          final Teammate coordinator;
          final Page page;
          (
            :world,
            :coordinator,
            :repository,
            :page,
            events: _,
          ) = await sledTeam(
            head: {
              'lib/a.sled': 'fn fast(grip) {\n  return 1\n}\n',
              'lib/b.sled': 'fn slow(grip) {\n  return 1\n}\n',
            },
            units: [
              (
                unit: 'S1',
                title: 'Return 2 fast',
                patch: {'lib/a.sled': 'fn fast(grip) {\n  return 2\n}\n'},
                findings: 'fix: a.sled:2 — 3.',
              ),
              (
                unit: 'S2',
                title: 'Return 2',
                patch: {'lib/b.sled': 'fn slow(grip) {\n  return 2\n}\n'},
                findings: null,
              ),
            ],
          );
          s1Tree = '$repository/.ruddr/team-${page.id}-s1';
          s2Tree = '$repository/.ruddr/team-${page.id}-s2';
          await world.decisions.pages.drop(
            coordinator.token,
            topic: page.topic,
          );
          await world.units.land(coordinator.token, [
            'S2',
          ], message: 'feat: Return 2');
          await world.units.lands;
          await until(
            () => !Directory(s2Tree).existsSync(),
            what: 'S2\'s worktree to go',
          );
        });

        group('when the server restarts,', () {
          late List<bool> trees;
          late String worktrees;

          setUpAll(() async {
            await world.restart(
              whileDown: () async {
                await world.git(repository, [
                  'worktree',
                  'add',
                  '-q',
                  '--detach',
                  s2Tree,
                  'HEAD',
                ]);
              },
            );
            await world.decisions.reviews.leftoversCleared;
            trees = [
              Directory(s1Tree).existsSync(),
              Directory(s2Tree).existsSync(),
            ];
            worktrees = await world.git(repository, ['worktree', 'list']);
          });

          test(
            'then S1\'s worktree stays, and S2\'s is gone, from git\'s list too.',
            () {
              expect(
                [trees, worktrees.contains(s2Tree)],
                [
                  [true, false],
                  false,
                ],
              );
            },
          );
        });
      },
    );

    group(
      'Given Payments\'s team, S1 handed in with a patch writing notes.txt as "first", "S1 round 1", '
      'and its review opened from Payments\'s chat, a device following it,',
      () {
        late UnitWorld world;
        late Teammate coordinator;
        late Teammate reviewer;
        late List<ReviewEvent> events;

        setUpAll(() async {
          final team = await teamNamed('Payments', settings: quietTeam);
          final Teammate implementer;
          (:world, :coordinator, :implementer, :reviewer) = team;
          await world.units.add(
            coordinator.token,
            member: 'server-implementer',
            brief: briefOf('S1', 'Name the round'),
          );
          await world.watchWith(implementer, 'unit S1 is yours');
          await handIn(
            world,
            implementer,
            'S1',
            await world.patchWriting(coordinator, {
              'notes.txt': 'first\nS1 round 1\n',
            }),
          );
          await world.watchWith(reviewer, 'unit S1 to review, round 1');
          final pageId = (await world.decisions.reviews.openForChat(
            coordinator.chatId,
          )).id!;
          events = await following(world, pageId);
          await until(
            () => unitsOf(events).isNotEmpty,
          );
        });

        group(
          'when its server-reviewer gives findings naming notes.txt:2, and a probe\'s file S1 doesn\'t have,',
          () {
            late List<Map<String, Object?>> found;

            setUpAll(() async {
              await world.units.findings(
                reviewer.token,
                'S1',
                'fix: notes.txt:2 — name its round.\n'
                    'fix: .qa/s1_probe_test.dart:3 — the probe fails.',
              );
              List<Map<String, Object?>> findings() => [
                for (final entry in world.pageThreadOf(
                  coordinator,
                  'team-payments',
                ))
                  if (entry['kind'] == 'finding') entry,
              ];
              await until(
                () => findings().isNotEmpty,
              );
              found = findings();
            });

            test(
              'then the review\'s thread holds one finding, on line 2 of S1\'s notes.txt at its round 1, by server-reviewer, with its words.',
              () {
                expect(
                  [
                    for (final entry in found)
                      (
                        entry['path'],
                        entry['address'],
                        entry['element'],
                        entry['text'],
                        entry['by'],
                        entry['round'],
                      ),
                  ],
                  [
                    (
                      'S1/notes.txt:2',
                      viewOf(events).units!.single.head,
                      'S1 round 1',
                      'fix: notes.txt:2 — name its round.',
                      'server-reviewer',
                      1,
                    ),
                  ],
                );
              },
            );
          },
        );
      },
    );

    group(
      'Given Payments\'s team, S1 handed in with a patch writing notes.txt as "first", "S1 round 1", its review opened from Payments\'s chat, '
      'and its server-reviewer\'s finding on notes.txt:2 a thread there,',
      () {
        late UnitWorld world;
        late Teammate coordinator;
        late Teammate implementer;
        late Teammate reviewer;
        late int pageId;
        late String finding;

        setUpAll(() async {
          final team = await teamNamed('Payments', settings: quietTeam);
          (:world, :coordinator, :implementer, :reviewer) = team;
          await world.units.add(
            coordinator.token,
            member: 'server-implementer',
            brief: briefOf('S1', 'Name the round'),
          );
          await world.watchWith(implementer, 'unit S1 is yours');
          await handIn(
            world,
            implementer,
            'S1',
            await world.patchWriting(coordinator, {
              'notes.txt': 'first\nS1 round 1\n',
            }),
          );
          await world.watchWith(reviewer, 'unit S1 to review, round 1');
          pageId = (await world.decisions.reviews.openForChat(
            coordinator.chatId,
          )).id!;
          await following(world, pageId);
          await world.units.findings(
            reviewer.token,
            'S1',
            'fix: notes.txt:2 — name its round.',
          );
          await world.endTurn(reviewer);
          String? found() => [
            for (final entry in world.pageThreadOf(
              coordinator,
              'team-payments',
            ))
              if (entry['kind'] == 'finding') entry['id'] as String,
          ].firstOrNull;
          await until(
            () => found() != null,
          );
          finding = found()!;
        });

        test(
          'when you write in the finding\'s thread, '
          'then the write is refused: its thread is its reviewer\'s.',
          () async {
            expect(
              await failureOf(
                () => world.decisions.pages.write(pageId, finding, 'Agreed.'),
              ),
              agentError(
                AgentErrorKind.invalid,
                'team-payments/$finding is a finding of its unit\'s reviewer: '
                'its thread is read-only',
              ),
            );
          },
        );

        group(
          'when its server-implementer hands in S1\'s round 2 and its server-reviewer passes it,',
          () {
            late List<Object?> resolves;

            setUpAll(() async {
              await world.watchWith(implementer, 'unit S1 findings, round 1');
              await handIn(
                world,
                implementer,
                'S1',
                await world.patchWriting(coordinator, {
                  'notes.txt': 'first\nS1 round 2\n',
                }),
              );
              await world.watchWith(reviewer, 'unit S1 to review, round 2');
              await world.units.pass(reviewer.token, 'S1');
              List<Object?> resolved() => [
                for (final entry in world.pageThreadOf(
                  coordinator,
                  'team-payments',
                ))
                  if (entry['kind'] == 'resolve') entry['note'],
              ];
              await until(
                () => resolved().isNotEmpty,
              );
              resolves = resolved();
            });

            test('then the finding\'s thread is resolved.', () {
              expect(resolves, [finding]);
            });
          },
        );
      },
    );

    group(
      'Given Payments\'s team, S1 handed in with a patch writing notes.txt as "first", "S1 round 1", and its review opened from Payments\'s chat,',
      () {
        late UnitWorld world;
        late Teammate coordinator;
        late int pageId;
        late String head;

        setUpAll(() async {
          final team = await teamNamed('Payments', settings: quietTeam);
          final Teammate implementer;
          (:world, :coordinator, :implementer, reviewer: _) = team;
          await world.units.add(
            coordinator.token,
            member: 'server-implementer',
            brief: briefOf('S1', 'Name the round'),
          );
          await world.watchWith(implementer, 'unit S1 is yours');
          await handIn(
            world,
            implementer,
            'S1',
            await world.patchWriting(coordinator, {
              'notes.txt': 'first\nS1 round 1\n',
            }),
          );
          pageId = (await world.decisions.reviews.openForChat(
            coordinator.chatId,
          )).id!;
          final events = await following(world, pageId);
          await until(
            () => unitsOf(events).isNotEmpty,
          );
          head = viewOf(events).units!.single.head;
        });

        group(
          'when you note line 2 of S1\'s notes.txt, "Why this line?", and send your notes,',
          () {
            late List<String> given;

            setUpAll(() async {
              await world.decisions.pages.note(
                pageId,
                version: 0,
                path: 'S1/notes.txt:2',
                element: '',
                text: 'Why this line?',
              );
              await world.decisions.pages.sendNotes(pageId);
              const line = 'team-payments page note n1';
              final watch = await world.watchWith(coordinator, line);
              final at = watch.indexWhere((each) => each.startsWith(line));
              given = watch.sublist(at, at + 2);
            });

            test(
              'then Payments is given it as its page\'s note, with that line\'s text at S1\'s round 1.',
              () {
                expect(given, [
                  'team-payments page note n1 on S1/notes.txt:2 at '
                      '${head.substring(0, 7)} · “Why this line?”',
                  '  2 | S1 round 1',
                ]);
              },
            );
          },
        );
      },
    );

    group(
      'Given Payments\'s team, S1 handed in with a patch writing a.txt as "a" and notes.txt as "first", "S1 round 1", '
      'then S2 with one writing b.txt as "b", and no review of theirs open,',
      () {
        late UnitWorld world;
        late Teammate coordinator;
        late Teammate implementer;
        late Teammate reviewer;

        setUpAll(() async {
          final team = await teamNamed('Payments', settings: quietTeam);
          (:world, :coordinator, :implementer, :reviewer) = team;
          for (final (unit, title) in [('S1', 'Write a'), ('S2', 'Write b')]) {
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              brief: briefOf(unit, title),
            );
          }
          await world.watchWith(implementer, 'unit S1 is yours');
          await handIn(
            world,
            implementer,
            'S1',
            await world.patchWriting(coordinator, {
              'a.txt': 'a\n',
              'notes.txt': 'first\nS1 round 1\n',
            }),
          );
          await world.watchWith(implementer, 'unit S2 is yours');
          await handIn(
            world,
            implementer,
            'S2',
            await world.patchWriting(coordinator, {'b.txt': 'b\n'}),
          );
        });

        test(
          'when the app follows its project\'s work, '
          'then Payments\'s team\'s row holds its face and its members\', S1 and S2, their three files and three lines added, to review.',
          () async {
            final events = await followingWork(
              world.decisions.reviews.work(
                world.chats.agents.chat(coordinator.chatId)!.projectId!,
              ),
            );
            final row = rowsHeld(events)['team:${coordinator.chatId}']!;

            expect(
              [
                row.faces,
                row.units,
                row.files,
                row.added,
                row.removed,
                row.group,
              ],
              [
                [coordinator.chatId, implementer.chatId, reviewer.chatId],
                ['S1', 'S2'],
                3,
                3,
                0,
                ReviewGroup.toReview,
              ],
            );
          },
        );
      },
    );

    group(
      'Given Payments\'s team, S1 handed in with a patch writing lib/hand.dart as "hand" and a new lib/schema.dart headed "GENERATED CODE - DO NOT MODIFY BY HAND", '
      'and no review of theirs open,',
      () {
        late UnitWorld world;
        late Teammate coordinator;

        setUpAll(() async {
          final team = await teamNamed('Payments', settings: quietTeam);
          final Teammate implementer;
          (:world, :coordinator, :implementer, reviewer: _) = team;
          await world.units.add(
            coordinator.token,
            member: 'server-implementer',
            brief: briefOf('S1', 'Add the schema'),
          );
          await world.watchWith(implementer, 'unit S1 is yours');
          await handIn(
            world,
            implementer,
            'S1',
            await world.patchWriting(coordinator, {
              'lib/hand.dart': 'hand\n',
              'lib/schema.dart':
                  '// GENERATED CODE - DO NOT MODIFY BY HAND\ngenerated\n',
            }),
          );
        });

        test(
          'when the app follows its project\'s work, '
          'then Payments\'s team\'s row counts lib/hand.dart alone, its one line added, as S1\'s review would, to review.',
          () async {
            final events = await followingWork(
              world.decisions.reviews.work(
                world.chats.agents.chat(coordinator.chatId)!.projectId!,
              ),
            );
            final row = rowsHeld(events)['team:${coordinator.chatId}']!;

            expect(
              [row.units, row.files, row.added, row.removed, row.group],
              [
                ['S1'],
                1,
                1,
                0,
                ReviewGroup.toReview,
              ],
            );
          },
        );
      },
    );

    group(
      'Given Payments\'s team and Billing\'s, its coordinator in the same folder at the same HEAD, each with its own S1 handed in, '
      'Payments\'s writing one.txt as "one", Billing\'s two.txt as "two" and three.txt as "three", their project\'s work read and left, and no review of theirs open,',
      () {
        late UnitWorld world;
        late Teammate payments;
        late Teammate billing;

        setUpAll(() async {
          final team = await teamNamed('Payments', settings: quietTeam);
          final Teammate implementer;
          (:world, coordinator: payments, :implementer, reviewer: _) = team;
          billing = await coordinatorIn(
            world.chats,
            cwd: world.repositoryOf(payments),
          );
          await world.chats.agents.rename(billing.chatId, 'Billing');
          final billingImplementer = await world.member(
            billing,
            'implementer',
            name: 'server-implementer',
          );
          await world.member(billing, 'reviewer', name: 'server-reviewer');
          for (final (coordinator, member, files) in [
            (payments, implementer, {'one.txt': 'one\n'}),
            (
              billing,
              billingImplementer,
              {'two.txt': 'two\n', 'three.txt': 'three\n'},
            ),
          ]) {
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              brief: briefOf('S1', 'Add the files'),
            );
            await world.watchWith(member, 'unit S1 is yours');
            await handIn(
              world,
              member,
              'S1',
              await world.patchWriting(coordinator, files),
            );
          }
          await world.decisions.reviews
              .work(world.chats.agents.chat(payments.chatId)!.projectId!)
              .takeWhile((event) => event.kind != WorkEventKind.read)
              .toList();
        });

        test(
          'when the app follows its project\'s work again, '
          'then Payments\'s team\'s row counts its one file and line, and Billing\'s its two files and lines.',
          () async {
            final events = await followingWork(
              world.decisions.reviews.work(
                world.chats.agents.chat(payments.chatId)!.projectId!,
              ),
            );
            final rows = rowsHeld(events);
            final (paid, billed) = (
              rows['team:${payments.chatId}']!,
              rows['team:${billing.chatId}']!,
            );

            expect(
              [
                [paid.files, paid.added, paid.removed],
                [billed.files, billed.added, billed.removed],
              ],
              [
                [1, 1, 0],
                [2, 2, 0],
              ],
            );
          },
        );
      },
    );

    group(
      'Given Payments\'s team named in app\'s teams, landing on cloud in the worktree app-cloud beside app, '
      'whose commit "feat: Start the cloud" writes notes.txt as "first", "cloud"; '
      'and S1 handed in with a patch adding "S1 round 1" after cloud\'s line,',
      () {
        late UnitWorld world;
        late Teammate coordinator;

        setUpAll(() async {
          final team = await teamNamed(
            'Payments',
            settings:
                '$quietTeam\n'
                'projects:\n'
                '  app:\n'
                '    branch: main\n'
                '    teams:\n'
                '      Payments: { branch: cloud, worktree: app-cloud }\n',
          );
          final Teammate implementer;
          (:world, :coordinator, :implementer, reviewer: _) = team;
          final repository = world.repositoryOf(coordinator);
          final cloud = '${Directory(repository).parent.path}/app-cloud';
          await world.git(repository, [
            'worktree',
            'add',
            '-q',
            '-b',
            'cloud',
            cloud,
            'main',
          ]);
          await File('$cloud/notes.txt').writeAsString('first\ncloud\n');
          await world.git(cloud, [
            'commit',
            '-q',
            '-am',
            'feat: Start the cloud',
          ]);
          await world.units.add(
            coordinator.token,
            member: 'server-implementer',
            brief: briefOf('S1', 'Name the round'),
          );
          await world.watchWith(implementer, 'unit S1 is yours');
          await handIn(
            world,
            implementer,
            'S1',
            await world.patchAdding(
              coordinator,
              'S1 round 1',
              worktree: cloud,
            ),
          );
        });

        group(
          'when you open its review from Payments\'s chat, and read each file\'s changes and each commit\'s lens as they show,',
          () {
            late ReviewView view;

            setUpAll(() async {
              final pageId = (await world.decisions.reviews.openForChat(
                coordinator.chatId,
              )).id!;
              final events = await following(world, pageId);
              await until(
                () =>
                    unitsOf(events).isNotEmpty &&
                    viewOf(events).commits.any((commit) => commit.folder == ''),
              );
              view = await readWhole(
                world.decisions.reviews,
                pageId,
                viewOf(events),
              );
            });

            test(
              'then Landed since main holds cloud\'s commit, "feat: Start the cloud".',
              () {
                expect(
                  [
                    for (final commit in view.commits)
                      if (commit.folder == '') commit.subject,
                  ],
                  ['feat: Start the cloud'],
                );
              },
            );

            test(
              'then S1 is read at cloud\'s HEAD: its notes.txt adds its line after cloud\'s, as line 3.',
              () {
                expect(
                  [
                    for (final file in view.files)
                      if (file.folder == 'S1')
                        for (final change in file.changes)
                          for (final line in change.lines)
                            if (line.kind == ReviewLineKind.added)
                              '${file.path}:${line.newLine} ${line.text}',
                  ],
                  ['S1/notes.txt:3 S1 round 1'],
                );
              },
            );
          },
        );
      },
    );

    group(
      'Given Payments\'s team, S1 handed in with a patch adding "unit line" after notes.txt\'s "first", '
      'then a commit on main writing notes.txt as "updated first", where S1\'s patch no longer applies,',
      () {
        late UnitWorld world;
        late Teammate coordinator;

        setUpAll(() async {
          final team = await teamNamed('Payments', settings: quietTeam);
          final Teammate implementer;
          final Teammate reviewer;
          (:world, :coordinator, :implementer, :reviewer) = team;
          await world.units.add(
            coordinator.token,
            member: 'server-implementer',
            brief: briefOf('S1', 'Add the unit line'),
          );
          await world.watchWith(implementer, 'unit S1 is yours');
          await handIn(
            world,
            implementer,
            'S1',
            await world.patchAdding(coordinator, 'unit line'),
          );
          await world.watchWith(reviewer, 'unit S1 to review, round 1');
          final repository = world.repositoryOf(coordinator);
          await File('$repository/notes.txt').writeAsString('updated first\n');
          await world.git(repository, [
            'commit',
            '-q',
            '-am',
            'feat: Update first',
          ]);
        });

        group(
          'when you open its review from Payments\'s chat, and read each file\'s changes and each commit\'s lens as they show,',
          () {
            late ReviewView view;

            setUpAll(() async {
              final pageId = (await world.decisions.reviews.openForChat(
                coordinator.chatId,
              )).id!;
              view = await readWhole(
                world.decisions.reviews,
                pageId,
                viewOf(await following(world, pageId)),
              );
            });

            test('then its units are S1 alone, at its round 1.', () {
              expect(
                [for (final unit in view.units!) (unit.name, unit.round)],
                [('S1', 1)],
              );
            });

            test(
              'then S1 is read at the commit it was handed in on: its notes.txt adds "unit line" after "first", as line 2.',
              () {
                expect(
                  [
                    for (final file in view.files)
                      if (file.folder == 'S1')
                        for (final change in file.changes)
                          for (final line in change.lines)
                            if (line.kind == ReviewLineKind.added)
                              '${file.path}:${line.newLine} ${line.text}',
                  ],
                  ['S1/notes.txt:2 unit line'],
                );
              },
            );
          },
        );
      },
    );

    group(
      'Given Payments\'s team, S1\'s round 1, writing notes.txt as "first", "round 1", given findings on notes.txt:2, '
      'and its round 2, writing it as "first", "round 2", handed in, with no review of theirs opened yet,',
      () {
        late UnitWorld world;
        late Teammate coordinator;

        setUpAll(() async {
          final team = await teamNamed('Payments', settings: quietTeam);
          final Teammate implementer;
          final Teammate reviewer;
          (:world, :coordinator, :implementer, :reviewer) = team;
          await world.units.add(
            coordinator.token,
            member: 'server-implementer',
            brief: briefOf('S1', 'Name the round'),
          );
          await world.watchWith(implementer, 'unit S1 is yours');
          await handIn(
            world,
            implementer,
            'S1',
            await world.patchWriting(coordinator, {
              'notes.txt': 'first\nround 1\n',
            }),
          );
          await world.watchWith(reviewer, 'unit S1 to review, round 1');
          await world.units.findings(
            reviewer.token,
            'S1',
            'fix: notes.txt:2 — name its round.',
          );
          await world.endTurn(reviewer);
          await world.watchWith(implementer, 'unit S1 findings, round 1');
          await handIn(
            world,
            implementer,
            'S1',
            await world.patchWriting(coordinator, {
              'notes.txt': 'first\nround 2\n',
            }),
          );
          await world.watchWith(reviewer, 'unit S1 to review, round 2');
        });

        group('when you open its review from Payments\'s chat,', () {
          late ReviewView view;
          late List<Map<String, Object?>> thread;

          setUpAll(() async {
            final pageId = (await world.decisions.reviews.openForChat(
              coordinator.chatId,
            )).id!;
            view = viewOf(await following(world, pageId));
            thread = world.pageThreadOf(coordinator, 'team-payments');
          });

          test('then it reads S1 at its round 2.', () {
            expect(
              [for (final unit in view.units!) (unit.name, unit.round)],
              [('S1', 2)],
            );
          });

          test(
            'then its thread holds round 1\'s finding, open, on line 2 of S1\'s notes.txt as round 1 has it, "round 1".',
            () {
              final resolved = {
                for (final entry in thread)
                  if (entry['kind'] == 'resolve') entry['note'],
              };

              expect(
                [
                  for (final entry in thread)
                    if (entry['kind'] == 'finding')
                      (
                        entry['path'],
                        entry['element'],
                        entry['round'],
                        resolved.contains(entry['id']),
                      ),
                ],
                [('S1/notes.txt:2', 'round 1', 1, false)],
              );
            },
          );
        });
      },
    );

    group(
      'Given Payments\'s team, S1 handed in with a patch writing Dockerfile as "FROM scratch" and notes.txt as "first", "image", '
      'and its server-reviewer\'s findings naming Dockerfile:1, then notes.txt:2,',
      () {
        late UnitWorld world;
        late Teammate coordinator;

        setUpAll(() async {
          final team = await teamNamed('Payments', settings: quietTeam);
          final Teammate implementer;
          final Teammate reviewer;
          (:world, :coordinator, :implementer, :reviewer) = team;
          await world.units.add(
            coordinator.token,
            member: 'server-implementer',
            brief: briefOf('S1', 'Build the image'),
          );
          await world.watchWith(implementer, 'unit S1 is yours');
          await handIn(
            world,
            implementer,
            'S1',
            await world.patchWriting(coordinator, {
              'Dockerfile': 'FROM scratch\n',
              'notes.txt': 'first\nimage\n',
            }),
          );
          await world.watchWith(reviewer, 'unit S1 to review, round 1');
          await world.units.findings(
            reviewer.token,
            'S1',
            'fix: Dockerfile:1 — start from a base.\n'
                'fix: notes.txt:2 — name the image.',
          );
        });

        test(
          'when you open its review from Payments\'s chat, '
          'then its thread holds a finding on each, S1\'s Dockerfile:1, then its notes.txt:2, with their lines.',
          () async {
            final pageId = (await world.decisions.reviews.openForChat(
              coordinator.chatId,
            )).id!;
            await following(world, pageId);

            expect(
              [
                for (final entry in world.pageThreadOf(
                  coordinator,
                  'team-payments',
                ))
                  if (entry['kind'] == 'finding')
                    (entry['path'], entry['element']),
              ],
              [
                ('S1/Dockerfile:1', 'FROM scratch'),
                ('S1/notes.txt:2', 'image'),
              ],
            );
          },
        );
      },
    );

    group(
      'Given Payments\'s team, its decisions\' git able to hold a read, S1 handed in with a patch writing notes.txt as "first", "S1 round 1" and a.txt as "a", '
      'and its review opened from Payments\'s chat, a device following it,',
      () {
        late UnitWorld world;
        late Teammate coordinator;
        late Teammate reviewer;
        late HeldGit git;
        late int pageId;
        late String head;

        setUpAll(() async {
          git = await HeldGit.make();
          final team = await teamNamed(
            'Payments',
            settings: quietTeam,
            git: git,
          );
          final Teammate implementer;
          (:world, :coordinator, :implementer, :reviewer) = team;
          await world.units.add(
            coordinator.token,
            member: 'server-implementer',
            brief: briefOf('S1', 'Name the round'),
          );
          await world.watchWith(implementer, 'unit S1 is yours');
          await handIn(
            world,
            implementer,
            'S1',
            await world.patchWriting(coordinator, {
              'a.txt': 'a\n',
              'notes.txt': 'first\nS1 round 1\n',
            }),
          );
          await world.watchWith(reviewer, 'unit S1 to review, round 1');
          pageId = (await world.decisions.reviews.openForChat(
            coordinator.chatId,
          )).id!;
          head = viewOf(await following(world, pageId)).units!.single.head;
        });

        group(
          'when its server-reviewer gives findings on notes.txt:2, then a.txt:1, the server stops as the read of a.txt for the second waits, the first written, '
          'and it comes back, a device following the review again,',
          () {
            late List<Object?> paths;

            setUpAll(() async {
              await git.hold(head, 'a.txt');
              await world.units.findings(
                reviewer.token,
                'S1',
                'fix: notes.txt:2 — name its round.\n'
                    'fix: a.txt:1 — say more.',
              );
              await until(() => git.held);
              await world.restart();
              await following(world, pageId);
              paths = [
                for (final entry in world.pageThreadOf(
                  coordinator,
                  'team-payments',
                ))
                  if (entry['kind'] == 'finding') entry['path'],
              ];
            });

            test(
              'then the review\'s thread holds each finding once, notes.txt:2\'s, then a.txt:1\'s.',
              () {
                expect(paths, ['S1/notes.txt:2', 'S1/a.txt:1']);
              },
            );
          },
        );
      },
    );

    group(
      'Given Payments\'s team, S1 handed in with a patch adding "base round 1" to notes.txt, then S2, built over S1, with one adding "dependent" after it; '
      'S1 given findings, and its round 2, adding "base round 2" instead, handed in, with no review of theirs opened yet,',
      () {
        late UnitWorld world;
        late Teammate coordinator;

        setUpAll(() async {
          final team = await teamNamed('Payments', settings: quietTeam);
          final Teammate implementer;
          final Teammate reviewer;
          (:world, :coordinator, :implementer, :reviewer) = team;
          await world.units.add(
            coordinator.token,
            member: 'server-implementer',
            brief: briefOf('S1', 'Lay the base'),
          );
          await world.units.add(
            coordinator.token,
            member: 'server-implementer',
            brief: briefOf('S2', 'Build on it'),
            over: 'S1',
          );
          await world.watchWith(implementer, 'unit S1 is yours');
          await handIn(
            world,
            implementer,
            'S1',
            await world.patchAdding(coordinator, 'base round 1'),
          );
          await world.watchWith(implementer, 'unit S2 is yours');
          await handIn(
            world,
            implementer,
            'S2',
            await world.patchAdding(
              coordinator,
              'dependent',
              over: ['base round 1'],
            ),
          );
          await world.watchWith(reviewer, 'unit S1 to review, round 1');
          await world.units.findings(
            reviewer.token,
            'S1',
            'fix: notes.txt:2 — name the base\'s round.',
          );
          await world.endTurn(reviewer);
          await world.watchWith(implementer, 'unit S1 findings, round 1');
          await handIn(
            world,
            implementer,
            'S1',
            await world.patchAdding(coordinator, 'base round 2'),
          );
        });

        group(
          'when you open its review from Payments\'s chat, and read each file\'s changes and each commit\'s lens as they show,',
          () {
            late ReviewView view;

            setUpAll(() async {
              final pageId = (await world.decisions.reviews.openForChat(
                coordinator.chatId,
              )).id!;
              view = await readWhole(
                world.decisions.reviews,
                pageId,
                viewOf(await following(world, pageId)),
              );
            });

            test(
              'then its units are S1 at its round 2, and S2 at its round 1.',
              () {
                expect(
                  [for (final unit in view.units!) (unit.name, unit.round)],
                  [('S1', 2), ('S2', 1)],
                );
              },
            );

            test(
              'then S2 is read over S1\'s round 1, which it was handed in over: it adds "dependent".',
              () {
                expect(
                  [
                    for (final file in view.files)
                      if (file.folder == 'S2')
                        for (final change in file.changes)
                          for (final line in change.lines)
                            if (line.kind == ReviewLineKind.added) line.text,
                  ],
                  ['dependent'],
                );
              },
            );
          },
        );
      },
    );

    group(
      'Given Payments\'s team, S1 handed in with a patch writing a.txt as "a", and Payments running `ruddr review open`, which opens their review,',
      () {
        late UnitWorld world;
        late Teammate coordinator;

        setUpAll(() async {
          final team = await teamNamed('Payments', settings: quietTeam);
          final Teammate implementer;
          (:world, :coordinator, :implementer, reviewer: _) = team;
          await world.units.add(
            coordinator.token,
            member: 'server-implementer',
            brief: briefOf('S1', 'Write a'),
          );
          await world.watchWith(implementer, 'unit S1 is yours');
          await handIn(
            world,
            implementer,
            'S1',
            await world.patchWriting(coordinator, {'a.txt': 'a\n'}),
          );
          await world.decisions.reviews.openFor(coordinator.token, null);
        });

        test(
          'when the app follows its project\'s work, '
          'then Payments\'s team\'s row waits on you, and says so as Payments asked.',
          () async {
            final events = await followingWork(
              world.decisions.reviews.work(
                world.chats.agents.chat(coordinator.chatId)!.projectId!,
              ),
            );
            final row = rowsHeld(events)['team:${coordinator.chatId}']!;

            expect(
              [row.group, row.waits],
              [ReviewGroup.waitingOnYou, WorkWaits.ask],
            );
          },
        );
      },
    );

    group(
      'Given Payments\'s team, its server-implementer\'s S1 handed in with a patch writing notes.txt as "first", "S1 round 1", .gitignore as ".dart_tool/", pkg/pubspec.yaml as "name: pkg" and pkg/lib/a.dart as "int a() => 1;", '
      'its review reading .dart files in a language whose configuring command, at pkg, writes pkg/.dart_tool/package_config.json, rewrites notes.txt and pkg/lib/a.dart, removes pkg/pubspec.yaml and makes pkg/made.txt,',
      () {
        late UnitWorld world;
        late Teammate coordinator;

        setUpAll(() async {
          final team = await teamNamed(
            'Payments',
            settings: quietTeam,
            languages: const Languages([
              Language(
                id: 'dart',
                extensions: ['.dart'],
                command: ['sh', '-c', 'exit 1'],
                configuring: Configuring(
                  root: 'pubspec.yaml',
                  writes: '.dart_tool/package_config.json',
                  arguments: [
                    '-c',
                    'mkdir -p .dart_tool && '
                        'echo {} > .dart_tool/package_config.json && '
                        'echo rewritten > ../notes.txt && '
                        'echo rewritten > lib/a.dart && '
                        'rm pubspec.yaml && echo made > made.txt',
                  ],
                ),
              ),
            ]),
          );
          final Teammate implementer;
          (:world, :coordinator, :implementer, reviewer: _) = team;
          await world.units.add(
            coordinator.token,
            member: 'server-implementer',
            brief: briefOf('S1', 'Write a'),
          );
          await world.watchWith(implementer, 'unit S1 is yours');
          await handIn(
            world,
            implementer,
            'S1',
            await world.patchWriting(coordinator, {
              'notes.txt': 'first\nS1 round 1\n',
              '.gitignore': '.dart_tool/\n',
              'pkg/pubspec.yaml': 'name: pkg\n',
              'pkg/lib/a.dart': 'int a() => 1;\n',
            }),
          );
        });

        group('when its review is opened from Payments\'s chat,', () {
          late String status;
          late Map<String, String?> files;

          setUpAll(() async {
            final pageId = (await world.decisions.reviews.openForChat(
              coordinator.chatId,
            )).id!;
            final events = await following(world, pageId);
            await until(
              () => viewOf(events).files.length == 4,
            );
            final worktree =
                '${world.repositoryOf(coordinator)}/.ruddr/team-$pageId-s1';
            status = (await Process.run('git', [
              'status',
              '--porcelain',
              '--untracked-files=all',
            ], workingDirectory: worktree)).stdout.toString();
            files = {
              for (final path in [
                'notes.txt',
                'pkg/pubspec.yaml',
                'pkg/lib/a.dart',
                'pkg/made.txt',
                'pkg/.dart_tool/package_config.json',
              ])
                path: File('$worktree/$path').existsSync()
                    ? File('$worktree/$path').readAsStringSync()
                    : null,
            };
          });

          test(
            'then S1\'s worktree holds what its patch wrote, as it wrote it, and nothing its command made but its configuration.',
            () {
              expect(
                status,
                ' M notes.txt\n'
                '?? .gitignore\n'
                '?? pkg/lib/a.dart\n'
                '?? pkg/pubspec.yaml\n',
              );
              expect(files, {
                'notes.txt': 'first\nS1 round 1\n',
                'pkg/pubspec.yaml': 'name: pkg\n',
                'pkg/lib/a.dart': 'int a() => 1;\n',
                'pkg/made.txt': null,
                'pkg/.dart_tool/package_config.json': '{}\n',
              });
            },
          );
        });
      },
    );

    group(
      'Given Payments\'s team, its server-implementer\'s S1 handed in with a patch writing lib/a.sled, whose "brake" returns 1, and notes.txt as "first", "S1 round 1", then its S2 with one writing lib/b.sled, whose "slow" returns 2, '
      'and their review read in sled, served by the fake server, which writes each call on a document to its log, opened from Payments\'s chat, a device following it, and both files\' code read as it shows them,',
      () {
        late UnitWorld world;
        late Teammate coordinator;
        late Teammate implementer;
        late Teammate reviewer;
        late String log;
        late int pageId;
        late List<ReviewEvent> events;
        const aSled = 'fn brake(speed) {\n  return 1\n}\n';

        /// How many times the fake server was asked the tokens of the file
        /// at [path] in unit [unit]'s worktree.
        int tokensAsked(String unit, String path) => serverLines(log)
            .where(
              (line) =>
                  line.startsWith('asked ') &&
                  line.contains(' textDocument/semanticTokens/full ') &&
                  line.endsWith('/.ruddr/team-$pageId-$unit/$path'),
            )
            .length;

        setUpAll(() async {
          final scratch = await Directory.systemTemp.createTemp('sled.');
          addTearDown(() => scratch.delete(recursive: true));
          log = '${scratch.path}/server.log';
          final team = await teamNamed(
            'Payments',
            settings: quietTeam,
            languages: Languages([sledLanguage(log, logAsks: true)]),
          );
          (:world, :coordinator, :implementer, :reviewer) = team;
          RuddrServices.decisions = world.decisions;
          addTearDown(() => RuddrServices.decisions = null);
          await world.units.add(
            coordinator.token,
            member: 'server-implementer',
            brief: briefOf('S1', 'Write a'),
          );
          await world.units.add(
            coordinator.token,
            member: 'server-implementer',
            brief: briefOf('S2', 'Write b'),
          );
          await world.watchWith(implementer, 'unit S1 is yours');
          await handIn(
            world,
            implementer,
            'S1',
            await world.patchWriting(coordinator, {
              'lib/a.sled': aSled,
              'notes.txt': 'first\nS1 round 1\n',
            }),
          );
          await world.watchWith(implementer, 'unit S2 is yours');
          await handIn(
            world,
            implementer,
            'S2',
            await world.patchWriting(coordinator, {
              'lib/b.sled': 'fn slow(grip) {\n  return 2\n}\n',
            }),
          );
          pageId = (await endpoints.reviews.open(
            asOwner(sessionBuilder),
            coordinator.chatId,
          )).id!;
          events = [];
          final watch = endpoints.reviews
              .get(asOwner(sessionBuilder), pageId, true)
              .listen(events.add);
          addTearDown(watch.cancel);
          await until(
            () => events.isNotEmpty && viewOf(events).files.length == 3,
          );
          for (final path in ['S1/lib/a.sled', 'S2/lib/b.sled']) {
            await endpoints.reviews.code(asOwner(sessionBuilder), pageId, path);
          }
        });

        group(
          'when S1 is given findings, its round 2, writing notes.txt as "first", "S1 round 2" and lib/a.sled as before, is handed in, the device is told it, and shows both files again,',
          () {
            late ({int a, int b}) before;
            late ({int a, int b}) after;
            late List<bool> coded;

            setUpAll(() async {
              before = (
                a: tokensAsked('s1', 'lib/a.sled'),
                b: tokensAsked('s2', 'lib/b.sled'),
              );
              await world.watchWith(reviewer, 'unit S1 to review, round 1');
              await world.units.findings(
                reviewer.token,
                'S1',
                'fix: notes.txt:2 — name its round.',
              );
              await world.endTurn(reviewer);
              await world.watchWith(implementer, 'unit S1 findings, round 1');
              await handIn(
                world,
                implementer,
                'S1',
                await world.patchWriting(coordinator, {
                  'lib/a.sled': aSled,
                  'notes.txt': 'first\nS1 round 2\n',
                }),
              );
              await until(
                () => unitsOf(events).contains(('S1', 2)),
              );
              coded = [
                for (final path in ['S1/lib/a.sled', 'S2/lib/b.sled'])
                  await endpoints.reviews.code(
                        asOwner(sessionBuilder),
                        pageId,
                        path,
                      ) !=
                      null,
              ];
              after = (
                a: tokensAsked('s1', 'lib/a.sled'),
                b: tokensAsked('s2', 'lib/b.sled'),
              );
            });

            test('then both files\' code comes.', () {
              expect(coded, [true, true]);
            });

            test(
              'then S1\'s lib/a.sled is read by its server again, S1\'s folder having moved, though its text is the same.',
              () {
                expect(after.a - before.a, 1);
              },
            );

            test(
              'then S2\'s lib/b.sled comes from what was kept, its folder not having moved.',
              () {
                expect(after.b - before.b, 0);
              },
            );
          },
        );
      },
    );
    group(
      'Given Payments\'s team, lib/brakes.sled of 45 lines on main, projects making its line 20 "brake(20)", '
      'and S1 handed in making its line 40 "brake(40)" and passed, and their review followed, sled served by the fake server,',
      () {
        late UnitWorld world;
        late int pageId;
        late List<ReviewEvent> events;
        late String main;
        late String projects;

        setUpAll(() async {
          final Page page;
          final String repository;
          (
            :world,
            coordinator: _,
            :repository,
            :page,
            :events,
          ) = await sledTeam(
            main: {'lib/brakes.sled': numberedLines(45)},
            head: {
              'lib/brakes.sled': numberedLines(45, replaced: {20: 'brake(20)'}),
            },
            units: [
              (
                unit: 'S1',
                title: 'Brake at 40',
                patch: {
                  'lib/brakes.sled': numberedLines(
                    45,
                    replaced: {20: 'brake(20)', 40: 'brake(40)'},
                  ),
                },
                findings: null,
              ),
            ],
          );
          pageId = page.id!;
          main = await gitIn(repository, ['rev-parse', 'main']);
          projects = await gitIn(repository, ['rev-parse', 'projects']);
        });

        group(
          'when the app reads the list and shows the team\'s lib/brakes.sled and S1\'s with each base read for a tip,',
          () {
            late ReviewView view;
            late ReviewCode? team;
            late ReviewCode? unit;

            setUpAll(() async {
              view = viewOf(events);
              await readAtBase(world, pageId, 'lib/brakes.sled');
              await readAtBase(world, pageId, 'S1/lib/brakes.sled');
              team = await world.decisions.reviews.code(
                pageId,
                'lib/brakes.sled',
              );
              unit = await world.decisions.reviews.code(
                pageId,
                'S1/lib/brakes.sled',
              );
            });

            test(
              'then the list has the team file\'s change counts before its lines (S410).',
              () {
                final change = view.files
                    .singleWhere((file) => file.path == 'lib/brakes.sled')
                    .changes
                    .single;

                expect(
                  (
                    change.oldStart,
                    change.oldCount,
                    change.newStart,
                    change.newCount,
                  ),
                  (17, 7, 17, 7),
                );
                expect(change.lines, isEmpty);
              },
            );

            test(
              'then the list has S1\'s file change counts before its lines (S410).',
              () {
                final change = view.files
                    .singleWhere((file) => file.path == 'S1/lib/brakes.sled')
                    .changes
                    .single;

                expect(
                  (
                    change.oldStart,
                    change.oldCount,
                    change.newStart,
                    change.newCount,
                  ),
                  (37, 7, 37, 7),
                );
                expect(change.lines, isEmpty);
              },
            );

            test(
              'then the team file is read at main and at projects (S410).',
              () {
                expect((team?.base, team?.head), (main, projects));
              },
            );

            test(
              'then S1\'s file is read at projects and at its patch (S410).',
              () {
                final s1 = view.folders!.singleWhere(
                  (folder) => folder.key == 'S1',
                );

                expect((unit?.base, unit?.head), (projects, s1.head));
              },
            );

            Set<int> linesOf(List<ReviewToken> tokens) => {
              for (final token in tokens) token.line,
            };

            List<(int, int, ReviewTokenKind)> coloursOn(
              List<ReviewToken> tokens,
              int line,
            ) => [
              for (final token in tokens)
                if (token.line == line) (token.start, token.length, token.kind),
            ];

            test(
              'then every line of the team file is coloured at both ends, line 20 calling "brake" at projects (S410).',
              () {
                final code = team!;
                final everyLine = {for (var line = 1; line <= 45; line++) line};

                expect(
                  [linesOf(code.oldTokens), linesOf(code.newTokens)],
                  [everyLine, everyLine],
                );
                expect(coloursOn(code.oldTokens, 20), [
                  (0, 4, ReviewTokenKind.variable),
                  (5, 2, ReviewTokenKind.number),
                ]);
                expect(coloursOn(code.newTokens, 20), [
                  (0, 5, ReviewTokenKind.method),
                  (6, 2, ReviewTokenKind.number),
                ]);
              },
            );

            test(
              'then every line of S1\'s file is coloured at both ends, line 40 calling "brake" at the patch (S410).',
              () {
                final code = unit!;
                final everyLine = {for (var line = 1; line <= 45; line++) line};

                expect(
                  [linesOf(code.oldTokens), linesOf(code.newTokens)],
                  [everyLine, everyLine],
                );
                expect(coloursOn(code.oldTokens, 40), [
                  (0, 4, ReviewTokenKind.variable),
                  (5, 2, ReviewTokenKind.number),
                ]);
                expect(coloursOn(code.newTokens, 40), [
                  (0, 5, ReviewTokenKind.method),
                  (6, 2, ReviewTokenKind.number),
                ]);
              },
            );
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
