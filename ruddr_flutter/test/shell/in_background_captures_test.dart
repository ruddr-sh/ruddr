import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/background_run.dart';
import 'package:ruddr_flutter/src/model/chat.dart';

import '../support/captures.dart';
import '../support/held_fixtures.dart';
import '../support/in_background.dart';
import '../support/phone.dart' show phoneDrawing;
import '../support/system.dart';

// Captures of what runs under an agent (A765; design page 150, v2), for the
// coordinator to hold to the drawings: `#rest-a`, `#rest-aw`, `#rest-one`,
// `#work-a`, `#work-six`, `#open-list` and `#open-many` on the desktop at 1280 ×
// 800, and `#phone`'s At rest, At work, The list and Eight, each in the light and
// the dark theme. And, which the page draws none of, the step that is the call that
// started a subagent, with one at work and with two (A771; chat.md, *What runs
// under its agent*, 2).

/// Release desk at rest, with the page's eight commands, and with one.
final _eight = HeldPage.desk(HeldPage.eight);
final _one = HeldPage.desk(BackgroundRuns([HeldPage.driveWatch]));

/// Release desk at work, with the page's eight commands.
final _eightAtWork = HeldPage.deskAtWork(HeldPage.eight);

/// Review drawings at work, with the page's two subagents, and with six, its
/// three commands beside both.
final _two = HeldPage.drawings(
  BackgroundRuns([HeldPage.map, HeldPage.styles, ...HeldPage.three]),
);
final _six = HeldPage.drawings(
  BackgroundRuns([...HeldPage.six, ...HeldPage.three]),
);

/// Review drawings at the call that started its one subagent, and the second of
/// its two.
final _startsOne = HeldPage.drawings(
  BackgroundRuns([HeldPage.map]),
).copyWith(step: HeldPage.starts(HeldPage.map));
final _startsTwo = HeldPage.drawings(
  BackgroundRuns([HeldPage.map, HeldPage.styles]),
).copyWith(step: HeldPage.starts(HeldPage.styles));

/// Shows [chat], its subagents where [at] has them, in [brightness], on the
/// desktop or [onPhone], and with [clicking], the list the line that reads it
/// opens.
Future<void> _show(
  WidgetTester tester,
  Chat chat,
  Brightness brightness, {
  Map<String, SubagentAt> at = const {},
  bool onPhone = false,
  String? clicking,
}) async {
  setSystemBrightness(tester, brightness);
  final backend = HeldPage.backend(chat, subagentsAt: at);
  await (onPhone ? startPhoneOnHeld : startOnHeld)(
    tester,
    backend,
    chat: chat.id,
  );
  if (clicking != null) await clickLine(tester, clicking);
}

void main() {
  testWidgets(
    'Given Release desk open, its agent at rest with eight commands left running, in the light theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await _show(tester, _eight, Brightness.light);

      final size = await captureWindow(tester, 'held-rest-a.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given Release desk open, its agent at rest with eight commands left running, in the dark theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await _show(tester, _eight, Brightness.dark);

      final size = await captureWindow(tester, 'held-rest-a.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given Release desk open, its agent at work with eight commands left running, in the light theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await _show(tester, _eightAtWork, Brightness.light);

      final size = await captureWindow(tester, 'held-rest-aw.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given Release desk open, its agent at work with eight commands left running, in the dark theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await _show(tester, _eightAtWork, Brightness.dark);

      final size = await captureWindow(tester, 'held-rest-aw.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given Release desk open, its agent at rest with one command left running, in the light theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await _show(tester, _one, Brightness.light);

      final size = await captureWindow(tester, 'held-rest-one.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given Release desk open, its agent at rest with one command left running, in the dark theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await _show(tester, _one, Brightness.dark);

      final size = await captureWindow(tester, 'held-rest-one.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given Review drawings open, its agent at work with two subagents and three commands beside it, in the light theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await _show(tester, _two, Brightness.light, at: HeldPage.twoAt);

      final size = await captureWindow(tester, 'held-work-a.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given Review drawings open, its agent at work with two subagents and three commands beside it, in the dark theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await _show(tester, _two, Brightness.dark, at: HeldPage.twoAt);

      final size = await captureWindow(tester, 'held-work-a.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given Review drawings open, its agent at work with six subagents and three commands beside it, in the light theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await _show(tester, _six, Brightness.light, at: HeldPage.sixAt);

      final size = await captureWindow(tester, 'held-work-six.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given Review drawings open, its agent at work with six subagents and three commands beside it, in the dark theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await _show(tester, _six, Brightness.dark, at: HeldPage.sixAt);

      final size = await captureWindow(tester, 'held-work-six.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given Review drawings open, its agent at the call that started its one subagent, in the light theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await _show(tester, _startsOne, Brightness.light, at: HeldPage.twoAt);

      final size = await captureWindow(tester, 'held-starts-one.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given Review drawings open, its agent at the call that started its one subagent, in the dark theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await _show(tester, _startsOne, Brightness.dark, at: HeldPage.twoAt);

      final size = await captureWindow(tester, 'held-starts-one.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given Review drawings open, its agent at the call that started the second of its two subagents, in the light theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await _show(tester, _startsTwo, Brightness.light, at: HeldPage.twoAt);

      final size = await captureWindow(tester, 'held-starts-two.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given Review drawings open, its agent at the call that started the second of its two subagents, in the dark theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await _show(tester, _startsTwo, Brightness.dark, at: HeldPage.twoAt);

      final size = await captureWindow(tester, 'held-starts-two.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given Review drawings open, its agent at work with two subagents and three commands beside it, in the light theme, '
    'when you click 3 commands running and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await _show(
        tester,
        _two,
        Brightness.light,
        at: HeldPage.twoAt,
        clicking: '3 commands running',
      );

      final size = await captureWindow(tester, 'held-open-list.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given Review drawings open, its agent at work with two subagents and three commands beside it, in the dark theme, '
    'when you click 3 commands running and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await _show(
        tester,
        _two,
        Brightness.dark,
        at: HeldPage.twoAt,
        clicking: '3 commands running',
      );

      final size = await captureWindow(tester, 'held-open-list.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given Release desk open, its agent at rest with eight commands left running, in the light theme, '
    'when you click 8 commands running and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await _show(
        tester,
        _eight,
        Brightness.light,
        clicking: '8 commands running',
      );

      final size = await captureWindow(tester, 'held-open-many.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given Release desk open, its agent at rest with eight commands left running, in the dark theme, '
    'when you click 8 commands running and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await _show(
        tester,
        _eight,
        Brightness.dark,
        clicking: '8 commands running',
      );

      final size = await captureWindow(tester, 'held-open-many.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given Release desk open on the phone, its agent at rest with eight commands left running, in the light theme, '
    'when the window is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      await _show(tester, _eight, Brightness.light, onPhone: true);

      final size = await captureWindow(tester, 'held-phone-rest.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    'Given Release desk open on the phone, its agent at rest with eight commands left running, in the dark theme, '
    'when the window is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      await _show(tester, _eight, Brightness.dark, onPhone: true);

      final size = await captureWindow(tester, 'held-phone-rest.dark');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    'Given Review drawings open on the phone, its agent at work with two subagents and three commands beside it, in the light theme, '
    'when the window is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      await _show(
        tester,
        _two,
        Brightness.light,
        at: HeldPage.twoAt,
        onPhone: true,
      );

      final size = await captureWindow(tester, 'held-phone-work.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    'Given Review drawings open on the phone, its agent at work with two subagents and three commands beside it, in the dark theme, '
    'when the window is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      await _show(
        tester,
        _two,
        Brightness.dark,
        at: HeldPage.twoAt,
        onPhone: true,
      );

      final size = await captureWindow(tester, 'held-phone-work.dark');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    'Given Review drawings open on the phone, its agent at the call that started the second of its two subagents, in the light theme, '
    'when the window is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      await _show(
        tester,
        _startsTwo,
        Brightness.light,
        at: HeldPage.twoAt,
        onPhone: true,
      );

      final size = await captureWindow(tester, 'held-phone-starts-two.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    'Given Review drawings open on the phone, its agent at work with two subagents and three commands beside it, in the light theme, '
    'when you tap 3 commands running and the window is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      await _show(
        tester,
        _two,
        Brightness.light,
        at: HeldPage.twoAt,
        onPhone: true,
        clicking: '3 commands running',
      );

      final size = await captureWindow(tester, 'held-phone-both.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    'Given Review drawings open on the phone, its agent at work with two subagents and three commands beside it, in the dark theme, '
    'when you tap 3 commands running and the window is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      await _show(
        tester,
        _two,
        Brightness.dark,
        at: HeldPage.twoAt,
        onPhone: true,
        clicking: '3 commands running',
      );

      final size = await captureWindow(tester, 'held-phone-both.dark');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    'Given Release desk open on the phone, its agent at rest with eight commands left running, in the light theme, '
    'when you tap 8 commands running and the window is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      await _show(
        tester,
        _eight,
        Brightness.light,
        onPhone: true,
        clicking: '8 commands running',
      );

      final size = await captureWindow(tester, 'held-phone-many.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    'Given Release desk open on the phone, its agent at rest with eight commands left running, in the dark theme, '
    'when you tap 8 commands running and the window is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      await _show(
        tester,
        _eight,
        Brightness.dark,
        onPhone: true,
        clicking: '8 commands running',
      );

      final size = await captureWindow(tester, 'held-phone-many.dark');

      expect(size, phoneDrawing);
    },
  );
}
