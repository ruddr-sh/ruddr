import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/thread.dart' show YourMessage;
import 'package:ruddr_flutter/src/shell/chat_threads.dart' show ChatThreadLine;
import 'package:ruddr_flutter/src/shell/composer.dart' show SendButton;
import 'package:ruddr_flutter/src/shell/thread_view.dart';
import 'package:ruddr_flutter/src/widgets/control.dart' show Control;

import '../support/app.dart';
import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/selection.dart' show inMenu, selectThenRightClick;
import '../support/system.dart';
import '../support/threads.dart';
import 'far_day_test.dart'
    show
        dragTheThumbTo,
        holdTheThumbTo,
        letGo,
        openScrolledUp,
        openScrolledUpOnThePhone;
import 'chat_head_rows_test.dart' show openInWindow, resizeWindow, teamOfEight;
import 'chat_threads_test.dart' show fieldIn;
import 'scrollbar_test.dart' show daysOfMessages, openSearch, searchOver;

// A thread's line stands under the message it started from (threads.md, *The
// chat shows its line alone*; A544), the moment the thread is there: started
// on this device or on your other one, with the chat open or closed, on its
// last message, on one the chat went on from, or on one a thousand messages
// up. What you read never moves for it, and the chat closed and opened again
// is the same picture.
//
// Search holds forty days of thirty messages of yours each, from Sep 28 to
// today, Nov 6, half an hour apart. Oct 2's are over a thousand up.

/// Search on its forty days, and its map.
FakeBackend longSearch() => searchOver(40, perDay: 30);

/// Starts a thread on Search's message that says [on] from your other device,
/// and lets its line come and rest.
Future<void> startElsewhere(
  WidgetTester tester,
  FakeBackend backend, {
  required String on,
}) async {
  await tellStarted(tester, backend, on: on);
  await settle(tester);
}

/// Starts a thread on Search's message that says [on] from your other device,
/// up to the frame its line comes in.
Future<void> tellStarted(
  WidgetTester tester,
  FakeBackend backend, {
  required String on,
}) async {
  await backend.startThread(
    ChatState.search.id,
    'Who counted these',
    fromItem: daysOfMessages(
      40,
      perDay: 30,
    ).whereType<YourMessage>().singleWhere((message) => message.text == on).id,
  );
  await deliver(tester);
}

/// Goes to [day] in the open Search with its thumb, on the desktop.
Future<void> goTo(WidgetTester tester, String day) async {
  final mouse = await dragTheThumbTo(tester, day);
  await letGo(tester, mouse);
  await deliver(tester);
  await settle(tester);
  await mouse.removePointer();
}

/// Goes to [day] in the open Search with its thumb, on the phone.
Future<void> goToOnThePhone(WidgetTester tester, String day) async {
  final touch = await holdTheThumbTo(tester, day);
  await letGo(tester, touch);
  await deliver(tester);
  await settle(tester);
}

/// The one thread's line the open chat draws.
Finder get theLine => find.descendant(
  of: find.byType(ThreadView),
  matching: find.byType(ChatThreadLine),
);

/// [rect], to a tenth of a pixel.
Rect toTenths(Rect rect) {
  double tenths(double at) => (at * 10).round() / 10;
  return Rect.fromLTRB(
    tenths(rect.left),
    tenths(rect.top),
    tenths(rect.right),
    tenths(rect.bottom),
  );
}

/// The messages the open chat has in sight, each where it stands, to a tenth
/// of a pixel, by its words.
Map<String, Rect> inSight(WidgetTester tester) {
  final view = tester.getRect(find.byType(ThreadView));
  return {
    for (final message
        in find
            .descendant(
              of: find.byType(ThreadView),
              matching: find.textContaining(', message '),
            )
            .evaluate())
      if (tester.getRect(find.byWidget(message.widget)) case final at
          when at.overlaps(view))
        switch (message.widget) {
          Text(:final data?) => data,
          Text(:final textSpan?) => textSpan.toPlainText(),
          _ => '',
        }: toTenths(
          at,
        ),
  };
}

/// The words of the message right over the line.
String overTheLine(WidgetTester tester) {
  final line = tester.getRect(theLine);
  return inSight(tester).entries
      .where((message) => message.value.bottom <= line.top)
      .reduce((a, b) => a.value.bottom > b.value.bottom ? a : b)
      .key;
}

/// The messages in sight under Oct 2's message 9 on both devices.
const underMessage9 = [
  'Oct 2, message 10',
  'Oct 2, message 11',
  'Oct 2, message 12',
  'Oct 2, message 13',
];

/// Oct 2's messages whole in sight on the phone, clear of the row of doors its
/// app bar takes with the chat's first thread.
const wholeOnThePhone = [
  'Oct 2, message 6',
  'Oct 2, message 7',
  'Oct 2, message 8',
  'Oct 2, message 9',
  'Oct 2, message 10',
  'Oct 2, message 11',
  'Oct 2, message 12',
  'Oct 2, message 13',
  'Oct 2, message 14',
];

/// Starts the app on [backend] on the desktop's drawing, Design pages open.
Future<void> startOnTheDesktop(WidgetTester tester, FakeBackend backend) async {
  setDesktopDrawingSize(tester);
  await pumpApp(tester, backend: backend, frame: FakeFrame());
  await showChat(tester, ChatState.designPages.id);
}

/// Starts the app on [backend] on the phone's drawing, its chats on screen.
Future<void> startOnThePhone(WidgetTester tester, FakeBackend backend) async {
  setPhoneDrawingSize(tester);
  await pumpApp(tester, backend: backend);
  await settle(tester);
}

/// Clicks Reply in thread on the message that says [text], and lets the new
/// thread's card open.
Future<void> replyInThreadTo(WidgetTester tester, String text) async {
  await restOn(tester, find.text(text, findRichText: true));
  await tapThenSettle(tester, replyInThreadOn(text));
}

/// Sends the first words of the new thread's card.
Future<void> sendFirstWords(WidgetTester tester) async {
  await tester.enterText(fieldIn(replyCard), 'Who counted these');
  await ctrlEnter(tester);
  await tester.pump();
}

/// Taps the message that says [text] on the phone, which shows its actions.
Future<void> tapMessage(WidgetTester tester, String text) =>
    tapThenSettle(tester, find.text(text, findRichText: true));

/// Starts a thread on the phone from the message that says [text], its actions
/// shown: its screen comes over the chat's.
Future<void> startFromItOnThePhone(WidgetTester tester, String text) async {
  await tapThenSettle(tester, replyInThreadOn(text));
  await tester.enterText(fieldIn(replyCard), 'Who counted these');
  await tester.pump();
  await tapThenSettle(
    tester,
    find.descendant(of: replyCard, matching: find.byType(SendButton)),
  );
}

/// Goes back on the phone from the thread's screen, through the chat's
/// Threads, to Search.
Future<void> backToSearch(WidgetTester tester) async {
  await tester.binding.handlePopRoute();
  await settle(tester);
  await tester.binding.handlePopRoute();
  await settle(tester);
}

/// Holds the words the message that says [text] ends with, and starts a
/// thread on them from their menu.
Future<void> startOnWordsOf(
  WidgetTester tester,
  String text, {
  required String words,
}) async {
  await selectThenRightClick(
    tester,
    find.text(text, findRichText: true),
    words,
  );
  await tester.tap(inMenu('Start a thread'));
  await settle(tester);
}

/// Lets what the server holds back, [held], be told, and what comes rest.
Future<void> tellHeld(WidgetTester tester, Completer<void> held) async {
  await deliver(tester);
  await settle(tester);
  held.complete();
  await deliver(tester);
  await settle(tester);
}

/// Closes Search on the desktop, and opens it again.
Future<void> openSearchAgain(WidgetTester tester) async {
  await showChat(tester, ChatState.designPages.id);
  await showChat(tester, ChatState.search.id);
  await settle(tester);
}

/// How many threads' lines the open chat draws.
int linesDrawn() => theLine.evaluate().length;

/// Where the open chat's messages in sight and its line stand.
Map<String, Rect> picture(WidgetTester tester) => {
  ...inSight(tester),
  'its line': toTenths(tester.getRect(theLine)),
};

/// The box of the line of the thread on [topic], as wide as its words.
Rect lineBox(WidgetTester tester, String topic) => tester.getRect(
  find
      .ancestor(
        of: find.descendant(
          of: find.byType(ChatThreadLine),
          matching: find.text(topic, findRichText: true),
        ),
        matching: find.byType(Control),
      )
      .first,
);

void main() {
  testWidgets(
    "Given Conflict resolution v2 with a thread's line in its chat, its topic cut short in a window 700 wide, "
    'when the window widens to 1280, '
    'then by the next frame the line is as wide as its whole topic, and stands where it stays.',
    (tester) async {
      const topic = 'Back off on an empty queue';
      await openInWindow(tester, teamOfEight(), width: 700);
      final before = lineBox(tester, topic);

      resizeWindow(tester, 1280);
      await tester.pump();
      await tester.pump();
      final next = lineBox(tester, topic);
      await settle(tester);
      final stays = lineBox(tester, topic);

      expect(
        (next: next, wider: stays.width > before.width),
        (next: stays, wider: true),
      );
    },
  );

  group('Given Search closed on the desktop, its last two messages yours,', () {
    late FakeBackend backend;

    setUp(() => backend = longSearch());

    testWidgets(
      'when a thread is started on the one before its last on your phone, and Search opens, '
      "then the thread's line stands under that message.",
      (tester) async {
        await startOnTheDesktop(tester, backend);

        await startElsewhere(tester, backend, on: 'Nov 6, message 29');
        await showChat(tester, ChatState.search.id);

        expect(overTheLine(tester), 'Nov 6, message 29');
      },
    );

    testWidgets(
      'when a thread is started on the one before its last on your phone, and Search is opened, closed and opened again, '
      'then its messages and the line stand as they did.',
      (tester) async {
        await startOnTheDesktop(tester, backend);

        await startElsewhere(tester, backend, on: 'Nov 6, message 29');
        await showChat(tester, ChatState.search.id);
        final first = picture(tester);
        await showChat(tester, ChatState.designPages.id);
        await showChat(tester, ChatState.search.id);

        expect(picture(tester), first);
      },
    );
  });

  group('Given Search closed on the phone, its last two messages yours,', () {
    late FakeBackend backend;

    setUp(() => backend = longSearch());

    testWidgets(
      'when a thread is started on the one before its last on your computer, and Search opens, '
      "then the thread's line stands under that message.",
      (tester) async {
        await startOnThePhone(tester, backend);

        await startElsewhere(tester, backend, on: 'Nov 6, message 29');
        await showChat(tester, ChatState.search.id);

        expect(overTheLine(tester), 'Nov 6, message 29');
      },
    );

    testWidgets(
      'when a thread is started on its last message on your computer, and Search opens, '
      "then the thread's line stands under that message.",
      (tester) async {
        await startOnThePhone(tester, backend);

        await startElsewhere(tester, backend, on: 'Nov 6, message 30');
        await showChat(tester, ChatState.search.id);

        expect(overTheLine(tester), 'Nov 6, message 30');
      },
    );
  });

  group('Given Search open on the desktop, at its foot,', () {
    late FakeBackend backend;

    setUp(() => backend = longSearch());

    testWidgets('when a thread is started on its last message on your phone, '
        "then the thread's line stands under that message.", (tester) async {
      await openSearch(tester, backend);

      await startElsewhere(tester, backend, on: 'Nov 6, message 30');

      expect(overTheLine(tester), 'Nov 6, message 30');
    });

    testWidgets(
      'when a thread is started on a message it went on from on your phone, and its turn moves on, '
      "then the thread's line stands under that message.",
      (tester) async {
        await openSearch(tester, backend);

        await startElsewhere(tester, backend, on: 'Nov 6, message 27');
        backend.turnMoves(ChatState.search.id);
        await deliver(tester);
        await settle(tester);

        expect(overTheLine(tester), 'Nov 6, message 27');
      },
    );

    testWidgets(
      'when a thread is started on your phone on a message a thousand up, not read here yet, and you go to its day, '
      "then the thread's line stands under that message.",
      (tester) async {
        await openScrolledUp(tester, backend);

        await startElsewhere(tester, backend, on: 'Oct 2, message 9');
        await goTo(tester, 'Oct 2');

        expect(overTheLine(tester), 'Oct 2, message 9');
      },
    );
  });

  // A line and its thread come on streams of their own, in either order.
  group('Given Search open on the desktop, no thread in it yet,', () {
    late FakeBackend backend;

    setUp(() => backend = longSearch());

    testWidgets(
      'when a thread is started on its last message on your phone, its line told before it, and Search is closed and opened again, '
      'then one line of it stands there each time.',
      (tester) async {
        final held = Completer<void>();
        backend.threadToldAfter = held.future;
        await openSearch(tester, backend);

        await tellStarted(tester, backend, on: 'Nov 6, message 30');
        await tellHeld(tester, held);
        final then = linesDrawn();
        await openSearchAgain(tester);

        expect((then: then, again: linesDrawn()), (then: 1, again: 1));
      },
    );

    testWidgets(
      'when a thread is started on its last message on your phone, its line told after it, and Search is closed and opened again, '
      'then one line of it stands there each time.',
      (tester) async {
        final held = Completer<void>();
        backend.threadLineAfter = held.future;
        await openSearch(tester, backend);

        await tellStarted(tester, backend, on: 'Nov 6, message 30');
        await tellHeld(tester, held);
        final then = linesDrawn();
        await openSearchAgain(tester);

        expect((then: then, again: linesDrawn()), (then: 1, again: 1));
      },
    );

    testWidgets(
      'when you start a thread by Reply in thread on its last message, its line told before it, and Search is closed and opened again, '
      'then one line of it stands there each time.',
      (tester) async {
        final held = Completer<void>();
        backend.threadToldAfter = held.future;
        await openSearch(tester, backend);

        await replyInThreadTo(tester, 'Nov 6, message 30');
        await sendFirstWords(tester);
        await tellHeld(tester, held);
        final then = linesDrawn();
        await openSearchAgain(tester);

        expect((then: then, again: linesDrawn()), (then: 1, again: 1));
      },
    );

    testWidgets(
      'when you start a thread by Reply in thread on its last message, its line told after it, and Search is closed and opened again, '
      'then one line of it stands there each time.',
      (tester) async {
        final held = Completer<void>();
        backend.threadLineAfter = held.future;
        await openSearch(tester, backend);

        await replyInThreadTo(tester, 'Nov 6, message 30');
        await sendFirstWords(tester);
        await tellHeld(tester, held);
        final then = linesDrawn();
        await openSearchAgain(tester);

        expect((then: then, again: linesDrawn()), (then: 1, again: 1));
      },
    );

    testWidgets(
      'when you start a thread on words you hold in its last message, its line told before it, and Search is closed and opened again, '
      'then one line of it stands there each time.',
      (tester) async {
        final held = Completer<void>();
        backend.threadToldAfter = held.future;
        await openSearch(tester, backend);

        await startOnWordsOf(tester, 'Nov 6, message 30', words: 'message 30');
        await sendFirstWords(tester);
        await tellHeld(tester, held);
        final then = linesDrawn();
        await openSearchAgain(tester);

        expect((then: then, again: linesDrawn()), (then: 1, again: 1));
      },
    );

    testWidgets(
      'when you start a thread on words you hold in its last message, its line told after it, and Search is closed and opened again, '
      'then one line of it stands there each time.',
      (tester) async {
        final held = Completer<void>();
        backend.threadLineAfter = held.future;
        await openSearch(tester, backend);

        await startOnWordsOf(tester, 'Nov 6, message 30', words: 'message 30');
        await sendFirstWords(tester);
        await tellHeld(tester, held);
        final then = linesDrawn();
        await openSearchAgain(tester);

        expect((then: then, again: linesDrawn()), (then: 1, again: 1));
      },
    );
  });

  group(
    'Given Search open on the desktop at Oct 2, a thousand messages up, messages 6 to 13 in sight,',
    () {
      late FakeBackend backend;

      setUp(() => backend = longSearch());

      Future<void> standAtOct2(WidgetTester tester) async {
        await openScrolledUp(tester, backend);
        await goTo(tester, 'Oct 2');
      }

      testWidgets('when a thread is started on message 9 on your phone, '
          "then the thread's line stands under it.", (tester) async {
        await standAtOct2(tester);

        await startElsewhere(tester, backend, on: 'Oct 2, message 9');

        expect(overTheLine(tester), 'Oct 2, message 9');
      });

      testWidgets('when a thread is started on message 9 on your phone, '
          "then what's under the line stands where it did.", (tester) async {
        await standAtOct2(tester);
        final before = inSight(tester);

        await startElsewhere(tester, backend, on: 'Oct 2, message 9');

        final after = inSight(tester);
        expect(
          {for (final under in underMessage9) under: after[under]},
          {for (final under in underMessage9) under: before[under]},
        );
      });

      testWidgets(
        "when a thread's line comes under message 9, "
        'then midway message 9 is on its way up from where it stood to where it rests.',
        (tester) async {
          await standAtOct2(tester);
          double top() => inSight(tester)['Oct 2, message 9']!.top;
          final stood = top();

          await tellStarted(tester, backend, on: 'Oct 2, message 9');
          await tester.pump(midMotion);
          final midway = top();
          await settle(tester);

          expect(midway, inExclusiveRange(top(), stood));
        },
      );

      testWidgets(
        'when a thread is started on message 20, under what is in sight, on your phone, '
        'then nothing in sight moves.',
        (tester) async {
          await standAtOct2(tester);
          final before = inSight(tester);

          await startElsewhere(tester, backend, on: 'Oct 2, message 20');

          expect(inSight(tester), before);
        },
      );

      testWidgets(
        'when a thread is started on a message of Oct 1, above what is in sight, on your phone, '
        'then nothing in sight moves.',
        (tester) async {
          await standAtOct2(tester);
          final before = inSight(tester);

          await startElsewhere(tester, backend, on: 'Oct 1, message 25');

          expect(inSight(tester), before);
        },
      );

      testWidgets('when you start a thread on message 9, '
          "then the thread's line stands under it.", (tester) async {
        await standAtOct2(tester);

        await replyInThreadTo(tester, 'Oct 2, message 9');
        await sendFirstWords(tester);
        await settle(tester);

        expect(overTheLine(tester), 'Oct 2, message 9');
      });

      testWidgets('when you start a thread on message 9, '
          'then message 9 stands where you pressed, midway and at rest.', (
        tester,
      ) async {
        await standAtOct2(tester);
        double top() => inSight(tester)['Oct 2, message 9']!.top;

        await replyInThreadTo(tester, 'Oct 2, message 9');
        final pressed = top();
        await sendFirstWords(tester);
        await tester.pump(midMotion);
        final midway = top();
        await settle(tester);

        expect(midway, moreOrLessEquals(pressed));
        expect(top(), moreOrLessEquals(pressed));
      });

      testWidgets(
        'when you start a thread on message 9, whose line comes while the answer to your start is still on its way, '
        'then its line opens under message 9, which stands where you pressed, midway and at rest.',
        (tester) async {
          backend.threadTakenBack = (
            why: 'Never told here.',
            after: Completer<void>().future,
          );
          await standAtOct2(tester);
          double top() => inSight(tester)['Oct 2, message 9']!.top;

          await replyInThreadTo(tester, 'Oct 2, message 9');
          final pressed = top();
          await sendFirstWords(tester);
          await tester.pump(midMotion);
          final midway = top();
          await settle(tester);

          expect(overTheLine(tester), 'Oct 2, message 9');
          expect((midway, top()), (pressed, pressed));
        },
      );

      testWidgets('when you start a thread on message 9 under reduced motion, '
          'then message 9 stands where you pressed.', (tester) async {
        setReducedMotion(tester);
        await standAtOct2(tester);
        double top() => inSight(tester)['Oct 2, message 9']!.top;

        await replyInThreadTo(tester, 'Oct 2, message 9');
        final pressed = top();
        await sendFirstWords(tester);
        await settle(tester);

        expect(top(), moreOrLessEquals(pressed));
      });

      testWidgets(
        'when a thread is started on message 9 on your phone, and Search is closed and opened again, '
        'then its messages and the line stand as they did.',
        (tester) async {
          await standAtOct2(tester);

          await startElsewhere(tester, backend, on: 'Oct 2, message 9');
          final first = picture(tester);
          await showChat(tester, ChatState.designPages.id);
          await showChat(tester, ChatState.search.id);

          expect(picture(tester), first);
        },
      );

      testWidgets(
        'when Search is closed, a thread is started on message 9 on your phone, and Search is opened again, '
        "then the thread's line stands under it.",
        (tester) async {
          await standAtOct2(tester);

          await showChat(tester, ChatState.designPages.id);
          await startElsewhere(tester, backend, on: 'Oct 2, message 9');
          await showChat(tester, ChatState.search.id);

          expect(overTheLine(tester), 'Oct 2, message 9');
        },
      );
    },
  );

  group(
    'Given Search open on the phone at Oct 2, a thousand messages up, messages 6 to 14 in sight,',
    () {
      late FakeBackend backend;

      setUp(() => backend = longSearch());

      Future<void> standAtOct2(WidgetTester tester) async {
        await openScrolledUpOnThePhone(tester, backend);
        await goToOnThePhone(tester, 'Oct 2');
      }

      testWidgets('when a thread is started on message 9 on your computer, '
          "then the thread's line stands under it.", (tester) async {
        await standAtOct2(tester);

        await startElsewhere(tester, backend, on: 'Oct 2, message 9');

        expect(overTheLine(tester), 'Oct 2, message 9');
      });

      testWidgets('when a thread is started on message 9 on your computer, '
          "then what's under the line stands where it did.", (tester) async {
        await standAtOct2(tester);
        final before = inSight(tester);

        await startElsewhere(tester, backend, on: 'Oct 2, message 9');

        final after = inSight(tester);
        expect(
          {for (final under in underMessage9) under: after[under]},
          {for (final under in underMessage9) under: before[under]},
        );
      });

      testWidgets(
        'when a thread is started on message 20, under what is in sight, on your computer, '
        'then nothing in sight moves.',
        (tester) async {
          await standAtOct2(tester);
          final before = inSight(tester);

          await startElsewhere(tester, backend, on: 'Oct 2, message 20');
          final after = inSight(tester);

          expect(
            {for (final whole in wholeOnThePhone) whole: after[whole]},
            {for (final whole in wholeOnThePhone) whole: before[whole]},
          );
        },
      );

      testWidgets(
        'when a thread is started on a message of Oct 1, above what is in sight, on your computer, '
        'then nothing in sight moves.',
        (tester) async {
          await standAtOct2(tester);
          final before = inSight(tester);

          await startElsewhere(tester, backend, on: 'Oct 1, message 25');
          final after = inSight(tester);

          expect(
            {for (final whole in wholeOnThePhone) whole: after[whole]},
            {for (final whole in wholeOnThePhone) whole: before[whole]},
          );
        },
      );

      testWidgets('when you start a thread on message 9 and go back to Search, '
          "then the thread's line stands under it.", (tester) async {
        await standAtOct2(tester);

        await tapMessage(tester, 'Oct 2, message 9');
        await startFromItOnThePhone(tester, 'Oct 2, message 9');
        await backToSearch(tester);

        expect(overTheLine(tester), 'Oct 2, message 9');
      });

      testWidgets('when you start a thread on message 9 and go back to Search, '
          'then message 9 stands where you pressed.', (tester) async {
        await standAtOct2(tester);

        await tapMessage(tester, 'Oct 2, message 9');
        final pressed = inSight(tester)['Oct 2, message 9'];
        await startFromItOnThePhone(tester, 'Oct 2, message 9');
        await backToSearch(tester);

        expect(inSight(tester)['Oct 2, message 9'], pressed);
      });

      testWidgets(
        'when Search is closed, a thread is started on message 9 on your computer, and Search is opened again, '
        "then the thread's line stands under it.",
        (tester) async {
          await standAtOct2(tester);

          await showChat(tester, ChatState.designPages.id);
          await startElsewhere(tester, backend, on: 'Oct 2, message 9');
          await showChat(tester, ChatState.search.id);

          expect(overTheLine(tester), 'Oct 2, message 9');
        },
      );
    },
  );
}
