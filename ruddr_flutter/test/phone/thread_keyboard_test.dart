import 'package:flutter/gestures.dart' show kTouchSlop;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/material.dart' show SelectionArea;
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/chat_threads.dart' show ThreadWhole;
import 'package:ruddr_flutter/src/shell/composer_images.dart' show ImageChip;
import 'package:ruddr_flutter/src/shell/page_pane.dart' show NewNoteCard;
import 'package:ruddr_flutter/src/shell/page_web.dart';
import 'package:ruddr_flutter/src/shell/thread_view.dart';
import 'package:ruddr_flutter/src/theme/palette.dart';
import 'package:ruddr_flutter/src/widgets/over_keyboard.dart';

import '../shell/team_lines_test.dart' show clipboardOf;
import '../support/app.dart' hide openDecision;
import '../support/boxes_on_phone.dart';
import '../support/fixtures.dart';
import '../support/images.dart';
import '../support/motion.dart';
import '../support/pages.dart';
import '../support/phone.dart';
import '../support/threads.dart' show cardOf;
import '../support/phone_decision_fixtures.dart';
import '../support/same_threads.dart' show anySheet;
import '../support/selection.dart';
import '../support/semantics.dart';
import '../support/thread_fixtures.dart';
import 'sheet_pulls_down_test.dart' show paragraph;
import 'threads_test.dart' show pressBack;

Future<void> writeDraft(WidgetTester tester, PhoneBox box, String words) =>
    writeOverKeyboard(
      tester,
      box,
      size: phoneDrawing,
      keyboard: 300,
      words: words,
    );

Offset leftOfChat(WidgetTester tester) {
  final thread = tester.getRect(find.byType(ThreadView));
  return Offset(thread.left + 8, thread.center.dy);
}

Future<void> tapText(WidgetTester tester, Finder text, String words) async {
  final lines = wordsLinesIn(tester, text, words);
  await tester.tapAt(lines.first.center);
  await settle(tester);
}

Future<void> reportKeyboardPull(WidgetTester tester, MethodCall call) =>
    tester.binding.defaultBinaryMessenger.handlePlatformMessage(
      'ruddr/keyboard_pull',
      const StandardMethodCodec().encodeMethodCall(call),
      (_) {},
    );

void main() {
  readsSemantics();

  testWidgets('Given a phone chat with a draft and picture above the keyboard, '
      'when you tap blank space in the thread, '
      'then the keyboard closes and both parts of the draft stay.', (
    tester,
  ) async {
    final box = await openChatBox(tester);
    const draft = 'One more sketch ';
    await writeDraft(tester, box, draft);
    await insertFromKeyboard(
      tester,
      mimeType: 'image/gif',
      bytes: gifDot,
      uri: 'content://keyboard/sticker.gif',
    );
    await settle(tester);

    await tester.tapAt(leftOfChat(tester));
    await settle(tester);

    expect(tester.testTextInput.isVisible, isFalse);
    expect(
      tester.widget<EditableText>(box.field).controller.text,
      startsWith(draft),
    );
    expect(
      tester.widget<ImageChip>(find.byType(ImageChip)).image.bytes,
      gifDot,
    );
  });

  testWidgets('Given a phone chat with the keyboard up, '
      'when you tap the words of the message that starts “On it”, '
      'then the keyboard closes and the message shows Copy.', (tester) async {
    final box = await openChatBox(tester);
    await writeDraft(tester, box, 'One more sketch');

    await tapText(tester, messageOf(Threaded.onIt.text), 'On it');

    expect(tester.testTextInput.isVisible, isFalse);
    expect(find.text('Copy'), findsOneWidget);
  });

  testWidgets('Given a marked message in a phone chat with the keyboard up, '
      'when you tap its Copy chip, '
      'then its words go to the clipboard and the keyboard stays up.', (
    tester,
  ) async {
    final box = await openChatBox(tester);
    final copied = clipboardOf(tester);
    await tapText(tester, messageOf(Threaded.onIt.text), 'On it');
    await writeDraft(tester, box, 'One more sketch');

    await tester.tap(find.text('Copy'));
    await settle(tester);

    expect(copied, [Threaded.onIt.text]);
    expect(tester.testTextInput.isVisible, isTrue);
  });

  testWidgets(
    'Given a phone chat with a link to the handbook and a draft above the keyboard, '
    'when you tap the link and go back from the handbook, '
    'then the handbook opens and the draft still has the keyboard when you return.',
    (tester) async {
      final web = FakePageWeb();
      final handbook = Uri.parse('https://example.com/handbook');
      final backend = FakeBackend(
        chats: [Threaded.chat],
        threads: {
          Threaded.chat.id: [
            AgentMessage(
              id: 'handbook',
              at: Threaded.at(15, 32),
              text: 'Read the [Handbook]($handbook).',
            ),
          ],
        },
      );
      setPhoneDrawingSize(tester);
      await pumpApp(
        tester,
        backend: backend,
        overrides: [pageWebProvider.overrideWithValue(web)],
      );
      openChat(tester, Threaded.chat.id);
      await settle(tester);
      await tester.enterText(composerField, 'One more sketch');
      await keyboardInsetAt(tester, 300);
      await settle(tester);

      await tapText(
        tester,
        find.textContaining('Handbook', findRichText: true),
        'Handbook',
      );
      final opened = web.shownSite.loads;
      await pressBack(tester);

      expect(opened, [handbook]);
      expect(tester.testTextInput.isVisible, isTrue);
    },
  );

  testWidgets(
    'Given a phone chat with the keyboard up, '
    'when you hold the word “page” in the message that starts “On it” and tap Copy, '
    'then the selected word goes to the clipboard and the keyboard stays up through selection.',
    (tester) async {
      final box = await openChatBox(tester);
      await writeDraft(tester, box, 'One more sketch');
      final word = wordsLinesIn(
        tester,
        messageOf(Threaded.onIt.text),
        'page',
      ).first;

      final copied = clipboardOf(tester);

      await tester.longPressAt(word.center);
      await settle(tester);
      final stayed = tester.testTextInput.isVisible;
      await tester.tap(inMenu('Copy'));
      await tester.pump();

      expect(copied, ['page']);
      expect(stayed, isTrue);
    },
  );

  testWidgets(
    'Given a phone chat with a selected word and the keyboard up, '
    'when you tap blank space in the thread, '
    'then one tap clears the selection and its menu and closes the keyboard.',
    (tester) async {
      final box = await openChatBox(tester);
      await writeDraft(tester, box, 'One more sketch');
      final message = messageOf(Threaded.onIt.text);
      final word = wordsRectIn(tester, message, 'page');
      final highlight = Palette.of(tester.element(message)).accentSoft;
      await tester.longPressAt(word.center);
      await settle(tester);
      final held = selectionPaintedBy(paragraphOf(tester, message), highlight);
      final hadMenu = inMenu('Copy').evaluate().isNotEmpty;
      final hadKeyboard = tester.testTextInput.isVisible;

      await tester.tapAt(leftOfChat(tester));
      await settle(tester);

      expect(held, isNotEmpty);
      expect(hadMenu && hadKeyboard, isTrue);
      expect(
        selectionPaintedBy(paragraphOf(tester, message), highlight),
        isEmpty,
      );
      expect(inMenu('Copy'), findsNothing);
      expect(tester.testTextInput.isVisible, isFalse);
    },
  );

  testWidgets('Given an Android chat with the keyboard up, '
      'when you pull the thread down into the keyboard and let go, '
      'then the keyboard closes.', (tester) async {
    final box = await openChatBox(tester);
    await writeDraft(tester, box, 'One more sketch');
    final start = leftOfChat(tester);
    final inKeyboard = tester.getBottomLeft(box.field).dy + 100;

    final touch = await tester.startGesture(start);
    await touch.moveTo(Offset(start.dx, inKeyboard));
    await touch.up();
    await settle(tester);

    expect(tester.testTextInput.isVisible, isFalse);
  });

  testWidgets('Given an Android chat with the keyboard up, '
      'when you pull the thread down into the keyboard and back up before letting go, '
      'then the keyboard stays up.', (tester) async {
    final box = await openChatBox(tester);
    await writeDraft(tester, box, 'One more sketch');
    final start = leftOfChat(tester);
    final inKeyboard = tester.getBottomLeft(box.field).dy + 100;

    final touch = await tester.startGesture(start);
    await touch.moveTo(Offset(start.dx, inKeyboard));
    await touch.moveTo(start);
    await touch.up();
    await settle(tester);

    expect(tester.testTextInput.isVisible, isTrue);
  });

  testWidgets('Given an iPhone whose pairing screen owns its root, '
      'when a new root replaces it and UIKit reports a pulled keyboard, '
      'then the new root lays out above the pulled keyboard.', (tester) async {
    const keyboard = 300.0;
    const pulledTo = 150.0;
    const edge = ValueKey('content above the keyboard');
    Widget root(String screen) => MediaQuery(
      data: const MediaQueryData(viewInsets: EdgeInsets.only(bottom: keyboard)),
      child: KeyboardFromZero(
        key: ValueKey(screen),
        child: const OverKeyboard(child: SizedBox.expand(key: edge)),
      ),
    );

    await tester.pumpWidget(root('pairing'));

    await tester.pumpWidget(root('chat'));
    final before = tester.getBottomLeft(find.byKey(edge)).dy;
    await reportKeyboardPull(tester, const MethodCall('height', pulledTo));
    await tester.pump();

    expect(
      tester.getBottomLeft(find.byKey(edge)).dy - before,
      keyboard - pulledTo,
    );
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets('Given an iPhone chat with a draft above its keyboard, '
      'when UIKit reports the keyboard pulled halfway down and then back up, '
      'then the composer follows the keyboard both ways and keeps focus.', (
    tester,
  ) async {
    final box = await openChatBox(tester);
    await writeDraft(tester, box, 'One more sketch');
    final up = tester.getBottomLeft(box.field).dy;
    final touch = await tester.startGesture(leftOfChat(tester));
    await touch.moveBy(const Offset(0, kTouchSlop * 2));

    await reportKeyboardPull(tester, const MethodCall('height', 150.0));
    await tester.pump();
    final drawnHalfway = tester.getBottomLeft(box.field).dy;
    await touch.moveBy(const Offset(0, -kTouchSlop * 2));
    await reportKeyboardPull(tester, const MethodCall('height', 300.0));
    await reportKeyboardPull(tester, const MethodCall('settled', false));
    await touch.up();
    await settle(tester);

    expect(drawnHalfway, greaterThan(up));
    expect(tester.getBottomLeft(box.field).dy, up);
    expect(tester.testTextInput.isVisible, isTrue);
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets('Given an iPhone chat with a draft above its keyboard, '
      'when UIKit reports the drag settled with the keyboard down, '
      'then the draft keeps its words and releases the keyboard.', (
    tester,
  ) async {
    final box = await openChatBox(tester);
    await writeDraft(tester, box, 'One more sketch');
    final touch = await tester.startGesture(leftOfChat(tester));
    await touch.moveBy(const Offset(0, kTouchSlop * 2));

    await reportKeyboardPull(tester, const MethodCall('height', 150.0));
    await tester.pump();
    await touch.up();
    await keyboardInsetAt(tester, 0);
    await reportKeyboardPull(tester, const MethodCall('settled', true));
    await settle(tester);

    expect(tester.testTextInput.isVisible, isFalse);
    expect(
      tester.widget<EditableText>(box.field).controller.text,
      'One more sketch',
    );
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets('Given a desktop chat with the draft field focused, '
      'when a tap lands on blank space in the thread, '
      'then the thread takes the keys for reading and selecting.', (
    tester,
  ) async {
    setWindowSize(tester, const Size(1100, 800));
    await pumpApp(tester, backend: Threaded.backend());
    openChat(tester, Threaded.chat.id);
    await settle(tester);
    await tester.enterText(composerField, 'One more sketch');
    await keyboardInsetAt(tester, 300);
    final selection = find.descendant(
      of: find.byType(ThreadView),
      matching: find.byType(SelectionArea),
    );

    await tester.tapAt(leftOfChat(tester));
    await settle(tester);

    expect(tester.widget<SelectionArea>(selection).focusNode!.hasFocus, isTrue);
  }, variant: TargetPlatformVariant.only(TargetPlatform.linux));

  testWidgets('Given a phone decision with a note above the keyboard, '
      'when you tap the question “How does the phone navigate?”, '
      'then the keyboard closes.', (tester) async {
    final box = await openDecision(tester);
    await writeDraft(tester, box, 'Keep the two steps');

    await tapText(
      tester,
      find.text(PhoneDecisionPage.p13Question, findRichText: true),
      PhoneDecisionPage.p13Question,
    );

    expect(tester.testTextInput.isVisible, isFalse);
  });

  testWidgets(
    'Given a phone thread open on its own screen with a reply above the keyboard, '
    'when you tap the last reply about 212k beside Send, '
    'then the keyboard closes.',
    (tester) async {
      final box = await openThreadScreen(tester);
      await writeDraft(tester, box, 'One more sketch');

      const words = 'The same: 212k beside Send, and its sheet says it.';
      await tapText(
        tester,
        find.descendant(
          of: find.byType(ThreadWhole),
          matching: find.text(words, findRichText: true),
        ),
        '212k beside Send',
      );

      expect(tester.testTextInput.isVisible, isFalse);
    },
  );

  testWidgets(
    'Given a phone page note with its thread of thirty paragraphs open and a draft reply above the keyboard, '
    'when you tap the first paragraph, '
    'then the keyboard closes.',
    (tester) async {
      final box = await openPageThread(tester);
      await writeDraft(tester, box, 'Keep the two steps');

      await tapText(tester, paragraph(1), 'Paragraph 1:');

      expect(tester.testTextInput.isVisible, isFalse);
    },
  );

  testWidgets(
    'Given a note on a file open on the phone with a draft reply above the keyboard, '
    'when you tap the words “Which chats wait on you?”, '
    'then the keyboard closes.',
    (tester) async {
      final box = await openFileThread(tester);
      await writeDraft(tester, box, 'Keep the two steps');
      const words = 'Which chats wait on you?';

      await tapText(
        tester,
        find.descendant(
          of: anySheet,
          matching: find.text(words, findRichText: true),
        ),
        words,
      );

      expect(tester.testTextInput.isVisible, isFalse);
    },
  );

  testWidgets(
    'Given a decision option open on the phone with a draft answer above the keyboard, '
    'when you tap the title “Home is the only root”, '
    'then the keyboard closes.',
    (tester) async {
      final box = await openOption(tester);
      await writeDraft(tester, box, 'Keep the two steps');
      const title = 'Home is the only root';

      await tapText(tester, find.text(title, findRichText: true), title);

      expect(tester.testTextInput.isVisible, isFalse);
    },
  );

  testWidgets(
    'Given an open phone thread card with a reply above the keyboard, '
    'when you tap the agent’s message about 212k beside Send, '
    'then the keyboard closes.',
    (tester) async {
      final box = await openThreadCard(tester);
      await writeDraft(tester, box, 'One more sketch');
      final last = find.descendant(
        of: cardOf(Threaded.context),
        matching: find.text(
          'The same: 212k beside Send, and its sheet says it.',
          findRichText: true,
        ),
      );

      await tapText(tester, last, '212k beside Send');

      expect(tester.testTextInput.isVisible, isFalse);
    },
  );

  testWidgets(
    'Given a phone page note with a draft reply above the keyboard, '
    'when you pull the thread down into the keyboard from the first paragraph, '
    'then the keyboard closes with the note sheet and its draft still open.',
    (tester) async {
      final box = await openPageThread(tester);
      await writeDraft(tester, box, 'Keep the two steps');
      final start = wordsLinesIn(
        tester,
        paragraph(1),
        'Paragraph 1:',
      ).first.center;
      final inKeyboard =
          (tester.view.physicalSize.height -
              tester.view.viewInsets.bottom / 2) /
          tester.view.devicePixelRatio;

      final touch = await tester.startGesture(start);
      await touch.moveTo(Offset(start.dx, inKeyboard));
      await touch.up();
      await settle(tester);

      expect(tester.testTextInput.isVisible, isFalse);
      expect(
        tester.widget<EditableText>(box.field).controller.text,
        'Keep the two steps',
      );
    },
  );

  testWidgets(
    'Given a new note on a page rule on the phone with the keyboard up, '
    'when you tap the quoted rule above the draft, '
    'then the keyboard closes.',
    (tester) async {
      final box = await openPageNote(tester);
      await writeDraft(tester, box, 'Keep the two steps');
      const rule = "A decision opens from its chat's card.";

      await tapText(
        tester,
        find.textContaining(rule, findRichText: true),
        rule,
      );

      expect(tester.testTextInput.isVisible, isFalse);
    },
  );

  testWidgets(
    'Given a review thread open on the phone with a draft reply above the keyboard, '
    'when you tap the words “Return before keeping it?”, '
    'then the keyboard closes.',
    (tester) async {
      final box = await openReviewThread(tester);
      await writeDraft(tester, box, 'Keep the two steps');
      const note = 'Return before keeping it?';

      await tapText(tester, find.text(note, findRichText: true), note);

      expect(tester.testTextInput.isVisible, isFalse);
    },
  );

  testWidgets(
    'Given a new note on a file in a phone review with the keyboard up, '
    'when you tap the file name above the draft, '
    'then the keyboard closes.',
    (tester) async {
      final box = await openReviewNote(tester);
      await writeDraft(tester, box, 'Keep the two steps');
      final name = find.descendant(
        of: find.byType(NewNoteCard),
        matching: find.textContaining('picker.dart', findRichText: true),
      );

      await tapText(tester, name, 'picker.dart');

      expect(tester.testTextInput.isVisible, isFalse);
    },
  );

  testWidgets(
    'Given New chat on the phone with a first message above the keyboard, '
    'when you tap the hint about the first message, '
    'then the keyboard closes.',
    (tester) async {
      setPhoneDrawingSize(tester);
      await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));
      await chooseNewChat(tester);
      await settle(tester);
      await tester.enterText(composerField, 'One more sketch');
      await keyboardInsetAt(tester, 300);
      await settle(tester);

      await tester.tap(find.textContaining('Your first message starts'));
      await settle(tester);

      expect(tester.testTextInput.isVisible, isFalse);
    },
  );
}
