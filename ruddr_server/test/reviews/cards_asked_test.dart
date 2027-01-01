import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../agents/support/timer_gate.dart';
import '../github/support/harbor_pulls.dart' hide rowsHeld;
import '../github/support/harbor_pulls.dart' as lists show rowsHeld;
import '../github/support/pull_shapes.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/mooring_review.dart' show mooringOpened, mooringUpdated;
import 'support/pull_cards.dart';
import 'support/work_events.dart';

/// What the cards of PRs' reviews ask GitHub (S1022): one question a repository
/// a minute, while a device shows the chat of one or its project's Work, of the
/// PRs that no open review nor open list reads, as each of the three says what
/// the others read. On a fake GitHub with a made-up PR of a made-up harbor.
void main() {
  withServerpod(
    'What the reviews\' cards ask GitHub',
    (sessionBuilder, _) {
      /// How often the server reads each PR again, in place of a minute.
      const minute = Duration(milliseconds: 200);

      /// PR #11's one check, "test", as it runs and once it passed.
      final running = checkRunShape('test', status: 'in_progress');
      final passed = checkRunShape(
        'test',
        conclusion: 'success',
        completed: DateTime.utc(2026, 12, 10, 9),
      );

      /// harbor on GitHub with tove's open PR #11, whose one check is [check],
      /// its server reading PRs again every [pullEvery], on [now] when given
      /// (mechanics only).
      Future<HarborPulls> harborWith(
        Map<String, Object?> check, {
        required Duration pullEvery,
        DateTime Function()? now,
      }) async {
        final harbor = await harborPulls(
          sessionBuilder,
          pullEvery: pullEvery,
          now: now,
        );
        await harbor.put([
          HarborPull(
            11,
            title: 'Moor the ferry',
            author: 'tove',
            association: 'CONTRIBUTOR',
            at: mooringOpened,
            runs: [check],
          ),
        ], updated: mooringUpdated);
        return harbor;
      }

      group(
        'Given PR #11 under review in a chat that a device shows, asked of GitHub once,',
        () {
          late HarborPulls harbor;
          late PullCards cards;

          setUp(() async {
            harbor = await harborWith(running, pullEvery: minute);
            cards = await PullCards.open(harbor);
            await cards.shows();
            await cards.asked(1);
          });

          test(
            'when it stands as it did for three questions more, '
            'then whose move it is was asked once.',
            () async {
              await cards.asked(3);

              expect(cards.timelinesAsked, 1);
            },
          );

          test(
            'when it moves on GitHub, and three questions more are asked, '
            'then whose move it is was asked once more.',
            () async {
              harbor.github.movePull(
                HarborPulls.repository,
                11,
                (pull) => pull,
              );
              await cards.minutesPass(1);
              await cards.asked(3);

              expect(cards.timelinesAsked, 2);
            },
          );

          test(
            'when the device stops showing the chat, and its review reads the PR three times more, '
            'then GitHub is asked nothing more for its card.',
            () async {
              await cards.shows(shown: false);
              // One already on its way ends.
              await cards.minutesPass(1);
              final asked = cards.questions.length;
              await cards.minutesPass(3);

              expect(cards.questions, hasLength(asked));
            },
          );
        },
      );

      group(
        'Given PR #11 under review in a chat that no device shows, nor its project\'s Work,',
        () {
          late HarborPulls harbor;
          late PullCards cards;

          setUp(() async {
            harbor = await harborWith(running, pullEvery: minute);
            cards = await PullCards.open(harbor);
          });

          test(
            'when its review reads the PR three times, '
            'then GitHub is asked nothing for its card.',
            () async {
              await cards.minutesPass(3);

              expect(cards.questions, isEmpty);
            },
          );

          test(
            'when a device opens its project\'s Work, '
            'then its row says how it stands, asked of GitHub for it.',
            () async {
              final work = await followingWork(
                harbor.world.reviews.work(harbor.world.projectOf(cards.chat)),
              );
              await until(
                () =>
                    rowsHeld(work)['pr:${cards.pageId}']?.pull?.checks != null,
                what: 'the row\'s checks',
              );

              expect(
                [
                  standsLine(rowsHeld(work)['pr:${cards.pageId}']!.pull),
                  cards.questions.first,
                ],
                [
                  'open · 0 of 1 checks done, 0 failed · No reviewer',
                  [11],
                ],
              );
            },
          );
        },
      );

      test(
        'Given PR #11\'s review opened from its row in its project\'s PRs, which no chat holds, '
        'when a device has the project\'s Work open, and the review reads the PR three times, '
        'then GitHub is asked nothing for its card, as nothing shows one.',
        () async {
          final harbor = await harborWith(running, pullEvery: minute);
          await harbor.world.reviews.openPull(harbor.projectId, 11);
          final cards = PullCards.of(harbor);

          await followingWork(harbor.world.reviews.work(harbor.projectId));
          await cards.minutesPass(3);

          expect(cards.questions, isEmpty);
        },
      );

      group(
        'Given PR #11 under review in a chat since 12:00, and a device that showed the chat at 12:00:50, GitHub asked of it then,',
        () {
          late DateTime clock;
          late TimerGate minutes;
          late List<DateTime> askedAt;

          setUp(() async {
            const every = Duration(minutes: 1);
            clock = DateTime.utc(2026, 12, 10, 12);
            minutes = TimerGate(every, periodic: true);
            askedAt = [];
            final (harbor, cards) = await minutes.run(() async {
              final harbor = await harborWith(
                running,
                pullEvery: every,
                now: () => clock,
              );
              harbor.github.stops = (question, _) {
                if (question == 'PullCards') askedAt.add(clock);
                return false;
              };
              return (harbor, await PullCards.open(harbor));
            });
            addTearDown(() => harbor.github.stops = null);
            clock = DateTime.utc(2026, 12, 10, 12, 0, 50);
            await cards.shows();
            await cards.says(
              (card) => card.pull?.checks != null,
              what: 'the card\'s checks',
            );
          });

          test(
            'when the minutes of 12:01, 12:02 and 12:03 come, '
            'then it is asked again at 12:02 and at 12:03, and not at 12:01, ten seconds after it was.',
            () async {
              clock = DateTime.utc(2026, 12, 10, 12, 1);
              minutes.fireEach();
              clock = DateTime.utc(2026, 12, 10, 12, 2);
              minutes.fireEach();
              await until(() => askedAt.length > 1, what: 'the next question');
              clock = DateTime.utc(2026, 12, 10, 12, 3);
              minutes.fireEach();
              await until(() => askedAt.last == clock, what: 'the one after');

              expect(askedAt, [
                DateTime.utc(2026, 12, 10, 12, 0, 50),
                DateTime.utc(2026, 12, 10, 12, 2),
                DateTime.utc(2026, 12, 10, 12, 3),
              ]);
            },
          );
        },
      );

      group(
        'Given PR #11 under review in a chat, its review open on a device, '
        'when a device shows the chat, and the review reads the PR three times,',
        () {
          late PullCards cards;
          late ChatReview card;

          setUp(() async {
            final harbor = await harborWith(running, pullEvery: minute);
            cards = await PullCards.open(harbor);
            final review = await harbor.world.reviewViewing(cards.pageId);
            await until(
              () => review.any((event) => event.checks != null),
              what: 'the review\'s checks',
            );
            await cards.shows();
            await cards.minutesPass(3);
            card = await cards.card();
          });

          test('then GitHub is asked nothing for its card.', () {
            expect(cards.questions, isEmpty);
          });

          test('then its card says what the review read.', () {
            expect(
              standsLine(card.pull),
              'open · 0 of 1 checks done, 0 failed · No reviewer',
            );
          });
        },
      );

      group(
        'Given PR #11 under review in a chat, its repository\'s PRs open on a device, '
        'when a device shows the chat, and the review reads the PR three times,',
        () {
          late PullCards cards;
          late ChatReview card;

          setUp(() async {
            final harbor = await harborWith(running, pullEvery: minute);
            cards = await PullCards.open(harbor);
            await harbor.watch();
            await cards.shows();
            await cards.minutesPass(3);
            card = await cards.card();
          });

          test('then GitHub is asked nothing for its card.', () {
            expect(cards.questions, isEmpty);
          });

          test('then its card says what the list read.', () {
            expect(
              standsLine(card.pull),
              'open · 0 of 1 checks done, 0 failed · No reviewer',
            );
          });
        },
      );

      group(
        'Given PR #11, whose check runs, under review in a chat that a device shows, '
        'and a fifth of GitHub\'s hour left, '
        'when the check passes, and the review reads the PR three times,',
        () {
          late PullCards cards;
          late int asked;
          late ChatReview card;

          setUp(() async {
            final harbor = await harborWith(running, pullEvery: minute);
            harbor.github.pointsReset = DateTime.now().toUtc().add(
              const Duration(hours: 1),
            );
            cards = await PullCards.open(harbor);
            await cards.shows();
            await cards.says(
              (card) => card.pull?.checks != null,
              what: 'the card\'s checks',
            );
            harbor.github.points = 1000;
            await until(
              () => harbor.world.logLines.any(
                (line) => line.startsWith(
                  'the reviews\' PRs in harbor-dev/harbor: not read now',
                ),
              ),
              what: 'the hour spared',
            );
            asked = cards.questions.length;
            harbor.putRuns(11, [
              passed,
            ], updated: DateTime.utc(2026, 12, 10, 9));
            await cards.minutesPass(3);
            card = await cards.card();
          });

          test('then GitHub is asked nothing more for its card.', () {
            expect(cards.questions, hasLength(asked));
          });

          test('then its card says what it last knew.', () {
            expect(
              standsLine(card.pull),
              'open · 0 of 1 checks done, 0 failed · No reviewer',
            );
          });
        },
      );

      group(
        'Given PR #11, whose check runs, under review in a chat, and its repository\'s PRs read at noon by a device that left them,',
        () {
          late DateTime clock;
          late HarborPulls harbor;
          late PullCards cards;

          setUp(() async {
            clock = DateTime.utc(2026, 12, 10, 12);
            harbor = await harborWith(
              running,
              pullEvery: const Duration(hours: 1),
              now: () => clock,
            );
            cards = await PullCards.open(harbor);
            await harbor.readOnce();
          });

          test(
            'when a device shows the chat at five past, '
            'then its card says what the list read, GitHub asked nothing for it.',
            () async {
              clock = DateTime.utc(2026, 12, 10, 12, 5);
              await cards.shows();
              final card = await cards.card();

              expect(
                [standsLine(card.pull), cards.questions],
                [
                  'open · 0 of 1 checks done, 0 failed · No reviewer',
                  isEmpty,
                ],
              );
            },
          );

          group(
            'when a device shows the chat at two, its check passed, and another opens the PRs a minute after,',
            () {
              late List<PullRequestEvent> list;
              late List<List<int>> listAsked;

              setUp(() async {
                harbor.putRuns(11, [
                  passed,
                ], updated: DateTime.utc(2026, 12, 10, 13));
                clock = DateTime.utc(2026, 12, 10, 14);
                await cards.shows();
                await cards.says(
                  (card) => card.pull?.runningChecks == 0,
                  what: 'its check passed',
                );
                clock = DateTime.utc(2026, 12, 10, 14, 1);
                final past = harbor.github.requests.length;
                list = await harbor.readOnce();
                listAsked = harbor.github.pullsAsked('PullChecks', past: past);
              });

              test('then the list asks nothing of its checks again.', () {
                expect(listAsked, isEmpty);
              });

              test(
                'then its row in the list counts them as its card does.',
                () {
                  final row = lists.rowsHeld(list)[11]!;

                  expect((row.checks, row.runningChecks), (1, 0));
                },
              );
            },
          );
        },
      );

      test(
        'Given PR #11, whose check ran as its repository\'s PRs were last read, before the server started again, and passed since, as its card in a chat says, '
        'when a device opens the PRs right after, '
        'then its row says so from the first, with nothing of its checks asked again.',
        () async {
          final clock = DateTime.utc(2026, 12, 10, 12);
          final harbor = await harborWith(
            running,
            pullEvery: const Duration(hours: 1),
            now: () => clock,
          );
          final cards = await PullCards.open(harbor);
          await harbor.readOnce();
          await harbor.restart();
          harbor.putRuns(11, [passed], updated: DateTime.utc(2026, 12, 10, 9));
          await cards.shows();
          await cards.says(
            (card) => card.pull?.runningChecks == 0,
            what: 'its check passed',
          );
          final past = harbor.github.requests.length;

          final list = await harbor.readOnce();

          expect(
            [
              for (final row in list.first.rows!)
                (row.checks, row.runningChecks),
              harbor.github.pullsAsked('PullChecks', past: past),
            ],
            [
              (1, 0),
              <List<int>>[],
            ],
          );
        },
      );

      test(
        'Given PR #11, whose check ran as its review was last open on a device, and passed since, as its card says, '
        'when a device opens the review, '
        'then it is sent no checks until they are read again, never the one that ran.',
        () async {
          final harbor = await harborWith(running, pullEvery: minute);
          final cards = await PullCards.open(harbor);
          final before = <ReviewEvent>[];
          final viewing = harbor.world.reviews
              .get(cards.pageId)
              .listen(before.add);
          await until(
            () => before.any((event) => event.checks != null),
            what: 'the review\'s checks',
          );
          await viewing.cancel();
          harbor.putRuns(11, [passed], updated: DateTime.utc(2026, 12, 10, 9));
          await cards.shows();
          await cards.says(
            (card) => card.pull?.runningChecks == 0,
            what: 'its check passed',
          );

          final opened = await untilDone(
            harbor.world.reviews.get(cards.pageId).first,
            'the review opened again',
          );

          expect(
            [
              before.map((event) => event.checks).nonNulls.first.runningChecks,
              opened.checks,
            ],
            [1, null],
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
