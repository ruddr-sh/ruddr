import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/files_view.dart' show FilesRow;

import '../support/chat_menu.dart' show inMenuToast;
import '../support/file_links.dart';
import '../support/files_fixtures.dart';
import '../support/motion.dart' show midMotion;
import '../support/pages.dart';
import '../support/phone.dart' show phoneDrawing;
import '../support/read_page.dart';
import '../support/semantics.dart';
import 'code_door_test.dart' show openBriefsCode, showCodesFiles;
import 'files_test.dart' show fileScreen, showFilesOnPhone;

// A link between two Markdown files in Files on the phone (docs.md, *A Markdown
// file in Files*; A731): it opens the file it names on a screen of its own, at
// the heading it names, and Back returns to the one it's in as you left it. The
// desktop's are in test/shell/files_links_test.dart.

/// Goes back, as Android's Back does, and waits out what that moves.
Future<void> _goBack(WidgetTester tester) async {
  await tester.binding.handlePopRoute();
  await letPageSettle(tester);
  await letPageSettle(tester);
}

void main() {
  readsSemantics();

  group(
    "Given docs/guide.md read as its page in kestrel's Files on the phone, 40 px down, linking docs/concepts/models.md's heading Sizes,",
    () {
      late FakeBackend backend;
      late FakePageWeb web;

      setUp(() {
        backend = linkedDocs();
        web = FakePageWeb();
      });

      Future<void> readGuide(WidgetTester tester) async {
        await showFilesOnPhone(tester, backend, web: web);
        await openInTree(tester, ['docs', 'guide.md']);
        await readDownTo(tester, 40);
      }

      testWidgets(
        'when the link is tapped, '
        'then models.md is on screen, read as its page at that heading, with nothing ringed.',
        (tester) async {
          await readGuide(tester);

          await clickFileLink(tester, toSizes, tapped: true);

          expect(
            (
              doc: docOnScreen(tester),
              atSizes: isReadInSight(tester, 'Sizes'),
              ringed: ringedOnRead(tester),
            ),
            (doc: 'models.md', atSizes: true, ringed: ''),
          );
        },
      );

      testWidgets('when the link is tapped, '
          'then midway its screen is sliding in from the right.', (
        tester,
      ) async {
        await readGuide(tester);

        await pressFileLink(tester, toSizes, tapped: true);
        await tester.pump();
        await tester.pump();
        await tester.pump(midMotion);

        expect(
          tester.getTopLeft(fileScreen.last).dx,
          inExclusiveRange(0, phoneDrawing.width),
        );
      });

      testWidgets('when the link is tapped and you go back, '
          'then guide.md is on screen, 40 px down.', (tester) async {
        await readGuide(tester);

        await clickFileLink(tester, toSizes, tapped: true);
        await _goBack(tester);

        expect(
          (doc: docOnScreen(tester), down: depthOfRead(tester)),
          (doc: 'guide.md', down: 40),
        );
      });

      testWidgets('when the link is tapped and you go back twice, '
          'then the tree is on screen.', (tester) async {
        await readGuide(tester);

        await clickFileLink(tester, toSizes, tapped: true);
        await _goBack(tester);
        await _goBack(tester);

        expect(
          (
            row: find
                .widgetWithText(FilesRow, 'guide.md')
                .hitTestable()
                .evaluate()
                .length,
            doc: docOnScreen(tester),
          ),
          (row: 1, doc: null),
        );
      });

      testWidgets(
        "when the link is tapped, then the guide's in models.md, and you go back twice, "
        'then models.md came back, then the tree.',
        (tester) async {
          await readGuide(tester);

          await clickFileLink(tester, toSizes, tapped: true);
          await clickFileLink(tester, toGuide, tapped: true);
          final there = docOnScreen(tester);
          await _goBack(tester);
          final back = docOnScreen(tester);
          await _goBack(tester);

          expect(
            (
              there: there,
              back: back,
              then: docOnScreen(tester),
              row: find
                  .widgetWithText(FilesRow, 'guide.md')
                  .hitTestable()
                  .evaluate()
                  .length,
            ),
            (there: 'guide.md', back: 'models.md', then: null, row: 1),
          );
        },
      );

      testWidgets(
        "when its link to a page kestrel doesn't have is tapped, "
        "then the toast says plan.md isn't in this repository, and guide.md stays.",
        (tester) async {
          await readGuide(tester);

          await clickFileLink(tester, toPlan, tapped: true);

          expect(
            (
              says: inMenuToast(
                find.text("plan.md isn't in this repository"),
              ).evaluate().length,
              doc: docOnScreen(tester),
            ),
            (says: 1, doc: 'guide.md'),
          );
        },
      );

      testWidgets('when its link to its own heading Steps is tapped, '
          'then its page goes to that heading, on the same screen.', (
        tester,
      ) async {
        await readGuide(tester);

        await clickFileLink(tester, toSteps, tapped: true);

        expect(
          (
            doc: docOnScreen(tester),
            screens: fileScreen.evaluate().length,
            from: firstRead(tester),
          ),
          (doc: 'guide.md', screens: 1, from: 'Steps'),
        );
      });
    },
  );

  testWidgets(
    "Given docs/guide.md read as its page in Brief's Code on the phone, its link to docs/concepts/models.md tapped, "
    'when you go back, '
    'then guide.md is on screen.',
    (tester) async {
      final web = FakePageWeb();
      await openBriefsCode(tester, linkedDocs(), web: web);
      await showCodesFiles(tester);
      await openInTree(tester, ['docs', 'guide.md']);
      await clickFileLink(tester, toSizes, tapped: true);
      if (docOnScreen(tester) != 'models.md') {
        throw StateError('models.md is not on screen');
      }

      await _goBack(tester);

      expect(docOnScreen(tester), 'guide.md');
    },
  );
}
