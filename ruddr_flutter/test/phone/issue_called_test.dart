import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/phone/decision_screen.dart';

import '../support/answered.dart';
import '../support/app.dart' show showChat;
import '../support/issue_answered.dart';
import '../support/issue_called.dart';
import '../support/phone_issues.dart';
import '../support/project_terminals.dart' show waitOutMotion;
import '../support/pull_asks.dart' show HarborAsk;

// An issue is called by its number on the phone too (A755): by the pieces
// the desktop's lines say it with.

void main() {
  group(
    "Given on the phone, Release notes working on harbor's #6150, your note Which berth hits it? on it answered Berth 12.,",
    () {
      late FakeBackend backend;

      setUp(
        () async => backend = await backendAnswering(
          note: 'Which berth hits it?',
          answer: 'Berth 12.',
        ),
      );

      testWidgets('when its chat is opened, '
          "then the answer's chip calls the issue #6150 (A755).", (
        tester,
      ) async {
        await startOnIssuesPhone(tester, backend, page: null);

        await showChat(tester, HarborAsk.releaseNotes.id);
        await waitOutMotion(tester);

        expect(chipsOf(tester), ['#6150']);
      });

      testWidgets(
        "when its agent asks P1 on the issue's topic, issue-harbor-6150, and Open decision is tapped, "
        "then P1's screen is titled P1 · #6150 (A755).",
        (tester) async {
          askOn(backend, 'issue-harbor-6150');
          await startOnIssuesPhone(tester, backend, page: null);
          await showChat(tester, HarborAsk.releaseNotes.id);
          await waitOutMotion(tester);

          await tester.tap(find.text('Open decision'));
          await waitOutMotion(tester);

          expect(
            find.descendant(
              of: find.byType(DecisionScreen),
              matching: find.text('P1 · #6150'),
            ),
            findsOneWidget,
          );
        },
      );
    },
  );
}
