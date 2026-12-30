import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/phone/decision_screen.dart';
import 'package:ruddr_flutter/src/phone/page_screen.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart';
import 'package:ruddr_flutter/src/shell/project_decisions.dart';
import 'package:ruddr_flutter/src/theme/tokens.dart';

import '../shell/chat_doors_test.dart' show drawnInDoor, inDecisions;
import '../support/app.dart';
import '../support/decision_fixtures.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/phone.dart';
import '../support/semantics.dart';

// A chat's doors on the phone (navigation.md, The phone): the row under its
// app bar carries Pages and Decisions, each its icon with its count on its
// corner, as the desktop's (L436), and each list is a screen of its own
// over the chat.

/// [finder]'s widgets on the chat's decisions' screen.
Finder onDecisionsScreen(Finder finder) =>
    find.descendant(of: find.byType(DecisionsScreen), matching: finder);

void main() {
  readsSemantics();

  group(
    'Given Design pages open on the phone, P8 waiting on you, and P9 on the decisions page,',
    () {
      late FakeBackend backend;

      setUp(() {
        backend = KestrelPages.backend();
      });

      Future<void> show(WidgetTester tester) async {
        await startPhoneWithPage(tester, backend, FakePageWeb());
        await showChat(tester, PagesPage.chat.id);
      }

      testWidgets(
        'when it shows, '
        'then Pages and Decisions take the corners of a control as tall as they are (L436).',
        (tester) async {
          await show(tester);

          BorderRadiusGeometry? cornersOf(PanelKind kind) =>
              (tester
                          .widget<Container>(
                            find
                                .descendant(
                                  of: doorTo(kind),
                                  matching: find.byType(Container),
                                )
                                .first,
                          )
                          .decoration!
                      as BoxDecoration)
                  .borderRadius;
          BorderRadiusGeometry controlOf(PanelKind kind) =>
              BorderRadius.circular(
                Radii.control(
                  tester
                      .getSize(
                        find
                            .descendant(
                              of: doorTo(kind),
                              matching: find.byType(Container),
                            )
                            .first,
                      )
                      .height,
                ),
              );
          expect(
            (
              pages: cornersOf(PanelKind.pages),
              decisions: cornersOf(PanelKind.decisions),
            ),
            (
              pages: controlOf(PanelKind.pages),
              decisions: controlOf(PanelKind.decisions),
            ),
          );
        },
      );

      testWidgets(
        'when it shows, '
        'then the row under its app bar has Pages and Decisions, each its count without its name (L436).',
        (tester) async {
          await show(tester);

          expect(
            (
              pages: drawnInDoor(PanelKind.pages, '1').evaluate().length,
              decisions: drawnInDoor(
                PanelKind.decisions,
                '2',
              ).evaluate().length,
              pagesName: drawnInDoor(
                PanelKind.pages,
                'Pages',
              ).evaluate().length,
              decisionsName: drawnInDoor(
                PanelKind.decisions,
                'Decisions',
              ).evaluate().length,
            ),
            (pages: 1, decisions: 1, pagesName: 0, decisionsName: 0),
          );
        },
      );

      testWidgets(
        "when its Decisions under the app bar is tapped, "
        "then the chat's decisions take the whole screen, named Decisions over Design pages.",
        (tester) async {
          await show(tester);

          await goThrough(tester, PanelKind.decisions);

          expect(
            tester.getRect(find.byType(DecisionsScreen)),
            Offset.zero & phoneDrawing,
          );
          expect(onDecisionsScreen(find.text('Decisions')), findsOneWidget);
          expect(
            onDecisionsScreen(find.text(DecisionsPage.designPages.name)),
            findsOneWidget,
          );
          expect(inDecisions(find.text('P8')), findsOneWidget);
        },
      );

      testWidgets(
        "when its Decisions under the app bar is tapped and then P8's row, "
        'then P8 opens on its own screen.',
        (tester) async {
          await show(tester);
          await goThrough(tester, PanelKind.decisions);

          await tester.tap(inDecisions(find.text('P8')));
          await letPageSettle(tester);

          expect(
            tester.widget<DecisionScreen>(find.byType(DecisionScreen)).id,
            DecisionsPage.p8.id,
          );
        },
      );

      testWidgets(
        "when its Decisions under the app bar, P8's row and P8's ← are tapped in turn, "
        "then the chat's decisions show again, under it.",
        (tester) async {
          await show(tester);
          await goThrough(tester, PanelKind.decisions);
          await tester.tap(inDecisions(find.text('P8')));
          await letPageSettle(tester);

          await tester.tap(
            find.descendant(
              of: find.byType(DecisionScreen),
              matching: find.bySemanticsLabel('Back'),
            ),
          );
          await letPageSettle(tester);

          expect(find.byType(DecisionScreen), findsNothing);
          expect(inDecisions(find.text('P8')), findsOneWidget);
        },
      );

      testWidgets(
        'when its Decisions under the app bar is tapped, then ←, and then Decisions again, '
        "then the chat's decisions take the whole screen again (A793).",
        (tester) async {
          await show(tester);
          await goThrough(tester, PanelKind.decisions);
          await tester.tap(onDecisionsScreen(find.bySemanticsLabel('Back')));
          await letPageSettle(tester);

          await goThrough(tester, PanelKind.decisions);

          expect(
            tester.getRect(find.byType(DecisionsScreen)),
            Offset.zero & phoneDrawing,
          );
          expect(inDecisions(find.text('P8')), findsOneWidget);
        },
      );

      testWidgets("when its Decisions under the app bar is tapped and then ←, "
          'then the chat shows again, the list gone.', (tester) async {
        await show(tester);
        await goThrough(tester, PanelKind.decisions);

        await tester.tap(onDecisionsScreen(find.bySemanticsLabel('Back')));
        await letPageSettle(tester);

        expect(find.byType(DecisionsScreen), findsNothing);
        expect(find.byType(ChatDecisions), findsNothing);
        expect(find.text('Open page'), findsOneWidget);
      });
    },
  );
}
