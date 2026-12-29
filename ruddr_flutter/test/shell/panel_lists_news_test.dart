import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart' show PanelKind;
import 'package:ruddr_flutter/src/shell/side_panel.dart' show SidePanelView;

import '../support/decision_fixtures.dart';
import '../support/fixtures.dart';
import '../support/large_team.dart' show tellChat;
import '../support/motion.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/thread_news.dart';

// A chat's Decisions and Pages, open beside it, build nothing for what the
// chats' agents say, which neither draws (A678): every line of every chat
// built both whole, 65 and 154 ms of a line's frame in a chat of 560
// decisions and 148 pages.

void main() {
  group("Given Design pages' Decisions open beside it, P8 waiting on you,", () {
    testWidgets(
      'when a line of its agent comes, '
      'then nothing in the panel builds, lays out or paints but a face that moves.',
      (tester) async {
        final backend = KestrelPages.backend();
        await startWithPage(tester, backend, FakePageWeb());
        await goThrough(tester, PanelKind.decisions);

        final work = await workAtLine(
          tester,
          find.byType(SidePanelView),
          backend,
          PagesPage.chat.id,
          'Runs the tests',
        );

        expect(work, noWork);
      },
    );

    testWidgets(
      "when a line of Brief's agent, another chat's, comes, "
      'then nothing in the panel builds, lays out or paints but a face that moves.',
      (tester) async {
        final backend = KestrelPages.backend();
        await startWithPage(tester, backend, FakePageWeb());
        await goThrough(tester, PanelKind.decisions);

        final work = await workAtLine(
          tester,
          find.byType(SidePanelView),
          backend,
          DecisionsPage.brief.id,
          'Runs the tests',
        );

        expect(work, noWork);
      },
    );

    testWidgets(
      'when a member of its team comes, a question of its own waiting on you, '
      'then the list has that question too.',
      (tester) async {
        const member = ChatId(30);
        const question = 'Where does the crane stand?';
        final backend = FakeBackend(
          chats: DecisionsPage.chats,
          projects: Projects.all,
          decisions: [
            DecisionsPage.p8,
            Decision(
              id: const DecisionId(90),
              project: Projects.kestrel.id,
              topic: 'cranes',
              code: 'p1',
              chat: member,
              state: DecisionState.waiting,
              kind: DecisionKind.one,
              latestVersion: 1,
              question: question,
              openedAt: DateTime(2026, 11, 6, 10),
            ),
          ],
          decisionViews: DecisionsPage.views,
        );
        await startWithPage(tester, backend, FakePageWeb());
        await goThrough(tester, PanelKind.decisions);
        final listed = find.descendant(
          of: find.byType(SidePanelView),
          matching: find.text(question),
        );
        final before = listed.evaluate().length;

        backend.chats = [
          ...backend.chats,
          Chat(
            id: member,
            name: 'Cranes',
            project: Projects.kestrel.name,
            projectId: Projects.kestrel.id,
            coordinator: PagesPage.chat.id,
            latestAt: DateTime(2026, 11, 6, 10),
            seed: 'cranes',
          ),
        ];
        await tester.pump();
        await tester.pump(motionLimit);

        expect((before, listed.evaluate().length), (0, 1));
      },
    );
  });

  group("Given Design pages' Pages open beside it, kestrel's others open,", () {
    testWidgets(
      'when a line of its agent comes, '
      'then nothing in the panel builds, lays out or paints but a face that moves.',
      (tester) async {
        final backend = KestrelPages.backend();
        await startWithPage(tester, backend, FakePageWeb());
        await openPages(tester);
        await tester.tap(find.text("kestrel's other pages"));
        await letPageSettle(tester);

        final work = await workAtLine(
          tester,
          find.byType(SidePanelView),
          backend,
          PagesPage.chat.id,
          'Runs the tests',
        );

        expect(work, noWork);
      },
    );

    testWidgets(
      'when Brief, which holds one of the others, is renamed Short brief, '
      'then its pages stand under Short brief.',
      (tester) async {
        final backend = KestrelPages.backend();
        await startWithPage(tester, backend, FakePageWeb());
        await openPages(tester);
        await tester.tap(find.text("kestrel's other pages"));
        await letPageSettle(tester);

        await tellChat(
          tester,
          backend,
          DecisionsPage.brief.id,
          (chat) => chat.copyWith(name: 'Short brief'),
        );

        expect(
          pagesListed(tester),
          allOf(contains('Short brief'), isNot(contains('Brief'))),
        );
      },
    );
  });
}
