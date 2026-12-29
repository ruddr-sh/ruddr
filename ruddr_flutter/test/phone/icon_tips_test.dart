import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/agent_card.dart';
import 'package:ruddr_flutter/src/shell/copy_button.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart';
import 'package:ruddr_flutter/src/shell/team.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';
import 'package:ruddr_flutter/src/widgets/jump_button.dart';

import '../shell/back_to_yours_test.dart' show answeredAtLength;
import '../shell/copy_test.dart' show answerOpens, codeCopyOf;
import '../shell/note_to_agent_test.dart' show emulator;
import '../shell/notes_test.dart' show textField;
import '../shell/thread_view_test.dart' show messages;
import '../shell/to_the_latest_test.dart' show scrollUp;
import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/keys.dart' show justAbove, justUnder, tipSays;
import '../support/motion.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart'
    show FakePageWeb, doorTo, letPageSettle, startPhoneWithPage, threadsButton;
import '../support/phone.dart';
import '../support/phone_decision.dart' show tapAndSettle;
import '../support/semantics.dart' show heardOf;
import '../support/thread_fixtures.dart';
import '../support/threads.dart';
import 'new_chat_face_test.dart' show appBarFace, openNewChatDrawing;
import 'note_to_agent_test.dart' show kestrelsNotes, openNotesOnThePhone;

// Every icon has its tip on the phone too, shown by a long press anywhere
// in the touch room it takes, past what it draws, as its press is
// (navigation.md, *Doors, menus and keys*, rule 1; L270; A250): a chat's
// doors and its team's faces under its app bar, its agent's avatar, the
// buttons to the latest and to your previous message, a new chat's avatar,
// the ↻ on it (A262), a note's Copy and a code block's, and a page's
// Threads, as its Back and ⋮ have.

/// The thread's round button [label].
Finder jumpButton(String label) => find.byWidgetPredicate(
  (widget) => widget is JumpButton && widget.label == label,
);

/// Presses the phone long at [at], and lets the tip it shows come.
Future<void> pressLongAt(WidgetTester tester, Offset at) async {
  await tester.longPressAt(at);
  await tester.pump();
}

void main() {
  testWidgets('Given Design pages with its threads, on the phone, '
      'when its Threads under the app bar is pressed long just above its face, '
      'then its tip says Threads.', (tester) async {
    await startThreadedPhone(tester, Threaded.backend());

    await pressLongAt(tester, justAbove(tester, doorTo(PanelKind.threads)));

    expect(tipSays(doorTo(PanelKind.threads), 'Threads'), findsOneWidget);
  });

  testWidgets('Given Search open on the phone with its team, '
      'when its team button under the app bar is pressed long just above its faces, '
      'then its tip says Team.', (tester) async {
    setPhoneDrawingSize(tester);
    await pumpApp(tester, backend: FakeBackend(chats: TeamState.atRest));
    await tester.tap(find.text('Search · Larch'));
    await settle(tester);

    await pressLongAt(tester, justAbove(tester, find.byType(TeamButton)));

    expect(tipSays(find.byType(TeamButton), 'Team'), findsOneWidget);
  });

  testWidgets('Given Search open on the phone, '
      "when its agent's avatar in the app bar is pressed long just above it, "
      'then its tip names its agent, Claude.', (tester) async {
    setPhoneDrawingSize(tester);
    await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));
    await showChat(tester, ChatState.search.id);

    await pressLongAt(tester, justAbove(tester, find.byType(AgentAvatar)));

    expect(tipSays(find.byType(AgentAvatar), 'Claude'), findsOneWidget);
  });

  testWidgets(
    'Given Search open on the phone on a thread of 40 messages, scrolled up from its end, '
    'when the button to the latest is pressed long just above it, '
    'then its tip says To the latest.',
    (tester) async {
      setPhoneDrawingSize(tester);
      await pumpApp(
        tester,
        backend: FakeBackend(
          chats: ChatState.atRest,
          threads: {ChatState.search.id: messages(40)},
        ),
      );
      await showChat(tester, ChatState.search.id);
      await scrollUp(tester, 900);

      await pressLongAt(tester, justAbove(tester, jumpButton('To the latest')));

      expect(
        tipSays(jumpButton('To the latest'), 'To the latest'),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'Given Search open on the phone on three questions of yours answered at length, scrolled up from its end, '
    'when the button to your previous message is pressed long just under it, between it and the button to the latest, '
    'then its tip says Your previous message.',
    (tester) async {
      setPhoneDrawingSize(tester);
      await pumpApp(
        tester,
        backend: FakeBackend(
          chats: ChatState.atRest,
          threads: {ChatState.search.id: answeredAtLength},
        ),
      );
      await showChat(tester, ChatState.search.id);
      await scrollUp(tester, 300);

      await pressLongAt(
        tester,
        justUnder(tester, jumpButton('Your previous message')),
      );

      expect(
        tipSays(jumpButton('Your previous message'), 'Your previous message'),
        findsOneWidget,
      );
    },
  );

  testWidgets('Given a new chat opened with + on the phone, '
      'when the ↻ on its avatar is pressed long just under it, '
      'then its tip says Another face.', (tester) async {
    await openNewChatDrawing(tester, seeds: ['as56', 'b7k2']);
    final spin = find.descendant(
      of: appBarFace,
      matching: findGlyph(Glyphs.spin),
    );

    await pressLongAt(tester, justUnder(tester, spin));

    expect(tipSays(spin, 'Another face'), findsOneWidget);
  });

  testWidgets(
    "Given kestrel's Notes open from Projects on the phone, its first note open, "
    'when its Copy is pressed long just above it, '
    'then its tip says Copy.',
    (tester) async {
      await openNotesOnThePhone(tester, kestrelsNotes());
      await tapAndSettle(tester, textField(emulator));
      final copy = find.descendant(
        of: emulator,
        matching: find.byType(CopyButton),
      );

      await pressLongAt(tester, justAbove(tester, copy));

      expect(tipSays(copy, 'Copy'), findsOneWidget);
    },
  );

  testWidgets(
    "Given Search open on its formatted thread on the phone, the agent's message tapped to show its Copy, "
    "when its code block's Copy is pressed long just above it, "
    'then its tip says Copy the code.',
    (tester) async {
      setPhoneDrawingSize(tester);
      await pumpApp(
        tester,
        backend: FakeBackend(
          chats: ChatState.atRest,
          threads: {ChatState.search.id: FormattedState.thread},
        ),
      );
      await showChat(tester, ChatState.search.id);
      await tester.tap(find.text(answerOpens));
      await settle(tester);

      await pressLongAt(tester, justAbove(tester, codeCopyOf(answerOpens)));

      expect(tipSays(codeCopyOf(answerOpens), 'Copy the code'), findsOneWidget);
    },
  );

  testWidgets(
    "Given Design pages on the phone, the decisions page opened from its card's Open page, "
    "when its bar's Threads is pressed long just under it, "
    'then its tip says Threads.',
    (tester) async {
      await startPhoneWithPage(tester, PagesPage.backend(), FakePageWeb());
      await showChat(tester, PagesPage.chat.id);
      await tester.tap(find.text('Open page'));
      await letPageSettle(tester);

      await pressLongAt(tester, justUnder(tester, threadsButton));

      expect(tipSays(threadsButton, 'Threads'), findsOneWidget);
    },
  );

  testWidgets(
    'Given Design pages on the phone, '
    "when the decisions page is opened from its card's Open page, "
    "then a screen reader hears its bar's Threads once, by its name (A629).",
    (tester) async {
      final reader = tester.ensureSemantics();
      await startPhoneWithPage(tester, PagesPage.backend(), FakePageWeb());
      await showChat(tester, PagesPage.chat.id);

      await tester.tap(find.text('Open page'));
      await letPageSettle(tester);

      expect(
        heardOf(
          tester,
          find.descendant(of: threadsButton, matching: find.byType(Glyph)),
        ),
        (name: 'Threads', tip: '', off: false),
      );
      reader.dispose();
    },
  );
}
