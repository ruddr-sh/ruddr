import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../reviews/support/review_repos.dart' show HeldGit;
import '../reviews/support/staged_reads.dart' show toldOnceRead;
import '../team/support/team_support.dart';
import 'support/team_reviews.dart';
import 'support/unit_world.dart';

/// A team's review read in part (S605; docs/probes/s597-slow-calls.md, The
/// design, step 0): a change to one unit reads that unit's part again and
/// puts it in the place of the one the review kept, its findings read for
/// it alone; what moves every part, its base as a land moves it, reads it
/// whole. What a device is told holds every part as it is now, whatever
/// was read meanwhile.
void main() {
  withServerpod('A team\'s review read in part', (sessionBuilder, _) {
    group(
      'Given Payments\'s team, S1 handed in with a patch writing notes.txt as "first", "S1 round 1", and S2 with one writing b.txt as "b", '
      'and each given findings, S1\'s on notes.txt:2 and S2\'s on b.txt:1, '
      'and their review opened from Payments\'s chat, a device following it, its decisions\' git noting each call, '
      'and your note on line 2 of S1\'s notes.txt,',
      () {
        late UnitWorld world;
        late Teammate coordinator;
        late Teammate implementer;
        late Teammate reviewer;
        late HeldGit git;
        late int pageId;
        late List<ReviewEvent> events;
        late String s2Head;
        late String note;

        setUpAll(() async {
          git = await HeldGit.make();
          (:world, :coordinator, :implementer, :reviewer) = await teamNamed(
            sessionBuilder,
            'Payments',
            settings: quietTeam,
            git: git,
          );
          for (final (unit, title) in [('S1', 'Name it'), ('S2', 'Write b')]) {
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
          await world.units.findings(
            reviewer.token,
            'S1',
            'fix: notes.txt:2 — name its round.',
          );
          await world.endTurn(reviewer);
          await world.watchWith(reviewer, 'unit S2 to review, round 1');
          await world.units.findings(
            reviewer.token,
            'S2',
            'fix: b.txt:1 — say more.',
          );
          await world.endTurn(reviewer);
          pageId = (await world.decisions.reviews.openForChat(
            coordinator.chatId,
          )).id!;
          events = await following(world, pageId);
          await until(
            () =>
                unitsOf(events).length == 2 &&
                _findingsIn(world, coordinator).length == 2,
            what: 'both units read, and both findings their threads',
          );
          s2Head = viewOf(
            events,
          ).units!.singleWhere((unit) => unit.name == 'S2').head;
          note = (await world.decisions.pages.note(
            pageId,
            version: 0,
            path: 'S1/notes.txt:2',
            element: '',
            text: 'Why this line?',
          )).id!;
        });

        group(
          'when S1\'s round 2 is handed in, its patch writing notes.txt as "first", "intro", "S1 round 1", '
          'and once it is read, S2\'s newer findings, "fix: b.txt:1 — and say why.", are written in the units\' store, its review not told, '
          'and its server-reviewer passes S1,',
          () {
            late List<String> calls;
            late List<(String, bool)> threads;
            late ReviewState state;

            setUpAll(() async {
              final before = (await git.calls()).length;
              await world.watchWith(implementer, 'unit S1 findings, round 1');
              await handIn(
                world,
                implementer,
                'S1',
                await world.patchWriting(coordinator, {
                  'notes.txt': 'first\nintro\nS1 round 1\n',
                }),
              );
              // Read once its round is told, as the reads that came before,
              // the folder watch's first among them, all read before it.
              await until(
                () => unitsOf(events).contains(('S1', 2)),
                what: 'S1\'s round 2 read',
              );
              final s2 = await world.unitOf(coordinator, 'S2');
              await world.chats.withSession(
                (session) => UnitStep.db.insertRow(
                  session,
                  UnitStep(
                    unitId: s2.id!,
                    at: DateTime.now().toUtc(),
                    kind: UnitStepKind.findings,
                    by: 'server-reviewer',
                    round: 1,
                    text: 'fix: b.txt:1 — and say why.',
                  ),
                ),
              );
              await world.watchWith(reviewer, 'unit S1 to review, round 2');
              await world.units.pass(reviewer.token, 'S1');
              await until(
                () =>
                    unitsOf(events).contains(('S1', 2)) &&
                    _resolvedIn(world, coordinator).isNotEmpty,
                what: 'S1\'s round 2 read, and its finding resolved',
              );
              state = await toldOnceRead(
                events,
                (state) =>
                    state.lines?.any((lines) => lines.note == note) ?? false,
                since: events.indexWhere(
                  (event) =>
                      event.view?.units?.any(
                        (unit) => unit.name == 'S1' && unit.round == 2,
                      ) ??
                      false,
                ),
              );
              calls = (await git.calls()).sublist(before);
              final resolves = _resolvedIn(world, coordinator);
              threads = [
                for (final MapEntry(key: id, value: path) in _findingsIn(
                  world,
                  coordinator,
                ).entries)
                  (path, resolves.contains(id)),
              ];
            });

            test(
              'then the device is told S1 at its round 2 and S2 at its round 1.',
              () {
                expect(unitsOf(events), [('S1', 2), ('S2', 1)]);
              },
            );

            test(
              'then the review read none of S2\'s part again: no call of its git named S2\'s head (S605).',
              () {
                expect(
                  [
                    for (final call in calls)
                      if (call.contains(s2Head)) call,
                  ],
                  isEmpty,
                );
              },
            );

            test(
              'then S1\'s finding is resolved, S2\'s stays open, and S2\'s newer findings have no thread: S1\'s pass read S1\'s findings alone (S605).',
              () {
                expect(threads, [
                  ('S1/notes.txt:2', true),
                  ('S2/b.txt:1', false),
                ]);
              },
            );

            test(
              'then your note stands on line 3 of S1\'s notes.txt, where its line went.',
              () {
                expect(
                  [
                    for (final lines
                        in state.lines ?? const <ReviewNoteLines>[])
                      if (lines.note == note) lines.path,
                  ],
                  ['S1/notes.txt:3'],
                );
              },
            );
          },
        );
      },
    );

    group(
      'Given Payments\'s team, S1 handed in with a patch writing a.txt as "a" and given findings back, S2 with one writing b.txt as "b", '
      'and their review opened from Payments\'s chat, a device following it, its decisions\' git noting each call, '
      'and S2 marked seen there,',
      () {
        late UnitWorld world;
        late Teammate coordinator;
        late Teammate implementer;
        late HeldGit git;
        late List<ReviewEvent> events;
        late String s2Head;

        setUpAll(() async {
          git = await HeldGit.make();
          final Teammate reviewer;
          (:world, :coordinator, :implementer, :reviewer) = await teamNamed(
            sessionBuilder,
            'Payments',
            settings: quietTeam,
            git: git,
          );
          for (final (unit, title, patch) in [
            ('S1', 'Write a', {'a.txt': 'a\n'}),
            ('S2', 'Write b', {'b.txt': 'b\n'}),
          ]) {
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              brief: briefOf(unit, title),
            );
            await world.watchWith(implementer, 'unit $unit is yours');
            await handIn(
              world,
              implementer,
              unit,
              await world.patchWriting(coordinator, patch),
            );
          }
          await world.watchWith(reviewer, 'unit S1 to review, round 1');
          await world.units.findings(
            reviewer.token,
            'S1',
            'fix: a.txt:1 — say more.',
          );
          await world.endTurn(reviewer);
          final pageId = (await world.decisions.reviews.openForChat(
            coordinator.chatId,
          )).id!;
          events = await following(world, pageId);
          await until(
            () => unitsOf(events).length == 2,
            what: 'both units read',
          );
          s2Head = viewOf(
            events,
          ).units!.singleWhere((unit) => unit.name == 'S2').head;
          await world.decisions.reviews.seen(pageId, folder: 'S2');
        });

        group('when S1\'s round 2 is handed in, writing a.txt as "a2",', () {
          late List<String> calls;

          setUpAll(() async {
            final before = (await git.calls()).length;
            await world.watchWith(implementer, 'unit S1 findings, round 1');
            await handIn(
              world,
              implementer,
              'S1',
              await world.patchWriting(coordinator, {'a.txt': 'a2\n'}),
            );
            await until(
              () => unitsOf(events).contains(('S1', 2)),
              what: 'S1\'s round 2 read',
            );
            calls = (await git.calls()).sublist(before);
          });

          test(
            'then the review read none of S2\'s part again, its Seen moving none of it: no diff or log of its git named S2\'s head (S605).',
            () {
              expect(
                [
                  for (final call in calls)
                    if (call.contains(s2Head) &&
                        (call.contains(' diff ') || call.contains(' log ')))
                      call,
                ],
                isEmpty,
              );
            },
          );
        });
      },
    );

    group(
      'Given Payments\'s team, S1 handed in with a patch writing a.txt as "shared one" and given findings back, '
      'and S2 with one writing b.txt as "shared one", S3 with one writing c.txt as "shared two", '
      'and their review opened from Payments\'s chat, a device following it, its decisions\' git noting each call,',
      () {
        late UnitWorld world;
        late Teammate coordinator;
        late Teammate implementer;
        late HeldGit git;
        late List<ReviewEvent> events;
        late Set<String> keptHeads;

        setUpAll(() async {
          git = await HeldGit.make();
          final Teammate reviewer;
          (:world, :coordinator, :implementer, :reviewer) = await teamNamed(
            sessionBuilder,
            'Payments',
            settings: quietTeam,
            git: git,
          );
          for (final (unit, title, patch) in [
            ('S1', 'Write a', {'a.txt': 'shared one\n'}),
            ('S2', 'Write b', {'b.txt': 'shared one\n'}),
            ('S3', 'Write c', {'c.txt': 'shared two\n'}),
          ]) {
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              brief: briefOf(unit, title),
            );
            await world.watchWith(implementer, 'unit $unit is yours');
            await handIn(
              world,
              implementer,
              unit,
              await world.patchWriting(coordinator, patch),
            );
          }
          await world.watchWith(reviewer, 'unit S1 to review, round 1');
          await world.units.findings(
            reviewer.token,
            'S1',
            'fix: a.txt:1 — say more.',
          );
          await world.endTurn(reviewer);
          final pageId = (await world.decisions.reviews.openForChat(
            coordinator.chatId,
          )).id!;
          events = await following(world, pageId);
          await until(
            () => unitsOf(events).length == 3,
            what: 'the three units read',
          );
          keptHeads = {
            for (final unit in viewOf(events).units!)
              if (unit.name != 'S1') unit.head,
          };
        });

        group(
          'when S1\'s round 2 is handed in, writing a.txt as "shared two",',
          () {
            late List<String> calls;
            late Map<String, String?> same;

            setUpAll(() async {
              final before = (await git.calls()).length;
              await world.watchWith(implementer, 'unit S1 findings, round 1');
              await handIn(
                world,
                implementer,
                'S1',
                await world.patchWriting(coordinator, {
                  'a.txt': 'shared two\n',
                }),
              );
              await until(
                () => unitsOf(events).contains(('S1', 2)),
                what: 'S1\'s round 2 read',
              );
              calls = (await git.calls()).sublist(before);
              same = {
                for (final file in viewOf(events).files)
                  file.path: file.changes.single.same,
              };
            });

            test(
              'then S1\'s change and S3\'s are told the same change, and S2\'s no longer is.',
              () {
                expect(
                  [
                    same['S1/a.txt'],
                    same['S2/b.txt'],
                    same['S3/c.txt'] == same['S1/a.txt'],
                  ],
                  [isNotNull, isNull, isTrue],
                );
              },
            );

            test(
              'then the review read neither S2\'s part nor S3\'s again: no diff or log of its git named their heads (S605).',
              () {
                expect(
                  [
                    for (final call in calls)
                      if (keptHeads.any(call.contains) &&
                          (call.contains(' diff ') || call.contains(' log ')))
                        call,
                  ],
                  isEmpty,
                );
              },
            );
          },
        );
      },
    );

    group(
      'Given Payments\'s team landing on projects, a branch of app from main its folder is on, its lands\' git holding its answer to a move of projects, '
      'and S1 handed in with a patch writing a.txt as "land this" and passed, S2 with one writing b.txt as "keep this", '
      'and their review opened from Payments\'s chat, a device following it, its decisions\' git noting each call,',
      () {
        late UnitWorld world;
        late Teammate coordinator;
        late HeldGit git;
        late HeldGit landGit;
        late List<ReviewEvent> events;
        late String tip;
        late String s2Head;

        setUpAll(() async {
          git = await HeldGit.make();
          landGit = await HeldGit.make();
          world = await UnitWorld.start(
            sessionBuilder,
            team:
                '$quietTeam\n'
                'projects:\n'
                '  app:\n'
                '    branch: projects\n',
            git: git.git,
            gitEnvironment: git.environment,
            landGit: landGit.git,
            tools: landGit.environment,
          );
          coordinator = await world.coordinator();
          await world.chats.agents.rename(coordinator.chatId, 'Payments');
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
          final repository = world.repositoryOf(coordinator);
          await world.git(repository, ['switch', '-q', '-c', 'projects']);
          tip = await world.git(repository, ['rev-parse', 'HEAD']);
          for (final (unit, title, patch) in [
            ('S1', 'Write a', {'a.txt': 'land this\n'}),
            ('S2', 'Write b', {'b.txt': 'keep this\n'}),
          ]) {
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              brief: briefOf(unit, title),
            );
            await world.watchWith(implementer, 'unit $unit is yours');
            await handIn(
              world,
              implementer,
              unit,
              await world.patchWriting(coordinator, patch),
            );
          }
          await world.watchWith(reviewer, 'unit S1 to review, round 1');
          await world.units.pass(reviewer.token, 'S1');
          await world.endTurn(reviewer);
          final pageId = (await world.decisions.reviews.openForChat(
            coordinator.chatId,
          )).id!;
          events = await following(world, pageId);
          await until(
            () => unitsOf(events).length == 2,
            what: 'both units read',
          );
          s2Head = viewOf(
            events,
          ).units!.singleWhere((unit) => unit.name == 'S2').head;
          await landGit.holdAnswer(tip, command: 'update-ref');
        });

        group(
          'when Payments lands S1 as "feat: Write a", the review reading projects\'s new tip before git answers the land, then git answering,',
          () {
            late List<String> reads;

            setUpAll(() async {
              final before = (await git.calls()).length;
              await world.units.land(coordinator.token, [
                'S1',
              ], message: 'feat: Write a');
              await until(() => landGit.held, what: 'git moved projects');
              await until(
                () => viewOf(events).head != tip,
                what: 'the review read projects\'s new tip',
              );
              await landGit.release();
              await world.units.lands;
              await until(
                () => unitsOf(events).length == 1,
                what: 'S1 gone from the review',
              );
              reads = [
                for (final call in (await git.calls()).sublist(before))
                  if (call.contains(
                        ' log --topo-order --reverse --format=%H%x1f%P',
                      ) &&
                      call.endsWith(s2Head))
                    call,
              ];
            });

            test(
              'then the review read S2\'s commits once, as its base moved, and kept them as S1 left (S605).',
              () {
                expect(reads, hasLength(1));
              },
            );
          },
        );
      },
    );

    group(
      'Given Payments\'s team landing on projects, a branch of app from main its folder is on, '
      'and S1 handed in with a patch writing a.txt as "a" and given findings back, S2 with one writing b.txt as "b", passed, '
      'and their review opened from Payments\'s chat, a device following it, '
      'and S1\'s round 2 handed in, writing a.txt as "a2", its read held as it reads S1\'s round,',
      () {
        late _Held team;

        setUpAll(() async {
          team = await _heldRound(
            sessionBuilder,
            branch: 'projects',
            s1: (
              title: 'Write a',
              patch: {'a.txt': 'a\n'},
              findings: 'fix: a.txt:1 — say more.',
            ),
            s2: (title: 'Write b', patch: {'b.txt': 'b\n'}),
            reviewS2: (world, reviewer) async {
              await world.units.pass(reviewer.token, 'S2');
            },
            s1Round2: {'a.txt': 'a2\n'},
          );
        });

        group(
          'when its server-reviewer gives S1 a blocker again, S1\'s round 3 is handed in, writing a.txt as "a3" and c.txt as "c", and the read lets go,',
          () {
            late ReviewView view;

            setUpAll(() async {
              final _Held(:world, :implementer, :reviewer, :git, :events) =
                  team;
              await world.units.findings(
                reviewer.token,
                'S1',
                'blocker: a.txt:1 drops the line. meets: the owner reads a2.',
              );
              await world.endTurn(reviewer);
              await world.watchWith(implementer, 'unit S1 findings, round 2');
              await handIn(
                world,
                implementer,
                'S1',
                await world.patchWriting(team.coordinator, {
                  'a.txt': 'a3\n',
                  'c.txt': 'c\n',
                }),
              );
              await git.release();
              await until(
                () => unitsOf(events).contains(('S1', 3)),
                what: 'S1\'s round 3 read',
              );
              view = viewOf(events);
            });

            test(
              'then the device is told S1 at its round 3 and S2 at its round 1, S1\'s files a.txt and c.txt.',
              () {
                expect(
                  [
                    unitsOf(team.events),
                    [for (final file in view.files) file.path],
                  ],
                  [
                    [('S1', 3), ('S2', 1)],
                    ['S1/a.txt', 'S1/c.txt', 'S2/b.txt'],
                  ],
                );
              },
            );
          },
        );
      },
    );

    group(
      'Given Payments\'s team landing on projects, a branch of app from main its folder is on, '
      'and S1 handed in with a patch writing a.txt as "a" and given findings back, S2 with one writing b.txt as "b", passed, '
      'and their review opened from Payments\'s chat, a device following it, '
      'and S1\'s round 2 handed in, writing a.txt as "a2", its read held as it reads S1\'s round,',
      () {
        late _Held team;

        setUpAll(() async {
          team = await _heldRound(
            sessionBuilder,
            branch: 'projects',
            s1: (
              title: 'Write a',
              patch: {'a.txt': 'a\n'},
              findings: 'fix: a.txt:1 — say more.',
            ),
            s2: (title: 'Write b', patch: {'b.txt': 'b\n'}),
            reviewS2: (world, reviewer) async {
              await world.units.pass(reviewer.token, 'S2');
            },
            s1Round2: {'a.txt': 'a2\n'},
          );
        });

        group(
          'when Payments lands S2 as "feat: Write b" meanwhile, and the read lets go,',
          () {
            late ReviewView view;

            setUpAll(() async {
              final _Held(:world, :coordinator, :git, :events) = team;
              await world.units.land(coordinator.token, [
                'S2',
              ], message: 'feat: Write b');
              await world.units.lands;
              await git.release();
              await until(
                () =>
                    unitsOf(events).length == 1 &&
                    viewOf(events).commits.any((commit) => commit.folder == ''),
                what: 'S2 gone from the review, its commit Landed since main',
              );
              view = viewOf(events);
            });

            test(
              'then the device is told its units are S1 alone, at its round 2.',
              () {
                expect(unitsOf(team.events), [('S1', 2)]);
              },
            );

            test(
              'then Landed since main holds that commit, landed by S2, with its b.txt, and S1\'s part its a.txt.',
              () {
                expect(
                  [
                    for (final commit in view.commits)
                      [
                        commit.folder,
                        commit.subject,
                        [
                          for (final unit
                              in commit.landed ?? const <ReviewLanded>[])
                            unit.unit,
                        ],
                      ],
                    for (final file in view.files) file.path,
                  ],
                  [
                    [
                      '',
                      'feat: Write b',
                      ['S2'],
                    ],
                    ['S1', 'S1 round 2: Write a', <String>[]],
                    'b.txt',
                    'S1/a.txt',
                  ],
                );
              },
            );
          },
        );
      },
    );

    group(
      'Given Payments\'s team landing on projects, a branch of app from main its folder is on, '
      'and S1 handed in with a patch writing a.txt as "a" and given findings back, S2 with one writing b.txt as "b", passed, '
      'and their review opened from Payments\'s chat, a device following it, '
      'and S1\'s round 2 handed in, writing a.txt as "a2", its read held as it reads S1\'s round,',
      () {
        late _Held team;

        setUpAll(() async {
          team = await _heldRound(
            sessionBuilder,
            branch: 'projects',
            s1: (
              title: 'Write a',
              patch: {'a.txt': 'a\n'},
              findings: 'fix: a.txt:1 — say more.',
            ),
            s2: (title: 'Write b', patch: {'b.txt': 'b\n'}),
            reviewS2: (world, reviewer) async {
              await world.units.pass(reviewer.token, 'S2');
            },
            s1Round2: {'a.txt': 'a2\n'},
          );
        });

        group(
          'when a second device follows the review meanwhile, and the read lets go,',
          () {
            final joined = <ReviewEvent>[];

            setUpAll(() async {
              final _Held(:world, :git, :pageId) = team;
              final subscription = world.decisions.reviews
                  .get(pageId)
                  .listen(joined.add);
              addTearDown(subscription.cancel);
              await git.release();
              await until(
                () =>
                    joined.any((event) => event.view != null) &&
                    unitsOf(joined).contains(('S1', 2)),
                what: 'the second device told S1\'s round 2',
              );
            });

            test(
              'then the device that joined is told S1 at its round 2 and S2 at its round 1.',
              () {
                expect(unitsOf(joined), [('S1', 2), ('S2', 1)]);
              },
            );
          },
        );
      },
    );

    group(
      'Given Payments\'s team landing on projects, a branch of app from main its folder is on, '
      'and S1 handed in with a patch writing a.txt as "a" and given findings back, S2 with one writing b.txt as "b", given findings back too, '
      'and their review opened from Payments\'s chat, a device following it, '
      'and S1\'s round 2 handed in, writing a.txt as "a2", its read held as it reads S1\'s round,',
      () {
        late _Held team;

        setUpAll(() async {
          team = await _heldRound(
            sessionBuilder,
            branch: 'projects',
            s1: (
              title: 'Write a',
              patch: {'a.txt': 'a\n'},
              findings: 'fix: a.txt:1 — say more.',
            ),
            s2: (title: 'Write b', patch: {'b.txt': 'b\n'}),
            reviewS2: (world, reviewer) async {
              await world.units.findings(
                reviewer.token,
                'S2',
                'fix: b.txt:1 — say more.',
              );
            },
            s1Round2: {'a.txt': 'a2\n'},
          );
        });

        group(
          'when S2\'s round 2 is handed in meanwhile, writing b.txt as "b2" and d.txt as "d", and the read lets go,',
          () {
            late ReviewView view;

            setUpAll(() async {
              final _Held(:world, :implementer, :git, :events) = team;
              await world.watchWith(implementer, 'unit S2 findings, round 1');
              await handIn(
                world,
                implementer,
                'S2',
                await world.patchWriting(team.coordinator, {
                  'b.txt': 'b2\n',
                  'd.txt': 'd\n',
                }),
              );
              await git.release();
              await until(
                () =>
                    unitsOf(events).contains(('S1', 2)) &&
                    unitsOf(events).contains(('S2', 2)),
                what: 'both units\' round 2 read',
              );
              view = viewOf(events);
            });

            test(
              'then the device is told both at their round 2, S1\'s a.txt, then S2\'s b.txt and d.txt.',
              () {
                expect(
                  [
                    unitsOf(team.events),
                    [for (final file in view.files) file.path],
                  ],
                  [
                    [('S1', 2), ('S2', 2)],
                    ['S1/a.txt', 'S2/b.txt', 'S2/d.txt'],
                  ],
                );
              },
            );
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}

/// The findings' threads of [coordinator]'s team's review, Payments's: each
/// one's id and the lines it's on.
Map<String, String> _findingsIn(UnitWorld world, Teammate coordinator) => {
  for (final entry in world.pageThreadOf(coordinator, 'team-payments'))
    if (entry['kind'] == 'finding')
      entry['id'] as String: entry['path'] as String,
};

/// The ids of the threads [coordinator]'s team's review resolved.
Set<Object?> _resolvedIn(UnitWorld world, Teammate coordinator) => {
  for (final entry in world.pageThreadOf(coordinator, 'team-payments'))
    if (entry['kind'] == 'resolve') entry['note'],
};

/// A team whose review's read of a unit's round is held, as [_heldRound]
/// makes it.
typedef _Held = ({
  UnitWorld world,
  Teammate coordinator,
  Teammate implementer,
  Teammate reviewer,
  HeldGit git,
  int pageId,
  List<ReviewEvent> events,
});

/// Payments's team landing on [branch], a branch of app from main its
/// folder is on, its decisions' git [HeldGit]; S1 titled [s1]'s title,
/// handed in with its patch and given its findings back; S2 titled [s2]'s
/// title, handed in with its patch, then reviewed by [reviewS2]; their
/// review opened from Payments's chat and followed; then S1's round 2
/// handed in with a patch writing [s1Round2], its review's read held as it
/// reads S1's round over the folder's HEAD (mechanics only).
Future<_Held> _heldRound(
  TestSessionBuilder sessionBuilder, {
  required String branch,
  required ({String title, Map<String, String> patch, String findings}) s1,
  required ({String title, Map<String, String> patch}) s2,
  required Future<void> Function(UnitWorld world, Teammate reviewer) reviewS2,
  required Map<String, String> s1Round2,
}) async {
  final git = await HeldGit.make();
  final (:world, :coordinator, :implementer, :reviewer) = await teamNamed(
    sessionBuilder,
    'Payments',
    settings:
        '$quietTeam\n'
        'projects:\n'
        '  app:\n'
        '    branch: $branch\n',
    git: git,
  );
  final repository = world.repositoryOf(coordinator);
  await world.git(repository, ['switch', '-q', '-c', branch]);
  for (final (unit, title) in [('S1', s1.title), ('S2', s2.title)]) {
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
    await world.patchWriting(coordinator, s1.patch),
  );
  await world.watchWith(implementer, 'unit S2 is yours');
  await handIn(
    world,
    implementer,
    'S2',
    await world.patchWriting(coordinator, s2.patch),
  );
  await world.watchWith(reviewer, 'unit S1 to review, round 1');
  await world.units.findings(reviewer.token, 'S1', s1.findings);
  await world.endTurn(reviewer);
  await world.watchWith(reviewer, 'unit S2 to review, round 1');
  await reviewS2(world, reviewer);
  await world.endTurn(reviewer);
  final pageId = (await world.decisions.reviews.openForChat(
    coordinator.chatId,
  )).id!;
  final events = await following(world, pageId);
  await until(
    () => unitsOf(events).length == 2,
    what: 'both units read',
  );
  // Its round is read over the folder's HEAD, which a read-tree of it in
  // the server's store starts ([ReviewGit.patched]).
  await git.holdAnswer(
    await world.git(repository, ['rev-parse', 'HEAD']),
    command: 'read-tree',
  );
  await world.watchWith(implementer, 'unit S1 findings, round 1');
  await handIn(
    world,
    implementer,
    'S1',
    await world.patchWriting(coordinator, s1Round2),
  );
  await until(() => git.held, what: 'the read of S1\'s round 2 held');
  await world.watchWith(reviewer, 'unit S1 to review, round 2');
  return (
    world: world,
    coordinator: coordinator,
    implementer: implementer,
    reviewer: reviewer,
    git: git,
    pageId: pageId,
    events: events,
  );
}
