import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/material.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/thread.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/state_strip.dart';
import '../support/system.dart';

// Captures of a lost connection's line (S244, L265; design page 43, `#d-a`
// and `#d-ab`), for the coordinator to hold to the page: Design pages'
// connection lost at 03:31, while Ruddr tries, at 04:05 with 5 tries, and
// once back, at 05:55, on the 6th try, its turn going on under it.

/// A time on the page's day, 6 November 2026.
DateTime at(int hour, int minute) => DateTime(2026, 11, 6, hour, minute);

/// Design pages, its prompt at 03:27, its connection lost at 03:31 and
/// Ruddr's 5 tries failed, the last at 04:04, its agent's words made up.
FakeBackend trying() {
  final backend = FakeBackend(
    chats: ChatState.atRest,
    projects: Projects.all,
    threads: {
      ChatState.designPages.id: [
        YourMessage(id: 'ask', at: at(3, 27), text: 'Draw the Projects view.'),
      ],
    },
  );
  for (final time in [
    at(3, 31),
    at(3, 32),
    at(3, 34),
    at(3, 39),
    at(3, 49),
    at(4, 4),
  ]) {
    backend.connectionFails(
      ChatState.designPages.id,
      cause: InterruptionCause.connection,
      words: "Can't reach the API server (EAI_AGAIN)",
      at: time,
    );
  }
  return backend;
}

/// [trying]'s Design pages back at 05:49, on Ruddr's 6th try, its agent's
/// words at 05:55 under the line.
FakeBackend back() => trying()
  ..connectionRunEnds(
    ChatState.designPages.id,
    why: LostConnectionEnd.back,
    at: at(5, 49),
  )
  ..write(ChatState.designPages.id, [
    AgentMessage(
      id: 'done',
      at: at(5, 55),
      text: 'The Projects view is drawn.',
    ),
  ]);

/// Starts the app at [now] on [backend], and opens Design pages.
Future<void> openDesignPages(
  WidgetTester tester,
  FakeBackend backend,
  DateTime now,
) async {
  await pumpApp(
    tester,
    backend: backend,
    frame: FakeFrame(),
    clock: drawingClock(now),
  );
  await deliver(tester);
  await showChat(tester, ChatState.designPages.id);
  await tester.pump(motionLimit);
}

void main() {
  testWidgets('Given Design pages trying again at 04:05, in the light theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.light);
    setDesktopDrawingSize(tester);
    await openDesignPages(tester, trying(), at(4, 5));

    final size = await captureWindow(tester, 'lost-connection-trying.light');

    expect(size, desktopDrawing);
  });

  testWidgets('Given Design pages trying again at 04:05, in the dark theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.dark);
    setDesktopDrawingSize(tester);
    await openDesignPages(tester, trying(), at(4, 5));

    final size = await captureWindow(tester, 'lost-connection-trying.dark');

    expect(size, desktopDrawing);
  });

  testWidgets('Given Design pages trying again at 04:05, in the light theme, '
      'when the pointer rests on its line and the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.light);
    setDesktopDrawingSize(tester);
    await openDesignPages(tester, trying(), at(4, 5));
    await restMouseOn(tester, find.text('Lost connection at 03:31'));

    final size = await captureWindow(tester, 'lost-connection-tip.light');

    expect(size, desktopDrawing);
  });

  testWidgets('Given Design pages back at 05:49, in the light theme, '
      'when the window is captured at 05:55, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.light);
    setDesktopDrawingSize(tester);
    await openDesignPages(tester, back(), at(5, 55));

    final size = await captureWindow(tester, 'lost-connection-back.light');

    expect(size, desktopDrawing);
  });

  testWidgets('Given Design pages back at 05:49, in the dark theme, '
      'when the window is captured at 05:55, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.dark);
    setDesktopDrawingSize(tester);
    await openDesignPages(tester, back(), at(5, 55));

    final size = await captureWindow(tester, 'lost-connection-back.dark');

    expect(size, desktopDrawing);
  });

  testWidgets(
    'Given Design pages trying again at 04:05, on the phone, in the light theme, '
    'when the window is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      setPhoneDrawingSize(tester);
      await openDesignPages(tester, trying(), at(4, 5));

      final size = await captureWindow(
        tester,
        'lost-connection-trying.phone.light',
      );

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    'Given Design pages trying again at 04:05, on the phone, in the dark theme, '
    'when the window is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      setPhoneDrawingSize(tester);
      await openDesignPages(tester, trying(), at(4, 5));

      final size = await captureWindow(
        tester,
        'lost-connection-trying.phone.dark',
      );

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    'Given Design pages back at 05:49, on the phone, in the light theme, '
    'when the window is captured at 05:55, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      setPhoneDrawingSize(tester);
      await openDesignPages(tester, back(), at(5, 55));

      final size = await captureWindow(
        tester,
        'lost-connection-back.phone.light',
      );

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    'Given Design pages back at 05:49, on the phone, in the dark theme, '
    'when the window is captured at 05:55, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      setPhoneDrawingSize(tester);
      await openDesignPages(tester, back(), at(5, 55));

      final size = await captureWindow(
        tester,
        'lost-connection-back.phone.dark',
      );

      expect(size, phoneDrawing);
    },
  );
}
