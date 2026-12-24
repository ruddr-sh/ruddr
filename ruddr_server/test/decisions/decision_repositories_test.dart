import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/team/worktrees.dart';
import 'package:test/test.dart';

import '../chats/support/chat_world.dart' show scratchGit;
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../reviews/support/review_repos.dart' show gitIn;
import '../support/file_watchers.dart';
import '../team/support/team_support.dart';
import 'support/decision_world.dart';

/// Where the landing opens: options A, the recommendation, and B.
const landing =
    '# Where does the landing open?\n'
    '## A. On the app {rec}\n'
    '## B. On the prices';

/// What the landing's button says: options A, the recommendation, and B.
const button =
    "# What does the landing's button say?\n"
    '## A. Get atlas {rec}\n'
    '## B. Try it';

/// A decision's commits may be of another repository than its project's
/// (S702): each belongs to the first that holds it, the project's, that of
/// the folder its link ran in, or one a chat of the project runs in; its
/// words come from there, and the decision is built once it's on that one's
/// main. The projects are made up.
void main() {
  withServerpod(
    'A decision built in another repository',
    (sessionBuilder, _) {
      /// The changes in [events], after the snapshot, each as its row's
      /// code and state (mechanics only).
      List<(String?, DecisionState?)> changesIn(List<DecisionEvent> events) => [
        for (final event in events.skip(1))
          (event.decision?.code, event.decision?.state),
      ];

      /// The commits of [caller]'s only decision as the app gets them, each
      /// with its subject (mechanics only).
      Future<List<(String, String?)>> commitsOf(
        DecisionWorld world,
        Teammate caller,
      ) async {
        final events = await world.viewing(
          (await world.rowsOf(caller)).single.id!,
        );
        return [
          for (final commit in events.first.version!.commits!)
            (commit.sha, commit.subject),
        ];
      }

      group(
        'Given web/p1 in the git repository "atlas", settled on A, and a commit "Open on the app" on main of the repository "site", where no chat runs,',
        () {
          late DecisionWorld world;
          late Teammate coordinator;
          late String site;
          late String opened;

          setUpAll(() async {
            world = await DecisionWorld.start(sessionBuilder);
            coordinator = await world.coordinatorInRepository(
              await gitRepository(name: 'atlas'),
            );
            await world.settledOnA(coordinator, 'web', landing);
            site = await gitRepository(name: 'site');
            opened = await commitIn(site, 'Open on the app', branch: 'main');
          });

          group('when its coordinator links that commit from site,', () {
            late String line;

            setUpAll(() async {
              line = await world.decisions.link(
                coordinator.token,
                'web/p1',
                [opened],
                folder: site,
              );
            });

            test('then it prints "web/p1 · built · 1 commit".', () {
              expect(line, 'web/p1 · built · 1 commit');
            });

            test('then its commit reads "Open on the app".', () async {
              expect(await commitsOf(world, coordinator), [
                (opened, 'Open on the app'),
              ]);
            });
          });
        },
      );

      group(
        'Given web/p1 in the git repository "atlas", settled on A and linked from the repository "site", where no chat runs, to its commit "Open on the app" on the branch "landing", not on main, '
        'and the server started again, the app watching the decisions,',
        () {
          late String site;
          late List<DecisionEvent> events;

          setUpAll(() async {
            final world = await DecisionWorld.start(sessionBuilder);
            final coordinator = await world.coordinatorInRepository(
              await gitRepository(name: 'atlas'),
            );
            await world.settledOnA(coordinator, 'web', landing);
            site = await gitRepository(name: 'site');
            await world.decisions.link(
              coordinator.token,
              'web/p1',
              [await commitIn(site, 'Open on the app', branch: 'landing')],
              folder: site,
            );
            await world.restart();
            events = await world.watching();
          });

          test(
            'when "landing" lands on site\'s main, '
            'then the app is told its row, built, with no read of it.',
            () async {
              await landIn(site, 'landing');
              await until(() => events.length > 1, what: 'the row told');

              expect(changesIn(events), [('p1', DecisionState.built)]);
            },
          );
        },
      );

      group(
        'Given web/p1 in the git repository "atlas", settled on A, its coordinator\'s member running in the repository "site", '
        'and a commit "Open on the app" there on the branch "landing", not on main,',
        () {
          late DecisionWorld world;
          late Teammate coordinator;
          late String atlas;
          late String site;
          late String opened;

          setUp(() async {
            world = await DecisionWorld.start(sessionBuilder);
            atlas = await gitRepository(name: 'atlas');
            coordinator = await world.coordinatorInRepository(atlas);
            await world.settledOnA(coordinator, 'web', landing);
            site = await gitRepository(name: 'site');
            await world.memberIn(coordinator, site, name: 'site-builder');
            opened = await commitIn(site, 'Open on the app', branch: 'landing');
          });

          test(
            'when its coordinator links that commit from atlas, '
            'then it prints "web/p1 · settled on A · 1 commit, none on main yet".',
            () async {
              final line = await world.decisions.link(
                coordinator.token,
                'web/p1',
                [opened],
                folder: atlas,
              );

              expect(
                line,
                'web/p1 · settled on A · 1 commit, none on main yet',
              );
            },
          );

          test(
            'when its coordinator links that commit from atlas, and "landing" lands on site\'s main, '
            'then the app is told its row, built, with no read of it.',
            () async {
              await world.decisions.link(
                coordinator.token,
                'web/p1',
                [opened],
                folder: atlas,
              );
              final events = await world.watching();
              await landIn(site, 'landing');
              await until(() => events.length > 1, what: 'the row told');

              expect(changesIn(events), [('p1', DecisionState.built)]);
            },
          );

          test(
            'when its coordinator links "deadbee", a commit of neither, '
            'then it is refused as invalid, naming each looked in.',
            () async {
              final failure = await failureOf(
                () => world.decisions.link(
                  coordinator.token,
                  'web/p1',
                  ['deadbee'],
                  folder: atlas,
                ),
              );

              expect(
                failure,
                agentError(
                  AgentErrorKind.invalid,
                  'no commit deadbee in the project\'s repository, nor in site',
                ),
              );
            },
          );
        },
      );

      group(
        'Given web/p1 in the git repository "atlas", settled on A, and a commit "Open on the app" on the branch "landing" of the repository "site", not on main, made in its worktree,',
        () {
          late DecisionWorld world;
          late Teammate coordinator;
          late String site;
          late String worktree;
          late String opened;

          setUpAll(() async {
            world = await DecisionWorld.start(sessionBuilder);
            coordinator = await world.coordinatorInRepository(
              await gitRepository(name: 'atlas'),
            );
            await world.settledOnA(coordinator, 'web', landing);
            site = await gitRepository(name: 'site');
            worktree = await Worktrees(
              environment: scratchGit,
            ).add(site, 'landing');
            opened = await commitIn(
              worktree,
              'Open on the app',
              branch: 'landing',
            );
          });

          group(
            'when its coordinator links that commit from that worktree, the worktree goes, and "landing" lands on site\'s main,',
            () {
              late List<DecisionEvent> events;

              setUpAll(() async {
                await world.decisions.link(
                  coordinator.token,
                  'web/p1',
                  [opened],
                  folder: worktree,
                );
                events = await world.watching();
                await gitIn(site, ['worktree', 'remove', worktree]);
                await landIn(site, 'landing');
                await until(() => events.length > 1, what: 'the row told');
              });

              test('then the app is told its row, built.', () {
                expect(changesIn(events), [('p1', DecisionState.built)]);
              });
            },
          );
        },
      );

      group(
        'Given web/p1 in the git repository "atlas", settled on A, and a commit "Open on the app" on atlas\'s branch "landing", not on its main, that its clone "site" has on main,',
        () {
          late DecisionWorld world;
          late Teammate coordinator;
          late String site;
          late String opened;

          setUpAll(() async {
            world = await DecisionWorld.start(sessionBuilder);
            final atlas = await gitRepository(name: 'atlas');
            coordinator = await world.coordinatorInRepository(atlas);
            await world.settledOnA(coordinator, 'web', landing);
            opened = await commitIn(
              atlas,
              'Open on the app',
              branch: 'landing',
            );
            site = await gitClone(atlas, name: 'site');
            await gitIn(site, ['checkout', '-q', '-B', 'main', opened]);
          });

          test(
            'when its coordinator links that commit from site, '
            'then it is atlas\'s, none on main yet: the project\'s own comes first.',
            () async {
              final line = await world.decisions.link(
                coordinator.token,
                'web/p1',
                [opened],
                folder: site,
              );

              expect(
                line,
                'web/p1 · settled on A · 1 commit, none on main yet',
              );
            },
          );
        },
      );

      group(
        'Given web/p1 in the project "atlas", in no git repository, settled on A, and a commit "Open on the app" on main of the repository "site",',
        () {
          late DecisionWorld world;
          late Teammate coordinator;
          late String site;
          late String opened;

          setUpAll(() async {
            world = await DecisionWorld.start(sessionBuilder);
            coordinator = await world.coordinatorOf('atlas');
            await world.settledOnA(coordinator, 'web', landing);
            site = await gitRepository(name: 'site');
            opened = await commitIn(site, 'Open on the app', branch: 'main');
          });

          test(
            'when its coordinator links that commit from site, '
            'then it prints "web/p1 · built · 1 commit".',
            () async {
              final line = await world.decisions.link(
                coordinator.token,
                'web/p1',
                [opened],
                folder: site,
              );

              expect(line, 'web/p1 · built · 1 commit');
            },
          );
        },
      );

      group(
        'Given web/p1 in the git repository "atlas", settled on A, linked in one call to "Draw the card" on atlas\'s branch "card", then to "Open on the app" and "Name the button" on the branch "landing" of the repository "site", then to "Fold the card" on "card", none on main,',
        () {
          late DecisionWorld world;
          late Teammate coordinator;
          late List<String> linked;

          setUpAll(() async {
            world = await DecisionWorld.start(sessionBuilder);
            final atlas = await gitRepository(name: 'atlas');
            coordinator = await world.coordinatorInRepository(atlas);
            await world.settledOnA(coordinator, 'web', landing);
            final site = await gitRepository(name: 'site');
            linked = [
              await commitIn(atlas, 'Draw the card', branch: 'card'),
              await commitIn(site, 'Open on the app', branch: 'landing'),
              await commitIn(site, 'Name the button', branch: 'landing'),
              await commitIn(atlas, 'Fold the card', branch: 'card'),
            ];
            await world.decisions.link(
              coordinator.token,
              'web/p1',
              linked,
              folder: site,
            );
          });

          test(
            'when the app gets it, '
            'then each commit reads as its own repository has it, in the order they were linked.',
            () async {
              expect(await commitsOf(world, coordinator), [
                (linked[0], 'Draw the card'),
                (linked[1], 'Open on the app'),
                (linked[2], 'Name the button'),
                (linked[3], 'Fold the card'),
              ]);
            },
          );
        },
      );

      group(
        'Given, in the git repository "atlas", web/p1 settled on A and linked to "Open on the app" on the branch "landing" of the repository "site", and web/p2 settled on A and linked to "Name the button" on atlas\'s branch "button", neither on main, '
        'and site gone, and the server started again,',
        () {
          late DecisionWorld world;
          late Teammate coordinator;
          late String atlas;
          late String opened;
          late List<DecisionEvent> events;

          setUpAll(() async {
            world = await DecisionWorld.start(sessionBuilder);
            atlas = await gitRepository(name: 'atlas');
            coordinator = await world.coordinatorInRepository(atlas);
            await world.settledOnA(coordinator, 'web', landing);
            await world.settledOnA(coordinator, 'web', button);
            final site = await gitRepository(name: 'site');
            opened = await commitIn(site, 'Open on the app', branch: 'landing');
            await world.decisions.link(
              coordinator.token,
              'web/p1',
              [opened],
              folder: site,
            );
            await world.decisions.link(
              coordinator.token,
              'web/p2',
              [await commitIn(atlas, 'Name the button', branch: 'button')],
              folder: atlas,
            );
            await Directory(site).delete(recursive: true);
            await world.restart();
            events = await world.watching();
          });

          group('when "button" lands on atlas\'s main,', () {
            setUpAll(() async {
              await landIn(atlas, 'button');
              await until(() => events.length > 1, what: 'the row told');
            });

            test('then the app is told web/p2\'s row, built, alone.', () {
              expect(changesIn(events), [('p2', DecisionState.built)]);
            });

            test('then web/p1\'s commit reads its sha alone.', () async {
              final first = (await world.rowsOf(coordinator)).first;
              final view = (await world.viewing(first.id!)).first;

              expect(
                [
                  for (final commit in view.version!.commits!)
                    (commit.sha, commit.subject),
                ],
                [(opened, null)],
              );
            });
          });
        },
      );

      group(
        'Given web/p1 in the git repository "atlas", settled on A and linked at 15:10, as atlas\'s own, to "Open on the app" on its branch "landing", '
        'and since then a member of its coordinator\'s running in atlas\'s clone "site", which has that commit on main,',
        () {
          late DecisionWorld world;
          late Teammate coordinator;
          final linkedAt = DateTime.utc(2026, 12, 24, 15, 10);

          setUpAll(() async {
            var now = linkedAt;
            world = await DecisionWorld.start(sessionBuilder, now: () => now);
            final atlas = await gitRepository(name: 'atlas');
            coordinator = await world.coordinatorInRepository(atlas);
            await world.settledOnA(coordinator, 'web', landing);
            final opened = await commitIn(
              atlas,
              'Open on the app',
              branch: 'landing',
            );
            await world.decisions.link(coordinator.token, 'web/p1', [opened]);
            now = linkedAt.add(const Duration(hours: 1));
            final site = await gitClone(atlas, name: 'site');
            await gitIn(site, ['checkout', '-q', '-B', 'main', opened]);
            await world.memberIn(coordinator, site, name: 'site-builder');
          });

          group('when the server starts again,', () {
            late Decision row;

            setUpAll(() async {
              await world.restart();
              await until(
                () async =>
                    (await world.rowsOf(coordinator)).single.state ==
                    DecisionState.built,
                what: 'web/p1 built',
              );
              final id = (await world.rowsOf(coordinator)).single.id!;
              row = world.decisions.rowOf(id)!;
            });

            test('then web/p1 is built: site\'s main has its commit.', () {
              expect(row.state, DecisionState.built);
            });

            test('then it holds that one commit, linked at 15:10.', () {
              expect((row.commits, row.linkedAt), (1, linkedAt));
            });
          });
        },
      );

      group(
        'Given web/p1 in the git repository "atlas", settled on A and linked, as atlas\'s own, to "Open on the app" on its branch "landing", which atlas since forgot, '
        'and a member of its coordinator\'s running in "site", which has that commit on its branch "landing", not on main, and the server started again,',
        () {
          late DecisionWorld world;
          late Teammate coordinator;
          late String site;
          late String opened;

          setUpAll(() async {
            world = await DecisionWorld.start(sessionBuilder);
            final atlas = await gitRepository(name: 'atlas');
            coordinator = await world.coordinatorInRepository(atlas);
            await world.settledOnA(coordinator, 'web', landing);
            opened = await commitIn(
              atlas,
              'Open on the app',
              branch: 'landing',
            );
            await world.decisions.link(coordinator.token, 'web/p1', [opened]);
            site = await gitClone(atlas, name: 'site');
            await gitIn(site, ['branch', '-q', '-f', 'main', 'origin/main']);
            await forgetIn(atlas, 'landing');
            await world.memberIn(coordinator, site, name: 'site-builder');
            await world.restart();
          });

          group('when "landing" lands on site\'s main,', () {
            setUpAll(() async {
              await landIn(site, 'landing');
              await until(
                () async =>
                    (await world.rowsOf(coordinator)).single.state ==
                    DecisionState.built,
                what: 'web/p1 built',
              );
            });

            test('then web/p1 is built.', () async {
              expect(
                (await world.rowsOf(coordinator)).single.state,
                DecisionState.built,
              );
            });

            test('then its commit reads "Open on the app".', () async {
              expect(await commitsOf(world, coordinator), [
                (opened, 'Open on the app'),
              ]);
            });
          });
        },
      );

      group(
        'Given web/p1 and web/p2 in the git repository "atlas" and web/p1 in the git repository "harbor", each settled on A, and three commits on the branch "landing" of the repository "site", none on main,',
        () {
          late DecisionWorld world;
          late Teammate inAtlas;
          late Teammate inHarbor;
          late String site;
          late List<String> commits;
          late FileWatchers watchers;

          setUpAll(() async {
            watchers = FileWatchers.allTaken()..free();
            world = await DecisionWorld.start(sessionBuilder);
            inAtlas = await world.coordinatorInRepository(
              await gitRepository(name: 'atlas'),
            );
            inHarbor = await world.coordinatorInRepository(
              await gitRepository(name: 'harbor'),
            );
            await world.settledOnA(inAtlas, 'web', landing);
            await world.settledOnA(inAtlas, 'web', button);
            await world.settledOnA(inHarbor, 'web', landing);
            site = await gitRepository(name: 'site');
            commits = [
              await commitIn(site, 'Open on the app', branch: 'landing'),
              await commitIn(site, 'Name the button', branch: 'landing'),
              await commitIn(site, 'Open on the ships', branch: 'landing'),
            ];
          });

          group(
            'when each is linked to one of them, and "landing" lands on site\'s main,',
            () {
              late List<DecisionEvent> events;

              setUpAll(() async {
                for (final (caller, id, commit) in [
                  (inAtlas, 'web/p1', commits[0]),
                  (inAtlas, 'web/p2', commits[1]),
                  (inHarbor, 'web/p1', commits[2]),
                ]) {
                  await world.decisions.link(
                    caller.token,
                    id,
                    [commit],
                    folder: site,
                  );
                }
                events = await world.watching();
                await landIn(site, 'landing');
                await until(() => events.length > 3, what: 'the rows told');
              });

              test('then each of the three is built.', () {
                expect(
                  {
                    for (final event in events.skip(1))
                      (
                        event.decision?.projectId,
                        event.decision?.code,
                        event.decision?.state,
                      ),
                  },
                  {
                    (world.projectOf(inAtlas), 'p1', DecisionState.built),
                    (world.projectOf(inAtlas), 'p2', DecisionState.built),
                    (world.projectOf(inHarbor), 'p1', DecisionState.built),
                  },
                );
              });

              test('then one watch followed site\'s main for them all.', () {
                expect(
                  watchers.started.where(
                    (folder) => folder == '$site/.git/refs/heads',
                  ),
                  hasLength(1),
                );
              });
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
