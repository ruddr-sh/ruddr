import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/decision.dart' show Decision;
import 'package:ruddr_flutter/src/phone/chat_screen.dart';
import 'package:ruddr_flutter/src/phone/decision_history_screen.dart';
import 'package:ruddr_flutter/src/phone/decision_screen.dart';
import 'package:ruddr_flutter/src/phone/threads_screen.dart';
import 'package:ruddr_flutter/src/shell/chat_area.dart';
import 'package:ruddr_flutter/src/shell/chat_composer.dart';
import 'package:ruddr_flutter/src/shell/decision_view.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart';
import 'package:ruddr_flutter/src/shell/open_chat.dart';
import 'package:ruddr_flutter/src/shell/screen_view.dart';
import 'package:ruddr_flutter/src/shell/side_panel.dart'
    show sideWidthsProvider;
import 'package:ruddr_flutter/src/shell/side_widths.dart' show PanelSize;

import '../support/app.dart';
import '../support/calls.dart' show containerOf;
import '../support/chat_terminals.dart' show terminalsSheet, yourTerminal;
import '../support/decision_fixtures.dart';
import '../support/decision_panel.dart' show footButton, inPanel;
import '../support/images.dart' show GivenImages, pasteWithCtrlV, searchScreen;
import '../support/keys.dart';
import '../support/keys_place.dart';
import '../support/motion.dart';
import '../support/pages.dart' show goThrough, letPageSettle;
import '../support/fixtures.dart' show FailedState;
import '../support/phone.dart';
import '../support/terminal.dart';
import '../support/thread_fixtures.dart';
import '../support/threads.dart';
import 'decision_foot_test.dart' show p8B, pick;
import 'keys_sheet_test.dart' show pressShowKeys;
import 'window_keys_test.dart' show openDesignPages, withAllDoors;

/// Where you write in the chat, and on its decision.
final chatField = find.descendant(
  of: find.byType(ChatComposer),
  matching: find.byType(EditableText),
);
final _decisionField = find.descendant(
  of: find.byType(DecisionPane),
  matching: find.byType(EditableText),
);

/// Opens Design pages in a window 1280 wide, its decision P8 beside it.
Future<void> _showP8Beside(
  WidgetTester tester,
  FakeBackend backend, {
  List<Override> overrides = const [],
}) => _showBeside(tester, backend, DecisionsPage.p8, overrides: overrides);

/// Opens [decision]'s chat in a window 1280 wide, the decision beside it.
Future<void> _showBeside(
  WidgetTester tester,
  FakeBackend backend,
  Decision decision, {
  List<Override> overrides = const [],
}) async {
  setWindowSize(tester, besideWindow);
  await pumpApp(
    tester,
    backend: backend,
    frame: FakeFrame(),
    overrides: overrides,
  );
  await readDecisions(tester);
  await showChat(tester, decision.chat);
  openDecision(tester, decision.id);
  await tester.pump();
  await settle(tester);
}

/// Starts a terminal of yours beside Design pages, in a window 1280 wide.
Future<void> startTerminal(WidgetTester tester, FakeBackend backend) async {
  backend.startedName = 'zsh';
  await openDesignPages(tester, backend);
  await resizeTo(tester, besideWindow);
  await pressKey(tester, LogicalKeyboardKey.backquote, ctrl: true, shift: true);
  await deliver(tester);
  await letPageSettle(tester);
}

/// How many times [words] stand in front on the decision's own page.
int _inFront(String words) =>
    inPanel(find.text(words)).hitTestable().evaluate().length;

/// The notes [backend] took on decisions, by their words.
List<String?> _notesOf(FakeBackend backend) => [
  for (final (_, entry) in backend.decided) entry.text,
];

void main() {
  group(
    'Given a note begun on a decision beside its chat, with your cursor after its first word,',
    () {
      late FakeBackend backend;

      setUp(() => backend = DecisionsPage.backend());

      Future<void> begin(WidgetTester tester) async {
        await _showP8Beside(tester, backend);
        await writeIn(tester, _decisionField, 'Keep the thumb', cursor: 4);
      }

      testWidgets(
        'when the window narrows to a phone\'s width, '
        'then the decision stands in front, the keys and your cursor in its note.',
        (tester) async {
          await begin(tester);

          await resizeTo(tester, narrowWindow);

          expect(find.byType(DecisionScreen), findsOneWidget);
          expect(boxWithKeys(tester), (
            of: BoxOf.decision,
            words: 'Keep the thumb',
            cursor: 4,
          ));
        },
      );

      testWidgets(
        'when the window narrows to a phone\'s width and Enter is pressed at once, '
        'then your note goes on the decision, and nothing to the chat.',
        (tester) async {
          await begin(tester);

          await resizeNow(tester, narrowWindow);
          await pressKey(tester, LogicalKeyboardKey.enter);
          await settle(tester);

          expect(
            (notes: _notesOf(backend).join(), messages: backend.sent.length),
            (notes: 'Keep the thumb', messages: 0),
          );
        },
      );

      testWidgets(
        'when the window narrows to a phone\'s width and widens back, '
        'then the decision stands beside its chat, the keys and your cursor in its note.',
        (tester) async {
          await begin(tester);

          await resizeTo(tester, narrowWindow);
          await resizeTo(tester, besideWindow);

          expect(find.byType(DecisionScreen), findsNothing);
          expect(chatField.hitTestable(), findsOneWidget);
          expect(boxWithKeys(tester), (
            of: BoxOf.decision,
            words: 'Keep the thumb',
            cursor: 4,
          ));
        },
      );

      testWidgets(
        'when the window narrows to half a screen, '
        'then the decision stands in front, the keys and your cursor in its note.',
        (tester) async {
          await begin(tester);

          await resizeTo(tester, halfWindow);

          expect(chatField.hitTestable(), findsNothing);
          expect(boxWithKeys(tester), (
            of: BoxOf.decision,
            words: 'Keep the thumb',
            cursor: 4,
          ));
        },
      );
    },
  );

  group(
    'Given a note begun on a decision beside its chat, B picked, a picture and your cursor after its first word,',
    () {
      Future<void> begin(WidgetTester tester) async {
        await _showP8Beside(
          tester,
          DecisionsPage.backend(),
          overrides: [GivenImages(clipboard: searchScreen()).override],
        );
        await pick(tester, p8B);
        await writeIn(tester, _decisionField, 'Keep the thumb', cursor: 4);
        await pasteWithCtrlV(tester);
      }

      testWidgets("when the window narrows to a phone's width and you type on, "
          'then its foot still answers B, what you typed at your cursor.', (
        tester,
      ) async {
        await begin(tester);

        await resizeTo(tester, narrowWindow);
        await typeWord(tester, 'only ');

        expect(
          (
            box: boxDrawnWithKeys(tester),
            answersB: footButton('Answer B').evaluate().length,
          ),
          (
            box: (of: BoxOf.decision, draws: 'Keep <1> only the thumb'),
            answersB: 1,
          ),
        );
      });

      testWidgets(
        "when the window narrows to a phone's width, widens back and you type on, "
        'then its foot still answers B, what you typed at your cursor.',
        (tester) async {
          await begin(tester);

          await resizeTo(tester, narrowWindow);
          await resizeTo(tester, besideWindow);
          await typeWord(tester, 'only ');

          expect(
            (
              box: boxDrawnWithKeys(tester),
              answersB: footButton('Answer B').evaluate().length,
            ),
            (
              box: (of: BoxOf.decision, draws: 'Keep <1> only the thumb'),
              answersB: 1,
            ),
          );
        },
      );

      testWidgets('when the window narrows to half a screen and you type on, '
          'then its foot still answers B, what you typed at your cursor.', (
        tester,
      ) async {
        await begin(tester);

        await resizeTo(tester, halfWindow);
        await typeWord(tester, 'only ');

        expect(
          (
            box: boxDrawnWithKeys(tester),
            answersB: footButton('Answer B').evaluate().length,
          ),
          (
            box: (of: BoxOf.decision, draws: 'Keep <1> only the thumb'),
            answersB: 1,
          ),
        );
      });
    },
  );

  testWidgets(
    'Given a note begun on a decision beside its chat, B picked, '
    "when the window narrows to a phone's width and Back is pressed, "
    'then its question stands in front, the keys and your cursor in your note.',
    (tester) async {
      await _showP8Beside(tester, DecisionsPage.backend());
      await pick(tester, p8B);
      await writeIn(tester, _decisionField, 'Keep the thumb', cursor: 4);

      await resizeTo(tester, narrowWindow);
      await tester.binding.handlePopRoute();
      await settle(tester);

      expect(
        (
          question: inPanel(
            find.text(DecisionsPage.p8Question),
          ).hitTestable().evaluate().length,
          box: boxWithKeys(tester),
        ),
        (
          question: 1,
          box: (of: BoxOf.decision, words: 'Keep the thumb', cursor: 4),
        ),
      );
    },
  );

  group(
    'Given a note begun on a decision of several choices beside its chat, 3 picked and then 1,',
    () {
      Future<void> begin(WidgetTester tester) async {
        await _showBeside(tester, DecisionsPage.backend(), DecisionsPage.p3);
        await pick(tester, 'A spike before C');
        await pick(tester, 'Captures and the live view in the app');
        await writeIn(tester, _decisionField, 'Keep the thumb', cursor: 4);
      }

      testWidgets("when the window narrows to a phone's width, "
          "then 1's own page stands in front, ticked, over Answer 1, 3.", (
        tester,
      ) async {
        await begin(tester);

        await resizeTo(tester, narrowWindow);

        expect(
          (
            one: _inFront('Captures and the live view in the app'),
            three: _inFront('A spike before C'),
            ticked: _inFront('Ticked'),
            answers: _inFront('Answer 1, 3'),
          ),
          (one: 1, three: 0, ticked: 1, answers: 1),
        );
      });

      testWidgets(
        "when the window narrows to a phone's width, 1 is unticked there and the window widens back, "
        'then its foot answers 3 alone.',
        (tester) async {
          await begin(tester);

          await resizeTo(tester, narrowWindow);
          await tester.tap(footButton('Ticked'));
          await settle(tester);
          await resizeTo(tester, besideWindow);

          expect(footButton('Answer 3'), findsOneWidget);
        },
      );

      testWidgets(
        "when the window narrows to a phone's width, 1 is unticked there, you write on, and the window widens and narrows again, "
        "then 3's own page stands in front, ticked, over Answer 3.",
        (tester) async {
          await begin(tester);

          await resizeTo(tester, narrowWindow);
          await tester.tap(footButton('Ticked'));
          await settle(tester);
          await writeIn(tester, _decisionField, 'Keep the thumb', cursor: 4);
          await resizeTo(tester, besideWindow);
          await resizeTo(tester, narrowWindow);

          expect(
            (
              one: _inFront('Captures and the live view in the app'),
              three: _inFront('A spike before C'),
              ticked: _inFront('Ticked'),
              answers: _inFront('Answer 3'),
            ),
            (one: 0, three: 1, ticked: 1, answers: 1),
          );
        },
      );
    },
  );

  group(
    'Given a message begun in a chat beside its decision, with your cursor after its first word,',
    () {
      late FakeBackend backend;

      setUp(() => backend = DecisionsPage.backend());

      Future<void> begin(WidgetTester tester) async {
        await _showP8Beside(tester, backend);
        await writeIn(tester, chatField, 'Draw the rail', cursor: 4);
      }

      testWidgets(
        'when the window narrows to a phone\'s width, '
        'then the chat stands in front, the keys and your cursor in your message.',
        (tester) async {
          await begin(tester);

          await resizeTo(tester, narrowWindow);

          expect(find.byType(DecisionPane), findsNothing);
          expect(boxWithKeys(tester), (
            of: BoxOf.chat,
            words: 'Draw the rail',
            cursor: 4,
          ));
        },
      );

      testWidgets(
        'when the window narrows to a phone\'s width and Enter is pressed at once, '
        'then your message goes to the chat, and nothing on the decision.',
        (tester) async {
          await begin(tester);

          await resizeNow(tester, narrowWindow);
          await pressKey(tester, LogicalKeyboardKey.enter);
          await settle(tester);

          expect(
            (notes: backend.decided.length, messages: backend.sent.single.$2),
            (notes: 0, messages: 'Draw the rail'),
          );
        },
      );

      testWidgets(
        'when the window narrows to half a screen, '
        'then the chat stands in front, the keys and your cursor in your message.',
        (tester) async {
          await begin(tester);

          await resizeTo(tester, halfWindow);

          expect(find.byType(DecisionPane), findsNothing);
          expect(chatField.hitTestable(), findsOneWidget);
          expect(boxWithKeys(tester), (
            of: BoxOf.chat,
            words: 'Draw the rail',
            cursor: 4,
          ));
        },
      );

      testWidgets(
        'when the window narrows to half a screen and widens back, '
        'then the decision stands beside the chat again, the keys and your cursor in your message.',
        (tester) async {
          await begin(tester);

          await resizeTo(tester, halfWindow);
          await resizeTo(tester, besideWindow);

          expect(_decisionField.hitTestable(), findsOneWidget);
          expect(boxWithKeys(tester), (
            of: BoxOf.chat,
            words: 'Draw the rail',
            cursor: 4,
          ));
        },
      );

      testWidgets(
        'when the window narrows to a phone\'s width and widens back, '
        'then the decision stands beside the chat again, the keys and your cursor in your message.',
        (tester) async {
          await begin(tester);

          await resizeTo(tester, narrowWindow);
          await resizeTo(tester, besideWindow);

          expect(_decisionField.hitTestable(), findsOneWidget);
          expect(boxWithKeys(tester), (
            of: BoxOf.chat,
            words: 'Draw the rail',
            cursor: 4,
          ));
        },
      );

      testWidgets(
        'when the window narrows to half a screen, another decision is opened and the window widens back, '
        'then the one you opened stands beside the chat.',
        (tester) async {
          await begin(tester);

          await resizeTo(tester, halfWindow);
          openDecision(tester, DecisionsPage.rows.id);
          await tester.pump();
          await settle(tester);
          await resizeTo(tester, besideWindow);

          expect(
            tester.widget<DecisionPane>(find.byType(DecisionPane)).id,
            DecisionsPage.rows.id,
          );
        },
      );
    },
  );

  testWidgets(
    'Given a message begun in a chat opened from the list, with your cursor after its first word, '
    'when the window narrows to a phone\'s width, '
    'then the keys and your cursor stand in your message.',
    (tester) async {
      setWindowSize(tester, besideWindow);
      await pumpApp(
        tester,
        backend: DecisionsPage.backend(),
        frame: FakeFrame(),
      );
      await readDecisions(tester);
      containerOf(tester)
          .read(openChatIdProvider.notifier)
          .open(DecisionsPage.designPages.id, fromRail: true);
      await tester.pump();
      await settle(tester);
      await writeIn(tester, chatField, 'Draw the rail', cursor: 4);

      await resizeTo(tester, narrowWindow);

      expect(boxWithKeys(tester), (
        of: BoxOf.chat,
        words: 'Draw the rail',
        cursor: 4,
      ));
    },
  );

  group('Given a decision opened beside its chat, with the keys in no box,', () {
    late FakeBackend backend;

    setUp(() => backend = DecisionsPage.backend());

    testWidgets('when the window narrows to a phone\'s width, '
        'then the decision stands in front, with the keys in no box.', (
      tester,
    ) async {
      await _showP8Beside(tester, backend);

      await resizeTo(tester, narrowWindow);

      expect(find.byType(DecisionScreen), findsOneWidget);
      expect(boxWithKeys(tester), isNull);
    });

    testWidgets(
      'when the window narrows to a phone\'s width, the decision is left with Back and the window widens, '
      'then the chat stands alone.',
      (tester) async {
        await _showP8Beside(tester, backend);

        await resizeTo(tester, narrowWindow);
        await tester.binding.handlePopRoute();
        await settle(tester);
        await resizeTo(tester, besideWindow);

        expect(find.byType(DecisionPane), findsNothing);
        expect(chatField.hitTestable(), findsOneWidget);
      },
    );
  });

  group(
    'Given a message begun in a chat, and the keys in a terminal of yours beside it,',
    () {
      late FakeBackend backend;

      setUp(() => backend = withAllDoors());

      Future<void> begin(WidgetTester tester) async {
        await startTerminal(tester, backend);
        await writeIn(tester, chatField, 'Draw the rail', cursor: 4);
        await clickIntoTerminal(
          tester,
          yourTerminal,
          kind: PointerDeviceKind.mouse,
        );
      }

      testWidgets(
        'when the window narrows to a phone\'s width and Enter is pressed, '
        'then nothing goes to the chat.',
        (tester) async {
          await begin(tester);

          await resizeTo(tester, narrowWindow);
          await pressKey(tester, LogicalKeyboardKey.enter);
          await settle(tester);

          expect(terminalsSheet, findsOneWidget);
          expect(backend.sent, isEmpty);
        },
      );

      testWidgets(
        'when the window narrows to a phone\'s width and widens back, '
        'then the chat\'s box hasn\'t the keys.',
        (tester) async {
          await begin(tester);

          await resizeTo(tester, narrowWindow);
          await resizeTo(tester, besideWindow);

          expect(boxWithKeys(tester), isNull);
        },
      );
    },
  );

  testWidgets(
    'Given a message begun in a chat, and the keys in its agent\'s terminal, '
    'when the window narrows to a phone\'s width and Enter is pressed, '
    'then nothing goes to the chat.',
    (tester) async {
      final backend = DecisionsPage.backend()
        ..screens[DecisionsPage.designPages.id] = FailedState.screen;
      setWindowSize(tester, halfWindow);
      await pumpApp(tester, backend: backend, frame: FakeFrame());
      await showChat(tester, DecisionsPage.designPages.id);
      await writeIn(tester, chatField, 'Draw the rail', cursor: 4);
      containerOf(
        tester,
      ).read(openScreenProvider.notifier).open(DecisionsPage.designPages.id);
      await settle(tester);
      await clickIntoTerminal(
        tester,
        find.byType(ScreenView),
        kind: PointerDeviceKind.mouse,
      );

      await resizeTo(tester, narrowWindow);
      await pressKey(tester, LogicalKeyboardKey.enter);
      await settle(tester);

      expect(backend.sent, isEmpty);
    },
  );

  testWidgets(
    'Given a message begun in a chat, its terminal beside it in a panel you drew wide, '
    'when the window narrows to half a screen and widens back, '
    'then the terminal stands beside the chat again, the keys in your message.',
    (tester) async {
      await startTerminal(tester, withAllDoors());
      containerOf(
        tester,
      ).read(sideWidthsProvider.notifier).leavePanel(PanelSize.wide, 640);
      await settle(tester);
      await tester.tap(chatField);
      await writeIn(tester, chatField, 'Draw the rail', cursor: 4);

      await resizeTo(tester, halfWindow);
      await resizeTo(tester, besideWindow);

      expect(yourTerminal.hitTestable(), findsOneWidget);
      expect(boxWithKeys(tester), (
        of: BoxOf.chat,
        words: 'Draw the rail',
        cursor: 4,
      ));
    },
  );

  testWidgets('Given a decision given the whole window, '
      'when the window narrows to a phone\'s width and widens back, '
      'then the decision has the whole window again.', (tester) async {
    await _showP8Beside(tester, DecisionsPage.backend());
    containerOf(tester).read(sidePanelProvider.notifier).expand();
    await settle(tester);

    await resizeTo(tester, narrowWindow);
    await resizeTo(tester, besideWindow);

    expect(panelOf(tester).expanded, isTrue);
    expect(panelOf(tester).decisionShown, DecisionsPage.p8.id);
  });

  testWidgets('Given a decision\'s history open beside its chat, '
      'when the window narrows to a phone\'s width and widens back, '
      'then its history stands beside the chat.', (tester) async {
    await _showP8Beside(tester, DecisionsPage.backend());
    containerOf(tester).read(sidePanelProvider.notifier).history();
    await settle(tester);

    await resizeTo(tester, narrowWindow);
    final own = find.byType(DecisionHistoryScreen).evaluate().length;
    await resizeTo(tester, besideWindow);

    expect(own, 1);
    expect(panelOf(tester).page, PanelPage.history);
  });

  testWidgets(
    'Given a decision open on a narrow window over its chat, with a note begun on it, '
    'when the window widens, '
    'then the decision stands beside its chat, the keys and your cursor in its note.',
    (tester) async {
      setWindowSize(tester, narrowWindow);
      await pumpApp(
        tester,
        backend: DecisionsPage.backend(),
        frame: FakeFrame(),
        onPhone: false,
      );
      await readDecisions(tester);
      await showChat(tester, DecisionsPage.designPages.id);
      openDecision(tester, DecisionsPage.p8.id);
      await tester.pump();
      await settle(tester);
      await writeIn(tester, _decisionField, 'Keep the thumb', cursor: 4);

      await resizeTo(tester, besideWindow);

      expect(find.byType(DecisionScreen), findsNothing);
      expect(boxWithKeys(tester), (
        of: BoxOf.decision,
        words: 'Keep the thumb',
        cursor: 4,
      ));
    },
  );

  group(
    'Given a reply begun in a thread beside its chat, with your cursor after its first word,',
    () {
      late FakeBackend backend;

      setUp(() => backend = Threaded.backend());

      Future<void> begin(WidgetTester tester) async {
        await startThreaded(
          tester,
          backend,
          size: besideWindow,
          frame: FakeFrame(),
        );
        await tapThenSettle(tester, lineOf(Threaded.context));
        await writeIn(
          tester,
          find
              .descendant(
                of: cardOf(Threaded.context),
                matching: find.byType(EditableText),
              )
              .last,
          'Then measure it',
          cursor: 4,
        );
      }

      testWidgets(
        'when the window narrows to a phone\'s width, '
        'then the thread stands in front, the keys and your cursor in your reply.',
        (tester) async {
          await begin(tester);

          await resizeTo(tester, narrowWindow);

          expect(find.byType(ThreadsScreen), findsOneWidget);
          expect(boxWithKeys(tester), (
            of: BoxOf.thread,
            words: 'Then measure it',
            cursor: 4,
          ));
        },
      );

      testWidgets(
        'when the window narrows to a phone\'s width and Enter is pressed at once, '
        'then your reply goes to the thread, and nothing to the chat.',
        (tester) async {
          await begin(tester);

          await resizeNow(tester, narrowWindow);
          await pressKey(tester, LogicalKeyboardKey.enter);
          await settle(tester);

          expect(backend.threadWrites, [
            (Threaded.context.id, 'Then measure it'),
          ]);
          expect(backend.sent, isEmpty);
        },
      );

      testWidgets(
        'when the window narrows to a phone\'s width and widens back, '
        'then the thread stands beside its chat, the keys and your cursor in your reply.',
        (tester) async {
          await begin(tester);

          await resizeTo(tester, narrowWindow);
          await resizeTo(tester, besideWindow);

          expect(find.byType(ThreadsScreen), findsNothing);
          expect(boxWithKeys(tester), (
            of: BoxOf.thread,
            words: 'Then measure it',
            cursor: 4,
          ));
        },
      );
    },
  );

  testWidgets(
    'Given a message begun in a chat beside its threads, '
    'when the window narrows to a phone\'s width, '
    'then the chat stands in front, the keys and your cursor in your message.',
    (tester) async {
      await startThreaded(
        tester,
        Threaded.backend(),
        size: besideWindow,
        frame: FakeFrame(),
      );
      await goThrough(tester, PanelKind.threads);
      await settle(tester);
      await writeIn(tester, chatField, 'Draw the rail', cursor: 4);

      await resizeTo(tester, narrowWindow);

      expect(find.byType(ThreadsScreen), findsNothing);
      expect(boxWithKeys(tester), (
        of: BoxOf.chat,
        words: 'Draw the rail',
        cursor: 4,
      ));
    },
  );

  testWidgets("Given a new thread's first words written in its card, "
      'when they are sent, '
      "then the thread's own box has the keys.", (tester) async {
    await startThreaded(
      tester,
      Threaded.backend(),
      size: besideWindow,
      frame: FakeFrame(),
    );
    await restOn(
      tester,
      find.text(Threaded.askThreads.text, findRichText: true),
    );
    await tapThenSettle(tester, replyInThreadOn(Threaded.askThreads.text));
    await tester.enterText(
      find.descendant(of: replyCard, matching: find.byType(EditableText)).last,
      'Start with the levels',
    );

    await pressKey(tester, LogicalKeyboardKey.enter);
    await settle(tester);

    expect(boxWithKeys(tester), (of: BoxOf.thread, words: '', cursor: 0));
  });

  testWidgets(
    'Given the only decision on you beside its chat, an option picked, '
    'when Enter is pressed in its box, '
    "then the chat's box has the keys.",
    (tester) async {
      await _showP8Beside(
        tester,
        DecisionsPage.backend(decisions: [DecisionsPage.p8]),
      );
      await tester.tap(inPanel(find.text('Docked, with Pop out')));
      await settle(tester);
      await tester.tap(_decisionField);
      await tester.pump();

      await pressKey(tester, LogicalKeyboardKey.enter);
      await settle(tester);

      expect(find.byType(DecisionPane), findsNothing);
      expect(boxWithKeys(tester)?.of, BoxOf.chat);
    },
  );

  testWidgets(
    'Given a decision opened beside its chat, with the keys in no box, '
    'when it is closed, '
    "then the chat's box has the keys.",
    (tester) async {
      await _showP8Beside(tester, DecisionsPage.backend());

      await closeSidePanel(tester);

      expect(boxWithKeys(tester)?.of, BoxOf.chat);
    },
  );

  group('Given a message begun in a chat,', () {
    Future<void> begin(WidgetTester tester) async {
      setWindowSize(tester, besideWindow);
      await pumpApp(
        tester,
        backend: DecisionsPage.backend(),
        frame: FakeFrame(),
      );
      await readDecisions(tester);
      await showChat(tester, DecisionsPage.designPages.id);
      await tester.enterText(chatField, 'Draw the rail');
    }

    Future<void> clickThread(WidgetTester tester) async {
      await tester.tapAt(
        tester.getCenter(find.byType(ChatArea)),
        kind: PointerDeviceKind.mouse,
      );
      await settle(tester);
    }

    testWidgets('when you click its thread, '
        'then the keys are in no box.', (tester) async {
      await begin(tester);

      await clickThread(tester);

      expect(boxWithKeys(tester), isNull);
    });

    testWidgets(
      'when you click its thread, and Ctrl+/ opens Keys and Escape closes it, '
      'then the keys are in no box (the owner on A394, round 4).',
      (tester) async {
        await begin(tester);

        await clickThread(tester);
        await pressShowKeys(tester);
        await pressKey(tester, LogicalKeyboardKey.escape);
        await settle(tester);

        expect(boxWithKeys(tester), isNull);
      },
    );
  });

  testWidgets('Given a decision open over its chat on the phone, '
      'when it is left with Back, '
      'then no box has the keys.', (tester) async {
    setPhoneDrawingSize(tester);
    await pumpApp(tester, backend: DecisionsPage.backend());
    await readDecisions(tester);
    await showChat(tester, DecisionsPage.designPages.id);
    openDecision(tester, DecisionsPage.p8.id);
    await tester.pump();
    await settle(tester);

    await tester.binding.handlePopRoute();
    await settle(tester);

    expect(find.byType(ChatScreen), findsOneWidget);
    expect(boxWithKeys(tester), isNull);
  });
}
