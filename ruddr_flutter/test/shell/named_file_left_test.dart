import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/named_file.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/side_panel.dart' show SidePanelView;

import '../support/app.dart' show showChat;
import '../support/files_fixtures.dart';
import '../support/handed_view.dart';
import '../support/named_files.dart';
import '../support/pages.dart';
import '../support/reviews.dart' show putAtTopOf;
import '../support/semantics.dart';
import '../support/work_fixtures.dart';
import 'code_door_test.dart' show inPanel;
import 'named_files_test.dart' show backSays, fileShown, goBack, openNamed;

// A file a name in an agent's words opened (A529) stands where you left it,
// as every file does (L630): behind the next name's, behind another chat,
// and over a start.

/// notes/manual.txt of kestrel's, 180 lines long.
const manual = 'notes/manual.txt';

/// Files' line [number] of the manual.
Finder manualLine(int number) => filesLineText('Manual line $number');

void main() {
  readsSemantics();

  group(
    "Given an answer of Design pages' that names manual.txt at its line 40, of 180, and gateway.dart, manual.txt open from it and its line 90 at the top,",
    () {
      late FakeBackend backend;
      late FakeHandedView kept;

      setUp(() {
        kept = FakeHandedView();
        backend =
            NamedFilesPage.backend(
              items: [
                AgentMessage(
                  id: 'manual',
                  at: DateTime(2026, 11, 6, 15, 32),
                  messageId: 'manual',
                  text: 'It is in `manual.txt:40`, and `gateway.dart` too.',
                ),
              ],
              named: {
                'manual.txt:40': NamedFile(
                  [NamedFilesPage.file(manual)],
                  first: 40,
                  last: 40,
                ),
                'gateway.dart': NamedFile([
                  NamedFilesPage.file(CodeFiles.gateway),
                ]),
              },
            )..tellFile(
              CodeFiles.inLanguage(
                '',
                manual,
                [
                  for (var line = 1; line <= 180; line++) 'Manual line $line',
                ].join('\n'),
              ),
            );
      });

      /// Opens manual.txt from the answer and reads to its line 90, and says
      /// how far down the window that line stands.
      Future<double> readTo90(WidgetTester tester) async {
        await startRuddr(tester, backend, kept: kept);
        await showChat(tester, NamedFilesPage.chat);
        await letPageSettle(tester);
        await openNamed(tester, 'manual.txt:40');
        await putAtTopOf(tester, filesCode, 'Manual line 90');
        return tester.getTopLeft(manualLine(90)).dy;
      }

      testWidgets('when gateway.dart is clicked and then its ‹, '
          "then manual.txt's line 90 stands where it stood.", (tester) async {
        final stood = await readTo90(tester);

        await openNamed(tester, 'gateway.dart');
        await goBack(tester);

        expect(tester.getTopLeft(manualLine(90)).dy, moreOrLessEquals(stood));
      });

      testWidgets('when another chat is opened, and Design pages again, '
          "then manual.txt's line 90 stands where it stood.", (tester) async {
        final stood = await readTo90(tester);

        await showChat(tester, CodeWork.brief.id);
        await letPageSettle(tester);
        await showChat(tester, NamedFilesPage.chat);
        await letPageSettle(tester);

        expect(tester.getTopLeft(manualLine(90)).dy, moreOrLessEquals(stood));
      });

      testWidgets(
        'when Ruddr is closed and started again, '
        "then manual.txt's line 90 stands where it stood, its ‹ saying Back to Design pages.",
        (tester) async {
          final stood = await readTo90(tester);

          await closeRuddr(tester);
          await startRuddr(tester, backend, kept: kept);

          expect(tester.getTopLeft(manualLine(90)).dy, moreOrLessEquals(stood));
          expect(backSays(tester), 'Back to Design pages');
        },
      );

      testWidgets(
        'when manual.txt:40 is clicked again, '
        'then it goes to its line 40, and its ‹ still goes back to Design pages.',
        (tester) async {
          await readTo90(tester);

          await openNamed(tester, 'manual.txt:40');

          expect(manualLine(40).hitTestable(), findsOneWidget);
          expect(backSays(tester), 'Back to Design pages');
        },
      );

      testWidgets("when the panel's Expand is clicked, "
          "then manual.txt has the window, in its project's Code.", (
        tester,
      ) async {
        await readTo90(tester);

        await tester.tap(inPanel(find.bySemanticsLabel('Expand')));
        await letPageSettle(tester);

        expect(fileShown(tester), manual);
        expect(find.byType(SidePanelView), findsNothing);
      });
    },
  );
}
