import 'package:flutter/rendering.dart' show SemanticsNode;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/shell/decision_view.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart';
import 'package:ruddr_flutter/src/shell/page_pane.dart';
import 'package:ruddr_flutter/src/shell/project_decisions.dart';
import 'package:ruddr_flutter/src/shell/side_panel.dart';
import 'package:ruddr_flutter/src/theme/palette.dart';
import 'package:ruddr_flutter/src/widgets/chips.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';
import 'package:ruddr_flutter/src/widgets/count_pill.dart';

import '../support/app.dart';
import '../support/captures.dart' show desktopWithCodeRoom;
import '../support/decision_fixtures.dart';
import '../support/decision_panel.dart' show clickFoot, inPanel;
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/semantics.dart';
import '../support/system.dart';

// A chat's doors in its header (navigation.md, One door per kind; design
// page 14, states 1 and 2): Pages and Decisions, each once the chat has
// one, each counting what waits on you, a door opening its list in the side
// panel, whose head names what it holds, with no tabs; coming from the
// other door, back to where you were in it unless that ended; the door you
// are in, back to its list, and at its list already, closing the panel
// (A793); and each door its icon at every width, its name
// in its tip and its count a badge on its corner, as on the phone
// (newchat/p1 A; design page 70, section 2).

/// [finder]'s widgets in the chat's decisions, in the side panel.
Finder inDecisions(Finder finder) =>
    find.descendant(of: find.byType(ChatDecisions), matching: finder);

/// [text] in the chat's door to [kind], where it is drawn: none for a name
/// folded away.
Finder drawnInDoor(PanelKind kind, String text) =>
    find.descendant(of: doorTo(kind), matching: find.text(text)).hitTestable();

/// What the chat's door to [kind] says: its count, none while nothing waits.
List<String?> saidInDoor(WidgetTester tester, PanelKind kind) => [
  for (final text in tester.widgetList<Text>(
    find.descendant(of: doorTo(kind), matching: find.byType(Text)),
  ))
    text.data,
];

/// Where the chat's door to [kind] draws its icon, and its count.
Rect iconOf(WidgetTester tester, PanelKind kind) => tester.getRect(
  find.descendant(of: doorTo(kind), matching: find.byType(Glyph)),
);
Rect countOf(WidgetTester tester, PanelKind kind) => tester.getRect(
  find.descendant(of: doorTo(kind), matching: find.byType(CountPill)),
);

/// Brings decision [id] back to wait on you, as [backend]'s Design pages'
/// decisions were before it settled, and waits out what that moves.
Future<void> comeBack(
  WidgetTester tester,
  FakeBackend backend,
  DecisionId id,
) async {
  backend.decisions = [
    for (final decision in backend.decisions)
      decision.id == id
          ? DecisionsPage.decisions.firstWhere((each) => each.id == id)
          : decision,
  ];
  await deliver(tester);
  await settle(tester);
}

/// The door to [kind] as a screen reader finds it.
SemanticsNode doorRead(WidgetTester tester, PanelKind kind) =>
    tester.getSemantics(
      find.descendant(
        of: doorTo(kind),
        matching: find.byWidgetPredicate(
          (widget) =>
              widget is Semantics && (widget.properties.button ?? false),
        ),
      ),
    );

/// How far the ground of the door to [kind] has risen, from none to the
/// raised hover's whole.
double groundOf(WidgetTester tester, PanelKind kind) {
  final ground = tester
      .widgetList<Container>(
        find.descendant(of: doorTo(kind), matching: find.byType(Container)),
      )
      .first;
  final raised = Palette.of(tester.element(doorTo(kind))).hoverRaised;
  return (ground.decoration! as BoxDecoration).color!.a / raised.a;
}

/// Opens P8 from its row in the chat's decisions, and waits out what that
/// moves.
Future<void> pickP8(WidgetTester tester) async {
  await goThrough(tester, PanelKind.decisions);
  await tester.tap(inDecisions(find.text('P8')));
  await letPageSettle(tester);
}

/// Opens Where things stand from its row in the chat's pages, and waits out
/// what that moves.
Future<void> openWhereThingsStand(WidgetTester tester) async {
  await openPages(tester);
  await tester.tap(
    find.text('Where things stand · v2 · 2 threads wait on Design pages'),
  );
  await letPageSettle(tester);
}

/// The decision the side panel shows, if any.
DecisionId? decisionShown(WidgetTester tester) =>
    find.byType(DecisionPane).evaluate().isEmpty
    ? null
    : tester.widget<DecisionPane>(find.byType(DecisionPane)).id;

void main() {
  readsSemantics();

  group(
    'Given Design pages holding the decisions page, with P9 waiting on you on it, Where things stand, which asks nothing, and P8, waiting on you,',
    () {
      late FakeBackend backend;

      setUp(() {
        backend = KestrelPages.backend();
      });

      testWidgets('when Design pages shows, '
          'then its header has Decisions after Pages, counting P8 and P9.', (
        tester,
      ) async {
        await startWithPage(tester, backend, FakePageWeb());

        expect(drawnInDoor(PanelKind.decisions, '2'), findsOneWidget);
        expect(
          tester.getRect(doorTo(PanelKind.pages)).right,
          lessThan(tester.getRect(doorTo(PanelKind.decisions)).left),
        );
      });

      testWidgets('when Triage, which holds no page and no decision, shows, '
          'then its header has no door.', (tester) async {
        await startWithPage(tester, backend, FakePageWeb());

        await showChat(tester, ChatState.triage.id);

        expect(doorTo(PanelKind.pages), findsNothing);
        expect(doorTo(PanelKind.decisions), findsNothing);
      });

      group('when Decisions is clicked,', () {
        testWidgets(
          'then the side panel lists P8 and P9 under Waiting on you, P9 under its page.',
          (tester) async {
            await startWithPage(tester, backend, FakePageWeb());

            await goThrough(tester, PanelKind.decisions);

            expect(inDecisions(find.text('WAITING ON YOU')), findsOneWidget);
            expect(inDecisions(find.text('P8')), findsOneWidget);
            expect(inDecisions(find.text('P9')), findsOneWidget);
            expect(inDecisions(find.text('Decisions page')), findsOneWidget);
          },
        );

        testWidgets(
          "then the panel's head names Decisions, with no tabs, and where they come from, kestrel · Design pages.",
          (tester) async {
            await startWithPage(tester, backend, FakePageWeb());

            await goThrough(tester, PanelKind.decisions);

            expect(panelNamed('Decisions'), findsOneWidget);
            expect(panelNamed('kestrel · Design pages'), findsOneWidget);
            expect(
              find.descendant(
                of: find.byType(SidePanelView),
                matching: find.byWidgetPredicate((widget) => widget is Tabs),
              ),
              findsNothing,
            );
          },
        );

        testWidgets(
          'then Decisions is the door you are in, and Pages is not.',
          (tester) async {
            await startWithPage(tester, backend, FakePageWeb());

            await goThrough(tester, PanelKind.decisions);

            expect(
              doorRead(tester, PanelKind.decisions),
              isSemantics(isSelected: true),
            );
            expect(
              doorRead(tester, PanelKind.pages),
              isSemantics(isSelected: false),
            );
          },
        );

        testWidgets('then its ground rises within the motion limit.', (
          tester,
        ) async {
          await startWithPage(tester, backend, FakePageWeb());

          await tester.tap(doorTo(PanelKind.decisions));
          await tester.pump();
          await tester.pump(midMotion);
          final rising = groundOf(tester, PanelKind.decisions);
          await tester.pump(motionLimit - midMotion);

          expect(rising, inExclusiveRange(0, 1));
          expect(groundOf(tester, PanelKind.decisions), 1);
        });
      });

      testWidgets(
        "when Decisions is clicked and then P8's row, "
        'then P8 shows in the list\'s place, the head still naming Decisions.',
        (tester) async {
          await startWithPage(tester, backend, FakePageWeb());

          await pickP8(tester);

          expect(decisionShown(tester), DecisionsPage.p8.id);
          expect(find.byType(ChatDecisions), findsNothing);
          expect(panelNamed('Decisions'), findsOneWidget);
        },
      );

      testWidgets("when Decisions is clicked and then P8's row, "
          'then P8 fades in as the list fades out, within the motion limit.', (
        tester,
      ) async {
        await startWithPage(tester, backend, FakePageWeb());
        await goThrough(tester, PanelKind.decisions);

        await tester.tap(inDecisions(find.text('P8')));
        await tester.pump();
        await tester.pump(midMotion);
        final coming = opacityOf(tester, find.byType(DecisionPane));
        final going = opacityOf(tester, find.byType(ChatDecisions));
        await tester.pump(motionLimit - midMotion);

        expect(coming, inExclusiveRange(0, 1));
        expect(going, inExclusiveRange(0, 1));
        expect(opacityOf(tester, find.byType(DecisionPane)), 1);
        expect(find.byType(ChatDecisions), findsNothing);
      });

      testWidgets(
        'when P8 opens from Decisions and Decisions is clicked again, '
        "then the list takes P8's place.",
        (tester) async {
          await startWithPage(tester, backend, FakePageWeb());
          await pickP8(tester);

          await goThrough(tester, PanelKind.decisions);

          expect(find.byType(ChatDecisions), findsOneWidget);
          expect(decisionShown(tester), isNull);
        },
      );

      testWidgets('when Decisions is clicked twice, '
          'then the panel closes (A793).', (tester) async {
        await startWithPage(tester, backend, FakePageWeb());

        await goThrough(tester, PanelKind.decisions);
        await goThrough(tester, PanelKind.decisions);

        expect(find.byType(SidePanelView), findsNothing);
        expect(
          doorRead(tester, PanelKind.decisions),
          isSemantics(isSelected: false),
        );
      });

      testWidgets(
        'when P8 opens from Decisions and Decisions is clicked twice, '
        'then the panel closes (A793).',
        (tester) async {
          await startWithPage(tester, backend, FakePageWeb());
          await pickP8(tester);

          await goThrough(tester, PanelKind.decisions);
          await goThrough(tester, PanelKind.decisions);

          expect(find.byType(SidePanelView), findsNothing);
        },
      );

      testWidgets(
        'when P8 opens from Decisions and Decisions is clicked three times, '
        'then the panel opens again on the list (A793).',
        (tester) async {
          await startWithPage(tester, backend, FakePageWeb());
          await pickP8(tester);

          await goThrough(tester, PanelKind.decisions);
          await goThrough(tester, PanelKind.decisions);
          await goThrough(tester, PanelKind.decisions);

          expect(find.byType(ChatDecisions).hitTestable(), findsOneWidget);
          expect(decisionShown(tester), isNull);
        },
      );

      testWidgets(
        'when Where things stand is picked from Pages and Pages is clicked again, '
        "then the chat's pages list takes its place.",
        (tester) async {
          await startWithPage(tester, backend, FakePageWeb());
          await openWhereThingsStand(tester);

          await openPages(tester);

          expect(pagesList, findsOneWidget);
          expect(find.byType(PagePane), findsNothing);
        },
      );

      testWidgets(
        'when Where things stand is picked from Pages and Pages is clicked twice, '
        'then the panel closes (A793).',
        (tester) async {
          await startWithPage(tester, backend, FakePageWeb());
          await openWhereThingsStand(tester);

          await openPages(tester);
          await openPages(tester);

          expect(find.byType(SidePanelView), findsNothing);
        },
      );

      testWidgets(
        'when Where things stand is picked from Pages and Pages is clicked three times, '
        "then the panel opens again on the chat's pages list (A793).",
        (tester) async {
          await startWithPage(tester, backend, FakePageWeb());
          await openWhereThingsStand(tester);

          await openPages(tester);
          await openPages(tester);
          await openPages(tester);

          expect(pagesList.hitTestable(), findsOneWidget);
          expect(find.byType(PagePane), findsNothing);
        },
      );

      testWidgets('when Pages is clicked and then Decisions twice, '
          'then the panel closes, Pages with it (A793).', (tester) async {
        await startWithPage(tester, backend, FakePageWeb());
        await openPages(tester);

        await goThrough(tester, PanelKind.decisions);
        await goThrough(tester, PanelKind.decisions);

        expect(find.byType(SidePanelView), findsNothing);
      });

      group('when P8 opens from Decisions and then Pages is clicked,', () {
        testWidgets(
          "then the panel lists the chat's pages, its head naming Pages.",
          (tester) async {
            await startWithPage(tester, backend, FakePageWeb());
            await pickP8(tester);

            await openPages(tester);

            expect(pagesList, findsOneWidget);
            expect(panelNamed('Pages'), findsOneWidget);
          },
        );

        testWidgets(
          "then the head's Decisions fades out as Pages fades in, within the motion limit.",
          (tester) async {
            await startWithPage(tester, backend, FakePageWeb());
            await pickP8(tester);

            await tester.tap(pagesButton);
            await tester.pump();
            await tester.pump(midMotion);
            final coming = opacityOf(tester, panelNamed('Pages'));
            final going = opacityOf(tester, panelNamed('Decisions'));
            await tester.pump(motionLimit - midMotion);

            expect(coming, inExclusiveRange(0, 1));
            expect(going, inExclusiveRange(0, 1));
            expect(opacityOf(tester, panelNamed('Pages')), 1);
            expect(panelNamed('Decisions'), findsNothing);
          },
        );
      });

      testWidgets(
        'when P8 is opened from Decisions, Pages clicked, and Decisions clicked again, '
        'then P8 shows again, where you were.',
        (tester) async {
          await startWithPage(tester, backend, FakePageWeb());
          await pickP8(tester);
          await openPages(tester);

          await goThrough(tester, PanelKind.decisions);

          expect(decisionShown(tester), DecisionsPage.p8.id);
        },
      );

      testWidgets(
        'when P8 is opened from Decisions, Pages clicked, P8 settled meanwhile, and Decisions clicked again, '
        'then the list shows in its place.',
        (tester) async {
          await startWithPage(tester, backend, FakePageWeb());
          await pickP8(tester);
          await openPages(tester);
          backend.decisions = [
            for (final decision in backend.decisions)
              decision.id == DecisionsPage.p8.id
                  ? decision.copyWith(state: DecisionState.settled)
                  : decision,
          ];
          await deliver(tester);

          await goThrough(tester, PanelKind.decisions);

          expect(find.byType(ChatDecisions), findsOneWidget);
          expect(decisionShown(tester), isNull);
        },
      );

      testWidgets(
        'when Where things stand is picked from Pages, Decisions clicked, and Pages clicked again, '
        'then Where things stand shows again, where you were.',
        (tester) async {
          await startWithPage(tester, backend, FakePageWeb());
          await openWhereThingsStand(tester);
          await goThrough(tester, PanelKind.decisions);

          await openPages(tester);

          expect(
            tester.widget<PagePane>(find.byType(PagePane)).page,
            KestrelPages.state.id,
          );
        },
      );

      testWidgets(
        'when P9 is opened on the decisions page, Decisions clicked, P9 settled meanwhile, and Pages clicked again, '
        "then the chat's pages list shows in the page's place.",
        (tester) async {
          await startWithPage(tester, backend, FakePageWeb(), size: wideWindow);
          await openPageIn(tester, shows: PageQuestionShows(PagesPage.p9.id));
          await goThrough(tester, PanelKind.decisions);
          backend.decisions = [
            for (final decision in backend.decisions)
              decision.id == PagesPage.p9.id
                  ? decision.copyWith(state: DecisionState.settled)
                  : decision,
          ];
          await deliver(tester);

          await openPages(tester);

          expect(pagesList, findsOneWidget);
          expect(find.byType(PagePane), findsNothing);
        },
      );

      testWidgets(
        "when Where things stand's n1 is opened, Decisions clicked, n1 resolved meanwhile, and Pages clicked again, "
        "then the chat's pages list shows in the page's place.",
        (tester) async {
          await startWithPage(tester, backend, FakePageWeb(), size: wideWindow);
          await openPageIn(
            tester,
            id: KestrelPages.state.id,
            shows: const PageNoteShows('n1'),
          );
          await goThrough(tester, PanelKind.decisions);
          backend.tellPage(
            KestrelPages.state.id,
            KestrelPages.stateView.gained(
              PageEntry(
                kind: PageEntryKind.resolve,
                at: DateTime(2026, 11, 6, 15),
                note: 'n1',
                upTo: 2,
              ),
            ),
          );
          await deliver(tester);

          await openPages(tester);

          expect(pagesList, findsOneWidget);
          expect(find.byType(PagePane), findsNothing);
        },
      );

      testWidgets(
        'when Decisions is clicked, the panel closed with ✕, and Decisions clicked again, '
        'then the list shows, the place forgotten.',
        (tester) async {
          await startWithPage(tester, backend, FakePageWeb());
          await pickP8(tester);
          await tester.tap(find.bySemanticsLabel('Close the panel'));
          await letPageSettle(tester);

          await goThrough(tester, PanelKind.decisions);

          expect(find.byType(ChatDecisions), findsOneWidget);
          expect(decisionShown(tester), isNull);
        },
      );
    },
  );

  testWidgets(
    'Given Design pages with P8 settled, and no page asking anything, '
    'when Design pages shows, '
    'then its Decisions has no count, nothing waiting on you.',
    (tester) async {
      final backend = KestrelPages.backend()
        ..decisions = [
          for (final decision in DecisionsPage.decisions)
            decision.id == DecisionsPage.p8.id
                ? decision.copyWith(state: DecisionState.settled)
                : decision,
        ];
      await startWithPage(tester, backend, FakePageWeb());

      expect(saidInDoor(tester, PanelKind.decisions), isEmpty);
    },
  );

  group(
    'Given Design pages with P8 settled and no page asking anything, its Decisions counting none,',
    () {
      late FakeBackend backend;

      setUp(() {
        backend = KestrelPages.backend()
          ..decisions = [
            for (final decision in DecisionsPage.decisions)
              decision.id == DecisionsPage.p8.id
                  ? decision.copyWith(state: DecisionState.settled)
                  : decision,
          ];
      });

      testWidgets(
        'when P8 comes back to wait on you, '
        'then its Decisions takes the room it took without its count (newchat/p1 A).',
        (tester) async {
          await startWithPage(tester, backend, FakePageWeb());
          final before = tester.getRect(doorTo(PanelKind.decisions));

          await comeBack(tester, backend, DecisionsPage.p8.id);

          expect(tester.getRect(doorTo(PanelKind.decisions)), before);
        },
      );

      testWidgets(
        'when P8 comes back to wait on you, '
        'then its Pages, beside its Decisions, stands where it stood (newchat/p1 A).',
        (tester) async {
          await startWithPage(tester, backend, FakePageWeb());
          final before = tester.getRect(doorTo(PanelKind.pages));

          await comeBack(tester, backend, DecisionsPage.p8.id);

          expect(tester.getRect(doorTo(PanelKind.pages)), before);
        },
      );

      testWidgets(
        'when P8 comes back to wait on you, '
        "then its Decisions' count stands over its icon's top right corner, as on the phone (newchat/p1 A).",
        (tester) async {
          await startWithPage(tester, backend, FakePageWeb());

          await comeBack(tester, backend, DecisionsPage.p8.id);

          final icon = iconOf(tester, PanelKind.decisions);
          final count = countOf(tester, PanelKind.decisions);
          expect(count.contains(icon.topRight), isTrue);
          expect(count.center.dx, greaterThan(icon.center.dx));
          expect(count.center.dy, lessThan(icon.center.dy));
        },
      );
    },
  );

  testWidgets(
    "Given Design pages, its Pages counting the decisions page alone, for P9 waiting on you on it, P9 open in the panel, and a server slow to answer, "
    'when you answer P9 with A, '
    'then its Pages counts none from then on, before the server has your answer.',
    (tester) async {
      final backend = KestrelPages.backend();
      holdAnswers(backend);
      await startWithPage(tester, backend, FakePageWeb());
      final before = saidInDoor(tester, PanelKind.pages);
      openDecision(tester, PagesPage.p9.id);
      await tester.pump();
      await settle(tester);

      await tester.tap(inPanel(find.text('An overlay with its own instance')));
      await settle(tester);
      await clickFoot(tester, 'Answer A');
      await settle(tester);

      expect(before, ['1']);
      expect(doorTo(PanelKind.pages), findsOneWidget);
      expect(saidInDoor(tester, PanelKind.pages), isEmpty);
    },
  );

  group(
    'Given Search, the coordinator of a team whose implementer waits on you with C4, besides its own P3,',
    () {
      late FakeBackend backend;

      setUp(() {
        backend = FakeBackend(
          chats: [
            for (final chat in TeamState.chats)
              if (chat.state == AgentState.working)
                chat.copyWith(state: AgentState.idle)
              else
                chat,
          ],
          projects: Projects.all,
          decisions: [
            DecisionsPage.search,
            Decision(
              id: const DecisionId(40),
              project: Projects.larch.id,
              topic: 'search',
              code: 'c4',
              chat: TeamState.implementer.id,
              state: DecisionState.waiting,
              kind: DecisionKind.check,
              latestVersion: 1,
              openedAt: DateTime(2026, 11, 6, 14, 30),
            ),
          ],
          decisionViews: DecisionsPage.views,
        );
      });

      testWidgets('when Search shows, '
          "then its Decisions counts its own and its implementer's.", (
        tester,
      ) async {
        await startWithPage(tester, backend, FakePageWeb());

        await showChat(tester, ChatState.search.id);

        expect(drawnInDoor(PanelKind.decisions, '2'), findsOneWidget);
      });

      testWidgets("when Search's Decisions is clicked, "
          "then the list holds its P3 and its implementer's C4.", (
        tester,
      ) async {
        await startWithPage(tester, backend, FakePageWeb());
        await showChat(tester, ChatState.search.id);

        await goThrough(tester, PanelKind.decisions);

        expect(inDecisions(find.text('P3')), findsOneWidget);
        expect(inDecisions(find.text('C4')), findsOneWidget);
      });
    },
  );

  group(
    'Given Design pages, named at length, in a desktop window as wide as a drawing,',
    () {
      late FakeBackend backend;

      setUp(() {
        backend = KestrelPages.backend()
          ..chats = [
            for (final chat in DecisionsPage.chats)
              chat.id == DecisionsPage.designPages.id
                  ? chat.copyWith(
                      name: 'Design pages: the changelog, then the navigation',
                    )
                  : chat,
          ];
      });

      testWidgets(
        'when it shows 1280 wide, the panel closed, '
        'then its doors are their icons, named in their tips and not in words (newchat/p1 A).',
        (tester) async {
          await startWithPage(tester, backend, FakePageWeb());

          expect(drawnInDoor(PanelKind.pages, 'Pages'), findsNothing);
          expect(drawnInDoor(PanelKind.decisions, 'Decisions'), findsNothing);
          expect(doorTipOf(PanelKind.pages, 'Pages'), findsOneWidget);
          expect(doorTipOf(PanelKind.decisions, 'Decisions'), findsOneWidget);
        },
      );

      testWidgets(
        'when it shows 1600 wide, the panel closed, '
        'then its doors are their icons, named in their tips and not in words (newchat/p1 A).',
        (tester) async {
          await startWithPage(
            tester,
            backend,
            FakePageWeb(),
            size: const Size(1600, 900),
          );

          expect(drawnInDoor(PanelKind.pages, 'Pages'), findsNothing);
          expect(drawnInDoor(PanelKind.decisions, 'Decisions'), findsNothing);
          expect(doorTipOf(PanelKind.pages, 'Pages'), findsOneWidget);
          expect(doorTipOf(PanelKind.decisions, 'Decisions'), findsOneWidget);
        },
      );

      testWidgets('when P8 opens in the panel beside it, '
          'then its doors keep their icons and counts.', (tester) async {
        await startWithPage(
          tester,
          backend,
          FakePageWeb(),
          size: desktopWithCodeRoom,
        );

        openDecision(tester, DecisionsPage.p8.id);
        await letPageSettle(tester);

        expect(drawnInDoor(PanelKind.pages, 'Pages'), findsNothing);
        expect(drawnInDoor(PanelKind.decisions, 'Decisions'), findsNothing);
        expect(drawnInDoor(PanelKind.pages, '1'), findsOneWidget);
        expect(drawnInDoor(PanelKind.decisions, '2'), findsOneWidget);
      });
    },
  );

  testWidgets('Given Design pages and reduced motion, '
      'when Decisions is clicked, '
      'then one frame raises its ground whole.', (tester) async {
    setReducedMotion(tester);
    await startWithPage(tester, KestrelPages.backend(), FakePageWeb());

    await tester.tap(doorTo(PanelKind.decisions));
    await tester.pump();

    expect(groundOf(tester, PanelKind.decisions), 1);
  });

  testWidgets(
    'Given P8 open from Design pages\' Decisions, and reduced motion, '
    'when Pages is clicked, '
    "then one frame names Pages in the panel's head, whole.",
    (tester) async {
      setReducedMotion(tester);
      await startWithPage(tester, KestrelPages.backend(), FakePageWeb());
      await pickP8(tester);

      await tester.tap(pagesButton);
      await tester.pump();

      expect(opacityOf(tester, panelNamed('Pages')), 1);
      expect(panelNamed('Decisions'), findsNothing);
    },
  );
}
