import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../chats/support/model_world.dart' show ModelStream;
import '../github/support/harbor_pulls.dart' hide rowsHeld;
import '../github/support/pull_shapes.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/mooring_review.dart' show mooringOpened, mooringUpdated;
import 'support/pull_cards.dart';
import 'support/work_events.dart';

/// A PR's review's card in the chat and its row in Work say how the PR stands,
/// and are told as it moves (S1022; review.md, *A PR's card in the chat says how
/// it stands*, *Its row in Work says the same*), on a fake GitHub with a made-up
/// PR of a made-up harbor.
void main() {
  withServerpod(
    'How a PR stands, on its card and its row',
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

      /// harbor's open PR #11 by tove, a [draft] or not, asking [requested] to
      /// review it, its last commit's checks [runs] (mechanics only).
      HarborPull mooring({
        required List<Map<String, Object?>> runs,
        bool draft = false,
        List<String> requested = const [],
      }) => HarborPull(
        11,
        title: 'Moor the ferry',
        author: 'tove',
        association: 'CONTRIBUTOR',
        at: mooringOpened,
        draft: draft,
        requested: requested,
        runs: runs,
      );

      /// What a device that shows [cards]' chat is told, and what one with its
      /// project's Work open is, once the card says [stands] and the server
      /// asked GitHub twice more since, so that nothing of its opening is on
      /// its way (mechanics only).
      Future<({ModelStream stream, List<WorkEvent> work})> heard(
        PullCards cards, {
        required String stands,
      }) async {
        final world = cards.harbor.world;
        final stream = cards.harbor.models!.watch(app: 1, cards: true);
        await stream.modelOf(cards.chat.chatId);
        final work = await followingWork(
          world.reviews.work(world.projectOf(cards.chat)),
        );
        await cards.shows();
        await cards.says(
          (card) => standsLine(card.pull) == stands,
          what: 'the card to say "$stands"',
        );
        await cards.asked(2);
        return (stream: stream, work: work);
      }

      group(
        'Given tove\'s open PR #11, whose one check runs, under review in a chat that a device shows, its project\'s Work open there too, '
        'and another chat of the same device,',
        () {
          late HarborPulls harbor;
          late PullCards cards;
          late Teammate shore;
          late ModelStream stream;
          late List<WorkEvent> work;

          setUp(() async {
            harbor = await harborPulls(
              sessionBuilder,
              models: true,
              pullEvery: minute,
            );
            await harbor.put([
              mooring(runs: [running]),
            ], updated: mooringUpdated);
            cards = await PullCards.open(harbor);
            shore = await harbor.world.coordinatorOf('shore');
            (:stream, :work) = await heard(
              cards,
              stands: 'open · 0 of 1 checks done, 0 failed · No reviewer',
            );
          });

          group('when the check passes,', () {
            late int heardThen;
            late int workThen;

            setUp(() async {
              heardThen = stream.events.length;
              workThen = work.length;
              harbor.putRuns(11, [
                passed,
              ], updated: DateTime.utc(2026, 12, 10, 9));
              await until(
                () =>
                    cards.cardsMoved(stream, past: heardThen).isNotEmpty &&
                    cards.rowsMoved(work, past: workThen).isNotEmpty,
                what: 'the card and the row told',
              );
              await cards.asked(3);
            });

            test('then the chat is told its card once, its check passed.', () {
              expect(
                [
                  for (final card in cards.cardsMoved(stream, past: heardThen))
                    standsLine(card.pull),
                ],
                ['open · 1 of 1 checks done, 0 failed · No reviewer'],
              );
            });

            test('then Work is told its row once, saying the same.', () {
              expect(
                [
                  for (final row in cards.rowsMoved(work, past: workThen))
                    standsLine(row.pull),
                ],
                ['open · 1 of 1 checks done, 0 failed · No reviewer'],
              );
            });

            test('then the other chat is told nothing.', () {
              expect(
                stream.events
                    .skip(heardThen)
                    .where((event) => event.chatId == shore.chatId),
                isEmpty,
              );
            });
          });

          group('when you approve it on GitHub,', () {
            late int heardThen;
            late int workThen;

            setUp(() async {
              heardThen = stream.events.length;
              workThen = work.length;
              harbor.github
                ..putList(
                  '${HarborPulls.api}/issues/11/timeline',
                  [
                    reviewedEvent(
                      id: 41,
                      who: 'sam',
                      at: DateTime.utc(2026, 12, 10, 10),
                      state: 'approved',
                      body: '',
                      commit: harbor.heads[11]!,
                      repository: HarborPulls.repository,
                      number: 11,
                    ),
                  ],
                  modified: DateTime.utc(2026, 12, 10, 10),
                )
                ..movePull(HarborPulls.repository, 11, (pull) => pull);
              await until(
                () =>
                    cards.cardsMoved(stream, past: heardThen).isNotEmpty &&
                    cards.rowsMoved(work, past: workThen).isNotEmpty,
                what: 'the card and the row told',
              );
              await cards.asked(3);
            });

            test('then the chat is told its card once, approved.', () {
              expect(
                [
                  for (final card in cards.cardsMoved(stream, past: heardThen))
                    standsLine(card.pull),
                ],
                ['open · 0 of 1 checks done, 0 failed · Approved · approved'],
              );
            });

            test('then Work is told its row once, saying the same.', () {
              expect(
                [
                  for (final row in cards.rowsMoved(work, past: workThen))
                    standsLine(row.pull),
                ],
                ['open · 0 of 1 checks done, 0 failed · Approved · approved'],
              );
            });
          });
        },
      );

      group(
        'Given tove\'s draft PR #11, whose one check passed, under review in a chat that a device shows, its project\'s Work open there too, '
        'when it is marked ready on GitHub,',
        () {
          late HarborPulls harbor;
          late PullCards cards;
          late ModelStream stream;
          late List<WorkEvent> work;
          late int heardThen;
          late int workThen;

          setUp(() async {
            harbor = await harborPulls(
              sessionBuilder,
              models: true,
              pullEvery: minute,
            );
            await harbor.put([
              mooring(runs: [passed], draft: true),
            ], updated: mooringUpdated);
            cards = await PullCards.open(harbor);
            (:stream, :work) = await heard(
              cards,
              stands: 'draft · 1 of 1 checks done, 0 failed · No reviewer',
            );
            heardThen = stream.events.length;
            workThen = work.length;
            harbor.github.movePull(
              HarborPulls.repository,
              11,
              (pull) => {...pull, 'draft': false},
            );
            await until(
              () =>
                  cards.cardsMoved(stream, past: heardThen).isNotEmpty &&
                  cards.rowsMoved(work, past: workThen).isNotEmpty,
              what: 'the card and the row told',
            );
            await cards.asked(3);
          });

          test('then the chat is told its card once, open.', () {
            expect(
              [
                for (final card in cards.cardsMoved(stream, past: heardThen))
                  standsLine(card.pull),
              ],
              ['open · 1 of 1 checks done, 0 failed · No reviewer'],
            );
          });

          test('then Work is told its row once, saying the same.', () {
            expect(
              [
                for (final row in cards.rowsMoved(work, past: workThen))
                  standsLine(row.pull),
              ],
              ['open · 1 of 1 checks done, 0 failed · No reviewer'],
            );
          });
        },
      );

      test(
        'Given tove\'s open PR #11, which asks for your review, under review in a chat that a device shows, '
        'when you make it a draft from Ruddr, '
        'then the first card the chat is told is a draft\'s, and its move is no longer yours.',
        () async {
          final harbor = await harborPulls(
            sessionBuilder,
            models: true,
            pullEvery: minute,
          );
          await harbor.put([
            mooring(runs: [passed], requested: ['sam']),
          ], updated: mooringUpdated);
          final cards = await PullCards.open(harbor);
          final (:stream, work: _) = await heard(
            cards,
            stands:
                'open · 1 of 1 checks done, 0 failed · Review requested · yours',
          );
          final heardThen = stream.events.length;

          await harbor.world.reviews.pullAct(
            PullRequestPlace(pageId: cards.pageId),
            PullRequestAct.draft,
          );
          await until(
            () => cards.cardsMoved(stream, past: heardThen).isNotEmpty,
            what: 'the card told',
          );

          expect(
            standsLine(cards.cardsMoved(stream, past: heardThen).first.pull),
            'draft · 1 of 1 checks done, 0 failed · Review requested',
          );
        },
      );

      test(
        'Given tove\'s draft PR #11, which asks for your review, under review in a chat that a device shows, '
        'when you mark it ready from Ruddr, '
        'then the first card the chat is told is open, and its move is yours.',
        () async {
          final harbor = await harborPulls(
            sessionBuilder,
            models: true,
            pullEvery: minute,
          );
          await harbor.put([
            mooring(runs: [passed], draft: true, requested: ['sam']),
          ], updated: mooringUpdated);
          final cards = await PullCards.open(harbor);
          final (:stream, work: _) = await heard(
            cards,
            stands: 'draft · 1 of 1 checks done, 0 failed · Review requested',
          );
          final heardThen = stream.events.length;

          await harbor.world.reviews.pullAct(
            PullRequestPlace(pageId: cards.pageId),
            PullRequestAct.ready,
          );
          await until(
            () => cards.cardsMoved(stream, past: heardThen).isNotEmpty,
            what: 'the card told',
          );

          expect(
            standsLine(cards.cardsMoved(stream, past: heardThen).first.pull),
            'open · 1 of 1 checks done, 0 failed · Review requested · yours',
          );
        },
      );

      group(
        'Given tove\'s open PR #11, whose one commit writes lib/dock.dart\'s one line anew, under review in a chat that a device shows, its project\'s Work open there too, '
        'and your note on that line answered, '
        'when it merges on GitHub,',
        () {
          late HarborPulls harbor;
          late PullCards cards;
          late ModelStream stream;
          late List<WorkEvent> work;
          late int heardThen;
          late int workThen;

          setUp(() async {
            harbor = await harborPulls(
              sessionBuilder,
              models: true,
              typesNotes: true,
              pullEvery: minute,
            );
            await harbor.put([
              mooring(runs: [passed]),
            ], updated: mooringUpdated);
            cards = await PullCards.open(harbor);
            final world = harbor.world;
            await world.pages.note(
              cards.pageId,
              version: 0,
              path: 'lib/dock.dart:1',
              element: '',
              address: harbor.heads[11],
              text: 'Why moor here?',
            );
            await world.pages.sendNotes(cards.pageId);
            await world.pages.reply(
              cards.chat.token,
              '${PullCards.topic}/n1',
              'It is the lee side.',
            );
            (:stream, :work) = await heard(
              cards,
              stands: 'open · 1 of 1 checks done, 0 failed · No reviewer',
            );
            heardThen = stream.events.length;
            workThen = work.length;
            harbor.closeWhole(
              11,
              at: DateTime.utc(2026, 12, 11, 9),
              merged: true,
            );
            await until(
              () => rowsHeld(work)['pr:${cards.pageId}']?.closed != null,
              what: 'the row to close',
            );
            // Past its review's work, then past what the chat was told before
            // your read of the answer.
            await world.reviews.opened(cards.pageId);
            await world.pages.read(cards.pageId, 'n1');
            await stream.until(
              (events) => events
                  .skip(heardThen)
                  .any(
                    (event) =>
                        event.pageMove?.pageId == cards.pageId &&
                        event.pageMove?.page?.waits == null,
                  ),
              what: 'the page with no answer waiting',
            );
          });

          test(
            'then the chat is told its card once, merged, with its one commit, its one file and its lines.',
            () {
              expect(
                [
                  for (final card in cards.cardsMoved(stream, past: heardThen))
                    [
                      card.pull?.state,
                      card.pull?.checks,
                      card.pull?.move,
                      card.commits,
                      card.size?.files,
                      card.size?.added,
                      card.size?.removed,
                      card.group,
                    ],
                ],
                [
                  [
                    PullRequestState.merged,
                    null,
                    null,
                    1,
                    1,
                    1,
                    1,
                    ReviewGroup.reviewed,
                  ],
                ],
              );
            },
          );

          test(
            'then its row in Work is under Reviewed, merged, with its one file and its lines.',
            () {
              final row = rowsHeld(work)['pr:${cards.pageId}']!;

              expect(
                [
                  row.group,
                  row.closed,
                  row.pull?.state,
                  row.files,
                  row.added,
                  row.removed,
                ],
                [
                  ReviewGroup.reviewed,
                  ReviewClose.merged,
                  PullRequestState.merged,
                  1,
                  1,
                  1,
                ],
              );
            },
          );

          test('then Work is told it merged once.', () {
            expect(
              [
                for (final row in cards.rowsMoved(work, past: workThen))
                  if (row.waits != null) (row.closed, row.pull?.state),
              ],
              [(ReviewClose.merged, PullRequestState.merged)],
            );
          });
        },
      );

      group(
        'Given tove\'s open PR #11, whose one check passed and that you approved, under review in a chat that a device shows, '
        'when the server starts again, and asks GitHub of it three times,',
        () {
          late PullCards cards;
          late Object? before;
          late List<Object?> after;

          setUp(() async {
            final harbor = await harborPulls(sessionBuilder, pullEvery: minute);
            await harbor.put([
              mooring(runs: [passed]),
            ], updated: mooringUpdated);
            harbor.github.putList('${HarborPulls.api}/issues/11/timeline', [
              reviewedEvent(
                id: 41,
                who: 'sam',
                at: DateTime.utc(2026, 12, 10, 10),
                state: 'approved',
                body: '',
                commit: harbor.heads[11]!,
                repository: HarborPulls.repository,
                number: 11,
              ),
            ], modified: mooringUpdated);
            cards = await PullCards.open(harbor);
            await cards.shows();
            await cards.says(
              (card) =>
                  standsLine(card.pull) ==
                  'open · 1 of 1 checks done, 0 failed · Approved · approved',
              what: 'the card to say it is approved',
            );
            await cards.asked(2);
            before = onWire(await cards.card());
            await harbor.restart();
            after = [onWire(await cards.card())];
            final moved = harbor.world.pages.moved.listen((pageId) async {
              if (pageId == cards.pageId) {
                after.add(onWire(await cards.card()));
              }
            });
            addTearDown(moved.cancel);
            await cards.asked(3);
            after.add(onWire(await cards.card()));
          });

          test('then its card says all along what it said before.', () {
            expect(after, everyElement(before));
          });
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
