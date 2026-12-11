import 'dart:typed_data';

import 'package:flutter/material.dart' show AdaptiveTextSelectionToolbar;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/thread.dart';

import '../shell/queue_test.dart' show asked, inThread;
import '../shell/team_lines_test.dart' show clipboardOf;
import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/images.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/selection.dart' show inMenu;
import 'selection_drag_test.dart' show longPressAt;
import 'staged_test.dart' show hapticsHeard;

// A queued message comes back into the box on the phone with a long press
// on it, at once, with no menu between, as ↑ brings it on the desktop
// (chat.md, *A queued message comes back into the box*; A260). A long press
// on any other message selects its words, as it did.

/// Opens Design pages on the phone, on [backend].
Future<void> openDesignPages(WidgetTester tester, FakeBackend backend) async {
  setPhoneDrawingSize(tester);
  await pumpApp(tester, backend: backend);
  await showChat(tester, ChatState.designPages.id);
}

/// Holds a touch on the first word of [text] in the open chat's thread
/// until it is a long press, lifts it, and lets what the press brings reach
/// the window and settle.
Future<void> longPressFirstWordOf(WidgetTester tester, String text) async {
  final touch = await longPressAt(
    tester,
    tester.getRect(inThread(text)).topLeft + const Offset(8, 8),
  );
  await touch.up();
  await deliver(tester);
  await settle(tester);
}

void main() {
  group(
    'Given Design pages open on the phone, with your message and its screenshot search-dark.png queued while its agent works,',
    () {
      late Uint8List screen;
      late FakeBackend backend;

      setUp(() {
        screen = searchScreen(dark: true);
        backend = FakeBackend(
          chats: ChatState.chats,
          threads: {
            ChatState.designPages.id: [
              asked('Draw the Projects view.'),
              YourMessage(
                id: 'live:q:1',
                at: DateTime(2026, 11, 6, 14, 30),
                text: 'And the same in dark theme.',
                images: const ['20261106T143000.000Z-search-dark.png'],
                queued: true,
              ),
            ],
          },
          images: {
            (ChatState.designPages.id, '20261106T143000.000Z-search-dark.png'):
                screen,
          },
        );
      });

      testWidgets(
        'when you long-press your message, '
        "then the composer holds its words, the image's marker after them, and has the keys.",
        (tester) async {
          await openDesignPages(tester, backend);

          await longPressFirstWordOf(tester, 'And the same in dark theme.');

          expect(
            (
              drawn: drawnInComposer(tester),
              keys: tester
                  .widget<EditableText>(composerField)
                  .focusNode
                  .hasFocus,
            ),
            (drawn: 'And the same in dark theme. <1>', keys: true),
          );
        },
      );

      testWidgets(
        'when you long-press your message, '
        'then search-dark.png waits in the composer as a chip again, with its thumbnail.',
        (tester) async {
          await openDesignPages(tester, backend);

          await longPressFirstWordOf(tester, 'And the same in dark theme.');

          expect(
            imageOf(screen, within: chipOf('search-dark.png')),
            findsOneWidget,
          );
        },
      );

      testWidgets('when you long-press your message, '
          "then Design pages' queue is pulled back.", (tester) async {
        await openDesignPages(tester, backend);

        await longPressFirstWordOf(tester, 'And the same in dark theme.');

        expect(backend.pulledFrom, [ChatState.designPages.id]);
      });

      testWidgets('when you long-press your message, '
          'then your message and its Queued line are gone from the thread.', (
        tester,
      ) async {
        await openDesignPages(tester, backend);

        await longPressFirstWordOf(tester, 'And the same in dark theme.');

        expect(inThread('And the same in dark theme.'), findsNothing);
        expect(queuedLineWords, findsNothing);
      });

      testWidgets(
        'when you long-press your message, '
        "then no menu shows over its words, held or in any frame after the touch lifts until motion.md's limit passes.",
        (tester) async {
          await openDesignPages(tester, backend);
          int menus() =>
              find.byType(AdaptiveTextSelectionToolbar).evaluate().length;

          final touch = await longPressAt(
            tester,
            tester.getRect(inThread('And the same in dark theme.')).topLeft +
                const Offset(8, 8),
          );
          final held = menus();
          await touch.up();
          final lifted = await eachFrame(tester, motionLimit, menus);

          expect([held, ...lifted], everyElement(0));
        },
      );

      testWidgets('when you long-press your message, '
          "then the phone gives its short tick, once.", (tester) async {
        final haptics = hapticsHeard(tester);
        await openDesignPages(tester, backend);

        await longPressFirstWordOf(tester, 'And the same in dark theme.');

        expect(haptics, ['HapticFeedbackType.selectionClick']);
      });
    },
  );

  group(
    'Given Design pages open on the phone, with Draw the Projects view. sent and taken by its agent, and your message queued behind it while it works,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = FakeBackend(
          chats: ChatState.chats,
          threads: {
            ChatState.designPages.id: [
              asked('Draw the Projects view.'),
              YourMessage(
                id: 'live:q:1',
                at: DateTime(2026, 11, 6, 14, 30),
                text: 'And the same in dark theme.',
                queued: true,
              ),
            ],
          },
        ),
      );

      testWidgets(
        'when the first word of Draw the Projects view. is long-pressed and Copy tapped, '
        'then the clipboard holds the word.',
        (tester) async {
          await openDesignPages(tester, backend);
          final copied = clipboardOf(tester);

          await longPressFirstWordOf(tester, 'Draw the Projects view.');
          await tester.tap(inMenu('Copy'));
          await tester.pump();

          expect(copied, ['Draw']);
        },
      );

      testWidgets(
        'when the first word of Draw the Projects view. is long-pressed, '
        'then nothing is pulled back.',
        (tester) async {
          await openDesignPages(tester, backend);

          await longPressFirstWordOf(tester, 'Draw the Projects view.');

          expect(backend.pulledFrom, isEmpty);
        },
      );
    },
  );

  testWidgets(
    'Given Design pages open on the phone, with a message of yours the server keeps until its agent is up, '
    'when you long-press your message, '
    'then nothing is pulled back.',
    (tester) async {
      final backend = FakeBackend(
        chats: ChatState.chats,
        threads: {
          ChatState.designPages.id: [
            asked('Draw the Projects view.'),
            YourMessage(
              id: 'held',
              at: DateTime(2026, 11, 6, 14, 30),
              text: 'And the same in dark theme.',
              queued: true,
              held: true,
            ),
          ],
        },
      );
      await openDesignPages(tester, backend);

      await longPressFirstWordOf(tester, 'And the same in dark theme.');

      expect(backend.pulledFrom, isEmpty);
    },
  );
}
