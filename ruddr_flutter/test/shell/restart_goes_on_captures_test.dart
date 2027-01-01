import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/material.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/theme/form_factor.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/pause_all.dart';
import '../support/phone.dart';
import '../support/system.dart';

// Captures of the agents after a restart (A180; design page 41, section 4),
// for the coordinator to hold to the page, at its width and the least
// height the desktop's frame takes, 480 (FormFactor; the page's window is
// 440 tall, which the app draws in the phone's frame): Design pages
// stopped in its turn by WSL's restart at 14:33, going on by itself at
// 14:36, or at rest and staying paused; Search at capacity beside it; the
// page's clock at 14:35.

/// A time on the page's day, 6 November 2026.
DateTime at(int hour, int minute) => DateTime(2026, 11, 6, hour, minute);

/// The page's width for its section 4, at the least height the desktop's
/// frame takes.
const pageSize = Size(1280, FormFactor.desktopFromHeight);

/// Every chat at rest, Design pages' thread ending on its agent's words at
/// 14:31, its row leading the list as the server orders it by then, then WSL's restart's pause at
/// 14:33, its turn's [interruption]
/// with it, none for one at rest; and Search at [searchCause], when given,
/// its next try at 14:40.
FakeBackend restarted({
  Interruption? interruption,
  InterruptionCause? searchCause,
}) {
  final backend =
      FakeBackend(
        chats: [
          for (final chat in ChatState.atRest)
            if (chat.id == ChatState.designPages.id)
              chat.copyWith(
                latest: 'The rail is drawn. Capturing both widths now.',
                latestAt: at(14, 31),
              ),
          for (final chat in ChatState.atRest)
            if (chat.id != ChatState.designPages.id) chat,
        ],
        projects: Projects.all,
        clock: drawingClock(at(14, 35)),
        threads: {
          ChatState.designPages.id: [
            YourMessage(
              id: 'ask',
              at: at(14, 10),
              text: 'Draw the Projects view.',
            ),
            AgentMessage(
              id: 'words',
              at: at(14, 31),
              text: 'The rail is drawn. Capturing both widths now.',
            ),
          ],
        },
      )..restartPaused(
        ChatState.designPages.id,
        at: at(14, 33),
        why: 'WSL restarted',
        interruption: interruption,
      );
  if (searchCause != null) {
    backend.endsShort(
      ChatState.search.id,
      Interruption(
        cause: searchCause,
        since: at(14, 30),
        nextTryAt: at(14, 40),
      ),
    );
  }
  return backend;
}

/// The restart's interruption of Design pages, going on by itself at 14:36.
final goesOn = Interruption(
  cause: InterruptionCause.restart,
  since: at(14, 33),
  nextTryAt: at(14, 36),
);

/// Starts the app at [pageSize] on [backend], with Design pages open.
Future<void> showAtPageSize(WidgetTester tester, FakeBackend backend) async {
  setWindowSize(tester, pageSize);
  await pumpApp(
    tester,
    backend: backend,
    frame: FakeFrame(),
    clock: drawingClock(at(14, 35)),
  );
  await deliver(tester);
  await showChat(tester, ChatState.designPages.id);
}

void main() {
  testWidgets(
    "Given Design pages stopped in its turn by WSL's restart, going on by itself at 14:36, in the light theme, "
    'when the window is captured with Design pages open, '
    "then the capture is the page's width, at the desktop's least height.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showAtPageSize(tester, restarted(interruption: goesOn));

      final size = await captureWindow(tester, 'restart-goes-on.light');

      expect(size, pageSize);
    },
  );

  testWidgets(
    "Given Design pages stopped in its turn by WSL's restart, going on by itself at 14:36, in the dark theme, "
    'when the window is captured with Design pages open, '
    "then the capture is the page's width, at the desktop's least height.",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showAtPageSize(tester, restarted(interruption: goesOn));

      final size = await captureWindow(tester, 'restart-goes-on.dark');

      expect(size, pageSize);
    },
  );

  testWidgets(
    "Given Design pages paused by WSL's restart while at rest, in the light theme, "
    'when the window is captured with Design pages open, '
    "then the capture is the page's width, at the desktop's least height.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showAtPageSize(tester, restarted());

      final size = await captureWindow(tester, 'restart-at-rest.light');

      expect(size, pageSize);
    },
  );

  testWidgets(
    "Given Design pages stopped in its turn by WSL's restart, going on by itself at 14:36, and Search at capacity, in the light theme, "
    "when the bar's count is clicked and the window captured, "
    "then the capture is the page's width, at the desktop's least height.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showAtPageSize(
        tester,
        restarted(
          interruption: goesOn,
          searchCause: InterruptionCause.capacity,
        ),
      );

      await tester.tap(
        barSays('2 interrupted · next try 14:36'),
        kind: PointerDeviceKind.mouse,
      );
      await opens(tester);
      final size = await captureWindow(tester, 'restart-panel.light');

      expect(size, pageSize);
    },
  );
}
