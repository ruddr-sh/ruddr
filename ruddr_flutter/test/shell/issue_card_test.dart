import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/issues.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/decision_view.dart'
    show BackButtonGhost;
import 'package:ruddr_flutter/src/shell/open_chat.dart';
import 'package:ruddr_flutter/src/shell/rail_state.dart';
import 'package:ruddr_flutter/src/theme/tokens.dart' show Fonts;
import 'package:url_launcher/url_launcher.dart' show LaunchMode;

import '../support/app.dart';
import '../support/ask_fields.dart';
import '../support/calls.dart' show containerOf;
import '../support/fixtures.dart';
import '../support/github_titles.dart' show familiesDrawn, titleIn;
import '../support/issue_card.dart';
import '../support/issue_threads.dart' show undoStart;
import '../support/issues.dart';
import '../support/links.dart';
import '../support/motion.dart';
import '../support/pull_asks.dart' show HarborAsk;
import '../support/pull_requests.dart';
import '../support/review_lists.dart' show tipOf;

// An issue you give an agent stands in its chat as a card, as a review does
// (A688; github.md, *Issues*): its number and title from when you pressed
// Start, over what you wrote in Start's box; Open issue shows it in the
// chat's place, and ‹ comes back to the chat.

void main() {
  const card = 'Issue #6021 The CLI forgets --berth on restart';

  group(
    "Given harbor's #6021, which no chat holds, and Release notes, whose agent said an hour ago that the 3.2 notes are in,",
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

      /// Opens Start's sheet on #6021's row in Yours.
      Future<void> openStartOn6021(WidgetTester tester) async {
        await startOnIssues(tester, backend);
        await showIssueTab(tester, IssueTab.yours);
        await openStart(tester, HarborIssues.cliFlag.number);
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
        "when it's started on a new coordinator with your own words, and its chat opened, "
        'then your words stand under the card (A688).',
        (tester) async {
          await openStartOn6021(tester);
          await clickInStart(tester, 'New coordinator');
          await writeIn(
            tester,
            askFieldIn(startSheet),
            'Start at the flag parser.',
          );
          await clickInStart(tester, 'Start coordinator');

          await showChat(tester, startedIn(backend));

          expect(chatRead(tester), [card, 'Start at the flag parser.']);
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

      testWidgets(
        "when Release notes is given it with your own words, the toast's Undo clicked, and Release notes opened, "
        'then the card is gone, and your words stay (A688).',
        (tester) async {
          await openStartOn6021(tester);
          await writeIn(
            tester,
            askFieldIn(startSheet),
            'Start at the flag parser.',
          );
          await clickInStart(tester, 'Release notes');
          await undoStart(tester);

          await showChat(tester, HarborAsk.releaseNotes.id);

          expect(chatRead(tester), [
            'The 3.2 notes are in.',
            'Start at the flag parser.',
          ]);
        },
      );
    },
  );

  group(
    "Given Release notes open from Chats, started on harbor's #6021 an hour ago,",
    () {
      late FakeBackend backend;
      late OpenedLinks links;

      setUp(() {
        links = OpenedLinks();
        backend = backendTalking([cliFlagCard(ago: const Duration(hours: 1))])
          ..tellIssue(
            MadeUp.harbor.id,
            HarborIssues.glanceOf(
              HarborIssues.cliFlag,
            ).answeredBy(HarborAsk.releaseNotes.id),
          );
      });

      Future<void> start(WidgetTester tester) async {
        await startOnIssues(tester, backend, overrides: [links.override]);
        containerOf(tester).read(railProvider.notifier).showChats();
        await showChat(tester, HarborAsk.releaseNotes.id);
      }

      Future<void> clickOpenIssue(WidgetTester tester) async {
        await tester.tap(openIssueButton);
        await settle(tester);
      }

      testWidgets(
        'when its card shows, '
        "then the title's words are in the app's own type, `--berth` alone in code's (L754).",
        (tester) async {
          await start(tester);

          expect(
            familiesDrawn(tester, titleIn(issueCardInChat, 'The CLI forgets')),
            [
              ('The CLI forgets ', Fonts.ui),
              ('--berth', Fonts.code),
              (' on restart', Fonts.ui),
            ],
          );
        },
      );

      testWidgets(
        "when its card's Open issue is clicked, "
        "then #6021 opens in the chat's place, its ‹ naming the chat (A688).",
        (tester) async {
          await start(tester);

          await clickOpenIssue(tester);

          expect(
            (
              chat: issueCardInChat.evaluate().length,
              issue: issueView.evaluate().length,
              title: inIssue(
                find.text(
                  'The CLI forgets --berth on restart',
                  findRichText: true,
                ),
              ).evaluate().isNotEmpty,
              back: tipOf(tester, find.byType(BackButtonGhost)),
            ),
            (chat: 0, issue: 1, title: true, back: 'Back to Release notes'),
          );
        },
      );

      testWidgets("when its card's Open issue is clicked, then the issue's ‹, "
          'then the chat is back, the rail in Chats as it was (A688).', (
        tester,
      ) async {
        await start(tester);
        await clickOpenIssue(tester);
        final opened = containerOf(tester).read(railProvider).view;

        await tester.tap(inIssue(find.byType(BackButtonGhost)));
        await settle(tester);

        final container = containerOf(tester);
        expect(
          (
            opened: opened,
            issue: issueView.evaluate().length,
            chat: container.read(openChatIdProvider),
            rail: container.read(railProvider).view,
            read: chatRead(tester).single,
          ),
          (
            opened: RailView.projects,
            issue: 0,
            chat: HarborAsk.releaseNotes.id,
            rail: RailView.chats,
            read: card,
          ),
        );
      });

      testWidgets(
        "when its card's Open issue is clicked, the issue's ‹, and then #6021's row in the list, "
        'then its ‹ goes back to the list (A688).',
        (tester) async {
          await start(tester);
          await clickOpenIssue(tester);
          await tester.tap(inIssue(find.byType(BackButtonGhost)));
          await settle(tester);
          containerOf(tester)
              .read(railProvider.notifier)
              .openProjectPage(MadeUp.harbor.id, ProjectPage.issues);
          await settle(tester);
          await showIssueTab(tester, IssueTab.yours);

          await tester.tap(issueRow(6021));
          await settle(tester);

          expect(
            tipOf(tester, inIssue(find.byType(BackButtonGhost))),
            'Back to Issues',
          );
        },
      );

      testWidgets(
        'when harbor reads harbor-owner/harbor by now, and Open issue is clicked, '
        "then harbor-dev/harbor's #6021 opens on GitHub, and the chat stays (A688).",
        (tester) async {
          await start(tester);
          backend.pickedGitHub(MadeUp.harbor.id, 'harbor-owner/harbor');
          await settle(tester);

          await clickOpenIssue(tester);

          expect(links.opened, [
            (
              Uri.parse('https://github.com/harbor-dev/harbor/issues/6021'),
              LaunchMode.externalApplication,
            ),
          ]);
          expect(chatRead(tester), [card]);
        },
      );
    },
  );
}
