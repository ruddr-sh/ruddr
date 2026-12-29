import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/phone/chat_screen.dart' show ChatScreen;
import 'package:ruddr_flutter/src/phone/machine_foot.dart' show DemoBand;
import 'package:ruddr_flutter/src/shell/feedback.dart';
import 'package:ruddr_flutter/src/shell/out_of_reach.dart' show PhoneFootAction;

import '../shell/feedback_test.dart'
    show answerSheet, formFields, inAnswerSheet, sendIt, wordsField;
import '../shell/projects_rail_test.dart' show viewLink;
import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/focus.dart' show chatRowOf;
import '../support/machine.dart';
import '../support/mentions.dart' show mentionList;
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/shortcuts.dart' show ShortcutsPage, holdFile, typeIn;
import '../support/threads.dart' show iconNamed;
import 'demo_root_test.dart'
    show backToHome, letTheDemoMove, openOnPairing, tryTheDemo;

// Send feedback on the phone (A403; feedback.md, *Where it starts* and *An
// agent's answer*; stores/p1 A; design page 77 v4, *phone-door*,
// *phone-answer* and *phone-demo*): Send feedback at the foot of Machine's
// sheet, on a line of its own under Ruddr's version, and Feedback on the
// demo's band, beside Leave, open the same form, risen from the foot,
// quoting the last answer you had on screen. The demo sends nothing, and
// says so.

/// Search, its agent on Opus 5.5.
final searchOnOpus = ChatState.search.copyWith(
  runsOn: const RunsOn('Opus 5.5', 'high', id: 'claude-opus-5-5'),
);

/// Starts the phone on [backend], opens Search, lets its thread rest at its
/// foot, and goes back to Home.
Future<void> readSearchThenHome(
  WidgetTester tester,
  FakeBackend backend,
) async {
  await showPhone(tester, backend);
  await showChat(tester, ChatState.search.id);
  await settle(tester);
  await tester.tap(
    find.descendant(of: find.byType(ChatScreen), matching: iconNamed('Back')),
  );
  await settle(tester);
}

/// Opens Machine's sheet from Home's foot, taps its Send feedback, and lets
/// the form rise.
Future<void> tapSendFeedbackInMachine(WidgetTester tester) async {
  await openMachineSheet(tester);
  await tester.tap(find.text(AnswerSheet.title));
  await settle(tester);
}

/// Feedback, on the demo's band.
Finder get bandFeedback => find.byWidgetPredicate(
  (widget) =>
      widget is PhoneFootAction && widget.label == DemoBand.feedbackLabel,
);

/// Whether any words on Send feedback's form are cut short of their end.
bool anyWordsCut(WidgetTester tester) => tester
    .renderObjectList<RenderParagraph>(inAnswerSheet(find.byType(RichText)))
    .any((paragraph) => paragraph.didExceedMaxLines);

void main() {
  group(
    "Given a paired phone back on Home, Search's reply shown at its thread's foot,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = FakeBackend(
          chats: [searchOnOpus],
          threads: {ChatState.search.id: ChatState.searchThread},
        ),
      );

      testWidgets(
        "when Machine's sheet opens from Home's foot, "
        "then Send feedback stands on a line of its own under Ruddr's version and What's new (feedback.md#3).",
        (tester) async {
          await readSearchThenHome(tester, backend);

          await openMachineSheet(tester);

          final whatsNew = tester.getRect(find.text("What's new"));
          final feedback = tester.getRect(find.text(AnswerSheet.title));
          expect(
            (
              under: feedback.top >= whatsNew.bottom,
              atEnd: (feedback.right - whatsNew.right).abs() < 1,
            ),
            (under: true, atEnd: true),
          );
        },
      );

      testWidgets(
        "when Send feedback is tapped in Machine's sheet, "
        "then the form rises quoting Search's reply, What's wrong with it? empty (feedback.md#2, #13).",
        (tester) async {
          await readSearchThenHome(tester, backend);

          await tapSendFeedbackInMachine(tester);

          expect(formFields(tester), (quote: ChatState.searchReply, words: ''));
        },
      );

      testWidgets(
        "when Send feedback is tapped in Machine's sheet, and Send it tapped, "
        "then the server gets Search's reply, and the toast says \"Sent to Ruddr's makers\" (feedback.md#33, #34, #40).",
        (tester) async {
          await readSearchThenHome(tester, backend);

          await tapSendFeedbackInMachine(tester);
          await tester.tap(sendIt);
          await settle(tester);

          expect(
            (
              quote: backend.answersReported.single.quote,
              toast: find.text("Sent to Ruddr's makers").evaluate().length,
            ),
            (quote: ChatState.searchReply, toast: 1),
          );
        },
      );
    },
  );

  // Its words go to Ruddr's makers, and to no agent (shortcuts.md, *Whose
  // lists*).
  group(
    "Given a paired phone, Send feedback open from Machine's sheet over Search's reply, its agent listing simplify, and lib/greeting.dart in its project,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = FakeBackend(
          chats: [searchOnOpus],
          threads: {ChatState.search.id: ChatState.searchThread},
        )..shortcuts = {ChatState.search.id: ShortcutsPage.claudeLists};
        holdFile(backend, Projects.larch, 'lib/greeting.dart');
      });

      testWidgets(r'when $simp is written in its box, '
          'then no list opens.', (tester) async {
        await readSearchThenHome(tester, backend);
        await tapSendFeedbackInMachine(tester);

        await typeIn(tester, wordsField, r'$simp');

        expect(mentionList, findsNothing);
      });

      testWidgets('when #greet is written in its box, '
          'then no list opens.', (tester) async {
        await readSearchThenHome(tester, backend);
        await tapSendFeedbackInMachine(tester);

        await typeIn(tester, wordsField, '#greet');

        expect(mentionList, findsNothing);
      });

      testWidgets('when /comp is written in its box, '
          'then no list opens.', (tester) async {
        await readSearchThenHome(tester, backend);
        await tapSendFeedbackInMachine(tester);

        await typeIn(tester, wordsField, '/comp');

        expect(mentionList, findsNothing);
      });

      testWidgets('when @Sear is written in its box, '
          'then no list opens.', (tester) async {
        await readSearchThenHome(tester, backend);
        await tapSendFeedbackInMachine(tester);

        await typeIn(tester, wordsField, '@Sear');

        expect(mentionList, findsNothing);
      });

      testWidgets(
        'when an address and @Sear are written in its box, and Send it tapped, '
        'then they go as they were typed.',
        (tester) async {
          await readSearchThenHome(tester, backend);
          await tapSendFeedbackInMachine(tester);

          await typeIn(tester, wordsField, 'Ask ada@example.com or @Sear');
          await tester.tap(sendIt);
          await settle(tester);

          expect(
            backend.answersReported.single.words,
            'Ask ada@example.com or @Sear',
          );
        },
      );
    },
  );

  testWidgets(
    "Given a paired phone 360 points wide with the largest text, back on Home after Search's reply showed, Send feedback open from Machine's sheet, "
    "when What's wrong with it? is tapped, and the keyboard rises 300 points, "
    'then no words on the form are cut, and Send it stands whole above the keyboard.',
    (tester) async {
      await readSearchThenHome(
        tester,
        FakeBackend(
          chats: [searchOnOpus],
          threads: {ChatState.search.id: ChatState.searchThread},
        ),
      );
      // The narrowest Home's bar stands whole at with the largest text: L513
      // takes it to 320, and this test with it (the coordinator on A403).
      setWindowSize(tester, const Size(360, 640));
      // Android's Largest, as its font size names it.
      tester.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await settle(tester);
      await tapSendFeedbackInMachine(tester);

      await tester.tap(wordsField);
      await raiseKeyboard(tester, 300);
      await settle(tester);

      final send = tester.getRect(sendIt);
      expect(
        (
          cut: anyWordsCut(tester),
          whole: send.top >= 0,
          aboveTheKeyboard: send.bottom <= 640 - 300,
        ),
        (cut: false, whole: true, aboveTheKeyboard: true),
      );
    },
  );

  group(
    'Given the demo open from Pair with your PC, its Search read to its foot, then Home again,',
    () {
      /// Opens the demo, then its Search, and goes back to Home.
      Future<void> readTheDemosSearch(WidgetTester tester) async {
        await openOnPairing(tester);
        await tryTheDemo(tester);
        await tester.tap(chatRowOf('Search'));
        await letTheDemoMove(tester);
        await backToHome(tester);
      }

      testWidgets(
        "when Feedback is tapped on the band in Chats, "
        "then the form rises quoting the demo's Search's last reply (feedback.md#4, #20).",
        (tester) async {
          await readTheDemosSearch(tester);

          await tester.tap(bandFeedback);
          await letTheDemoMove(tester);

          expect(formFields(tester).quote, 'Its change is in.');
        },
      );

      testWidgets(
        'when Projects is tapped, and Feedback on the band there, '
        "then the form rises quoting the demo's Search's last reply (feedback.md#4).",
        (tester) async {
          await readTheDemosSearch(tester);

          await tester.tap(viewLink('Projects'));
          await letTheDemoMove(tester);
          await tester.tap(bandFeedback);
          await letTheDemoMove(tester);

          expect(formFields(tester).quote, 'Its change is in.');
        },
      );

      testWidgets(
        "when Feedback is tapped on the band, and the form's Send it tapped, "
        'then the form is gone, and the toast says "A demo sends nothing" (feedback.md#38).',
        (tester) async {
          await readTheDemosSearch(tester);

          await tester.tap(bandFeedback);
          await letTheDemoMove(tester);
          await tester.tap(sendIt);
          await letTheDemoMove(tester);

          expect(
            (
              form: answerSheet.evaluate().length,
              toast: find.text('A demo sends nothing').evaluate().length,
            ),
            (form: 0, toast: 1),
          );
        },
      );
    },
  );
}
