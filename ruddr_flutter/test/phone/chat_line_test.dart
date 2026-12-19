import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/phone/app_bar.dart';
import 'package:ruddr_flutter/src/shell/chat_doors.dart';
import 'package:ruddr_flutter/src/shell/chat_name.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart';
import 'package:ruddr_flutter/src/shell/team.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';
import 'package:ruddr_flutter/src/widgets/popover.dart';

import '../support/app.dart';
import '../support/chat_menu.dart';
import '../support/motion.dart';
import '../support/pages.dart' show doorTo;
import '../support/phone.dart';
import '../support/phone_head_fixtures.dart';
import '../shell/chat_doors_test.dart' show drawnInDoor;
import '../support/semantics.dart';
import 'chat_head_test.dart' show doorsOf, iconsOf, onScreen, wordsOf;

// A chat's doors and team on its title's line wherever the width holds
// them (L140; the owner, 2026-11-15): from the desktop's width, whatever
// the height, as on a phone turned sideways, its app bar's line holds them
// in the desktop head's order; narrower, they keep their row under it.

/// Opens Conflict resolution v2 on [backend] in the phone's frame, its
/// window [size] logical px.
Future<void> openTheChatAt(
  WidgetTester tester,
  FakeBackend backend,
  Size size,
) async {
  setWindowSize(tester, size);
  await pumpApp(
    tester,
    backend: backend,
    clock: drawingClock(PhoneHead.drawnAt),
  );
  await tester.tap(find.text(PhoneHead.row));
  await settle(tester);
}

/// The open chat's app bar.
Finder get appBar => onScreen(find.byType(PhoneAppBar));

/// The team's faces on the open chat's app bar's line.
Finder get facesOnTheLine =>
    find.descendant(of: appBar, matching: find.byType(TeamButton));

/// What stands on the open chat's app bar's line, in its order across it:
/// its title, its doors, its team's faces and ⋮.
String lineOf(WidgetTester tester) {
  final placed = [
    (tester.getRect(onScreen(find.byType(ChatName))).left, 'title'),
    for (final door in tester.widgetList<ChatDoor>(
      find.descendant(of: appBar, matching: find.byType(ChatDoor)),
    ))
      (tester.getRect(find.byWidget(door)).left, door.kind.label),
    if (facesOnTheLine.evaluate().isNotEmpty)
      (tester.getRect(facesOnTheLine).left, 'team'),
    (tester.getRect(headerMenu).left, '⋮'),
  ]..sort((a, b) => a.$1.compareTo(b.$1));
  return placed.map((each) => each.$2).join(', ');
}

/// How many rows of doors stand under the open chat's app bar.
int doorRowsUnder(WidgetTester tester) {
  final bar = tester.getRect(appBar);
  return tester
      .widgetList<NameAndDoors>(onScreen(find.byType(NameAndDoors)))
      .where((row) => tester.getRect(find.byWidget(row)).top >= bar.bottom)
      .length;
}

void main() {
  readsSemantics();

  group(
    'Given Conflict resolution v2 in the phone\'s frame, with its team of three, three pages, two threads and a decision waiting on you,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = PhoneHead.backend(team: 3, doors: PhoneHead.allDoors),
      );

      testWidgets(
        'when it opens on a phone turned sideways, 894 by 412, '
        "then its title, Pages, Decisions, Threads, its team's faces and ⋮ stand in that order on its app bar's line, with no row of doors under it.",
        (tester) async {
          await openTheChatAt(tester, backend, const Size(894, 412));

          expect(
            (line: lineOf(tester), rows: doorRowsUnder(tester)),
            (line: 'title, Pages, Decisions, Threads, team, ⋮', rows: 0),
          );
        },
      );

      testWidgets(
        'when it opens on a phone held upright, 412 by 894, '
        "then its title and ⋮ alone stand on its app bar's line, and its team's faces and Pages, Decisions and Threads in a row of their own under it.",
        (tester) async {
          await openTheChatAt(tester, backend, const Size(412, 894));

          final row = tester.getRect(onScreen(find.byType(NameAndDoors)));
          expect(
            (
              line: lineOf(tester),
              rows: doorRowsUnder(tester),
              team: row.contains(
                tester.getCenter(onScreen(find.byType(TeamButton))),
              ),
              doors: doorsOf(tester),
            ),
            (
              line: 'title, ⋮',
              rows: 1,
              team: true,
              doors: 'Pages, Decisions, Threads',
            ),
          );
        },
      );

      testWidgets(
        "when you tap its team's faces on its app bar's line, on a phone turned sideways, 894 by 412, "
        "then the team's strip rises as a sheet, a row per member.",
        (tester) async {
          await openTheChatAt(tester, backend, const Size(894, 412));

          await tester.tap(facesOnTheLine);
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
            ['implementer', 'reviewer', 'tester'],
          );
        },
      );
    },
  );

  testWidgets(
    "Given Conflict resolution v2 in the phone's frame, with its team of one, three pages, two threads and a decision waiting on you, "
    'when it opens in a window 600 wide and 400 tall, '
    "then its doors stand on its app bar's line as their icons, Decisions counting the one waiting on you on its badge, and none shows its words (L436).",
    (tester) async {
      await openTheChatAt(
        tester,
        PhoneHead.backend(team: 1, doors: PhoneHead.allDoors),
        const Size(600, 400),
      );

      expect(
        (
          line: lineOf(tester),
          words: wordsOf(tester),
          icons: iconsOf(tester),
          count: drawnInDoor(PanelKind.decisions, '1').evaluate().length,
        ),
        (
          line: 'title, Pages, Decisions, Threads, team, ⋮',
          words: '0 0 0',
          icons: '1 1 1',
          count: 1,
        ),
      );
    },
  );

  testWidgets(
    'Given Conflict resolution v2 in the phone\'s frame, with its team of seven, three pages, two threads and a decision waiting on you, '
    'when it opens in a window 600 wide and 400 tall, '
    "then its doors stand on its app bar's line as their icons, and its title stands whole.",
    (tester) async {
      await openTheChatAt(
        tester,
        PhoneHead.backend(team: 7, doors: PhoneHead.allDoors),
        const Size(600, 400),
      );

      final title = tester.renderObject<RenderParagraph>(
        find
            .descendant(
              of: onScreen(find.byType(ChatName)),
              matching: find.byType(RichText),
            )
            .first,
      );
      expect(
        (
          line: lineOf(tester),
          words: wordsOf(tester),
          icons: [
            for (final (kind, glyph) in [
              (PanelKind.pages, Glyphs.pages),
              (PanelKind.decisions, Glyphs.decide),
              (PanelKind.threads, Glyphs.thread),
            ])
              find
                  .descendant(of: doorTo(kind), matching: findGlyph(glyph))
                  .hitTestable()
                  .evaluate()
                  .length,
          ].join(' '),
          cut: title.didExceedMaxLines,
        ),
        (
          line: 'title, Pages, Decisions, Threads, team, ⋮',
          words: '0 0 0',
          icons: '1 1 1',
          cut: false,
        ),
      );
    },
  );
}
