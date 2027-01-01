import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/material.dart';
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/shell/chat_list.dart';
import 'package:ruddr_flutter/src/theme/motion.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/decision_fixtures.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/page_fixtures.dart';
import '../support/phone.dart';
import '../support/phone_decision.dart';
import '../support/system.dart';

// Round 2 of design page 2's list (design/decisions/round2.html, rlist and
// mhome): Needs you a row per chat, Design pages' card as the mouse rests
// on its row, Search's row dotted as its agent opened a question on its
// page, Not blocking per chat, and the chat list's dots for news that needs
// you. Larch's page and its questions are made up.

/// Search's page, made up: Empty states, opened at 14:29.
final emptyStates = AgentPage(
  id: const PageId(40),
  project: Projects.larch.id,
  topic: 'empty-states',
  chat: ChatState.search.id,
  file: 'design/empty-states/index.html',
  latestVersion: 1,
  openedAt: DateTime(2026, 11, 6, 14, 29),
);

/// Question [id] of Search's page, [code], opened at [at].
Decision emptyStatesQuestion(int id, String code, DateTime at) => Decision(
  id: DecisionId(id),
  project: Projects.larch.id,
  topic: 'empty-states',
  code: code,
  chat: ChatState.search.id,
  state: DecisionState.waiting,
  kind: DecisionKind.one,
  latestVersion: 1,
  openedAt: at,
  pageAt: '#d-empty',
  pageOn: '#$code',
);

final e1 = emptyStatesQuestion(41, 'e1', DateTime(2026, 11, 6, 14, 29));
final e2 = emptyStatesQuestion(42, 'e2', DateTime(2026, 11, 6, 14, 29));

/// Design pages' P10, opened at 9:31, five hours before the drawing.
final p10 = Decision(
  id: DecisionsPage.p10.id,
  project: DecisionsPage.p10.project,
  topic: DecisionsPage.p10.topic,
  code: DecisionsPage.p10.code,
  chat: DecisionsPage.p10.chat,
  state: DecisionState.waiting,
  kind: DecisionKind.one,
  latestVersion: 1,
  openedAt: DateTime(2026, 11, 6, 9, 31),
);

/// Design pages' P8, opened at 14:21, ten minutes before the drawing.
final p8 = Decision(
  id: DecisionsPage.p8.id,
  project: DecisionsPage.p8.project,
  topic: DecisionsPage.p8.topic,
  code: DecisionsPage.p8.code,
  chat: DecisionsPage.p8.chat,
  state: DecisionState.waiting,
  kind: DecisionKind.one,
  latestVersion: 1,
  openedAt: DateTime(2026, 11, 6, 14, 21),
);

/// The list's decisions: Design pages' P10, the decisions page's P9 and
/// P10, and P8; Brief's P3; Search's page's E1 and, once its agent opened
/// it, E2; and Observações's question and screen check, which go on without
/// you.
List<Decision> listDecisions({required bool e2Opened}) => [
  p10,
  PagesPage.p9,
  PagesPage.p10,
  p8,
  DecisionsPage.p3,
  e1,
  if (e2Opened) e2,
  DecisionsPage.observacoesQuestion,
  DecisionsPage.screenCheck,
];

/// The card state's chats, Brief seen at 14:00, after P3 came, and Triage
/// seen at 14:00 and answering a message of yours at 14:22.
final listChats = [
  for (final chat in DecisionsPage.chats)
    switch (chat.id) {
      final id when id == DecisionsPage.brief.id => chat.copyWith(
        seenAt: DateTime(2026, 11, 6, 14),
      ),
      final id when id == ChatState.triage.id => chat.copyWith(
        seenAt: DateTime(2026, 11, 6, 14),
        answeredAt: DateTime(2026, 11, 6, 14, 22),
      ),
      _ => chat,
    },
];

/// The list's backend, before Search's agent opened E2.
FakeBackend listBackend() =>
    PagesPage.backend(
        row: PagesPage.page.copyWith(latestVersion: 2, seenVersion: 2),
        view: PagesPage.v2,
      )
      ..chats = listChats
      ..agentPages = [PagesPage.page.copyWith(latestVersion: 2), emptyStates]
      ..decisions = listDecisions(e2Opened: false)
      ..tellView(
        e1.id,
        const DecisionView(
          version: 1,
          blocks: [DecisionBlock(id: 'q', text: 'What shows with no results?')],
        ),
      )
      ..tellView(
        e2.id,
        const DecisionView(
          version: 1,
          blocks: [DecisionBlock(id: 'q', text: 'What shows offline?')],
        ),
      );

/// Search's agent opens E2 on its page, and the list shows it.
Future<void> searchOpensE2(WidgetTester tester, FakeBackend backend) async {
  backend.decisions = listDecisions(e2Opened: true);
  await readDecisions(tester);
  await settle(tester);
}

/// rlist in [brightness]: Contagens open, and the mouse resting on
/// Design pages' row, its card beside it.
Future<void> drawList(WidgetTester tester, Brightness brightness) async {
  setSystemBrightness(tester, brightness);
  setDesktopDrawingSize(tester);
  final backend = listBackend();
  await pumpApp(tester, backend: backend);
  await readDecisions(tester);
  await showChat(tester, ChatState.contagens.id);
  await searchOpensE2(tester, backend);
  final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
  addTearDown(mouse.removePointer);
  await mouse.addPointer(location: Offset.zero);
  await mouse.moveTo(
    tester.getCenter(
      find.ancestor(
        of: find.text('Design pages · kestrel'),
        matching: find.byType(ChatRow),
      ),
    ),
  );
  await tester.pump(Motion.hoverDelay);
  await settle(tester);
}

/// mhome in [brightness]: Home on the phone.
Future<void> drawHome(WidgetTester tester, Brightness brightness) async {
  setSystemBrightness(tester, brightness);
  final backend = listBackend();
  await showHome(tester, backend);
  await searchOpensE2(tester, backend);
}

void main() {
  testWidgets('Given the round 2 list drawing in the light theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await drawList(tester, Brightness.light);

    final size = await captureWindow(tester, 'decisions-r2-list.light');

    expect(size, desktopDrawing);
  });

  testWidgets('Given the round 2 list drawing in the dark theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await drawList(tester, Brightness.dark);

    final size = await captureWindow(tester, 'decisions-r2-list.dark');

    expect(size, desktopDrawing);
  });

  testWidgets("Given the round 2 phone's Needs you drawing in the light theme, "
      'when the screen is captured, '
      "then the capture is the size of the phone's drawing.", (tester) async {
    await drawHome(tester, Brightness.light);

    final size = await captureWindow(tester, 'phone-decisions-r2-home.light');

    expect(size, phoneDrawing);
  });

  testWidgets("Given the round 2 phone's Needs you drawing in the dark theme, "
      'when the screen is captured, '
      "then the capture is the size of the phone's drawing.", (tester) async {
    await drawHome(tester, Brightness.dark);

    final size = await captureWindow(tester, 'phone-decisions-r2-home.dark');

    expect(size, phoneDrawing);
  });
}
