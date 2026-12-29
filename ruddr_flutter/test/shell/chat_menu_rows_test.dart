import 'package:flutter/widgets.dart' show ColoredBox, DecoratedBox;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';
import 'package:ruddr_flutter/src/widgets/popover.dart';

import '../support/app.dart';
import '../support/chat_menu.dart';
import '../support/keys.dart' show tipSays;
import '../support/motion.dart';
import '../support/semantics.dart';
import '../support/short_menu_fixtures.dart';
import '../support/threads.dart' show restOn;

// A chat's menu is six rows (small-r4/p2 A; agents.md, *A chat's menu*;
// design page 118's `#menu` and `#phone`): New, a row of a thread's, a
// page's and a terminal's buttons, each named with its key in its tip, a
// thumb's size on the phone; a line; Rename, but for a member, Find in this
// chat (small-r7/p2 A), Start fresh, Agent's terminal while its agent has one, and Pause…, or Resume,
// where nothing beside it pauses, the right-click and the phone's ⋮; a
// line; Archive and Delete…. The lines stand in from its sides on the
// phone too.

/// Starts the app on page 118's [backend] on the desktop, at its 10:16,
/// and opens [chat].
Future<void> showOnDesktop(
  WidgetTester tester,
  FakeBackend backend,
  ChatId chat,
) => showAgentsPage(tester, backend, chat: chat, at: ShortMenuPage.drawnAt);

/// Starts the app on page 118's [backend] on the phone, at its 10:16, and
/// opens [chat].
Future<void> showOnPhone(
  WidgetTester tester,
  FakeBackend backend,
  ChatId chat,
) => showAgentsPageOnPhone(
  tester,
  backend,
  chat: chat,
  at: ShortMenuPage.drawnAt,
);

/// Opens the open chat's ⋯, or the phone's ⋮, and lets it come.
Future<void> openHeadsMenu(WidgetTester tester) async {
  await tester.tap(headerMenu);
  await settle(tester);
}

/// Right-clicks the rail's row of the chat named [name], and lets its menu
/// come.
Future<void> openRowMenu(WidgetTester tester, String name) async {
  await rightClick(tester, railRowOf(name));
  await settle(tester);
}

/// The lines between the menu's groups, as drawn, their margins left out.
Finder get drawnLines => find.descendant(
  of: find.descendant(of: chatMenu, matching: find.byType(MenuDivider)),
  matching: find.byWidgetPredicate(
    (widget) => widget is ColoredBox || widget is DecoratedBox,
  ),
);

/// The glyph of the menu's item or button [label].
Finder glyphOf(String label) =>
    find.descendant(of: menuItem(label), matching: find.byType(Glyph));

void main() {
  readsSemantics();

  group('Given design page 118\'s chats on the desktop, Ruddr Coordinator open,', () {
    late FakeBackend backend;

    setUp(() => backend = ShortMenuPage.backend());

    testWidgets(
      "when its head's ⋯ is clicked, "
      "then its menu holds New's thread, page and terminal, a line, Rename, Find in this chat, Start fresh, Agent's terminal, a line, Archive and Delete…, with no Pause, which stands by its name (small-r4/p2 A).",
      (tester) async {
        await showOnDesktop(tester, backend, ShortMenuPage.coordinator.id);

        await openHeadsMenu(tester);

        expect(
          menuOf(tester),
          "New: New thread · New page · New terminal, —, Rename, Find in this chat, Start fresh, Agent's terminal, —, Archive, Delete…",
        );
      },
    );

    testWidgets(
      "when its row is right-clicked, "
      "then its menu holds New's thread, page and terminal, a line, Rename, Find in this chat, Start fresh, Agent's terminal, Pause…, a line, Archive and Delete… (small-r4/p2 A).",
      (tester) async {
        await showOnDesktop(tester, backend, ShortMenuPage.coordinator.id);

        await openRowMenu(tester, 'Ruddr Coordinator');

        expect(
          menuOf(tester),
          "New: New thread · New page · New terminal, —, Rename, Find in this chat, Start fresh, Agent's terminal, Pause…, —, Archive, Delete…",
        );
      },
    );

    testWidgets(
      "when Marketing's row, a chat alone, is right-clicked, "
      "then its menu holds New's thread, page and terminal, a line, Rename, Find in this chat, Start fresh, Agent's terminal, Pause…, a line, Archive and Delete… (small-r4/p2 A).",
      (tester) async {
        await showOnDesktop(tester, backend, ShortMenuPage.coordinator.id);

        await openRowMenu(tester, 'Marketing');

        expect(
          menuOf(tester),
          "New: New thread · New page · New terminal, —, Rename, Find in this chat, Start fresh, Agent's terminal, Pause…, —, Archive, Delete…",
        );
      },
    );

    testWidgets(
      "when Ruddr Councilor's row, paused, is right-clicked, "
      'then its menu holds Resume where Pause… stands, and no terminal of its agent, which has none while paused (small-r4/p2 A).',
      (tester) async {
        await showOnDesktop(tester, backend, ShortMenuPage.coordinator.id);

        await openRowMenu(tester, 'Ruddr Councilor');

        expect(
          menuOf(tester),
          'New: New thread · New page · New terminal, —, Rename, Find in this chat, Start fresh, Resume, —, Archive, Delete…',
        );
      },
    );

    testWidgets(
      "when app-implementer, its member, is open and its head's ⋯ clicked, "
      "then its menu holds no Rename, its name being its team's, nor Pause, which stands by its name (L232; small-r4/p2 A).",
      (tester) async {
        await showOnDesktop(tester, backend, ShortMenuPage.coordinator.id);
        await showChat(tester, ShortMenuPage.appImplementer.id);

        await openHeadsMenu(tester);

        expect(
          menuOf(tester),
          "New: New thread · New page · New terminal, —, Find in this chat, Start fresh, Agent's terminal, —, Archive, Delete…",
        );
      },
    );

    testWidgets(
      "when its head's ⋯ is clicked, "
      "then New's thread, page and terminal stand in one row after the word New, in that order (small-r4/p2 A).",
      (tester) async {
        await showOnDesktop(tester, backend, ShortMenuPage.coordinator.id);

        await openHeadsMenu(tester);

        final word = tester.getRect(
          find.descendant(of: chatMenu, matching: find.text('New')),
        );
        final thread = tester.getRect(menuItem('New thread'));
        final page = tester.getRect(menuItem('New page'));
        final terminal = tester.getRect(menuItem('New terminal'));
        expect(
          (
            row: [
              thread,
              page,
              terminal,
            ].every((button) => (button.center.dy - word.center.dy).abs() < 1),
            order:
                word.right <= thread.left &&
                thread.right <= page.left &&
                page.right <= terminal.left,
          ),
          (row: true, order: true),
        );
      },
    );

    testWidgets(
      "when its head's ⋯ is clicked and the pointer rests on New's thread, "
      'then its tip says New thread (small-r4/p2 A).',
      (tester) async {
        await showOnDesktop(tester, backend, ShortMenuPage.coordinator.id);
        await openHeadsMenu(tester);

        await restOn(tester, menuItem('New thread'));

        expect(tipSays(menuItem('New thread'), 'New thread'), findsOneWidget);
      },
    );

    testWidgets(
      "when its head's ⋯ is clicked and the pointer rests on New's terminal, "
      'then its tip says New terminal, naming Ctrl+Shift+` (small-r4/p2 A).',
      (tester) async {
        await showOnDesktop(tester, backend, ShortMenuPage.coordinator.id);
        await openHeadsMenu(tester);

        await restOn(tester, menuItem('New terminal'));

        expect(
          tipSays(
            menuItem('New terminal'),
            'New terminal',
            keys: 'Ctrl+Shift+`',
          ),
          findsOneWidget,
        );
      },
    );
  });

  group("Given design page 118's chats on the phone, Ruddr Coordinator open,", () {
    late FakeBackend backend;

    setUp(() => backend = ShortMenuPage.backend());

    testWidgets(
      'when ⋮ is tapped, '
      "then its sheet holds New's thread, page and terminal, a line, Rename, Find in this chat, Start fresh, Agent's terminal, Pause…, a line, Archive and Delete…, as its row's menu does on the desktop (small-r4/p2 A).",
      (tester) async {
        await showOnPhone(tester, backend, ShortMenuPage.coordinator.id);

        await openHeadsMenu(tester);

        expect(
          (sheet: menuInSheet(tester), items: menuOf(tester)),
          (
            sheet: true,
            items:
                "New: New thread · New page · New terminal, —, Rename, Find in this chat, Start fresh, Agent's terminal, Pause…, —, Archive, Delete…",
          ),
        );
      },
    );

    testWidgets(
      'when ⋮ is tapped, '
      "then New's three buttons are as tall as one another and as wide, each a thumb's room around a glyph at a sheet's size (small-r4/p2 A).",
      (tester) async {
        await showOnPhone(tester, backend, ShortMenuPage.coordinator.id);

        await openHeadsMenu(tester);

        final sizes = [
          for (final label in ['New thread', 'New page', 'New terminal'])
            tester.getSize(menuItem(label)),
        ];
        expect(
          (
            alike: sizes.every((size) => size == sizes.first),
            room:
                sizes.first.width >= 2 * SheetSizes.glyph &&
                sizes.first.height >= 2 * SheetSizes.glyph,
          ),
          (alike: true, room: true),
        );
        expect([
          for (final label in ['New thread', 'New page', 'New terminal'])
            tester.getSize(glyphOf(label)).width,
        ], everyElement(SheetSizes.glyph));
      },
    );

    testWidgets(
      'when ⋮ is tapped, '
      "then each of its lines stands in from the sheet's sides, in line with its items' glyphs, as the desktop's does (small-r4/p2 A).",
      (tester) async {
        await showOnPhone(tester, backend, ShortMenuPage.coordinator.id);

        await openHeadsMenu(tester);

        final sheet = tester.getRect(chatMenu);
        final glyph = tester.getRect(glyphOf('Rename'));
        final lines = [
          for (final line in drawnLines.evaluate())
            tester.getRect(find.byElementPredicate((each) => each == line)),
        ];
        expect(
          [
            for (final line in lines)
              (
                start: (line.left - glyph.left).abs() < 1,
                end:
                    (sheet.right - line.right - (glyph.left - sheet.left))
                        .abs() <
                    1,
              ),
          ],
          [(start: true, end: true), (start: true, end: true)],
        );
      },
    );

    testWidgets(
      'when app-implementer, its member, is open and ⋮ tapped, '
      "then its sheet holds no Rename, its name being its team's, and Pause…, its one place on the phone (L232; small-r4/p2 A).",
      (tester) async {
        await showOnPhone(tester, backend, ShortMenuPage.coordinator.id);
        await showChat(tester, ShortMenuPage.appImplementer.id);

        await openHeadsMenu(tester);

        expect(
          menuOf(tester),
          "New: New thread · New page · New terminal, —, Find in this chat, Start fresh, Agent's terminal, Pause…, —, Archive, Delete…",
        );
      },
    );
  });

  testWidgets(
    "Given design page 118's chats on the phone, Ruddr Councilor open, paused, "
    'when ⋮ is tapped, '
    'then its sheet holds Resume where Pause… stands (small-r4/p2 A).',
    (tester) async {
      await showOnPhone(
        tester,
        ShortMenuPage.backend(),
        ShortMenuPage.councilor.id,
      );

      await openHeadsMenu(tester);

      expect(
        menuOf(tester),
        'New: New thread · New page · New terminal, —, Rename, Find in this chat, Start fresh, Resume, —, Archive, Delete…',
      );
    },
  );
}
