import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/phone/phone_page.dart';
import 'package:ruddr_flutter/src/phone/app_bar.dart';
import 'package:ruddr_flutter/src/phone/chat_screen.dart';
import 'package:ruddr_flutter/src/shell/team.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';
import 'package:ruddr_flutter/src/widgets/popover.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../shell/team_test.dart' show askingImplementer, withMember;
import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/focus.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/system.dart';

/// The chat screen on top, whose chat is the one shown.
ChatScreen shownScreen(WidgetTester tester) =>
    tester.widgetList<ChatScreen>(find.byType(ChatScreen)).last;

/// The chats of the phone's stack, Home's first, those under the one shown
/// too.
List<ChatId> stackedChats(WidgetTester tester) => [
  for (final screen in find.byType(ChatScreen, skipOffstage: false).evaluate())
    // Not those kept hidden as you left their chats (A131).
    if (ModalRoute.of(screen)?.settings case PhonePage(hidden: false))
      (screen.widget as ChatScreen).chat.id,
];

/// Opens the chat of Home's row [row] on the phone, with [chats], and taps
/// the team button under its app bar.
Future<void> openTeamSheet(
  WidgetTester tester, {
  required String row,
  required List<Chat> chats,
}) => openTeamSheetOn(tester, FakeBackend(chats: chats), row: row);

/// Opens the chat of Home's row [row] on the phone on [backend], and taps
/// the team button under its app bar.
Future<void> openTeamSheetOn(
  WidgetTester tester,
  FakeBackend backend, {
  required String row,
}) async {
  await pumpApp(tester, backend: backend);
  await tester.tap(find.text(row));
  await settle(tester);
  await tester.tap(find.byType(TeamButton));
  await settle(tester);
}

/// What the sheet's row of the member named [name] shows, in order: the
/// words of each of its texts that has room, one laid out with none showing
/// nothing.
List<String> sheetTextsOf(WidgetTester tester, String name) => [
  for (final text in _shownIn(tester, name))
    switch (text.widget) {
      final Text text => text.data ?? text.textSpan!.toPlainText(),
      _ => throw StateError('Not a text: $text'),
    },
];

/// Where the second line of the sheet's row of the member named [name]
/// stands, under its name; null with none. More than one throws.
Rect? secondLineOf(WidgetTester tester, String name) {
  final foot = tester.getRect(sheetNameOf(name)).bottom;
  final under = [
    for (final text in _shownIn(tester, name))
      if (tester.getRect(find.byWidget(text.widget)) case final line
          when line.top >= foot)
        line,
  ];
  if (under.length > 1) {
    throw StateError("$name's row shows ${under.length} texts under its name.");
  }
  return under.firstOrNull;
}

/// The name in the sheet's row of the member named [name].
Finder sheetNameOf(String name) => find.descendant(
  of: find.widgetWithText(StripRow, name),
  matching: find.text(name),
);

/// Whether [words] in the sheet's row of the member named [name] are cut
/// short.
bool isCutShort(WidgetTester tester, String name, String words) => tester
    .renderObject<RenderParagraph>(
      find.descendant(
        of: find.widgetWithText(StripRow, name),
        matching: find.text(words),
      ),
    )
    .didExceedMaxLines;

/// The texts of the sheet's row of the member named [name] that have room.
Iterable<Element> _shownIn(WidgetTester tester, String name) => find
    .descendant(
      of: find.widgetWithText(StripRow, name),
      matching: find.byType(Text),
    )
    .evaluate()
    .where((text) => !text.size!.isEmpty);

/// Whether every column of [row] lies inside it.
bool fitsIn(WidgetTester tester, Finder row) {
  final room = tester.getRect(row);
  return tester
      .widgetList<Text>(find.descendant(of: row, matching: find.byType(Text)))
      .every((text) {
        final column = tester.getRect(find.byWidget(text));
        return column.left >= room.left && column.right <= room.right;
      });
}

void main() {
  testWidgets('Given Search open on the phone with its team, '
      'when its team button under the app bar is tapped, '
      "then the team's strip rises as a sheet, a row per member.", (
    tester,
  ) async {
    setPhoneDrawingSize(tester);
    await pumpApp(tester, backend: FakeBackend(chats: TeamState.atRest));
    await tester.tap(find.text('Search · Larch'));
    await settle(tester);

    await tester.tap(find.byType(TeamButton));
    await settle(tester);

    expect(
      tester
          .widgetList<StripRow>(
            find.descendant(
              of: find.byType(MenuPanel),
              matching: find.byType(StripRow),
            ),
          )
          .map((row) => row.name),
      ['prototyper', 'implementer', 'reviewer'],
    );
  });

  testWidgets("Given Search's team sheet open on the phone, "
      "when the reviewer's row is tapped, "
      "then the reviewer's chat comes over Search's, and the sheet goes.", (
    tester,
  ) async {
    setPhoneDrawingSize(tester);
    await openTeamSheet(tester, row: 'Search · Larch', chats: TeamState.atRest);

    await tester.tap(find.widgetWithText(StripRow, 'reviewer'));
    await settle(tester);

    expect(stackedChats(tester), [TeamState.search.id, TeamState.reviewer.id]);
    expect(find.byType(MenuPanel), findsNothing);
  });

  // A member's head shows its name alone, never its first prompt or its
  // transcript's title (L232). The owner, 2026-11-26: "Seems a bad
  // reference that also appears when I open their chats".
  testWidgets("Given Search's team sheet open on the phone, "
      "when the reviewer's row is tapped, "
      "then the reviewer's app bar reads reviewer alone (L232).", (
    tester,
  ) async {
    setPhoneDrawingSize(tester);
    await openTeamSheet(tester, row: 'Search · Larch', chats: TeamState.atRest);

    await tester.tap(find.widgetWithText(StripRow, 'reviewer'));
    await settle(tester);
    final bar = find.descendant(
      of: find.byWidget(shownScreen(tester)),
      matching: find.byType(PhoneAppBar),
    );

    expect(
      (
        name: find
            .descendant(of: bar, matching: find.text('reviewer'))
            .evaluate()
            .length,
        title: find
            .descendant(
              of: bar,
              matching: find.text('Second opinion on both layouts'),
            )
            .evaluate()
            .length,
      ),
      (name: 1, title: 0),
    );
  });

  testWidgets("Given the reviewer's chat over Search's on the phone, "
      'when Back is tapped, '
      "then Search's chat shows again.", (tester) async {
    setPhoneDrawingSize(tester);
    await openTeamSheet(tester, row: 'Search · Larch', chats: TeamState.atRest);
    await tester.tap(find.widgetWithText(StripRow, 'reviewer'));
    await settle(tester);

    await tester.tap(
      find.descendant(
        of: find.byWidget(shownScreen(tester)),
        matching: findGlyph(Glyphs.back),
      ),
    );
    await settle(tester);

    expect(stackedChats(tester), [TeamState.search.id]);
  });

  testWidgets("Given Search open with its team on a phone 320 px wide, "
      'when its team button under the app bar is tapped, '
      "then each member's row in the sheet keeps its columns inside it.", (
    tester,
  ) async {
    setWindowSize(tester, const Size(320, 700));
    await pumpApp(tester, backend: FakeBackend(chats: TeamState.atRest));
    await tester.tap(find.text('Search · Larch'));
    await settle(tester);

    await tester.tap(find.byType(TeamButton));
    await settle(tester);

    expect(
      {
        for (final name in ['prototyper', 'implementer', 'reviewer'])
          name: fitsIn(tester, find.widgetWithText(StripRow, name)),
      },
      {'prototyper': true, 'implementer': true, 'reviewer': true},
    );
  });

  testWidgets(
    "Given reduced motion and Search's implementer waiting on an Allow? Search forwarded to you, on the phone, "
    "when Search's row on Home is tapped, "
    "then Search's chat comes, the row's own.",
    (tester) async {
      setPhoneDrawingSize(tester);
      setReducedMotion(tester);
      await pumpApp(
        tester,
        backend: FakeBackend(
          chats: withMember(TeamState.atRest, askingImplementer),
        ),
      );

      await tester.tap(chatRowOf('Search'));
      await settle(tester);

      expect(stackedChats(tester), [TeamState.search.id]);
    },
  );
}
