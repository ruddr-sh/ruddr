import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/files.dart' show FilesFile;
import 'package:ruddr_flutter/src/model/review.dart';
import 'package:ruddr_flutter/src/shell/rail_state.dart' show ProjectPage;

import '../support/app.dart';
import '../support/code_cursor.dart' show pathBarIn;
import '../support/decision_fixtures.dart' show DecisionsPage;
import '../support/files_fixtures.dart';
import '../support/fixtures.dart' show Projects;
import '../support/handed_view.dart';
import '../support/pages.dart';
import '../support/pull_review_fixtures.dart';
import '../support/review_fixtures.dart';
import '../support/review_quay.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';
import '../support/threads.dart' show iconNamed;
import '../support/work_fixtures.dart';
import 'code_door_test.dart' show openCodeDoor, showDoorsFiles;
import 'files_tree_fold_test.dart' show treeButton;
import 'reopen_view_test.dart' show clickReopen;

// Ruddr opens with the code you read where you left it (L630; shell.md,
// *Opens where you left it*): a review's and Files', at its line, a file
// whole or with its folds open, a Markdown file's page as far down, however
// the last window ended: by Reopen, by you or by a power cut.

/// How far down the window Files' line reading [text] stands.
double _topInFiles(WidgetTester tester, String text) =>
    tester.getTopLeft(filesLineText(text)).dy;

/// Scrolls Files' code until its line reading [text] stands at its top.
Future<double> _readInFiles(WidgetTester tester, String text) async {
  await putAtTopOf(tester, filesCode, text);
  return _topInFiles(tester, text);
}

void main() {
  readsSemantics();

  group(
    "Given the review docked beside Design pages on quay.dart, its line 120 under the bar,",
    () {
      late FakeBackend backend;
      late FakeHandedView kept;

      setUp(() {
        backend = ReviewPage.backend(
          review: quayAtSecond,
          commitTexts: {
            (ReviewPage.second, 'quay-second'): quayLines.join('\n'),
          },
        );
        kept = FakeHandedView();
      });

      /// Opens quay.dart in the docked review, and scrolls it to its line
      /// 120: how far down the window that line stands.
      Future<double> readTo120(WidgetTester tester) async {
        await startRuddr(tester, backend, kept: kept);
        await showChat(tester, ReviewPage.chat.id);
        await openReviewDockedOnFile(tester, 'quay.dart');
        await letItRest(tester);
        await putUnderTheBar(tester, 'berth120');
        return topOfCode(tester, 'berth120');
      }

      testWidgets('when Ruddr is closed and started again, '
          'then its line 120 stands where it stood.', (tester) async {
        final stood = await readTo120(tester);

        await closeRuddr(tester);
        await startRuddr(tester, backend, kept: kept);

        expect(topOfCode(tester, 'berth120'), moreOrLessEquals(stood));
      });

      testWidgets(
        'when Expand and then its ✕ are clicked, Ruddr is closed and started again, and Design pages is opened, '
        'then its line 120 stands where it stood.',
        (tester) async {
          final stood = await readTo120(tester);

          await tester.tap(iconNamed('Expand'));
          await letPageSettle(tester);
          await tester.tap(iconNamed('Close the panel'));
          await letPageSettle(tester);
          await closeRuddr(tester);
          await startRuddr(tester, backend, kept: kept);
          await showChat(tester, ReviewPage.chat.id);
          await letPageSettle(tester);

          expect(topOfCode(tester, 'berth120'), moreOrLessEquals(stood));
        },
      );

      testWidgets(
        'when it rests, the power goes with no goodbye, and Ruddr is started again, '
        'then its line 120 stands where it stood.',
        (tester) async {
          final stood = await readTo120(tester);

          await letItRest(tester);
          await startRuddr(tester, backend, kept: kept);

          expect(topOfCode(tester, 'berth120'), moreOrLessEquals(stood));
        },
      );

      testWidgets(
        'when another chat is opened, Ruddr is closed and started again, and Design pages is opened, '
        'then its line 120 stands where it stood.',
        (tester) async {
          final stood = await readTo120(tester);

          await showChat(tester, DecisionsPage.brief.id);
          await letPageSettle(tester);
          await closeRuddr(tester);
          await startRuddr(tester, backend, kept: kept);
          await showChat(tester, ReviewPage.chat.id);
          await letPageSettle(tester);

          expect(topOfCode(tester, 'berth120'), moreOrLessEquals(stood));
        },
      );

      testWidgets('when it scrolls ten times without resting, then rests, '
          'then its place is written once, as it rests.', (tester) async {
        await readTo120(tester);
        await letItRest(tester);
        final before = kept.writes;

        for (var notch = 0; notch < 10; notch++) {
          codeScrollOf(tester).jumpTo(codeScrollOf(tester).pixels + 40);
          await tester.pump(const Duration(milliseconds: 16));
        }
        final scrolling = kept.writes;
        await letItRest(tester);

        expect(
          (scrolling: scrolling - before, rested: kept.writes - before),
          (scrolling: 0, rested: 1),
        );
      });

      testWidgets(
        "when Ruddr is closed, an agent's third commit writes sixty lines over the file's first, and Ruddr is started again, "
        'then the line it read stands where it stood, 180 now.',
        (tester) async {
          final stood = await readTo120(tester);

          await closeRuddr(tester);
          backend.tellReview(sixtyOverQuay(1));
          await startRuddr(tester, backend, kept: kept);

          expect(
            (
              moved: topOfCode(tester, 'berth120').round() - stood.round(),
              is180: codeLineAt(quayPath, 180).evaluate().length,
            ),
            (moved: 0, is180: 1),
          );
        },
      );

      testWidgets(
        "when Ruddr is closed, an agent's third commit writes sixty lines over the file's first, the commit read before gone from the review, and Ruddr is started again, "
        'then its line 120 now stands where the one it read stood.',
        (tester) async {
          final stood = await readTo120(tester);

          await closeRuddr(tester);
          backend.reviewCommitTextsGiven.clear();
          backend.tellReview(sixtyOverQuay(1));
          await startRuddr(tester, backend, kept: kept);

          expect(
            tester.getTopLeft(codeLineAt(quayPath, 120)).dy,
            moreOrLessEquals(stood),
          );
        },
      );

      testWidgets(
        "when Ruddr is closed, an agent's third commit leaves the file its first fifty lines, and Ruddr is started again, "
        'then its last line is in sight.',
        (tester) async {
          await readTo120(tester);

          await closeRuddr(tester);
          backend.tellReview(
            withQuay(
              quayLines.take(50).toList(),
              blob: 'quay-third',
              at3: true,
            ),
          );
          await startRuddr(tester, backend, kept: kept);

          expect(codeLine('berth50').hitTestable(), findsOneWidget);
        },
      );

      testWidgets(
        "when Ruddr is closed, an agent's third commit takes the file out of the review, and Ruddr is started again, "
        'then the review shows with none of its lines.',
        (tester) async {
          await readTo120(tester);

          await closeRuddr(tester);
          backend.tellReview(ReviewPage.atThird());
          await startRuddr(tester, backend, kept: kept);

          expect(
            (
              review: theReview.evaluate().length,
              lines: inReview(find.textContaining('berth')).evaluate().length,
            ),
            (review: 1, lines: 0),
          );
        },
      );

      testWidgets(
        'when Ruddr is closed, the review closed meanwhile, and Ruddr is started again, '
        'then the review shows with none of its code.',
        (tester) async {
          await readTo120(tester);

          await closeRuddr(tester);
          backend.tellPage(
            ReviewPage.id,
            backend
                .pageViewOf(ReviewPage.id)!
                .gained(PullReview.closeAs(ReviewClose.closed)),
          );
          await startRuddr(tester, backend, kept: kept);

          expect(
            (
              review: theReview.evaluate().length,
              lines: inReview(find.textContaining('berth')).evaluate().length,
            ),
            (review: 1, lines: 0),
          );
        },
      );

      testWidgets(
        'when Ruddr is closed and started again, and the file is then clicked in the list, '
        'then it shows from its first line.',
        (tester) async {
          await readTo120(tester);

          await closeRuddr(tester);
          await startRuddr(tester, backend, kept: kept);
          await showReviewList(tester);
          await tester.tap(inReviewList(find.text('quay.dart')).first);
          await letPageSettle(tester);

          expect(codeLineAt(quayPath, 1), findsOneWidget);
        },
      );
    },
  );

  testWidgets(
    'Given the review docked beside Design pages on quay.dart, its line 120 under the bar, in a desktop window with another build installed, '
    'when Reopen is clicked and the app it starts comes up, '
    'then its line 120 stands where it stood.',
    (tester) async {
      final backend = ReviewPage.backend(review: quayAtSecond);
      final install = FakeInstall(build: 'b2');
      await startWithReview(
        tester,
        backend,
        frame: FakeFrame(),
        overrides: runningBuild('b1', install: install),
      );
      await openReviewDockedOnFile(tester, 'quay.dart');
      await putUnderTheBar(tester, 'berth120');
      final stood = topOfCode(tester, 'berth120');

      final args = await clickReopen(tester, install);
      await startReopened(
        tester,
        args,
        backend: backend,
        frame: FakeFrame(),
        web: FakePageWeb(),
      );

      expect(topOfCode(tester, 'berth120'), moreOrLessEquals(stood));
    },
  );

  group(
    'Given the review docked beside Design pages on long_picker.dart, 300 of its lines folded between its two changes,',
    () {
      late FakeBackend backend;
      late FakeHandedView kept;

      setUp(() {
        backend = LongReview.backend()..sendsTexts = true;
        kept = FakeHandedView();
      });

      Future<void> openPicker(WidgetTester tester) async {
        await startRuddr(tester, backend, kept: kept);
        await showChat(tester, ReviewPage.chat.id);
        await openReviewDockedOnFile(tester, 'long_picker.dart');
      }

      testWidgets(
        'when Whole file is clicked, its line 150 scrolled under the bar, and Ruddr closed and started again, '
        'then its line 150 stands where it stood.',
        (tester) async {
          await openPicker(tester);

          await tester.tap(wholeFileButton);
          await letPageSettle(tester);
          await putUnderTheBar(tester, LongReview.pickerLine(150));
          final stood = topOfCode(tester, LongReview.pickerLine(150));
          await closeRuddr(tester);
          await startRuddr(tester, backend, kept: kept);

          expect(
            topOfCode(tester, LongReview.pickerLine(150)),
            moreOrLessEquals(stood),
          );
        },
      );

      testWidgets(
        "when its fold's next lines are opened, and Ruddr is closed and started again, "
        'then the lines it opened show.',
        (tester) async {
          await openPicker(tester);

          await tester.tap(foldButtonsIn(foldHolding(tester, 150)).first);
          await letPageSettle(tester);
          final shown = codeShown(tester);
          await closeRuddr(tester);
          await startRuddr(tester, backend, kept: kept);

          expect(codeShown(tester), shown);
        },
      );
    },
  );

  group(
    "Given Optimizer's Code door on its Files, notes/manual.txt open, 180 lines long, its line 90 at the top,",
    () {
      late FakeBackend backend;
      late FakeHandedView kept;

      setUp(() {
        backend = _filesOf(manual: 180);
        kept = FakeHandedView();
      });

      Future<double> readTo90(WidgetTester tester) async {
        await startRuddr(tester, backend, kept: kept);
        await openCodeDoor(tester, CodeWork.optimizer.id);
        await showDoorsFiles(tester);
        await openInTree(tester, ['notes', 'manual.txt']);
        return _readInFiles(tester, 'Optimizer manual line 90');
      }

      testWidgets('when another chat is opened, and Optimizer again, '
          'then its line 90 stands where it stood.', (tester) async {
        final stood = await readTo90(tester);

        await showChat(tester, CodeWork.brief.id);
        await letPageSettle(tester);
        await showChat(tester, CodeWork.optimizer.id);
        await letPageSettle(tester);

        expect(
          _topInFiles(tester, 'Optimizer manual line 90'),
          moreOrLessEquals(stood),
        );
      });

      testWidgets(
        'when another chat is opened, its agent writes ten lines over the first, and Optimizer is opened again, '
        'then the line it read stands where it stood.',
        (tester) async {
          final stood = await readTo90(tester);

          await showChat(tester, CodeWork.brief.id);
          await letPageSettle(tester);
          backend.tellFile(
            _manual([
              for (var line = 1; line <= 10; line++) 'Preface line $line',
              ..._manualLines(180),
            ]),
          );
          await letPageSettle(tester);
          await showChat(tester, CodeWork.optimizer.id);
          await letPageSettle(tester);

          expect(
            _topInFiles(tester, 'Optimizer manual line 90'),
            moreOrLessEquals(stood),
          );
        },
      );

      testWidgets('when Ruddr is closed and started again, '
          'then its line 90 stands where it stood.', (tester) async {
        final stood = await readTo90(tester);

        await closeRuddr(tester);
        await startRuddr(tester, backend, kept: kept);

        expect(
          _topInFiles(tester, 'Optimizer manual line 90'),
          moreOrLessEquals(stood),
        );
      });

      testWidgets(
        'when it rests, the power goes with no goodbye, and Ruddr is started again, '
        'then its line 90 stands where it stood.',
        (tester) async {
          final stood = await readTo90(tester);

          await letItRest(tester);
          await startRuddr(tester, backend, kept: kept);

          expect(
            _topInFiles(tester, 'Optimizer manual line 90'),
            moreOrLessEquals(stood),
          );
        },
      );

      testWidgets(
        'when Ruddr is closed, the file left its first forty lines, and Ruddr is started again, '
        'then its last line is in sight.',
        (tester) async {
          await readTo90(tester);

          await closeRuddr(tester);
          await startRuddr(tester, _filesOf(manual: 40), kept: kept);

          expect(
            filesLineText('Optimizer manual line 40').hitTestable(),
            findsOneWidget,
          );
        },
      );

      testWidgets('when another file is opened, and manual.txt again, '
          'then it shows from its first line.', (tester) async {
        await readTo90(tester);

        await tester.tap(treeButton);
        await letPageSettle(tester);
        await openInTree(tester, ['docs', 'OPTIMIZER.txt']);
        await tester.tap(treeButton);
        await letPageSettle(tester);
        await openInTree(tester, ['manual.txt']);

        expect(
          filesLineText('Optimizer manual line 1').hitTestable(),
          findsOneWidget,
        );
      });
    },
  );

  testWidgets(
    'Given the review docked beside Design pages, opened on its first file, picker.dart, none picked, '
    "when Ruddr is closed, an agent's third commit takes picker.dart out of the review, and Ruddr is started again, "
    'then it opens on its first file now, picker_test.dart, its code drawn (A636).',
    (tester) async {
      final kept = FakeHandedView();
      await startRuddr(tester, ReviewPage.backend(), kept: kept);
      await showChat(tester, ReviewPage.chat.id);
      await openReviewDocked(tester);
      final before = pathBarIn(tester).join('/');

      await closeRuddr(tester);
      await startRuddr(
        tester,
        ReviewPage.backend(
          review: ReviewPage.atThird(files: [ReviewPage.reviewOf().files.last]),
        ),
        kept: kept,
      );

      expect(
        (
          before: before,
          now: pathBarIn(tester).join('/'),
          code: codeShown(
            tester,
          ).where((row) => row.contains('void main() {')).length,
        ),
        (before: ReviewPage.picker, now: ReviewPage.pickerTest, code: 1),
      );
    },
  );

  testWidgets(
    "Given kestrel's Files on GUIDE.md, read as its page, 340 px down, "
    'when Ruddr is closed and started again, '
    'then its page stands 340 px down.',
    (tester) async {
      final backend = _filesOf(manual: 180);
      final kept = FakeHandedView();
      final web = FakePageWeb();
      final started = FakePageWeb();
      await startRuddr(tester, backend, kept: kept, web: web);
      await showProject(tester, Projects.kestrel.id, page: ProjectPage.code);
      await showFiles(tester);
      await openInTree(tester, ['GUIDE.md']);
      web.shown
        ..y = 340
        ..tellPlaces();
      await letPageSettle(tester);

      await closeRuddr(tester);
      await startRuddr(tester, backend, kept: kept, web: started);

      expect(started.shown.scrolledTo, [340]);
    },
  );
}

List<String> _manualLines(int count) => [
  for (var line = 1; line <= count; line++) 'Optimizer manual line $line',
];

FilesFile _manual(List<String> lines) => CodeFiles.inLanguage(
  '',
  'notes/manual.txt',
  lines.join('\n'),
  worktree: CodeFiles.optimizer,
);

/// kestrel's work and worktrees, kestrel-optimizer holding
/// notes/manual.txt, [manual] lines long, and docs/OPTIMIZER.txt, and
/// kestrel a GUIDE.md at its top.
FakeBackend _filesOf({required int manual}) => CodeWork.backend(
  worktrees: CodeFiles.worktrees,
  files: [
    ...CodeFiles.files,
    _manual(_manualLines(manual)),
    CodeFiles.inLanguage(
      '',
      'docs/OPTIMIZER.txt',
      'Optimizer\n',
      worktree: CodeFiles.optimizer,
    ),
    CodeFiles.inLanguage('', 'GUIDE.md', '# Guide\n\nRead this first.\n'),
  ],
);
