import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../reviews/support/work_events.dart';
import '../team/support/team_support.dart';
import 'support/land_pulls.dart';
import 'support/team_reviews.dart';
import 'support/unit_world.dart';

/// The units that hang from a team's row in Code's Work (S1027; review.md, *A
/// team's units hang from its row*): those with something to read, what waits on
/// you first, then the one handed in last, three at most, and how many more.
void main() {
  withServerpod('A team row\'s units', (sessionBuilder, _) {
    /// The work of [coordinator]'s project, followed as the app follows it until
    /// the test or group ends, its first read waited for.
    Future<List<WorkEvent>> workOf(UnitWorld world, Teammate coordinator) =>
        followingWork(
          world.decisions.reviews.work(
            world.chats.agents.chat(coordinator.chatId)!.projectId!,
          ),
        );

    /// [coordinator]'s team's row as [events] last told it.
    WorkRow rowOf(List<WorkEvent> events, Teammate coordinator) =>
        rowsHeld(events)['team:${coordinator.chatId}']!;

    group(
      'Given Payments\'s team, whose server-implementer handed S1, S2, S3 and S4 in, one after another, and no review of theirs open,',
      () {
        late UnitWorld world;
        late Teammate coordinator;
        late Teammate implementer;

        setUpAll(() async {
          (:world, :coordinator, :implementer, reviewer: _) = await teamNamed(
            sessionBuilder,
            'Payments',
            settings: quietTeam,
          );
          for (final (unit, title) in [
            ('S1', 'Write a'),
            ('S2', 'Write b'),
            ('S3', 'Write c'),
            ('S4', 'Write d'),
          ]) {
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              brief: briefOf(unit, title),
            );
          }
          for (final (unit, file) in [
            ('S1', 'a.txt'),
            ('S2', 'b.txt'),
            ('S3', 'c.txt'),
            ('S4', 'd.txt'),
          ]) {
            await world.watchWith(implementer, 'unit $unit is yours');
            await handIn(
              world,
              implementer,
              unit,
              await world.patchWriting(coordinator, {file: 'text\n'}),
            );
          }
        });

        group('when the app follows its project\'s work,', () {
          late WorkRow row;

          setUpAll(() async {
            row = rowOf(await workOf(world, coordinator), coordinator);
          });

          test('then its row has S4, S3 and S2, and one more.', () {
            expect(
              [
                [for (final unit in row.unitRows!) (unit.name, unit.title)],
                row.moreUnits,
              ],
              [
                [('S4', 'Write d'), ('S3', 'Write c'), ('S2', 'Write b')],
                1,
              ],
            );
          });

          test(
            'then each is server-implementer\'s, with where it stands, and waits on nothing of yours.',
            () {
              expect(
                [
                  for (final unit in row.unitRows!)
                    (unit.memberChatId, unit.status, unit.waits),
                ],
                [
                  (implementer.chatId, UnitStatus.review, null),
                  (implementer.chatId, UnitStatus.review, null),
                  (implementer.chatId, UnitStatus.review, null),
                ],
              );
            },
          );
        });
      },
    );

    group(
      'Given Payments\'s team\'s review of S1, S2, S3 and S4, all passed, its project\'s work followed,',
      () {
        late UnitWorld world;
        late Teammate coordinator;
        late int review;
        late List<ReviewEvent> events;
        late List<WorkEvent> work;

        setUp(() async {
          final team = await sledTeam(
            sessionBuilder,
            head: const {'lib/sled.dart': 'sled\n'},
            units: const [
              (
                unit: 'S1',
                title: 'Write a',
                patch: {'a.txt': 'a\n'},
                findings: null,
              ),
              (
                unit: 'S2',
                title: 'Write b',
                patch: {'b.txt': 'b\n'},
                findings: null,
              ),
              (
                unit: 'S3',
                title: 'Write c',
                patch: {'c.txt': 'c\n'},
                findings: null,
              ),
              (
                unit: 'S4',
                title: 'Write d',
                patch: {'d.txt': 'd\n'},
                findings: null,
              ),
            ],
          );
          (:world, :coordinator, :events) = (
            world: team.world,
            coordinator: team.coordinator,
            events: team.events,
          );
          review = team.page.id!;
          work = await workOf(world, coordinator);
        });

        /// The names of the units on the team's row, and how many more.
        (String, int?) shown() {
          final row = rowOf(work, coordinator);
          return (
            [for (final unit in row.unitRows!) unit.name].join(' '),
            row.moreUnits,
          );
        }

        test(
          'when you mark all of S4 reviewed, '
          'then its row has S3, S2 and S1, and none more.',
          () async {
            await world.decisions.reviews.mark(review, [
              for (final file in viewOf(events).files)
                if (file.path.startsWith('S4/'))
                  for (final change in file.changes) change.id,
            ], marked: true);
            await until(
              () => shown().$1 == 'S3 S2 S1',
              what: 'S4 gone from the row',
            );

            expect(shown(), ('S3 S2 S1', 0));
          },
        );

        test(
          'when its coordinator answers your note on S1\'s line, '
          'then S1 comes first, as it waits on you.',
          () async {
            final note = await world.decisions.pages.note(
              review,
              version: 0,
              path: 'S1/a.txt:1',
              element: '',
              text: 'Why a?',
            );
            await world.decisions.pages.reply(
              coordinator.token,
              'team-payments/${note.id}',
              'It is the first.',
            );
            await until(
              () => rowOf(work, coordinator).unitRows!.first.waits != null,
              what: 'a unit that waits on you',
            );

            expect(
              [
                shown(),
                for (final unit in rowOf(work, coordinator).unitRows!)
                  unit.waits,
              ],
              [
                ('S1 S4 S3', 1),
                WorkWaits.answer,
                null,
                null,
              ],
            );
          },
        );
      },
    );

    group(
      'Given a team whose passed unit S80 lands by pull request, its project\'s work followed,',
      () {
        late PullLands lands;
        late List<WorkEvent> work;

        setUp(() async {
          lands = await PullLands.start(
            sessionBuilder,
            projects: (_) =>
                'projects:\n'
                '  app:\n'
                '    branch: main\n'
                '    push: [main]\n',
            passed: const {
              'S80': {'s80.txt': 'S80\n'},
            },
          );
          await lands.land('S80');
          work = await workOf(lands.pool.world, lands.pool.coordinator);
        });

        test(
          'when GitHub runs three of its five checks still, '
          'then S80 on the team\'s row has five, three of them running.',
          () async {
            await lands.gh.checksOn(await lands.headOf('unit/S80'), {
              'project': 'pass',
              'gate': 'pass',
              'server 1': 'running',
              'server 2': 'running',
              'server 3': 'running',
            }, run: '7');
            await lands.aMinutePasses();
            WorkUnit? unit() =>
                rowOf(work, lands.pool.coordinator).unitRows!.firstOrNull;
            await until(() => unit()?.checks != null, what: 'S80\'s checks');

            expect(
              [unit()!.name, unit()!.checks, unit()!.runningChecks],
              ['S80', 5, 3],
            );
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
