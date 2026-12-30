import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat_thread.dart';
import 'package:ruddr_flutter/src/shell/chat_threads.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart' show PanelKind;
import 'package:ruddr_flutter/src/shell/message_frame.dart';
import 'package:ruddr_flutter/src/widgets/fold.dart' show FoldTransition;

import '../support/app.dart';
import '../support/chat_menu.dart' show chooseInChatMenu;
import '../support/files_fixtures.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/pages.dart' show goThrough, letPageSettle;
import '../support/semantics.dart';
import '../support/thread_fixtures.dart';
import '../support/threads.dart';
import 'files_test.dart' show showKestrelFiles, socketPathRows;
import 'sent_shows_threads_test.dart' show fileNoteBackend;

// A thread's title on the desktop (threads.md, *A title that holds its
// first message whole stands alone*; L165): a thread whose first message is
// its title shows the title alone in its card; a click on the title edits
// it in place, and once it reads anything else, the message opens in under
// it; titled blank, it takes its first words again and the message folds
// away. The click that opens its card only opens it, on its title too (L748).

/// The question a thread starts with, short enough to be its title whole.
const question = 'How do I open a random browser tab for a search?';

/// Design pages with no thread yet.
FakeBackend noThreadYet() => FakeBackend(
  chats: [Threaded.chat],
  projects: Projects.all,
  threads: {Threaded.chat.id: Threaded.items},
);

/// Starts a thread from the Threads panel's box with [text] and no title,
/// as New thread in the chat's menu opens it, and lets it show whole in its
/// card. Returns it.
Future<ChatThread> startUntitled(
  WidgetTester tester,
  FakeBackend backend,
  String text,
) async {
  await chooseInChatMenu(tester, 'New thread');
  await tester.enterText(
    find.descendant(of: newThreadBox, matching: find.byType(EditableText)).last,
    text,
  );
  await ctrlEnter(tester);
  await settle(tester);
  return backend.threadsOf(Threaded.chat.id).single;
}

/// How many times [thread]'s card shows [words], its title's and its
/// messages'.
int shownIn(ChatThread thread, String words) => find
    .descendant(
      of: cardOf(thread),
      matching: find.text(words, findRichText: true),
    )
    .evaluate()
    .length;

/// [thread]'s messages in its card that say [text].
Finder messageIn(ChatThread thread, String text) => find.descendant(
  of: cardOf(thread),
  matching: find.byWidgetPredicate(
    (widget) => widget is MessageFrame && widget.text == text,
  ),
);

/// Clicks [thread]'s title in its card's head, and lets its field open.
Future<void> clickTitle(WidgetTester tester, ChatThread thread) async {
  await tester.tap(
    find.descendant(of: cardOf(thread), matching: find.byType(ThreadTitle)),
  );
  await tester.pump();
}

/// The field [thread]'s title turned into.
Finder titleFieldOf(ChatThread thread) => find.descendant(
  of: find.descendant(of: cardOf(thread), matching: find.byType(ThreadTitle)),
  matching: find.byType(EditableText),
);

/// Whether you're in [thread]'s card, which a click on it opened, and how many
/// fields its title is.
({bool open, int fields}) openedIn(WidgetTester tester, ChatThread thread) => (
  open: tester.widget<ThreadCard>(cardOf(thread)).focused,
  fields: titleFieldOf(thread).evaluate().length,
);

/// Types [title] in [thread]'s title's field and presses Enter.
Future<void> keepTitle(
  WidgetTester tester,
  ChatThread thread,
  String title,
) async {
  await tester.enterText(titleFieldOf(thread), title);
  await tester.sendKeyEvent(LogicalKeyboardKey.enter);
  await deliver(tester);
}

void main() {
  readsSemantics();

  group('Given Design pages with no thread yet,', () {
    late FakeBackend backend;

    setUp(() {
      backend = noThreadYet();
    });

    testWidgets('when a thread is started "$question" with no title, '
        'then its card shows those words once, as its title.', (tester) async {
      await startThreaded(tester, backend);

      final thread = await startUntitled(tester, backend, question);

      expect(
        (
          topic: thread.topic,
          shown: shownIn(thread, question),
          messages: messageIn(thread, question).evaluate().length,
        ),
        (topic: question, shown: 1, messages: 0),
      );
    });

    testWidgets(
      'when a thread is started with no title, its first message longer than its first words, '
      'then its card shows the message under its title.',
      (tester) async {
        const longer = '$question\nOne tab per query, in a window of its own.';
        await startThreaded(tester, backend);

        final thread = await startUntitled(tester, backend, longer);

        expect(
          (
            topic: thread.topic,
            title: shownIn(thread, question),
            messages: messageIn(thread, longer).evaluate().length,
          ),
          (topic: question, title: 1, messages: 1),
        );
      },
    );
  });

  group(
    'Given Design pages with a thread started "$question" with no title, whole in its card,',
    () {
      late FakeBackend backend;

      setUp(() {
        backend = noThreadYet();
      });

      testWidgets(
        'when its title is clicked, "Random tabs" typed and Enter pressed, '
        'then the server is asked for that title, and the card says it, '
        'the message under it.',
        (tester) async {
          await startThreaded(tester, backend);
          final thread = await startUntitled(tester, backend, question);

          await clickTitle(tester, thread);
          await keepTitle(tester, thread, 'Random tabs');
          await settle(tester);

          expect(
            (
              asked: backend.threadsRetitled.single,
              title: shownIn(thread, 'Random tabs'),
              messages: messageIn(thread, question).evaluate().length,
            ),
            (asked: (thread.id, 'Random tabs'), title: 1, messages: 1),
          );
        },
      );

      testWidgets(
        'when its title is clicked, "Random tabs" typed and Enter pressed, '
        'then the message opens in under it.',
        (tester) async {
          await startThreaded(tester, backend);
          final thread = await startUntitled(tester, backend, question);

          await clickTitle(tester, thread);
          await tester.enterText(titleFieldOf(thread), 'Random tabs');
          await tester.sendKeyEvent(LogicalKeyboardKey.enter);
          await tester.pump();
          await tester.pump(midMotion);
          final fold = find
              .ancestor(
                of: messageIn(thread, question),
                matching: find.byType(FoldTransition),
              )
              .first;
          final midway = tester.getSize(fold).height;
          await settle(tester);

          expect(midway / tester.getSize(fold).height, inExclusiveRange(0, 1));
        },
      );

      testWidgets(
        'when it is titled "Random tabs", then its title is clicked, cleared and Enter pressed, '
        'then it takes its first words again, and the message folds away.',
        (tester) async {
          await startThreaded(tester, backend);
          final thread = await startUntitled(tester, backend, question);
          await clickTitle(tester, thread);
          await keepTitle(tester, thread, 'Random tabs');
          await settle(tester);

          await clickTitle(tester, thread);
          await keepTitle(tester, thread, '');
          await settle(tester);

          expect(
            (
              asked: backend.threadsRetitled.last,
              shown: shownIn(thread, question),
              messages: messageIn(thread, question).evaluate().length,
            ),
            (asked: (thread.id, null), shown: 1, messages: 0),
          );
        },
      );

      testWidgets(
        'when its title is clicked, "Random tabs" typed and Escape pressed, '
        'then nothing is asked, and the card shows the question once.',
        (tester) async {
          await startThreaded(tester, backend);
          final thread = await startUntitled(tester, backend, question);

          await clickTitle(tester, thread);
          await tester.enterText(titleFieldOf(thread), 'Random tabs');
          await tester.sendKeyEvent(LogicalKeyboardKey.escape);
          await settle(tester);

          expect(
            (
              asked: backend.threadsRetitled.length,
              shown: shownIn(thread, question),
              typed: shownIn(thread, 'Random tabs'),
            ),
            (asked: 0, shown: 1, typed: 0),
          );
        },
      );

      testWidgets('when the server refuses its title "Random tabs", '
          'then the card shows the question once again, as its title.', (
        tester,
      ) async {
        await startThreaded(tester, backend);
        final thread = await startUntitled(tester, backend, question);
        backend.threadRefusal = 'The server went away.';

        await clickTitle(tester, thread);
        await keepTitle(tester, thread, 'Random tabs');
        await settle(tester);

        expect(
          (
            shown: shownIn(thread, question),
            typed: shownIn(thread, 'Random tabs'),
          ),
          (shown: 1, typed: 0),
        );
      });
    },
  );

  testWidgets(
    'Given Design pages with its threads, '
    'when its Threads is clicked, Pause beside the name clicked open and its title then clicked, '
    'then the title turns into a field holding it, in the card shown whole.',
    (tester) async {
      await startThreaded(tester, Threaded.backend());
      await goThrough(tester, PanelKind.threads);
      await settle(tester);

      await tapThenSettle(tester, cardOf(Threaded.pause));
      await clickTitle(tester, Threaded.pause);

      expect(
        (
          field: tester
              .widget<EditableText>(titleFieldOf(Threaded.pause))
              .controller
              .text,
          look: lookOf(tester, Threaded.pause),
        ),
        (field: Threaded.pause.topic, look: ThreadCardLook.whole),
      );
    },
  );

  group(
    "Given kestrel's Files on socket_path.dart, your note's card beside its lines, you in no card,",
    () {
      Future<void> open(WidgetTester tester) async {
        await showKestrelFiles(tester, fileNoteBackend(replies: 1));
        await openInTree(tester, socketPathRows);
      }

      testWidgets("when the card's title is clicked, "
          'then the card opens, its title no field (L748).', (tester) async {
        await open(tester);

        await clickTitle(tester, CodeFiles.macNote);
        await letPageSettle(tester);

        expect(openedIn(tester, CodeFiles.macNote), (open: true, fields: 0));
      });

      testWidgets(
        "when the card's title is clicked, and clicked again once the card is open, "
        'then the title turns into a field holding it (L748).',
        (tester) async {
          await open(tester);

          await clickTitle(tester, CodeFiles.macNote);
          await letPageSettle(tester);
          await clickTitle(tester, CodeFiles.macNote);

          expect(
            tester
                .widget<EditableText>(titleFieldOf(CodeFiles.macNote))
                .controller
                .text,
            CodeFiles.macNote.topic,
          );
        },
      );

      testWidgets(
        'when the mouse rests on the card until it shows whole, and clicks its title, '
        'then the card opens, its title no field (L748).',
        (tester) async {
          await open(tester);

          final mouse = await restOn(tester, cardOf(CodeFiles.macNote));
          final rested = lookOf(tester, CodeFiles.macNote);
          final title = tester.getCenter(headOfCard(CodeFiles.macNote));
          await mouse.moveTo(title);
          await mouse.down(title);
          await mouse.up();
          await letPageSettle(tester);

          expect(
            (rested: rested, now: openedIn(tester, CodeFiles.macNote)),
            (rested: ThreadCardLook.whole, now: (open: true, fields: 0)),
          );
        },
      );
    },
  );
}
