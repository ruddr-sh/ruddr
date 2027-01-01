import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/backend.dart' show Refused;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/material.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/shell/chat_menu.dart';
import 'package:ruddr_flutter/src/shell/delete_sheet.dart';
import 'package:ruddr_flutter/src/shell/chat_name.dart';
import 'package:ruddr_flutter/src/shell/composer.dart';
import 'package:ruddr_flutter/src/shell/pause.dart';
import 'package:ruddr_flutter/src/shell/project_view.dart';
import 'package:ruddr_flutter/src/shell/screen_view.dart';
import 'package:ruddr_flutter/src/theme/palette.dart';
import 'package:ruddr_flutter/src/widgets/popover.dart';

import '../support/agents_page_fixtures.dart';
import '../support/app.dart';
import '../support/chat_menu.dart';
import '../support/fixtures.dart';
import '../support/machine_fixtures.dart';
import '../support/motion.dart';
import '../support/semantics.dart';
import '../support/state_strip.dart' show openedOf;
import '../support/system.dart';
import '../support/buttons.dart';
import '../support/templates.dart' show buttonSaying;

/// The open chat's name, as its field, while it renames the chat.
Finder get nameField => find.descendant(
  of: find.byType(ChatName),
  matching: find.byType(TextField),
);

/// Where Retry backoff's last message ends, down the window.
double lastMessageFoot(WidgetTester tester) => tester
    .getBottomLeft(find.text('Nothing else is open here.', findRichText: true))
    .dy;

/// Opens Triage's row's menu, and chooses [item] in it, scrolled to it
/// first where the menu runs past the window's foot, as it does there.
Future<void> chooseOnTriagesRow(WidgetTester tester, String item) async {
  await rightClick(tester, railRowOf('Triage'));
  await settle(tester);
  await tester.ensureVisible(menuItem(item));
  await tester.pump();
  await tester.tap(menuItem(item));
  await settle(tester);
}

/// Opens Triage's row's menu and clicks [item] in it, then lets frames come
/// until [shows] finds what it opens, its motion starting.
Future<void> chooseOnTriagesRowUntilShows(
  WidgetTester tester,
  String item,
  Finder shows,
) async {
  await rightClick(tester, railRowOf('Triage'));
  await settle(tester);
  await tester.ensureVisible(menuItem(item));
  await tester.pump();
  await tester.tap(menuItem(item));
  for (var frame = 0; shows.evaluate().isEmpty; frame++) {
    if (frame == 6) throw StateError('nothing shows after the click');
    await tester.pump();
  }
}

/// What Triage's row in the rail builds of [type].
Finder inTriagesRow(Type type) =>
    find.descendant(of: railRowOf('Triage'), matching: find.byType(type));

/// The scrim the sheet over the window stands on.
Finder scrimUnder(WidgetTester tester) {
  final scrim = Palette.of(tester.element(deleteSheet)).scrim;
  return find.byWidgetPredicate(
    (widget) => widget is ColoredBox && widget.color == scrim,
  );
}

/// Opens the open chat's ⋯, and chooses [item] in it.
Future<void> chooseInHeader(WidgetTester tester, String item) async {
  await tester.tap(headerMenu);
  await settle(tester);
  await tester.tap(menuItem(item));
  await settle(tester);
}

void main() {
  readsSemantics();

  group("Given design page 17's chats, Design pages open,", () {
    late FakeBackend backend;

    setUp(() => backend = AgentsPage.backend());

    testWidgets(
      "when you right-click Triage's row, "
      "then its menu holds New's thread, page and terminal, a line, Rename, Find in this chat, Start fresh, Agent's terminal, Pause…, a line, Archive and Delete… (small-r4/p2 A).",
      (tester) async {
        await showAgentsPage(tester, backend, chat: ChatState.designPages.id);

        await rightClick(tester, railRowOf('Triage'));
        await settle(tester);

        expect(
          menuOf(tester),
          "New: New thread · New page · New terminal, —, Rename, Find in this chat, Start fresh, Agent's terminal, Pause…, —, Archive, Delete…",
        );
      },
    );

    testWidgets('when it shows, '
        "then Triage's row builds no menu before it is asked for (A318).", (
      tester,
    ) async {
      await showAgentsPage(tester, backend, chat: ChatState.designPages.id);

      expect(
        (
          row: railRowOf('Triage').evaluate().length,
          menu: find
              .descendant(
                of: railRowOf('Triage'),
                matching: find.byType(ChatMenu),
              )
              .evaluate()
              .length,
        ),
        (row: 1, menu: 0),
      );
    });

    testWidgets("when you right-click Triage's row and one frame comes, "
        'then its menu shows in that frame (A318).', (tester) async {
      await showAgentsPage(tester, backend, chat: ChatState.designPages.id);

      await rightClickAlone(tester, railRowOf('Triage'));
      await tester.pump();

      expect(chatMenu, findsOneWidget);
    });

    testWidgets(
      "when you right-click Triage's row, "
      "then its menu builds neither Delete's sheet nor Pause's ask before its item is chosen (A318).",
      (tester) async {
        await showAgentsPage(tester, backend, chat: ChatState.designPages.id);

        await rightClick(tester, railRowOf('Triage'));
        await settle(tester);

        expect(
          (
            menu: chatMenu.evaluate().length,
            delete: inTriagesRow(DeleteSheetPopover).evaluate().length,
            pause: inTriagesRow(PauseAsk).evaluate().length,
          ),
          (menu: 1, delete: 0, pause: 0),
        );
      },
    );

    testWidgets(
      "when you right-click Triage's row, close its menu with Esc and right-click the row again, "
      'then its menu shows again (A318).',
      (tester) async {
        await showAgentsPage(tester, backend, chat: ChatState.designPages.id);
        await rightClick(tester, railRowOf('Triage'));
        await settle(tester);
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await settle(tester);

        await rightClick(tester, railRowOf('Triage'));
        await settle(tester);

        expect(chatMenu, findsOneWidget);
      },
    );

    testWidgets("when you right-click Triage's row 200 px in, "
        'then its menu opens there, under the pointer.', (tester) async {
      await showAgentsPage(tester, backend, chat: ChatState.designPages.id);
      final pointer =
          tester.getTopLeft(railRowOf('Triage')) + const Offset(200, 20);

      await rightClick(tester, railRowOf('Triage'), at: const Offset(200, 20));
      await settle(tester);

      final corner = tester.getTopLeft(chatMenu);
      expect(
        (
          left: (corner.dx - pointer.dx).abs() < 1,
          under: corner.dy >= pointer.dy && corner.dy - pointer.dy < 8,
        ),
        (left: true, under: true),
      );
    });

    testWidgets("when you choose Archive on Triage's row, "
        'then the server is asked to archive Triage.', (tester) async {
      await showAgentsPage(tester, backend, chat: ChatState.designPages.id);

      await chooseOnTriagesRow(tester, 'Archive');

      expect(backend.archives, [AgentsPage.triage.id]);
    });

    testWidgets("when you choose Archive on Triage's row, "
        'then Triage leaves the list, and the archived at its foot count 4.', (
      tester,
    ) async {
      await showAgentsPage(tester, backend, chat: ChatState.designPages.id);

      await chooseOnTriagesRow(tester, 'Archive');

      expect(
        (
          rows: railRowOf('Triage').evaluate().length,
          count: find
              .descendant(of: archivedFoot, matching: find.text('4'))
              .evaluate()
              .length,
        ),
        (rows: 0, count: 1),
      );
    });

    testWidgets(
      "when you choose Delete… on Triage's row, "
      "then Delete's sheet asks to delete Triage, saying what Ruddr forgets and that its session stays Codex's.",
      (tester) async {
        await showAgentsPage(tester, backend, chat: ChatState.designPages.id);

        await chooseOnTriagesRow(tester, 'Delete…');

        expect(
          (
            title: inDeleteSheet(find.text('Delete Triage?')).evaluate().length,
            forgets: inDeleteSheet(
              find.text(
                'Ruddr forgets the chat: its messages here, its name and its '
                'avatar. Its pages and decisions stay with Basalt upkeep.',
              ),
            ).evaluate().length,
            stays: inDeleteSheet(
              find.text(
                "Its session stays Codex's, where it ran, and Bring in can "
                'find it again.',
              ),
            ).evaluate().length,
          ),
          (title: 1, forgets: 1, stays: 1),
        );
      },
    );

    testWidgets(
      "when you choose Delete… on Triage's row and Delete in its sheet, "
      'then the server is asked to delete Triage.',
      (tester) async {
        await showAgentsPage(tester, backend, chat: ChatState.designPages.id);
        await chooseOnTriagesRow(tester, 'Delete…');

        await tester.tap(inDeleteSheet(find.text('Delete')));
        await settle(tester);

        expect(backend.deletes, [AgentsPage.triage.id]);
      },
    );

    testWidgets(
      "when you choose Delete… on Triage's row and Cancel in its sheet, "
      'then the sheet goes, and nothing is deleted.',
      (tester) async {
        await showAgentsPage(tester, backend, chat: ChatState.designPages.id);
        await chooseOnTriagesRow(tester, 'Delete…');

        await tester.tap(inDeleteSheet(find.text('Cancel')));
        await settle(tester);

        expect(
          (
            sheets: deleteSheet.evaluate().length,
            deletes: backend.deletes.length,
          ),
          (sheets: 0, deletes: 0),
        );
      },
    );

    testWidgets(
      "when you choose Delete… on Triage's row, "
      "then from the first frame Delete's sheet stands at its full size above the window's top (corners/p2 A).",
      (tester) async {
        await showAgentsPage(tester, backend, chat: ChatState.designPages.id);

        await chooseOnTriagesRowUntilShows(tester, 'Delete…', deleteSheet);
        final first = tester.getRect(deleteSheet);
        await tester.pump(motionLimit);
        final rest = tester.getRect(deleteSheet);

        expect(
          first.size,
          within(distance: precisionErrorTolerance, from: rest.size),
        );
        expect(first.bottom, lessThanOrEqualTo(precisionErrorTolerance));
      },
    );

    testWidgets(
      "when you choose Delete… on Triage's row, "
      "then Delete's sheet comes down frame by frame until it rests as far under the window's top as a sheet stands, within the motion limit (corners/p2 A).",
      (tester) async {
        await showAgentsPage(tester, backend, chat: ChatState.designPages.id);

        await chooseOnTriagesRowUntilShows(tester, 'Delete…', deleteSheet);
        final tops = [
          tester.getRect(deleteSheet).top,
          ...await eachFrame(
            tester,
            motionLimit,
            () => tester.getRect(deleteSheet).top,
          ),
        ];
        await tester.pump(motionLimit);
        final rest = tester.getRect(deleteSheet);
        final zoom = rest.width / tester.getSize(deleteSheet).width;

        expect(tops, stepsEachFrameTo(rest.top));
        expect(rest.top, moreOrLessEquals(Popover.sheetTop * zoom));
      },
    );

    testWidgets(
      "when you choose Delete… on Triage's row, "
      'then the window dims frame by frame as the sheet comes down, until its scrim stands at rest (corners/p2 A).',
      (tester) async {
        await showAgentsPage(tester, backend, chat: ChatState.designPages.id);

        await chooseOnTriagesRowUntilShows(tester, 'Delete…', deleteSheet);
        final dims = [
          opacityOf(tester, scrimUnder(tester)),
          ...await eachFrame(
            tester,
            motionLimit,
            () => opacityOf(tester, scrimUnder(tester)),
          ),
        ];
        await tester.pump(motionLimit);
        final rest = opacityOf(tester, scrimUnder(tester));

        expect(dims, stepsEachFrameTo(rest));
      },
    );

    testWidgets(
      "when you choose Delete… on Triage's row, "
      "then Delete's sheet is drawn at its full size and opacity in each frame of its way down (corners/p2 A).",
      (tester) async {
        await showAgentsPage(tester, backend, chat: ChatState.designPages.id);

        await chooseOnTriagesRowUntilShows(tester, 'Delete…', deleteSheet);
        ({Size size, double opacity}) look() => (
          size: tester.getRect(deleteSheet).size,
          opacity: drawnOpacityOf(tester, deleteSheet),
        );
        final looks = [look(), ...await eachFrame(tester, motionLimit, look)];
        await tester.pump(motionLimit);
        final rest = look();

        expect(
          [for (final each in looks) each.size],
          everyElement(
            within(distance: precisionErrorTolerance, from: rest.size),
          ),
        );
        expect([
          for (final each in looks) each.opacity,
        ], everyElement(rest.opacity));
      },
    );

    testWidgets(
      "when you choose Delete… on Triage's row and click Delete in its sheet as soon as the button stands whole in the window, on the sheet's way down, "
      'then the server is asked to delete Triage, the click coming as the sheet still moved (corners/p2 A).',
      (tester) async {
        await showAgentsPage(tester, backend, chat: ChatState.designPages.id);
        await chooseOnTriagesRowUntilShows(tester, 'Delete…', deleteSheet);
        final delete = inDeleteSheet(buttonSaying('Delete'));
        for (var frame = 0; tester.getRect(delete).top < 0; frame++) {
          if (frame == 40) throw StateError('Delete never came whole');
          await tester.pump(const Duration(milliseconds: 8));
        }
        final onItsWay = moving(tester);

        await tester.tap(delete, warnIfMissed: false);
        await settle(tester);

        expect(onItsWay, isTrue);
        expect(backend.deletes, [AgentsPage.triage.id]);
      },
    );

    testWidgets(
      "when you choose Delete… on Triage's row and then Cancel in its sheet, "
      'then midway the sheet stands higher than it rested, at its full size and opacity, and it is gone within the motion limit (corners/p2 A).',
      (tester) async {
        await showAgentsPage(tester, backend, chat: ChatState.designPages.id);
        await chooseOnTriagesRow(tester, 'Delete…');
        final open = tester.getRect(deleteSheet);
        final openOpacity = drawnOpacityOf(tester, deleteSheet);

        await tester.tap(inDeleteSheet(find.text('Cancel')));
        await tester.pump();
        await tester.pump(midMotion);
        final going = tester.getRect(deleteSheet);
        final goingOpacity = drawnOpacityOf(tester, deleteSheet);
        await tester.pump(motionLimit - midMotion);

        expect(
          going.size,
          within(distance: precisionErrorTolerance, from: open.size),
        );
        expect(goingOpacity, openOpacity);
        expect(going.top, lessThan(open.top));
        expect(deleteSheet, findsNothing);
      },
    );

    testWidgets(
      "when you choose Delete… on Triage's row and then press Escape, "
      'then midway the sheet stands higher than it rested, at its full size and opacity, and it is gone within the motion limit (corners/p2 A).',
      (tester) async {
        await showAgentsPage(tester, backend, chat: ChatState.designPages.id);
        await chooseOnTriagesRow(tester, 'Delete…');
        final open = tester.getRect(deleteSheet);
        final openOpacity = drawnOpacityOf(tester, deleteSheet);

        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pump();
        await tester.pump(midMotion);
        final going = tester.getRect(deleteSheet);
        final goingOpacity = drawnOpacityOf(tester, deleteSheet);
        await tester.pump(motionLimit - midMotion);

        expect(
          going.size,
          within(distance: precisionErrorTolerance, from: open.size),
        );
        expect(goingOpacity, openOpacity);
        expect(going.top, lessThan(open.top));
        expect(deleteSheet, findsNothing);
      },
    );

    testWidgets(
      "when you choose Delete… on Triage's row and then click the scrim under its sheet, "
      'then midway the sheet stands higher than it rested, at its full size and opacity, and it is gone within the motion limit (corners/p2 A).',
      (tester) async {
        await showAgentsPage(tester, backend, chat: ChatState.designPages.id);
        await chooseOnTriagesRow(tester, 'Delete…');
        final open = tester.getRect(deleteSheet);
        final openOpacity = drawnOpacityOf(tester, deleteSheet);

        await tester.tapAt(open.bottomCenter + const Offset(0, 40));
        await tester.pump();
        await tester.pump(midMotion);
        final going = tester.getRect(deleteSheet);
        final goingOpacity = drawnOpacityOf(tester, deleteSheet);
        await tester.pump(motionLimit - midMotion);

        expect(
          going.size,
          within(distance: precisionErrorTolerance, from: open.size),
        );
        expect(goingOpacity, openOpacity);
        expect(going.top, lessThan(open.top));
        expect(deleteSheet, findsNothing);
      },
    );

    testWidgets("when you choose Rename on Triage's row, "
        "then Triage opens, its name a field with all of it selected.", (
      tester,
    ) async {
      await showAgentsPage(tester, backend, chat: ChatState.designPages.id);

      await chooseOnTriagesRow(tester, 'Rename');

      final field = tester.widget<TextField>(nameField).controller!.value;
      expect(
        (
          header: inChatArea('Design pages').evaluate().length,
          text: field.text,
          selected: field.selection.textInside(field.text),
        ),
        (header: 0, text: 'Triage', selected: 'Triage'),
      );
    });

    testWidgets(
      'when it shows, '
      'then the archived wait at the foot of the list, Archived and 3, none of their rows showing.',
      (tester) async {
        await showAgentsPage(tester, backend, chat: ChatState.designPages.id);

        expect(
          (
            words: find
                .descendant(of: archivedFoot, matching: find.text('Archived'))
                .evaluate()
                .length,
            count: find
                .descendant(of: archivedFoot, matching: find.text('3'))
                .evaluate()
                .length,
            rows: archivedRows(tester).join(', '),
            listed: railRowOf('Retry backoff').evaluate().length,
          ),
          (words: 1, count: 1, rows: '', listed: 0),
        );
      },
    );

    testWidgets(
      'when you click the archived foot, '
      "then Retry backoff, Probe Claude's resume and Brief, round 3 show under it, the latest archived first.",
      (tester) async {
        await showAgentsPage(tester, backend, chat: ChatState.designPages.id);

        await tester.tap(archivedFoot);
        await settle(tester);

        expect(
          archivedRows(tester).join(', '),
          "Retry backoff, Probe Claude's resume, Brief, round 3",
        );
      },
    );

    testWidgets(
      'when you click the archived foot, '
      'then their rows say when each was archived: 10 min, yesterday and 5 d.',
      (tester) async {
        await showAgentsPage(tester, backend, chat: ChatState.designPages.id);

        await tester.tap(archivedFoot);
        await settle(tester);

        expect(
          [
            for (final (name, archived) in [
              ('Retry backoff', '10 min'),
              ("Probe Claude's resume", 'yesterday'),
              ('Brief, round 3', '5 d'),
            ])
              find
                  .descendant(
                    of: archivedRowOf(name),
                    matching: find.text(archived),
                  )
                  .evaluate()
                  .length,
          ],
          [1, 1, 1],
        );
      },
    );

    testWidgets(
      'when you click the archived foot and half a short motion passes, '
      'then their rows are opening under it.',
      (tester) async {
        await showAgentsPage(tester, backend, chat: ChatState.designPages.id);

        await tester.tap(archivedFoot);
        await tester.pump();
        await tester.pump(midMotion);

        expect(
          openedOf(tester, archivedRowOf('Retry backoff')),
          inExclusiveRange(0, 1),
        );
      },
    );

    testWidgets(
      "when you click the archived foot and motion.md's limit passes, "
      'then their rows stand open.',
      (tester) async {
        await showAgentsPage(tester, backend, chat: ChatState.designPages.id);

        await tester.tap(archivedFoot);
        await tester.pump();
        await tester.pump(motionLimit);

        expect(openedOf(tester, archivedRowOf('Retry backoff')), 1);
      },
    );

    testWidgets(
      'when you click the archived foot twice and half a short motion passes, '
      'then their rows are folding back up.',
      (tester) async {
        await showAgentsPage(tester, backend, chat: ChatState.designPages.id);
        await tester.tap(archivedFoot);
        await settle(tester);

        await tester.tap(archivedFoot);
        await tester.pump();
        await tester.pump(midMotion);

        expect(
          openedOf(tester, archivedRowOf('Retry backoff')),
          inExclusiveRange(0, 1),
        );
      },
    );

    testWidgets(
      "when you click the archived foot twice and motion.md's limit passes, "
      'then their rows have folded away.',
      (tester) async {
        await showAgentsPage(tester, backend, chat: ChatState.designPages.id);
        await tester.tap(archivedFoot);
        await settle(tester);

        await tester.tap(archivedFoot);
        await tester.pump();
        await tester.pump(motionLimit);
        await tester.pump();

        expect(archivedRows(tester), isEmpty);
      },
    );
  });

  group("Given reduced motion and design page 17's chats, Design pages open,", () {
    late FakeBackend backend;

    setUp(() => backend = AgentsPage.backend());

    testWidgets(
      "when you choose Delete… on Triage's row, "
      'then its sheet stands where it rests from the first frame it shows (corners/p2 A).',
      (tester) async {
        setReducedMotion(tester);
        await showAgentsPage(tester, backend, chat: ChatState.designPages.id);

        await chooseOnTriagesRowUntilShows(tester, 'Delete…', deleteSheet);
        final first = tester.getRect(deleteSheet);
        await tester.pump(motionLimit);
        final rest = tester.getRect(deleteSheet);

        expect(first, rest);
      },
    );

    testWidgets(
      "when you choose Delete… on Triage's row, then Cancel in its sheet, and a frame passes, "
      'then the sheet is gone at once (corners/p2 A).',
      (tester) async {
        setReducedMotion(tester);
        await showAgentsPage(tester, backend, chat: ChatState.designPages.id);
        await chooseOnTriagesRow(tester, 'Delete…');

        await tester.tap(inDeleteSheet(find.text('Cancel')));
        await tester.pump();

        expect(deleteSheet, findsNothing);
      },
    );

    testWidgets('when you click the archived foot and a frame passes, '
        'then their rows stand open at once.', (tester) async {
      setReducedMotion(tester);
      await showAgentsPage(tester, backend, chat: ChatState.designPages.id);

      await tester.tap(archivedFoot);
      await tester.pump();
      await tester.pump();

      expect(openedOf(tester, archivedRowOf('Retry backoff')), 1);
    });

    testWidgets('when you click the archived foot twice and a frame passes, '
        'then their rows have folded away at once.', (tester) async {
      setReducedMotion(tester);
      await showAgentsPage(tester, backend, chat: ChatState.designPages.id);
      await tester.tap(archivedFoot);
      await settle(tester);

      await tester.tap(archivedFoot);
      await tester.pump();
      await tester.pump();

      expect(archivedRows(tester), isEmpty);
    });
  });

  group("Given design page 17's chats, Triage open,", () {
    late FakeBackend backend;

    setUp(() => backend = AgentsPage.backend());

    testWidgets(
      "when you click ⋯ at its header's end, "
      "then its menu holds New's thread, page and terminal, a line, Rename, Find in this chat, Start fresh, Agent's terminal, a line, Archive and Delete…, with no Pause, which stands by its name (small-r4/p2 A).",
      (tester) async {
        await showAgentsPage(tester, backend, chat: AgentsPage.triage.id);

        await tester.tap(headerMenu);
        await settle(tester);

        expect(
          menuOf(tester),
          "New: New thread · New page · New terminal, —, Rename, Find in this chat, Start fresh, Agent's terminal, —, Archive, Delete…",
        );
      },
    );

    testWidgets(
      "when you click ⋯ at its header's end and half a short motion passes, "
      'then its menu is growing from its top right corner, narrower than it stands (corners/p1 C).',
      (tester) async {
        await showAgentsPage(tester, backend, chat: AgentsPage.triage.id);

        await tester.tap(headerMenu);
        await tester.pump();
        await tester.pump(midMotion);
        final growing = tester.getRect(chatMenu);
        await settle(tester);
        final grown = tester.getRect(chatMenu);

        expect(growing.width, inExclusiveRange(0, grown.width));
        expect(growing.topRight, offsetMoreOrLessEquals(grown.topRight));
      },
    );

    testWidgets(
      'when you choose Start fresh in ⋯, '
      'then its thread ends in the line where it started fresh, at 14:31, a new session.',
      (tester) async {
        await showAgentsPage(tester, backend, chat: AgentsPage.triage.id);

        await chooseInHeader(tester, 'Start fresh');

        expect(
          (
            asked: listEquals(backend.freshStarts, [AgentsPage.triage.id]),
            line: find
                .text('Started fresh at 14:31 · a new session')
                .evaluate()
                .length,
          ),
          (asked: true, line: 1),
        );
      },
    );

    testWidgets(
      'when you choose Start fresh in ⋯, '
      "then its toast says Triage started fresh, its earlier session staying Codex's, with Undo.",
      (tester) async {
        await showAgentsPage(tester, backend, chat: AgentsPage.triage.id);

        await chooseInHeader(tester, 'Start fresh');

        expect(
          (
            head: inFreshToast(
              find.text('Triage started fresh'),
            ).evaluate().length,
            line: inFreshToast(
              find.text("Its earlier session stays Codex's."),
            ).evaluate().length,
            undo: inFreshToast(find.text('Undo')).evaluate().length,
          ),
          (head: 1, line: 1, undo: 1),
        );
      },
    );

    testWidgets('when you choose Start fresh in ⋯ and Undo on its toast, '
        "then the server is asked to undo Triage's fresh start.", (
      tester,
    ) async {
      await showAgentsPage(tester, backend, chat: AgentsPage.triage.id);
      await chooseInHeader(tester, 'Start fresh');

      await tester.tap(inFreshToast(find.text('Undo')));
      await settle(tester);

      expect(backend.freshUndos, [AgentsPage.triage.id]);
    });

    testWidgets('when you choose Start fresh in ⋯ and Undo on its toast, '
        'then the toast goes, and with it the line.', (tester) async {
      await showAgentsPage(tester, backend, chat: AgentsPage.triage.id);
      await chooseInHeader(tester, 'Start fresh');

      await tester.tap(inFreshToast(find.text('Undo')));
      await settle(tester);

      expect(
        (
          toasts: freshToast.evaluate().length,
          lines: find
              .text('Started fresh at 14:31 · a new session')
              .evaluate()
              .length,
        ),
        (toasts: 0, lines: 0),
      );
    });

    testWidgets(
      "when you choose Pause… on Triage's row, "
      "then the server is asked to pause Triage's agent at once, as it's at rest (small-r4/p2 A).",
      (tester) async {
        await showAgentsPage(tester, backend, chat: AgentsPage.triage.id);

        await chooseOnTriagesRow(tester, 'Pause…');

        expect(backend.pauses, [AgentsPage.triage.id]);
      },
    );

    testWidgets('when you choose Rename in ⋯, '
        'then its name is a field with all of it selected.', (tester) async {
      await showAgentsPage(tester, backend, chat: AgentsPage.triage.id);

      await chooseInHeader(tester, 'Rename');

      final field = tester.widget<TextField>(nameField).controller!.value;
      expect(
        (text: field.text, selected: field.selection.textInside(field.text)),
        (text: 'Triage', selected: 'Triage'),
      );
    });

    testWidgets(
      "when Basalt upkeep's Overview covers it and you choose Rename on Triage's row, "
      'then the Overview goes, and its name is a field with all of it selected.',
      (tester) async {
        await showAgentsPage(tester, backend, chat: AgentsPage.triage.id);
        await showProject(tester, AgentsPage.triage.projectId!);

        await chooseOnTriagesRow(tester, 'Rename');

        final field = tester.widget<TextField>(nameField).controller!.value;
        expect(
          (
            overviews: find.byType(ProjectOverview).evaluate().length,
            text: field.text,
            selected: field.selection.textInside(field.text),
          ),
          (overviews: 0, text: 'Triage', selected: 'Triage'),
        );
      },
    );

    testWidgets(
      "when its agent's screen covers it and you choose Rename on Triage's row, "
      'then the screen goes, and its name is a field with all of it selected.',
      (tester) async {
        await showAgentsPage(tester, backend, chat: AgentsPage.triage.id);
        await showAgentScreen(tester, AgentsPage.triage.id);

        await chooseOnTriagesRow(tester, 'Rename');

        final field = tester.widget<TextField>(nameField).controller!.value;
        expect(
          (
            screens: find.byType(ScreenView).evaluate().length,
            text: field.text,
            selected: field.selection.textInside(field.text),
          ),
          (screens: 0, text: 'Triage', selected: 'Triage'),
        );
      },
    );
  });

  testWidgets(
    "Given design page 17's chats, Triage open, the server refusing what its menu asks, "
    'when you choose Start fresh in ⋯, '
    'then the refusal is reported, and no toast shows.',
    (tester) async {
      final backend = AgentsPage.backend()
        ..chatMenuRefusal = StateError('refused');
      await showAgentsPage(tester, backend, chat: AgentsPage.triage.id);

      await chooseInHeader(tester, 'Start fresh');
      final refusal = tester.takeException();

      expect(
        (
          refused: refusal is StateError && refusal.message == 'refused',
          toasts: freshToast.evaluate().length,
        ),
        (refused: true, toasts: 0),
      );
    },
  );

  group(
    "Given design page 17's chats, Triage open, the server refusing what its menu asks with \"Triage's agent has reported no session yet: start it fresh once it has\",",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = AgentsPage.backend()
          ..chatMenuRefusal = const Refused(
            "Triage's agent has reported no session yet: start it fresh once "
            'it has',
          ),
      );

      testWidgets(
        'when you choose Start fresh in ⋯, '
        "then a toast says Triage, with the server's words, and no fresh start's toast shows.",
        (tester) async {
          await showAgentsPage(tester, backend, chat: AgentsPage.triage.id);

          await chooseInHeader(tester, 'Start fresh');
          tester.takeException();

          expect(
            (
              head: inMenuToast(find.text('Triage')).evaluate().length,
              words: inMenuToast(
                find.text(
                  "Triage's agent has reported no session yet: start it fresh once it has",
                ),
              ).evaluate().length,
              fresh: freshToast.evaluate().length,
            ),
            (head: 1, words: 1, fresh: 0),
          );
        },
      );

      testWidgets("when you choose Pause… on Triage's row, "
          "then a toast says Triage, with the server's words.", (tester) async {
        await showAgentsPage(tester, backend, chat: AgentsPage.triage.id);

        await chooseOnTriagesRow(tester, 'Pause…');
        tester.takeException();

        expect(
          (
            head: inMenuToast(find.text('Triage')).evaluate().length,
            words: inMenuToast(
              find.text(
                "Triage's agent has reported no session yet: start it fresh once it has",
              ),
            ).evaluate().length,
          ),
          (head: 1, words: 1),
        );
      });

      testWidgets('when you choose Start fresh in ⋯, '
          "then the error log keeps the server's words.", (tester) async {
        await showAgentsPage(tester, backend, chat: AgentsPage.triage.id);

        await chooseInHeader(tester, 'Start fresh');
        final logged = tester.takeException();

        expect(
          switch (logged) {
            Refused(:final reason) => reason,
            _ => logged,
          },
          "Triage's agent has reported no session yet: start it fresh once it has",
        );
      });
    },
  );

  group(
    "Given design page 17's chats, Triage open, its agent's shells running,",
    () {
      late FakeBackend backend;

      setUp(
        () =>
            backend = AgentsPage.backend()
              ..shellsRunning.add(AgentsPage.triage.id),
      );

      testWidgets(
        'when you choose Start fresh in ⋯, '
        "then a toast says Triage starts fresh once its shells end, with no Undo, and no fresh start's toast shows (L445).",
        (tester) async {
          await showAgentsPage(tester, backend, chat: AgentsPage.triage.id);

          await chooseInHeader(tester, 'Start fresh');

          expect(
            (
              waits: inMenuToast(
                find.text('Triage starts fresh once its shells end'),
              ).evaluate().length,
              undo: inMenuToast(find.text('Undo')).evaluate().length,
              fresh: freshToast.evaluate().length,
            ),
            (waits: 1, undo: 0, fresh: 0),
          );
        },
      );

      testWidgets(
        'when you choose Start fresh in ⋯ and its shells then end, '
        "then its toast says Triage started fresh, with Undo, in place of the one that said it waits (L445).",
        (tester) async {
          await showAgentsPage(tester, backend, chat: AgentsPage.triage.id);
          await chooseInHeader(tester, 'Start fresh');

          backend.shellsEnd(AgentsPage.triage.id);
          await settle(tester);

          expect(
            (
              head: inFreshToast(
                find.text('Triage started fresh'),
              ).evaluate().length,
              undo: inFreshToast(find.text('Undo')).evaluate().length,
              waits: find
                  .text('Triage starts fresh once its shells end')
                  .evaluate()
                  .length,
            ),
            (head: 1, undo: 1, waits: 0),
          );
        },
      );
    },
  );

  group(
    "Given design page 17's chats on the phone, Triage open, its agent's shells running,",
    () {
      late FakeBackend backend;

      setUp(
        () =>
            backend = AgentsPage.backend()
              ..shellsRunning.add(AgentsPage.triage.id),
      );

      testWidgets(
        'when you choose Start fresh in ⋮, '
        "then a toast says Triage starts fresh once its shells end, with no Undo, and no fresh start's toast shows (L445).",
        (tester) async {
          await showAgentsPageOnPhone(
            tester,
            backend,
            chat: AgentsPage.triage.id,
          );

          await chooseInChatMenu(tester, 'Start fresh');

          expect(
            (
              waits: inMenuToast(
                find.text('Triage starts fresh once its shells end'),
              ).evaluate().length,
              undo: inMenuToast(find.text('Undo')).evaluate().length,
              fresh: freshToast.evaluate().length,
            ),
            (waits: 1, undo: 0, fresh: 0),
          );
        },
      );

      testWidgets(
        'when you choose Start fresh in ⋮ and its shells then end, '
        "then its toast says Triage started fresh, with Undo, in place of the one that said it waits (L445).",
        (tester) async {
          await showAgentsPageOnPhone(
            tester,
            backend,
            chat: AgentsPage.triage.id,
          );
          await chooseInChatMenu(tester, 'Start fresh');

          backend.shellsEnd(AgentsPage.triage.id);
          await settle(tester);

          expect(
            (
              head: inFreshToast(
                find.text('Triage started fresh'),
              ).evaluate().length,
              undo: inFreshToast(find.text('Undo')).evaluate().length,
              waits: find
                  .text('Triage starts fresh once its shells end')
                  .evaluate()
                  .length,
            ),
            (head: 1, undo: 1, waits: 0),
          );
        },
      );
    },
  );

  group(
    "Given design page 17's chats, Triage open and started fresh from ⋯, the server then refusing what its menu asks with \"Triage's earlier session is gone\",",
    () {
      late FakeBackend backend;

      setUp(() => backend = AgentsPage.backend());

      testWidgets('when you click Undo on its toast, '
          "then a toast says Triage, with the server's words.", (tester) async {
        await showAgentsPage(tester, backend, chat: AgentsPage.triage.id);
        await chooseInHeader(tester, 'Start fresh');
        backend.chatMenuRefusal = const Refused(
          "Triage's earlier session is gone",
        );

        await tester.tap(inFreshToast(find.text('Undo')));
        await settle(tester);
        tester.takeException();

        expect(
          (
            head: inMenuToast(find.text('Triage')).evaluate().length,
            words: inMenuToast(
              find.text("Triage's earlier session is gone"),
            ).evaluate().length,
          ),
          (head: 1, words: 1),
        );
      });
    },
  );

  group(
    "Given design page 17's chats, Retry backoff open, archived 10 minutes ago,",
    () {
      late FakeBackend backend;

      setUp(() => backend = AgentsPage.backend());

      testWidgets('when it shows, '
          'then its Reopen stays golden, as what answers what waits on you.', (
        tester,
      ) async {
        await showAgentsPage(tester, backend, chat: AgentsPage.retryBackoff.id);

        final reopen = find.descendant(
          of: archivedBar,
          matching: buttonSaying('Reopen'),
        );
        expect(faceOf(tester, reopen), goldFace(paletteOf(tester, reopen)));
      });

      testWidgets(
        'when it shows, '
        'then Reopen stands at its foot, saying it was archived 10 min ago, with no composer and no Pause.',
        (tester) async {
          await showAgentsPage(
            tester,
            backend,
            chat: AgentsPage.retryBackoff.id,
          );

          expect(
            (
              bar: find
                  .descendant(
                    of: archivedBar,
                    matching: find.text(
                      'Archived 10 min ago. Reopen resumes its session where '
                      'it stopped.',
                    ),
                  )
                  .evaluate()
                  .length,
              reopen: find
                  .descendant(of: archivedBar, matching: find.text('Reopen'))
                  .evaluate()
                  .length,
              composers: find.byType(Composer).evaluate().length,
              pauses: find.byType(PauseButton).evaluate().length,
            ),
            (bar: 1, reopen: 1, composers: 0, pauses: 0),
          );
        },
      );

      testWidgets('when you click Reopen at its foot, '
          'then the server is asked to reopen Retry backoff.', (tester) async {
        await showAgentsPage(tester, backend, chat: AgentsPage.retryBackoff.id);

        await tester.tap(
          find.descendant(of: archivedBar, matching: find.text('Reopen')),
        );
        await settle(tester);

        expect(backend.reopens, [AgentsPage.retryBackoff.id]);
      });

      testWidgets("when you click ⋯ at its header's end, "
          'then its menu holds Reopen, a line and Delete….', (tester) async {
        await showAgentsPage(tester, backend, chat: AgentsPage.retryBackoff.id);

        await tester.tap(headerMenu);
        await settle(tester);

        expect(menuOf(tester), 'Reopen, —, Delete…');
      });

      testWidgets(
        'when you click Reopen at its foot and half a short motion passes, '
        'then the composer is fading in as the bar fades out.',
        (tester) async {
          await showAgentsPage(
            tester,
            backend,
            chat: AgentsPage.retryBackoff.id,
          );

          await tester.tap(
            find.descendant(of: archivedBar, matching: find.text('Reopen')),
          );
          await deliver(tester);
          await tester.pump(midMotion);

          expect(
            (
              composer: opacityOf(tester, find.byType(Composer)) < 1,
              bar: opacityOf(tester, archivedBar) > 0,
            ),
            (composer: true, bar: true),
          );
        },
      );

      testWidgets(
        "when you click Reopen at its foot and motion.md's limit passes, "
        'then the composer stands alone at its foot.',
        (tester) async {
          await showAgentsPage(
            tester,
            backend,
            chat: AgentsPage.retryBackoff.id,
          );

          await tester.tap(
            find.descendant(of: archivedBar, matching: find.text('Reopen')),
          );
          await deliver(tester);
          await tester.pump(motionLimit);
          await tester.pump();

          expect(
            (
              composer: opacityOf(tester, find.byType(Composer)),
              bars: archivedBar.evaluate().length,
            ),
            (composer: 1.0, bars: 0),
          );
        },
      );

      testWidgets(
        'when you click Reopen at its foot and half a short motion passes, '
        'then its last message stands between where it stood and where the composer leaves it.',
        (tester) async {
          await showAgentsPage(
            tester,
            backend,
            chat: AgentsPage.retryBackoff.id,
          );
          final stood = lastMessageFoot(tester);

          await tester.tap(
            find.descendant(of: archivedBar, matching: find.text('Reopen')),
          );
          await deliver(tester);
          await tester.pump(midMotion);
          final midway = lastMessageFoot(tester);
          await letItEnd(tester);
          final left = lastMessageFoot(tester);

          expect(
            (
              moves: stood != left,
              between:
                  midway > math.min(stood, left) &&
                  midway < math.max(stood, left),
            ),
            (moves: true, between: true),
          );
        },
      );

      testWidgets(
        "when you click Reopen at its foot and motion.md's limit passes, "
        'then its last message stands where the composer leaves it, gliding no more.',
        (tester) async {
          await showAgentsPage(
            tester,
            backend,
            chat: AgentsPage.retryBackoff.id,
          );
          final stood = lastMessageFoot(tester);

          await tester.tap(
            find.descendant(of: archivedBar, matching: find.text('Reopen')),
          );
          await deliver(tester);
          await letItEnd(tester);
          final atLimit = lastMessageFoot(tester);
          await letItEnd(tester);
          final later = lastMessageFoot(tester);

          expect(
            (moved: atLimit != stood, still: atLimit == later),
            (moved: true, still: true),
          );
        },
      );
    },
  );

  testWidgets(
    "Given reduced motion and design page 17's chats, Retry backoff open, archived 10 minutes ago, "
    'when you click Reopen at its foot and a frame passes, '
    'then the composer stands alone at its foot at once.',
    (tester) async {
      setReducedMotion(tester);
      await showAgentsPage(
        tester,
        AgentsPage.backend(),
        chat: AgentsPage.retryBackoff.id,
      );

      await tester.tap(
        find.descendant(of: archivedBar, matching: find.text('Reopen')),
      );
      await deliver(tester);
      await tester.pump();

      expect(
        (
          composer: opacityOf(tester, find.byType(Composer)),
          bars: archivedBar.evaluate().length,
        ),
        (composer: 1.0, bars: 0),
      );
    },
  );

  testWidgets(
    "Given reduced motion and design page 17's chats, Retry backoff open, archived 10 minutes ago, "
    'when you click Reopen at its foot and a frame passes, '
    'then its last message stands where the composer leaves it at once.',
    (tester) async {
      setReducedMotion(tester);
      await showAgentsPage(
        tester,
        AgentsPage.backend(),
        chat: AgentsPage.retryBackoff.id,
      );
      final stood = lastMessageFoot(tester);

      await tester.tap(
        find.descendant(of: archivedBar, matching: find.text('Reopen')),
      );
      await deliver(tester);
      await tester.pump();
      final atOnce = lastMessageFoot(tester);
      await letItEnd(tester);
      final later = lastMessageFoot(tester);

      expect(
        (moved: atOnce != stood, still: atOnce == later),
        (moved: true, still: true),
      );
    },
  );

  group("Given design page 17's chats, kestrel's Overview open,", () {
    late FakeBackend backend;

    setUp(() => backend = AgentsPage.backend());

    testWidgets(
      'when it shows, '
      'then its archived wait folded under its chats, Archived and 2, none of their rows showing.',
      (tester) async {
        await showAgentsPage(tester, backend);
        await showProject(tester, Projects.kestrel.id);

        expect(
          (
            words: find
                .descendant(
                  of: overviewArchivedFoot,
                  matching: find.text('Archived'),
                )
                .evaluate()
                .length,
            count: find
                .descendant(of: overviewArchivedFoot, matching: find.text('2'))
                .evaluate()
                .length,
            rows: overviewRowOf("Probe Claude's resume").evaluate().length,
          ),
          (words: 1, count: 1, rows: 0),
        );
      },
    );

    testWidgets(
      'when you click its Archived, '
      "then under it stand Probe Claude's resume, archived yesterday, and Brief, round 3, its coordinator and 2 members, archived 5 days ago.",
      (tester) async {
        await showAgentsPage(tester, backend);
        await showProject(tester, Projects.kestrel.id);

        await tester.tap(overviewArchivedFoot);
        await settle(tester);

        String? rowSays(String name) => tester
            .widgetList<RichText>(
              find.descendant(
                of: overviewRowOf(name),
                matching: find.byType(RichText),
              ),
            )
            .map((text) => text.text.toPlainText())
            .join(' | ');

        expect(
          (
            probe: rowSays("Probe Claude's resume"),
            brief: rowSays('Brief, round 3'),
          ),
          (
            probe:
                "Probe Claude's resume  Claude | archived yesterday | Reopen",
            brief:
                'Brief, round 3  coordinator and 2 members | archived 5 days ago | Reopen',
          ),
        );
      },
    );

    testWidgets(
      'when it shows, '
      'then its header counts one chat and one agent, leaving the archived out.',
      (tester) async {
        await showAgentsPage(tester, backend);
        await showProject(tester, Projects.kestrel.id);

        expect(find.textContaining('1 chat · 1 agent').evaluate().length, 1);
      },
    );

    testWidgets(
      "when you open its Archived and click Reopen on Probe Claude's resume's row, "
      'then the server is asked to reopen it.',
      (tester) async {
        await showAgentsPage(tester, backend);
        await showProject(tester, Projects.kestrel.id);
        await tester.tap(overviewArchivedFoot);
        await settle(tester);

        await tester.tap(
          find.descendant(
            of: overviewRowOf("Probe Claude's resume"),
            matching: find.text('Reopen'),
          ),
        );
        await settle(tester);

        expect(backend.reopens, [AgentsPage.probe.id]);
      },
    );

    testWidgets(
      "when you open its Archived and choose Delete… in Brief, round 3's menu, "
      "then its sheet says Ruddr forgets it and its 2 members, their sessions staying Claude's and Codex's.",
      (tester) async {
        await showAgentsPage(tester, backend);
        await showProject(tester, Projects.kestrel.id);
        await tester.tap(overviewArchivedFoot);
        await settle(tester);

        await tester.tap(overviewMenuOf('Brief, round 3'));
        await settle(tester);
        await tester.tap(menuItem('Delete…'));
        await settle(tester);

        expect(
          (
            forgets: inDeleteSheet(
              find.text(
                'Ruddr forgets the chat and its 2 members: their messages '
                'here, their names and their avatars. Their pages and '
                'decisions stay with kestrel.',
              ),
            ).evaluate().length,
            stays: inDeleteSheet(
              find.text(
                "Their sessions stay Claude's and Codex's, where they ran, "
                'and Bring in can find them again.',
              ),
            ).evaluate().length,
          ),
          (forgets: 1, stays: 1),
        );
      },
    );
  });

  group(
    "Given design page 17's chats with Ruddr Coordinator's team in kestrel too, kestrel's Overview open in a window 960 by 500 px,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = AgentsPage.backend(
          chats: [...AgentsPage.chats, ...MachineDetail.chats],
        ),
      );

      testWidgets(
        'when it shows, '
        "then Archived's count stands beside its word, nearer it than the foot's end (L362).",
        (tester) async {
          await showAgentsPage(tester, backend, window: const Size(960, 500));
          await showProject(tester, Projects.kestrel.id);

          final foot = tester.getRect(overviewArchivedFoot);
          final word = tester.getRect(
            find.descendant(
              of: overviewArchivedFoot,
              matching: find.text('Archived'),
            ),
          );
          final count = tester.getRect(
            find.descendant(of: overviewArchivedFoot, matching: find.text('2')),
          );
          expect(count.left, greaterThan(word.right));
          expect(count.left - word.right, lessThan(foot.right - count.right));
        },
      );

      testWidgets(
        'when you click its Archived, '
        "then Brief, round 3's row, its last, stands whole in the Overview's view, and Archived still does (L362).",
        (tester) async {
          await showAgentsPage(tester, backend, window: const Size(960, 500));
          await showProject(tester, Projects.kestrel.id);

          await tester.tap(overviewArchivedFoot);
          await settle(tester);

          final view = tester.getRect(find.byType(ProjectOverview));
          expect(
            (
              brief:
                  tester.getRect(overviewRowOf('Brief, round 3')).bottom <=
                  view.bottom,
              archived: tester.getRect(overviewArchivedFoot).top >= view.top,
            ),
            (brief: true, archived: true),
          );
        },
      );

      testWidgets(
        'when you click its Archived, '
        'then Archived starts gliding up as its rows open, toward where it ends (L362).',
        (tester) async {
          await showAgentsPage(tester, backend, window: const Size(960, 500));
          await showProject(tester, Projects.kestrel.id);
          final stood = tester.getRect(overviewArchivedFoot).top;

          await tester.tap(overviewArchivedFoot);
          await tester.pump();
          await tester.pump(midMotion);
          // Its scroll follows what opened a frame behind.
          await tester.pump(const Duration(milliseconds: 16));
          final gliding = tester.getRect(overviewArchivedFoot).top;
          await settle(tester);
          final ended = tester.getRect(overviewArchivedFoot).top;

          expect(gliding, inExclusiveRange(ended, stood));
        },
      );
    },
  );

  testWidgets(
    "Given Brief, round 3 archived with its implementer alone, kestrel's Overview open, "
    "when you open its Archived and choose Delete… in Brief, round 3's menu, "
    'then its sheet says Ruddr forgets it and its member.',
    (tester) async {
      final brief = AgentsPage.briefWith(const [
        Member(chat: ChatId(33), name: 'implementer'),
      ]);
      await showAgentsPage(
        tester,
        AgentsPage.backend(
          chats: [
            for (final chat in AgentsPage.chats)
              if (chat.id == brief.id)
                brief
              else if (chat.id != AgentsPage.briefReviewer.id)
                chat,
          ],
        ),
      );
      await showProject(tester, Projects.kestrel.id);
      await tester.tap(overviewArchivedFoot);
      await settle(tester);

      await tester.tap(overviewMenuOf('Brief, round 3'));
      await settle(tester);
      await tester.tap(menuItem('Delete…'));
      await settle(tester);

      expect(
        inDeleteSheet(
          find.text(
            'Ruddr forgets the chat and its member: their messages here, '
            'their names and their avatars. Their pages and decisions stay '
            'with kestrel.',
          ),
        ),
        findsOneWidget,
      );
    },
  );

  group("Given design page 17's chats, kestrel open in Projects,", () {
    late FakeBackend backend;

    setUp(() => backend = AgentsPage.backend());

    testWidgets(
      'when it shows, '
      "then kestrel's chats end with Archived and 2, none of their rows showing.",
      (tester) async {
        await showAgentsPage(tester, backend);

        await showProject(tester, Projects.kestrel.id, page: null);

        expect(
          (
            words: find
                .descendant(of: archivedFoot, matching: find.text('Archived'))
                .evaluate()
                .length,
            count: find
                .descendant(of: archivedFoot, matching: find.text('2'))
                .evaluate()
                .length,
            rows: archivedRows(tester).join(', '),
          ),
          (words: 1, count: 1, rows: ''),
        );
      },
    );

    testWidgets(
      'when you click the archived foot, '
      "then Probe Claude's resume and Brief, round 3 show under it, the latest archived first.",
      (tester) async {
        await showAgentsPage(tester, backend);
        await showProject(tester, Projects.kestrel.id, page: null);

        await tester.tap(archivedFoot);
        await settle(tester);

        expect(
          archivedRows(tester).join(', '),
          "Probe Claude's resume, Brief, round 3",
        );
      },
    );

    testWidgets('when you click the archived foot, '
        "then its two rows don't name kestrel, as its chats' rows don't.", (
      tester,
    ) async {
      await showAgentsPage(tester, backend);
      await showProject(tester, Projects.kestrel.id, page: null);

      await tester.tap(archivedFoot);
      await settle(tester);

      expect(
        (
          rows: archivedRows(tester).length,
          naming: find
              .descendant(
                of: find.byType(ArchivedChats),
                matching: find.textContaining('kestrel', findRichText: true),
              )
              .evaluate()
              .length,
        ),
        (rows: 2, naming: 0),
      );
    });

    testWidgets(
      "when you click the archived foot, Probe Claude's resume under it and Reopen at its foot, "
      "then the server is asked to reopen Probe Claude's resume.",
      (tester) async {
        await showAgentsPage(tester, backend);
        await showProject(tester, Projects.kestrel.id, page: null);

        await tester.tap(archivedFoot);
        await settle(tester);
        await tester.tap(archivedRowOf("Probe Claude's resume"));
        await settle(tester);
        await tester.tap(
          find.descendant(of: archivedBar, matching: find.text('Reopen')),
        );
        await settle(tester);

        expect(backend.reopens, [AgentsPage.probe.id]);
      },
    );

    testWidgets('when you click the archived foot and then open pebble_sync, '
        "then pebble_sync's chats end with Archived and 1, folded.", (
      tester,
    ) async {
      await showAgentsPage(tester, backend);
      await showProject(tester, Projects.kestrel.id, page: null);

      await tester.tap(archivedFoot);
      await settle(tester);
      await showProject(tester, Projects.pebbleSync.id, page: null);
      await settle(tester);

      expect(
        (
          count: find
              .descendant(of: archivedFoot, matching: find.text('1'))
              .evaluate()
              .length,
          rows: archivedRows(tester).join(', '),
        ),
        (count: 1, rows: ''),
      );
    });
  });

  group(
    "Given design page 17's chats on the phone, kestrel open in Projects,",
    () {
      late FakeBackend backend;

      setUp(() => backend = AgentsPage.backend());

      testWidgets('when Home shows, '
          "then kestrel's chats end with Archived and 2.", (tester) async {
        await showAgentsPageOnPhone(tester, backend);

        await showProject(tester, Projects.kestrel.id, page: null);

        expect(
          (
            words: find
                .descendant(of: archivedFoot, matching: find.text('Archived'))
                .evaluate()
                .length,
            count: find
                .descendant(of: archivedFoot, matching: find.text('2'))
                .evaluate()
                .length,
          ),
          (words: 1, count: 1),
        );
      });

      testWidgets(
        "when you tap the archived at the foot of kestrel's chats, Probe Claude's resume under it and Reopen at its foot, "
        "then the server is asked to reopen Probe Claude's resume.",
        (tester) async {
          await showAgentsPageOnPhone(tester, backend);
          await showProject(tester, Projects.kestrel.id, page: null);

          await tester.tap(archivedFoot);
          await settle(tester);
          await tester.tap(archivedRowOf("Probe Claude's resume"));
          await settle(tester);
          await tester.tap(
            find.descendant(of: archivedBar, matching: find.text('Reopen')),
          );
          await settle(tester);

          expect(backend.reopens, [AgentsPage.probe.id]);
        },
      );
    },
  );

  group("Given design page 17's chats on the phone,", () {
    late FakeBackend backend;

    setUp(() => backend = AgentsPage.backend());

    testWidgets(
      "when you tap ⋮ in Triage's app bar, "
      "then its sheet holds New's thread, page and terminal, a line, Rename, Find in this chat, Start fresh, Agent's terminal, Pause…, a line, Archive and Delete…, as its row's menu does on the desktop (small-r4/p2 A).",
      (tester) async {
        await showAgentsPageOnPhone(
          tester,
          backend,
          chat: AgentsPage.triage.id,
        );

        await tester.tap(headerMenu);
        await settle(tester);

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

    testWidgets('when Home shows, '
        'then its list ends in the archived, Archived and 3.', (tester) async {
      await showAgentsPageOnPhone(tester, backend);

      expect(
        (
          words: find
              .descendant(of: archivedFoot, matching: find.text('Archived'))
              .evaluate()
              .length,
          count: find
              .descendant(of: archivedFoot, matching: find.text('3'))
              .evaluate()
              .length,
        ),
        (words: 1, count: 1),
      );
    });

    testWidgets(
      'when you tap the archived at the foot of Home and Retry backoff under it, '
      'then Reopen stands at its foot.',
      (tester) async {
        await showAgentsPageOnPhone(tester, backend);

        await tester.tap(archivedFoot);
        await settle(tester);
        await tester.tap(archivedRowOf('Retry backoff'));
        await settle(tester);

        expect(
          find.descendant(of: archivedBar, matching: find.text('Reopen')),
          findsOneWidget,
        );
      },
    );

    testWidgets("when you open kestrel's Overview and its Archived, "
        'then each archived row holds its Reopen and its ⋯ inside it.', (
      tester,
    ) async {
      await showAgentsPageOnPhone(tester, backend);

      await showProject(tester, Projects.kestrel.id);
      await tester.tap(overviewArchivedFoot);
      await settle(tester);

      bool holds(String name, Finder control) {
        final row = tester.getRect(overviewRowOf(name));
        final held = tester.getRect(control);
        return held.left >= row.left && held.right <= row.right;
      }

      Finder reopenOf(String name) => find.descendant(
        of: overviewRowOf(name),
        matching: find.text('Reopen'),
      );
      expect(
        (
          probeReopen: holds(
            "Probe Claude's resume",
            reopenOf("Probe Claude's resume"),
          ),
          probeMenu: holds(
            "Probe Claude's resume",
            overviewMenuOf("Probe Claude's resume"),
          ),
          briefReopen: holds('Brief, round 3', reopenOf('Brief, round 3')),
          briefMenu: holds('Brief, round 3', overviewMenuOf('Brief, round 3')),
        ),
        (
          probeReopen: true,
          probeMenu: true,
          briefReopen: true,
          briefMenu: true,
        ),
      );
    });

    testWidgets("when you open kestrel's Overview and its Archived, "
        'then each archived row says when it was archived, under its name.', (
      tester,
    ) async {
      await showAgentsPageOnPhone(tester, backend);

      await showProject(tester, Projects.kestrel.id);
      await tester.tap(overviewArchivedFoot);
      await settle(tester);

      bool under(String name, String archived) {
        final named = tester.getRect(
          find.descendant(
            of: overviewRowOf(name),
            matching: find.textContaining(name),
          ),
        );
        final when = tester.getRect(
          find.descendant(
            of: overviewRowOf(name),
            matching: find.text(archived),
          ),
        );
        return when.top >= named.bottom && when.left == named.left;
      }

      expect(
        (
          probe: under("Probe Claude's resume", 'archived yesterday'),
          brief: under('Brief, round 3', 'archived 5 days ago'),
        ),
        (probe: true, brief: true),
      );
    });
  });
}
