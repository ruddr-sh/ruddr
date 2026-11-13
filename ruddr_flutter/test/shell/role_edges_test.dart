import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/role.dart';
import 'package:ruddr_flutter/src/widgets/chips.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';
import 'package:ruddr_flutter/src/widgets/popover.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'new_chat_test.dart' as fresh;
import 'new_chat_roles_test.dart' show HeldRoles;
import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/system.dart';

void main() {
  testWidgets(
    'Given a server role whose valid name is thirty-two wide letters, '
    'when it is chosen in the phone sheet, '
    'then the header fits and both chips remain reachable.',
    (tester) async {
      setPhoneDrawingSize(tester);
      const name = 'wwwwwwwwwwwwwwwwwwwwwwwwwwwwwwww';
      final backend = FakeBackend(
        chats: ChatState.atRest,
        roleFiles: const [
          Role(name: Role.coordinator, agent: AgentKind.claude),
          Role(name: name, agent: AgentKind.codex),
        ],
      );
      await pumpApp(tester, backend: backend);
      await tester.tap(findGlyph(Glyphs.plus));
      await settle(tester);
      await tester.tap(fresh.chip('Coordinator'));
      await settle(tester);

      await tester.tap(fresh.item(Role.labelOf(name)));
      await settle(tester);
      final exception = tester.takeException();
      final chips = tester
          .getRect(find.byType(HeaderChip).first)
          .expandToInclude(tester.getRect(find.byType(HeaderChip).last));

      expect(exception, isNull);
      expect(chips.left, greaterThanOrEqualTo(0));
      expect(chips.right, lessThanOrEqualTo(phoneDrawing.width));
      expect(fresh.chip('pebble_sync').hitTestable(), findsOneWidget);
      expect(fresh.chip(Role.labelOf(name)).hitTestable(), findsOneWidget);
    },
  );

  testWidgets('Given Coordinator in a new chat header with full motion, '
      'when Reviewer is chosen, '
      'then the chip moves to its new width before settling.', (tester) async {
    final backend = FakeBackend(chats: ChatState.atRest);
    await pumpApp(tester, backend: backend);
    await tapPlus(tester);
    await settle(tester);
    await tester.tap(fresh.chip('Coordinator'));
    await settle(tester);

    final before = tester.getSize(fresh.chip('Coordinator')).width;

    await tester.tap(fresh.item('Reviewer'));
    await tester.pump();
    await tester.pump(midMotion);
    final moving = tester.getSize(fresh.chip('Reviewer')).width;
    final remaining = await settle(tester);
    final settled = tester.getSize(fresh.chip('Reviewer')).width;

    expect(moving, inExclusiveRange(settled, before));
    expect(midMotion + remaining, lessThanOrEqualTo(motionLimit));
    expect(fresh.chip('Reviewer'), findsOneWidget);
    expect(find.byType(MenuPanel), findsNothing);
  });

  testWidgets('Given reduced motion and Coordinator in a new chat header, '
      'when Reviewer is chosen, '
      'then its chip is at its final width on the next frame.', (tester) async {
    setReducedMotion(tester);
    await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));
    await tapPlus(tester);
    await settle(tester);
    await tester.tap(fresh.chip('Coordinator'));
    await settle(tester);

    await tester.tap(fresh.item('Reviewer'));
    await tester.pump();
    final immediate = tester.getSize(fresh.chip('Reviewer'));
    final moving = tester.hasRunningAnimations;
    await tester.pump(motionLimit);

    expect(immediate, tester.getSize(fresh.chip('Reviewer')));
    expect(moving, isFalse);
    expect(find.byType(MenuPanel), findsNothing);
  });

  testWidgets(
    'Given a new chat whose first-message hint names its coordinator, '
    'when Reviewer is chosen, '
    'then the hint fades to naming its reviewer within the motion limit.',
    (tester) async {
      await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));
      await tapPlus(tester);
      await settle(tester);
      await tester.tap(fresh.chip('Coordinator'));
      await settle(tester);
      final reviewer = find.text(
        "Your first message starts this chat's reviewer.",
      );

      await tester.tap(fresh.item('Reviewer'));
      await tester.pump();
      await tester.pump(midMotion);
      final passing = opacityOf(tester, reviewer);
      final remaining = await settle(tester);
      final resting = opacityOf(tester, reviewer);

      expect(passing, inExclusiveRange(0, resting));
      expect(resting, 1);
      expect(midMotion + remaining, lessThanOrEqualTo(motionLimit));
      expect(
        find.text("Your first message starts this chat's coordinator."),
        findsNothing,
      );
    },
  );

  testWidgets(
    'Given reduced motion and a new chat whose hint names its coordinator, '
    'when Reviewer is chosen, '
    'then the next frame names its reviewer in full.',
    (tester) async {
      setReducedMotion(tester);
      await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));
      await tapPlus(tester);
      await settle(tester);
      await tester.tap(fresh.chip('Coordinator'));
      await settle(tester);

      await tester.tap(fresh.item('Reviewer'));
      await tester.pump();

      expect(
        opacityOf(
          tester,
          find.text("Your first message starts this chat's reviewer."),
        ),
        1,
      );
      expect(
        find.text("Your first message starts this chat's coordinator."),
        findsNothing,
      );
      expect(tester.hasRunningAnimations, isFalse);
    },
  );

  testWidgets(
    'Given a new chat with Implementer on Claude chosen and Runs on switched to Codex, '
    'when Coordinator is chosen and its first message is sent, '
    'then the coordinator starts on its own Claude agent.',
    (tester) async {
      final backend = FakeBackend(chats: ChatState.atRest);
      await pumpApp(tester, backend: backend);
      await tapPlus(tester);
      await settle(tester);
      await tester.tap(fresh.chip('Coordinator'));
      await settle(tester);
      await tester.tap(fresh.item('Implementer'));
      await settle(tester);
      await tester.tap(runsOnChip);
      await settle(tester);
      await tester.tap(find.text('Codex'));
      await settle(tester);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await settle(tester);
      await tester.tap(fresh.chip('Implementer'));
      await settle(tester);

      await tester.tap(fresh.item('Coordinator'));
      await settle(tester);
      await fresh.sendFromComposer(tester, 'Coordinate the change.');
      await deliver(tester);

      expect(backend.launched.map((launch) => (launch.$1, launch.$5)), [
        (AgentKind.claude, 'coordinator'),
      ]);
    },
  );

  testWidgets(
    'Given the phone role sheet open while the server roles are pending, '
    'when a Codex reviewer arrives and is chosen, '
    'then the sheet closes and that role and agent launch together.',
    (tester) async {
      setPhoneDrawingSize(tester);
      final backend = HeldRoles(
        chats: ChatState.atRest,
        roleFiles: const [
          Role(name: Role.coordinator, agent: AgentKind.claude),
          Role(name: 'reviewer', agent: AgentKind.codex),
        ],
      );
      await pumpApp(tester, backend: backend);
      await tester.tap(findGlyph(Glyphs.plus));
      await settle(tester);
      await tester.tap(fresh.chip('Coordinator'));
      await settle(tester);

      backend.letThrough();
      await deliver(tester);
      await settle(tester);
      await tester.tap(fresh.item('Reviewer'));
      await settle(tester);
      final closed = find.byType(MenuPanel).evaluate().isEmpty;
      await tester.enterText(fresh.field, 'Review the change.');
      await tester.pump();
      await ctrlEnter(tester);
      await deliver(tester);

      expect(closed, isTrue);
      expect(backend.launched.map((launch) => (launch.$1, launch.$5)), [
        (AgentKind.codex, 'reviewer'),
      ]);
    },
  );
}
