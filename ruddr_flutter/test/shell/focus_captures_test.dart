import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/material.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/theme/motion.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/focus.dart';
import '../support/motion.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/phone.dart';
import '../support/phone_decision.dart';
import '../support/system.dart';

// Captures of what waits riding on each chat's row, and of Chats' Focus
// lens (design page 42, needs-you/p2 E: `#list-a`, `#list-ah` and
// `#list-e`), for the coordinator to hold to the page's drawing: Design
// pages with P8 and the decisions page's two questions, Brief's and
// Search's questions, Retry fix's Allow?, Observações' two decisions going
// on without you, Triage working, Contagens with news, and Home
// archived.

/// A time on the page's day, 6 November 2026.
DateTime _at(int hour, int minute) => DateTime(2026, 11, 6, hour, minute);

/// The chats and what waits on them, as the captures draw them.
FakeBackend _waiting() {
  final backend = PagesPage.backend(
    row: PagesPage.page.copyWith(latestVersion: 2, seenVersion: 2),
    view: PagesPage.v2,
    questions: [PagesPage.p10, PagesPage.p9],
  );
  backend.chats = [
    for (final chat in backend.chats)
      if (chat.id == ChatState.triage.id)
        chat.copyWith(state: AgentState.working)
      else if (chat.id == ChatState.contagens.id)
        chat.copyWith(
          machineAtWork: false,
          forYouAt: _at(14, 5),
          seenAt: _at(13, 0),
        )
      else if (chat.id == ChatState.home.id)
        chat.copyWith(archivedAt: _at(9, 0))
      else
        chat,
  ];
  return backend;
}

/// Starts the desktop at the drawing's size in [brightness], on [_waiting].
Future<void> _showDesktop(WidgetTester tester, Brightness brightness) async {
  setSystemBrightness(tester, brightness);
  await startWithPage(tester, _waiting(), FakePageWeb(), frame: FakeFrame());
  await tester.pump(motionLimit);
}

/// Starts the phone at its drawing's size in [brightness], on [_waiting].
Future<void> _showPhone(WidgetTester tester, Brightness brightness) async {
  setSystemBrightness(tester, brightness);
  await showHome(tester, _waiting());
}

void main() {
  testWidgets(
    'Given what waits on five chats, Triage working, Contagens with news and the light theme, '
    'when the desktop lists All and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await _showDesktop(tester, Brightness.light);

      final size = await captureWindow(tester, 'focus-all.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given what waits on five chats, Triage working, Contagens with news and the dark theme, '
    'when the desktop lists All and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await _showDesktop(tester, Brightness.dark);

      final size = await captureWindow(tester, 'focus-all.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given what waits on five chats, Triage working, Contagens with news and the light theme, '
    'when the desktop lists Focus and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await _showDesktop(tester, Brightness.light);
      await lookThrough(tester, 'Focus');

      final size = await captureWindow(tester, 'focus-focus.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given what waits on five chats, Triage working, Contagens with news and the dark theme, '
    'when the desktop lists Focus and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await _showDesktop(tester, Brightness.dark);
      await lookThrough(tester, 'Focus');

      final size = await captureWindow(tester, 'focus-focus.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given what waits on five chats, Triage working, Contagens with news and the light theme, '
    "when the pointer rests on Design pages' row and the window is captured, "
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await _showDesktop(tester, Brightness.light);
      final mouse = await mouseIn(tester);
      await mouse.moveTo(tester.getCenter(chatRowOf('Design pages')));
      await tester.pump(Motion.hoverDelay);
      await tester.pump(motionLimit);

      final size = await captureWindow(tester, 'focus-card.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given what waits on five chats, Triage working, Contagens with news and the dark theme, '
    "when the pointer rests on Design pages' row and the window is captured, "
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await _showDesktop(tester, Brightness.dark);
      final mouse = await mouseIn(tester);
      await mouse.moveTo(tester.getCenter(chatRowOf('Design pages')));
      await tester.pump(Motion.hoverDelay);
      await tester.pump(motionLimit);

      final size = await captureWindow(tester, 'focus-card.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given what waits on five chats, Triage working, Contagens with news and the light theme, '
    "when the phone's Home lists All and the window is captured, "
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      await _showPhone(tester, Brightness.light);

      final size = await captureWindow(tester, 'phone-focus-all.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    'Given what waits on five chats, Triage working, Contagens with news and the dark theme, '
    "when the phone's Home lists All and the window is captured, "
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      await _showPhone(tester, Brightness.dark);

      final size = await captureWindow(tester, 'phone-focus-all.dark');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    'Given what waits on five chats, Triage working, Contagens with news and the light theme, '
    "when the phone's Home lists Focus and the window is captured, "
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      await _showPhone(tester, Brightness.light);
      await lookThrough(tester, 'Focus');

      final size = await captureWindow(tester, 'phone-focus-focus.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    'Given what waits on five chats, Triage working, Contagens with news and the dark theme, '
    "when the phone's Home lists Focus and the window is captured, "
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      await _showPhone(tester, Brightness.dark);
      await lookThrough(tester, 'Focus');

      final size = await captureWindow(tester, 'phone-focus-focus.dark');

      expect(size, phoneDrawing);
    },
  );
}
