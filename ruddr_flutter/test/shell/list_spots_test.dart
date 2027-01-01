import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/chat.dart' show ChatId;
import 'package:ruddr_flutter/src/shell/chat_pages.dart' show PagesFind;
import 'package:ruddr_flutter/src/shell/chat_threads.dart' show ThreadsFind;
import 'package:ruddr_flutter/src/shell/decisions_state.dart' show PanelKind;
import 'package:ruddr_flutter/src/shell/list_groups.dart' show FoldingSection;
import 'package:ruddr_flutter/src/shell/side_panel.dart' show SidePanelView;

import '../support/app.dart';
import '../support/list_spots_fixtures.dart';
import '../support/motion.dart';
import '../support/pages.dart';
import '../support/fixtures.dart' show Projects;
import '../support/semantics.dart';
import '../support/work_fixtures.dart';
import 'code_door_test.dart' show showDoorsFiles;

// Each chat keeps where its panel's lists stand (A344): Pages, Decisions,
// Threads and Code's Files each come back where you left them as you
// return to the chat, whatever you scrolled meanwhile in another's; and
// Pages' list where you left it as you come back to it from a page.

/// The side panel.
Finder get panel => find.byType(SidePanelView);

/// The side panel's list.
Finder get panelList => listUnder(panel);

/// Scrolls the side panel's list down by [by], and lets it come to rest.
Future<void> scrollPanel(WidgetTester tester, double by) async {
  await tester.drag(panelList, Offset(0, -by));
  await settle(tester);
}

/// The decision at the top of the side panel's list, the first it shows
/// whole.
String topDecision(WidgetTester tester) {
  final top = tester.getTopLeft(panelList).dy;
  final decisions = [
    for (final text in tester.widgetList<Text>(
      find.descendant(
        of: panelList,
        matching: find.textContaining('Where does part'),
      ),
    ))
      (
        tester.getTopLeft(find.byWidget(text)).dy,
        text.data ?? text.textSpan!.toPlainText(),
      ),
  ]..sort((a, b) => a.$1.compareTo(b.$1));
  return decisions.firstWhere((decision) => decision.$1 >= top).$2;
}

/// Shows [chat] and goes through its door to [kind].
Future<void> showThrough(
  WidgetTester tester,
  ChatId chat,
  PanelKind kind,
) async {
  await showChat(tester, chat);
  await letPageSettle(tester);
  await goThrough(tester, kind);
}

/// Types [words] in the side panel's Find of Pages, and lets what it finds
/// come to rest; none for an empty [words], Find cleared.
Future<void> findPages(WidgetTester tester, String words) async {
  await tester.enterText(
    find.descendant(
      of: find.byType(PagesFind),
      matching: find.byType(EditableText),
    ),
    words,
  );
  await settle(tester);
}

/// Types [words] in the side panel's Find of Threads, and lets what it
/// finds come to rest; none for an empty [words], Find cleared.
Future<void> findThreads(WidgetTester tester, String words) async {
  await tester.enterText(
    find.descendant(
      of: find.byType(ThreadsFind),
      matching: find.byType(EditableText),
    ),
    words,
  );
  await settle(tester);
}

/// Makes the window [by] taller, and lets what that moves come to rest.
Future<void> growWindow(WidgetTester tester, double by) async {
  final size = tester.view.physicalSize;
  tester.view.physicalSize = Size(size.width, size.height + by);
  await letPageSettle(tester);
}

void main() {
  readsSemantics();

  group(
    'Given Design pages and Brief in kestrel on the desktop, each with 40 pages, 40 decisions and 40 threads, and 40 files more at the top of the worktree both work in,',
    () {
      Future<void> start(WidgetTester tester) =>
          startOnKestrel(tester, LongLists.backend());

      testWidgets(
        "when Design pages' Pages has its 35 more opened and is scrolled down, Brief's Pages opened, its 35 more too, and scrolled further, and Design pages shown again, "
        "then Design pages' Pages stand where you left them.",
        (tester) async {
          await start(tester);
          await showThrough(tester, CodeWork.designPages.id, PanelKind.pages);
          await tapAndSettle(tester, panel, '35 more');
          await scrollPanel(tester, 300);
          final left = standsAt(tester, panelList);

          await showThrough(tester, CodeWork.brief.id, PanelKind.pages);
          await tapAndSettle(tester, panel, '35 more');
          await scrollPanel(tester, 600);
          await showChat(tester, CodeWork.designPages.id);
          await letPageSettle(tester);

          expect(
            (at: standsAt(tester, panelList), scrolled: left > 0),
            (at: left, scrolled: true),
          );
        },
      );

      testWidgets(
        "when Design pages' Decisions is scrolled down, Brief's Decisions opened and scrolled further, and Design pages shown again, "
        "then Design pages' Decisions stand where you left them.",
        (tester) async {
          await start(tester);
          await showThrough(
            tester,
            CodeWork.designPages.id,
            PanelKind.decisions,
          );
          await scrollPanel(tester, 300);
          final left = standsAt(tester, panelList);

          await showThrough(tester, CodeWork.brief.id, PanelKind.decisions);
          await scrollPanel(tester, 600);
          await showChat(tester, CodeWork.designPages.id);
          await letPageSettle(tester);

          expect(
            (at: standsAt(tester, panelList), scrolled: left > 0),
            (at: left, scrolled: true),
          );
        },
      );

      testWidgets(
        "when Design pages' Code shows its Files, scrolled down, Brief's Files opened and scrolled further, and Design pages shown again, "
        "then Design pages' Files stand where you left them.",
        (tester) async {
          await start(tester);
          await showThrough(tester, CodeWork.designPages.id, PanelKind.code);
          await showDoorsFiles(tester);
          await scrollPanel(tester, 300);
          final left = standsAt(tester, panelList);

          await showThrough(tester, CodeWork.brief.id, PanelKind.code);
          await showDoorsFiles(tester);
          await scrollPanel(tester, 600);
          await showChat(tester, CodeWork.designPages.id);
          await letPageSettle(tester);

          expect(
            (at: standsAt(tester, panelList), scrolled: left > 0),
            (at: left, scrolled: true),
          );
        },
      );

      testWidgets(
        "when Design pages' Threads is scrolled down, Brief's Threads opened and scrolled further, and Design pages shown again, "
        "then Design pages' Threads stand where you left them.",
        (tester) async {
          await start(tester);
          await showThrough(tester, CodeWork.designPages.id, PanelKind.threads);
          await scrollPanel(tester, 300);
          final left = standsAt(tester, panelList);

          await showThrough(tester, CodeWork.brief.id, PanelKind.threads);
          await scrollPanel(tester, 600);
          await showChat(tester, CodeWork.designPages.id);
          await letPageSettle(tester);

          expect(
            (at: standsAt(tester, panelList), scrolled: left > 0),
            (at: left, scrolled: true),
          );
        },
      );

      // Find's list keeps no place of its own: the place you left stands while it
      // finds, and its list comes back there as Find clears (A344's round 3). A chat
      // you go back to has its Find as you left it, as all beside it (A811).
      testWidgets(
        "when Design pages' Threads is scrolled down, then Part typed in its Find and what it finds scrolled further, Brief's Threads shown, and Design pages shown again, "
        'then what it finds stands where you left it (A811).',
        (tester) async {
          await start(tester);
          await showThrough(tester, CodeWork.designPages.id, PanelKind.threads);
          await scrollPanel(tester, 300);
          final left = standsAt(tester, panelList);

          await findThreads(tester, 'Part');
          await scrollPanel(tester, 450);
          final found = standsAt(tester, panelList);
          await showThrough(tester, CodeWork.brief.id, PanelKind.threads);
          await showChat(tester, CodeWork.designPages.id);
          await letPageSettle(tester);

          expect(
            (at: standsAt(tester, panelList), foundElsewhere: found != left),
            (at: found, foundElsewhere: true),
          );
        },
      );

      testWidgets(
        "when Design pages' Threads is scrolled down, then Part typed in its Find, what it finds scrolled further, and Find cleared, "
        "then Design pages' Threads stand where you left them before Find.",
        (tester) async {
          await start(tester);
          await showThrough(tester, CodeWork.designPages.id, PanelKind.threads);
          await scrollPanel(tester, 300);
          final left = standsAt(tester, panelList);

          await findThreads(tester, 'Part');
          await scrollPanel(tester, 450);
          final found = standsAt(tester, panelList);
          await findThreads(tester, '');

          expect(
            (at: standsAt(tester, panelList), foundElsewhere: found != left),
            (at: left, foundElsewhere: true),
          );
        },
      );

      testWidgets(
        "when Design pages' Pages has its 35 more opened and is scrolled down, a page in sight picked, and the head's ‹ Pages clicked, "
        "then Design pages' Pages stand where you left them.",
        (tester) async {
          await start(tester);
          await showThrough(tester, CodeWork.designPages.id, PanelKind.pages);
          await tapAndSettle(tester, panel, '35 more');
          await scrollPanel(tester, 300);
          final left = standsAt(tester, panelList);

          await tester.tap(
            find
                .descendant(
                  of: panelList,
                  matching: find.textContaining(' · v1'),
                )
                .hitTestable()
                .first,
          );
          await letPageSettle(tester);
          await tester.tap(inLiveHead(find.bySemanticsLabel('Back to Pages')));
          await letPageSettle(tester);

          expect(
            (at: standsAt(tester, panelList), scrolled: left > 0),
            (at: left, scrolled: true),
          );
        },
      );

      // Find's list keeps no place: the place you left stands while it finds,
      // and its list comes back there as Find clears (A344's round 1).
      testWidgets(
        "when Design pages' Pages has its 35 more opened and is scrolled down, then part-40.html typed in its Find and cleared, "
        "then Design pages' Pages stand where you left them.",
        (tester) async {
          await start(tester);
          await showThrough(tester, CodeWork.designPages.id, PanelKind.pages);
          await tapAndSettle(tester, panel, '35 more');
          await scrollPanel(tester, 300);
          final left = standsAt(tester, panelList);

          await findPages(tester, 'part-40.html');
          await findPages(tester, '');

          expect(
            (at: standsAt(tester, panelList), scrolled: left > 0),
            (at: left, scrolled: true),
          );
        },
      );

      testWidgets(
        "when Design pages' Pages has its 35 more opened and is scrolled down, then Part typed in its Find and what it finds scrolled further, Brief's Pages shown, Design pages shown again, and Find cleared, "
        "then Design pages' Pages stand where you left them before Find.",
        (tester) async {
          await start(tester);
          await showThrough(tester, CodeWork.designPages.id, PanelKind.pages);
          await tapAndSettle(tester, panel, '35 more');
          await scrollPanel(tester, 300);
          final left = standsAt(tester, panelList);

          await findPages(tester, 'Part');
          await scrollPanel(tester, 450);
          await showThrough(tester, CodeWork.brief.id, PanelKind.pages);
          await showChat(tester, CodeWork.designPages.id);
          await letPageSettle(tester);
          await findPages(tester, '');

          expect(
            (at: standsAt(tester, panelList), scrolled: left > 0),
            (at: left, scrolled: true),
          );
        },
      );

      // A window grown at the list's foot pulls it up, and that is where
      // you leave it (A344's round 1).
      testWidgets(
        "when Design pages' Pages has its 35 more opened and is scrolled to its foot, the window made 100 taller, Brief's Pages shown, and Design pages shown again, "
        "then Design pages' Pages stand at the foot the taller window showed.",
        (tester) async {
          await start(tester);
          await showThrough(tester, CodeWork.designPages.id, PanelKind.pages);
          await tapAndSettle(tester, panel, '35 more');
          await scrollPanel(tester, 5000);
          final foot = standsAt(tester, panelList);
          await growWindow(tester, 100);
          final left = standsAt(tester, panelList);

          await showThrough(tester, CodeWork.brief.id, PanelKind.pages);
          await showChat(tester, CodeWork.designPages.id);
          await letPageSettle(tester);

          expect(
            (at: standsAt(tester, panelList), pulledUp: left < foot),
            (at: left, pulledUp: true),
          );
        },
      );

      testWidgets(
        "when Design pages' Pages has kestrel's other pages opened, Brief's Pages shown, and Design pages shown again, "
        "then kestrel's other pages stand open, Brief's under them.",
        (tester) async {
          await start(tester);
          await showThrough(tester, CodeWork.designPages.id, PanelKind.pages);
          await tapAndSettle(tester, panel, "kestrel's other pages");

          await showThrough(tester, CodeWork.brief.id, PanelKind.pages);
          await showChat(tester, CodeWork.designPages.id);
          await letPageSettle(tester);

          expect(
            find.descendant(of: panel, matching: find.text('Brief')),
            findsOneWidget,
          );
        },
      );

      testWidgets(
        "when Design pages' Decisions is scrolled to its foot and Settled's topic Part opened, Brief's Decisions shown, and Design pages shown again, "
        'then Part stands open.',
        (tester) async {
          await start(tester);
          await showThrough(
            tester,
            CodeWork.designPages.id,
            PanelKind.decisions,
          );
          await scrollPanel(tester, 5000);
          await tapAndSettle(tester, panel, 'Part');

          await showThrough(tester, CodeWork.brief.id, PanelKind.decisions);
          await showChat(tester, CodeWork.designPages.id);
          await letPageSettle(tester);

          expect(
            tester.getSemantics(
              find.descendant(
                of: panel,
                matching: find.bySemanticsLabel('Part'),
              ),
            ),
            isSemantics(isExpanded: true),
          );
        },
      );

      testWidgets(
        "when Design pages' Threads shows its resolved ones, Brief's Threads shown, and Design pages shown again, "
        "then Design pages' Threads still shows its resolved ones, none.",
        (tester) async {
          await start(tester);
          await showThrough(tester, CodeWork.designPages.id, PanelKind.threads);
          await tapAndSettle(tester, panel, 'Resolved');

          await showThrough(tester, CodeWork.brief.id, PanelKind.threads);
          await showChat(tester, CodeWork.designPages.id);
          await letPageSettle(tester);

          expect(
            find.descendant(
              of: panel,
              matching: find.text('No resolved threads'),
            ),
            findsOneWidget,
          );
        },
      );
    },
  );

  testWidgets(
    'Given Design pages in kestrel on the desktop, 60 of its decisions waiting on you, '
    "when its Decisions is scrolled past its first screens, Brief's Decisions shown, and Design pages shown again, "
    'then its Decisions stand on the one you left at their top.',
    (tester) async {
      await startOnKestrel(
        tester,
        LongLists.backend(
          decisions: LongLists.decisionsOf(
            CodeWork.designPages,
            6000,
            count: 120,
          ),
        ),
      );
      await showThrough(tester, CodeWork.designPages.id, PanelKind.decisions);
      await scrollPanel(tester, 2000);
      final left = topDecision(tester);

      await showThrough(tester, CodeWork.brief.id, PanelKind.decisions);
      await showChat(tester, CodeWork.designPages.id);
      await letPageSettle(tester);

      expect(
        (top: topDecision(tester), first: left == 'Where does part 1 go?'),
        (top: left, first: false),
      );
    },
  );

  // Code's Work keeps its Reviewed fold for the chat as its other lists'
  // folds are kept (A344's round 1).
  testWidgets(
    "Given Design pages and Brief in kestrel on the desktop, every unit of Design pages' team landed, its work under Reviewed, "
    "when Design pages' Code opens on its Work and its Reviewed is opened, Brief's Code shown, and Design pages shown again, "
    "then Design pages' Work shows its team's row under Reviewed, open.",
    (tester) async {
      final backend = LongLists.backend();
      backend.tellWork(Projects.kestrel.id, [
        CodeWork.optimizerWork,
        CodeWork.teamLanded,
        CodeWork.briefWork,
        CodeWork.implementer2Work,
      ]);
      await startOnKestrel(tester, backend);

      await showThrough(tester, CodeWork.designPages.id, PanelKind.code);
      await tester.tap(
        find.descendant(of: panel, matching: find.byType(FoldingSection)),
      );
      await settle(tester);
      await showThrough(tester, CodeWork.brief.id, PanelKind.code);
      await showChat(tester, CodeWork.designPages.id);
      await letPageSettle(tester);

      expect(
        find.descendant(
          of: panel,
          matching: find.textContaining('its units landed'),
        ),
        findsOneWidget,
      );
    },
  );
}
