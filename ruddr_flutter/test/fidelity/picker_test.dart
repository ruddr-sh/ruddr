import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/role.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/team.dart';

import '../phone/agent_sheet_test.dart' show openSheet;
import '../shell/agent_card_test.dart'
    show agentAvatar, chooseAgent, openCard, openRoles, pick, pickRole;
import '../shell/agent_card_models_test.dart' show backendOn, grokBeyondItsTabs;
import '../shell/compaction_test.dart' show restOn;
import '../shell/new_chat_runs_on_test.dart' show tapInCard;
import '../shell/new_chat_roles_test.dart' show HeldRoles;
import '../shell/team_test.dart' show withMember;
import '../support/app.dart';
import '../support/captures.dart';
import '../support/motion.dart';
import '../support/phone.dart' show setWindowSize;
import '../support/phone_screen.dart';
import '../support/fixtures.dart';
import '../support/picker_fixtures.dart';
import '../support/system.dart';

// Design page 12's states (design/picker/index.html), drawn by the app on
// the fake, light and dark, to set beside the page's.

/// Starts the app as a desktop drawing in [brightness] on [backend], and
/// opens Design pages. A new chat draws the same avatar each run.
Future<void> startDesk(
  WidgetTester tester,
  Brightness brightness,
  FakeBackend backend,
) async {
  setDesktopDrawingSize(tester);
  setSystemBrightness(tester, brightness);
  await pumpApp(
    tester,
    backend: backend,
    frame: FakeFrame(),
    clock: drawingClock(PickerPage.now),
    seeds: () => 'as56',
  );
  await showChat(tester, PickerPage.designPages.id);
}

/// At rest: nothing names the model.
Future<void> drawRest(WidgetTester tester, Brightness brightness) =>
    startDesk(tester, brightness, PickerPage.backend(PickerPage.designPages));

/// Resting on the avatar: its tip.
Future<void> drawTip(WidgetTester tester, Brightness brightness) async {
  await drawRest(tester, brightness);
  await restOn(tester, agentAvatar);
}

/// Its card open.
Future<void> drawOpen(WidgetTester tester, Brightness brightness) async {
  await drawRest(tester, brightness);
  await openCard(tester);
}

/// At work, Opus · high picked: the ring, and the tip saying what comes.
Future<void> drawWait(WidgetTester tester, Brightness brightness) async {
  await startDesk(
    tester,
    brightness,
    PickerPage.backend(
      PickerPage.working.copyWith(pick: const RunsOn('Opus', 'high')),
    ),
  );
  await restOn(tester, agentAvatar);
}

/// Opus · high picked at rest: its line, and the agent's next message.
Future<void> drawApplied(WidgetTester tester, Brightness brightness) async {
  final backend = PickerPage.backend(PickerPage.designPages);
  await startDesk(tester, brightness, backend);
  await openCard(tester);
  await pick(tester, 'high');
  await tester.sendKeyEvent(LogicalKeyboardKey.escape);
  backend.write(PickerPage.designPages.id, [
    AgentMessage(
      id: 'picker-3',
      at: DateTime(2026, 11, 12, 16, 15),
      text: 'On it: round 2 of the picker.',
    ),
  ]);
  await deliver(tester);
  await tester.pump(motionLimit);
  await tester.pump();
}

/// Design pages pushed on the phone's screen in [brightness].
Future<void> drawPhoneRest(WidgetTester tester, Brightness brightness) async {
  setSystemBrightness(tester, brightness);
  setWindowSize(tester, phoneScreen);
  await pumpApp(
    tester,
    backend: PickerPage.backend(PickerPage.designPages),
    clock: drawingClock(PickerPage.now),
  );
  await tester.tap(find.text('Design pages · kestrel'));
  await settle(tester);
}

/// Its card risen as a sheet on the phone.
Future<void> drawPhoneSheet(WidgetTester tester, Brightness brightness) async {
  await drawPhoneRest(tester, brightness);
  await openSheet(tester);
}

/// A new chat opened from Design pages, in kestrel, at rest, its card
/// standing in its chat area (picker.md, *A new chat*; A262).
Future<void> drawNew(WidgetTester tester, Brightness brightness) async {
  await drawRest(tester, brightness);
  await tapPlus(tester);
  await tester.pump(motionLimit);
  await tester.pump();
}

/// The new chat with the pointer resting on its avatar, its face dimmed
/// under ↻ and its tip saying Another face (design page 70, Over its
/// avatar).
Future<void> drawNewOver(WidgetTester tester, Brightness brightness) async {
  await drawNew(tester, brightness);
  await restOn(tester, newChatFace);
}

/// The new chat's card with Codex chosen as its agent.
Future<void> drawNewCodex(WidgetTester tester, Brightness brightness) async {
  await drawNew(tester, brightness);
  await chooseAgent(tester, 'Codex');
}

/// Design pages paused, its card open: a pick counts from its resume,
/// and a Claude launch saves no default (L446).
Future<void> drawPausedOpen(WidgetTester tester, Brightness brightness) async {
  await startDesk(
    tester,
    brightness,
    PickerPage.backend(
      PickerPage.designPages.copyWith(
        agentId: null,
        pausedAt: DateTime(2026, 11, 12, 16, 10),
      ),
    ),
  );
  await openCard(tester);
}

/// The new chat's card with Grok chosen as its agent and Grok 4.6 picked:
/// its launch saves the pick as your Grok default (L446).
Future<void> drawNewGrok(WidgetTester tester, Brightness brightness) async {
  await startDesk(
    tester,
    brightness,
    backendOn(PickerPage.designPages, const [grokBeyondItsTabs]),
  );
  await tapPlus(tester);
  await tester.pump(motionLimit);
  await tester.pump();
  await chooseAgent(tester, 'Grok');
  await tapInCard(tester, 'Grok 4.6');
}

/// Search's team strip: its implementer on terra · high with sol · high
/// waiting, its prototyper on Opus · max.
Future<void> drawStrip(WidgetTester tester, Brightness brightness) async {
  setDesktopDrawingSize(tester);
  setSystemBrightness(tester, brightness);
  final chats = withMember(
    withMember(
      TeamState.atRest,
      TeamState.implementer.copyWith(
        runsOn: const RunsOn('terra', 'high'),
        pick: const RunsOn('sol', 'high'),
      ),
    ),
    TeamState.prototyper.copyWith(runsOn: const RunsOn('Opus', 'max')),
  );
  await pumpApp(
    tester,
    backend: FakeBackend(chats: chats),
    frame: FakeFrame(),
  );
  await showChat(tester, TeamState.search.id);
  await tester.tap(find.byType(TeamButton));
  await tester.pump();
  await tester.pump(motionLimit);
  await tester.pump();
}

/// Design pages' card open with your roles coordinator, implementer and
/// reviewer in its first row (L215).
Future<void> drawRoles(WidgetTester tester, Brightness brightness) async {
  await startDesk(
    tester,
    brightness,
    PickerPage.backend(PickerPage.designPages)..roleFiles = threeRoles,
  );
  await openCard(tester);
}

/// Design pages' card open, its roles dropped down while they're read:
/// still bars where they will be (A345).
Future<void> drawRolesReading(
  WidgetTester tester,
  Brightness brightness,
) async {
  await startDesk(
    tester,
    brightness,
    HeldRoles(
      chats: [PickerPage.designPages, ...PickerPage.others],
      threads: {PickerPage.designPages.id: PickerPage.thread},
      roleFiles: threeRoles,
      clock: drawingClock(PickerPage.now),
    ),
  );
  await openCard(tester);
  await openRoles(tester);
}

/// Design pages' card open with seven roles, more than one row holds whole,
/// so that they wrap (L215).
Future<void> drawManyRoles(WidgetTester tester, Brightness brightness) async {
  await startDesk(
    tester,
    brightness,
    PickerPage.backend(PickerPage.designPages)..roleFiles = sevenRoles,
  );
  await openCard(tester);
}

/// At work, Reviewer picked in its card: the ring, and the tip saying the
/// role that comes (L215).
Future<void> drawRoleWait(WidgetTester tester, Brightness brightness) async {
  await startDesk(
    tester,
    brightness,
    PickerPage.backend(PickerPage.working)..roleFiles = threeRoles,
  );
  await openCard(tester);
  await pickRole(tester, 'Reviewer');
  await tester.sendKeyEvent(LogicalKeyboardKey.escape);
  await tester.pump();
  await tester.pump(motionLimit);
  await restOn(tester, agentAvatar);
}

/// Its card risen as a sheet on the phone, with your roles coordinator,
/// implementer and reviewer in its first row (L215).
Future<void> drawPhoneRoles(WidgetTester tester, Brightness brightness) async {
  setSystemBrightness(tester, brightness);
  setWindowSize(tester, phoneScreen);
  await pumpApp(
    tester,
    backend: PickerPage.backend(PickerPage.designPages)..roleFiles = threeRoles,
    clock: drawingClock(PickerPage.now),
  );
  await tester.tap(find.text('Design pages · kestrel'));
  await settle(tester);
  await openSheet(tester);
}

/// Your roles coordinator, implementer and reviewer.
const threeRoles = [
  Role(name: 'coordinator', agent: AgentKind.claude),
  Role(name: 'implementer', agent: AgentKind.claude),
  Role(name: 'reviewer', agent: AgentKind.codex),
];

/// Seven roles, as a team that splits its implementers has.
const sevenRoles = [
  ...threeRoles,
  Role(name: 'navigator', agent: AgentKind.claude),
  Role(name: 'app-implementer', agent: AgentKind.claude),
  Role(name: 'server-implementer', agent: AgentKind.claude),
  Role(name: 'light-implementer', agent: AgentKind.claude),
];

void main() {
  testWidgets('Given the picker at rest in the light theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await drawRest(tester, Brightness.light);

    final size = await captureWindow(tester, 'picker-rest.light');

    expect(size, desktopDrawing);
  });

  testWidgets('Given the picker at rest in the dark theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await drawRest(tester, Brightness.dark);

    final size = await captureWindow(tester, 'picker-rest.dark');

    expect(size, desktopDrawing);
  });

  testWidgets("Given the picker's tip in the light theme, "
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await drawTip(tester, Brightness.light);

    final size = await captureWindow(tester, 'picker-tip.light');

    expect(size, desktopDrawing);
  });

  testWidgets("Given the picker's tip in the dark theme, "
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await drawTip(tester, Brightness.dark);

    final size = await captureWindow(tester, 'picker-tip.dark');

    expect(size, desktopDrawing);
  });

  testWidgets("Given the picker's card in the light theme, "
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await drawOpen(tester, Brightness.light);

    final size = await captureWindow(tester, 'picker-open.light');

    expect(size, desktopDrawing);
  });

  testWidgets("Given the picker's card in the dark theme, "
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await drawOpen(tester, Brightness.dark);

    final size = await captureWindow(tester, 'picker-open.dark');

    expect(size, desktopDrawing);
  });

  testWidgets('Given a pick waiting in the light theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await drawWait(tester, Brightness.light);

    final size = await captureWindow(tester, 'picker-wait.light');

    expect(size, desktopDrawing);
  });

  testWidgets('Given a pick waiting in the dark theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await drawWait(tester, Brightness.dark);

    final size = await captureWindow(tester, 'picker-wait.dark');

    expect(size, desktopDrawing);
  });

  testWidgets('Given a pick applied in the light theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await drawApplied(tester, Brightness.light);

    final size = await captureWindow(tester, 'picker-applied.light');

    expect(size, desktopDrawing);
  });

  testWidgets('Given a pick applied in the dark theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await drawApplied(tester, Brightness.dark);

    final size = await captureWindow(tester, 'picker-applied.dark');

    expect(size, desktopDrawing);
  });

  testWidgets('Given Design pages on the phone in the light theme, '
      'when the screen is captured, '
      "then the capture is the size of the phone's screen.", (tester) async {
    await drawPhoneRest(tester, Brightness.light);

    final size = await captureWindow(tester, 'picker-phone-rest.light');

    expect(size, phoneScreen);
  });

  testWidgets('Given Design pages on the phone in the dark theme, '
      'when the screen is captured, '
      "then the capture is the size of the phone's screen.", (tester) async {
    await drawPhoneRest(tester, Brightness.dark);

    final size = await captureWindow(tester, 'picker-phone-rest.dark');

    expect(size, phoneScreen);
  });

  testWidgets("Given the agent's sheet on the phone in the light theme, "
      'when the screen is captured, '
      "then the capture is the size of the phone's screen.", (tester) async {
    await drawPhoneSheet(tester, Brightness.light);

    final size = await captureWindow(tester, 'picker-phone-sheet.light');

    expect(size, phoneScreen);
  });

  testWidgets("Given the agent's sheet on the phone in the dark theme, "
      'when the screen is captured, '
      "then the capture is the size of the phone's screen.", (tester) async {
    await drawPhoneSheet(tester, Brightness.dark);

    final size = await captureWindow(tester, 'picker-phone-sheet.dark');

    expect(size, phoneScreen);
  });

  testWidgets("Given a new chat at rest in the light theme, "
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await drawNew(tester, Brightness.light);

    final size = await captureWindow(tester, 'picker-new.light');

    expect(size, desktopDrawing);
  });

  testWidgets("Given a new chat at rest in the dark theme, "
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await drawNew(tester, Brightness.dark);

    final size = await captureWindow(tester, 'picker-new.dark');

    expect(size, desktopDrawing);
  });

  testWidgets(
    "Given a new chat with the pointer on its avatar in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await drawNewOver(tester, Brightness.light);

      final size = await captureWindow(tester, 'picker-newover.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given a new chat with the pointer on its avatar in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await drawNewOver(tester, Brightness.dark);

      final size = await captureWindow(tester, 'picker-newover.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets("Given a new chat's card on Codex in the light theme, "
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await drawNewCodex(tester, Brightness.light);

    final size = await captureWindow(tester, 'picker-newcodex.light');

    expect(size, desktopDrawing);
  });

  testWidgets("Given a new chat's card on Codex in the dark theme, "
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await drawNewCodex(tester, Brightness.dark);

    final size = await captureWindow(tester, 'picker-newcodex.dark');

    expect(size, desktopDrawing);
  });

  testWidgets("Given the team strip's models in the light theme, "
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await drawStrip(tester, Brightness.light);

    final size = await captureWindow(tester, 'picker-strip.light');

    expect(size, desktopDrawing);
  });

  testWidgets("Given the team strip's models in the dark theme, "
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await drawStrip(tester, Brightness.dark);

    final size = await captureWindow(tester, 'picker-strip.dark');

    expect(size, desktopDrawing);
  });

  testWidgets("Given the picker's card with your roles in the light theme, "
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await drawRoles(tester, Brightness.light);

    final size = await captureWindow(tester, 'picker-roles.light');

    expect(size, desktopDrawing);
  });

  testWidgets("Given the picker's card with your roles in the dark theme, "
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await drawRoles(tester, Brightness.dark);

    final size = await captureWindow(tester, 'picker-roles.dark');

    expect(size, desktopDrawing);
  });

  testWidgets(
    "Given the picker's roles dropped down while they're read in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await drawRolesReading(tester, Brightness.light);

      final size = await captureWindow(tester, 'picker-roles-reading.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given the picker's roles dropped down while they're read in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await drawRolesReading(tester, Brightness.dark);

      final size = await captureWindow(tester, 'picker-roles-reading.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets("Given the picker's card with seven roles in the light theme, "
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await drawManyRoles(tester, Brightness.light);

    final size = await captureWindow(tester, 'picker-roles-many.light');

    expect(size, desktopDrawing);
  });

  testWidgets("Given the picker's card with seven roles in the dark theme, "
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await drawManyRoles(tester, Brightness.dark);

    final size = await captureWindow(tester, 'picker-roles-many.dark');

    expect(size, desktopDrawing);
  });

  testWidgets("Given a role waiting in the light theme, "
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await drawRoleWait(tester, Brightness.light);

    final size = await captureWindow(tester, 'picker-role-wait.light');

    expect(size, desktopDrawing);
  });

  testWidgets("Given a role waiting in the dark theme, "
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await drawRoleWait(tester, Brightness.dark);

    final size = await captureWindow(tester, 'picker-role-wait.dark');

    expect(size, desktopDrawing);
  });

  testWidgets(
    "Given the agent's sheet with your roles on the phone in the light theme, "
    'when the window is captured, '
    "then the capture is the size of the phone's screen.",
    (tester) async {
      await drawPhoneRoles(tester, Brightness.light);

      final size = await captureWindow(tester, 'picker-phone-roles.light');

      expect(size, phoneScreen);
    },
  );

  testWidgets(
    "Given the agent's sheet with your roles on the phone in the dark theme, "
    'when the window is captured, '
    "then the capture is the size of the phone's screen.",
    (tester) async {
      await drawPhoneRoles(tester, Brightness.dark);

      final size = await captureWindow(tester, 'picker-phone-roles.dark');

      expect(size, phoneScreen);
    },
  );

  testWidgets("Given the picker's card of a paused chat in the light theme, "
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await drawPausedOpen(tester, Brightness.light);

    final size = await captureWindow(tester, 'picker-paused-open.light');

    expect(size, desktopDrawing);
  });

  testWidgets("Given the picker's card of a paused chat in the dark theme, "
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await drawPausedOpen(tester, Brightness.dark);

    final size = await captureWindow(tester, 'picker-paused-open.dark');

    expect(size, desktopDrawing);
  });

  testWidgets(
    "Given a new chat's card on Grok, Grok 4.6 picked, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await drawNewGrok(tester, Brightness.light);

      final size = await captureWindow(tester, 'picker-new-grok.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given a new chat's card on Grok, Grok 4.6 picked, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await drawNewGrok(tester, Brightness.dark);

      final size = await captureWindow(tester, 'picker-new-grok.dark');

      expect(size, desktopDrawing);
    },
  );
}
