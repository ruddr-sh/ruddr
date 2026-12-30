import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/page_edit.dart' show PageMode;
import 'package:ruddr_flutter/src/shell/page_field.dart' show PageField;
import 'package:ruddr_flutter/src/widgets/popover.dart'
    show MenuItem, MenuPanel;

import '../support/app.dart' show FakeFrame;
import '../support/keys.dart' show findTip;
import '../support/motion.dart' show eachFrame, motionLimit;
import '../support/page_fixtures.dart';
import '../support/page_head.dart';
import '../support/pages.dart';
import '../support/semantics.dart';
import '../support/side_lines.dart' show leaveWide;
import '../support/type_in_page.dart' show caretInRead;
import 'head_beside_page_test.dart' show headButton, pageTitle, siteTab;
import 'new_page_test.dart' show drift;
import 'page_bar_test.dart' show cutInHead, inMenu, menuItems;
import 'page_edit_test.dart' show changeFirstItem, publishV2;

// What a page's bar has no room for folds whole, in one order (A767): its file's
// folder, then its name; its title, down to its least; its tools, into ⋯; Discard, first
// there; then its switch, as its icons, then into ⋯. Its version, the count of your
// changes, Save, ⋯, Expand and ✕ always stand; where the title has no room for its
// first letter beside them, the count as its dot alone, then Save saying no more. The window's buttons, as on Windows, take their room
// of a panel at the window's end, so less of it is the bar's than on a Mac.

/// What the page's head shows, and what of it stands cut: nothing ever does.
({String stands, String cut}) headOf(WidgetTester tester) =>
    (stands: headStands(tester), cut: cutInHead(tester).join(', '));

/// Opens the head's ⋯.
Future<void> openMore(WidgetTester tester) async {
  await tester.tap(headButton('More'));
  await letPageSettle(tester);
}

/// Picks [item] from the head's ⋯.
Future<void> pickFromMore(WidgetTester tester, String item) async {
  await openMore(tester);
  await tester.tap(inMenu(item));
  await letPageSettle(tester);
}

/// The items of the open ⋯ that are marked.
List<String> marked(WidgetTester tester) => [
  for (final item in tester.widgetList<MenuItem>(
    find.descendant(
      of: find.byType(MenuPanel),
      matching: find.byType(MenuItem),
    ),
  ))
    if (item.chosen) item.label,
];

/// Your change to the list's first item, line 5 of v1.
const itemLine = (from: 5, to: 5);

void main() {
  readsSemantics();

  group(
    "Given Design pages' Markdown page of twelve items, its panel 400 points wide, on Windows,",
    () {
      Future<void> openIt(WidgetTester tester) =>
          openInPanel(tester, twelveItems(), panel: 400);

      testWidgets('when it opens, '
          'then its switch stands in ⋯, and nothing in its bar is cut.', (
        tester,
      ) async {
        await openIt(tester);

        expect(headOf(tester), (
          stands:
              'Back to Design pages | Decisions | v1 | More | Expand | Close the panel',
          cut: '',
        ));
      });

      testWidgets(
        'when one item is changed, '
        "then the count is its dot, Save says no more, the title's words are cut, and nothing else is.",
        (tester) async {
          await openIt(tester);

          await changeItems(tester, 1);

          expect(headOf(tester), (
            stands:
                'Back to Design pages | Decisions… | v1 | ● | Save | More | Expand | Close the panel',
            cut: '',
          ));
        },
      );

      testWidgets('when twelve items are changed, '
          'then the bar stands as with one.', (tester) async {
        await openIt(tester);

        await changeItems(tester, 12);

        expect(headOf(tester), (
          stands:
              'Back to Design pages | Decisions… | v1 | ● | Save | More | Expand | Close the panel',
          cut: '',
        ));
      });

      testWidgets(
        'when twelve items are changed and ⋯ is clicked, '
        "then it holds what's changed and Discard first, then +, the tools, and the switch's three last, Edit marked.",
        (tester) async {
          await openIt(tester);
          await changeItems(tester, 12);

          await openMore(tester);

          expect(
            (
              items: menuItems(tester).join(' / '),
              marked: marked(tester).join(' / '),
            ),
            (
              items:
                  '12 changes / Discard / New page / Notes go together / Threads / Note / Read / Edit / Markdown',
              marked: 'Edit',
            ),
          );
        },
      );

      testWidgets('when Edit is picked from ⋯, '
          'then the page is in Edit, its caret in it.', (tester) async {
        await openIt(tester);

        await pickFromMore(tester, 'Edit');
        await caretInRead(tester, 'Item 1 waits.');

        expect(find.byKey(PageField.caret), findsOneWidget);
      });

      testWidgets(
        "when one item is changed and the count's dot is clicked, "
        'then the page shows the change, and the dot offers to go back to typing.',
        (tester) async {
          await openIt(tester);
          await changeItems(tester, 1);

          await tester.tap(inLiveHead(findTip('Show your changes')));
          await letPageSettle(tester);

          expect(inLiveHead(findTip('Go back to typing')), findsOneWidget);
        },
      );

      testWidgets(
        'when one item is changed and 1 change is picked from ⋯, '
        'then the page shows the change, and the dot offers to go back to typing.',
        (tester) async {
          await openIt(tester);
          await changeItems(tester, 1);

          await pickFromMore(tester, '1 change');

          expect(inLiveHead(findTip('Go back to typing')), findsOneWidget);
        },
      );

      testWidgets('when one item is changed and Save is clicked, '
          'then the server is sent the change, for the next version.', (
        tester,
      ) async {
        final backend = twelveItems();
        await openInPanel(tester, backend, panel: 400);
        await changeItems(tester, 1);

        await tester.tap(inLiveHead(find.text('Save')));
        await letPageSettle(tester);

        expect(
          [
            for (final save in backend.markdownSaves)
              (version: save.version, changes: save.changes.length),
          ],
          [(version: 1, changes: 1)],
        );
      });
    },
  );

  group(
    "Given Design pages' Markdown page of twelve items, its panel 472 points wide, on Windows,",
    () {
      Future<void> openIt(WidgetTester tester) =>
          openInPanel(tester, twelveItems(), panel: 472);

      testWidgets('when it opens, '
          'then its switch stands as its three icons, the tools in ⋯.', (
        tester,
      ) async {
        await openIt(tester);

        expect(headOf(tester), (
          stands:
              'Back to Design pages | Decisions | v1 | [Read/Edit/Markdown] | More | Expand | Close the panel',
          cut: '',
        ));
      });

      testWidgets('when the pen is clicked, '
          'then the page is in Edit.', (tester) async {
        await openIt(tester);

        await tester.tap(inLiveHead(findTip('Edit')));
        await letPageSettle(tester);
        await caretInRead(tester, 'Item 1 waits.');

        expect(find.byKey(PageField.caret), findsOneWidget);
      });

      testWidgets(
        'when one item is changed, '
        'then the count is its dot, so that the title has room, and Save as v2 stands whole, the switch in ⋯.',
        (tester) async {
          await openIt(tester);

          await changeItems(tester, 1);

          expect(headOf(tester), (
            stands:
                'Back to Design pages | Decisions | v1 | ● | Save as v2 | More | Expand | Close the panel',
            cut: '',
          ));
        },
      );

      testWidgets('when twelve items are changed, '
          'then the bar stands as with one.', (tester) async {
        await openIt(tester);

        await changeItems(tester, 12);

        expect(headOf(tester), (
          stands:
              'Back to Design pages | Decisions | v1 | ● | Save as v2 | More | Expand | Close the panel',
          cut: '',
        ));
      });
    },
  );

  group(
    "Given Design pages' Markdown page of twelve items, its panel 503 points wide, on Windows,",
    () {
      Future<void> openIt(WidgetTester tester) =>
          openInPanel(tester, twelveItems(), panel: 503);

      testWidgets('when it opens, '
          'then its switch stands as its three icons.', (tester) async {
        await openIt(tester);

        expect(headOf(tester), (
          stands:
              'Back to Design pages | Decisions | v1 | [Read/Edit/Markdown] | More | Expand | Close the panel',
          cut: '',
        ));
      });

      testWidgets('when one item is changed, '
          'then the count and Save as v2 stand whole, the switch in ⋯.', (
        tester,
      ) async {
        await openIt(tester);

        await changeItems(tester, 1);

        expect(headOf(tester), (
          stands:
              'Back to Design pages | Decisions… | v1 | ● | 1 change | Save as v2 | More | Expand | Close the panel',
          cut: '',
        ));
      });

      testWidgets('when twelve items are changed, '
          'then the count of twelve and Save as v2 stand whole.', (
        tester,
      ) async {
        await openIt(tester);

        await changeItems(tester, 12);

        expect(headOf(tester), (
          stands:
              'Back to Design pages | Decisions… | v1 | ● | 12 changes | Save as v2 | More | Expand | Close the panel',
          cut: '',
        ));
      });

      testWidgets('when one item is changed and Discard is picked from ⋯, '
          "then the switch's icons stand in the bar again.", (tester) async {
        await openIt(tester);
        await changeItems(tester, 1);

        await pickFromMore(tester, 'Discard');

        expect(headOf(tester), (
          stands:
              'Back to Design pages | Decisions | v1 | [Read/Edit/Markdown] | More | Expand | Close the panel',
          cut: '',
        ));
      });
    },
  );

  testWidgets(
    "Given Design pages' Markdown page of twelve items, its panel 560 points wide, on Windows, "
    'when it opens, '
    "then its switch's three words stand, the tools in ⋯.",
    (tester) async {
      await openInPanel(tester, twelveItems(), panel: 560);

      expect(headOf(tester), (
        stands:
            'Back to Design pages | Decisions | v1 | Read/Edit/Markdown | More | Expand | Close the panel',
        cut: '',
      ));
    },
  );

  testWidgets(
    "Given Design pages' Markdown page of twelve items, its panel 503 points wide, on a Mac, whose window's buttons stand at its start, "
    'when it opens, '
    "then its switch's three words stand, and Threads beside ⋯.",
    (tester) async {
      await openInPanel(tester, twelveItems(), panel: 503, lights: true);

      expect(headOf(tester), (
        stands:
            'Back to Design pages | Decisions | v1 | Read/Edit/Markdown | Threads | More | Expand | Close the panel',
        cut: '',
      ));
    },
  );

  group(
    "Given Design pages' Markdown page of twelve items given a window of 760 points, on Windows,",
    () {
      Future<void> openIt(WidgetTester tester) async {
        await startWithPage(
          tester,
          twelveItems(),
          FakePageWeb(),
          size: windowOf760,
          frame: FakeFrame(),
        );
        await openPageExpanded(tester);
      }

      testWidgets('when it opens, '
          'then its switch and its tools stand, + in ⋯.', (tester) async {
        await openIt(tester);

        expect(headOf(tester), (
          stands:
              'Back to Design pages | Decisions | v1 | Read/Edit/Markdown | Notes go at once | Threads | Note | More | Collapse | Close the panel',
          cut: '',
        ));
      });

      testWidgets(
        'when one item is changed, '
        "then the count and Save as v2 stand beside the switch's three words, the tools and Discard in ⋯.",
        (tester) async {
          await openIt(tester);

          await changeItems(tester, 1);

          expect(headOf(tester), (
            stands:
                'Back to Design pages | Decisions | v1 | Read/Edit/Markdown | ● | 1 change | Save as v2 | More | Collapse | Close the panel',
            cut: '',
          ));
        },
      );

      testWidgets(
        'when one item is changed and ⋯ is clicked, '
        "then it holds the change and Discard first, then + and the tools, and none of the switch's.",
        (tester) async {
          await openIt(tester);
          await changeItems(tester, 1);

          await openMore(tester);

          expect(
            menuItems(tester).join(' / '),
            '1 change / Discard / New page / Notes go together / Threads / Note',
          );
        },
      );
    },
  );

  testWidgets(
    "Given Design pages' Markdown page of twelve items with pub.dev open beside it, its panel 625 points wide, on Windows, "
    'when the panel is left 610 points wide, which folds the tab into ⋯, '
    "then the switch's three words stand whole at every frame as the tab goes (A767).",
    (tester) async {
      await openInPanel(tester, twelveItems(), panel: 625);
      await openLink(tester, drift);
      await tester.tap(pageTitle);
      await letPageSettle(tester);
      final stood = siteTab('pub.dev').evaluate().length;

      leaveWide(tester, 610);
      final modes = await eachFrame(
        tester,
        motionLimit,
        () => modesWhole(tester),
      );

      expect(
        (
          tabs: (before: stood, after: siteTab('pub.dev').evaluate().length),
          modes: modes.toSet().join(', then '),
        ),
        (tabs: (before: 1, after: 0), modes: 'Read/Edit/Markdown'),
      );
    },
  );

  testWidgets(
    'Given the decisions page, an HTML page, its panel 400 points wide, on Windows, '
    'when it opens, '
    'then its title is cut before Threads goes into ⋯, and nothing else is cut.',
    (tester) async {
      await openInPanel(tester, PagesPage.backend(), panel: 400);

      expect(headOf(tester), (
        stands:
            'Back to Design pages | Decisions page… | v1 | Threads | More | Expand | Close the panel',
        cut: '',
      ));
    },
  );

  testWidgets(
    "Given Design pages' Markdown page, its first item changed, its panel 503 points wide, on Windows, "
    'when its agent publishes v2, '
    'then Save as v3 stands whole beside the count.',
    (tester) async {
      final backend = MarkdownPage.backend();
      await openInPanel(tester, backend, panel: 503);
      await chooseMode(tester, PageMode.edit);
      await changeFirstItem(tester);

      publishV2(backend);
      await letPageSettle(tester);

      expect(headOf(tester), (
        stands:
            'Back to Design pages | Decisions… | v1 | ● | 1 change | Save as v3 | More | Expand | Close the panel',
        cut: '',
      ));
    },
  );

  group(
    "Given Design pages' Markdown page, its first item changed, which its agent changed since v1, its panel 503 points wide, on Windows,",
    () {
      Future<void> save(WidgetTester tester) async {
        await openInPanel(
          tester,
          MarkdownPage.backend()..refusesSaves = {itemLine},
          panel: 503,
        );
        await chooseMode(tester, PageMode.edit);
        await changeFirstItem(tester);
        await tester.tap(inLiveHead(find.text('Save as v2')));
        await letPageSettle(tester);
      }

      testWidgets(
        'when Save as v2 is pressed, '
        'then what became of it is cut at its end, the title at its least, and nothing else.',
        (tester) async {
          await save(tester);

          expect(headOf(tester), (
            stands:
                'Back to Design pages | Decisions… | v1 | ● | Design pages changed it since v1… | Save as v2 | More | Expand | Close the panel',
            cut: '',
          ));
        },
      );

      testWidgets('when Save as v2 is pressed and ⋯ is clicked, '
          'then ⋯ says it whole, over Discard.', (tester) async {
        await save(tester);

        await openMore(tester);

        expect(menuItems(tester).take(2), [
          'Design pages changed it since v1',
          'Discard',
        ]);
      });
    },
  );

  testWidgets(
    "Given Design pages' Markdown page of twelve items, its panel 503 points wide, on Windows, its text at 130 %, "
    'when one item is changed, '
    'then the count is its dot, so that the title keeps its first letters, and Save as v2 stands whole.',
    (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(tester.platformDispatcher.clearAllTestValues);
      await openInPanel(tester, twelveItems(), panel: 503);

      await changeItems(tester, 1);

      expect(headOf(tester), (
        stands:
            'Back to Design pages | Decisions… | v1 | ● | Save as v2 | More | Expand | Close the panel',
        cut: '',
      ));
    },
  );

  testWidgets(
    "Given Design pages' Markdown page of twelve items, at v1234567 at its latest, so that its Save says as much as a longer language's, its panel 503 points wide, on Windows, "
    'when one item is changed, '
    'then the count is its dot, so that the title keeps its first letters, and Save as v1234568 stands whole.',
    (tester) async {
      await openInPanel(tester, twelveItems(latest: 1234567), panel: 503);

      await changeItems(tester, 1);

      expect(headOf(tester), (
        stands:
            'Back to Design pages | Decisions… | v1 | ● | Save as v1234568 | More | Expand | Close the panel',
        cut: '',
      ));
    },
  );
}
