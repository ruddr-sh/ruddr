import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../agents/support/timer_gate.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/harbor_pulls.dart';
import 'support/pull_shapes.dart';

/// The issues that a project's PRs close in another repository than theirs, on
/// their rows (S1034; github.md, *PR lanes and a project's PRs*): each with its
/// repository, apart from the project's own, kept with the server's copy of the PRs,
/// and as everything else that shows the PR has them. GitHub is a fake signed in as
/// sam, you, with made-up PRs of harbor, and issues of harbor's and of sam/harbor's.
void main() {
  withServerpod(
    'The issues of other repositories that a project\'s PRs close',
    (sessionBuilder, _) {
      const other = HarborPulls.other;
      final opened = DateTime.utc(2026, 12, 9, 9);
      final updated = DateTime.utc(2026, 12, 10, 8);
      final later = DateTime.utc(2026, 12, 11, 8);

      /// Your PR #11 of harbor, described by [says], [linked] to issues by hand.
      HarborPull dredge({String? says, List<String> linked = const []}) =>
          HarborPull(
            11,
            title: 'Dredge it',
            author: 'sam',
            association: 'OWNER',
            at: opened,
            body: says,
            linked: linked,
          );

      /// Puts issue [number], [title], of [repository] on [harbor]'s GitHub, in
      /// [state] since [at].
      void putIssue(
        HarborPulls harbor,
        String repository,
        int number,
        String title, {
        String state = 'open',
        required DateTime at,
      }) => harbor.putIssueWhole(
        issueShape(
          repository: repository,
          number: number,
          title: title,
          state: state,
          at: opened,
          updated: at,
        ),
        repository: repository,
      );

      String line(PullRequestIssue issue) =>
          '${issue.repository ?? 'its own'}#${issue.number} ${issue.title}, '
          '${issue.open ? 'open' : 'closed'}';

      /// The issues of other repositories on #11's row, as [events] last told it;
      /// null while the server doesn't know.
      List<String>? elsewhereIn(Iterable<PullRequestEvent> events) =>
          rowsHeld(events)[11]?.closesElsewhere?.map(line).toList();

      /// Those of harbor itself.
      List<String>? ownIn(Iterable<PullRequestEvent> events) =>
          rowsHeld(events)[11]?.closes.map(line).toList();

      /// How many readings of the list have ended, as [events] told each.
      int readingsIn(Iterable<PullRequestEvent> events) => events
          .where((event) => event.kind == PullRequestEventKind.reach)
          .length;

      /// The repository of each question of cards that [harbor]'s GitHub got.
      List<String> cardsAsked(HarborPulls harbor) =>
          harbor.github.repositoriesAsked('PullCards');

      /// How often the server asks GitHub here: as none of its other timers goes, so
      /// that a gate holds those questions alone.
      const minute = Duration(minutes: 1, seconds: 1);

      /// Harbor, and what lets its minutes come, held from its start on: a review
      /// that an earlier test left open has the server ask from then. On the clock
      /// [now], when given.
      Future<({HarborPulls harbor, TimerGate minutes})> harborHeld({
        DateTime Function()? now,
      }) async {
        final minutes = TimerGate(minute, periodic: true);
        final harbor = await minutes.run(
          () => harborPulls(sessionBuilder, pullEvery: minute, now: now),
        );
        return (harbor: harbor, minutes: minutes);
      }

      /// Lets the minutes of [gates] come, one after another, until [holds].
      Future<void> minutesUntil(
        List<TimerGate> gates,
        bool Function() holds, {
        required String what,
      }) => until(() {
        if (holds()) return true;
        for (final minutes in gates) {
          minutes.fireEach();
        }
        return false;
      }, what: what);

      /// What a device that opens [harbor]'s pull requests is told, once one of its
      /// [minutes] gave #11's row its issue of another repository.
      Future<List<PullRequestEvent>> watchUntilNamed(
        HarborPulls harbor,
        TimerGate minutes,
      ) async {
        final events = await minutes.run(harbor.watch);
        await minutesUntil(
          [minutes],
          () => elsewhereIn(events)?.isNotEmpty ?? false,
          what: 'the issue on #11\'s row',
        );
        return events;
      }

      /// [harbor]'s copy of #11 as the version before S1034 kept it, which had no
      /// place for another repository's issues.
      Future<void> keptBefore(HarborPulls harbor) async {
        final session = sessionBuilder.build();
        final copy = await PullCopy.db.findFirstRow(
          session,
          where: (t) =>
              t.repository.equals(HarborPulls.repository) & t.number.equals(11),
        );
        await PullCopy.db.updateRow(
          session,
          copy!.copyWith(closingElsewhere: null, closesElsewhere: null),
        );
      }

      group(
        'Given harbor\'s PR #11, which closes harbor\'s open issue #3 "Oil the crane" and #5 "Chart the reef" of sam/harbor, which no project here is on, '
        'when a device opens harbor\'s pull requests, and a minute passes,',
        () {
          late HarborPulls harbor;
          late List<PullRequestEvent> events;

          setUpAll(() async {
            final TimerGate minutes;
            (:harbor, :minutes) = await harborHeld();
            putIssue(
              harbor,
              HarborPulls.repository,
              3,
              'Oil the crane',
              at: opened,
            );
            putIssue(harbor, other, 5, 'Chart the reef', at: opened);
            await harbor.put([
              dredge(says: 'Closes #3 and closes sam/harbor#5.'),
            ], updated: updated);
            events = await watchUntilNamed(harbor, minutes);
          });

          test('then #11\'s row has that #5, with its repository.', () {
            expect(elsewhereIn(events), [
              'sam/harbor#5 Chart the reef, open',
            ]);
          });

          test(
            'then what an app from before reads of it is harbor\'s #3 alone.',
            () {
              expect(ownIn(events), ['its own#3 Oil the crane, open']);
            },
          );

          test('then GitHub is asked for that #5 in one question.', () {
            expect(cardsAsked(harbor), [other]);
          });
        },
      );

      group(
        'Given harbor\'s PR #11, which closes sam/harbor\'s open issue #5 "Chart the reef", read before the server restarted, '
        'when a device opens harbor\'s pull requests while GitHub is slow to answer,',
        () {
          late List<PullRequestEvent> shown;

          setUpAll(() async {
            final (:harbor, :minutes) = await harborHeld();
            putIssue(harbor, other, 5, 'Chart the reef', at: opened);
            await harbor.put([
              dredge(says: 'Closes sam/harbor#5.'),
            ], updated: updated);
            await watchUntilNamed(harbor, minutes);
            await minutes.run(harbor.restart);
            harbor.holdGitHub();
            shown = await harbor.watchShown();
          });

          test('then #11\'s row has that #5 at once.', () {
            expect(elsewhereIn(shown.take(1)), [
              'sam/harbor#5 Chart the reef, open',
            ]);
          });
        },
      );

      group(
        'Given harbor\'s PR #11, which closes sam/harbor\'s open issue #5 "Chart the reef", read while GitHub gave nothing of sam/harbor, before the server restarted, '
        'when a device opens harbor\'s pull requests, a minute passes, and GitHub gives it,',
        () {
          late HarborPulls harbor;
          late int asked;
          late List<PullRequestEvent> events;

          setUpAll(() async {
            final TimerGate minutes;
            (:harbor, :minutes) = await harborHeld();
            putIssue(harbor, other, 5, 'Chart the reef', at: opened);
            await harbor.put([
              dredge(says: 'Closes sam/harbor#5.'),
            ], updated: updated);
            harbor.github.answerNext(
              503,
              path: '/graphql#PullCards',
              body: {'message': 'Temporarily unavailable'},
            );
            await minutes.run(harbor.watch);
            await minutesUntil(
              [minutes],
              () => cardsAsked(harbor).isNotEmpty,
              what: 'the question GitHub refused',
            );
            await minutes.run(harbor.restart);
            asked = harbor.github.requests.length;
            events = await watchUntilNamed(harbor, minutes);
          });

          test('then #11\'s row has that #5.', () {
            expect(elsewhereIn(events), [
              'sam/harbor#5 Chart the reef, open',
            ]);
          });

          test('then no part of #11 is read again for it.', () {
            expect(harbor.github.pullsAsked('PullParts', past: asked), isEmpty);
          });
        },
      );

      group(
        'Given harbor\'s PR #11, which closes harbor\'s open issue #3 "Oil the crane" and sam/harbor\'s #5 "Chart the reef", as the version before kept it, with no word of #5,',
        () {
          late HarborPulls harbor;

          setUp(() async {
            final TimerGate minutes;
            (:harbor, :minutes) = await harborHeld();
            putIssue(
              harbor,
              HarborPulls.repository,
              3,
              'Oil the crane',
              at: opened,
            );
            putIssue(harbor, other, 5, 'Chart the reef', at: opened);
            await harbor.put([
              dredge(says: 'Closes #3 and closes sam/harbor#5.'),
            ], updated: updated);
            await watchUntilNamed(harbor, minutes);
            await minutes.run(harbor.restart);
            await keptBefore(harbor);
          });

          test(
            'when a device opens harbor\'s pull requests, and they were read, '
            'then #11\'s row has #3 as before, and says that it doesn\'t know of others.',
            () async {
              final events = await harbor.watch();

              expect(
                [ownIn(events), elsewhereIn(events)],
                [
                  ['its own#3 Oil the crane, open'],
                  null,
                ],
              );
            },
          );

          test(
            'when a device opens harbor\'s pull requests, and they were read, '
            'then no part of #11 is read again.',
            () async {
              final asked = harbor.github.requests.length;
              await harbor.watch();

              expect(
                harbor.github.pullsAsked('PullParts', past: asked),
                isEmpty,
              );
            },
          );

          test(
            'when a device has harbor\'s pull requests open, and #11\'s review is looked at, '
            'then #11\'s row has that #5 too.',
            () async {
              final events = await harbor.watch();
              await harbor.lookAt(11);
              await until(
                () => elsewhereIn(events)?.isNotEmpty ?? false,
                what: 'sam/harbor\'s #5 on #11\'s row',
              );

              expect(elsewhereIn(events), [
                'sam/harbor#5 Chart the reef, open',
              ]);
            },
          );
        },
      );

      group(
        'Given harbor\'s PR #11, open on a device\'s list as closing nothing, then linked by hand on GitHub to harbor\'s #3 "Oil the crane" and to sam/harbor\'s #5 "Chart the reef", which leaves when it last moved as it was, '
        'when a device looks at its review six minutes after the list was read,',
        () {
          late List<PullRequestEvent> events;

          setUpAll(() async {
            var clock = DateTime.utc(2026, 12, 11, 9);
            final harbor = await harborPulls(sessionBuilder, now: () => clock);
            putIssue(
              harbor,
              HarborPulls.repository,
              3,
              'Oil the crane',
              at: opened,
            );
            putIssue(harbor, other, 5, 'Chart the reef', at: opened);
            await harbor.put([dredge()], updated: updated);
            events = await harbor.watch();
            await harbor.put([
              dredge(linked: ['harbor-dev/harbor#3', 'sam/harbor#5']),
            ], updated: updated);
            clock = clock.add(const Duration(minutes: 6));
            await harbor.lookAt(11);
            await until(
              () => elsewhereIn(events)?.isNotEmpty ?? false,
              what: 'sam/harbor\'s #5 on #11\'s row',
            );
          });

          test('then #11\'s row has both, as its review does.', () {
            expect(
              [ownIn(events), elsewhereIn(events)],
              [
                ['its own#3 Oil the crane, open'],
                ['sam/harbor#5 Chart the reef, open'],
              ],
            );
          });
        },
      );

      group(
        'Given harbor\'s PR #11, which closes sam/harbor\'s open issue #5 "Chart the reef", on a device\'s list, the server\'s clock at nine,',
        () {
          late DateTime clock;
          late TimerGate minutes;
          late TimerGate lists;
          late HarborPulls harbor;
          late List<PullRequestEvent> events;

          setUp(() async {
            clock = DateTime.utc(2026, 12, 11, 9);
            (:harbor, :minutes) = await harborHeld(now: () => clock);
            putIssue(harbor, other, 5, 'Chart the reef', at: opened);
            await harbor.put([
              dredge(says: 'Closes sam/harbor#5.'),
            ], updated: updated);
            // Apart from the server's, so that a list is read again by itself.
            lists = TimerGate(minute, periodic: true);
            events = await lists.run(harbor.watch);
            await minutesUntil(
              [minutes, lists],
              () => elsewhereIn(events)?.isNotEmpty ?? false,
              what: 'sam/harbor\'s #5 on #11\'s row',
            );
          });

          test(
            'when #5 closes on GitHub, and the minute of six past nine comes, '
            'then #11\'s row says that it closed.',
            () async {
              putIssue(
                harbor,
                other,
                5,
                'Chart the reef',
                state: 'closed',
                at: later,
              );
              clock = clock.add(const Duration(minutes: 6));
              minutes.fireEach();
              lists.fireEach();
              await until(
                () => elsewhereIn(events)?.join().contains('closed') ?? false,
                what: '#5 closed on #11\'s row',
              );

              expect(elsewhereIn(events), [
                'sam/harbor#5 Chart the reef, closed',
              ]);
            },
          );

          group(
            'when #11 is pushed to and closes sam/harbor\'s #6 "Buoy the reef" in its place, the list is read again, and the next minute\'s question comes after it,',
            () {
              late List<String> askedByItself;

              setUp(() async {
                putIssue(harbor, other, 6, 'Buoy the reef', at: opened);
                await harbor.put([
                  dredge(says: 'Closes sam/harbor#6.'),
                ], updated: later);
                final asked = cardsAsked(harbor).length;
                // The list's own minute alone, the first of its gate's.
                lists.fire();
                await until(
                  () => elsewhereIn(events)?.isEmpty ?? false,
                  what: '#5 gone from #11\'s row',
                );
                // All that reading does is done once the one after it ended.
                for (final what in ['that reading\'s end', 'the next one\'s']) {
                  final had = readingsIn(events);
                  lists.fire();
                  await until(() => readingsIn(events) > had, what: what);
                }
                askedByItself = cardsAsked(harbor).skip(asked).toList();
                minutes.fireEach();
                lists.fireEach();
                await until(
                  () => elsewhereIn(events)?.join().contains('#6') ?? false,
                  what: '#6 on #11\'s row',
                );
              });

              test('then GitHub isn\'t asked for #6 before that question.', () {
                expect(askedByItself, isEmpty);
              });

              test('then #11\'s row has #6 alone.', () {
                expect(elsewhereIn(events), [
                  'sam/harbor#6 Buoy the reef, open',
                ]);
              });
            },
          );
        },
      );

      test(
        'Given harbor\'s PR #11, which closes sam/harbor\'s open issue #5 "Chart the reef", on a device\'s list, and a project on sam/harbor, '
        'when #5 closes on GitHub, and that project\'s issues are read, '
        'then #11\'s row says that it closed, with no other question for it.',
        () async {
          final (:harbor, :minutes) = await harborHeld();
          final reef = await harbor.projectOn(other, name: 'reef');
          putIssue(harbor, other, 5, 'Chart the reef', at: opened);
          await harbor.put([
            dredge(says: 'Closes sam/harbor#5.'),
          ], updated: updated);
          final events = await watchUntilNamed(harbor, minutes);
          putIssue(
            harbor,
            other,
            5,
            'Chart the reef',
            state: 'closed',
            at: later,
          );
          await harbor.watchIssuesShown(project: reef);
          await until(
            () => elsewhereIn(events)?.join().contains('closed') ?? false,
            what: '#5 closed on #11\'s row',
          );

          expect(
            [elsewhereIn(events), cardsAsked(harbor)],
            [
              ['sam/harbor#5 Chart the reef, closed'],
              [other],
            ],
          );
        },
      );

      test(
        'Given harbor\'s PR #11, which closes sam/harbor\'s open issue #5 "Chart the reef", its review open and its list read before the server restarted, and GitHub out of reach since, '
        'when a device looks at the review, '
        'then it has that #5, apart from harbor\'s own.',
        () async {
          final (:harbor, :minutes) = await harborHeld();
          putIssue(harbor, other, 5, 'Chart the reef', at: opened);
          await harbor.put([
            dredge(says: 'Closes sam/harbor#5.'),
          ], updated: updated);
          await watchUntilNamed(harbor, minutes);
          final page = await harbor.world.reviews.openPull(
            harbor.projectId,
            11,
          );
          await minutes.run(harbor.restart);
          harbor.github
            ..remaining = 0
            ..points = 0;
          final events = await harbor.world.reviewViewing(page.id!);
          List<ReviewEvent> named() => [
            for (final event in events)
              if (event.closesElsewhere?.isNotEmpty ?? false) event,
          ];
          await until(() => named().isNotEmpty, what: '#5 in the review');

          expect(
            [
              named().last.closesElsewhere!.map(line).toList(),
              named().last.closes,
            ],
            [
              ['sam/harbor#5 Chart the reef, open'],
              isEmpty,
            ],
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
