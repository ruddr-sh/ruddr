import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/model/review.dart';
import 'package:ruddr_flutter/src/shell/review_code.dart' show ReviewLineRow;
import 'package:ruddr_flutter/src/shell/review_list.dart';

import '../backend/server_backend_test.dart' show backendOver;
import '../support/app.dart' show deliver;
import '../support/big_review.dart';
import '../support/builds.dart';
import '../support/fake_api.dart';
import '../support/motion.dart' show settle;
import '../support/pages.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';
import '../support/told_heads.dart';
import '../support/told_moves.dart';
import 'review_told_moves_test.dart' show screenOf;

// A review's screen as a new head lands on it, told by what moved (A475;
// S665): the same as with the head told whole, only the rows that moved
// building again, and what you were reading, the list and the file open,
// where it was.

const picker = ToldReview.picker;
const menu = ToldReview.menu;
const second = ToldReview.second;
const third = ToldHeads.third;

/// A commit of the picker's review, [sha].
wire.ReviewCommit commitOf(List<String> files) =>
    ToldHeads.commit(third, 'fix: What the menu lists', files);

/// The app with [ToldReview] given the window, its Files listed, once its
/// server told [head]: what it shows then.
Future<List<String>> shownAt(
  WidgetTester tester,
  wire.ReviewEvent snapshot,
  wire.ReviewEvent head,
) async {
  await tester.pumpWidget(const SizedBox());
  final api = FakeApi();
  await startWithReview(tester, ReviewOverServer(backendOver(api)));
  await openReviewExpanded(tester);
  final stream = api.reviewStreams[ReviewPage.id.value]!.last..add(snapshot);
  await letPageSettle(tester);
  stream.add(head);
  await letPageSettle(tester);
  return screenOf(tester);
}

/// [BigReview] with [files], after the commit [third] on it.
Review committed(Review before, List<ReviewFile> files) => reviewInFolders(
  page: before.page,
  folders: [
    ReviewFolder(
      key: before.folders.single.key,
      name: before.folders.single.name,
      branch: before.folders.single.branch,
      base: before.base,
      head: third,
      started: true,
    ),
  ],
  files: files,
  commits: [
    ...before.commits,
    ReviewCommit(
      sha: third,
      subject: 'fix: What a case answers',
      author: 'app-implementer',
      at: DateTime.utc(2026, 11, 6, 16),
    ),
  ],
);

/// The file at [path] as the commit [third] wrote it, its one change [id].
ReviewFile writtenBy(String path, String id) => ReviewFile(
  path: path,
  folderPath: path,
  status: ReviewFileStatus.added,
  changes: [
    FoldersReview.added(id, ['{}', '{}'], third),
  ],
);

/// Where each file's row of the list stands down the window, by its path.
Map<String, double> rowsShown(WidgetTester tester) => {
  for (final row in inReviewList(find.byType(ReviewFileRow)).evaluate())
    (row.widget as ReviewFileRow).path: (row.renderObject! as RenderBox)
        .localToGlobal(Offset.zero)
        .dy,
};

/// Where each line of the code stands down the window, by its text.
Map<String, double> linesShown(WidgetTester tester) => {
  for (final row in inReviewCode(find.byType(ReviewLineRow)).evaluate())
    (row.widget as ReviewLineRow).row.line.text:
        (row.renderObject! as RenderBox).localToGlobal(Offset.zero).dy,
};

void main() {
  readsSemantics();

  group(
    "Given a review of lib/picker.dart, lib/menu.dart and test/picker_test.dart, in two commits, on its Files,",
    () {
      final snapshot = ToldReview.snapshot();
      final [pickerFile, menuFile, testFile] = snapshot.view!.files;
      final commits = snapshot.view!.commits;

      testWidgets(
        "when a third commit's head tells the menu's change another, "
        'then the review shows what it shows with the head told whole, the menu to review.',
        (tester) async {
          final head = ToldHeads.after(
            snapshot,
            head: third,
            files: [
              pickerFile,
              ToldHeads.file(menu, ['m2', 'm3'], third),
              testFile,
            ],
            commits: [
              ...commits,
              commitOf([menu]),
            ],
          );

          final asWhole = await shownAt(tester, snapshot, head.whole);
          final asMoved = await shownAt(tester, snapshot, head.moved);

          expect(asMoved, asWhole);
          expect(
            asMoved,
            containsAll(['5 changes to review', '$menu to review']),
          );
        },
      );

      testWidgets(
        "when a third commit's head tells lib/models.dart added, "
        'then the review shows what it shows with the head told whole, 4 files in it.',
        (tester) async {
          final head = ToldHeads.after(
            snapshot,
            head: third,
            files: [
              pickerFile,
              menuFile,
              ToldHeads.file(ToldHeads.models, ['n1'], third),
              testFile,
            ],
            commits: [
              ...commits,
              commitOf([ToldHeads.models]),
            ],
          );

          final asWhole = await shownAt(tester, snapshot, head.whole);
          final asMoved = await shownAt(tester, snapshot, head.moved);

          expect(asMoved, asWhole);
          expect(asMoved, contains('${ToldHeads.models} to review'));
        },
      );

      testWidgets(
        "when a third commit's head tells the menu gone, "
        'then the review shows what it shows with the head told whole, without the menu.',
        (tester) async {
          final head = ToldHeads.after(
            snapshot,
            head: third,
            files: [pickerFile, testFile],
            commits: [...commits, commitOf([])],
          );

          final asWhole = await shownAt(tester, snapshot, head.whole);
          final asMoved = await shownAt(tester, snapshot, head.moved);

          expect(asMoved, asWhole);
          expect(asMoved, isNot(contains('$menu to review')));
        },
      );
    },
  );

  testWidgets(
    "Given a review with lib/picker.dart open, its 120 lines read, scrolled 1,000 px down, "
    "when a commit of lib/menu.dart lands, "
    'then the next frame has the same lines where they stood.',
    (tester) async {
      final snapshot = ToldReview.bare();
      final view = snapshot.view!;
      final long = ToldHeads.file(picker, ['long'], second);
      final change = long.changes.single.copyWith(newCount: 120, added: 120);
      final opened = snapshot.copyWith(
        view: view.copyWith(
          files: [
            long.copyWith(changes: [change]),
            ...view.files.skip(1),
          ],
        ),
      );
      final api = FakeApi()
        ..reviewChangesOf[(ReviewPage.id.value, picker)] = wire.ReviewChanges(
          base: view.base,
          head: second,
          path: picker,
          changes: [
            change.copyWith(
              lines: [
                for (var line = 1; line <= 120; line++)
                  wire.ReviewLine(
                    kind: wire.ReviewLineKind.added,
                    newLine: line,
                    text: 'keep($line);',
                  ),
              ],
            ),
          ],
        );
      await startWithReview(tester, ReviewOverServer(backendOver(api)));
      await openReviewExpanded(tester);
      final stream = api.reviewStreams[ReviewPage.id.value]!.last..add(opened);
      await letPageSettle(tester);
      await tester.tap(inReviewList(find.text('picker.dart')));
      await letPageSettle(tester);
      codeScrollOf(tester).jumpTo(1000);
      await letPageSettle(tester);
      final stood = linesShown(tester);

      final head = ToldHeads.after(
        opened,
        head: third,
        files: [
          opened.view!.files.first,
          ToldHeads.file(menu, ['m2'], third),
          opened.view!.files.last,
        ],
        commits: [
          ...view.commits,
          commitOf([menu]),
        ],
      );
      stream.add(head.moved);
      await deliver(tester);

      expect(stood, isNotEmpty);
      expect(linesShown(tester), stood);
    },
  );

  group("Given a review of 5,052 files given the window, on its Files,", () {
    testWidgets(
      "when a commit of desk 1's case 5 lands, "
      "then its row alone builds among the files', and no folder's but its own and those that hold it.",
      (tester) async {
        final review = BigReview.reviewOf();
        final backend = ReviewPage.backend(review: review);
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);
        final case5 = BigReview.paths[4];

        final built = await builtOf<StatelessWidget>(() async {
          backend.tellReview(
            committed(review, [
              for (final file in review.files)
                file.path == case5 ? writtenBy(case5, 'c5 again') : file,
            ]),
          );
          await deliver(tester);
          await letPageSettle(tester);
        });

        expect(
          {
            'files': {
              for (final row in built.whereType<ReviewFileRow>()) row.path,
            },
            'folders': {
              for (final row in built.whereType<ReviewFolderRow>())
                '$case5 '.startsWith('${row.path}/'),
            },
          },
          {
            'files': {case5},
            'folders': {true},
          },
        );
      },
    );

    testWidgets("when a commit adds a file beside desk 1's case 5, "
        "then its row alone builds among the files'.", (tester) async {
      final review = BigReview.reviewOf();
      final backend = ReviewPage.backend(review: review);
      await startWithReview(tester, backend);
      await openReviewExpanded(tester);
      final added = BigReview.paths[4].replaceFirst('05', '05b');

      final built = await builtOf<ReviewFileRow>(() async {
        backend.tellReview(
          committed(review, [
            ...review.files.take(5),
            writtenBy(added, 'c5b'),
            ...review.files.skip(5),
          ]),
        );
        await deliver(tester);
        await letPageSettle(tester);
      });

      expect({for (final row in built) row.path}, {added});
    });

    testWidgets("when a commit adds a file to desk 1 with the list at desk 25, "
        'then every row in sight stands where it stood.', (tester) async {
      final review = BigReview.reviewOf();
      final backend = ReviewPage.backend(review: review);
      await startWithReview(tester, backend);
      await openReviewExpanded(tester);
      await putRowAt(
        tester,
        '${BigReview.deskOf(25)}/calls/${BigReview.caseOf(9)}',
        300,
      );
      final stood = rowsShown(tester);

      backend.tellReview(
        committed(review, [
          writtenBy('${BigReview.deskOf(1)}/answers/again.json', 'again'),
          ...review.files,
        ]),
      );
      await deliver(tester);
      await settle(tester);

      expect(stood, isNotEmpty);
      expect(rowsShown(tester), stood);
    });

    testWidgets(
      "when a commit adds 40 files to desk 1 with the list at desk 25, "
      'then every row in sight stands where it stood, in the first frame and once it is still.',
      (tester) async {
        final review = BigReview.reviewOf();
        final backend = ReviewPage.backend(review: review);
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);
        await putRowAt(
          tester,
          '${BigReview.deskOf(25)}/calls/${BigReview.caseOf(9)}',
          300,
        );
        final stood = rowsShown(tester);

        backend.tellReview(
          committed(review, [
            for (var n = 10; n < 50; n++)
              writtenBy('${BigReview.deskOf(1)}/answers/again_$n.json', '$n'),
            ...review.files,
          ]),
        );
        await deliver(tester);
        final first = rowsShown(tester);
        await settle(tester);

        expect(stood, isNotEmpty);
        expect([first, rowsShown(tester)], [stood, stood]);
      },
    );

    testWidgets(
      "when a commit removes desk 1's first 40 files with the list at desk 25, "
      'then every row in sight stands where it stood, in the first frame and once it is still.',
      (tester) async {
        final review = BigReview.reviewOf();
        final backend = ReviewPage.backend(review: review);
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);
        await putRowAt(
          tester,
          '${BigReview.deskOf(25)}/calls/${BigReview.caseOf(9)}',
          300,
        );
        final stood = rowsShown(tester);

        backend.tellReview(committed(review, [...review.files.skip(40)]));
        await deliver(tester);
        final first = rowsShown(tester);
        await settle(tester);

        expect(stood, isNotEmpty);
        expect([first, rowsShown(tester)], [stood, stood]);
      },
    );

    testWidgets(
      "when a commit of desk 1's case 5 lands with desk 1's answers folded, "
      'then they stay folded.',
      (tester) async {
        final review = BigReview.reviewOf();
        final backend = ReviewPage.backend(review: review);
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);
        final answers = '${BigReview.deskOf(1)}/answers';
        await tester.tap(treeRowAt(answers));
        await letPageSettle(tester);

        backend.tellReview(
          committed(review, [
            for (final file in review.files)
              file.path == BigReview.paths[4]
                  ? writtenBy(file.path, 'c5 again')
                  : file,
          ]),
        );
        await deliver(tester);
        await letPageSettle(tester);

        expect(
          [
            tester.widget<ReviewFolderRow>(treeRowAt(answers)).open,
            treeRowAt(BigReview.paths[4]).evaluate(),
          ],
          [false, isEmpty],
        );
      },
    );
  });
}
