import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/app.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart';
import 'package:ruddr_flutter/src/shell/needs_you.dart';
import 'package:ruddr_flutter/src/shell/page_web.dart';
import 'package:ruddr_flutter/src/widgets/buttons.dart';

import '../support/app.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/phone_decision.dart';

/// The rows of Needs you with a line that reads [line].
Finder needOf(String line) =>
    find.ancestor(of: find.text(line), matching: find.byType(NeedRow));

void main() {
  group('Given P9 and P10 waiting on the decisions page,', () {
    late FakeBackend backend;

    setUp(() {
      backend = PagesPage.backend(
        row: PagesPage.page.copyWith(latestVersion: 2, seenVersion: 2),
        view: PagesPage.v2,
        questions: [PagesPage.p10, PagesPage.p9],
      );
    });

    testWidgets(
      'when the desktop lists Needs you, '
      "then Design pages' row leads with the page, the oldest there, and how many of its questions wait.",
      (tester) async {
        await startWithPage(tester, backend, FakePageWeb());

        expect(
          needOf('Decisions · Decisions page, 2 questions'),
          findsOneWidget,
        );
      },
    );

    testWidgets('when the desktop lists Needs you, '
        "then Design pages' row counts the page once, beside P8.", (
      tester,
    ) async {
      await startWithPage(tester, backend, FakePageWeb());

      expect(
        tester
            .widget<NeedCount>(
              find.descendant(
                of: needOf('Design pages · herdr'),
                matching: find.byType(NeedCount),
              ),
            )
            .count,
        2,
      );
    });

    testWidgets("when Design pages' row in Needs you is tapped, "
        'then the page opens with its first question beside it.', (
      tester,
    ) async {
      await startWithPage(tester, backend, FakePageWeb());

      await tester.tap(needOf('Design pages · herdr'));
      await letPageSettle(tester);

      final panel = ProviderScope.containerOf(
        tester.element(find.byType(RuddrApp)),
      ).read(sidePanelProvider);
      expect(
        (panel.agentPage, panel.pageShows),
        (PagesPage.id, const PageQuestionShows(DecisionId(9))),
      );
    });

    testWidgets('when the phone lists Needs you, '
        "then Design pages' row leads with the page, as the desktop's does.", (
      tester,
    ) async {
      await showHome(tester, backend);

      expect(needOf('Decisions · Decisions page, 2 questions'), findsOneWidget);
    });
  });

  group("Given the page's card in Design pages' chat,", () {
    testWidgets(
      'when the chat shows on the phone, '
      'then the card shows the page with Open page, which opens it full screen (L56).',
      (tester) async {
        await showHome(tester, PagesPage.backend());

        await showChat(tester, PagesPage.chat.id);

        expect(find.text('topic: Decisions page · v1'), findsOneWidget);
        expect(find.widgetWithText(Button, 'Open page'), findsOneWidget);
      },
    );

    testWidgets('when the chat shows on the desktop, '
        'then the card shows the page with Open page.', (tester) async {
      final web = FakePageWeb();
      await pumpApp(
        tester,
        backend: PagesPage.backend(),
        overrides: [pageWebProvider.overrideWithValue(web)],
      );
      await readDecisions(tester);

      await showChat(tester, PagesPage.chat.id);

      expect(find.text('topic: Decisions page · v1'), findsOneWidget);
      expect(find.widgetWithText(Button, 'Open page'), findsOneWidget);
    });
  });
}
