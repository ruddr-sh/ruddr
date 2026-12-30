import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/phone/chat_screen.dart';
import 'package:ruddr_flutter/src/phone/home.dart';
import 'package:ruddr_flutter/src/phone/pair_with_pc.dart' show TypeItScreen;
import 'package:ruddr_flutter/src/shell/composer.dart' show MessageBox;
import 'package:ruddr_flutter/src/shell/decisions_state.dart' show PanelKind;
import 'package:ruddr_flutter/src/widgets/buttons.dart' show Button;

import '../shell/chat_threads_test.dart' show fieldIn;
import '../shell/copy_test.dart' show answerOpens, copyOf;
import '../shell/team_lines_test.dart' show clipboardOf;
import '../support/app.dart';
import '../support/decision_fixtures.dart' show DecisionsPage;
import '../support/fixtures.dart';
import '../support/focus.dart' show chatRowOf;
import '../support/motion.dart';
import '../support/page_fixtures.dart' show PagesPage;
import '../support/pages.dart'
    show
        FakePageWeb,
        doorTo,
        openPageIn,
        openThreads,
        startPhoneWithPage,
        theSheet;
import '../support/pair_with_pc.dart';
import '../support/phone.dart';
import '../support/phone_decision.dart' show showOverChat;
import '../support/semantics.dart' show readsSemantics;
import '../support/thread_fixtures.dart';
import '../support/threads.dart'
    show cardOf, contextBoxField, newThreadBox, startThreadedPhone;
import '../support/way_back.dart' show phoneShows;

// Ruddr on a tablet, an unfolded phone and a Chromebook is the phone's,
// whatever the room (A655; shell.md, *Sideways, a phone keeps the phone's
// frame*): it pairs, Back goes back, a hold and a tap open what they open on
// a phone, and nothing changes frame as a phone unfolds or a window is
// dragged.

/// A tablet's screen, held on its side.
const tablet = Size(1280, 800);

/// A folding phone's inner screen, unfolded, and its cover, folded.
const unfolded = Size(841, 673);
const folded = Size(412, 915);

/// Starts Ruddr on a tablet on [backend], and lets its first lists come.
Future<void> startOnTablet(WidgetTester tester, FakeBackend backend) async {
  setWindowSize(tester, tablet);
  await pumpApp(tester, backend: backend, onPhone: true);
  await readDecisions(tester);
}

/// The screen turns [size] large, and what that moves comes to rest.
Future<void> becomes(WidgetTester tester, Size size) async {
  setWindowSize(tester, size);
  await tester.pump();
  await settle(tester);
}

/// Presses the system's Back, and waits out what it moves.
Future<void> pressBack(WidgetTester tester) async {
  await tester.binding.handlePopRoute();
  await settle(tester);
}

/// Where you write in the chat's box.
Finder get box => find.descendant(
  of: find.byType(MessageBox),
  matching: find.byType(EditableText),
);

/// Writes 'Keep the fi' in [field] with the keyboard, the cursor after Keep.
Future<void> writeIn(WidgetTester tester, Finder field) async {
  await tester.showKeyboard(field);
  tester.testTextInput.updateEditingValue(
    const TextEditingValue(
      text: 'Keep the fi',
      selection: TextSelection.collapsed(offset: 4),
    ),
  );
  await settle(tester);
}

/// What's written in [field], where the cursor stands, and whether the
/// keyboard is up for it.
({String words, int cursor, bool keyboard}) writing(
  WidgetTester tester,
  Finder field,
) {
  final EditableText(:controller, :focusNode) = tester.widget(field);
  return (
    words: controller.text,
    cursor: controller.selection.baseOffset,
    keyboard: focusNode.hasFocus && tester.testTextInput.isVisible,
  );
}

/// The screens that stand open, Home first, as Back takes them off.
String openOn(WidgetTester tester) => phoneStack(tester).join(', ');

void main() {
  readsSemantics();

  testWidgets('Given a tablet that keeps no PC, '
      "when 192.168.1.23:8744 and KTF 4QX are typed in Type it and Pair is tapped, "
      'then it is paired, and Home shows (A655).', (tester) async {
    await showPairingPhone(
      tester,
      unpairedPhone(),
      scanner: StillScanner(),
      size: tablet,
    );

    await tapAndSlide(tester, find.text('Type it instead'));
    await typeIn(tester, 'Address', '192.168.1.23:8744');
    await typeIn(tester, 'Code', 'KTF 4QX');
    await tapAndSlide(
      tester,
      find.descendant(
        of: find.byType(TypeItScreen),
        matching: find.widgetWithText(Button, 'Pair'),
      ),
    );
    await settle(tester);

    expect(
      (
        home: find.byType(Home).evaluate().length,
        search: chatRowOf('Search').evaluate().length,
      ),
      (home: 1, search: 1),
    );
  });

  testWidgets('Given a chat open on a tablet, '
      'when Back is pressed, '
      'then Home shows (A655).', (tester) async {
    await startOnTablet(tester, FakeBackend(chats: ChatState.atRest));
    await showChat(tester, ChatState.search.id);

    final open = phoneShows(tester);
    await pressBack(tester);

    // The chat stays built, out of sight under Home (A131).
    expect(
      (
        open: open,
        shows: phoneShows(tester),
        rows: chatRowOf('Search').hitTestable().evaluate().length,
      ),
      (open: 'Search', shows: 'Home', rows: 1),
    );
  });

  testWidgets("Given a chat's Threads open on a tablet, "
      'when Back is pressed, '
      'then its chat shows (A655).', (tester) async {
    await startThreadedPhone(tester, Threaded.backend(), size: tablet);
    await tester.tap(doorTo(PanelKind.threads));
    await settle(tester);

    final open = openOn(tester);
    await pressBack(tester);

    expect(
      (open, openOn(tester)),
      ('Home, ChatScreen, ThreadsScreen', 'Home, ChatScreen'),
    );
  });

  testWidgets('Given a decision open over its chat on a tablet, '
      'when Back is pressed, '
      'then its chat shows (A655).', (tester) async {
    await startOnTablet(tester, DecisionsPage.backend());
    await showChat(tester, DecisionsPage.designPages.id);
    await showOverChat(
      tester,
      DecisionsPage.p8.id,
      DecisionsPage.designPages.id,
    );

    final open = openOn(tester);
    await pressBack(tester);

    expect(
      (open, openOn(tester)),
      ('Home, ChatScreen, DecisionScreen', 'Home, ChatScreen'),
    );
  });

  testWidgets('Given a page open over its chat on a tablet, '
      'when Back is pressed, '
      'then its chat shows (A655).', (tester) async {
    await startPhoneWithPage(
      tester,
      PagesPage.backend(),
      FakePageWeb(),
      size: tablet,
    );
    await showChat(tester, PagesPage.chat.id);
    await openPageIn(tester);

    final open = openOn(tester);
    await pressBack(tester);

    expect(
      (open, openOn(tester)),
      ('Home, ChatScreen, PageScreen', 'Home, ChatScreen'),
    );
  });

  testWidgets("Given an agent's screen open over its chat on a tablet, "
      'when Back is pressed, '
      'then its chat shows (A655).', (tester) async {
    await startOnTablet(
      tester,
      FakeBackend(
        chats: FailedState.atRest(FailedState.blocked),
        threads: {ChatState.retryFix.id: FailedState.thread},
      )..screens[ChatState.retryFix.id] = FailedState.screen,
    );
    await showChat(tester, ChatState.retryFix.id);
    await tester.tap(find.text('Open its terminal'));
    await settle(tester);

    final open = openOn(tester);
    await pressBack(tester);

    expect(
      (open, openOn(tester)),
      ('Home, ChatScreen, EmergencyScreen', 'Home, ChatScreen'),
    );
  });

  testWidgets('Given Home on a tablet, '
      "when a chat's row is held, "
      'then its menu opens, with Archive in it (A655).', (tester) async {
    await startOnTablet(tester, FakeBackend(chats: ChatState.atRest));

    await tester.longPress(chatRowOf('Search'));
    await settle(tester);

    expect(find.text('Archive').hitTestable(), findsOneWidget);
  });

  testWidgets('Given a chat open on a tablet, '
      "when its agent's message is tapped, and its Copy, "
      'then the clipboard holds the message as written (A655).', (
    tester,
  ) async {
    final copied = clipboardOf(tester);
    await startOnTablet(
      tester,
      FakeBackend(
        chats: ChatState.atRest,
        threads: {ChatState.search.id: FormattedState.thread},
      ),
    );
    await showChat(tester, ChatState.search.id);

    await tester.tap(find.text(answerOpens));
    await settle(tester);
    await tester.tap(copyOf(answerOpens));
    await settle(tester);

    expect(copied, [FormattedState.answer.text]);
  });

  group(
    "Given a folding phone unfolded, Search open on it, and 'Keep the fi' written in its box, the cursor after Keep,",
    () {
      Future<void> write(WidgetTester tester) async {
        setWindowSize(tester, unfolded);
        await pumpApp(
          tester,
          backend: FakeBackend(chats: ChatState.atRest),
          onPhone: true,
        );
        await showChat(tester, ChatState.search.id);
        await writeIn(tester, box);
      }

      testWidgets('when it is folded, '
          'then the box holds the words, the cursor and the keyboard (A655).', (
        tester,
      ) async {
        await write(tester);

        await becomes(tester, folded);

        expect(writing(tester, box), (
          words: 'Keep the fi',
          cursor: 4,
          keyboard: true,
        ));
      });

      testWidgets('when it is folded and unfolded again, '
          'then the box holds the words, the cursor and the keyboard (A655).', (
        tester,
      ) async {
        await write(tester);

        await becomes(tester, folded);
        await becomes(tester, unfolded);

        expect(writing(tester, box), (
          words: 'Keep the fi',
          cursor: 4,
          keyboard: true,
        ));
      });
    },
  );

  testWidgets(
    "Given a chat's Threads open on a folding phone, folded, and 'Keep the fi' written in the new thread's box, the cursor after Keep, "
    'when it is unfolded and folded again, '
    'then the box holds the words, the cursor and the keyboard at each (A655).',
    (tester) async {
      await startThreadedPhone(tester, Threaded.backend(), size: folded);
      await tester.tap(doorTo(PanelKind.threads));
      await settle(tester);
      final field = fieldIn(newThreadBox);
      await writeIn(tester, field);

      await becomes(tester, unfolded);
      final open = writing(tester, field);
      await becomes(tester, folded);

      const kept = (words: 'Keep the fi', cursor: 4, keyboard: true);
      expect((open, writing(tester, field)), (kept, kept));
    },
  );

  testWidgets(
    "Given a thread open in a chat's Threads on a folding phone, folded, and 'Keep the fi' written in its reply, the cursor after Keep, "
    'when it is unfolded and folded again, '
    'then the reply holds the words, the cursor and the keyboard at each (A655).',
    (tester) async {
      await startThreadedPhone(tester, Threaded.backend(), size: folded);
      await tester.tap(doorTo(PanelKind.threads));
      await settle(tester);
      await tester.tap(cardOf(Threaded.context));
      await settle(tester);
      await writeIn(tester, contextBoxField);

      await becomes(tester, unfolded);
      final open = writing(tester, contextBoxField);
      await becomes(tester, folded);

      const kept = (words: 'Keep the fi', cursor: 4, keyboard: true);
      expect((open, writing(tester, contextBoxField)), (kept, kept));
    },
  );

  testWidgets(
    "Given Type it on a folding phone, folded, KTF 4 typed in its Code, "
    'when it is unfolded and folded again, '
    'then Code holds what was typed and the keyboard at each (A655).',
    (tester) async {
      await showPairingPhone(
        tester,
        unpairedPhone(),
        scanner: StillScanner(),
        size: folded,
      );
      await tapAndSlide(tester, find.text('Type it instead'));
      final code = typedField('Code');
      await tester.showKeyboard(code);
      await tester.enterText(code, 'KTF 4');
      await deliver(tester);
      final typed = writing(tester, code);

      await becomes(tester, unfolded);
      final open = writing(tester, code);
      await becomes(tester, folded);

      expect(
        (keyboard: typed.keyboard, open: open, folded: writing(tester, code)),
        (keyboard: true, open: typed, folded: typed),
      );
    },
  );

  testWidgets("Given a page's Threads sheet open on a folding phone, folded, "
      'when it is unfolded, '
      'then the page and its sheet stand open still (A655).', (tester) async {
    await startPhoneWithPage(
      tester,
      PagesPage.backend(),
      FakePageWeb(),
      size: folded,
    );
    await showChat(tester, PagesPage.chat.id);
    await openPageIn(tester);
    await openThreads(tester);
    final before = (openOn(tester), theSheet.evaluate().length);

    await becomes(tester, unfolded);

    expect(
      (before, (openOn(tester), theSheet.evaluate().length)),
      (
        ('Home, ChatScreen, PageScreen', 1),
        ('Home, ChatScreen, PageScreen', 1),
      ),
    );
  });

  testWidgets("Given a chat open in a Chromebook's window, 1,280 by 800, "
      'when the window is dragged to 500 wide, and back, '
      'then the chat shows in the same frame at each (A655).', (tester) async {
    await startOnTablet(tester, FakeBackend(chats: ChatState.atRest));
    await showChat(tester, ChatState.search.id);
    final chat = tester.element(find.byType(ChatScreen));

    await becomes(tester, const Size(500, 800));
    final narrow = tester.element(find.byType(ChatScreen));
    await becomes(tester, tablet);
    final wide = tester.element(find.byType(ChatScreen));

    expect((identical(narrow, chat), identical(wide, chat)), (true, true));
  });
}
