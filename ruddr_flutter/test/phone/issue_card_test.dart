import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/issues.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/ask_agent.dart' show StartIssueSheet;

import '../support/app.dart';
import '../support/ask_fields.dart';
import '../support/issue_card.dart';
import '../support/issues.dart';
import '../support/phone.dart';
import '../support/phone_issues.dart';
import '../support/project_terminals.dart' show waitOutMotion;
import '../support/pull_asks.dart' show HarborAsk;
import '../support/pull_requests.dart';

// An issue you give an agent stands in its chat as a card on the phone too
// (A688; github.md, *Issues on the phone*): the desktop's, whose Open issue
// opens the issue's screen over the chat.

void main() {
  const card = 'Issue #6021 The CLI forgets --berth on restart';

  group(
    "Given harbor's #6021 on the phone, which no chat holds, and Release notes, whose agent said an hour ago that the 3.2 notes are in,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = backendTalking([
          AgentMessage(
            id: 'm1',
            at: HarborIssues.ago(const Duration(hours: 1)),
            text: 'The 3.2 notes are in.',
          ),
        ]),
      );

      /// Opens Start's sheet from #6021's row's menu in Yours.
      Future<void> openStartOn6021(WidgetTester tester) async {
        await startOnIssuesPhone(tester, backend);
        await showIssueTab(tester, IssueTab.yours);
        await pressIssueLong(tester, 6021);
        await tapInRowMenu(tester, StartIssueSheet.head);
      }

      testWidgets(
        'when a new coordinator is started on it with the words its box came with, and its chat opened, '
        'then the chat shows the card alone, none of its words yours (A688).',
        (tester) async {
          await openStartOn6021(tester);
          await clickInStart(tester, 'New coordinator');
          await clickInStart(tester, 'Start coordinator');

          await showChat(tester, startedIn(backend));

          expect(chatRead(tester), [card]);
        },
      );

      testWidgets(
        'when Release notes is given it with your own words, and opened, '
        'then the card and your words stand under what its agent had said (A688).',
        (tester) async {
          await openStartOn6021(tester);
          await writeIn(
            tester,
            askFieldIn(startSheet),
            'Start at the flag parser.',
          );
          await clickInStart(tester, 'Release notes');

          await showChat(tester, HarborAsk.releaseNotes.id);

          expect(chatRead(tester), [
            'The 3.2 notes are in.',
            card,
            'Start at the flag parser.',
          ]);
        },
      );
    },
  );

  group(
    "Given Release notes on the phone, started on harbor's #6021 an hour ago,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = backendTalking([
          cliFlagCard(ago: const Duration(hours: 1)),
        ]),
      );

      Future<void> tapOpenIssue(WidgetTester tester) async {
        await startOnIssuesPhone(tester, backend, page: null);
        await showChat(tester, HarborAsk.releaseNotes.id);
        await tester.tap(openIssueButton);
        await waitOutMotion(tester);
      }

      testWidgets("when its card's Open issue is tapped, "
          'then the issue opens on its own screen over the chat (A688).', (
        tester,
      ) async {
        await tapOpenIssue(tester);

        expect(phoneStack(tester), ['Home', 'ChatScreen', 'IssueScreen']);
      });

      testWidgets("when its card's Open issue is tapped, and you go back, "
          'then the chat stands again with its card (A688).', (tester) async {
        await tapOpenIssue(tester);

        await goBack(tester);

        expect(
          [phoneStack(tester), chatRead(tester)],
          [
            ['Home', 'ChatScreen'],
            [card],
          ],
        );
      });
    },
  );
}
