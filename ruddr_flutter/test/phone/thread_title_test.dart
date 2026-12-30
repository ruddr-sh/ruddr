import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat_thread.dart';
import 'package:ruddr_flutter/src/phone/app_bar.dart';
import 'package:ruddr_flutter/src/shell/chat_threads.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart' show PanelKind;
import 'package:ruddr_flutter/src/shell/message_frame.dart';

import '../shell/thread_title_test.dart'
    show
        clickTitle,
        messageIn,
        noThreadYet,
        openedIn,
        question,
        shownIn,
        startUntitled,
        titleFieldOf;
import '../support/app.dart';
import '../support/motion.dart';
import '../support/pages.dart' show goThrough;
import '../support/semantics.dart';
import '../support/thread_fixtures.dart';
import '../support/threads.dart';

// A thread's title on the phone (threads.md, *A title that holds its first
// message whole stands alone*; L165): a thread whose first message is its
// title shows the title alone in its card; on its own screen, a tap on its
// title in the app bar edits it in place, and once it reads anything else,
// the message shows under it.

/// [thread]'s title in the app bar of its own screen.
Finder get barTitle => find.descendant(
  of: find.byType(PhoneAppBar),
  matching: find.byType(ThreadTitle),
);

/// How many of the messages on a thread's own screen say [text].
int messagesOnScreen(String text) => find
    .descendant(
      of: find.byType(ThreadWhole),
      matching: find.byWidgetPredicate(
        (widget) => widget is MessageFrame && widget.text == text,
      ),
    )
    .evaluate()
    .length;

void main() {
  readsSemantics();

  group('Given Design pages with no thread yet, on the phone,', () {
    late FakeBackend backend;

    setUp(() {
      backend = noThreadYet();
    });

    testWidgets('when a thread is started "$question" with no title, '
        'then its card shows those words once, as its title.', (tester) async {
      await startThreadedPhone(tester, backend);

      final thread = await startUntitled(tester, backend, question);

      expect(
        (
          shown: shownIn(thread, question),
          messages: messageIn(thread, question).evaluate().length,
        ),
        (shown: 1, messages: 0),
      );
    });

    testWidgets(
      'when a thread is started with no title, its first message longer than its first words, '
      'then its card shows the message under its title.',
      (tester) async {
        const longer = '$question\nOne tab per query, in a window of its own.';
        await startThreadedPhone(tester, backend);

        final thread = await startUntitled(tester, backend, longer);

        expect(
          (
            title: shownIn(thread, question),
            messages: messageIn(thread, longer).evaluate().length,
          ),
          (title: 1, messages: 1),
        );
      },
    );
  });

  group(
    'Given Design pages with a thread started "$question" with no title, on its own screen on the phone,',
    () {
      late FakeBackend backend;

      setUp(() {
        backend = noThreadYet();
      });

      /// Starts the thread, and opens it on its own screen from its card's
      /// head. Returns it.
      Future<ChatThread> openOnItsScreen(WidgetTester tester) async {
        await startThreadedPhone(tester, backend);
        final thread = await startUntitled(tester, backend, question);
        await tapThenSettle(tester, iconNamed('Open in the panel'));
        return thread;
      }

      testWidgets('when the screen shows, '
          'then the app bar says the question, and no message repeats it.', (
        tester,
      ) async {
        await openOnItsScreen(tester);

        expect(
          (
            bar: find
                .descendant(of: barTitle, matching: find.text(question))
                .evaluate()
                .length,
            messages: messagesOnScreen(question),
          ),
          (bar: 1, messages: 0),
        );
      });

      testWidgets(
        'when its title is tapped in the app bar, "Random tabs" typed and Enter pressed, '
        'then the server is asked for that title, the app bar says it, and the message shows under it.',
        (tester) async {
          final thread = await openOnItsScreen(tester);

          await tester.tap(barTitle);
          await tester.pump();
          await tester.enterText(
            find.descendant(of: barTitle, matching: find.byType(EditableText)),
            'Random tabs',
          );
          await tester.sendKeyEvent(LogicalKeyboardKey.enter);
          await deliver(tester);
          await settle(tester);

          expect(
            (
              asked: backend.threadsRetitled.single,
              bar: find
                  .descendant(of: barTitle, matching: find.text('Random tabs'))
                  .evaluate()
                  .length,
              messages: messagesOnScreen(question),
            ),
            (asked: (thread.id, 'Random tabs'), bar: 1, messages: 1),
          );
        },
      );
    },
  );

  group(
    "Given Design pages' Threads on the phone, Pause beside the name's card at rest in them,",
    () {
      Future<void> open(WidgetTester tester) async {
        await startThreadedPhone(tester, Threaded.backend());
        await goThrough(tester, PanelKind.threads);
        await settle(tester);
      }

      testWidgets("when the card's title is tapped, "
          'then the card opens, its title no field (L748).', (tester) async {
        await open(tester);

        await clickTitle(tester, Threaded.pause);
        await settle(tester);

        expect(openedIn(tester, Threaded.pause), (open: true, fields: 0));
      });

      testWidgets(
        "when the card's title is tapped, and tapped again once the card is open, "
        'then the title turns into a field holding it (L748).',
        (tester) async {
          await open(tester);

          await clickTitle(tester, Threaded.pause);
          await settle(tester);
          await clickTitle(tester, Threaded.pause);

          expect(
            tester
                .widget<EditableText>(titleFieldOf(Threaded.pause))
                .controller
                .text,
            Threaded.pause.topic,
          );
        },
      );
    },
  );
}
