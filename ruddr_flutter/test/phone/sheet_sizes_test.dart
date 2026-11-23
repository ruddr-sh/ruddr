import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/phone/app_bar.dart';
import 'package:ruddr_flutter/src/phone/phone_shell.dart';
import 'package:ruddr_flutter/src/shell/agent_card.dart';
import 'package:ruddr_flutter/src/theme/palette.dart';
import 'package:ruddr_flutter/src/theme/tokens.dart';
import 'package:ruddr_flutter/src/widgets/avatar.dart';
import 'package:ruddr_flutter/src/widgets/chips.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';
import 'package:ruddr_flutter/src/widgets/popover.dart';

import '../shell/agent_card_test.dart' show agentAvatar;
import '../shell/page_margin_test.dart' show twoNotesBackend, webWith;
import '../support/agents_page_fixtures.dart';
import '../support/app.dart';
import '../support/captures.dart';
import '../support/chat_menu.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/phone.dart';
import '../support/picker_fixtures.dart';
import '../support/system.dart';
import 'agent_sheet_test.dart' show openSheet;
import 'compaction_test.dart' show openOnPhone;
import 'page_screen_test.dart' show n1OnPhone, n4OnPhone, openFromCard;

// L128: the phone's sheets at its own sizes, as its lists are (design page
// 21: A menu, The picker, A page's threads, A decision B and New chat;
// phone.md, *Sheets at the phone's own sizes*): rows 48 px high, words at
// 15 px, icons at 20 px, 20 px at a sheet's sides, 12 px under its grab and
// 24 px over the phone's bar, its ground under that bar.

/// Stands the screen over Android's navigation bar, [bottom] tall, as its
/// system's padding, until the test ends.
void standOverBar(WidgetTester tester, {required double bottom}) {
  final bar = FakeViewPadding(bottom: bottom);
  tester.view.padding = bar;
  tester.view.viewPadding = bar;
  addTearDown(tester.view.reset);
}

/// The bar of the grab of the sheet [sheet].
Finder grabOf(Finder sheet) => find.descendant(
  of: find.descendant(of: sheet, matching: find.byType(SheetGrab)),
  matching: find.byType(DecoratedBox),
);

/// The size of [text]'s words, as laid out.
double? wordsOf(WidgetTester tester, Finder text) =>
    tester.renderObject<RenderParagraph>(text).text.style?.fontSize;

/// What the phone's screen draws [measured] across, in the app's own sizes,
/// which it draws zoomed ([PhoneShell.zoom]), to a thousandth.
double inApp(double measured) =>
    (measured / PhoneShell.zoom * 1000).round() / 1000;

/// The open chat menu's item that says [label]'s glyph.
Finder glyphOf(String label) =>
    find.descendant(of: menuItem(label), matching: find.byType(Glyph));

void main() {
  group(
    "Given design page 17's chats on the phone over a navigation bar 48 px tall, Triage open,",
    () {
      Future<void> openMenu(WidgetTester tester) async {
        standOverBar(tester, bottom: 48);
        await showAgentsPageOnPhone(
          tester,
          AgentsPage.backend(),
          chat: AgentsPage.triage.id,
        );
        await tester.tap(headerMenu);
        await settle(tester);
      }

      testWidgets("when you tap ⋮ in its app bar, "
          "then its sheet's title is Triage's name over its project.", (
        tester,
      ) async {
        await openMenu(tester);

        final title = find.byType(SheetTitle);
        final name = tester.getRect(
          find.descendant(
            of: title,
            matching: find.text(AgentsPage.triage.name),
          ),
        );
        final project = tester.getRect(
          find.descendant(
            of: title,
            matching: find.text(AgentsPage.triage.project),
          ),
        );
        expect(project.top, greaterThanOrEqualTo(name.bottom));
      });

      testWidgets("when you tap ⋮ in its app bar, "
          "then its title's words are a sheet's title's size.", (tester) async {
        await openMenu(tester);

        expect(
          wordsOf(
            tester,
            find.descendant(
              of: find.byType(SheetTitle),
              matching: find.text(AgentsPage.triage.name),
            ),
          ),
          SheetSizes.title,
        );
      });

      testWidgets(
        "when you tap ⋮ in its app bar, "
        "then each of its items is a sheet's row tall, its words and its icon at a sheet's sizes.",
        (tester) async {
          await openMenu(tester);

          const labels = [
            'Rename',
            'Start fresh',
            'Pause',
            'Archive',
            'Delete…',
          ];
          expect(
            [
              for (final label in labels)
                (
                  tester.getSize(menuItem(label)).height,
                  wordsOf(tester, find.text(label)),
                  tester.getSize(glyphOf(label)).width,
                ),
            ],
            [
              for (final _ in labels)
                (SheetSizes.row, SheetSizes.words, SheetSizes.glyph),
            ],
          );
        },
      );

      testWidgets(
        "when you tap ⋮ in its app bar, "
        "then its title and its items' icons stand a sheet's side in from its edge.",
        (tester) async {
          await openMenu(tester);

          final sheet = tester.getRect(find.byType(MenuPanel));
          final name = find.descendant(
            of: find.byType(SheetTitle),
            matching: find.text(AgentsPage.triage.name),
          );
          expect(
            [
              for (final part in [name, glyphOf('Rename'), glyphOf('Delete…')])
                inApp(tester.getRect(part).left - sheet.left),
            ],
            [for (var i = 0; i < 3; i++) SheetSizes.side],
          );
        },
      );

      testWidgets("when you tap ⋮ in its app bar, "
          "then its title stands a sheet's room under its grab.", (
        tester,
      ) async {
        await openMenu(tester);

        expect(
          inApp(
            tester.getRect(find.byType(SheetTitle)).top -
                tester.getRect(grabOf(find.byType(MenuPanel))).bottom,
          ),
          SheetSizes.underGrab,
        );
      });

      testWidgets(
        "when you tap ⋮ in its app bar, "
        "then its last item stands a sheet's room over the navigation bar, and its ground runs under the bar to the screen's foot.",
        (tester) async {
          await openMenu(tester);

          expect(
            (
              over: inApp(
                phoneDrawing.height -
                    48 -
                    tester.getRect(menuItem('Delete…')).bottom,
              ),
              ground: tester.getRect(find.byType(MenuPanel)).bottom,
            ),
            (over: SheetSizes.overBar, ground: phoneDrawing.height),
          );
        },
      );
    },
  );

  group(
    "Given Design pages on the phone at rest, herdr's coordinator on Claude running Opus · max,",
    () {
      Future<void> openPicker(WidgetTester tester) async {
        await openOnPhone(
          tester,
          PickerPage.backend(PickerPage.designPages),
          now: PickerPage.now,
          row: 'Design pages · herdr',
        );
        await openSheet(tester);
      }

      testWidgets(
        "when the app bar's avatar is tapped, "
        "then its sheet's title is the coordinator's avatar, coordinator at a sheet's title's size, then Claude.",
        (tester) async {
          await openPicker(tester);

          final title = find.byType(SheetTitle);
          final avatar = tester.getRect(
            find.descendant(of: title, matching: find.byType(Avatar)),
          );
          final role = find.descendant(
            of: title,
            matching: find.text('coordinator'),
          );
          final agent = tester.getRect(
            find.descendant(of: title, matching: find.text('Claude')),
          );
          expect(
            (
              order:
                  avatar.right <= tester.getRect(role).left &&
                  tester.getRect(role).right <= agent.left,
              words: wordsOf(tester, role),
            ),
            (order: true, words: SheetSizes.title),
          );
        },
      );

      testWidgets(
        "when the app bar's avatar is tapped, "
        "then its models' and efforts' rows of tabs are a sheet's tabs tall, a sheet's side in from its edges.",
        (tester) async {
          await openPicker(tester);

          final sheet = tester.getRect(find.byType(AgentCard));
          final rows = tester
              .widgetList(
                find.descendant(
                  of: find.byType(RunsOnRows),
                  matching: find.byType(Tabs<String?>),
                ),
              )
              .toList();
          expect(
            [
              for (final row in rows)
                switch (tester.getRect(find.byWidget(row))) {
                  final rect => (
                    // The chosen tab's mark, as tall as its row's tabs.
                    tester
                        .getSize(
                          find.descendant(
                            of: find.byWidget(row),
                            matching: find.byType(TabMark),
                          ),
                        )
                        .height,
                    inApp(rect.left - sheet.left),
                    inApp(sheet.right - rect.right),
                  ),
                },
            ],
            [
              for (var i = 0; i < 2; i++)
                (SheetSizes.tabs, SheetSizes.side, SheetSizes.side),
            ],
          );
        },
      );

      testWidgets("when the app bar's avatar is tapped, "
          "then each of its tabs' words shows whole, medium's too.", (
        tester,
      ) async {
        await openPicker(tester);

        expect([
          for (final word in [
            'Haiku',
            'Sonnet',
            'Opus',
            'Fable',
            'low',
            'medium',
            'high',
            'xhigh',
            'max',
          ])
            tester
                .renderObject<RenderParagraph>(
                  find.descendant(
                    of: find.byType(AgentCard),
                    matching: find.text(word),
                  ),
                )
                .didExceedMaxLines,
        ], everyElement(isFalse));
      });
    },
  );

  group(
    'Given the decisions page full screen on the phone from its card over a navigation bar 48 px tall, its threads up in the sheet,',
    () {
      Future<void> openThreads(WidgetTester tester) async {
        standOverBar(tester, bottom: 48);
        await openFromCard(tester, webWith(n4: n4OnPhone, n1: n1OnPhone));
      }

      /// The notes' switch, by its tip.
      Finder notesSwitch() => find.descendant(
        of: theSheet,
        matching: find.bySemanticsLabel(RegExp('^Notes go')),
      );

      testWidgets(
        'when it rests, '
        "then its title row reads Threads at a sheet's title's size, the notes' switch at its end, a sheet's side in.",
        (tester) async {
          await openThreads(tester);

          final sheet = tester.getRect(theSheet);
          final title = find.descendant(
            of: theSheet,
            matching: find.textContaining('Threads', findRichText: true),
          );
          final switchAt = tester.getRect(notesSwitch());
          final row = tester.getRect(
            find.descendant(of: theSheet, matching: find.byType(SheetTitle)),
          );
          expect(
            (
              words: wordsOf(tester, title.first),
              inRow: switchAt.top >= row.top && switchAt.bottom <= row.bottom,
              end: inApp(sheet.right - switchAt.right),
            ),
            (words: SheetSizes.title, inRow: true, end: SheetSizes.side),
          );
        },
      );

      testWidgets(
        'when it rests, '
        "then its title and its section's label stand a sheet's side in from its edge.",
        (tester) async {
          await openThreads(tester);

          final sheet = tester.getRect(theSheet);
          final title = find
              .descendant(
                of: theSheet,
                matching: find.textContaining('Threads', findRichText: true),
              )
              .first;
          final label = find.descendant(
            of: theSheet,
            matching: find.text('THREADS'),
          );
          expect(
            [
              for (final part in [title, label])
                inApp(tester.getRect(part).left - sheet.left),
            ],
            [for (var i = 0; i < 2; i++) SheetSizes.side],
          );
        },
      );

      testWidgets('when it rests, '
          "then its ground runs under the bar to the screen's foot.", (
        tester,
      ) async {
        await openThreads(tester);

        expect(tester.getRect(theSheet).bottom, phoneDrawing.height);
      });

      testWidgets("when it rests, "
          "then its title row stands a sheet's room under its grab.", (
        tester,
      ) async {
        await openThreads(tester);

        final row = tester.getRect(
          find.descendant(of: theSheet, matching: find.byType(SheetTitle)),
        );
        expect(
          inApp(row.top - tester.getRect(grabOf(theSheet)).bottom),
          SheetSizes.underGrab,
        );
      });
    },
  );

  group(
    'Given the decisions page full screen on the phone from its card, P9 whole in its sheet, in the light theme,',
    () {
      Future<void> openP9(WidgetTester tester) async {
        setSystemBrightness(tester, Brightness.light);
        await startPhoneWithPage(
          tester,
          twoNotesBackend(),
          webWith(n4: n4OnPhone, n1: n1OnPhone),
        );
        await showChat(tester, PagesPage.chat.id);
        await tester.tap(find.text('Open page'));
        await letPageSettle(tester);
      }

      testWidgets(
        'when it rests, '
        "then P9's question stands on the page's ground, the sheet's grey round it at the sheet's edge.",
        (tester) async {
          await openP9(tester);

          final palette = Palette.of(tester.element(theSheet));
          final sheet = tester.getRect(theSheet);
          final question = tester.getRect(
            find.descendant(
              of: theSheet,
              matching: find.text(PagesPage.p9Question, findRichText: true),
            ),
          );
          final painted = await paintWindow(tester);
          expect(
            (
              edge: painted.at(Offset(sheet.left + 2, question.center.dy)),
              question: painted.at(
                Offset(question.left - 4, question.center.dy),
              ),
            ),
            (edge: palette.surface, question: palette.page),
          );
        },
      );

      testWidgets('when it rests, '
          "then its head, 1 of 1, stands on the sheet's grey.", (tester) async {
        await openP9(tester);

        final palette = Palette.of(tester.element(theSheet));
        final head = tester.getRect(
          find.descendant(of: theSheet, matching: find.text('1 of 1')),
        );
        final painted = await paintWindow(tester);
        expect(
          painted.at(Offset(head.left - 4, head.center.dy)),
          palette.surface,
        );
      });
    },
  );

  group(
    "Given a new chat on the phone, its server's coordinator on Claude running Opus · max,",
    () {
      Future<void> startNewChat(WidgetTester tester) async {
        setPhoneDrawingSize(tester);
        await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));
        await chooseNewChat(tester);
        await settle(tester);
      }

      testWidgets('when it shows, '
          'then its three chips stand side by side in a row of their own '
          'under its app bar.', (tester) async {
        await startNewChat(tester);

        final bar = tester.getRect(find.byType(PhoneAppBar));
        final chips = [
          for (final chip in tester.widgetList(find.byType(HeaderChip)))
            tester.getRect(find.byWidget(chip)),
        ];
        expect(
          (
            count: chips.length,
            under: chips.every((chip) => chip.top > bar.bottom),
            row: chips.every((chip) => chip.top == chips.first.top),
            inOrder:
                chips[0].right < chips[1].left &&
                chips[1].right < chips[2].left,
            apart:
                inApp(chips[1].left - chips[0].right) ==
                inApp(chips[2].left - chips[1].right),
          ),
          (count: 3, under: true, row: true, inOrder: true, apart: true),
        );
      });

      testWidgets('when it shows, '
          "then its chips' words are the theme's middle size.", (tester) async {
        await startNewChat(tester);

        expect(
          wordsOf(
            tester,
            find.descendant(
              of: find.byType(HeaderChip).at(1),
              matching: find.byType(Text),
            ),
          ),
          FontSizes.m,
        );
      });
    },
  );

  group('Given the phone sheets drawn on design page 21,', () {
    // Captures beside the page's states, light and dark, over a bar.
    Future<void> overBars(WidgetTester tester, Brightness theme) async {
      setSystemBrightness(tester, theme);
      const bars = FakeViewPadding(top: 30, bottom: 24);
      tester.view.padding = bars;
      tester.view.viewPadding = bars;
      addTearDown(tester.view.reset);
    }

    Future<void> menu(WidgetTester tester) async {
      await showAgentsPageOnPhone(
        tester,
        AgentsPage.backend(),
        chat: AgentsPage.triage.id,
      );
      await tester.tap(headerMenu);
      await settle(tester);
    }

    Future<void> picker(WidgetTester tester) async {
      await openOnPhone(
        tester,
        PickerPage.backend(PickerPage.designPages),
        now: PickerPage.now,
        row: 'Design pages · herdr',
      );
      await tester.tap(agentAvatar);
      await settle(tester);
    }

    Future<void> threads(WidgetTester tester) =>
        openFromCard(tester, webWith(n4: n4OnPhone, n1: n1OnPhone));

    Future<void> decision(WidgetTester tester) async {
      await startPhoneWithPage(
        tester,
        twoNotesBackend(),
        webWith(n4: n4OnPhone, n1: n1OnPhone),
      );
      await showChat(tester, PagesPage.chat.id);
      await tester.tap(find.text('Open page'));
      await letPageSettle(tester);
    }

    Future<void> newChat(WidgetTester tester) async {
      setPhoneDrawingSize(tester);
      await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));
      await chooseNewChat(tester);
      await settle(tester);
    }

    testWidgets("when ⋮'s sheet is captured in the light theme, "
        "then the capture is the phone's drawing's size.", (tester) async {
      await overBars(tester, Brightness.light);
      await menu(tester);

      expect(await captureWindow(tester, 'l128/menu.light'), phoneDrawing);
    });

    testWidgets("when ⋮'s sheet is captured in the dark theme, "
        "then the capture is the phone's drawing's size.", (tester) async {
      await overBars(tester, Brightness.dark);
      await menu(tester);

      expect(await captureWindow(tester, 'l128/menu.dark'), phoneDrawing);
    });

    testWidgets("when the picker's sheet is captured in the light theme, "
        "then the capture is the phone's drawing's size.", (tester) async {
      await overBars(tester, Brightness.light);
      await picker(tester);

      expect(await captureWindow(tester, 'l128/picker.light'), phoneDrawing);
    });

    testWidgets("when the picker's sheet is captured in the dark theme, "
        "then the capture is the phone's drawing's size.", (tester) async {
      await overBars(tester, Brightness.dark);
      await picker(tester);

      expect(await captureWindow(tester, 'l128/picker.dark'), phoneDrawing);
    });

    testWidgets("when a page's threads sheet is captured in the light theme, "
        "then the capture is the phone's drawing's size.", (tester) async {
      await overBars(tester, Brightness.light);
      await threads(tester);

      expect(await captureWindow(tester, 'l128/threads.light'), phoneDrawing);
    });

    testWidgets("when a page's threads sheet is captured in the dark theme, "
        "then the capture is the phone's drawing's size.", (tester) async {
      await overBars(tester, Brightness.dark);
      await threads(tester);

      expect(await captureWindow(tester, 'l128/threads.dark'), phoneDrawing);
    });

    testWidgets(
      "when a page's question in its sheet is captured in the light theme, "
      "then the capture is the phone's drawing's size.",
      (tester) async {
        await overBars(tester, Brightness.light);
        await decision(tester);

        expect(
          await captureWindow(tester, 'l128/decisionb.light'),
          phoneDrawing,
        );
      },
    );

    testWidgets(
      "when a page's question in its sheet is captured in the dark theme, "
      "then the capture is the phone's drawing's size.",
      (tester) async {
        await overBars(tester, Brightness.dark);
        await decision(tester);

        expect(
          await captureWindow(tester, 'l128/decisionb.dark'),
          phoneDrawing,
        );
      },
    );

    testWidgets('when New chat is captured in the light theme, '
        "then the capture is the phone's drawing's size.", (tester) async {
      await overBars(tester, Brightness.light);
      await newChat(tester);

      expect(await captureWindow(tester, 'l128/newchat.light'), phoneDrawing);
    });

    testWidgets('when New chat is captured in the dark theme, '
        "then the capture is the phone's drawing's size.", (tester) async {
      await overBars(tester, Brightness.dark);
      await newChat(tester);

      expect(await captureWindow(tester, 'l128/newchat.dark'), phoneDrawing);
    });
  });
}
