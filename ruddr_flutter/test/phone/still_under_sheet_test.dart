import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/shell/live_line.dart';
import 'package:ruddr_flutter/src/theme/motion.dart';
import 'package:ruddr_flutter/src/widgets/avatar.dart';
import 'package:ruddr_flutter/src/widgets/popover.dart' show SheetGrab;

import '../support/app.dart';
import '../support/avatars.dart';
import '../support/chat_menu.dart' show headerMenu;
import '../support/fixtures.dart';
import '../support/machine.dart';
import '../support/machine_fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart' show setWindowSize;
import '../support/semantics.dart';
import 'menus_test.dart' show homeRowOf;

// A647: what a phone's sheet covers whole stands still behind it, as nobody
// sees it (the owner, 2026-12-22: "a laggy page behind a sheet"): a working
// agent's face and a clock that counts ask for no frame there. One that any
// part of shows moves on, and as the sheet goes down each moves again from
// the first frame that shows it.

/// Chat [number], at work, its latest [number] minutes before the machine was
/// read: the first of them stands highest on Home. Its face is its own unless
/// it has [face], whose beat every other of that face keeps too.
Chat atWork(int number, {String? face}) => Chat(
  id: ChatId(100 + number),
  name: 'Chat $number',
  project: Projects.kestrel.name,
  projectId: Projects.kestrel.id,
  palette: Projects.kestrel.palette,
  folder: '~/code/kestrel',
  state: AgentState.working,
  running: true,
  latest: 'On it.',
  latestAt: MachinePage.readAt.subtract(Duration(minutes: number)),
  seed: face ?? 'face $number',
);

/// The face on [chat]'s row on Home.
Finder faceOf(Chat chat) =>
    find.descendant(of: homeRowOf(chat.name), matching: find.byType(Avatar));

/// Which of [chats] have their faces whole under the machine's sheet, and
/// which show over it, by their names.
({List<String> under, List<String> inSight}) aroundTheSheet(
  WidgetTester tester,
  List<Chat> chats,
) {
  final top = tester.getRect(machinePanel).top;
  final under = [
    for (final chat in chats)
      if (tester.getRect(faceOf(chat)).top - Avatar.reach >= top) chat.name,
  ];
  return (
    under: under,
    inSight: [
      for (final chat in chats)
        if (!under.contains(chat.name)) chat.name,
    ],
  );
}

/// The names of those of [chats] whose faces rise or fall over [steps] of
/// the loops' clock.
Future<List<String>> movingOver(
  WidgetTester tester,
  List<Chat> chats, {
  required int steps,
}) async {
  final from = {
    for (final chat in chats) chat.name: riseOf(tester, faceOf(chat)),
  };
  final moved = <String>{};
  for (var step = 0; step < steps; step++) {
    await tester.pump(Motion.loopStep);
    for (final chat in chats) {
      if (riseOf(tester, faceOf(chat)) != from[chat.name]) moved.add(chat.name);
    }
  }
  return [
    for (final chat in chats)
      if (moved.contains(chat.name)) chat.name,
  ];
}

/// Takes the sheet's grab and draws it down by [by], in one move.
Future<TestGesture> drawDown(WidgetTester tester, double by) async {
  final finger = await tester.startGesture(
    tester.getCenter(find.byType(SheetGrab)),
  );
  // Past what a tap may move.
  await finger.moveBy(const Offset(0, 24));
  await finger.moveBy(Offset(0, by));
  await tester.pump();
  return finger;
}

void main() {
  readsSemantics();

  group('Given Home on a short phone, six chats at work,', () {
    final chats = [for (var number = 1; number <= 6; number++) atWork(number)];

    /// Home on that phone: the machine's sheet, which wants more room than it
    /// has, stands up to the gap it leaves at the top, over every chat.
    Future<void> showShort(WidgetTester tester) async {
      await showPhone(
        tester,
        FakeBackend(chats: chats, machine: MachineDrawn.pc),
      );
      setWindowSize(tester, const Size(412, 700));
      await tester.pump();
    }

    testWidgets(
      "when the machine's sheet rests over all six and a second passes, "
      'then no frame is asked for.',
      (tester) async {
        await showShort(tester);
        final before = await framesAskedOver(
          tester,
          const Duration(seconds: 1),
        );

        await openMachineSheet(tester);
        await tester.pump();
        final frames = await framesAskedOver(
          tester,
          const Duration(seconds: 1),
        );

        expect(
          (
            movedBefore: before > 0,
            under: aroundTheSheet(tester, chats).under.length,
            frames: frames,
          ),
          (movedBefore: true, under: 6, frames: 0),
        );
      },
    );

    testWidgets(
      "when the machine's sheet rests over all six and Back takes it down, "
      'then all six move.',
      (tester) async {
        await showShort(tester);
        await openMachineSheet(tester);
        await tester.pump(const Duration(seconds: 1));
        final under = aroundTheSheet(tester, chats).under.length;

        await tester.binding.handlePopRoute();
        await tester.pump();
        await tester.pump(motionLimit);
        final moved = await movingOver(tester, chats, steps: 8);

        expect(
          (under: under, moved: moved.join(', ')),
          (under: 6, moved: [for (final chat in chats) chat.name].join(', ')),
        );
      },
    );
  });

  testWidgets(
    'Given the phone on Home, ten chats at work, all of one face, '
    "when the machine's sheet rests over the lower of them for seven steps and is drawn down, "
    'then those it uncovers stand in the first frame where the first, which it never covered, does.',
    (tester) async {
      final chats = [
        for (var number = 1; number <= 10; number++)
          atWork(number, face: 'one face'),
      ];
      double rise(Chat chat) => riseOf(tester, faceOf(chat));
      await showPhone(
        tester,
        FakeBackend(chats: chats, machine: MachinePage.drawn),
      );
      await openMachineSheet(tester);
      await tester.pump(Motion.loopStep * 7);
      final covered = [
        for (final chat in chats)
          if (aroundTheSheet(tester, [chat]).under.isNotEmpty) chat,
      ];
      final first = !covered.contains(chats.first);
      final apart = covered.every((chat) => rise(chat) != rise(chats.first));

      final finger = await drawDown(tester, 200);
      final uncovered = aroundTheSheet(tester, covered).inSight;
      final behind = [
        for (final chat in covered)
          if (uncovered.contains(chat.name) && rise(chat) != rise(chats.first))
            chat.name,
      ];
      await finger.up();

      expect(
        (
          firstInSight: first,
          apart: apart,
          uncovered: uncovered.isNotEmpty,
          behind: behind.join(', '),
        ),
        (firstInSight: true, apart: true, uncovered: true, behind: ''),
      );
    },
  );

  testWidgets('Given the phone on Home, ten chats at work, '
      "when the machine's sheet rests over the lower of them, "
      'then those in sight over it move on, and those under it stand still.', (
    tester,
  ) async {
    final chats = [for (var number = 1; number <= 10; number++) atWork(number)];
    await showPhone(
      tester,
      FakeBackend(chats: chats, machine: MachinePage.drawn),
    );

    await openMachineSheet(tester);
    await tester.pump();
    final moved = await movingOver(tester, chats, steps: 8);

    final around = aroundTheSheet(tester, chats);
    expect(
      (
        both: around.under.isNotEmpty && around.inSight.isNotEmpty,
        moved: moved.join(', '),
      ),
      (both: true, moved: around.inSight.join(', ')),
    );
  });

  testWidgets(
    'Given the phone on a chat at work, its working line counting, '
    "when its menu's sheet rests over the line and three seconds pass, "
    'then the line stands at the second it was covered at, and counts on from now once the sheet goes.',
    (tester) async {
      final chat = ChatState.designPages.copyWith(
        turnSince: MachinePage.readAt.subtract(const Duration(seconds: 7)),
      );
      await showPhone(tester, FakeBackend(chats: [chat]));
      await showChat(tester, chat.id);
      String counts() => tester
          .widgetList<Text>(
            find.descendant(
              of: find.byType(LiveLine),
              matching: find.byType(Text),
            ),
          )
          .map((text) => text.data ?? text.textSpan!.toPlainText())
          .singleWhere(RegExp(r'^\d+ s$').hasMatch);

      await tester.tap(headerMenu);
      await tester.pump();
      await tester.pump(motionLimit);
      await tester.pump();
      final line = tester.getRect(find.byType(LiveLine));
      final sheet = tester.getRect(
        find
            .ancestor(
              of: find.byType(SheetGrab),
              matching: find.byType(DecoratedBox),
            )
            .first,
      );
      final covered = counts();
      await tester.pump(const Duration(seconds: 3));
      final still = counts();
      await tester.binding.handlePopRoute();
      // Back closes the sheet a moment after it's told, and nothing under it
      // asks for a frame before that.
      await tester.idle();
      await tester.pump();
      final shown = counts();

      int seconds(String said) => int.parse(said.split(' ').first);
      expect(
        (
          under: line.top >= sheet.top,
          stood: still == covered,
          caughtUp: seconds(shown) - seconds(covered) >= 3,
        ),
        (under: true, stood: true, caughtUp: true),
      );
    },
  );
}
