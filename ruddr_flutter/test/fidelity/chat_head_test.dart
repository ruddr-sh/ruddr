import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../phone/chat_line_test.dart' show openTheChatAt;
import '../phone/compaction_test.dart' show openOnPhone;
import '../support/captures.dart';
import '../support/phone.dart';
import '../support/phone_head_fixtures.dart';
import '../support/system.dart';

// Design page 21's chat head in two rows (A95): Two rows, Conflict
// resolution v2 with its team of three and its doors, and A long team, its
// doors' words turned into icons, on the phone in both themes, beside the
// page's drawings. Then the head on one line (L140): the team of three's
// chat on a phone turned sideways, 894 by 412, its doors and faces on its
// app bar's line, and held upright, 412 by 894, in their row, as the head
// state of each.

/// Opens Conflict resolution v2 with its first [team] members on the phone,
/// every door the page draws behind it.
Future<void> showHead(WidgetTester tester, {required int team}) => openOnPhone(
  tester,
  PhoneHead.backend(team: team, doors: PhoneHead.allDoors),
  now: PhoneHead.drawnAt,
  row: PhoneHead.row,
);

void main() {
  testWidgets('Given the two rows drawing in the light theme, '
      'when the screen is captured, '
      "then the capture is the size of the phone's drawing.", (tester) async {
    setSystemBrightness(tester, Brightness.light);
    await showHead(tester, team: 3);

    final size = await captureWindow(tester, 'phone-head.light');

    expect(size, phoneDrawing);
  });

  testWidgets('Given the two rows drawing in the dark theme, '
      'when the screen is captured, '
      "then the capture is the size of the phone's drawing.", (tester) async {
    setSystemBrightness(tester, Brightness.dark);
    await showHead(tester, team: 3);

    final size = await captureWindow(tester, 'phone-head.dark');

    expect(size, phoneDrawing);
  });

  testWidgets('Given the long team drawing in the light theme, '
      'when the screen is captured, '
      "then the capture is the size of the phone's drawing.", (tester) async {
    setSystemBrightness(tester, Brightness.light);
    await showHead(tester, team: 10);

    final size = await captureWindow(tester, 'phone-head-long.light');

    expect(size, phoneDrawing);
  });

  testWidgets('Given the long team drawing in the dark theme, '
      'when the screen is captured, '
      "then the capture is the size of the phone's drawing.", (tester) async {
    setSystemBrightness(tester, Brightness.dark);
    await showHead(tester, team: 10);

    final size = await captureWindow(tester, 'phone-head-long.dark');

    expect(size, phoneDrawing);
  });

  testWidgets(
    'Given the team of three\'s chat on a phone turned sideways in the light theme, '
    'when the screen is captured, '
    'then the capture is the size of the window.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await openTheChatAt(
        tester,
        PhoneHead.backend(team: 3, doors: PhoneHead.allDoors),
        const Size(894, 412),
      );

      final size = await captureWindow(tester, 'sideways.head.light');

      expect(size, const Size(894, 412));
    },
  );

  testWidgets(
    'Given the team of three\'s chat on a phone turned sideways in the dark theme, '
    'when the screen is captured, '
    'then the capture is the size of the window.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await openTheChatAt(
        tester,
        PhoneHead.backend(team: 3, doors: PhoneHead.allDoors),
        const Size(894, 412),
      );

      final size = await captureWindow(tester, 'sideways.head.dark');

      expect(size, const Size(894, 412));
    },
  );

  testWidgets(
    'Given the team of three\'s chat on a phone held upright in the light theme, '
    'when the screen is captured, '
    'then the capture is the size of the window.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await openTheChatAt(
        tester,
        PhoneHead.backend(team: 3, doors: PhoneHead.allDoors),
        const Size(412, 894),
      );

      final size = await captureWindow(tester, 'upright.head.light');

      expect(size, const Size(412, 894));
    },
  );

  testWidgets(
    'Given the team of three\'s chat on a phone held upright in the dark theme, '
    'when the screen is captured, '
    'then the capture is the size of the window.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await openTheChatAt(
        tester,
        PhoneHead.backend(team: 3, doors: PhoneHead.allDoors),
        const Size(412, 894),
      );

      final size = await captureWindow(tester, 'upright.head.dark');

      expect(size, const Size(412, 894));
    },
  );
}
