import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/phone/code_screen.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart';
import 'package:ruddr_flutter/src/shell/files_view.dart' show WorktreePicker;

import '../shell/project_code_test.dart' show workListed, workRow;
import '../support/app.dart' show showChat;
import '../support/motion.dart' show midMotion, settle;
import '../support/phone.dart' show phoneDrawing;
import '../support/files_fixtures.dart';
import '../support/pages.dart';
import '../support/reviews.dart' show lineTextReading;
import '../support/work_fixtures.dart';
import 'chat_head_test.dart' show onScreen;
import 'files_test.dart' show fileScreen, inFileScreen;

// A chat's Code on the phone (A156; review.md, *Round 4*: "The phone has
// Code too"): its doors row's Code brings its work over the chat, as Code's
// Work lists it for the chat, a row bringing its review over that, and its
// worktree's files, a file opening on its own screen over them; Back goes
// down a level at a time.

/// What [finder] finds on the chat's Code screen.
Finder onCodeScreen(Finder finder) =>
    find.descendant(of: find.byType(ChatCodeScreen), matching: finder);

/// Taps the Code screen's Files, and waits out what that moves.
Future<void> showCodesFiles(WidgetTester tester) async {
  await tester.tap(onCodeScreen(find.text('Files')));
  await letPageSettle(tester);
}

/// Opens Brief on the phone, on [backend].
Future<void> openBrief(WidgetTester tester, FakeBackend backend) async {
  await startOnHerdrPhone(tester, backend);
  await showChat(tester, CodeWork.brief.id);
  await settle(tester);
}

/// Opens Brief on the phone, on [backend], and taps its doors row's Code.
Future<void> openBriefsCode(WidgetTester tester, FakeBackend backend) async {
  await openBrief(tester, backend);
  await tester.tap(onScreen(doorTo(PanelKind.code)));
  await letPageSettle(tester);
}

void main() {
  group("Given herdr's work on the phone, Brief's to review, Brief open,", () {
    late FakeBackend backend;

    setUp(() => backend = CodeWork.backend());

    testWidgets("when its doors row's Code is tapped, "
        "then Brief's work comes over the chat, Brief's alone.", (
      tester,
    ) async {
      await openBriefsCode(tester, backend);

      expect(
        (
          screen: find.byType(ChatCodeScreen).evaluate().length,
          work: workListed(tester).join(' | '),
        ),
        (
          screen: 1,
          work: 'TO REVIEW 1 | Brief / Claude / herdr · not committed',
        ),
      );
    });

    testWidgets("when its doors row's Code is tapped, "
        'then midway its screen is sliding in from the right.', (tester) async {
      await openBrief(tester, backend);

      await tester.tap(onScreen(doorTo(PanelKind.code)));
      await tester.pump();
      await tester.pump(midMotion);

      expect(
        tester.getTopLeft(find.byType(ChatCodeScreen)).dx,
        inExclusiveRange(0, phoneDrawing.width),
      );
    });

    testWidgets("when its doors row's Code and then its work's row are tapped, "
        'then the review of its work comes over its work.', (tester) async {
      await openBriefsCode(tester, backend);

      await tester.tap(workRow('Brief'));
      await letPageSettle(tester);

      expect(
        (
          screen: find.byType(ReviewScreen).evaluate().length,
          review: tester.widget<ReviewScreen>(find.byType(ReviewScreen)).review,
        ),
        (screen: 1, review: CodeWork.briefReview),
      );
    });

    testWidgets(
      "when its doors row's Code and its work's row are tapped, and Back pressed, "
      'then its work stands again, the review gone.',
      (tester) async {
        await openBriefsCode(tester, backend);
        await tester.tap(workRow('Brief'));
        await letPageSettle(tester);

        await tester.binding.handlePopRoute();
        await letPageSettle(tester);

        expect(
          (
            work: find.byType(ChatCodeScreen).evaluate().length,
            review: find.byType(ReviewScreen).evaluate().length,
          ),
          (work: 1, review: 0),
        );
      },
    );
  });

  group(
    "Given herdr's work on the phone, Brief's to review, herdr's worktrees and their files, Brief open,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = CodeWork.backend(
          worktrees: CodeFiles.worktrees,
          files: CodeFiles.files,
        ),
      );

      testWidgets(
        "when its doors row's Code and then Files are tapped, "
        'then its screen holds one switch, Work and Files, and no worktree picker.',
        (tester) async {
          await openBriefsCode(tester, backend);

          await showCodesFiles(tester);

          expect(
            (
              work: onCodeScreen(find.text('Work')).evaluate().length,
              files: onCodeScreen(find.text('Files')).evaluate().length,
              picker: onCodeScreen(
                find.byType(WorktreePicker),
              ).evaluate().length,
            ),
            (work: 1, files: 1, picker: 0),
          );
        },
      );

      testWidgets(
        "when its doors row's Code, Files, and the tree's way to SPEC.md are tapped, "
        "then SPEC.md comes over the tree on its own screen, reading herdr's # Ruddr.",
        (tester) async {
          await openBriefsCode(tester, backend);
          await showCodesFiles(tester);

          await openInTree(tester, ['docs', 'SPEC.md']);

          expect(inFileScreen(lineTextReading('# Ruddr')), findsOneWidget);
        },
      );

      testWidgets(
        "when its doors row's Code, Files, and the tree's way to SPEC.md are tapped, and Back pressed, "
        'then the tree stands again, the file gone.',
        (tester) async {
          await openBriefsCode(tester, backend);
          await showCodesFiles(tester);
          await openInTree(tester, ['docs', 'SPEC.md']);

          await tester.binding.handlePopRoute();
          await letPageSettle(tester);

          expect(
            (
              file: fileScreen.evaluate().length,
              tree: onCodeScreen(filesTree).evaluate().length,
            ),
            (file: 0, tree: 1),
          );
        },
      );
    },
  );
}
