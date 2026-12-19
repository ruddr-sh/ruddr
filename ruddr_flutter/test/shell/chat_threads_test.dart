import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat_thread.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/chat_doors.dart';
import 'package:ruddr_flutter/src/shell/chat_list.dart';
import 'package:ruddr_flutter/src/shell/chat_threads.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart';
import 'package:ruddr_flutter/src/shell/margin.dart';
import 'package:ruddr_flutter/src/shell/open_chat.dart' show openChatIdProvider;
import 'package:ruddr_flutter/src/shell/message_images.dart';
import 'package:ruddr_flutter/src/shell/thread_view.dart';
import 'package:ruddr_flutter/src/theme/motion.dart';
import 'package:ruddr_flutter/src/widgets/pending_dim.dart';
import 'package:ruddr_flutter/src/widgets/unread_dot.dart';

import '../support/app.dart';
import '../support/calls.dart' show containerOf;
import '../support/chat_menu.dart'
    show chooseInChatMenu, menuItem, railRowOf, rightClick;
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/pages.dart';
import '../support/semantics.dart';
import '../support/system.dart';
import '../support/thread_fixtures.dart';
import '../support/threads.dart';
import 'reopen_view_test.dart' show clickReopen;

// A chat's threads (design page 11, lane B; threads.md; A84): each one line
// in the chat under what started it, its dot for a reply you haven't read;
// the chat's third door once it has one, counting those waiting on you,
// and New thread in the chat's menu opening on its box, with no thread
// yet on the box alone (L162); the panel as a
// page's margin in three groups, Waiting on you open, Answered at its line
// until rested on, a thread whole in its card or given the whole panel,
// Resolve; a new thread from the panel's box or from a message's Reply in
// thread; the list's dot and line; and Reopen.

/// The heading of [group] in the Threads panel.
Finder headingOf(String group) => find.descendant(
  of: find.byType(ChatThreads),
  matching: find.text(group.toUpperCase()),
);

/// The field of the box in [of], the last one there.
Finder fieldIn(Finder of) =>
    find.descendant(of: of, matching: find.byType(EditableText)).last;

/// Your question's bubble in the chat.
Finder get askContextBubble => messageOf(Threaded.askContext.text);

/// A reply of yours in A context with no window, 40 lines long.
final longReply = YourMessage(
  id: 'thread:1:y3',
  at: Threaded.at(15, 55),
  text: [
    for (var line = 1; line <= 40; line++) 'Line $line of the reply',
  ].join('\n'),
);

/// The note in a thread that holds the message [id].
Finder noteOf(String id) => find.byWidgetPredicate(
  (widget) =>
      widget is ThreadNote && widget.bubble.blocks.any((item) => item.id == id),
);

/// Design pages with no thread yet, its chat as [Threaded.backend] has it.
FakeBackend noThreadYet() => FakeBackend(
  chats: [Threaded.chat],
  projects: Projects.all,
  threads: {Threaded.chat.id: Threaded.items},
);

/// [thread] once its agent answered your first message in it at 16:02:
/// waiting on you, its reply unread.
ChatThread answered(ChatThread thread) => ChatThread(
  id: thread.id,
  chat: thread.chat,
  number: thread.number,
  topic: thread.topic,
  openedAt: thread.openedAt,
  replies: 1,
  lastAt: Threaded.at(16, 2),
  lastByAgent: true,
  yoursIn: true,
  agentAt: Threaded.at(16, 2),
  waitsOnYou: true,
  unread: true,
);

void main() {
  readsSemantics();

  group('Given Design pages with no thread yet,', () {
    late FakeBackend backend;

    setUp(() {
      backend = noThreadYet();
    });

    testWidgets('when the chat shows, '
        'then its header has no Threads.', (tester) async {
      await startThreaded(tester, backend);

      expect(doorTo(PanelKind.threads), findsNothing);
    });

    testWidgets(
      "when New thread is chosen in its header's ⋯, "
      'then the panel holds Threads with no group, only its box, the cursor in it.',
      (tester) async {
        await startThreaded(tester, backend);

        await chooseInChatMenu(tester, 'New thread');

        expect(
          (
            threads: find.byType(ChatThreads).evaluate().length,
            cards: find.byType(ThreadCard).evaluate().length,
            heads: [
              for (final group in ['Waiting on you', 'Answered', 'Settled'])
                ...headingOf(group).evaluate(),
            ].length,
            focused: tester
                .widget<EditableText>(fieldIn(newThreadBox))
                .focusNode
                .hasFocus,
          ),
          (threads: 1, cards: 0, heads: 0, focused: true),
        );
      },
    );

    testWidgets(
      "when New thread is chosen in its header's ⋯, a title and a message sent from the panel's box, its agent answers, and Escape folds the thread, "
      'then the thread stands under Waiting on you.',
      (tester) async {
        await startThreaded(tester, backend);
        await chooseInChatMenu(tester, 'New thread');
        await writeNewThread(tester);
        await ctrlEnter(tester);
        await settle(tester);

        final started = backend.threadsOf(Threaded.chat.id).single;
        backend.tellThread(answered(started));
        await deliver(tester);
        await settle(tester);
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await settle(tester);

        expect(
          tester.getTopLeft(cardOf(started)).dy,
          greaterThan(tester.getBottomLeft(headingOf('Waiting on you')).dy),
        );
      },
    );

    testWidgets(
      "when New thread is chosen in its header's ⋯ and a message sent from the panel's box, "
      'then its header has Threads.',
      (tester) async {
        await startThreaded(tester, backend);
        await chooseInChatMenu(tester, 'New thread');
        await writeNewThread(tester);
        await ctrlEnter(tester);
        await settle(tester);

        expect(doorTo(PanelKind.threads), findsOneWidget);
      },
    );
  });

  group('Given Design pages with no thread yet, and Sync v2 open,', () {
    late FakeBackend backend;

    setUp(() {
      backend = FakeBackend(
        chats: [Threaded.chat, Threaded.syncV2],
        projects: Projects.all,
        threads: {Threaded.chat.id: Threaded.items},
      );
    });

    testWidgets(
      "when New thread is chosen in Design pages' row's menu, "
      'then Design pages shows with Threads in the panel, the cursor in its box.',
      (tester) async {
        await startThreaded(tester, backend);
        await showChat(tester, Threaded.syncV2Id);

        await rightClick(tester, railRowOf(Threaded.chat.name));
        await settle(tester);
        await tester.tap(menuItem('New thread'));
        await settle(tester);

        final box = find.descendant(
          of: find.byWidgetPredicate(
            (widget) =>
                widget is ChatThreads && widget.chat == Threaded.chat.id,
          ),
          matching: newThreadBox,
        );
        expect(
          (
            open: containerOf(tester).read(openChatIdProvider),
            focused: tester
                .widget<EditableText>(fieldIn(box))
                .focusNode
                .hasFocus,
          ),
          (open: Threaded.chat.id, focused: true),
        );
      },
    );
  });

  group('Given Design pages with its threads,', () {
    late FakeBackend backend;

    setUp(() {
      backend = Threaded.backend();
    });

    testWidgets(
      'when the chat shows, '
      "then A context with no window's line stands under your question, at its end.",
      (tester) async {
        await startThreaded(tester, backend);

        final line = tester.getRect(pillOf(Threaded.context));
        final question = tester.getRect(askContextBubble);
        expect(
          (under: line.top >= question.bottom, end: line.right),
          (under: true, end: question.right),
        );
      },
    );

    testWidgets(
      'when the chat shows, '
      "then A context with no window's line dots the reply you haven't read.",
      (tester) async {
        await startThreaded(tester, backend);

        expect(
          find.descendant(
            of: find.ancestor(
              of: lineOf(Threaded.context),
              matching: find.byType(ChatThreadLine),
            ),
            matching: find.byType(UnreadDot),
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'when the chat shows, '
      'then Done until Clear all stands under "coordinator started a thread".',
      (tester) async {
        await startThreaded(tester, backend);

        final started = tester.getRect(
          find.text('coordinator started a thread').last,
        );
        expect(
          tester.getRect(lineOf(Threaded.done)).top,
          greaterThanOrEqualTo(started.bottom),
        );
      },
    );

    testWidgets(
      "when A context with no window is given the whole panel and New thread is chosen in its header's ⋯, "
      'then the panel holds its cards under their groups, the cursor in the box at its foot.',
      (tester) async {
        await startThreaded(tester, backend);
        await tapThenSettle(tester, lineOf(Threaded.context));
        await tapThenSettle(tester, iconNamed('Open in the panel'));

        await chooseInChatMenu(tester, 'New thread');

        expect(
          (
            whole: find.byType(ThreadWhole).evaluate().length,
            waiting: headingOf('Waiting on you').evaluate().length,
            focused: tester
                .widget<EditableText>(fieldIn(newThreadBox))
                .focusNode
                .hasFocus,
          ),
          (whole: 0, waiting: 1, focused: true),
        );
      },
    );

    testWidgets("when A context with no window's line is clicked, "
        'then its reply is read, and its Threads door counts none.', (
      tester,
    ) async {
      await startThreaded(tester, backend);

      await tapThenSettle(tester, lineOf(Threaded.context));

      expect(
        (
          read: backend.threadsRead.single,
          waiting: tester.widget<ChatDoor>(doorTo(PanelKind.threads)).waiting,
        ),
        (read: Threaded.context.id, waiting: 0),
      );
    });

    testWidgets(
      "when A context with no window's line is clicked, its reply read, "
      'then its card stands under Waiting on you while the panel shows it.',
      (tester) async {
        await startThreaded(tester, backend);

        await tapThenSettle(tester, lineOf(Threaded.context));

        expect(
          (
            read: backend.threadsRead.single,
            group: groupOf(tester, Threaded.context),
          ),
          (read: Threaded.context.id, group: 'Waiting on you'),
        );
      },
    );

    testWidgets(
      "when A context with no window's line is clicked, the panel closed and its Threads clicked again, "
      'then its card stands under Answered.',
      (tester) async {
        await startThreaded(tester, backend);
        await tapThenSettle(tester, lineOf(Threaded.context));

        await tapThenSettle(tester, iconNamed('Close the panel'));
        await goThrough(tester, PanelKind.threads);

        expect(groupOf(tester, Threaded.context), 'Answered');
      },
    );

    testWidgets(
      "when A context with no window's line is clicked, Sync v2 opened and Design pages again, "
      'then its card stands under Answered.',
      (tester) async {
        await startThreaded(tester, backend);
        await tapThenSettle(tester, lineOf(Threaded.context));

        await showChat(tester, Threaded.syncV2Id);
        await showChat(tester, Threaded.chat.id);
        await settle(tester);

        expect(groupOf(tester, Threaded.context), 'Answered');
      },
    );

    testWidgets('when the chat shows, '
        'then its Threads door counts the one thread waiting on you.', (
      tester,
    ) async {
      await startThreaded(tester, backend);

      expect(tester.widget<ChatDoor>(doorTo(PanelKind.threads)).waiting, 1);
    });

    testWidgets(
      'when its Threads is clicked, '
      'then the cards stand under Waiting on you and Answered, in that order, the resolved ones under no head of their own.',
      (tester) async {
        await startThreaded(tester, backend);

        await goThrough(tester, PanelKind.threads);

        final tops = [
          tester.getTopLeft(headingOf('Waiting on you')).dy,
          tester.getTopLeft(cardOf(Threaded.context)).dy,
          tester.getTopLeft(headingOf('Answered')).dy,
          tester.getTopLeft(cardOf(Threaded.done)).dy,
        ];
        expect(tops, orderedEquals([...tops]..sort()));
        expect(headingOf('Settled'), findsNothing);
      },
    );

    testWidgets(
      'when its Threads is clicked, '
      "then A context with no window's card shows its first and last messages, 3 more between.",
      (tester) async {
        await startThreaded(tester, backend);

        await goThrough(tester, PanelKind.threads);
        await settle(tester);

        final card = cardOf(Threaded.context);
        expect(
          (
            first: find
                .descendant(
                  of: card,
                  matching: find.text(
                    Threaded.askContext.text,
                    findRichText: true,
                  ),
                )
                .evaluate()
                .length,
            more: find
                .descendant(of: card, matching: find.text('3 more'))
                .evaluate()
                .length,
            last: find
                .descendant(
                  of: card,
                  matching: find.textContaining('212k', findRichText: true),
                )
                .evaluate()
                .length,
          ),
          (first: 1, more: 1, last: 1),
        );
      },
    );

    testWidgets(
      'when its Threads is clicked and Pause beside the name rested on, '
      'then its card shows whole.',
      (tester) async {
        await startThreaded(tester, backend);
        await goThrough(tester, PanelKind.threads);

        await restOn(tester, cardOf(Threaded.pause));

        expect(lookOf(tester, Threaded.pause), ThreadCardLook.whole);
      },
    );

    testWidgets(
      'when its Threads is clicked and Pause beside the name rested on, '
      "then its card opens from its line, on its way midway and whole by motion.md's limit.",
      (tester) async {
        await startThreaded(tester, backend);
        await goThrough(tester, PanelKind.threads);
        await settle(tester);
        final card = cardOf(Threaded.pause);
        final from = tester.getSize(card).height;

        final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
        addTearDown(mouse.removePointer);
        await mouse.addPointer(location: Offset.zero);
        await mouse.moveTo(tester.getCenter(cardOf(Threaded.pause)));
        await tester.pump(Motion.cardRest);
        await tester.pump(midMotion);
        final midway = tester.getSize(card).height;
        await tester.pump(motionLimit - midMotion);
        final atLimit = tester.getSize(card).height;
        await settle(tester);

        expect(midway, inExclusiveRange(from, atLimit));
        expect(atLimit, tester.getSize(card).height);
      },
    );
    testWidgets("when A context with no window's line is clicked, "
        'then its card shows whole, focused.', (tester) async {
      await startThreaded(tester, backend);

      await tapThenSettle(tester, lineOf(Threaded.context));

      expect(
        (
          shows: panelOf(tester).threadShows,
          look: lookOf(tester, Threaded.context),
        ),
        (shows: ThreadFocus(Threaded.context.id), look: ThreadCardLook.whole),
      );
    });

    testWidgets("when A context with no window's line is clicked, "
        'then the server hears you read it.', (tester) async {
      await startThreaded(tester, backend);

      await tapThenSettle(tester, lineOf(Threaded.context));

      expect(backend.threadsRead, [Threaded.context.id]);
    });

    testWidgets(
      "when A context with no window's line is clicked and Escape pressed, "
      'then its card folds back among the others.',
      (tester) async {
        await startThreaded(tester, backend);
        await tapThenSettle(tester, lineOf(Threaded.context));

        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await settle(tester);

        expect(panelOf(tester).threadShows, const ThreadList());
      },
    );

    testWidgets(
      "when A context with no window's line is clicked and Open in the panel, "
      'then the thread is given the whole panel.',
      (tester) async {
        await startThreaded(tester, backend);
        await tapThenSettle(tester, lineOf(Threaded.context));

        await tapThenSettle(tester, iconNamed('Open in the panel'));

        expect(find.byType(ThreadWhole), findsOneWidget);
      },
    );

    testWidgets(
      "when A context with no window's line is clicked, Open in the panel and ‹ in its bar, "
      'then the thread folds back into its card, whole.',
      (tester) async {
        await startThreaded(tester, backend);
        await tapThenSettle(tester, lineOf(Threaded.context));
        await tapThenSettle(tester, iconNamed('Open in the panel'));

        await tapThenSettle(
          tester,
          find.descendant(
            of: find.byType(ThreadWhole),
            matching: iconNamed('Back to Threads'),
          ),
        );

        expect(panelOf(tester).threadShows, ThreadFocus(Threaded.context.id));
      },
    );

    testWidgets(
      "when A context with no window's line is clicked and its card's Resolve clicked, "
      'then the server resolves it.',
      (tester) async {
        await startThreaded(tester, backend);
        await tapThenSettle(tester, lineOf(Threaded.context));

        await tapThenSettle(tester, iconNamed('Resolve'));

        expect(backend.threadsResolved, [Threaded.context.id]);
      },
    );

    testWidgets(
      "when A context with no window's line is clicked and a reply sent from its card's box, "
      'then the reply goes to the thread.',
      (tester) async {
        await startThreaded(tester, backend);
        await tapThenSettle(tester, lineOf(Threaded.context));

        await tester.enterText(
          fieldIn(cardOf(Threaded.context)),
          'And the tip on the phone?',
        );
        await ctrlEnter(tester);
        await settle(tester);

        expect(backend.threadWrites, [
          (Threaded.context.id, 'And the tip on the phone?'),
        ]);
      },
    );

    testWidgets(
      "when its Threads is clicked and a title and a message sent from the panel's box, "
      'then the server starts a thread with them, from nothing.',
      (tester) async {
        await startThreaded(tester, backend);
        await goThrough(tester, PanelKind.threads);

        await writeNewThread(tester);
        await ctrlEnter(tester);
        await settle(tester);

        expect(backend.threadsStarted, [
          (
            Threaded.chat.id,
            "What goes in round 4's notes, and what waits for round 5?",
            topic: 'Release notes for round 4',
            fromItem: null,
          ),
        ]);
      },
    );

    testWidgets(
      "when its Threads is clicked and a title and a message sent from the panel's box, "
      'then the new thread shows whole in its card.',
      (tester) async {
        await startThreaded(tester, backend);
        await goThrough(tester, PanelKind.threads);

        await writeNewThread(tester);
        await ctrlEnter(tester);
        await settle(tester);

        expect(
          panelOf(tester).threadShows,
          ThreadFocus(backend.threadsOf(Threaded.chat.id).last.id),
        );
      },
    );

    testWidgets(
      "when your ask for the page is rested on and its Reply in thread clicked, "
      'then a new card stands on top, titled by its first words.',
      (tester) async {
        await startThreaded(tester, backend);
        await restOn(
          tester,
          find.text(Threaded.askThreads.text, findRichText: true),
        );

        await tapThenSettle(tester, replyInThreadOn(Threaded.askThreads.text));

        final title = find
            .descendant(of: replyCard, matching: find.byType(EditableText))
            .first;
        expect(
          (
            title: tester.widget<EditableText>(title).controller.text,
            onTop:
                tester.getTopLeft(replyCard).dy <
                tester.getTopLeft(headingOf('Waiting on you')).dy,
          ),
          (title: 'Now the threads page', onTop: true),
        );
      },
    );

    testWidgets(
      "when your ask for the page is rested on and its Reply in thread clicked, "
      "then the ask's ring is drawn as its card opens, on its way midway and whole by motion.md's limit.",
      (tester) async {
        await startThreaded(tester, backend);
        await restOn(
          tester,
          find.text(Threaded.askThreads.text, findRichText: true),
        );

        await tester.tap(replyInThreadOn(Threaded.askThreads.text));
        await tester.pump();
        await tester.pump(midMotion);
        final midway = ringOn(tester, Threaded.askThreads.text);
        await tester.pump(motionLimit - midMotion);
        final atLimit = ringOn(tester, Threaded.askThreads.text);
        await settle(tester);

        expect(midway, inExclusiveRange(0, atLimit));
        expect(atLimit, ringWhole(tester));
      },
    );

    testWidgets(
      "when your ask for the page is rested on, its Reply in thread clicked and Escape pressed, "
      "then the ask's ring is no longer drawn.",
      (tester) async {
        await startThreaded(tester, backend);
        await restOn(
          tester,
          find.text(Threaded.askThreads.text, findRichText: true),
        );
        await tapThenSettle(tester, replyInThreadOn(Threaded.askThreads.text));

        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await settle(tester);

        expect(ringOn(tester, Threaded.askThreads.text), 0);
      },
    );

    testWidgets(
      "when your ask for the page is rested on, its Reply in thread clicked and a first reply sent, "
      'then the server starts a thread from the ask, titled by its first words.',
      (tester) async {
        await startThreaded(tester, backend);
        await restOn(
          tester,
          find.text(Threaded.askThreads.text, findRichText: true),
        );
        await tapThenSettle(tester, replyInThreadOn(Threaded.askThreads.text));

        await tester.enterText(
          fieldIn(replyCard),
          "Start with the levels, then the chat's threads",
        );
        await ctrlEnter(tester);
        await settle(tester);

        expect(backend.threadsStarted, [
          (
            Threaded.chat.id,
            "Start with the levels, then the chat's threads",
            topic: 'Now the threads page',
            fromItem: Threaded.askThreads.id,
          ),
        ]);
      },
    );

    testWidgets('when its agent resolves A context with no window, '
        'then its line folds to Resolved and its topic.', (tester) async {
      await startThreaded(tester, backend);

      backend.tellThread(Threaded.contextResolved);
      await deliver(tester);
      await settle(tester);

      expect(
        find.text('Resolved · ${Threaded.context.topic}', findRichText: true),
        findsOneWidget,
      );
    });

    testWidgets('when its agent resolves A context with no window, '
        'then its Threads door counts none waiting on you.', (tester) async {
      await startThreaded(tester, backend);

      backend.tellThread(Threaded.contextResolved);
      await deliver(tester);
      await settle(tester);

      expect(tester.widget<ChatDoor>(doorTo(PanelKind.threads)).waiting, 0);
    });

    testWidgets(
      'when its Threads is clicked and Pause beside the name rested on, '
      'then it shows whole with no box, inside the margin.',
      (tester) async {
        await startThreaded(tester, backend);
        await goThrough(tester, PanelKind.threads);

        await restOn(tester, cardOf(Threaded.pause));
        await settle(tester);

        final margin = tester.getRect(find.byType(MarginCards));
        final card = tester.getRect(cardOf(Threaded.pause));
        expect(
          (
            look: lookOf(tester, Threaded.pause),
            boxes: find
                .descendant(
                  of: cardOf(Threaded.pause),
                  matching: find.byType(ThreadBox),
                )
                .evaluate()
                .length,
            inside: card.top >= margin.top && card.bottom <= margin.bottom,
          ),
          (look: ThreadCardLook.whole, boxes: 0, inside: true),
        );
      },
    );

    testWidgets(
      "when A context with no window's line is clicked and its agent resolves it, "
      'then its card stays whole in the panel, the latest under Answered, as a card that moved last.',
      (tester) async {
        await startThreaded(tester, backend);
        await tapThenSettle(tester, lineOf(Threaded.context));

        backend.tellThread(Threaded.contextResolved);
        await deliver(tester);
        await settle(tester);

        expect(
          (
            look: lookOf(tester, Threaded.context),
            group: groupOf(tester, Threaded.context),
            first:
                tester.getTopLeft(cardOf(Threaded.context)).dy <
                tester.getTopLeft(cardOf(Threaded.done)).dy,
          ),
          (look: ThreadCardLook.whole, group: 'Answered', first: true),
        );
      },
    );

    testWidgets(
      "when A context with no window's line is clicked and the pointer rests on its agent's last reply, "
      'then its actions are Copy alone, with no Reply in thread.',
      (tester) async {
        await startThreaded(tester, backend);
        await tapThenSettle(tester, lineOf(Threaded.context));

        await restOn(
          tester,
          find.descendant(
            of: cardOf(Threaded.context),
            matching: find.text(
              'The same: 212k beside Send, and its sheet says it.',
              findRichText: true,
            ),
          ),
        );

        expect(
          (
            copy: actionsShownIn(cardOf(Threaded.context), 'Copy'),
            reply: actionsShownIn(cardOf(Threaded.context), 'Reply in thread'),
          ),
          (copy: 1, reply: 0),
        );
      },
    );
  });

  group(
    'Given Design pages with its threads, a picture of yours in A context with no window,',
    () {
      testWidgets("when its line is clicked, "
          'then the picture shows in its card.', (tester) async {
        final backend = Threaded.backend();
        backend.writeToThread(Threaded.context.id, [
          YourMessage(
            id: 'thread:1:y3',
            at: Threaded.at(15, 22),
            text: 'And here? [image 1]',
            images: const ['phone-tip.png'],
          ),
        ]);
        await startThreaded(tester, backend);

        await tapThenSettle(tester, lineOf(Threaded.context));

        expect(
          find.descendant(
            of: cardOf(Threaded.context),
            matching: find.byType(MessageShot),
          ),
          findsOneWidget,
        );
      });
    },
  );

  group(
    "Given Design pages with its threads, their messages held on their way,",
    () {
      // Held in the test's own time, which its pumps run.
      testWidgets("when A context with no window's line is clicked, "
          'then the server hears no read of it.', (tester) async {
        final backend = Threaded.backend()..holdPages();
        await startThreaded(tester, backend);

        await tapThenSettle(tester, lineOf(Threaded.context));

        expect(backend.threadsRead, isEmpty);
      });

      testWidgets(
        "when A context with no window's line is clicked and its messages come, "
        'then the server hears you read it.',
        (tester) async {
          final backend = Threaded.backend()..holdPages();
          await startThreaded(tester, backend);
          await tapThenSettle(tester, lineOf(Threaded.context));

          backend.letPagesCome();
          await deliver(tester);
          await settle(tester);

          expect(backend.threadsRead, [Threaded.context.id]);
        },
      );
    },
  );

  group(
    'Given Design pages with its threads, A context with no window shown whole in its card and read,',
    () {
      testWidgets(
        "when its row says its agent replied before the reply's words come, "
        'then the server hears no new read of it.',
        (tester) async {
          final backend = Threaded.backend();
          await startThreaded(tester, backend);
          await tapThenSettle(tester, lineOf(Threaded.context));

          backend.tellThread(Threaded.contextReplied);
          await deliver(tester);
          await settle(tester);

          expect(backend.threadsRead, [Threaded.context.id]);
        },
      );

      testWidgets(
        "when its row says its agent replied and the reply's words come after it, "
        'then the server hears you read it again.',
        (tester) async {
          final backend = Threaded.backend();
          await startThreaded(tester, backend);
          await tapThenSettle(tester, lineOf(Threaded.context));

          backend.tellThread(Threaded.contextReplied);
          await deliver(tester);
          await settle(tester);
          backend.writeToThread(Threaded.context.id, [Threaded.laterReply]);
          await deliver(tester);
          await settle(tester);

          expect(backend.threadsRead, [
            Threaded.context.id,
            Threaded.context.id,
          ]);
        },
      );
    },
  );

  group(
    'Given Design pages with its threads, A context with no window given the whole panel and read,',
    () {
      testWidgets(
        "when its row says its agent replied before the reply's words come, "
        'then the server hears no new read of it.',
        (tester) async {
          final backend = Threaded.backend();
          await startThreaded(tester, backend);
          await tapThenSettle(tester, lineOf(Threaded.context));
          await tapThenSettle(tester, iconNamed('Open in the panel'));

          backend.tellThread(Threaded.contextReplied);
          await deliver(tester);
          await settle(tester);

          expect(backend.threadsRead, [Threaded.context.id]);
        },
      );

      testWidgets(
        "when its row says its agent replied and the reply's words come after it, "
        'then the server hears you read it again.',
        (tester) async {
          final backend = Threaded.backend();
          await startThreaded(tester, backend);
          await tapThenSettle(tester, lineOf(Threaded.context));
          await tapThenSettle(tester, iconNamed('Open in the panel'));

          backend.tellThread(Threaded.contextReplied);
          await deliver(tester);
          await settle(tester);
          backend.writeToThread(Threaded.context.id, [Threaded.laterReply]);
          await deliver(tester);
          await settle(tester);

          expect(backend.threadsRead, [
            Threaded.context.id,
            Threaded.context.id,
          ]);
        },
      );

      testWidgets(
        'when a long reply of yours comes at its foot, '
        "then it opens with its foot where it rests, there midway as by motion.md's limit.",
        (tester) async {
          final backend = Threaded.backend();
          await startThreaded(tester, backend);
          await tapThenSettle(tester, lineOf(Threaded.context));
          await tapThenSettle(tester, iconNamed('Open in the panel'));

          backend.writeToThread(Threaded.context.id, [longReply]);
          await deliver(tester);
          await tester.pump(midMotion);
          final midway = tester.getBottomLeft(noteOf(longReply.id)).dy;
          await tester.pump(motionLimit - midMotion);
          final atLimit = tester.getBottomLeft(noteOf(longReply.id)).dy;
          await settle(tester);

          expect(midway, closeTo(atLimit, .01));
        },
      );
    },
  );

  group(
    'Given Design pages with its threads, your replies in them held on their way,',
    () {
      testWidgets(
        "when A context with no window's line is clicked and a reply sent from its card's box, "
        'then the reply shows dimmed in its card while it is on its way.',
        (tester) async {
          final backend = Threaded.backend()..holdWrites();
          await startThreaded(tester, backend);
          await tapThenSettle(tester, lineOf(Threaded.context));

          await tester.enterText(
            fieldIn(cardOf(Threaded.context)),
            'And the tip on the phone?',
          );
          await ctrlEnter(tester);
          await settle(tester);

          expect(
            tester
                .widget<PendingDim>(
                  find
                      .ancestor(
                        of: find.descendant(
                          of: cardOf(Threaded.context),
                          matching: find.text(
                            'And the tip on the phone?',
                            findRichText: true,
                          ),
                        ),
                        matching: find.byType(PendingDim),
                      )
                      .first,
                )
                .on,
            isTrue,
          );
        },
      );
    },
  );

  group(
    "Given Design pages, its row's news a reply in A context with no window,",
    () {
      testWidgets('when the list of chats shows, '
          'then its row says which thread has news, and coordinator replied.', (
        tester,
      ) async {
        final backend = Threaded.backend();
        await startThreaded(tester, backend);

        backend.chats = [Threaded.chat.copyWith(newsThread: Threaded.context)];
        await deliver(tester);

        expect(
          find.descendant(
            of: find.byType(ChatRow),
            matching: find.text(
              'Thread · A context with no window: coordinator replied',
            ),
          ),
          findsOneWidget,
        );
      });
    },
  );

  group(
    'Given the system turns animations off, and Design pages with its threads,',
    () {
      testWidgets(
        'when its Threads is clicked and Pause beside the name rested on, '
        'then one frame shows its card whole, as it stays.',
        (tester) async {
          setReducedMotion(tester);
          await startThreaded(tester, Threaded.backend());
          await goThrough(tester, PanelKind.threads);
          await settle(tester);
          final card = cardOf(Threaded.pause);

          final mouse = await tester.createGesture(
            kind: PointerDeviceKind.mouse,
          );
          addTearDown(mouse.removePointer);
          await mouse.addPointer(location: Offset.zero);
          await mouse.moveTo(tester.getCenter(card));
          await tester.pump(Motion.cardRest);
          final first = (
            look: lookOf(tester, Threaded.pause),
            rect: tester.getRect(card),
          );
          await tester.pump(motionLimit);

          expect(first, (
            look: ThreadCardLook.whole,
            rect: tester.getRect(card),
          ));
        },
      );

      testWidgets(
        "when your ask for the page is rested on and its Reply in thread clicked, "
        "then one frame draws the ask's ring whole.",
        (tester) async {
          setReducedMotion(tester);
          await startThreaded(tester, Threaded.backend());
          await restOn(
            tester,
            find.text(Threaded.askThreads.text, findRichText: true),
          );

          await tester.tap(replyInThreadOn(Threaded.askThreads.text));
          await tester.pump();

          expect(ringOn(tester, Threaded.askThreads.text), ringWhole(tester));
        },
      );

      testWidgets(
        "when A context with no window's line is clicked, Open in the panel and a long reply of yours comes at its foot, "
        'then one frame shows it with its foot where it stays.',
        (tester) async {
          setReducedMotion(tester);
          final backend = Threaded.backend();
          await startThreaded(tester, backend);
          await tapThenSettle(tester, lineOf(Threaded.context));
          await tapThenSettle(tester, iconNamed('Open in the panel'));

          backend.writeToThread(Threaded.context.id, [longReply]);
          await deliver(tester);
          final first = tester.getBottomLeft(noteOf(longReply.id)).dy;
          await settle(tester);

          expect(first, tester.getBottomLeft(noteOf(longReply.id)).dy);
        },
      );

      testWidgets(
        "when A context with no window's line is clicked and its agent resolves it, "
        'then one frame puts its card where it stays in Settled.',
        (tester) async {
          setReducedMotion(tester);
          final backend = Threaded.backend();
          await startThreaded(tester, backend);
          await tapThenSettle(tester, lineOf(Threaded.context));

          backend.tellThread(Threaded.contextResolved);
          await deliver(tester);
          final first = tester.getTopLeft(cardOf(Threaded.context)).dy;
          await settle(tester);

          expect(first, tester.getTopLeft(cardOf(Threaded.context)).dy);
        },
      );
    },
  );

  group(
    'Given Design pages with its threads, in a desktop window with another build installed,',
    () {
      testWidgets(
        "when A context with no window's line is clicked, Reopen is clicked and the app it starts comes up, "
        'then the thread shows whole in its card again.',
        (tester) async {
          final backend = Threaded.backend();
          final install = FakeInstall(build: 'b2');
          await startWithPage(
            tester,
            backend,
            FakePageWeb(),
            frame: FakeFrame(),
            overrides: runningBuild('b1', install: install),
          );
          await tapThenSettle(tester, lineOf(Threaded.context));

          final args = await clickReopen(tester, install);
          await startReopened(
            tester,
            args,
            backend: backend,
            frame: FakeFrame(),
            web: FakePageWeb(),
          );

          expect(panelOf(tester).threadShows, ThreadFocus(Threaded.context.id));
        },
      );
    },
  );
}
