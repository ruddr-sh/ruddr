import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/material.dart';
import 'package:ruddr_flutter/src/model/goals.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/composer.dart';
import 'package:ruddr_flutter/src/widgets/zoom.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/goals.dart';
import '../support/motion.dart';
import '../support/pause_all.dart';
import '../support/phone.dart';
import '../support/system.dart';

// Captures of a chat's goal and its loop (A368; design page 96), for the
// coordinator to hold to the page's states: the box's ◎ open, a goal's
// words on its chip, its strip as Claude checks it, met, a loop, and each
// agent's strip as it stands; on the phone, the strip on its box.

/// Your goal, as Search's thread draws it once you set it at 14:30, the
/// first turn it drove, and Claude's check of it, not met.
final _checking = <ThreadItem>[
  YourMessage(
    id: 'goal',
    at: goalAt(14, 30),
    text:
        'Capture B with no search history, at both widths, in light and '
        'dark.',
    goal: const GoalLine(step: GoalStep.started),
  ),
  ToolCall(
    id: 'light',
    at: goalAt(14, 31),
    name: 'Bash',
    summary: 'Capture B, light, at both widths',
  ),
  Notice(
    id: 'not-met',
    at: goalAt(14, 32),
    text: "B in dark isn't captured",
    goal: const GoalLine(
      step: GoalStep.notMet,
      reason: "B in dark isn't captured",
    ),
  ),
];

/// Codex's goal and Grok's, as page 96's strips draw them.
const _importer = "Make the importer's tests pass on main";

/// Search's goal, as page 96's strips draw Claude's.
const _words =
    'Capture B with no search history, at both widths, in light and dark';

/// The goal as it stands after one check.
const _checked = ChatGoal(
  objective:
      'Capture B with no search history, at both widths, in light and dark',
  state: GoalState.checking,
  checks: 1,
  actions: [GoalAction.clear],
);

/// The goal met at 14:34, after its second turn.
final _met = <ThreadItem>[
  ..._checking,
  ToolCall(
    id: 'dark',
    at: goalAt(14, 33),
    name: 'Bash',
    summary: 'Capture B, dark, at both widths',
  ),
  AgentMessage(
    id: 'done',
    at: goalAt(14, 34),
    text:
        'B is captured with no search history: both widths, light and dark, '
        'four images in captures/b-empty.',
  ),
  Notice(
    id: 'met',
    at: goalAt(14, 34),
    text: 'Goal met',
    goal: const GoalLine(
      step: GoalStep.met,
      checks: 2,
      durationMs: 4 * 60 * 1000,
      tokens: 18000,
    ),
  ),
];

/// Your loop, every 5 minutes, set at 14:30, and its firing at 14:35.
final _looping = <ThreadItem>[
  YourMessage(
    id: 'loop',
    at: goalAt(14, 30),
    text: 'Check the nightly build and say what broke.',
    goal: const GoalLine(step: GoalStep.started, loop: true, everySeconds: 300),
  ),
  Notice(
    id: 'fired',
    at: goalAt(14, 35),
    text: 'Check the nightly build and say what broke',
    goal: const GoalLine(step: GoalStep.fired, loop: true),
  ),
  AgentMessage(
    id: 'passed',
    at: goalAt(14, 35),
    text: 'The nightly build passed: 412 tests, none failed.',
  ),
];

/// The loop as it stands, its next firing at 14:40.
final _loop = ChatLoop(
  prompt: 'Check the nightly build and say what broke',
  since: goalAt(14, 30),
  everySeconds: 300,
  nextAt: goalAt(14, 40),
);

/// Starts the app on the desktop on [backend], with Search open, at the
/// page's 14:36.
Future<void> showDesktop(WidgetTester tester, FakeBackend backend) async {
  setDesktopDrawingSize(tester);
  await pumpApp(
    tester,
    backend: backend,
    frame: FakeFrame(),
    clock: drawingClock(goalAt(14, 36)),
  );
  await deliver(tester);
  await showChat(tester, ChatState.search.id);
}

/// Starts the app on the phone on [backend], with Search open, at the
/// page's 14:36.
Future<void> showPhone(WidgetTester tester, FakeBackend backend) async {
  setPhoneDrawingSize(tester);
  await pumpApp(tester, backend: backend, clock: drawingClock(goalAt(14, 36)));
  await deliver(tester);
  await showChat(tester, ChatState.search.id);
}

/// The strip on Search's box standing for [goal] or [loop], at the drawing's
/// size, captured as [name].
Future<Size> captureStrip(
  WidgetTester tester,
  String name, {
  ChatGoal? goal,
  ChatLoop? loop,
}) async {
  final backend = searchWith(const [])
    ..setGoal(ChatState.search.id, goal: goal, loop: loop);
  await showDesktop(tester, backend);
  return captureElement(tester, find.byType(MessageBox), name);
}

void main() {
  testWidgets('Given Search at rest, in the light theme, '
      "when the box's ◎ is clicked, and the window captured, "
      'then the capture is the size of a desktop drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.light);
    await showDesktop(tester, searchWith(const []));

    await tester.tap(goalButton, kind: PointerDeviceKind.mouse);
    await opens(tester);
    final size = await captureWindow(tester, 'goal-pick.light');

    expect(size, desktopDrawing);
  });

  testWidgets('Given Search at rest, in the dark theme, '
      "when the box's ◎ is clicked, and the window captured, "
      'then the capture is the size of a desktop drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.dark);
    await showDesktop(tester, searchWith(const []));

    await tester.tap(goalButton, kind: PointerDeviceKind.mouse);
    await opens(tester);
    final size = await captureWindow(tester, 'goal-pick.dark');

    expect(size, desktopDrawing);
  });

  testWidgets('Given Search at rest, in the light theme, '
      "when Run on a loop is picked from the box's ◎, and the window captured, "
      'then the capture is the size of a desktop drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.light);
    await showDesktop(tester, searchWith(const []));

    await tester.tap(goalButton, kind: PointerDeviceKind.mouse);
    await opens(tester);
    await tester.tap(find.text('Run on a loop'), kind: PointerDeviceKind.mouse);
    await opens(tester);
    final size = await captureWindow(tester, 'goal-intervals.light');

    expect(size, desktopDrawing);
  });

  testWidgets('Given Search at rest, in the dark theme, '
      "when Run on a loop is picked from the box's ◎, and the window captured, "
      'then the capture is the size of a desktop drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.dark);
    await showDesktop(tester, searchWith(const []));

    await tester.tap(goalButton, kind: PointerDeviceKind.mouse);
    await opens(tester);
    await tester.tap(find.text('Run on a loop'), kind: PointerDeviceKind.mouse);
    await opens(tester);
    final size = await captureWindow(tester, 'goal-intervals.dark');

    expect(size, desktopDrawing);
  });

  testWidgets('Given Search at rest, in the light theme, '
      "when Set a goal is picked from the box's ◎, its words written, and the window captured, "
      'then the capture is the size of a desktop drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.light);
    await showDesktop(tester, searchWith(const []));

    await tester.tap(goalButton, kind: PointerDeviceKind.mouse);
    await opens(tester);
    await tester.tap(find.text('Set a goal'), kind: PointerDeviceKind.mouse);
    await opens(tester);
    await writeInComposer(
      tester,
      'Capture B with no search history, at both widths, in light and '
      'dark.',
    );
    await settle(tester);
    final size = await captureWindow(tester, 'goal-words.light');

    expect(size, desktopDrawing);
  });

  testWidgets('Given Search at rest, in the dark theme, '
      "when Set a goal is picked from the box's ◎, its words written, and the window captured, "
      'then the capture is the size of a desktop drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.dark);
    await showDesktop(tester, searchWith(const []));

    await tester.tap(goalButton, kind: PointerDeviceKind.mouse);
    await opens(tester);
    await tester.tap(find.text('Set a goal'), kind: PointerDeviceKind.mouse);
    await opens(tester);
    await writeInComposer(
      tester,
      'Capture B with no search history, at both widths, in light and '
      'dark.',
    );
    await settle(tester);
    final size = await captureWindow(tester, 'goal-words.dark');

    expect(size, desktopDrawing);
  });

  testWidgets(
    "Given Search's goal as Claude checked it once, not met, its thread's lines of it, in the light theme, "
    'when the window is captured with Search open, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showDesktop(
        tester,
        searchWith(_checking)..setGoal(ChatState.search.id, goal: _checked),
      );

      final size = await captureWindow(tester, 'goal-checking.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given Search's goal as Claude checked it once, not met, its thread's lines of it, in the dark theme, "
    'when the window is captured with Search open, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showDesktop(
        tester,
        searchWith(_checking)..setGoal(ChatState.search.id, goal: _checked),
      );

      final size = await captureWindow(tester, 'goal-checking.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given Search's goal met, its thread's lines of it, in the light theme, "
    'when the window is captured with Search open, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showDesktop(tester, searchWith(_met));

      final size = await captureWindow(tester, 'goal-met.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given Search's goal met, its thread's lines of it, in the dark theme, "
    'when the window is captured with Search open, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showDesktop(tester, searchWith(_met));

      final size = await captureWindow(tester, 'goal-met.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given Search's loop every 5 minutes, fired once, its thread's lines of it, in the light theme, "
    'when the window is captured with Search open, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showDesktop(
        tester,
        searchWith(_looping)..setGoal(ChatState.search.id, loop: _loop),
      );

      final size = await captureWindow(tester, 'goal-loop.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given Search's loop every 5 minutes, fired once, its thread's lines of it, in the dark theme, "
    'when the window is captured with Search open, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showDesktop(
        tester,
        searchWith(_looping)..setGoal(ChatState.search.id, loop: _loop),
      );

      final size = await captureWindow(tester, 'goal-loop.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given Search's goal as Claude sets it, before its first check, in the light theme, "
    "when Search's box is captured, "
    "then the capture is as wide as the box, at the window's zoom.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);

      final size = await captureStrip(
        tester,
        'goal-strip-claude-set.light',
        goal: const ChatGoal(
          objective: _words,
          state: GoalState.unchecked,
          actions: [GoalAction.clear],
        ),
      );

      expect(
        size.width,
        closeTo(
          tester.getSize(find.byType(MessageBox)).width *
              Zoom.factorOf(tester.element(find.byType(MessageBox))),
          1,
        ),
      );
    },
  );

  testWidgets(
    "Given Search's goal as Claude sets it, before its first check, in the dark theme, "
    "when Search's box is captured, "
    "then the capture is as wide as the box, at the window's zoom.",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);

      final size = await captureStrip(
        tester,
        'goal-strip-claude-set.dark',
        goal: const ChatGoal(
          objective: _words,
          state: GoalState.unchecked,
          actions: [GoalAction.clear],
        ),
      );

      expect(
        size.width,
        closeTo(
          tester.getSize(find.byType(MessageBox)).width *
              Zoom.factorOf(tester.element(find.byType(MessageBox))),
          1,
        ),
      );
    },
  );

  testWidgets(
    "Given Search's goal as Claude checked it twice, not met, in the light theme, "
    "when Search's box is captured, "
    "then the capture is as wide as the box, at the window's zoom.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);

      final size = await captureStrip(
        tester,
        'goal-strip-claude-checking.light',
        goal: const ChatGoal(
          objective: _words,
          state: GoalState.checking,
          checks: 2,
          actions: [GoalAction.clear],
        ),
      );

      expect(
        size.width,
        closeTo(
          tester.getSize(find.byType(MessageBox)).width *
              Zoom.factorOf(tester.element(find.byType(MessageBox))),
          1,
        ),
      );
    },
  );

  testWidgets(
    "Given Search's goal as Claude checked it twice, not met, in the dark theme, "
    "when Search's box is captured, "
    "then the capture is as wide as the box, at the window's zoom.",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);

      final size = await captureStrip(
        tester,
        'goal-strip-claude-checking.dark',
        goal: const ChatGoal(
          objective: _words,
          state: GoalState.checking,
          checks: 2,
          actions: [GoalAction.clear],
        ),
      );

      expect(
        size.width,
        closeTo(
          tester.getSize(find.byType(MessageBox)).width *
              Zoom.factorOf(tester.element(find.byType(MessageBox))),
          1,
        ),
      );
    },
  );

  testWidgets(
    "Given Search's goal as Claude holds it after a resume, waiting for your message, in the light theme, "
    "when Search's box is captured, "
    "then the capture is as wide as the box, at the window's zoom.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);

      final size = await captureStrip(
        tester,
        'goal-strip-claude-waiting.light',
        goal: const ChatGoal(
          objective: _words,
          state: GoalState.waiting,
          actions: [GoalAction.clear],
        ),
      );

      expect(
        size.width,
        closeTo(
          tester.getSize(find.byType(MessageBox)).width *
              Zoom.factorOf(tester.element(find.byType(MessageBox))),
          1,
        ),
      );
    },
  );

  testWidgets(
    "Given Search's goal as Claude holds it after a resume, waiting for your message, in the dark theme, "
    "when Search's box is captured, "
    "then the capture is as wide as the box, at the window's zoom.",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);

      final size = await captureStrip(
        tester,
        'goal-strip-claude-waiting.dark',
        goal: const ChatGoal(
          objective: _words,
          state: GoalState.waiting,
          actions: [GoalAction.clear],
        ),
      );

      expect(
        size.width,
        closeTo(
          tester.getSize(find.byType(MessageBox)).width *
              Zoom.factorOf(tester.element(find.byType(MessageBox))),
          1,
        ),
      );
    },
  );

  testWidgets(
    "Given Search's goal as Grok works toward it, 3 minutes and 41,000 tokens in, in the light theme, "
    "when Search's box is captured, "
    "then the capture is as wide as the box, at the window's zoom.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);

      final size = await captureStrip(
        tester,
        'goal-strip-grok-working.light',
        goal: const ChatGoal(
          objective: _importer,
          state: GoalState.working,
          workedMs: 180000,
          tokens: 41000,
          actions: [GoalAction.pause],
        ),
      );

      expect(
        size.width,
        closeTo(
          tester.getSize(find.byType(MessageBox)).width *
              Zoom.factorOf(tester.element(find.byType(MessageBox))),
          1,
        ),
      );
    },
  );

  testWidgets(
    "Given Search's goal as Grok works toward it, 3 minutes and 41,000 tokens in, in the dark theme, "
    "when Search's box is captured, "
    "then the capture is as wide as the box, at the window's zoom.",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);

      final size = await captureStrip(
        tester,
        'goal-strip-grok-working.dark',
        goal: const ChatGoal(
          objective: _importer,
          state: GoalState.working,
          workedMs: 180000,
          tokens: 41000,
          actions: [GoalAction.pause],
        ),
      );

      expect(
        size.width,
        closeTo(
          tester.getSize(find.byType(MessageBox)).width *
              Zoom.factorOf(tester.element(find.byType(MessageBox))),
          1,
        ),
      );
    },
  );

  testWidgets(
    "Given Search's goal as Codex holds it, 3 minutes and 41,000 tokens in, in the light theme, "
    "when Search's box is captured, "
    "then the capture is as wide as the box, at the window's zoom.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);

      final size = await captureStrip(
        tester,
        'goal-strip-codex-working.light',
        goal: const ChatGoal(
          objective: _importer,
          state: GoalState.working,
          workedMs: 180000,
          tokens: 41000,
          actions: [GoalAction.pause, GoalAction.clear],
        ),
      );

      expect(
        size.width,
        closeTo(
          tester.getSize(find.byType(MessageBox)).width *
              Zoom.factorOf(tester.element(find.byType(MessageBox))),
          1,
        ),
      );
    },
  );

  testWidgets(
    "Given Search's goal as Codex holds it, 3 minutes and 41,000 tokens in, in the dark theme, "
    "when Search's box is captured, "
    "then the capture is as wide as the box, at the window's zoom.",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);

      final size = await captureStrip(
        tester,
        'goal-strip-codex-working.dark',
        goal: const ChatGoal(
          objective: _importer,
          state: GoalState.working,
          workedMs: 180000,
          tokens: 41000,
          actions: [GoalAction.pause, GoalAction.clear],
        ),
      );

      expect(
        size.width,
        closeTo(
          tester.getSize(find.byType(MessageBox)).width *
              Zoom.factorOf(tester.element(find.byType(MessageBox))),
          1,
        ),
      );
    },
  );

  testWidgets(
    "Given Search's goal as Codex holds it, paused by you, in the light theme, "
    "when Search's box is captured, "
    "then the capture is as wide as the box, at the window's zoom.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);

      final size = await captureStrip(
        tester,
        'goal-strip-codex-paused.light',
        goal: const ChatGoal(
          objective: _importer,
          state: GoalState.paused,
          pausedBy: GoalActor.you,
          actions: [GoalAction.resume, GoalAction.clear],
        ),
      );

      expect(
        size.width,
        closeTo(
          tester.getSize(find.byType(MessageBox)).width *
              Zoom.factorOf(tester.element(find.byType(MessageBox))),
          1,
        ),
      );
    },
  );

  testWidgets(
    "Given Search's goal as Codex holds it, paused by you, in the dark theme, "
    "when Search's box is captured, "
    "then the capture is as wide as the box, at the window's zoom.",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);

      final size = await captureStrip(
        tester,
        'goal-strip-codex-paused.dark',
        goal: const ChatGoal(
          objective: _importer,
          state: GoalState.paused,
          pausedBy: GoalActor.you,
          actions: [GoalAction.resume, GoalAction.clear],
        ),
      );

      expect(
        size.width,
        closeTo(
          tester.getSize(find.byType(MessageBox)).width *
              Zoom.factorOf(tester.element(find.byType(MessageBox))),
          1,
        ),
      );
    },
  );

  testWidgets(
    "Given Search's goal as Codex holds it, its agent blocked, in the light theme, "
    "when Search's box is captured, "
    "then the capture is as wide as the box, at the window's zoom.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);

      final size = await captureStrip(
        tester,
        'goal-strip-codex-blocked.light',
        goal: const ChatGoal(
          objective: _importer,
          state: GoalState.blocked,
          actions: [GoalAction.resume, GoalAction.clear],
        ),
      );

      expect(
        size.width,
        closeTo(
          tester.getSize(find.byType(MessageBox)).width *
              Zoom.factorOf(tester.element(find.byType(MessageBox))),
          1,
        ),
      );
    },
  );

  testWidgets(
    "Given Search's goal as Codex holds it, its agent blocked, in the dark theme, "
    "when Search's box is captured, "
    "then the capture is as wide as the box, at the window's zoom.",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);

      final size = await captureStrip(
        tester,
        'goal-strip-codex-blocked.dark',
        goal: const ChatGoal(
          objective: _importer,
          state: GoalState.blocked,
          actions: [GoalAction.resume, GoalAction.clear],
        ),
      );

      expect(
        size.width,
        closeTo(
          tester.getSize(find.byType(MessageBox)).width *
              Zoom.factorOf(tester.element(find.byType(MessageBox))),
          1,
        ),
      );
    },
  );

  testWidgets(
    "Given Search's goal as Codex holds it, 12,508 tokens in on a budget of 4,000, in the light theme, "
    "when Search's box is captured, "
    "then the capture is as wide as the box, at the window's zoom.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);

      final size = await captureStrip(
        tester,
        'goal-strip-codex-over-budget.light',
        goal: const ChatGoal(
          objective: _importer,
          state: GoalState.overBudget,
          tokens: 12508,
          budget: 4000,
          actions: [GoalAction.clear],
        ),
      );

      expect(
        size.width,
        closeTo(
          tester.getSize(find.byType(MessageBox)).width *
              Zoom.factorOf(tester.element(find.byType(MessageBox))),
          1,
        ),
      );
    },
  );

  testWidgets(
    "Given Search's goal as Codex holds it, 12,508 tokens in on a budget of 4,000, in the dark theme, "
    "when Search's box is captured, "
    "then the capture is as wide as the box, at the window's zoom.",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);

      final size = await captureStrip(
        tester,
        'goal-strip-codex-over-budget.dark',
        goal: const ChatGoal(
          objective: _importer,
          state: GoalState.overBudget,
          tokens: 12508,
          budget: 4000,
          actions: [GoalAction.clear],
        ),
      );

      expect(
        size.width,
        closeTo(
          tester.getSize(find.byType(MessageBox)).width *
              Zoom.factorOf(tester.element(find.byType(MessageBox))),
          1,
        ),
      );
    },
  );

  testWidgets(
    "Given Search's goal as Grok holds it, paused by you, in the light theme, "
    "when Search's box is captured, "
    "then the capture is as wide as the box, at the window's zoom.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);

      final size = await captureStrip(
        tester,
        'goal-strip-grok-paused.light',
        goal: const ChatGoal(
          objective: _importer,
          state: GoalState.paused,
          pausedBy: GoalActor.you,
          actions: [GoalAction.resume],
        ),
      );

      expect(
        size.width,
        closeTo(
          tester.getSize(find.byType(MessageBox)).width *
              Zoom.factorOf(tester.element(find.byType(MessageBox))),
          1,
        ),
      );
    },
  );

  testWidgets(
    "Given Search's goal as Grok holds it, paused by you, in the dark theme, "
    "when Search's box is captured, "
    "then the capture is as wide as the box, at the window's zoom.",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);

      final size = await captureStrip(
        tester,
        'goal-strip-grok-paused.dark',
        goal: const ChatGoal(
          objective: _importer,
          state: GoalState.paused,
          pausedBy: GoalActor.you,
          actions: [GoalAction.resume],
        ),
      );

      expect(
        size.width,
        closeTo(
          tester.getSize(find.byType(MessageBox)).width *
              Zoom.factorOf(tester.element(find.byType(MessageBox))),
          1,
        ),
      );
    },
  );

  testWidgets(
    "Given Search's goal as Grok holds it, paused by Grok itself, in the light theme, "
    "when Search's box is captured, "
    "then the capture is as wide as the box, at the window's zoom.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);

      final size = await captureStrip(
        tester,
        'goal-strip-grok-stalled.light',
        goal: const ChatGoal(
          objective: _importer,
          state: GoalState.paused,
          pausedBy: GoalActor.program,
          actions: [GoalAction.resume],
        ),
      );

      expect(
        size.width,
        closeTo(
          tester.getSize(find.byType(MessageBox)).width *
              Zoom.factorOf(tester.element(find.byType(MessageBox))),
          1,
        ),
      );
    },
  );

  testWidgets(
    "Given Search's goal as Grok holds it, paused by Grok itself, in the dark theme, "
    "when Search's box is captured, "
    "then the capture is as wide as the box, at the window's zoom.",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);

      final size = await captureStrip(
        tester,
        'goal-strip-grok-stalled.dark',
        goal: const ChatGoal(
          objective: _importer,
          state: GoalState.paused,
          pausedBy: GoalActor.program,
          actions: [GoalAction.resume],
        ),
      );

      expect(
        size.width,
        closeTo(
          tester.getSize(find.byType(MessageBox)).width *
              Zoom.factorOf(tester.element(find.byType(MessageBox))),
          1,
        ),
      );
    },
  );

  testWidgets(
    "Given Search's loop at Claude's own pace, its next firing at 14:52, in the light theme, "
    "when Search's box is captured, "
    "then the capture is as wide as the box, at the window's zoom.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);

      final size = await captureStrip(
        tester,
        'goal-strip-claude-loop.light',
        loop: ChatLoop(
          prompt: "Watch the deploy and tell me when it's live",
          since: goalAt(14, 30),
          nextAt: goalAt(14, 52),
        ),
      );

      expect(
        size.width,
        closeTo(
          tester.getSize(find.byType(MessageBox)).width *
              Zoom.factorOf(tester.element(find.byType(MessageBox))),
          1,
        ),
      );
    },
  );

  testWidgets(
    "Given Search's loop at Claude's own pace, its next firing at 14:52, in the dark theme, "
    "when Search's box is captured, "
    "then the capture is as wide as the box, at the window's zoom.",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);

      final size = await captureStrip(
        tester,
        'goal-strip-claude-loop.dark',
        loop: ChatLoop(
          prompt: "Watch the deploy and tell me when it's live",
          since: goalAt(14, 30),
          nextAt: goalAt(14, 52),
        ),
      );

      expect(
        size.width,
        closeTo(
          tester.getSize(find.byType(MessageBox)).width *
              Zoom.factorOf(tester.element(find.byType(MessageBox))),
          1,
        ),
      );
    },
  );

  testWidgets(
    "Given Search's goal as Claude checked it once, not met, its thread's lines of it, on the phone, in the light theme, "
    'when Search is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showPhone(
        tester,
        searchWith(_checking)..setGoal(ChatState.search.id, goal: _checked),
      );

      final size = await captureWindow(tester, 'goal-checking.phone.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given Search's goal as Claude checked it once, not met, its thread's lines of it, on the phone, in the dark theme, "
    'when Search is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showPhone(
        tester,
        searchWith(_checking)..setGoal(ChatState.search.id, goal: _checked),
      );

      final size = await captureWindow(tester, 'goal-checking.phone.dark');

      expect(size, phoneDrawing);
    },
  );

  testWidgets('Given Search at rest, on the phone, in the light theme, '
      "when the box's ◎ is tapped, and Search captured, "
      "then the capture is the size of the phone's drawing.", (tester) async {
    setSystemBrightness(tester, Brightness.light);
    await showPhone(tester, searchWith(const []));

    await tester.tap(goalButton);
    await opens(tester);
    final size = await captureWindow(tester, 'goal-pick.phone.light');

    expect(size, phoneDrawing);
  });

  testWidgets('Given Search at rest, on the phone, in the dark theme, '
      "when the box's ◎ is tapped, and Search captured, "
      "then the capture is the size of the phone's drawing.", (tester) async {
    setSystemBrightness(tester, Brightness.dark);
    await showPhone(tester, searchWith(const []));

    await tester.tap(goalButton);
    await opens(tester);
    final size = await captureWindow(tester, 'goal-pick.phone.dark');

    expect(size, phoneDrawing);
  });

  testWidgets(
    "Given Search's loop every 5 minutes, fired once, its thread's lines of it, on the phone, in the light theme, "
    'when Search is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showPhone(
        tester,
        searchWith(_looping)..setGoal(ChatState.search.id, loop: _loop),
      );

      final size = await captureWindow(tester, 'goal-loop.phone.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given Search's loop every 5 minutes, fired once, its thread's lines of it, on the phone, in the dark theme, "
    'when Search is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showPhone(
        tester,
        searchWith(_looping)..setGoal(ChatState.search.id, loop: _loop),
      );

      final size = await captureWindow(tester, 'goal-loop.phone.dark');

      expect(size, phoneDrawing);
    },
  );
}
