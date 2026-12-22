import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../integration/test_tools/serverpod_test_tools.dart';
import '../projects/support/folders.dart';
import '../reviews/support/work_records.dart' show claudeWrite;
import '../team/support/team_support.dart';
import 'support/land_gates.dart';
import 'support/team_places.dart';
import 'support/unit_world.dart';

/// A team in a repository of its own (S571; go-to-market/p2 A): a team the
/// project's `teams:` give a worktree of another repository lands there,
/// a branch being its repository and its name together. Its done's check,
/// its review worktree, its lands' worktrees, their checks, commits and
/// push, and its after-land script all run there, while another team of
/// the project lands in the project's own, apart from it; a team there
/// takes no `prs`, so its units land together; two teams on branches of
/// one name in two repositories are checked each in its own; one there on
/// a main of its own lands there, out of the project's nightly; and a
/// member's own work is read from there.
void main() {
  withServerpod(
    'A team in a repository of its own',
    (sessionBuilder, _) {
      group(
        'Given a project app landing on main, pushed to its remote, '
        'and its coordinator Payments named in its teams, landing on cloud in the worktree app-cloud of another repository, app-private, whose commit adds "cloud" to notes.txt, pushed as cloud to app-private\'s own remote, with a check and an after-land script of its own, each noting the folder it runs in, '
        'and another coordinator in app, Server, whose S80 passed in round 1, and S134 given to Payments\'s cloud-implementer, for its cloud-reviewer,',
        () {
          late UnitWorld world;
          late Teammate payments;
          late Teammate implementer;
          late Teammate reviewer;
          late Teammate server;
          late String repository;
          late String remote;
          late String private;
          late String privateRemote;
          late String cloud;
          late String mainBefore;
          late String cloudBefore;
          late String privateBefore;
          late String scripts;

          setUpAll(() async {
            world = await UnitWorld.start(sessionBuilder, team: quietTeam);
            payments = await world.coordinator();
            implementer = await world.member(
              payments,
              'implementer',
              name: 'cloud-implementer',
            );
            reviewer = await world.member(
              payments,
              'reviewer',
              name: 'cloud-reviewer',
            );
            await world.chats.agents.rename(payments.chatId, 'Payments');
            repository = world.repositoryOf(payments);
            remote = await world.remoteOf(payments);
            (private, privateRemote) = await repositoryBeside(
              world,
              repository,
              name: 'app-private',
              notes: 'first\n',
            );
            cloud = await worktreeWith(
              world,
              private,
              name: 'app-cloud',
              branch: 'cloud',
              message: 'feat: Start the cloud',
              notes: 'first\ncloud\n',
            );
            await world.git(cloud, ['push', '-q', 'origin', 'cloud']);
            server = await coordinatorIn(world.chats, cwd: repository);
            await world.chats.agents.rename(server.chatId, 'Server');
            final serverImplementer = await world.member(
              server,
              'implementer',
              name: 'server-implementer',
            );
            final serverReviewer = await world.member(
              server,
              'reviewer',
              name: 'server-reviewer',
            );
            scripts = await scratchFolder('land');
            await File('$scripts/check.sh').writeAsString(
              'pwd -P > $scripts/checked.txt\n'
              'grep -q "S134 round 1" notes.txt\n',
            );
            await File(
              '$scripts/after.sh',
            ).writeAsString('pwd -P > $scripts/after.txt\n');
            await File(world.teamYaml).writeAsString('''
$quietTeam
projects:
  app:
    branch: main
    push: [main]
    teams:
      Payments: { branch: cloud, worktree: app-cloud, push: [cloud], check: sh $scripts/check.sh, after: sh $scripts/after.sh }
''');
            await world.inReview(
              server,
              serverImplementer,
              serverReviewer,
              'S80',
              round: 1,
            );
            await world.units.pass(serverReviewer.token, 'S80');
            await world.units.add(
              payments.token,
              member: 'cloud-implementer',
              review: 'cloud-reviewer',
              brief: briefOf('S134', 'Land in another repository'),
            );
            await world.watchWith(implementer, 'unit S134 is yours');
            mainBefore = await world.git(repository, ['rev-parse', 'main']);
            cloudBefore = await world.git(private, ['rev-parse', 'cloud']);
            privateBefore = await world.git(private, ['rev-parse', 'main']);
          });

          group(
            'when its cloud-implementer hands S134 in with a patch adding "S134 round 1" after cloud\'s line, its cloud-reviewer passes it, Payments lands it with "feat: Add S134\'s line", and Server lands S80 with "feat: Add S80\'s line" (S571),',
            () {
              late String reviewHead;
              late String handed;
              late String cloudCommit;
              late String cloudNotes;
              late String cloudPushed;
              late String mainCommit;
              late String mainPushed;
              late List<String> apart;
              late List<UnitStatus> statuses;
              late String checkedIn;
              late String afterIn;

              setUpAll(() async {
                await world.units.done(
                  implementer.token,
                  'S134',
                  await world.patchAdding(
                    payments,
                    'S134 round 1',
                    worktree: cloud,
                  ),
                  '',
                );
                await world.endTurn(implementer);
                await world.watchWith(reviewer, 'unit S134 to review, round 1');
                reviewHead = await world.git('$private/.ruddr/review-s134', [
                  'rev-parse',
                  'HEAD',
                ]);
                handed = (await world.units.next(reviewer.token))
                    .split('\n')
                    .firstWhere((line) => line.startsWith('worktree '));
                await world.units.pass(reviewer.token, 'S134');
                await world.units.land(payments.token, [
                  'S134',
                ], message: 'feat: Add S134\'s line');
                await world.units.land(server.token, [
                  'S80',
                ], message: 'feat: Add S80\'s line');
                await world.units.lands;
                cloudCommit = await world.git(private, [
                  'log',
                  '-1',
                  '--format=%H%n%s%n%P',
                  'cloud',
                ]);
                cloudNotes = await world.git(private, [
                  'show',
                  'cloud:notes.txt',
                ]);
                cloudPushed = await world.git(privateRemote, [
                  'rev-parse',
                  'cloud',
                ]);
                mainCommit = await world.git(repository, [
                  'log',
                  '-1',
                  '--format=%H%n%s%n%P',
                  'main',
                ]);
                mainPushed = await world.git(remote, ['rev-parse', 'main']);
                apart = [
                  await world.git(repository, ['branch', '--list', 'cloud']),
                  await world.git(remote, ['branch', '--list', 'cloud']),
                  await world.git(private, ['rev-parse', 'main']),
                  await world.git(privateRemote, ['rev-parse', 'main']),
                ];
                statuses = [
                  (await world.unitOf(payments, 'S134')).status,
                  (await world.unitOf(server, 'S80')).status,
                ];
                checkedIn = (await File(
                  '$scripts/checked.txt',
                ).readAsString()).trim();
                afterIn = (await File(
                  '$scripts/after.txt',
                ).readAsString()).trim();
              });

              test(
                'then its review worktree is made in app-private at cloud\'s HEAD in app-cloud, as its reviewer is told.',
                () {
                  expect(
                    [reviewHead, handed],
                    [
                      cloudBefore,
                      'worktree $private/.ruddr/review-s134, at cloud\'s '
                          'HEAD in app-cloud with its patch applied',
                    ],
                  );
                },
              );

              test(
                'then app-private\'s cloud is one commit on, with S134\'s message, holding S134\'s line after cloud\'s, and its remote\'s cloud is that commit.',
                () {
                  final [sha, subject, parent] = cloudCommit.split('\n');

                  expect(
                    [subject, parent, cloudNotes, cloudPushed],
                    [
                      'feat: Add S134\'s line',
                      cloudBefore,
                      'first\ncloud\nS134 round 1',
                      sha,
                    ],
                  );
                },
              );

              test(
                'then app\'s main is one commit on, with S80\'s message, and its remote\'s main is that commit.',
                () {
                  final [sha, subject, parent] = mainCommit.split('\n');

                  expect(
                    [subject, parent, mainPushed],
                    ['feat: Add S80\'s line', mainBefore, sha],
                  );
                },
              );

              test(
                'then neither repository holds the other\'s land: app and its remote have no cloud, and app-private\'s main and its remote\'s stay where they were.',
                () {
                  expect(apart, ['', '', privateBefore, privateBefore]);
                },
              );

              test('then S134 and S80 are landed.', () {
                expect(statuses, [UnitStatus.landed, UnitStatus.landed]);
              });

              test(
                'then S134\'s check ran in a worktree of app-private\'s, and its after-land script in app-cloud.',
                () {
                  expect(checkedIn, startsWith('$private/.ruddr/'));
                  expect(afterIn, cloud);
                },
              );
            },
          );
        },
      );

      group(
        'Given a project app landing on main by pull request, prs: true, '
        'and its coordinator Payments named in its teams, landing on cloud in the worktree app-cloud of another repository, app-private, pushed as cloud to app-private\'s own remote, '
        'and S134 passed, adding "S134 round 1" to notes.txt, and S135, built over it and passed, adding "S135 round 1" after it,',
        () {
          late UnitWorld world;
          late Teammate payments;
          late String private;
          late String privateRemote;
          late String cloudBefore;

          setUpAll(() async {
            world = await UnitWorld.start(sessionBuilder, team: quietTeam);
            payments = await world.coordinator();
            final implementer = await world.member(
              payments,
              'implementer',
              name: 'server-implementer',
            );
            final reviewer = await world.member(
              payments,
              'reviewer',
              name: 'server-reviewer',
            );
            await world.chats.agents.rename(payments.chatId, 'Payments');
            (private, privateRemote) = await repositoryBeside(
              world,
              world.repositoryOf(payments),
              name: 'app-private',
              notes: 'first\n',
            );
            final cloud = await worktreeWith(
              world,
              private,
              name: 'app-cloud',
              branch: 'cloud',
              message: 'feat: Start the cloud',
              notes: 'first\ncloud\n',
            );
            await world.git(cloud, ['push', '-q', 'origin', 'cloud']);
            await File(world.teamYaml).writeAsString('''
$quietTeam
projects:
  app:
    branch: main
    prs: true
    teams:
      Payments: { branch: cloud, worktree: app-cloud, push: [cloud] }
''');
            await world.passedWith(
              payments,
              implementer,
              reviewer,
              'S134',
              await world.patchAdding(
                payments,
                'S134 round 1',
                worktree: cloud,
              ),
            );
            await world.passedWith(
              payments,
              implementer,
              reviewer,
              'S135',
              await world.patchAdding(
                payments,
                'S135 round 1',
                over: ['S134 round 1'],
                worktree: cloud,
              ),
              over: 'S134',
            );
            cloudBefore = await world.git(private, ['rev-parse', 'cloud']);
          });

          group(
            'when Payments lands S134 and S135 in one call, with a message each (S571),',
            () {
              late List<String> commits;
              late String notes;
              late String tip;
              late String pushed;

              setUpAll(() async {
                await world.units.land(
                  payments.token,
                  ['S134', 'S135'],
                  message: 'feat: Add S134\'s line\nfeat: Add S135\'s line',
                );
                await world.units.lands;
                commits = (await world.git(private, [
                  'log',
                  '--reverse',
                  '--format=%s',
                  '$cloudBefore..cloud',
                ])).split('\n');
                notes = await world.git(private, ['show', 'cloud:notes.txt']);
                tip = await world.git(private, ['rev-parse', 'cloud']);
                pushed = await world.git(privateRemote, ['rev-parse', 'cloud']);
              });

              test(
                'then they land together, as a team on a branch of its own takes no prs: app-private\'s cloud is two commits on, S134\'s then S135\'s, holding both lines.',
                () {
                  expect(commits, [
                    'feat: Add S134\'s line',
                    'feat: Add S135\'s line',
                  ]);
                  expect(notes, 'first\ncloud\nS134 round 1\nS135 round 1');
                },
              );

              test('then its remote\'s cloud is the last of them.', () {
                expect(pushed, tip);
              });
            },
          );
        },
      );

      group(
        'Given a project app landing on main, with checkers one and two, and a part notes, of notes.txt, whose check waits at a gate of its own, '
        'and its coordinators Alpha and Beta named in its teams, each landing on cloud in a worktree of a repository of its own, alpha-cloud of app-alpha and beta-cloud of app-beta, each holding "first" and "cloud" in notes.txt, '
        'and Alpha\'s S134, adding "S134 round 1" to notes.txt, and Beta\'s S135, adding "S135 round 1", both passed,',
        () {
          late UnitWorld world;
          late Teammate alpha;
          late Teammate beta;
          late String scripts;
          late String appAlpha;
          late String appBeta;
          late String betaBefore;

          setUpAll(() async {
            world = await UnitWorld.start(sessionBuilder, team: quietTeam);
            scripts = await scratchFolder('land');
            alpha = await world.coordinator();
            final repository = world.repositoryOf(alpha);
            beta = await coordinatorIn(world.chats, cwd: repository);
            await world.chats.agents.rename(alpha.chatId, 'Alpha');
            await world.chats.agents.rename(beta.chatId, 'Beta');
            final members = [
              for (final coordinator in [alpha, beta])
                (
                  await world.member(
                    coordinator,
                    'implementer',
                    name: 'server-implementer',
                  ),
                  await world.member(
                    coordinator,
                    'reviewer',
                    name: 'server-reviewer',
                  ),
                ),
            ];
            (appAlpha, _) = await repositoryBeside(
              world,
              repository,
              name: 'app-alpha',
              notes: 'first\n',
            );
            (appBeta, _) = await repositoryBeside(
              world,
              repository,
              name: 'app-beta',
              notes: 'first\n',
            );
            final alphaCloud = await worktreeWith(
              world,
              appAlpha,
              name: 'alpha-cloud',
              branch: 'cloud',
              message: 'feat: Start the cloud',
              notes: 'first\ncloud\n',
            );
            final betaCloud = await worktreeWith(
              world,
              appBeta,
              name: 'beta-cloud',
              branch: 'cloud',
              message: 'feat: Start the cloud',
              notes: 'first\ncloud\n',
            );
            await File(world.teamYaml).writeAsString('''
$quietTeam
projects:
  app:
    branch: main
    parts:
      notes: { paths: [notes.txt], check: '${ownGateCheck(scripts, 'notes')}' }
    checkers:
      one: { cores: 1 }
      two: { cores: 2 }
    teams:
      Alpha: { branch: cloud, worktree: alpha-cloud }
      Beta: { branch: cloud, worktree: beta-cloud }
''');
            final [
              (alphaImplementer, alphaReviewer),
              (betaImplementer, betaReviewer),
            ] = members;
            await world.passedWith(
              alpha,
              alphaImplementer,
              alphaReviewer,
              'S134',
              await world.patchAdding(
                alpha,
                'S134 round 1',
                worktree: alphaCloud,
              ),
            );
            await world.passedWith(
              beta,
              betaImplementer,
              betaReviewer,
              'S135',
              await world.patchAdding(
                beta,
                'S135 round 1',
                worktree: betaCloud,
              ),
            );
            betaBefore = await world.git(appBeta, ['rev-parse', 'cloud']);
          });

          group(
            'when Alpha lands S134, its check waits at its gate, then Beta lands S135, and once Beta\'s check waits too, both pass (S571),',
            () {
              late GatedCheck alphaCheck;
              late GatedCheck betaCheck;
              late String betaHead;
              late List<String> betaStaged;
              late String alphaNotes;
              late String betaNotes;

              setUpAll(() async {
                await world.units.land(alpha.token, [
                  'S134',
                ], message: 'feat: Add S134\'s line');
                alphaCheck = (await untilGated(scripts, 1)).single;
                await world.units.land(beta.token, [
                  'S135',
                ], message: 'feat: Add S135\'s line');
                betaCheck = (await untilGated(scripts, 2)).last;
                final tree = await worktreeOf(betaCheck);
                (betaHead, betaStaged) = (tree.head, tree.staged);
                await sayAt(alphaCheck, 'pass');
                await sayAt(betaCheck, 'pass');
                await world.units.lands;
                alphaNotes = await world.git(appAlpha, [
                  'show',
                  'cloud:notes.txt',
                ]);
                betaNotes = await world.git(appBeta, [
                  'show',
                  'cloud:notes.txt',
                ]);
              });

              test(
                'then each check ran in a worktree of its own team\'s repository.',
                () {
                  expect(alphaCheck.worktree, startsWith('$appAlpha/'));
                  expect(betaCheck.worktree, startsWith('$appBeta/'));
                },
              );

              test(
                'then Beta\'s check ran at app-beta\'s cloud as it was, its own line staged over it, nothing of Alpha\'s committed beneath.',
                () {
                  expect(betaHead, betaBefore);
                  expect(betaStaged, ['notes.txt']);
                },
              );

              test(
                'then app-alpha\'s cloud holds S134\'s line alone, and app-beta\'s S135\'s alone.',
                () {
                  expect(alphaNotes, 'first\ncloud\nS134 round 1');
                  expect(betaNotes, 'first\ncloud\nS135 round 1');
                },
              );
            },
          );
        },
      );

      group(
        'Given a project app landing on main, pushed to its remote, '
        'and its coordinator Payments named in its teams in app-private, another repository, on a main of its own, pushed to app-private\'s own remote, '
        'and another coordinator in app, Server, with S80 given to its server-implementer, and S134 given to Payments\'s server-implementer,',
        () {
          late UnitWorld world;
          late Teammate payments;
          late Teammate implementer;
          late Teammate reviewer;
          late Teammate server;
          late String repository;
          late String remote;
          late String private;
          late String privateRemote;
          late String mainBefore;
          late String privateBefore;

          setUpAll(() async {
            world = await UnitWorld.start(sessionBuilder, team: quietTeam);
            payments = await world.coordinator();
            implementer = await world.member(
              payments,
              'implementer',
              name: 'server-implementer',
            );
            reviewer = await world.member(
              payments,
              'reviewer',
              name: 'server-reviewer',
            );
            await world.chats.agents.rename(payments.chatId, 'Payments');
            repository = world.repositoryOf(payments);
            remote = await world.remoteOf(payments);
            (private, privateRemote) = await repositoryBeside(
              world,
              repository,
              name: 'app-private',
              notes: 'first\n',
            );
            server = await coordinatorIn(world.chats, cwd: repository);
            await world.chats.agents.rename(server.chatId, 'Server');
            await world.member(
              server,
              'implementer',
              name: 'server-implementer',
            );
            await world.member(server, 'reviewer', name: 'server-reviewer');
            await File(world.teamYaml).writeAsString('''
$quietTeam
projects:
  app:
    branch: main
    push: [main]
    teams:
      Payments: { worktree: app-private, push: [main] }
''');
            await world.units.add(
              server.token,
              member: 'server-implementer',
              brief: briefOf('S80', 'Land in app'),
            );
            await world.units.add(
              payments.token,
              member: 'server-implementer',
              brief: briefOf('S134', 'Land on another main'),
            );
            await world.watchWith(implementer, 'unit S134 is yours');
            mainBefore = await world.git(repository, ['rev-parse', 'main']);
            privateBefore = await world.git(private, ['rev-parse', 'main']);
          });

          test(
            'when app\'s nightly looks for the teams that land on its main, '
            'then it finds Server alone, as Payments lands on app-private\'s (S571).',
            () {
              final projectId = world.chats.agents
                  .chat(server.chatId)!
                  .projectId!;

              expect(
                world.units.coordinatorsLandingOn(
                  projectId,
                  'app',
                  folder: repository,
                ),
                [server.chatId],
              );
            },
          );

          group(
            'when its server-implementer hands S134 in with a patch adding "S134 round 1" to notes.txt, its server-reviewer passes it, and Payments lands it with "feat: Add S134\'s line" (S571),',
            () {
              late String privateCommit;
              late String privatePushed;
              late List<String> app;

              setUpAll(() async {
                await world.units.done(
                  implementer.token,
                  'S134',
                  await world.patchAdding(
                    payments,
                    'S134 round 1',
                    worktree: private,
                  ),
                  '',
                );
                await world.endTurn(implementer);
                await world.watchWith(reviewer, 'unit S134 to review, round 1');
                await world.units.pass(reviewer.token, 'S134');
                await world.units.land(payments.token, [
                  'S134',
                ], message: 'feat: Add S134\'s line');
                await world.units.lands;
                privateCommit = await world.git(private, [
                  'log',
                  '-1',
                  '--format=%H%n%s%n%P',
                  'main',
                ]);
                privatePushed = await world.git(privateRemote, [
                  'rev-parse',
                  'main',
                ]);
                app = [
                  await world.git(repository, ['rev-parse', 'main']),
                  await world.git(remote, ['rev-parse', 'main']),
                ];
              });

              test(
                'then app-private\'s main is one commit on, with S134\'s message, and its remote\'s main is that commit.',
                () {
                  final [sha, subject, parent] = privateCommit.split('\n');

                  expect(
                    [subject, parent, privatePushed],
                    ['feat: Add S134\'s line', privateBefore, sha],
                  );
                },
              );

              test(
                'then app\'s main and its remote\'s stay where they were.',
                () {
                  expect(app, [mainBefore, mainBefore]);
                },
              );
            },
          );
        },
      );

      group(
        'Given a project app landing on main, its coordinator Payments named in its teams, landing on cloud in the worktree app-cloud of another repository, app-private, '
        'and its server-implementer, whose record says it wrote notes.txt in app-cloud, committed there on cloud as "feat: Start the cloud",',
        () {
          late UnitWorld world;
          late Teammate implementer;
          late String cloud;
          late String cloudHead;

          setUpAll(() async {
            world = await UnitWorld.start(sessionBuilder, team: quietTeam);
            final payments = await world.coordinator();
            implementer = await world.member(
              payments,
              'implementer',
              name: 'server-implementer',
            );
            await world.chats.agents.rename(payments.chatId, 'Payments');
            final (private, _) = await repositoryBeside(
              world,
              world.repositoryOf(payments),
              name: 'app-private',
              notes: 'first\n',
            );
            cloud = await worktreeWith(
              world,
              private,
              name: 'app-cloud',
              branch: 'cloud',
              message: 'feat: Start the cloud',
              notes: 'first\ncloud\n',
            );
            cloudHead = await world.git(cloud, ['rev-parse', 'HEAD']);
            await File(world.teamYaml).writeAsString('''
$quietTeam
projects:
  app:
    branch: main
    teams:
      Payments: { branch: cloud, worktree: app-cloud }
''');
            // A chat's review reads its work from its records (mechanics
            // only).
            world.decisions.chatWork = world.chats.transcripts.work;
            await world.chats.recordFor(implementer.agent, [
              claudeWrite(
                '$cloud/notes.txt',
                cwd: cloud,
                at: DateTime.now().toUtc(),
              ),
            ], session: 'work-cloud');
          });

          test(
            'when the app opens its own review, '
            'then it holds app-cloud, on cloud at its commit, read from app-private, its team\'s repository (S571).',
            () async {
              final page = await world.decisions.reviews.openForChat(
                implementer.chatId,
              );
              final folders = await ReviewFolder.db.find(
                sessionBuilder.build(),
                where: (t) => t.pageId.equals(page.id!),
              );

              expect(
                [
                  for (final folder in folders)
                    (folder.folder, folder.branch, folder.head),
                ],
                [(cloud, 'cloud', cloudHead)],
              );
            },
          );
        },
      );

      group(
        'Given a project app landing on main, and its coordinator Payments, launched in the worktree app-cloud, on cloud, of app-clone, a clone of app\'s remote, so app\'s, '
        'and named in its teams, landing on cloud in app-cloud, '
        'and its server-implementer, whose record says it wrote notes.txt in app-cloud, committed there on cloud as "feat: Start the cloud",',
        () {
          late UnitWorld world;
          late Teammate implementer;
          late String cloud;
          late String cloudHead;

          setUpAll(() async {
            world = await UnitWorld.start(sessionBuilder, team: quietTeam);
            final server = await world.coordinator();
            final repository = world.repositoryOf(server);
            final clone = '${Directory(repository).parent.path}/app-clone';
            await world.git(repository, [
              'clone',
              '-q',
              '--branch',
              'main',
              await world.remoteOf(server),
              clone,
            ]);
            cloud = await worktreeWith(
              world,
              clone,
              name: 'app-cloud',
              branch: 'cloud',
              message: 'feat: Start the cloud',
              notes: 'first\ncloud\n',
            );
            cloudHead = await world.git(cloud, ['rev-parse', 'HEAD']);
            final payments = await coordinatorIn(world.chats, cwd: cloud);
            await world.chats.agents.rename(payments.chatId, 'Payments');
            await File(world.teamYaml).writeAsString('''
$quietTeam
projects:
  app:
    branch: main
    teams:
      Payments: { branch: cloud, worktree: app-cloud }
''');
            implementer = await world.member(
              payments,
              'implementer',
              name: 'server-implementer',
            );
            // A chat's review reads its work from its records (mechanics
            // only).
            world.decisions.chatWork = world.chats.transcripts.work;
            await world.chats.recordFor(implementer.agent, [
              claudeWrite(
                '$cloud/notes.txt',
                cwd: cloud,
                at: DateTime.now().toUtc(),
              ),
            ], session: 'work-cloud');
          });

          test(
            'when the app opens the server-implementer\'s own review, '
            'then it holds app-cloud, on cloud at its commit, read from app-clone, its team\'s repository, though its coordinator runs there too (S571).',
            () async {
              final page = await world.decisions.reviews.openForChat(
                implementer.chatId,
              );
              final folders = await ReviewFolder.db.find(
                sessionBuilder.build(),
                where: (t) => t.pageId.equals(page.id!),
              );

              expect(
                [
                  for (final folder in folders)
                    (folder.folder, folder.branch, folder.head),
                ],
                [(cloud, 'cloud', cloudHead)],
              );
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
