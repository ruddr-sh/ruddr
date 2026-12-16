import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../reviews/support/review_repos.dart' show commitChanges, gitIn;
import '../team/support/team_support.dart' show Teammate;
import 'support/team_reviews.dart';
import 'support/unit_world.dart';

/// A team's review a unit scopes (S459; review.md, *A unit scopes the
/// review*: "The code, the counts, Files, Threads and Commits then hold
/// its own alone"): Go to's symbols come from that unit's folder alone,
/// the most counting its own; and Seen sees that unit alone, its head and
/// its time, the others' and what landed kept where and when you last
/// looked.
void main() {
  withServerpod('A team\'s review a unit scopes', (sessionBuilder, _) {
    /// A sled file declaring the functions brake1 to brake[last].
    String brakesTo(int last) => [
      for (var n = 1; n <= last; n++) 'fn brake$n() {\n}\n',
    ].join();

    /// [found] as the tests read them: each one's name and path.
    List<(String, String)> namesOf(List<ReviewFoundSymbol> found) => [
      for (final symbol in found) (symbol.name, symbol.place.path),
    ];

    group(
      'Given Payments\'s team, S1 handed in writing lib/front.sled, which declares brake1 to brake60, and S2 lib/rear.sled, which declares the same, each given findings back, '
      'and their review read in sled, served by the fake server finding symbols by name, followed, both files shown,',
      () {
        late UnitWorld world;
        late int pageId;

        setUpAll(() async {
          final Page page;
          (
            :world,
            coordinator: _,
            implementer: _,
            repository: _,
            :page,
            events: _,
          ) = await sledTeam(
            sessionBuilder,
            head: {'README.md': 'Payments\n'},
            units: [
              (
                unit: 'S1',
                title: 'Front brakes',
                patch: {'lib/front.sled': brakesTo(60)},
                findings: 'fix: lib/front.sled:1 — name the brakes.',
              ),
              (
                unit: 'S2',
                title: 'Rear brakes',
                patch: {'lib/rear.sled': brakesTo(60)},
                findings: 'fix: lib/rear.sled:1 — name the brakes.',
              ),
            ],
            symbols: true,
          );
          pageId = page.id!;
          for (final path in ['S1/lib/front.sled', 'S2/lib/rear.sled']) {
            await world.decisions.reviews.code(pageId, path);
          }
        });

        test(
          'when the device looks for the symbols named "brake" in S2 alone, '
          'then it finds S2\'s brake1 to brake50, the most it gives, and none of S1\'s (review-r5/p2 A).',
          () async {
            final found = await world.decisions.reviews.symbolsNamed(
              pageId,
              'brake',
              folder: 'S2',
            );

            expect(namesOf(found), [
              for (var n = 1; n <= 50; n++) ('brake$n', 'S2/lib/rear.sled'),
            ]);
          },
        );

        test(
          'when the device looks for the symbols named "brake" in the whole review, '
          'then it finds S1\'s brake1 to brake50, the first folder\'s, and none of S2\'s, as before S459.',
          () async {
            final found = await world.decisions.reviews.symbolsNamed(
              pageId,
              'brake',
            );

            expect(namesOf(found), [
              for (var n = 1; n <= 50; n++) ('brake$n', 'S1/lib/front.sled'),
            ]);
          },
        );

        test(
          'when the device looks for the symbols named "brake" in S9, a unit the review doesn\'t hold, '
          'then it\'s refused as invalid: the review has no folder S9 (review-r5/p2 A).',
          () async {
            final looking = world.decisions.reviews.symbolsNamed(
              pageId,
              'brake',
              folder: 'S9',
            );

            await expectLater(
              looking,
              throwsA(
                isA<AgentException>()
                    .having(
                      (error) => error.kind,
                      'kind',
                      AgentErrorKind.invalid,
                    )
                    .having(
                      (error) => error.message,
                      'message',
                      'review $pageId has no folder "S9"',
                    ),
              ),
            );
          },
        );
      },
    );

    /// Payments's team, its clock at [seenAt], [units] handed in and
    /// reviewed in turn, their review followed and seen whole; then its
    /// clock at [after] (mechanics only).
    Future<
      ({
        UnitWorld world,
        Teammate coordinator,
        Teammate implementer,
        String repository,
        int pageId,
        List<ReviewEvent> events,
      })
    >
    seenWhole({
      required List<
        ({
          String unit,
          String title,
          Map<String, String> patch,
          String? findings,
        })
      >
      units,
      required DateTime seenAt,
      required DateTime after,
    }) async {
      var now = seenAt;
      final (
        :world,
        :coordinator,
        :implementer,
        :repository,
        :page,
        :events,
      ) = await sledTeam(
        sessionBuilder,
        head: {'README.md': 'Payments\n'},
        units: units,
        now: () => now,
      );
      await world.decisions.reviews.seen(page.id!);
      now = after;
      return (
        world: world,
        coordinator: coordinator,
        implementer: implementer,
        repository: repository,
        pageId: page.id!,
        events: events,
      );
    }

    /// Hands in [unit]'s round 2 for [implementer] of [coordinator]'s team
    /// in [world], writing [patch]'s files anew, until the review's device,
    /// told [events], is told it (mechanics only).
    Future<void> roundTwo(
      UnitWorld world,
      Teammate coordinator,
      Teammate implementer,
      List<ReviewEvent> events, {
      required String unit,
      required Map<String, String> patch,
    }) async {
      await world.watchWith(implementer, 'unit $unit findings, round 1');
      await handIn(
        world,
        implementer,
        unit,
        await world.patchWriting(coordinator, patch),
      );
      await until(
        () => unitsOf(events).contains((unit, 2)),
        what: 'the review told $unit\'s round 2',
      );
    }

    /// Commits [message] on projects in [repository], until the review's
    /// device, told [events], is told it (mechanics only): projects' head
    /// before it.
    Future<String> landedOnProjects(
      String repository,
      List<ReviewEvent> events,
      String message,
    ) async {
      final before = await gitIn(repository, ['rev-parse', 'projects']);
      await commitChanges(
        repository,
        message,
        branch: 'projects',
        at: '2026-12-14T09:30:00Z',
        files: {'README.md': 'Payments, with a bell\n'},
      );
      await until(
        () => viewOf(
          events,
        ).commits.any((commit) => commit.subject == message),
        what: 'the review told the commit "$message"',
      );
      return before;
    }

    /// The head of the folder keyed [key] in the latest view [events] told.
    String headOf(List<ReviewEvent> events, String key) =>
        viewOf(events).folders!.singleWhere((folder) => folder.key == key).head;

    /// Review [pageId]'s state as a device that follows it now is told it.
    Future<ReviewState> stateNow(UnitWorld world, int pageId) async =>
        (await following(world, pageId)).first.state!;

    /// Where and when [state] says you last looked on the line of the
    /// folder keyed [folder], as History reads it: at the line's own time,
    /// else the review's (S459).
    (String, DateTime?)? seenOn(ReviewState state, String folder) {
      final seen = state.seen!
          .where((each) => each.folder == folder)
          .firstOrNull;
      return seen == null ? null : (seen.head, seen.at ?? state.seenAt);
    }

    final nine = DateTime.utc(2026, 12, 14, 9);
    final ten = DateTime.utc(2026, 12, 14, 10);

    group(
      'Given Payments\'s team, S1 handed in and given findings back, S2 passed, their review followed and seen whole at 09:00, its clock then at 10:00,',
      () {
        late UnitWorld world;
        late Teammate coordinator;
        late Teammate implementer;
        late int pageId;
        late List<ReviewEvent> events;

        setUpAll(() async {
          (
            :world,
            :coordinator,
            :implementer,
            repository: _,
            :pageId,
            :events,
          ) = await seenWhole(
            units: [
              (
                unit: 'S1',
                title: 'Front brakes',
                patch: {'lib/front.sled': 'fn brake() {\n}\n'},
                findings: 'fix: lib/front.sled:1 — name the brake.',
              ),
              (
                unit: 'S2',
                title: 'Rear brakes',
                patch: {'lib/rear.sled': 'fn brake() {\n}\n'},
                findings: null,
              ),
            ],
            seenAt: nine,
            after: ten,
          );
        });

        group('when S1\'s round 2 is handed in,', () {
          late String roundOne;
          late ReviewState state;

          setUpAll(() async {
            roundOne = headOf(events, 'S1');
            await roundTwo(
              world,
              coordinator,
              implementer,
              events,
              unit: 'S1',
              patch: {'lib/front.sled': 'fn frontBrake() {\n}\n'},
            );
            state = await stateNow(world, pageId);
          });

          test(
            'then S1\'s line stays where and when you last looked, at its round 1\'s head, at 09:00.',
            () {
              expect(
                [seenOn(state, 'S1'), headOf(events, 'S1') == roundOne],
                [(roundOne, nine), false],
              );
            },
          );
        });
      },
    );

    group(
      'Given Payments\'s team, S1 and S2 handed in and each given findings back, their review followed and seen whole at 09:00, '
      'and after it S1\'s and S2\'s rounds 2 handed in and projects taking "feat: Ring the bell", its clock at 10:00,',
      () {
        late UnitWorld world;
        late int pageId;
        late List<ReviewEvent> events;
        late String landedBefore;
        late String rearRoundOne;

        setUpAll(() async {
          final Teammate coordinator;
          final Teammate implementer;
          final String repository;
          (
            :world,
            :coordinator,
            :implementer,
            :repository,
            :pageId,
            :events,
          ) = await seenWhole(
            units: [
              (
                unit: 'S1',
                title: 'Front brakes',
                patch: {'lib/front.sled': 'fn brake() {\n}\n'},
                findings: 'fix: lib/front.sled:1 — name the brake.',
              ),
              (
                unit: 'S2',
                title: 'Rear brakes',
                patch: {'lib/rear.sled': 'fn brake() {\n}\n'},
                findings: 'fix: lib/rear.sled:1 — name the brake.',
              ),
            ],
            seenAt: nine,
            after: ten,
          );
          rearRoundOne = headOf(events, 'S2');
          await roundTwo(
            world,
            coordinator,
            implementer,
            events,
            unit: 'S1',
            patch: {'lib/front.sled': 'fn frontBrake() {\n}\n'},
          );
          await roundTwo(
            world,
            coordinator,
            implementer,
            events,
            unit: 'S2',
            patch: {'lib/rear.sled': 'fn rearBrake() {\n}\n'},
          );
          landedBefore = await landedOnProjects(
            repository,
            events,
            'feat: Ring the bell',
          );
        });

        group(
          'when you see S1 alone, and the server starts again on the same rows,',
          () {
            late ReviewState state;

            setUpAll(() async {
              await world.decisions.reviews.seen(pageId, folder: 'S1');
              await world.restart();
              state = await stateNow(world, pageId);
            });

            test(
              'then S1\'s line stands at its round 2\'s head, at 10:00 (review-r5/p2 A).',
              () {
                expect(seenOn(state, 'S1'), (headOf(events, 'S1'), ten));
              },
            );

            test(
              'then S2\'s stays at its round 1\'s head, below its round 2\'s, at 09:00 (review-r5/p2 A).',
              () {
                expect(
                  [seenOn(state, 'S2'), headOf(events, 'S2') == rearRoundOne],
                  [(rearRoundOne, nine), false],
                );
              },
            );

            test(
              'then what landed stays at projects\' head before "feat: Ring the bell", at 09:00, as the review\'s own time does (review-r5/p2 A).',
              () {
                expect(
                  [seenOn(state, ''), state.seenAt],
                  [(landedBefore, nine), nine],
                );
              },
            );

            test(
              'then the commits since your review are "feat: Ring the bell" and S2\'s round 2\'s (review-r5/p2 A).',
              () {
                final messageOf = {
                  for (final commit in viewOf(events).commits)
                    commit.key ?? commit.sha: commit.subject,
                };

                expect(
                  [for (final key in state.since) messageOf[key]],
                  ['feat: Ring the bell', 'S2 round 2: Rear brakes'],
                );
              },
            );
          },
        );
      },
    );

    group(
      'Given Payments\'s team, S1 and S2 handed in and each given findings back, their review followed and seen whole at 09:00, '
      'and after it S1\'s and S2\'s rounds 2 handed in and projects taking "feat: Ring the bell", its clock at 10:00,',
      () {
        late UnitWorld world;
        late int pageId;
        late List<ReviewEvent> events;
        late String landedBefore;

        setUpAll(() async {
          final Teammate coordinator;
          final Teammate implementer;
          final String repository;
          (
            :world,
            :coordinator,
            :implementer,
            :repository,
            :pageId,
            :events,
          ) = await seenWhole(
            units: [
              (
                unit: 'S1',
                title: 'Front brakes',
                patch: {'lib/front.sled': 'fn brake() {\n}\n'},
                findings: 'fix: lib/front.sled:1 — name the brake.',
              ),
              (
                unit: 'S2',
                title: 'Rear brakes',
                patch: {'lib/rear.sled': 'fn brake() {\n}\n'},
                findings: 'fix: lib/rear.sled:1 — name the brake.',
              ),
            ],
            seenAt: nine,
            after: ten,
          );
          await roundTwo(
            world,
            coordinator,
            implementer,
            events,
            unit: 'S1',
            patch: {'lib/front.sled': 'fn frontBrake() {\n}\n'},
          );
          await roundTwo(
            world,
            coordinator,
            implementer,
            events,
            unit: 'S2',
            patch: {'lib/rear.sled': 'fn rearBrake() {\n}\n'},
          );
          landedBefore = await landedOnProjects(
            repository,
            events,
            'feat: Ring the bell',
          );
        });

        group(
          'when you see the whole review, and the server starts again on the same rows,',
          () {
            late ReviewState state;

            setUpAll(() async {
              await world.decisions.reviews.seen(pageId);
              await world.restart();
              state = await stateNow(world, pageId);
            });

            test(
              'then what landed, S1 and S2 stand at their heads, each at 10:00, as the review\'s own time does.',
              () {
                expect(
                  [
                    seenOn(state, ''),
                    seenOn(state, 'S1'),
                    seenOn(state, 'S2'),
                    state.seenAt,
                  ],
                  [
                    (headOf(events, ''), ten),
                    (headOf(events, 'S1'), ten),
                    (headOf(events, 'S2'), ten),
                    ten,
                  ],
                );
                expect(headOf(events, ''), isNot(landedBefore));
              },
            );

            test('then no commit is since your review.', () {
              expect(state.since, isEmpty);
            });
          },
        );

        test(
          'when you see S9 alone, a unit the review doesn\'t hold, '
          'then it\'s refused as invalid: the review has no folder S9 (review-r5/p2 A).',
          () async {
            final seeing = world.decisions.reviews.seen(pageId, folder: 'S9');

            await expectLater(
              seeing,
              throwsA(
                isA<AgentException>()
                    .having(
                      (error) => error.kind,
                      'kind',
                      AgentErrorKind.invalid,
                    )
                    .having(
                      (error) => error.message,
                      'message',
                      'review $pageId has no folder "S9"',
                    ),
              ),
            );
          },
        );
      },
    );

    group(
      'Given Payments\'s team, S1 handed in and given findings back, its review followed and seen whole at 09:00 by a server before S459, which kept no time of a unit\'s own, '
      'and projects taking "feat: Ring the bell", its clock at 10:00,',
      () {
        late UnitWorld world;
        late int pageId;
        late String frontRoundOne;

        setUpAll(() async {
          final String repository;
          final List<ReviewEvent> events;
          (
            :world,
            coordinator: _,
            implementer: _,
            :repository,
            :pageId,
            :events,
          ) = await seenWhole(
            units: [
              (
                unit: 'S1',
                title: 'Front brakes',
                patch: {'lib/front.sled': 'fn brake() {\n}\n'},
                findings: 'fix: lib/front.sled:1 — name the brake.',
              ),
            ],
            seenAt: nine,
            after: ten,
          );
          frontRoundOne = headOf(events, 'S1');
          await world.restart(
            whileDown: () => world.chats.withSession((session) async {
              final units = await ReviewUnit.db.find(
                session,
                where: (t) => t.pageId.equals(pageId),
              );
              await ReviewUnit.db.update(
                session,
                [for (final unit in units) unit.copyWith(seenAt: null)],
                columns: (t) => [t.seenAt],
              );
            }),
          );
          await landedOnProjects(
            repository,
            await following(world, pageId),
            'feat: Ring the bell',
          );
        });

        group(
          'when you see what landed alone, and the server starts again on the same rows,',
          () {
            late ReviewState state;
            late String landed;

            setUpAll(() async {
              await world.decisions.reviews.seen(pageId, folder: '');
              await world.restart();
              final events = await following(world, pageId);
              state = events.first.state!;
              landed = headOf(events, '');
            });

            test(
              'then what landed stands at its head, at 10:00, as the review\'s own time does.',
              () {
                expect(
                  [seenOn(state, ''), state.seenAt],
                  [(landed, ten), ten],
                );
              },
            );

            test(
              'then S1\'s line stays where and when you last looked, at its head, at 09:00, the review\'s own time then.',
              () {
                expect(seenOn(state, 'S1'), (frontRoundOne, nine));
              },
            );
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
