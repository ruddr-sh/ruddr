import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart'
    show PageNoteShows;
import 'package:ruddr_flutter/src/shell/thread_view.dart';

import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/pages.dart';
import '../support/semantics.dart';
import '../support/system.dart';
import 'box_grows_test.dart' show showSearch;
import 'message_boxes_test.dart' show chatField, n4Field;
import 'page_margin_test.dart' show twoNotesBackend, webWith;

// Captures of the box growing to half its place (A176), for the
// coordinator: design page 40, the polish page's 4, at its size, with its
// words: the chat's box with the caret, and after it left, and n4's box in
// a page's margin with the caret.

/// What the page's chat box holds.
const chatWords =
    'Draw the startup machine as well, with both paths side by side: '
    'today\'s, where opening the app waits at 8740 until something else '
    'brings WSL up, and the one we want, where the app starts WSL by '
    'itself, systemd starts the server and hc\'s core, and the agents carry'
    ' on. Mark what you couldn\'t verify as a probe, and say which client '
    'started the core that morning, since the transient unit doesn\'t name '
    'it. Then open the questions where there\'s a real choice: who starts '
    'hc as WSL starts, and what the agents do after a restart, whether the '
    'ones in a turn go on by themselves as an interrupted agent does, or '
    'all wait for me as they do today. Keep the page lean, the drawings '
    'first, with the rules under them. On the polish page, draw each fix as'
    ' it stands now, from the code, and the proposal beside it, in the same'
    ' state, so that I compare them by switching the tabs, without reading.'
    ' For the ellipsis, answer my question on the drawing itself: the lines'
    ' that would take one and those that wouldn\'t, and why, in a word. For'
    ' the scrollbars, list the places that keep one and those that don\'t, '
    'with their files, so the team builds it in one go. And for the '
    'archived chats, draw both devices side by side, today and proposed, '
    'with the words they use, so I see where they differ and pick one '
    'design for both. When you\'re done, publish both pages and tell me in '
    'a few lines what each one asks, with your recommendation first, and '
    'what you couldn\'t verify, so I decide quickly and the team starts on '
    'what\'s settled while the rest waits';

/// What the page's thread box holds.
const replyWords =
    'Then let\'s try it on the phone too. The narrowest open view sizes the'
    ' terminal, so the phone\'s 48 columns would set the desktop\'s when '
    'both are open on one chat, and that\'s the case I meet most: I start '
    'on the desktop, keep it open, and follow from the phone on the couch. '
    'Should the desktop show the phone\'s width, centred, with the chat\'s '
    'ground around it, or show its own and pan? I\'d rather the desktop '
    'never pans. And when the phone closes the chat, the desktop takes its '
    'width back at once, with no flicker. The same goes for a reviewer\'s '
    'window, which I often keep beside the coordinator\'s: whatever sizes '
    'the terminal, the window that holds the keys should feel like the '
    'terminal\'s own, and the others follow it quietly, with nothing drawn '
    'over what the program draws';

void main() {
  readsSemantics();

  group(
    'Given Search open in a desktop window 1280 by 800, in the light theme,',
    () {
      testWidgets(
        "when the page's words are written in its composer and the window is captured, "
        'then the capture is the size of a desktop drawing.',
        (tester) async {
          setSystemBrightness(tester, Brightness.light);
          await showSearch(tester, FakeBackend(chats: ChatState.atRest));
          await tester.enterText(chatField, chatWords);
          await settle(tester);

          final size = await captureWindow(tester, 'grow.typing.light');

          expect(size, desktopDrawing);
        },
      );

      testWidgets(
        "when the page's words are written in its composer, its thread clicked and the window captured, "
        'then the capture is the size of a desktop drawing.',
        (tester) async {
          setSystemBrightness(tester, Brightness.light);
          await showSearch(tester, FakeBackend(chats: ChatState.atRest));
          await tester.enterText(chatField, chatWords);
          await settle(tester);
          await tester.tap(
            find.byType(ThreadView),
            kind: PointerDeviceKind.mouse,
          );
          await settle(tester);

          final size = await captureWindow(tester, 'grow.left.light');

          expect(size, desktopDrawing);
        },
      );
    },
  );

  testWidgets(
    "Given v1 given the window, your note n4 open, its card whole in the margin with its box, in the light theme, "
    "when the page's reply is written in its box and the window is captured, "
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      setDesktopDrawingSize(tester);
      await startWithPage(tester, twoNotesBackend(), webWith());
      await openPageExpanded(tester, shows: const PageNoteShows('n4'));
      await tester.enterText(n4Field, replyWords);
      await letPageSettle(tester);
      // Its card glides on past the page's own settling.
      await settle(tester);

      final size = await captureWindow(tester, 'grow.pagetyping.light');

      expect(size, desktopDrawing);
    },
  );
}
