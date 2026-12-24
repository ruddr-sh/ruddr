import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/backend.dart' show Backend;
import 'package:ruddr_flutter/src/model/review.dart';

import '../support/fake_api.dart';
import '../support/heard.dart';
import '../support/review_fixtures.dart' show ReviewPage;
import '../support/told_heads.dart';
import '../support/told_moves.dart';
import 'server_backend_test.dart' show backendOver;

// A review's new head told by what moved in its view and its state (A475;
// S665): it makes, field for field, the review an app from before is told
// whole, and what didn't move is the object it was, a file's lines read
// before among them.

const picker = ToldReview.picker;
const menu = ToldReview.menu;
const pickerTest = ToldReview.pickerTest;
const models = ToldHeads.models;
const base = ToldReview.base;
const first = ToldReview.first;
const second = ToldReview.second;
const third = ToldHeads.third;
const fourth = ToldHeads.fourth;

/// Whether a review is [review], its pushes too, which its own equality leaves
/// out.
Matcher says(Review review) => isA<Review>()
    .having((said) => said, 'its files, commits and state', review)
    .having((said) => said.pushes, 'its pushes', review.pushes);

/// A review as an app follows it, its server's events told by [tell].
class Followed {
  Followed() {
    reviews = Heard(backend.watchReview(ReviewPage.id));
  }

  final api = FakeApi();
  late final Backend backend = backendOver(api);
  late final Heard<Review> reviews;

  void tell(wire.ReviewEvent event) =>
      api.reviewStreams[ReviewPage.id.value]!.last.add(event);

  /// The review once it's told [events], each heard before the next.
  Future<Review> after(List<wire.ReviewEvent> events) async {
    late Review review;
    for (final event in events) {
      final next = reviews.next;
      tell(event);
      review = await next;
    }
    return review;
  }
}

/// The review an app from before has, told [events] whole.
Future<Review> toldWhole(List<wire.ReviewEvent> events) async {
  final older = Followed();
  await pumpEventQueue();
  return older.after(events);
}

/// The lines of [path]'s changes [ids] at [head], as the server reads them.
wire.ReviewChanges linesOf(String path, List<String> ids, String head) =>
    wire.ReviewChanges(
      base: base,
      head: head,
      path: path,
      changes: [
        for (final (at, id) in ids.indexed)
          wire.ReviewChange(
            id: id,
            oldStart: at * 100,
            oldCount: 0,
            newStart: at * 100 + 1,
            newCount: 1,
            added: 1,
            commits: [],
            lines: [
              wire.ReviewLine(
                kind: wire.ReviewLineKind.added,
                newLine: at * 100 + 1,
                text: 'keep($id);',
              ),
            ],
          ),
      ],
    );

/// The commit [sha] as the one that wrote [path]'s changes [ids], read at
/// [head].
wire.ReviewChangeCommits commitsOf(
  String path,
  List<String> ids,
  String head,
  String sha,
) => wire.ReviewChangeCommits(
  base: base,
  head: head,
  path: path,
  changes: [
    for (final id in ids) wire.ReviewChangeWriters(id: id, lines: [sha]),
  ],
);

void main() {
  group(
    "Given a review of lib/picker.dart, lib/menu.dart and test/picker_test.dart, in two commits,",
    () {
      late wire.ReviewEvent snapshot;
      late Followed app;
      late Review before;

      setUp(() async {
        snapshot = ToldReview.bare();
        app = Followed();
        await pumpEventQueue();
        before = await app.after([snapshot]);
      });

      group("when a third commit's head tells the menu changed,", () {
        late Review after;
        late Review whole;

        setUp(() async {
          final files = snapshot.view!.files;
          final head = ToldHeads.after(
            snapshot,
            head: third,
            files: [
              files[0],
              ToldHeads.file(menu, ['m2'], third),
              files[2],
            ],
            commits: [
              ...snapshot.view!.commits,
              ToldHeads.commit(third, 'fix: Close the menu', [menu]),
            ],
          );
          after = await app.after([head.moved]);
          whole = await toldWhole([snapshot, head.whole]);
        });

        test('then the review is the one told whole.', () {
          expect(after, says(whole));
        });

        test("then the menu holds its new change, its row to review.", () {
          expect(
            [
              after.fileAt(menu)!.changes.map((change) => change.id),
              after.state.files.rowOf(menu)!.left,
            ],
            [
              ['m2'],
              1,
            ],
          );
        });

        test(
          'then the other files, the first two commits and their rows are the ones they were.',
          () {
            expect(
              {
                'files': [
                  for (final at in [0, 2])
                    identical(after.files[at], before.files[at]),
                ],
                'commits': [
                  for (final at in [0, 1])
                    identical(after.commits[at], before.commits[at]),
                ],
                'rows': [
                  for (final at in [0, 2])
                    identical(after.state.files[at], before.state.files[at]),
                  for (final at in [0, 1])
                    identical(
                      after.state.commits[at],
                      before.state.commits[at],
                    ),
                ],
              },
              {
                'files': [true, true],
                'commits': [true, true],
                'rows': [true, true, true, true],
              },
            );
          },
        );
      });

      test(
        "when a third commit's head tells lib/models.dart added between the menu and the test, "
        'then the review is the one told whole, the new file in its place.',
        () async {
          final files = snapshot.view!.files;
          final head = ToldHeads.after(
            snapshot,
            head: third,
            files: [
              ...files.take(2),
              ToldHeads.file(models, ['n1'], third),
              files[2],
            ],
            commits: [
              ...snapshot.view!.commits,
              ToldHeads.commit(third, 'feat: List the models', [models]),
            ],
          );
          final after = await app.after([head.moved]);
          final whole = await toldWhole([snapshot, head.whole]);

          expect(after, says(whole));
          expect(
            [for (final file in after.files) file.path],
            [picker, menu, models, pickerTest],
          );
        },
      );

      test(
        "when a third commit's head tells the menu gone, as it takes its change back, "
        'then the review is the one told whole, without the menu and its row.',
        () async {
          final files = snapshot.view!.files;
          final head = ToldHeads.after(
            snapshot,
            head: third,
            files: [files[0], files[2]],
            commits: [
              ...snapshot.view!.commits,
              ToldHeads.commit(third, 'revert: The menu', []),
            ],
          );
          final after = await app.after([head.moved]);
          final whole = await toldWhole([snapshot, head.whole]);

          expect(after, says(whole));
          expect(
            [for (final row in after.state.files) row.key],
            [picker, pickerTest],
          );
        },
      );

      test(
        'when a force push replaces both commits with one, c1 marked before it, '
        'then the review is the one told whole, with the push and the mark, the two commits gone.',
        () async {
          final view = snapshot.view!;
          final marked = snapshot.copyWith(
            kind: wire.ReviewEventKind.state,
            state: snapshot.state!.copyWith(marked: ['c1']),
          );
          final push = wire.ReviewPushView(
            at: DateTime.utc(2026, 11, 6, 17),
            was: second,
            head: third,
            onto: base,
            replaced: [
              for (final commit in view.commits)
                commit.copyWith(files: [], changes: []),
            ],
          );
          final head = ToldHeads.after(
            marked,
            head: third,
            files: [
              ToldHeads.file(picker, ['c1', 'c2'], third),
              ToldHeads.file(menu, ['m1'], third),
              ToldHeads.file(pickerTest, ['t1'], third),
            ],
            commits: [
              ToldHeads.commit(third, 'feat: Pick a model', [
                picker,
                menu,
                pickerTest,
              ]),
            ],
            pushes: [push],
          );
          final after = await app.after([
            ToldReview.moved(marked: ['c1']),
            head.moved,
          ]);
          final whole = await toldWhole([snapshot, marked, head.whole]);

          expect(after, says(whole));
          expect(
            [
              after.state.marked,
              [for (final commit in after.commits) commit.sha],
              [for (final push in after.pushes) push.replaced.length],
            ],
            [
              {'c1'},
              [third],
              [2],
            ],
          );
        },
      );

      test(
        'when two heads and a mark between them come before the app reads the first, '
        'then the review is the one told whole, each move onto the one before it.',
        () async {
          final files = snapshot.view!.files;
          final next = ToldHeads.after(
            snapshot,
            head: third,
            files: [
              files[0],
              ToldHeads.file(menu, ['m2'], third),
              files[2],
            ],
            commits: [
              ...snapshot.view!.commits,
              ToldHeads.commit(third, 'fix: Close the menu', [menu]),
            ],
          );
          final marked = next.whole.copyWith(
            kind: wire.ReviewEventKind.state,
            state: next.state.copyWith(marked: ['m2']),
          );
          final last = ToldHeads.after(
            marked,
            head: fourth,
            files: [
              ...next.view.files,
              ToldHeads.file(models, ['n1'], fourth),
            ],
            commits: [
              ...next.view.commits,
              ToldHeads.commit(fourth, 'feat: List the models', [models]),
            ],
          );

          app
            ..tell(next.moved)
            ..tell(ToldReview.moved(marked: ['m2'], head: third))
            ..tell(last.moved);
          await pumpEventQueue();
          final whole = await toldWhole([
            snapshot,
            next.whole,
            marked,
            last.whole,
          ]);

          expect(app.reviews.said.last, says(whole));
        },
      );

      test(
        'when the connection drops after a head, and comes back with the review whole at the next, '
        'then the head after goes onto that one.',
        () async {
          final view = snapshot.view!;
          ToldHead landed(wire.ReviewEvent before, String sha, String path) =>
              ToldHeads.after(
                before,
                head: sha,
                files: [
                  ...before.view!.files,
                  ToldHeads.file(path, [path], sha),
                ],
                commits: [
                  ...before.view!.commits,
                  ToldHeads.commit(sha, 'feat: Add $path', [path]),
                ],
              );
          final next = landed(snapshot, third, 'lib/a.dart');
          await app.after([next.moved]);

          final opened = app.api.reviewOpened;
          await app.api.close();
          await opened;
          final missed = landed(next.whole, fourth, 'lib/b.dart');
          final again = missed.whole.copyWith(
            kind: wire.ReviewEventKind.snapshot,
          );
          final last = landed(again, view.base, 'lib/c.dart');
          final after = await app.after([again, last.moved]);
          final whole = await toldWhole([again, last.whole]);

          expect(after, says(whole));
          expect(
            [for (final file in after.files.skip(3)) file.path],
            ['lib/a.dart', 'lib/b.dart', 'lib/c.dart'],
          );
        },
      );

      test(
        'when a head comes whole, as its files changed their order, then one by what moved, '
        'then the second goes onto the first.',
        () async {
          final files = snapshot.view!.files;
          final turned = ToldHeads.after(
            snapshot,
            head: third,
            files: [...files.reversed],
          );
          final last = ToldHeads.after(
            turned.whole,
            head: fourth,
            files: [
              ToldHeads.file(pickerTest, ['t2'], fourth),
              ...turned.view.files.skip(1),
            ],
          );
          final after = await app.after([turned.moved, last.moved]);
          final whole = await toldWhole([snapshot, turned.whole, last.whole]);

          expect(turned.moved.kind, wire.ReviewEventKind.head);
          expect(after, says(whole));
        },
      );
    },
  );

  group(
    "Given a review of lib/picker.dart, lib/menu.dart and test/picker_test.dart, the picker's and the menu's lines read, the picker's by the first commit,",
    () {
      late Followed app;
      late ToldHead head;
      late Review before;

      setUp(() async {
        final snapshot = ToldReview.bare();
        app = Followed();
        app.api
          ..reviewChangesOf[(ReviewPage.id.value, picker)] = linesOf(picker, [
            'c1',
            'c2',
          ], second)
          ..reviewChangesOf[(ReviewPage.id.value, menu)] = linesOf(menu, [
            'm1',
          ], second)
          ..reviewChangeCommitsOf[(ReviewPage.id.value, picker)] = commitsOf(
            picker,
            ['c1', 'c2'],
            second,
            first,
          );
        await pumpEventQueue();
        await app.after([snapshot]);
        app.backend
          ..showReviewFile(ReviewPage.id, picker)
          ..showReviewFile(ReviewPage.id, menu);
        await pumpEventQueue();
        before = app.reviews.said.last;
        app.api.calls.clear();
        head = ToldHeads.after(
          snapshot,
          head: third,
          files: [
            snapshot.view!.files[0],
            ToldHeads.file(menu, ['m2'], third),
            snapshot.view!.files[2],
          ],
          commits: [
            ...snapshot.view!.commits,
            ToldHeads.commit(third, 'fix: Close the menu', [menu]),
          ],
        );
      });

      group("when a third commit's head tells the menu changed,", () {
        late Review after;

        setUp(() async {
          after = await app.after([head.moved]);
        });

        test(
          "then the picker is the file it was, its lines in, the first commit's.",
          () {
            final file = after.fileAt(picker)!;

            expect(
              [
                identical(file, before.fileAt(picker)),
                file.linesIn,
                after.writerOf(file, file.changes.first.lines.single),
              ],
              [true, true, first],
            );
          },
        );

        test("then the menu's lines aren't in, to be read again.", () {
          expect(after.fileAt(menu)!.linesIn, isFalse);
        });
      });

      test(
        "when a third commit's head tells the menu changed, and both show again, "
        "then the menu's lines alone are asked of the server.",
        () async {
          await app.after([head.moved]);
          app.backend
            ..showReviewFile(ReviewPage.id, picker)
            ..showReviewFile(ReviewPage.id, menu);
          await pumpEventQueue();

          expect(
            [
              for (final call in app.api.calls)
                if (call.first == 'reviewChanges') call.last,
            ],
            [menu],
          );
        },
      );

      test(
        'when a head tells the menu changed whole, as a server from before does, '
        "then the picker's lines are read again too.",
        () async {
          final after = await app.after([head.whole]);

          expect(after.fileAt(picker)!.linesIn, isFalse);
        },
      );
    },
  );

  test(
    "Given a review with the picker's lines read, who wrote them on its way, "
    "when a third commit's head tells the menu changed, "
    'then who wrote them is asked again at its head, and comes.',
    () async {
      final snapshot = ToldReview.bare();
      final app = Followed();
      final blamed = Completer<wire.ReviewChangeCommits?>();
      app.api
        ..reviewChangesOf[(ReviewPage.id.value, picker)] = linesOf(picker, [
          'c1',
          'c2',
        ], second)
        ..reviewChangeCommitsAnswers[(ReviewPage.id.value, picker)] =
            blamed.future;
      await pumpEventQueue();
      await app.after([snapshot]);
      app.backend.showReviewFile(ReviewPage.id, picker);
      await pumpEventQueue();

      app.api
        ..reviewChangeCommitsAnswers.clear()
        ..reviewChangeCommitsOf[(ReviewPage.id.value, picker)] = commitsOf(
          picker,
          ['c1', 'c2'],
          third,
          first,
        );
      app.tell(
        ToldHeads.after(
          snapshot,
          head: third,
          files: [
            snapshot.view!.files[0],
            ToldHeads.file(menu, ['m2'], third),
            snapshot.view!.files[2],
          ],
        ).moved,
      );
      blamed.complete(commitsOf(picker, ['c1', 'c2'], second, first));
      await pumpEventQueue();
      final after = app.reviews.said.last;
      final file = after.fileAt(picker)!;

      expect(
        (
          known: after.written.knows(file),
          writer: after.writerOf(file, file.changes.first.lines.single),
        ),
        (known: true, writer: first),
      );
    },
  );

  test('Given a review of 40 files in 6 commits, '
      'when 300 heads land on it one after another, each of commits, files that come and go, a rebase or a new order, by chance, '
      'then at each the review is the one an app told it whole has.', () async {
    final chance = Random(475);
    var made = 0;
    String next(String of) => '$of${made++}';
    wire.ReviewFile fileOf(String path) => ToldHeads.file(path, [
      for (var n = chance.nextInt(3); n >= 0; n--) next('change'),
    ], next('sha'));
    wire.ReviewCommit commitOf() =>
        ToldHeads.commit(next('sha'), 'fix: ${next('It')}', []);
    List<T> some<T>(List<T> all) => [
      for (final each in all)
        if (chance.nextInt(10) > 0) each,
    ];
    List<T> with2<T>(List<T> all, T Function() make) {
      final now = [...all];
      for (var n = chance.nextInt(3); n > 0; n--) {
        now.insert(chance.nextInt(now.length + 1), make());
      }
      return now;
    }

    final told = ToldReview.bare();
    final opened = ToldHeads.after(
      told,
      head: second,
      files: [for (var n = 0; n < 40; n++) fileOf(next('lib/file'))],
      commits: [for (var n = 0; n < 6; n++) commitOf()],
    ).whole.copyWith(kind: wire.ReviewEventKind.snapshot);
    final app = Followed();
    final older = Followed();
    await pumpEventQueue();
    await app.after([opened]);
    await older.after([opened]);

    final apart = <int>[];
    final kinds = <wire.ReviewEventKind>{};
    var before = opened;
    for (var n = 0; n < 300; n++) {
      final view = before.view!;
      final rebased = chance.nextInt(12) == 0;
      final turned = chance.nextInt(20) == 0;
      final stay = [
        for (final file in some(view.files))
          chance.nextInt(8) == 0 ? fileOf(file.path) : file,
      ];
      final head = ToldHeads.after(
        before,
        head: next('head'),
        files: with2(
          turned ? [...stay.reversed] : stay,
          () => fileOf(next('lib/file')),
        ),
        commits: rebased
            ? [for (final _ in view.commits) commitOf()]
            : with2(some(view.commits), commitOf),
        marked: [
          for (final file in view.files)
            if (chance.nextInt(4) == 0) file.changes.first.id,
        ],
      );
      kinds.add(head.moved.kind);
      final moved = await app.after([head.moved]);
      final whole = await older.after([head.whole]);
      if (moved != whole || !listEquals(moved.pushes, whole.pushes)) {
        apart.add(n);
      }
      before = head.whole;
    }

    expect(apart, isEmpty);
    expect(kinds, {wire.ReviewEventKind.headMoved, wire.ReviewEventKind.head});
  });
}
