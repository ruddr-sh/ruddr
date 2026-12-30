import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/phone/chat_screen.dart';
import 'package:ruddr_flutter/src/phone/emergency_screen.dart';
import 'package:ruddr_flutter/src/shell/chat_threads.dart' show ThreadWhole;
import 'package:ruddr_flutter/src/shell/composer.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart' show PanelKind;
import 'package:ruddr_flutter/src/shell/thread_view.dart';
import 'package:ruddr_flutter/src/theme/motion.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/pages.dart' show goThrough;
import '../support/phone.dart';
import '../support/thread_fixtures.dart';
import '../support/threads.dart' show headOfCard, iconNamed, tapThenSettle;
import 'emergency_test.dart' show enterKey, stagedTab;
import 'sideways_test.dart' show setKeyboard, setSideways, sideways;

/// A phone 360 px tall turned sideways, as a Galaxy S23 is: as wide as a
/// desktop's window but shorter, so it keeps the phone's frame (L122).
const shortSideways = Size(780, 360);

/// That phone's status bar, 24 px tall, its gesture bar, 16 px tall, and its
/// camera's cutout, 32 px wide down its left.
const shortBars = FakeViewPadding(left: 32, top: 24, bottom: 16);

/// Turns the test's phone 360 px tall sideways, with [shortBars], until the
/// test ends.
void setShortSideways(WidgetTester tester) {
  setWindowSize(tester, shortSideways);
  tester.view.padding = shortBars;
  tester.view.viewPadding = shortBars;
}

/// Where you write in the open chat's composer.
final draftField = find.descendant(
  of: find.byType(Composer),
  matching: find.byType(EditableText),
);

/// The open chat's Send.
final send = find.descendant(
  of: find.byType(Composer),
  matching: find.byType(SendButton),
);

/// Search's name in its chat's header.
final searchName = find.descendant(
  of: find.byType(ChatScreen),
  matching: find.text('Search'),
);

/// Where the caret goes before the draft's character at [offset], in the
/// window, wherever what you write has scrolled to.
Rect caretAt(WidgetTester tester, int offset) {
  final editable = tester.state<EditableTextState>(draftField).renderEditable;
  return MatrixUtils.transformRect(
    editable.getTransformTo(null),
    editable.getLocalRectForCaret(TextPosition(offset: offset)),
  );
}

/// A draft of twelve lines, two more than the composer shows at most.
final twelveLines = [for (var line = 1; line <= 12; line++) 'Line $line'];

void main() {
  group(
    'Given Search\'s chat open on a phone turned sideways, above a 200 px keyboard,',
    () {
      testWidgets(
        'when its draft grows to four lines, '
        'then nothing overflows, and the composer still stands on the keyboard.',
        (tester) async {
          setSideways(tester);
          await pumpApp(
            tester,
            backend: FakeBackend(
              chats: ChatState.atRest,
              threads: {ChatState.search.id: ChatState.searchThread},
            ),
          );
          openChat(tester, ChatState.search.id);
          await settle(tester);
          setKeyboard(tester, 200);
          await tester.pump();

          await tester.enterText(
            draftField,
            'First line\nSecond line\nThird line\nFourth line',
          );
          await tester.pump();

          expect(tester.takeException(), isNull);
          expect(
            tester.getRect(find.byType(Composer)).bottom,
            moreOrLessEquals(sideways.height - 200),
          );
        },
      );

      testWidgets(
        'when its draft grows to twelve lines, '
        'then the composer takes all the room the thread had and no more, under the header, which keeps its place.',
        (tester) async {
          setSideways(tester);
          await pumpApp(
            tester,
            backend: FakeBackend(
              chats: ChatState.atRest,
              threads: {ChatState.search.id: ChatState.searchThread},
            ),
          );
          openChat(tester, ChatState.search.id);
          await settle(tester);
          setKeyboard(tester, 200);
          await tester.pump();
          final name = tester.getRect(searchName);

          await tester.enterText(draftField, twelveLines.join('\n'));
          // The composer glides to its new height (motion.md).
          await settle(tester);

          expect(tester.takeException(), isNull);
          expect(tester.getRect(find.byType(ThreadView)).height, 0);
          expect(
            tester.getRect(find.byType(Composer)).bottom,
            moreOrLessEquals(sideways.height - 200),
          );
          expect(tester.getRect(searchName), name);
        },
      );

      testWidgets(
        'when its draft grows to twelve lines, '
        'then its last line shows over Send, and its first lines scroll out of sight inside where you write.',
        (tester) async {
          setSideways(tester);
          await pumpApp(
            tester,
            backend: FakeBackend(
              chats: ChatState.atRest,
              threads: {ChatState.search.id: ChatState.searchThread},
            ),
          );
          openChat(tester, ChatState.search.id);
          await settle(tester);
          setKeyboard(tester, 200);
          await tester.pump();
          final draft = twelveLines.join('\n');

          await tester.enterText(draftField, draft);
          // What you write scrolls to keep the caret in sight.
          await settle(tester);

          final field = tester.getRect(draftField);
          final last = caretAt(tester, draft.length);
          expect(last.top, greaterThanOrEqualTo(field.top));
          expect(last.bottom, lessThanOrEqualTo(field.bottom));
          expect(field.bottom, lessThanOrEqualTo(tester.getRect(send).top));
          expect(caretAt(tester, 0).bottom, lessThanOrEqualTo(field.top));
        },
      );

      testWidgets('and its draft grown to twelve lines, '
          'when you scroll back up inside where you write, '
          'then its first line shows, and Send stays where it was.', (
        tester,
      ) async {
        setSideways(tester);
        await pumpApp(
          tester,
          backend: FakeBackend(
            chats: ChatState.atRest,
            threads: {ChatState.search.id: ChatState.searchThread},
          ),
        );
        openChat(tester, ChatState.search.id);
        await settle(tester);
        setKeyboard(tester, 200);
        await tester.pump();
        await tester.enterText(draftField, twelveLines.join('\n'));
        await settle(tester);
        final sendBefore = tester.getRect(send);

        await tester.dragFrom(
          tester.getRect(draftField).center,
          const Offset(0, 400),
        );
        await settle(tester);

        final field = tester.getRect(draftField);
        final first = caretAt(tester, 0);
        expect(first.top, greaterThanOrEqualTo(field.top));
        expect(first.bottom, lessThanOrEqualTo(field.bottom));
        expect(tester.getRect(send), sendBefore);
      });
    },
  );

  testWidgets(
    'Given Search\'s chat open on a phone 360 px tall turned sideways, above a 220 px keyboard, '
    'when its draft grows to four lines, '
    'then nothing overflows, and its last line and Send stand whole above the keyboard, its header out of their way (A418).',
    (tester) async {
      setShortSideways(tester);
      await pumpApp(
        tester,
        backend: FakeBackend(
          chats: ChatState.atRest,
          threads: {ChatState.search.id: ChatState.searchThread},
        ),
      );
      openChat(tester, ChatState.search.id);
      await settle(tester);
      setKeyboard(tester, 220);
      await tester.pump();
      const draft = 'First line\nSecond line\nThird line\nFourth line';

      await tester.enterText(draftField, draft);
      await settle(tester);

      expect(tester.takeException(), isNull);
      expect(searchName.hitTestable(), findsNothing);
      final last = caretAt(tester, draft.length);
      expect(last.top, greaterThanOrEqualTo(tester.getRect(draftField).top));
      expect(last.bottom, lessThanOrEqualTo(tester.getRect(send).top));
      final sendRect = tester.getRect(send);
      expect(
        sendRect.top,
        greaterThanOrEqualTo(tester.getRect(find.byType(ThreadView)).top),
      );
      expect(sendRect.bottom, lessThanOrEqualTo(shortSideways.height - 220));
    },
  );

  testWidgets(
    'Given Design pages open on a phone 360 px tall turned sideways, its agent working, above a 220 px keyboard, '
    'when its draft grows to four lines, '
    'then nothing overflows.',
    (tester) async {
      setShortSideways(tester);
      await pumpApp(
        tester,
        backend: FakeBackend(
          chats: [
            for (final chat in ChatState.chats)
              if (chat.id == ChatState.designPages.id)
                ChatState.designPages.copyWith(
                  status: 'Drawing the Projects view',
                )
              else
                chat,
          ],
        ),
      );
      openChat(tester, ChatState.designPages.id);
      // Its agent works, so its avatar moves on: the window never rests.
      await tester.pump();
      await tester.pump(motionLimit);
      setKeyboard(tester, 220);
      await tester.pump();

      await tester.enterText(
        draftField,
        'First line\nSecond line\nThird line\nFourth line',
      );
      await tester.pump();

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Given Search\'s chat open on a phone 360 px tall turned sideways, '
    'when a keyboard comes up that leaves only 16 px over it, '
    'then nothing overflows.',
    (tester) async {
      setShortSideways(tester);
      await pumpApp(
        tester,
        backend: FakeBackend(
          chats: ChatState.atRest,
          threads: {ChatState.search.id: ChatState.searchThread},
        ),
      );
      openChat(tester, ChatState.search.id);
      await settle(tester);

      setKeyboard(tester, shortSideways.height - shortBars.top - 16);
      await tester.pump();

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Given Retry fix\'s agent\'s screen open on a phone 360 px tall turned sideways, '
    'when a 220 px keyboard comes up, '
    'then nothing overflows, and its box stands uncut above the keyboard, as a chat\'s composer does.',
    (tester) async {
      setShortSideways(tester);
      final backend = FakeBackend(
        chats: FailedState.atRest(FailedState.blocked),
        threads: {ChatState.retryFix.id: FailedState.thread},
      )..screens[ChatState.retryFix.id] = FailedState.screen;
      await pumpApp(tester, backend: backend);
      openChat(tester, ChatState.retryFix.id);
      await settle(tester);
      await tester.tap(find.text('Open its terminal'));
      await settle(tester);
      final box = find.descendant(
        of: find.byType(EmergencyScreen),
        matching: find.byType(MessageBox),
      );

      setKeyboard(tester, 220);
      await tester.pump();

      expect(tester.takeException(), isNull);
      final row = tester.getRect(box);
      expect(drawnShareOf(tester, box), 1);
      expect(row.top, greaterThanOrEqualTo(shortBars.top));
      expect(row.bottom, lessThanOrEqualTo(shortSideways.height - 220));
    },
  );

  testWidgets(
    'Given Retry fix\'s agent\'s screen open on a phone 360 px tall turned sideways, Check the logs. staged in its chat, '
    'when a 220 px keyboard comes up, '
    'then nothing overflows, and its box and the staged tab on it stand uncut above the keyboard.',
    (tester) async {
      setShortSideways(tester);
      final backend = FakeBackend(
        chats: FailedState.atRest(FailedState.blocked),
        threads: {ChatState.retryFix.id: FailedState.thread},
      )..screens[ChatState.retryFix.id] = FailedState.screen;
      backend.stageElsewhere(ChatState.retryFix.id, 'Check the logs.');
      await pumpApp(tester, backend: backend);
      openChat(tester, ChatState.retryFix.id);
      await settle(tester);
      await tester.tap(find.text('Open its terminal'));
      await settle(tester);
      final screen = find.byType(EmergencyScreen);
      final box = find.descendant(
        of: screen,
        matching: find.byType(MessageBox),
      );

      setKeyboard(tester, 220);
      await tester.pump();

      expect(tester.takeException(), isNull);
      expect(
        [drawnShareOf(tester, box), drawnShareOf(tester, stagedTab)],
        [1, 1],
      );
      expect(
        tester.getRect(box).bottom,
        lessThanOrEqualTo(shortSideways.height - 220),
      );
    },
  );

  testWidgets(
    'Given Retry fix\'s agent\'s screen open on a phone 360 px tall turned sideways, Check the logs. staged in its chat, and a 220 px keyboard up for its box, '
    'when you tap the staged tab, '
    'then the keys row glides down as the tab folds, part way at the middle of its motion.',
    (tester) async {
      setShortSideways(tester);
      final backend = FakeBackend(
        chats: FailedState.atRest(FailedState.blocked),
        threads: {ChatState.retryFix.id: FailedState.thread},
      )..screens[ChatState.retryFix.id] = FailedState.screen;
      backend.stageElsewhere(ChatState.retryFix.id, 'Check the logs.');
      await pumpApp(tester, backend: backend);
      openChat(tester, ChatState.retryFix.id);
      await settle(tester);
      await tester.tap(find.text('Open its terminal'));
      await settle(tester);
      final screen = find.byType(EmergencyScreen);
      await tester.tap(
        find.descendant(of: screen, matching: find.byType(MessageBox)),
      );
      setKeyboard(tester, 220);
      await settle(tester);
      final before = tester.getRect(enterKey).top;

      await tester.tap(stagedTab);
      await tester.pump();
      await tester.pump(Motion.full.medium ~/ 2);
      final midway = tester.getRect(enterKey).top;
      await settle(tester);
      final after = tester.getRect(enterKey).top;

      expect(midway, inExclusiveRange(before, after));
    },
  );

  testWidgets(
    "Given Design pages' thread A context with no window open on its own screen on a phone 360 px tall turned sideways, and your reply there refused, "
    'when you open a 180 px keyboard to edit it again, '
    "then nothing overflows, and why it didn't go and Send stand above the keyboard.",
    (tester) async {
      const why =
          "a message you sent before still stands in Claude's terminal: send it again, or clear it there";
      setShortSideways(tester);
      await pumpApp(tester, backend: Threaded.backend()..threadRefusal = why);
      await readDecisions(tester);
      openChat(tester, Threaded.chat.id);
      await settle(tester);
      await goThrough(tester, PanelKind.threads);
      // Its card is taller than the list there: its head at the list's top,
      // clear of what stands over the list's foot.
      await tester.ensureVisible(headOfCard(Threaded.context));
      await settle(tester);
      await tapThenSettle(tester, headOfCard(Threaded.context));
      await tapThenSettle(tester, iconNamed('Open in the panel'));
      final screen = find.byType(ThreadWhole);
      final field = find.descendant(
        of: screen,
        matching: find.byType(EditableText),
      );
      final sendReply = find.descendant(
        of: screen,
        matching: find.byType(SendButton),
      );
      await tester.enterText(field, 'Check the tests.');
      await settle(tester);
      await tester.tap(sendReply);
      await settle(tester);

      await tester.tap(field);
      setKeyboard(tester, 180);
      await settle(tester);

      final keyboardTop = shortSideways.height - 180;
      expect(tester.takeException(), isNull);
      expect(
        tester
            .getRect(
              find.descendant(
                of: screen,
                matching: find.text('Not sent · $why'),
              ),
            )
            .bottom,
        lessThanOrEqualTo(keyboardTop),
      );
      expect(tester.getRect(sendReply).bottom, lessThanOrEqualTo(keyboardTop));
    },
  );
}
