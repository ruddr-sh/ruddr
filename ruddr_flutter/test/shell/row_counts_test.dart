import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart' show PanelKind;
import 'package:ruddr_flutter/src/shell/chat_doors.dart';

import '../support/decision_fixtures.dart';
import '../support/fixtures.dart';
import '../support/focus.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/phone_decision.dart';
import '../support/semantics.dart';

// A chat's row counts each question, as its head's badge counts them and
// its card lists them, a page's under the page (shell.md, *What waits rides
// on its chat's row, and Focus gathers it*; needs-you/p2 E; the owner,
// 2026-12-11, on Payments' row: "Is this count correct?").

/// A check of Design pages', [code] in [topic], in [state], opened at
/// [openedAt].
Decision designPagesCheck(
  int id, {
  required String topic,
  required String code,
  required DecisionState state,
  required DateTime openedAt,
}) => Decision(
  id: DecisionId(id),
  project: PagesPage.page.project,
  topic: topic,
  code: code,
  chat: PagesPage.chat.id,
  state: state,
  kind: DecisionKind.check,
  latestVersion: 1,
  openedAt: openedAt,
);

/// Design pages' chat, waiting on you for [waiting], with [notBlocking]
/// that its agent goes on without, the decisions page at v2 and its view.
FakeBackend designPagesWaits({
  required List<Decision> waiting,
  required List<Decision> notBlocking,
}) {
  final decisions = [...waiting, ...notBlocking];
  return FakeBackend(
    chats: DecisionsPage.chats,
    projects: Projects.all,
    threads: {
      PagesPage.chat.id: [PagesPage.card],
    },
    decisions: decisions,
    decisionViews: {
      for (final decision in decisions)
        decision.id: DecisionView(
          version: 1,
          blocks: [DecisionBlock(id: 'q', text: 'Check ${decision.code}')],
        ),
      PagesPage.p9.id: PagesPage.p9View,
      PagesPage.p10.id: PagesPage.p10View,
    },
    pages: [PagesPage.page.copyWith(latestVersion: 2, seenVersion: 2)],
    pageViews: {PagesPage.id: PagesPage.v2},
    pageFiles: PagesPage.files,
  );
}

void main() {
  readsSemantics();

  group(
    'Given Design pages with one check waiting on you, c13, and four not blocking, P9 and P10 on the decisions page, c12 and c1 alone,',
    () {
      late FakeBackend backend;

      setUp(() {
        backend = designPagesWaits(
          waiting: [
            designPagesCheck(
              313,
              topic: 'cloud',
              code: 'c13',
              state: DecisionState.waiting,
              openedAt: DateTime(2026, 11, 6, 14, 15),
            ),
          ],
          notBlocking: [
            PagesPage.p9.copyWith(state: DecisionState.notBlocking),
            PagesPage.p10.copyWith(state: DecisionState.notBlocking),
            designPagesCheck(
              312,
              topic: 'cloud',
              code: 'c12',
              state: DecisionState.notBlocking,
              openedAt: DateTime(2026, 11, 6, 14, 10),
            ),
            designPagesCheck(
              301,
              topic: 'early-list',
              code: 'c1',
              state: DecisionState.notBlocking,
              openedAt: DateTime(2026, 11, 6, 14, 12),
            ),
          ],
        );
      });

      testWidgets('when the desktop lists All, '
          "then Design pages' row counts 1 on gold and 4 on its ring.", (
        tester,
      ) async {
        await startWithPage(tester, backend, FakePageWeb());

        expect(countsOn(tester, 'Design pages'), 'gold 1, ring 4');
      });

      testWidgets(
        'when the desktop lists All, '
        "then Design pages' row tells a screen reader that 1 needs you and 4 don't block, after its time.",
        (tester) async {
          await startWithPage(tester, backend, FakePageWeb());

          expect(
            rowHeard(tester, 'Design pages'),
            endsWith(', 1 needs you, 4 not blocking'),
          );
        },
      );

      testWidgets('when the desktop lists Focus, '
          "then Design pages' row counts 1 on gold and 4 on its ring.", (
        tester,
      ) async {
        await startWithPage(tester, backend, FakePageWeb());

        await lookThrough(tester, 'Focus');

        expect(countsOn(tester, 'Design pages'), 'gold 1, ring 4');
      });

      testWidgets(
        "when the pointer rests on Design pages' row, "
        "then its card's head reads 1 needs you and 4 not blocking, as many as the head's Decisions badge, 5.",
        (tester) async {
          await startWithPage(tester, backend, FakePageWeb());

          await restOnRow(tester, 'Design pages');

          expect(
            (
              card: cardLines(tester).take(2).join(' / '),
              badge: tester
                  .widget<ChatDoor>(doorTo(PanelKind.decisions))
                  .waiting,
            ),
            (card: 'Design pages / 1 needs you · 4 not blocking', badge: 5),
          );
        },
      );

      testWidgets("when the pointer rests on Design pages' row, "
          "then its card stands P9 and P10 under the decisions page's line.", (
        tester,
      ) async {
        await startWithPage(tester, backend, FakePageWeb());

        await restOnRow(tester, 'Design pages');

        final lines = cardLines(tester);
        final page = lines.indexOf('Decisions page');
        expect(lines.sublist(page, page + 9), [
          'Decisions page',
          '2 questions',
          'Open page',
          PagesPage.p9Question,
          '4 min',
          'decisions-page/p9',
          PagesPage.p10Question,
          '3 min',
          'decisions-page/p10',
        ]);
      });

      testWidgets('when the phone lists the chats, '
          "then Design pages' row counts 1 on gold and 4 on its ring.", (
        tester,
      ) async {
        await showHome(tester, backend);

        expect(countsOn(tester, 'Design pages'), 'gold 1, ring 4');
      });
    },
  );
}
