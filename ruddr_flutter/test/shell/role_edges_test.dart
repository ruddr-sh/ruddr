import 'dart:math' as math;

import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/role.dart';
import 'package:flutter_test/flutter_test.dart';

import 'agent_card_test.dart'
    show chooseAgent, openRoles, pickRole, roleMenu, roleValue, roleValueOf;
import 'new_chat_test.dart' as fresh;
import 'new_chat_roles_test.dart' show HeldRoles;
import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/system.dart';

void main() {
  testWidgets("Given a new chat's card open in no role, with full motion, "
      'when Reviewer is chosen from its roles, '
      'then its Role row moves to its new width before settling.', (
    tester,
  ) async {
    final backend = FakeBackend(chats: ChatState.atRest);
    await pumpApp(tester, backend: backend);
    await tapPlus(tester);
    await settle(tester);
    await openRunsOn(tester);
    await openRoles(tester);
    final before = tester.getSize(roleValue).width;

    await tester.tap(fresh.item('Reviewer'));
    await tester.pump();
    await tester.pump(midMotion);
    final moving = tester.getSize(roleValue).width;
    final remaining = await settle(tester);
    final settled = tester.getSize(roleValue).width;

    // Between the widths of Add a role and Reviewer, whichever is wider.
    expect(
      moving,
      inExclusiveRange(math.min(before, settled), math.max(before, settled)),
    );
    expect(midMotion + remaining, lessThanOrEqualTo(motionLimit));
    expect(roleValueOf(tester), 'Reviewer');
  });

  testWidgets("Given reduced motion and a new chat's card open in no role, "
      'when Reviewer is chosen from its roles, '
      'then its Role row is at its final width on the next frame.', (
    tester,
  ) async {
    setReducedMotion(tester);
    await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));
    await tapPlus(tester);
    await settle(tester);
    await openRunsOn(tester);
    await openRoles(tester);

    await tester.tap(fresh.item('Reviewer'));
    await tester.pump();
    final immediate = tester.getSize(roleValue);
    final stillMoving = moving(tester);
    await tester.pump(motionLimit);

    expect(immediate, tester.getSize(roleValue));
    expect(stillMoving, isFalse);
    expect(roleMenu, findsNothing);
  });

  testWidgets('Given a new chat whose first-message hint names its agent, '
      'when Reviewer is chosen, '
      'then the hint fades to naming its reviewer within the motion limit.', (
    tester,
  ) async {
    await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));
    await tapPlus(tester);
    await settle(tester);
    await openRunsOn(tester);
    await openRoles(tester);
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
      find.text("Your first message starts this chat's agent."),
      findsNothing,
    );
  });

  testWidgets('Given reduced motion and a new chat whose hint names its agent, '
      'when Reviewer is chosen, '
      'then the next frame names its reviewer in full.', (tester) async {
    setReducedMotion(tester);
    await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));
    await tapPlus(tester);
    await settle(tester);
    await openRunsOn(tester);
    await openRoles(tester);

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
      find.text("Your first message starts this chat's agent."),
      findsNothing,
    );
    expect(moving(tester), isFalse);
  });

  testWidgets(
    'Given a new chat with Implementer on Claude chosen and its agent switched to Codex, '
    'when Coordinator is chosen and its first message is sent, '
    'then the coordinator starts on its own Claude agent.',
    (tester) async {
      final backend = FakeBackend(chats: ChatState.atRest);
      await pumpApp(tester, backend: backend);
      await tapPlus(tester);
      await settle(tester);
      await openRunsOn(tester);
      await pickRole(tester, 'Implementer');
      await settle(tester);
      await chooseAgent(tester, 'Codex');
      await settle(tester);
      await openRoles(tester);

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
    "Given the roles on a new chat's card open on the phone while the server roles are pending, "
    'when a Codex reviewer arrives and is chosen, '
    'then the roles go down and that role and agent launch together.',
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
      await chooseNewChat(tester);
      await settle(tester);
      await openRunsOn(tester);
      await openRoles(tester);

      backend.letThrough();
      await deliver(tester);
      await settle(tester);
      await tester.tap(fresh.item('Reviewer'));
      await settle(tester);
      final closed = roleMenu.evaluate().isEmpty;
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
