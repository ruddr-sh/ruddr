import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/rail_state.dart' show ProjectPage;
import 'package:ruddr_flutter/src/shell/review_code.dart' show ReviewPhoneCode;

import '../shell/files_markdown_test.dart' show docNote, threadsDoc;
import '../support/app.dart' show deliver, showChat, showProject;
import '../support/code_read.dart';
import '../support/files_fixtures.dart';
import '../support/fixtures.dart' show Projects;
import '../support/pages.dart' show FakePageWeb, letPageSettle;
import '../support/reviews.dart' show lineTextReading;
import '../support/semantics.dart';
import '../support/work_fixtures.dart' show CodeWork;
import 'files_markdown_go_test.dart'
    show
        goFromCard,
        goFromThreads,
        readme,
        readmeNote,
        sessionSocket,
        socketNote;
import 'files_markdown_test.dart' show docBackend;
import 'files_test.dart' show inFileScreen, showFilesOnPhone;

// A file on the phone stands at the line you were reading as you come back to
// it, whichever way you left its screen (A641), as the desktop's does
// (test/shell/file_comes_back_test.dart). Picked again in the tree, it shows
// from its first line (L630).

Finder get _code => inFileScreen(find.byType(ReviewPhoneCode));

/// Mooring [n]'s line of the file's code.
Finder _line(int n) => inFileScreen(lineTextReading(mooring(n)));

/// Opens kestrel's Decisions, then its Code again.
Future<void> _toDecisionsAndBack(
  WidgetTester tester, {
  Future<void> Function()? meanwhile,
}) async {
  await showProject(tester, Projects.kestrel.id, page: ProjectPage.decisions);
  await letPageSettle(tester);
  await meanwhile?.call();
  await showProject(tester, Projects.kestrel.id, page: ProjectPage.code);
  await letPageSettle(tester);
}

/// Scrolls the page [web] shows [y] px down, as you read it.
Future<void> _readPageTo(WidgetTester tester, FakePageWeb web, double y) async {
  web.shown
    ..y = y
    ..tellPlaces();
  await letPageSettle(tester);
}

void main() {
  readsSemantics();

  group(
    "Given moorings.dart read to mooring 100 in kestrel's Files on the phone,",
    () {
      late FakeBackend backend;

      setUp(() => backend = mooringsOnDisk(from: 60));

      Future<double> readTo100(WidgetTester tester) async {
        await showFilesOnPhone(tester, backend);
        await openFileInFiles(tester, mooringsPath);
        await readLineAt(tester, _code, mooring(100), under: 65);
        return topOf(tester, _line(100));
      }

      testWidgets("when kestrel's Decisions and then its Code are opened, "
          'then mooring 100 stands where it stood (A641).', (tester) async {
        final stood = await readTo100(tester);

        await _toDecisionsAndBack(tester);

        expect(topOf(tester, _line(100)), moreOrLessEquals(stood));
      });

      testWidgets(
        "when kestrel's Decisions are opened, its agent writes sixty lines at the file's top, and kestrel's Code is opened, "
        'then mooring 100 stands where it stood (A641).',
        (tester) async {
          final stood = await readTo100(tester);

          await _toDecisionsAndBack(
            tester,
            meanwhile: () async {
              backend.tellFile(mooringsFile(swells: 60));
              await deliver(tester);
            },
          );

          expect(topOf(tester, _line(100)), moreOrLessEquals(stood));
        },
      );

      testWidgets(
        "when its tree is gone back to, and moorings.dart picked there again, "
        'then it shows from its first line (L630).',
        (tester) async {
          await readTo100(tester);

          await tester.binding.handlePopRoute();
          await letPageSettle(tester);
          await openFileInFiles(tester, mooringsPath);

          expect(_line(1).hitTestable(), findsOneWidget);
        },
      );
    },
  );

  testWidgets(
    "Given docs/features/threads.md read as its page in kestrel's Files on the phone, 340 px down, "
    "when kestrel's Decisions and then its Code are opened, "
    'then its page stands 340 px down (A641).',
    (tester) async {
      final web = FakePageWeb();
      await showFilesOnPhone(tester, docBackend([threadsDoc]), web: web);
      await openInTree(tester, ['docs', 'features', 'threads.md']);
      await _readPageTo(tester, web, 340);

      await _toDecisionsAndBack(tester);

      expect(web.shown.scrolledTo, [340]);
    },
  );

  group(
    "Given README.md read as its page in kestrel's Files on the phone, 340 px down, and Design pages' notes on its lines 12 to 14, on session_socket.dart's and on threads.md's line 3,",
    () {
      late FakePageWeb web;

      setUp(() => web = FakePageWeb());

      Future<void> readReadme(WidgetTester tester) async {
        await showFilesOnPhone(
          tester,
          CodeFiles.backend(
            chats: CodeWork.chats,
            worktrees: CodeFiles.worktrees,
            files: [...CodeFiles.files, readme, sessionSocket, threadsDoc],
            notes: [readmeNote, socketNote, docNote],
          ),
          web: web,
        );
        await openInTree(tester, ['README.md']);
        await _readPageTo(tester, web, 340);
      }

      testWidgets(
        "when kestrel's Decisions and then its Code are opened, then session_socket.dart's note and README.md's are tapped in Design pages' Threads, "
        "then README.md's page is taken to the block of lines 12 to 14, opened anew (A641).",
        (tester) async {
          await readReadme(tester);

          await _toDecisionsAndBack(tester);
          await goFromThreads(
            tester,
            socketNote,
            'lib/src/session_socket.dart:12-14',
          );
          // Its Threads still stand over the chat.
          await showChat(tester, CodeWork.designPages.id);
          await letPageSettle(tester);
          await goFromCard(tester, readmeNote, 'README.md:12-14');

          expect(
            (
              went: web.shown.wentToLines.join(', '),
              scrolled: web.shown.scrolledTo.join(', '),
            ),
            (went: '(first: 12, last: 14)', scrolled: ''),
          );
        },
      );

      testWidgets(
        "when threads.md's note is tapped in Design pages' Threads, its page read 500 px down, and kestrel's Decisions and then its Code opened, "
        "then threads.md's page stands 500 px down, not taken to the note again (A641).",
        (tester) async {
          await readReadme(tester);

          await goFromThreads(tester, docNote, 'docs/features/threads.md:3');
          await _readPageTo(tester, web, 500);
          await _toDecisionsAndBack(tester);

          expect(
            (
              down: web.shown.y,
              again: web.shown.wentToLines.nonNulls.length > 1,
            ),
            (down: 500, again: false),
          );
        },
      );
    },
  );
}
