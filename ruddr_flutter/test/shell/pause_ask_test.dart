import 'dart:io' show SocketException;

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/shell/chat_list.dart' show ChatRow;
import 'package:ruddr_flutter/src/widgets/popover.dart' show PopPanel;

import '../support/app.dart';
import '../support/ask_once.dart';
import '../support/buttons.dart';
import '../support/chat_menu.dart';
import '../support/motion.dart';
import '../support/semantics.dart';
import '../support/short_menu_fixtures.dart';
import '../support/standing_sheets.dart' show toastWords;
import '../support/templates.dart' show buttonSaying;
import 'pause_test.dart' show pauseButton;

// Pause asks first (small-r4/p2 A; shell.md, *One chat's Pause asks
// first*; design page 118's `#menu-pause` and `#phone-pause`): from a
// chat's head's Pause, its row's Pause… and the phone's ⋮, it asks how
// many it stops while any of them works, a command one left running
// too, that each finishes its current step, then stops with what still runs
// in its terminal, and that their sessions stay; Pause in ink, Cancel. One with
// nothing at work pauses at once, and Resume asks nothing.

/// Starts the app on page 118's [backend] on the desktop, at its 10:16,
/// and opens [chat].
Future<void> showOnDesktop(
  WidgetTester tester,
  FakeBackend backend,
  ChatId chat,
) => showAgentsPage(tester, backend, chat: chat, at: ShortMenuPage.drawnAt);

/// Starts the app on page 118's [backend] on the phone, at its 10:16, and
/// opens [chat].
Future<void> showOnPhone(
  WidgetTester tester,
  FakeBackend backend,
  ChatId chat,
) => showAgentsPageOnPhone(
  tester,
  backend,
  chat: chat,
  at: ShortMenuPage.drawnAt,
);

/// Clicks the open chat's Pause in its head, and lets what it asks come.
Future<void> clickHeadsPause(WidgetTester tester) async {
  await tester.tap(pauseButton);
  await settle(tester);
}

/// Right-clicks the rail's row of the chat named [name] and chooses [item]
/// in its menu, and lets what that moves end.
Future<void> chooseOnRow(WidgetTester tester, String name, String item) async {
  await rightClick(tester, railRowOf(name));
  await settle(tester);
  await tester.tap(menuItem(item));
  await settle(tester);
}

/// Taps or clicks [label] in the question, and lets what that moves end.
Future<void> answer(WidgetTester tester, String label) async {
  await tester.tap(inQuestion(buttonSaying(label)));
  await settle(tester);
}

/// The question's size and its words, a line each; null once it's gone.
String? questionAsDrawn(WidgetTester tester) => question.evaluate().isEmpty
    ? null
    : [tester.getSize(question), ...questionWords(tester)].join('\n');

void main() {
  readsSemantics();

  group(
    'Given design page 118\'s chats on the desktop, Ruddr Coordinator open, at work with 20 of its 26 members,',
    () {
      late FakeBackend backend;

      setUp(() => backend = ShortMenuPage.backend());

      testWidgets(
        "when its head's Pause is clicked, then Pause, and the connection drops as the server answers, "
        'then the question goes for good, and the pause stays on its way on its row, with no toast (A426).',
        (tester) async {
          const dropped = SocketException('Connection reset by peer');
          backend.chatMenuRefusal = dropped;
          await showOnDesktop(tester, backend, ShortMenuPage.coordinator.id);
          await clickHeadsPause(tester);

          await answer(tester, 'Pause');

          expect(tester.takeException(), same(dropped));
          expect(
            {
              'asks': question.evaluate().length,
              'pausing': tester
                  .widget<ChatRow>(
                    find.byWidgetPredicate(
                      (widget) =>
                          widget is ChatRow &&
                          widget.chat.id == ShortMenuPage.coordinator.id,
                    ),
                  )
                  .chat
                  .pausing,
              'toast': toastWords(tester),
            },
            {'asks': 0, 'pausing': true, 'toast': <String>[]},
          );
        },
      );

      testWidgets(
        "when its head's Pause is clicked, "
        'then it asks to pause Ruddr Coordinator and its team, saying 21 of its 27 agents are at work, that each finishes its current step, then stops with what still runs in its terminal, and that their sessions stay, with Cancel and Pause (small-r4/p2 A, handbrake/p1 A).',
        (tester) async {
          await showOnDesktop(tester, backend, ShortMenuPage.coordinator.id);

          await clickHeadsPause(tester);

          expect(questionWords(tester), [
            'Pause Ruddr Coordinator and its team?',
            '21 of its 27 agents are at work. Each finishes its current '
                'step, then stops with what still runs in its terminal.',
            'Their sessions stay, and Resume continues from there.',
            'Cancel',
            'Pause',
          ]);
        },
      );

      testWidgets(
        "when its head's Pause is clicked, "
        "then nothing is paused yet, and its head's Pause is a toggle pressed while it asks, on the raised ground, its icon in ink (small-r4/p2 A).",
        (tester) async {
          await showOnDesktop(tester, backend, ShortMenuPage.coordinator.id);

          await clickHeadsPause(tester);

          expect(backend.pauses, isEmpty);
          expect(
            toggleFaceOf(tester, pauseButton),
            pressedFace(paletteOf(tester, pauseButton)),
          );
        },
      );

      testWidgets("when its head's Pause and then Cancel are clicked, "
          "then its head's Pause stands as it did before it asked.", (
        tester,
      ) async {
        await showOnDesktop(tester, backend, ShortMenuPage.coordinator.id);
        final before = toggleFaceOf(tester, pauseButton);

        await clickHeadsPause(tester);
        await answer(tester, 'Cancel');

        expect(toggleFaceOf(tester, pauseButton), before);
      });

      testWidgets("when its head's Pause is clicked, "
          "then the question's Pause stands on the ink (small-r4/p2 A).", (
        tester,
      ) async {
        await showOnDesktop(tester, backend, ShortMenuPage.coordinator.id);

        await clickHeadsPause(tester);

        final pause = inQuestion(buttonSaying('Pause'));
        expect(faceOf(tester, pause), inkFace(paletteOf(tester, pause)));
      });

      testWidgets(
        "when its head's Pause and then the question's Pause are clicked, "
        'then the server is asked to pause Ruddr Coordinator, and the question goes.',
        (tester) async {
          await showOnDesktop(tester, backend, ShortMenuPage.coordinator.id);
          await clickHeadsPause(tester);

          await answer(tester, 'Pause');

          expect(backend.pauses, [ShortMenuPage.coordinator.id]);
          expect(question, findsNothing);
        },
      );

      testWidgets(
        "when its head's Pause and then the question's Pause are clicked, "
        'then the question goes on the words it was answered on, at the size it stood (small-r4/p2 A).',
        (tester) async {
          await showOnDesktop(tester, backend, ShortMenuPage.coordinator.id);
          await clickHeadsPause(tester);
          final answered = questionAsDrawn(tester);

          await tester.tap(inQuestion(buttonSaying('Pause')));
          final going = await eachFrame(
            tester,
            motionLimit,
            () => questionAsDrawn(tester),
          );

          expect(going.nonNulls.toSet(), {answered});
        },
      );

      testWidgets("when its head's Pause and then Cancel are clicked, "
          'then the question goes, and nothing is paused.', (tester) async {
        await showOnDesktop(tester, backend, ShortMenuPage.coordinator.id);
        await clickHeadsPause(tester);

        await answer(tester, 'Cancel');

        expect(backend.pauses, isEmpty);
        expect(question, findsNothing);
      });

      testWidgets(
        "when its head's Pause is clicked and its whole team then comes to rest, "
        'then the question says none of its 27 agents is at work now, its line of the sessions as it was.',
        (tester) async {
          await showOnDesktop(tester, backend, ShortMenuPage.coordinator.id);
          await clickHeadsPause(tester);

          backend.chats = ShortMenuPage.teamAtRest;
          await deliver(tester);
          await settle(tester);

          expect(questionWords(tester), [
            'Pause Ruddr Coordinator and its team?',
            'None of its 27 agents is at work now.',
            'Their sessions stay, and Resume continues from there.',
            'Cancel',
            'Pause',
          ]);
        },
      );

      testWidgets(
        "when its head's Pause is clicked, its whole team then comes to rest, and the question's Pause is clicked, "
        'then the server is asked to pause Ruddr Coordinator.',
        (tester) async {
          await showOnDesktop(tester, backend, ShortMenuPage.coordinator.id);
          await clickHeadsPause(tester);
          backend.chats = ShortMenuPage.teamAtRest;
          await deliver(tester);
          await settle(tester);

          await answer(tester, 'Pause');

          expect(backend.pauses, [ShortMenuPage.coordinator.id]);
        },
      );

      testWidgets(
        "when Ruddr Coordinator's row is right-clicked and Pause… chosen, "
        'then it asks to pause Ruddr Coordinator and its team, as its head does.',
        (tester) async {
          await showOnDesktop(tester, backend, ShortMenuPage.coordinator.id);

          await chooseOnRow(tester, 'Ruddr Coordinator', 'Pause…');

          expect(
            inQuestion(find.text('Pause Ruddr Coordinator and its team?')),
            findsOneWidget,
          );
        },
      );

      testWidgets(
        "when Marketing's row is right-clicked and Pause… chosen, "
        "then it asks to pause Marketing, saying it's at work, that it finishes its current step, then stops with what still runs in its terminal, and that its session stays (small-r4/p2 A, handbrake/p1 A).",
        (tester) async {
          await showOnDesktop(tester, backend, ShortMenuPage.coordinator.id);

          await chooseOnRow(tester, 'Marketing', 'Pause…');

          expect(questionWords(tester), [
            'Pause Marketing?',
            "It's at work. It finishes its current step, then stops with what "
                'still runs in its terminal.',
            'Its session stays, and Resume continues from there.',
            'Cancel',
            'Pause',
          ]);
        },
      );

      testWidgets(
        "when Payments' row is right-clicked and Pause… chosen, "
        "then it asks to pause Payments, saying it's at work, as the command it left running still runs (small-r4/p2 A).",
        (tester) async {
          await showOnDesktop(tester, backend, ShortMenuPage.coordinator.id);

          await chooseOnRow(tester, 'Payments', 'Pause…');

          expect(questionWords(tester).take(2), [
            'Pause Payments?',
            "It's at work. It finishes its current step, then stops with what "
                'still runs in its terminal.',
          ]);
        },
      );

      testWidgets(
        "when Embedded test database's row is right-clicked and Pause… chosen, "
        'then the server is asked to pause it at once, as nothing of it is at work, and nothing asks (small-r4/p2 A).',
        (tester) async {
          await showOnDesktop(tester, backend, ShortMenuPage.coordinator.id);

          await chooseOnRow(tester, 'Embedded test database', 'Pause…');

          expect(backend.pauses, [ShortMenuPage.embeddedDatabase.id]);
          expect(question, findsNothing);
        },
      );

      testWidgets(
        "when Ruddr Councilor's row, paused, is right-clicked and Resume chosen, "
        'then the server is asked to resume it, and nothing asks (small-r4/p2 A).',
        (tester) async {
          await showOnDesktop(tester, backend, ShortMenuPage.coordinator.id);

          await chooseOnRow(tester, 'Ruddr Councilor', 'Resume');

          expect(backend.resumes, [ShortMenuPage.councilor.id]);
          expect(question, findsNothing);
        },
      );

      testWidgets(
        "when app-implementer, its member at work, is open and its head's Pause clicked, "
        'then it asks to pause app-implementer alone, by its name in its team.',
        (tester) async {
          await showOnDesktop(tester, backend, ShortMenuPage.coordinator.id);
          await showChat(tester, ShortMenuPage.appImplementer.id);

          await clickHeadsPause(tester);

          expect(questionWords(tester).take(2), [
            'Pause app-implementer?',
            "It's at work. It finishes its current step, then stops with what "
                'still runs in its terminal.',
          ]);
        },
      );
    },
  );

  testWidgets(
    "Given design page 118's chats on the desktop, Marketing open, at work alone, on a server that waits for each turn's end, "
    "when its head's Pause is clicked, "
    'then it asks as before, saying it stops once its turn ends.',
    (tester) async {
      final backend = ShortMenuPage.backend(told: null);
      await showOnDesktop(tester, backend, ShortMenuPage.marketing.id);

      await clickHeadsPause(tester);

      expect(questionWords(tester).take(2), [
        'Pause Marketing?',
        "It's at work. It stops once its turn ends, with what still runs in "
            'its terminal.',
      ]);
    },
  );

  testWidgets(
    "Given design page 118's chats on the desktop, Marketing open, at work alone, its head on one line, "
    "when its head's Pause is clicked, "
    "then the question stands under the head, its start at its Pause's (design page 118's `#menu-pause`).",
    (tester) async {
      final backend = ShortMenuPage.backend();
      await showOnDesktop(tester, backend, ShortMenuPage.marketing.id);

      await clickHeadsPause(tester);

      final pause = tester.getRect(pauseButton);
      final asks = tester.getRect(
        find.ancestor(of: question, matching: find.byType(PopPanel)),
      );
      expect(
        (
          start: (asks.left - pause.left).abs() < 1,
          under: asks.top > pause.bottom,
        ),
        (start: true, under: true),
      );
    },
  );

  testWidgets(
    "Given design page 118's chats on the desktop, Ruddr Coordinator and its team at rest, Ruddr Coordinator open, "
    "when its head's Pause is clicked, "
    'then the server is asked to pause it at once, and nothing asks (small-r4/p2 A).',
    (tester) async {
      final backend = ShortMenuPage.backend(chats: ShortMenuPage.teamAtRest);
      await showOnDesktop(tester, backend, ShortMenuPage.coordinator.id);

      await clickHeadsPause(tester);

      expect(backend.pauses, [ShortMenuPage.coordinator.id]);
      expect(question, findsNothing);
    },
  );

  group(
    "Given design page 118's chats on the phone, Ruddr Coordinator open, at work with 20 of its 26 members,",
    () {
      late FakeBackend backend;

      setUp(() => backend = ShortMenuPage.backend());

      /// Taps ⋮ in the chat's app bar, then Pause… in its sheet, and lets
      /// what that asks come.
      Future<void> tapPauseInSheet(WidgetTester tester) async {
        await tester.tap(headerMenu);
        await settle(tester);
        await tester.tap(menuItem('Pause…'));
        await settle(tester);
      }

      testWidgets(
        'when ⋮ and Pause… are tapped, '
        'then it asks to pause Ruddr Coordinator and its team, saying 21 of its 27 agents are at work, with Cancel and Pause, as on the desktop.',
        (tester) async {
          await showOnPhone(tester, backend, ShortMenuPage.coordinator.id);

          await tapPauseInSheet(tester);

          expect(questionWords(tester), [
            'Pause Ruddr Coordinator and its team?',
            '21 of its 27 agents are at work. Each finishes its current '
                'step, then stops with what still runs in its terminal.',
            'Their sessions stay, and Resume continues from there.',
            'Cancel',
            'Pause',
          ]);
        },
      );

      testWidgets(
        'when ⋮ and Pause… are tapped, '
        "then the question stands at the screen's centre, over the whole screen dimmed, its sheet gone (design page 118's `#phone-pause`).",
        (tester) async {
          await showOnPhone(tester, backend, ShortMenuPage.coordinator.id);

          await tapPauseInSheet(tester);

          expect(
            (
              centred: questionOffCentre(tester).distance < 1,
              dimmed: screenDimmed(tester),
              sheets: chatMenu.evaluate().length,
            ),
            (centred: true, dimmed: true, sheets: 0),
          );
        },
      );

      testWidgets('when ⋮, Pause… and then Pause are tapped, '
          'then the server is asked to pause Ruddr Coordinator.', (
        tester,
      ) async {
        await showOnPhone(tester, backend, ShortMenuPage.coordinator.id);
        await tapPauseInSheet(tester);

        await answer(tester, 'Pause');

        expect(backend.pauses, [ShortMenuPage.coordinator.id]);
      });

      testWidgets('when ⋮, Pause… and then Cancel are tapped, '
          'then the question goes, and nothing is paused.', (tester) async {
        await showOnPhone(tester, backend, ShortMenuPage.coordinator.id);
        await tapPauseInSheet(tester);

        await answer(tester, 'Cancel');

        expect(backend.pauses, isEmpty);
        expect(question, findsNothing);
      });

      testWidgets(
        'when ⋮ and Pause… are tapped and its whole team then comes to rest, '
        'then the question says none of its 27 agents is at work now.',
        (tester) async {
          await showOnPhone(tester, backend, ShortMenuPage.coordinator.id);
          await tapPauseInSheet(tester);

          backend.chats = ShortMenuPage.teamAtRest;
          await deliver(tester);
          await settle(tester);

          expect(
            inQuestion(find.text('None of its 27 agents is at work now.')),
            findsOneWidget,
          );
        },
      );
    },
  );

  testWidgets(
    "Given design page 118's chats on the phone, Ruddr Councilor open, paused, "
    'when ⋮ and Resume are tapped, '
    'then the server is asked to resume it, and nothing asks (small-r4/p2 A).',
    (tester) async {
      final backend = ShortMenuPage.backend();
      await showOnPhone(tester, backend, ShortMenuPage.councilor.id);

      await tester.tap(headerMenu);
      await settle(tester);
      await tester.tap(menuItem('Resume'));
      await settle(tester);

      expect(backend.resumes, [ShortMenuPage.councilor.id]);
      expect(question, findsNothing);
    },
  );
}
