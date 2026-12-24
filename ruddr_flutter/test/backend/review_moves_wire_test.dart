import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/model/review.dart';

import '../support/fake_api.dart';
import '../support/heard.dart';
import '../support/review_fixtures.dart' show ReviewPage;
import '../support/told_moves.dart';
import 'server_backend_test.dart' show backendOver;

// A review's state told by what moved (A462; S626): each `moved` event's
// marks, rows and lists go onto the state the app holds, so that it stands
// as the server's whole state says, what didn't move being the objects it
// was.

const picker = ToldReview.picker;
const menu = ToldReview.menu;
const pickerTest = ToldReview.pickerTest;
const first = ToldReview.first;
const second = ToldReview.second;
const toReview = wire.ReviewGroup.toReview;
const reviewed = wire.ReviewGroup.reviewed;
const waitingOnYou = wire.ReviewGroup.waitingOnYou;
const row = ToldReview.row;
const moved = ToldReview.moved;
const whole = ToldReview.whole;
const stateOf = ToldReview.stateOf;

/// Each of [rows], as `lib/menu.dart toReview 0/1`.
List<String> rowsOf(Iterable<ReviewRow> rows) => [
  for (final row in rows)
    '${row.key} ${row.group.name} ${row.marked}/${row.changes}',
];

void main() {
  group(
    "Given a review of lib/picker.dart's c1 and c2, lib/menu.dart's m1 and test/picker_test.dart's t1, in two commits, the second's lens not read yet, nothing marked,",
    () {
      late FakeApi api;
      late Heard<Review> reviews;
      late Review before;

      void tell(wire.ReviewEvent event) =>
          api.reviewStreams[ReviewPage.id.value]!.last.add(event);

      // The state the same review stands at in an app told [state] whole.
      Future<ReviewState> toldWhole(wire.ReviewState state) async {
        final older = FakeApi();
        final heard = Heard(backendOver(older).watchReview(ReviewPage.id));
        await pumpEventQueue();
        older.reviewStreams[ReviewPage.id.value]!.last
          ..add(ToldReview.snapshot())
          ..add(whole(state));
        await heard.next;
        return (await heard.next).state;
      }

      setUp(() async {
        api = FakeApi();
        reviews = Heard(backendOver(api).watchReview(ReviewPage.id));
        await pumpEventQueue();
        tell(ToldReview.snapshot());
        before = await reviews.next;
      });

      group(
        "when a move tells c1 marked, with the picker's row and the first commit's,",
        () {
          late Review after;
          late ReviewState told;

          setUp(() async {
            final files = [row(picker, toReview, marked: 1, of: 2)];
            final commits = [row(first, toReview, marked: 1, of: 2)];
            tell(moved(marked: ['c1'], files: files, commits: commits));
            after = await reviews.next;
            told = await toldWhole(
              stateOf(marked: ['c1'], rows: [...files, ...commits]),
            );
          });

          test('then the review stands as the whole state says.', () {
            expect(after.state, told);
          });

          test(
            "then the menu's row and the second commit's are the rows they were.",
            () {
              expect(
                [
                  identical(after.state.files[1], before.state.files[1]),
                  identical(after.state.commits[1], before.state.commits[1]),
                ],
                [true, true],
              );
            },
          );

          test(
            'then its files, its commits and its lists are the ones they were.',
            () {
              expect(
                {
                  'files': identical(after.files, before.files),
                  'commits': identical(after.commits, before.commits),
                  'since': identical(after.state.since, before.state.since),
                  'places': identical(after.state.places, before.state.places),
                  'parts': identical(after.state.parts, before.state.parts),
                },
                {
                  'files': true,
                  'commits': true,
                  'since': true,
                  'places': true,
                  'parts': true,
                },
              );
            },
          );
        },
      );

      test(
        "when moves tell c1 marked, then its mark taken back, each with the picker's row, "
        'then the picker has both of its changes left, with no mark.',
        () async {
          tell(
            moved(
              marked: ['c1'],
              files: [row(picker, toReview, marked: 1, of: 2)],
            ),
          );
          await reviews.next;
          tell(
            moved(
              unmarked: ['c1'],
              files: [row(picker, toReview, marked: 0, of: 2)],
            ),
          );
          final after = await reviews.next;

          expect(
            [after.state.marked, after.state.files.rowOf(picker)!.left],
            [isEmpty, 2],
          );
        },
      );

      test(
        "when moves tell t1's two parts marked, then its first taken back, "
        'then the review holds the second alone, and no change marked.',
        () async {
          tell(moved(parts: ['t1@1-1', 't1@2-2']));
          await reviews.next;
          tell(moved(partsGone: ['t1@1-1']));
          final after = await reviews.next;

          expect(
            [after.state.parts, after.state.marked],
            [
              {'t1@2-2'},
              isEmpty,
            ],
          );
        },
      );

      test(
        "when moves tell t1's first part marked, then t1 marked whole with that part gone, "
        'then the review holds t1 marked and no part.',
        () async {
          tell(moved(parts: ['t1@1-1']));
          await reviews.next;
          tell(moved(marked: ['t1'], partsGone: ['t1@1-1']));
          final after = await reviews.next;

          expect(
            [after.state.marked, after.state.parts],
            [
              {'t1'},
              isEmpty,
            ],
          );
        },
      );

      test(
        "when a move tells where your note n1 stands, on the picker's line 1 at the head, "
        'then the review has it there.',
        () async {
          tell(
            moved(
              lines: [
                wire.ReviewNoteLines(
                  note: 'n1',
                  path: '$picker:1',
                  side: wire.ReviewSide.head,
                ),
              ],
            ),
          );
          final after = await reviews.next;

          expect(after.state.places, {
            'n1': (path: '$picker:1', side: CodeSide.head),
          });
        },
      );

      test('when a move tells the ask you wrote on your phone, '
          'then the review stands as the whole state says.', () async {
        const ask = 'Review the picker, then answer in its threads.';
        tell(moved(ask: ask));
        final after = await reviews.next;

        expect(after.state, await toldWhole(stateOf(ask: ask)));
      });

      test(
        "when a move tells the picker's row waiting on you, as its agent answered your note, "
        'then the picker alone waits on you, in its place.',
        () async {
          tell(moved(files: [row(picker, waitingOnYou, marked: 0, of: 2)]));
          final after = await reviews.next;

          expect(rowsOf(after.state.files), [
            '$picker waitingOnYou 0/2',
            '$menu toReview 0/1',
            '$pickerTest toReview 0/1',
          ]);
        },
      );

      test('when a move tells you saw it at its head, with no commit since, '
          'then the review stands as the whole state says.', () async {
        final at = DateTime.utc(2026, 11, 6, 15);
        final seen = [
          wire.ReviewSeen(folder: '', head: second, after: second, at: at),
        ];
        tell(moved(seenHead: second, seenAt: at, seen: seen, since: []));
        final after = await reviews.next;
        final told = await toldWhole(
          stateOf(seenHead: second, seenAt: at, seen: seen, since: []),
        );

        expect(after.state, told);
      });

      test(
        "when a move tells the second commit's row counted, as its lens was read, "
        'then that commit counts its two changes, and the first stands as it was.',
        () async {
          tell(moved(commits: [row(second, toReview, marked: 0, of: 2)]));
          final after = await reviews.next;

          expect(rowsOf(after.state.commits), [
            '$first toReview 0/2',
            '$second toReview 0/2',
          ]);
        },
      );

      test('when moves tell m1 marked, then its base exported, '
          'then the review names that base, m1 marked still.', () async {
        tell(moved(marked: ['m1']));
        await reviews.next;
        tell(moved(resolvedBases: [ToldReview.base]));
        final after = await reviews.next;

        expect(
          [after.state.resolvedBases, after.state.marked],
          [
            {ToldReview.base},
            {'m1'},
          ],
        );
      });

      test(
        'when a move tells c1 marked here, then another m1 marked on your phone, '
        'then the review holds both marks and both rows.',
        () async {
          tell(
            moved(
              marked: ['c1'],
              files: [row(picker, toReview, marked: 1, of: 2)],
            ),
          );
          await reviews.next;
          tell(
            moved(
              marked: ['m1'],
              files: [row(menu, reviewed, marked: 1, of: 1)],
            ),
          );
          final after = await reviews.next;

          expect(
            [after.state.marked, rowsOf(after.state.files)],
            [
              {'c1', 'm1'},
              [
                '$picker toReview 1/2',
                '$menu reviewed 1/1',
                '$pickerTest toReview 0/1',
              ],
            ],
          );
        },
      );

      test(
        'when a move tells c1 marked, then the state comes whole with c2 marked alone, then a move tells m1 marked, '
        'then the review holds c2 and m1, the last move going onto the whole state.',
        () async {
          tell(moved(marked: ['c1']));
          await reviews.next;
          tell(whole(stateOf(marked: ['c2'])));
          await reviews.next;
          tell(moved(marked: ['m1']));
          final after = await reviews.next;

          expect(after.state.marked, {'c2', 'm1'});
        },
      );

      test(
        'when a server from before moves tells the state whole with c1 marked, '
        'then the review stands as it says.',
        () async {
          tell(
            whole(
              stateOf(
                marked: ['c1'],
                rows: [row(picker, toReview, marked: 1, of: 2)],
              ),
            ),
          );
          final after = await reviews.next;

          expect(
            [after.state.marked, rowsOf(after.state.files)],
            [
              {'c1'},
              [
                '$picker toReview 1/2',
                '$menu toReview 0/1',
                '$pickerTest toReview 0/1',
              ],
            ],
          );
        },
      );

      test(
        'when the connection drops after a move, '
        "then the server's next snapshot gives the state whole, and the next move goes onto it.",
        () async {
          tell(moved(marked: ['c1']));
          await reviews.next;
          final opened = api.reviewOpened;
          await api.close();
          await opened;
          tell(ToldReview.snapshot());
          await reviews.next;
          tell(moved(marked: ['m1']));
          final after = await reviews.next;

          expect(after.state.marked, {'m1'});
        },
      );
    },
  );

  test(
    'Given the server watching a review, '
    'when a move comes before its snapshot, '
    'then the app waits for the snapshot, which gives the review whole.',
    () async {
      final api = FakeApi();
      final reviews = Heard(backendOver(api).watchReview(ReviewPage.id));
      await pumpEventQueue();

      api.reviewStreams[ReviewPage.id.value]!.last.add(moved(marked: ['c1']));
      await pumpEventQueue();

      expect(reviews.said, isEmpty);
    },
  );
}
