import 'dart:async';
import 'dart:ui' show SemanticsAction, Tristate;

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/material.dart';
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/phone/chat_screen.dart';
import 'package:ruddr_flutter/src/phone/decision_screen.dart';
import 'package:ruddr_flutter/src/phone/page_screen.dart';
import 'package:ruddr_flutter/src/shell/draft_sync.dart' show draftPause;
import 'package:ruddr_flutter/src/shell/composer.dart';
import 'package:ruddr_flutter/src/shell/decision_thread.dart';
import 'package:ruddr_flutter/src/shell/decision_view.dart';
import 'package:ruddr_flutter/src/widgets/buttons.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';

import '../support/app.dart';
import '../support/decision_fixtures.dart';
import '../support/decision_panel.dart' show wordsIn;
import '../support/fixtures.dart';
import '../support/focus.dart' show chatRowOf;
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/phone_decision.dart';
import '../support/phone_decision_fixtures.dart';
import '../support/semantics.dart';
import '../support/system.dart';
import '../support/buttons.dart';
import '../support/templates.dart' show buttonSaying;

/// A's words, on its page.
const aWords =
    'Needs you, then chats, with GitHub, Notes and Machine at its foot. No '
    'bottom tabs.';

/// B's words, on its page.
const bWords =
    'Home, Needs you, GitHub and Machine, one tap apart from anywhere.';

/// Design pages' row on Home, where P13 waits on you.
final p13sRow = chatRowOf('Design pages');

/// Opens P13 over Design pages' chat as its call does, and lets it slide in.
Future<void> callOpensP13(WidgetTester tester) => showOverChat(
  tester,
  PhoneDecisionPage.p13.id,
  DecisionsPage.designPages.id,
);

/// After P13 settled, as the page's Answered draws it.
final afterTheSettle = DateTime(2026, 11, 6, 14, 35);

/// How much shows across of the field's Send, as it opens in or folds
/// away: the width of what cuts it.
double sendShown(WidgetTester tester) => tester
    .getSize(
      find
          .ancestor(
            of: onDecision(find.byType(SendButton)),
            matching: find.byType(ClipRect),
          )
          .first,
    )
    .width;

/// Whether the button [button] finds takes a tap.
bool takesTap(WidgetTester tester, Finder button) =>
    tester.widget<Button>(button).onPressed != null;

void main() {
  readsSemantics();

  group('Given P13 waiting on you, Home showing,', () {
    late FakeBackend backend;

    setUp(() => backend = PhoneDecisionPage.backend());

    testWidgets('when its call opens it, '
        'then its own screen shows its question.', (tester) async {
      await showHome(tester, backend);

      await callOpensP13(tester);

      expect(
        onDecision(find.text(PhoneDecisionPage.p13Question)),
        findsOneWidget,
      );
    });

    testWidgets('when its call opens it, '
        "then Design pages' chat is put under its screen.", (tester) async {
      await showHome(tester, backend);

      await callOpensP13(tester);

      expect(
        tester
            .widget<ChatScreen>(find.byType(ChatScreen, skipOffstage: false))
            .chat,
        DecisionsPage.designPages.id,
      );
    });

    testWidgets('when its call opens it, '
        'then midway its screen is sliding in from the right.', (tester) async {
      await showHome(tester, backend);

      openOverChat(
        tester,
        PhoneDecisionPage.p13.id,
        DecisionsPage.designPages.id,
      );
      await tester.pump();
      await tester.pump(midMotion);

      expect(
        tester.getTopLeft(find.byType(DecisionScreen)).dx,
        inExclusiveRange(0, phoneDrawing.width),
      );
    });
  });

  testWidgets(
    'Given P13 the one decision waiting on you, Home showing, '
    'when its call opens it, swipe to A and tap Answer, '
    "then Design pages' chat shows, which its call put under it, P13's screen gone.",
    (tester) async {
      final backend = PhoneDecisionPage.backend(
        decisions: PhoneDecisionPage.p13Alone,
      );
      await showHome(tester, backend);

      await callOpensP13(tester);
      await swipeToOption(tester, pages: 1);
      await tapAndSettle(tester, answerButton);

      expect(find.byType(DecisionScreen), findsNothing);
      expect(
        tester.widget<ChatScreen>(find.byType(ChatScreen)).chat,
        DecisionsPage.designPages.id,
      );
    },
  );

  group('Given P13 the one decision waiting on you, Home showing,', () {
    late FakeBackend backend;

    setUp(
      () => backend = PhoneDecisionPage.backend(
        decisions: PhoneDecisionPage.p13Alone,
      ),
    );

    testWidgets("when its call opens it and then Android's Back, "
        "then Design pages' chat shows, put under P13 as it opened.", (
      tester,
    ) async {
      await showHome(tester, backend);
      await callOpensP13(tester);

      await tester.binding.handlePopRoute();
      await settle(tester);

      expect(find.byType(DecisionScreen), findsNothing);
      expect(find.byType(DecisionsScreen), findsNothing);
      expect(
        tester.widget<ChatScreen>(find.byType(ChatScreen)).chat,
        DecisionsPage.designPages.id,
      );
    });

    testWidgets("when its call opens it and then Android's Back twice, "
        'then Home shows, with no chat open.', (tester) async {
      await showHome(tester, backend);
      await callOpensP13(tester);

      await tester.binding.handlePopRoute();
      await settle(tester);
      await tester.binding.handlePopRoute();
      await settle(tester);

      expect(find.byType(ChatScreen), findsNothing);
      expect(p13sRow, findsOneWidget);
    });

    testWidgets("when its call opens it and then Android's Back three times, "
        'then Home shows, with no chat open.', (tester) async {
      await showHome(tester, backend);
      await callOpensP13(tester);

      await tester.binding.handlePopRoute();
      await settle(tester);
      await tester.binding.handlePopRoute();
      await settle(tester);
      await tester.binding.handlePopRoute();
      await settle(tester);

      expect(find.byType(ChatScreen), findsNothing);
      expect(p13sRow, findsOneWidget);
    });

    testWidgets("when its call opens it, B's dot and then Android's Back, "
        "then P13's question page shows, its dot marked.", (tester) async {
      await showHome(tester, backend);
      await callOpensP13(tester);
      await tapAndSettle(tester, find.bySemanticsLabel('Option B'));

      await tester.binding.handlePopRoute();
      await settle(tester);

      expect(
        onDecision(find.text(PhoneDecisionPage.p13Question)),
        findsOneWidget,
      );
      expect(
        tester.getSemantics(find.bySemanticsLabel('The question')),
        isSemantics(isSelected: true),
      );
    });

    testWidgets("when its call opens it, B's dot and then Android's Back, "
        "then midway the question's page is gliding in from the left.", (
      tester,
    ) async {
      final question = onDecision(find.text(PhoneDecisionPage.p13Question));
      await showHome(tester, backend);
      await callOpensP13(tester);
      await tapAndSettle(tester, find.bySemanticsLabel('Option B'));

      await tester.binding.handlePopRoute();
      // The shell's navigator hands Back on to the screen's a frame on,
      // and the glide starts with the frame after.
      await tester.pump();
      await tester.pump();
      await tester.pump(midMotion);
      final midway = tester.getTopLeft(question).dx;
      await settle(tester);

      expect(
        midway,
        inExclusiveRange(-phoneDrawing.width, tester.getTopLeft(question).dx),
      );
    });

    testWidgets(
      "when its call opens it, B's dot and then Android's Back twice, "
      "then Design pages' chat shows in P13's place.",
      (tester) async {
        await showHome(tester, backend);
        await callOpensP13(tester);
        await tapAndSettle(tester, find.bySemanticsLabel('Option B'));

        await tester.binding.handlePopRoute();
        await settle(tester);
        await tester.binding.handlePopRoute();
        await settle(tester);

        expect(find.byType(DecisionScreen), findsNothing);
        expect(find.byType(DecisionsScreen), findsNothing);
        expect(
          tester.widget<ChatScreen>(find.byType(ChatScreen)).chat,
          DecisionsPage.designPages.id,
        );
      },
    );

    testWidgets("when its call opens it, B's dot and then ←, "
        "then Design pages' chat shows in P13's place.", (tester) async {
      await showHome(tester, backend);
      await callOpensP13(tester);
      await tapAndSettle(tester, find.bySemanticsLabel('Option B'));

      await tapAndSettle(tester, onDecision(findGlyph(Glyphs.back)));

      expect(find.byType(DecisionScreen), findsNothing);
      expect(find.byType(DecisionsScreen), findsNothing);
      expect(
        tester.widget<ChatScreen>(find.byType(ChatScreen)).chat,
        DecisionsPage.designPages.id,
      );
    });
  });

  testWidgets("Given reduced motion, P13's screen on B's page, "
      "when you go back with Android's Back, "
      "then the question's page shows at once.", (tester) async {
    setReducedMotion(tester);
    await showPhoneDecision(
      tester,
      PhoneDecisionPage.backend(),
      PhoneDecisionPage.p13.id,
    );
    await tapAndSettle(tester, find.bySemanticsLabel('Option B'));

    await tester.binding.handlePopRoute();
    // The shell's navigator hands Back on to the screen's a frame on.
    await tester.pump();
    await tester.pump();

    expect(
      onDecision(find.text(PhoneDecisionPage.p13Question)),
      findsOneWidget,
    );
    expect(wordsOnDecision(bWords), findsNothing);
  });

  group(
    "Given Observações's question going on without you, nothing waiting on you, Home showing,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = PhoneDecisionPage.backend(
          decisions: [
            DecisionsPage.observacoesQuestion,
            DecisionsPage.screenCheck,
          ],
        ),
      );

      testWidgets('when its call opens it, '
          'then its own screen shows its question.', (tester) async {
        await showHome(tester, backend);

        await showOverChat(
          tester,
          DecisionsPage.observacoesQuestion.id,
          ChatState.observacoes.id,
        );

        expect(
          onDecision(find.text('Observações: which way?')),
          findsOneWidget,
        );
      });

      testWidgets(
        'when its call opens it, swipe to A and tap Answer, '
        "then its screen goes, with no screen check's, as it opened before it.",
        (tester) async {
          await showHome(tester, backend);

          await showOverChat(
            tester,
            DecisionsPage.observacoesQuestion.id,
            ChatState.observacoes.id,
          );
          await swipeToOption(tester, pages: 1);
          await tapAndSettle(tester, answerButton);

          expect(find.byType(DecisionScreen), findsNothing);
        },
      );
    },
  );

  group("Given P13's screen over Home, its v1 seen,", () {
    late FakeBackend backend;

    setUp(
      () => backend = PhoneDecisionPage.backend(
        decisions: PhoneDecisionPage.decisionsWith(
          PhoneDecisionPage.p13.copyWith(seenVersion: 1),
        ),
      ),
    );

    testWidgets('when you tap ←, '
        'then Home shows again, with no chat open.', (tester) async {
      await showPhoneDecision(tester, backend, PhoneDecisionPage.p13.id);

      await tapAndSettle(tester, onDecision(findGlyph(Glyphs.back)));

      expect(find.byType(DecisionScreen), findsNothing);
      expect(find.byType(ChatScreen), findsNothing);
    });

    testWidgets("when you go back with Android's Back, "
        'then Home shows again.', (tester) async {
      await showPhoneDecision(tester, backend, PhoneDecisionPage.p13.id);

      await tester.binding.handlePopRoute();
      await tester.pump();
      await settle(tester);

      expect(find.byType(DecisionScreen), findsNothing);
    });

    testWidgets('when you tap ←, '
        'then midway its screen is sliding out to the right.', (tester) async {
      await showPhoneDecision(tester, backend, PhoneDecisionPage.p13.id);

      await tester.tap(onDecision(findGlyph(Glyphs.back)));
      await tester.pump();
      await tester.pump(midMotion);

      expect(
        tester.getTopLeft(find.byType(DecisionScreen)).dx,
        inExclusiveRange(0, phoneDrawing.width),
      );
    });

    testWidgets('when you tap ←, and its agent replies as it slides out, '
        'then the reply is not marked seen.', (tester) async {
      await showPhoneDecision(tester, backend, PhoneDecisionPage.p13.id);

      await tester.tap(onDecision(findGlyph(Glyphs.back)));
      await tester.pump();
      backend.decisions = PhoneDecisionPage.decisionsWith(
        PhoneDecisionPage.p13.copyWith(seenVersion: 1, replyUnseen: true),
      );
      await deliver(tester);
      await settle(tester);

      expect(backend.seen, isEmpty);
    });
  });

  group("Given Design pages' chat on the phone, P13's card in it,", () {
    late FakeBackend backend;

    setUp(
      () => backend = PhoneDecisionPage.backend(
        threads: {
          DecisionsPage.designPages.id: PhoneDecisionPage.designPagesThread,
        },
      ),
    );

    testWidgets('when you tap Open decision, '
        "then P13's screen shows over the chat.", (tester) async {
      await showHome(tester, backend);
      await showChat(tester, DecisionsPage.designPages.id);

      await tapAndSettle(tester, find.text('Open decision'));

      expect(
        onDecision(find.text(PhoneDecisionPage.p13Question)),
        findsOneWidget,
      );
    });

    testWidgets('when you tap Open decision, and then ←, '
        'then the chat shows again, with no decisions over it.', (
      tester,
    ) async {
      await showHome(tester, backend);
      await showChat(tester, DecisionsPage.designPages.id);

      await tapAndSettle(tester, find.text('Open decision'));
      await tapAndSettle(tester, onDecision(findGlyph(Glyphs.back)));

      expect(find.byType(DecisionScreen), findsNothing);
      expect(find.byType(DecisionsScreen), findsNothing);
      expect(find.byType(ChatScreen), findsOneWidget);
    });

    testWidgets("when you tap Open decision and then Android's Back, "
        'then the chat shows again, with no decisions over it.', (
      tester,
    ) async {
      await showHome(tester, backend);
      await showChat(tester, DecisionsPage.designPages.id);
      await tapAndSettle(tester, find.text('Open decision'));

      await tester.binding.handlePopRoute();
      await settle(tester);

      expect(find.byType(DecisionScreen), findsNothing);
      expect(find.byType(DecisionsScreen), findsNothing);
      expect(find.byType(ChatScreen), findsOneWidget);
    });

    testWidgets(
      'when you write Hello in its composer, open P13 from its card and tap Send before the next frame, '
      'then nothing is sent to the chat under P13.',
      (tester) async {
        await showHome(tester, backend);
        await showChat(tester, DecisionsPage.designPages.id);
        await tester.enterText(composerField, 'Hello');
        await tester.pump();

        await tester.tap(find.text('Open decision'));
        await tester.tap(find.byType(SendButton));
        await tester.pump();
        await tester.pump(motionLimit);

        expect(backend.sent, isEmpty);
      },
    );

    testWidgets(
      'when you tap Open decision with the keyboard up for its composer, '
      'then the composer gives the keyboard up.',
      (tester) async {
        await showHome(tester, backend);
        await showChat(tester, DecisionsPage.designPages.id);
        await tester.showKeyboard(composerField);

        await tapAndSettle(tester, find.text('Open decision'));

        expect(tester.testTextInput.isVisible, isFalse);
      },
    );

    testWidgets(
      'when you tap Open decision with the keyboard up for its composer and then its ←, '
      'then the composer has the keyboard again.',
      (tester) async {
        await showHome(tester, backend);
        await showChat(tester, DecisionsPage.designPages.id);
        await tester.showKeyboard(composerField);

        await tapAndSettle(tester, find.text('Open decision'));
        await tapAndSettle(tester, onDecision(findGlyph(Glyphs.back)));

        expect(
          tester.widget<EditableText>(composerField).focusNode.hasFocus,
          isTrue,
        );
      },
    );
  });

  testWidgets(
    "Given Design pages' chat on the phone, P13's card in it, P13 the one decision waiting on you, "
    'when you tap Open decision, swipe to A and tap Answer, '
    "then the chat shows, P13's screen gone.",
    (tester) async {
      final backend = PhoneDecisionPage.backend(
        decisions: PhoneDecisionPage.p13Alone,
        threads: {
          DecisionsPage.designPages.id: PhoneDecisionPage.designPagesThread,
        },
      );
      await showHome(tester, backend);
      await showChat(tester, DecisionsPage.designPages.id);

      await tapAndSettle(tester, find.text('Open decision'));
      await swipeToOption(tester, pages: 1);
      await tapAndSettle(tester, answerButton);

      expect(find.byType(DecisionScreen), findsNothing);
      expect(find.byType(ChatScreen), findsOneWidget);
    },
  );

  testWidgets(
    "Given Design pages' chat on the phone, P13's card in it, and the server slow to take answers, "
    "when you open P13 from its card, answer A, go back twice with Android's Back, from A's page up to the chat, and the server then takes the answer, "
    'then the chat stays.',
    (tester) async {
      final takes = Completer<void>();
      final backend = PhoneDecisionPage.backend(
        threads: {
          DecisionsPage.designPages.id: PhoneDecisionPage.designPagesThread,
        },
      )..decidedAfter = takes.future;
      await showHome(tester, backend);
      await showChat(tester, DecisionsPage.designPages.id);

      await tapAndSettle(tester, find.text('Open decision'));
      await swipeToOption(tester, pages: 1);
      await tapAndSettle(tester, answerButton);
      for (var back = 0; back < 2; back++) {
        await tester.binding.handlePopRoute();
        await tester.pump();
        await settle(tester);
      }
      takes.complete();
      await tester.pump();
      await settle(tester);

      expect(find.byType(ChatScreen), findsOneWidget);
    },
  );

  testWidgets(
    "Given Observações's chat on the phone, its list's check card in it, "
    'when you tap Note, '
    "then the check's screen shows with the keyboard on its field.",
    (tester) async {
      final backend = PhoneDecisionPage.backend(
        threads: {
          ChatState.observacoes.id: [DecisionsPage.screenCheckCard],
        },
      );
      await showHome(tester, backend);
      await showChat(tester, ChatState.observacoes.id);

      await tapAndSettle(tester, find.text('Note'));

      expect(
        tester
            .widget<EditableText>(onDecision(find.byType(EditableText)))
            .focusNode
            .hasFocus,
        isTrue,
      );
    },
  );

  group("Given P13's screen,", () {
    late FakeBackend backend;

    setUp(() => backend = PhoneDecisionPage.backend());

    testWidgets(
      'when it shows, '
      'then its app bar reads P13 · Shell over Design pages · 1 of 1 waiting on you.',
      (tester) async {
        await showPhoneDecision(tester, backend, PhoneDecisionPage.p13.id);

        expect(onDecision(find.text('P13 · Shell')), findsOneWidget);
        expect(
          onDecision(find.text('Design pages · 1 of 1 waiting on you')),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'when your note goes in, '
      'then its app bar reads Waits on Design pages under P13 · Shell, naming the chat once (L605).',
      (tester) async {
        await showPhoneDecision(tester, backend, PhoneDecisionPage.p13.id);

        backend.decisions = PhoneDecisionPage.decisionsWith(
          PhoneDecisionPage.p13.copyWith(waitsOn: () => WaitsOn.agent),
        );
        await deliver(tester);
        await tester.pumpAndSettle();

        expect(onDecision(find.text('Waits on Design pages')), findsOneWidget);
        expect(onDecision(find.textContaining('Design pages ·')), findsNothing);
      },
    );

    testWidgets('when your note goes in and its agent replies, '
        'then its app bar reads Design pages · 1 of 1 waiting on you again.', (
      tester,
    ) async {
      await showPhoneDecision(tester, backend, PhoneDecisionPage.p13.id);
      backend.decisions = PhoneDecisionPage.decisionsWith(
        PhoneDecisionPage.p13.copyWith(waitsOn: () => WaitsOn.agent),
      );
      await deliver(tester);
      await tester.pumpAndSettle();

      backend.decisions = PhoneDecisionPage.decisionsWith(
        PhoneDecisionPage.p13.copyWith(waitsOn: () => WaitsOn.you),
      );
      await deliver(tester);
      await tester.pumpAndSettle();

      expect(
        onDecision(find.text('Design pages · 1 of 1 waiting on you')),
        findsOneWidget,
      );
    });

    testWidgets(
      'when it shows, '
      'then its question page holds the question, its context, its options in brief and the thread.',
      (tester) async {
        await showPhoneDecision(tester, backend, PhoneDecisionPage.p13.id);

        expect(wordsIn(tester, onDecision(find.byType(PageView))), [
          'How does the phone navigate?',
          'The phone does everything but deep review, so it needs the same '
              'areas as the desktop.',
          'A',
          'Home is the only root',
          'Recommended · 8 captures',
          'B',
          'Bottom tabs',
          '8 captures',
          'THREAD',
          'No notes yet.',
        ]);
      },
    );

    testWidgets('when it shows, '
        "then the question's dot is the one marked.", (tester) async {
      await showPhoneDecision(tester, backend, PhoneDecisionPage.p13.id);

      expect(
        tester.getSemantics(find.bySemanticsLabel('The question')),
        isSemantics(isSelected: true),
      );
    });

    testWidgets('when it shows, '
        'then its foot holds the note field, with Send.', (tester) async {
      await showPhoneDecision(tester, backend, PhoneDecisionPage.p13.id);

      expect(
        onDecision(find.text('Write a note for Design pages')),
        findsOneWidget,
      );
      expect(onDecision(find.byType(SendButton)), findsOneWidget);
    });

    testWidgets(
      'when you swipe left, '
      "then A's page shows the capture bar, its letter, its title, Recommended and its words.",
      (tester) async {
        await showPhoneDecision(tester, backend, PhoneDecisionPage.p13.id);

        await swipeLeft(tester);

        expect(wordsIn(tester, onDecision(find.byType(PageView))), [
          'Chat',
          'Home',
          '412',
          '360',
          'A',
          'Home is the only root',
          'RECOMMENDED',
          aWords,
        ]);
      },
    );

    testWidgets(
      'when you swipe left, '
      "then A's page shows its capture as the bar shows them: in a chat, at 412, light.",
      (tester) async {
        await showPhoneDecision(tester, backend, PhoneDecisionPage.p13.id);

        await swipeLeft(tester);

        expect(
          onDecision(find.bySemanticsLabel('A, chat, 412, light')),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'when you swipe left, '
      "then A's capture is as tall as the page leaves it, its words ending at the page's foot.",
      (tester) async {
        await showPhoneDecision(tester, backend, PhoneDecisionPage.p13.id);

        await swipeLeft(tester);

        // The capture starts at the top of the room the page lays it out
        // in, and the words end at its foot: the capture took what they
        // left.
        final room = tester.getRect(
          find
              .ancestor(
                of: onDecision(find.byType(CaptureWell)),
                matching: find.byType(OptionRoom),
              )
              .first,
        );
        expect(
          tester.getRect(onDecision(find.byType(CaptureWell))).top,
          moreOrLessEquals(room.top, epsilon: 1),
        );
        expect(
          tester.getRect(onDecision(find.byType(SingleChildScrollView))).bottom,
          moreOrLessEquals(room.bottom, epsilon: 1),
        );
      },
    );

    testWidgets('when you swipe left, '
        "then A's capture stands in the page's middle.", (tester) async {
      await showPhoneDecision(tester, backend, PhoneDecisionPage.p13.id);

      await swipeLeft(tester);

      expect(
        tester.getCenter(onDecision(find.byType(CaptureWell))).dx,
        moreOrLessEquals(
          tester.getCenter(onDecision(find.byType(PageView))).dx,
          epsilon: 1,
        ),
      );
    });

    testWidgets("when you choose Home on A's bar and swipe on to B, "
        "then B's page shows its capture on Home too.", (tester) async {
      await showPhoneDecision(tester, backend, PhoneDecisionPage.p13.id);

      await swipeLeft(tester);
      await tapAndSettle(tester, onDecision(find.bySemanticsLabel('Home')));
      await swipeLeft(tester);

      expect(
        onDecision(find.bySemanticsLabel('B, home, 412, light')),
        findsOneWidget,
      );
    });

    testWidgets('when you swipe left, '
        "then A's dot is the one marked.", (tester) async {
      await showPhoneDecision(tester, backend, PhoneDecisionPage.p13.id);

      await swipeLeft(tester);

      expect(
        tester.getSemantics(find.bySemanticsLabel('Option A')),
        isSemantics(isSelected: true),
      );
    });

    testWidgets(
      'when you swipe left, '
      "then its foot's Answer stays golden, as what answers what waits on you.",
      (tester) async {
        await showPhoneDecision(tester, backend, PhoneDecisionPage.p13.id);

        await swipeLeft(tester);

        final answer = onDecision(buttonSaying('Answer A'));
        expect(faceOf(tester, answer), goldFace(paletteOf(tester, answer)));
      },
    );

    testWidgets('when you swipe left, '
        'then its foot holds the field with no Send, and Answer under it.', (
      tester,
    ) async {
      await showPhoneDecision(tester, backend, PhoneDecisionPage.p13.id);

      await swipeLeft(tester);

      expect(
        [
          decisionField.evaluate().length,
          onDecision(find.byType(SendButton)).evaluate().length,
          tester.getRect(answerButton).top >=
              tester.getRect(decisionField).bottom,
        ],
        [1, 0, true],
      );
    });

    testWidgets('when you swipe left with the keyboard up for the field, '
        'then Answer stands above the keyboard, to tap.', (tester) async {
      await showPhoneDecision(tester, backend, PhoneDecisionPage.p13.id);
      await tester.showKeyboard(decisionField);
      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      addTearDown(tester.view.resetViewInsets);

      await swipeLeft(tester);

      expect(
        [
          tester.getRect(answerButton).bottom <= phoneDrawing.height - 300,
          answerButton.hitTestable().evaluate().length,
        ],
        [true, 1],
      );
    });

    testWidgets('when you swipe left, '
        "then within motion.md's limit A's page stands in its place.", (
      tester,
    ) async {
      await showPhoneDecision(tester, backend, PhoneDecisionPage.p13.id);

      await tester.drag(
        onDecision(find.byType(PageView)),
        const Offset(-300, 0),
      );
      await tester.pump();
      await tester.pump(motionLimit);
      final atTheLimit = tester.getTopLeft(wordsOnDecision(aWords)).dx;
      await settle(tester);

      expect(
        atTheLimit,
        moreOrLessEquals(
          tester.getTopLeft(wordsOnDecision(aWords)).dx,
          epsilon: .5,
        ),
      );
    });

    testWidgets('when you swipe left, '
        "then midway A's page is still settling in from the right.", (
      tester,
    ) async {
      await showPhoneDecision(tester, backend, PhoneDecisionPage.p13.id);

      await tester.drag(
        onDecision(find.byType(PageView)),
        const Offset(-300, 0),
      );
      await tester.pump();
      await tester.pump(midMotion);
      final midway = tester.getTopLeft(wordsOnDecision(aWords)).dx;
      await settle(tester);

      expect(
        midway,
        inExclusiveRange(
          tester.getTopLeft(wordsOnDecision(aWords)).dx,
          phoneDrawing.width,
        ),
      );
    });

    testWidgets('when you swipe left, '
        'then midway Answer is fading in under the field.', (tester) async {
      await showPhoneDecision(tester, backend, PhoneDecisionPage.p13.id);

      await tester.drag(
        onDecision(find.byType(PageView)),
        const Offset(-300, 0),
      );
      await tester.pump();
      await tester.pump(midMotion);

      expect(opacityOf(tester, answerButton), inExclusiveRange(0, 1));
    });

    testWidgets('when you swipe left, '
        "then midway the field's Send is folding away.", (tester) async {
      await showPhoneDecision(tester, backend, PhoneDecisionPage.p13.id);
      final open = sendShown(tester);

      await tester.drag(
        onDecision(find.byType(PageView)),
        const Offset(-300, 0),
      );
      await tester.pump();
      await tester.pump(midMotion);

      expect(sendShown(tester), inExclusiveRange(0, open));
    });

    testWidgets("when you drag the question's page right, "
        'then it stays where it is, the first page, but for the stretch.', (
      tester,
    ) async {
      await showPhoneDecision(tester, backend, PhoneDecisionPage.p13.id);
      final question = onDecision(find.text(PhoneDecisionPage.p13Question));
      final before = tester.getTopLeft(question);

      final finger = await tester.startGesture(
        tester.getCenter(onDecision(find.byType(PageView))),
      );
      await finger.moveBy(const Offset(140, 0));
      await tester.pump();
      final held = tester.getTopLeft(question);
      await finger.up();
      await settle(tester);

      expect(held.dx, moreOrLessEquals(before.dx, epsilon: 1));
    });

    testWidgets('when you drag its page left and hold it, '
        'then the page follows your finger.', (tester) async {
      await showPhoneDecision(tester, backend, PhoneDecisionPage.p13.id);
      final question = onDecision(find.text(PhoneDecisionPage.p13Question));

      final finger = await tester.startGesture(
        tester.getCenter(onDecision(find.byType(PageView))),
      );
      await finger.moveBy(const Offset(-40, 0));
      await tester.pump();
      final before = tester.getTopLeft(question).dx;
      await finger.moveBy(const Offset(-100, 0));
      await tester.pump();
      final after = tester.getTopLeft(question).dx;
      await finger.up();
      await settle(tester);

      expect(before - after, moreOrLessEquals(100, epsilon: .5));
    });

    testWidgets("when you tap B's brief, "
        "then B's page shows.", (tester) async {
      await showPhoneDecision(tester, backend, PhoneDecisionPage.p13.id);

      await tapAndSettle(tester, onDecision(find.text('Bottom tabs')));

      expect(wordsOnDecision(bWords), findsOneWidget);
    });

    testWidgets("when you tap B's brief, "
        "then midway B's page is gliding in from the right.", (tester) async {
      await showPhoneDecision(tester, backend, PhoneDecisionPage.p13.id);

      await tester.tap(onDecision(find.text('Bottom tabs')));
      await tester.pump();
      await tester.pump(midMotion);
      final midway = tester.getTopLeft(wordsOnDecision(bWords)).dx;
      await settle(tester);

      expect(
        midway,
        inExclusiveRange(
          tester.getTopLeft(wordsOnDecision(bWords)).dx,
          phoneDrawing.width,
        ),
      );
    });

    testWidgets("when you tap B's dot, "
        "then B's page shows.", (tester) async {
      await showPhoneDecision(tester, backend, PhoneDecisionPage.p13.id);

      await tapAndSettle(tester, find.bySemanticsLabel('Option B'));

      expect(wordsOnDecision(bWords), findsOneWidget);
    });

    testWidgets('when the keyboard comes up for its note field, '
        'then Send stands above the keyboard.', (tester) async {
      await showPhoneDecision(tester, backend, PhoneDecisionPage.p13.id);

      await tester.showKeyboard(onDecision(find.byType(EditableText)));
      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      await tester.pump();

      expect(
        tester.getRect(onDecision(find.byType(SendButton))).bottom,
        lessThanOrEqualTo(phoneDrawing.height - 300),
      );
    });

    testWidgets('when you write Why not tabs? and tap Send, '
        'then the server takes it as a note on the question.', (tester) async {
      await showPhoneDecision(tester, backend, PhoneDecisionPage.p13.id);

      await tester.enterText(
        onDecision(find.byType(EditableText)),
        'Why not tabs?',
      );
      await tester.pump();
      await tapAndSettle(tester, onDecision(find.byType(SendButton)));

      final (id, note) = backend.decided.single;
      expect(id, PhoneDecisionPage.p13.id);
      expect(note.kind, DecisionEntryKind.note);
      expect(note.pin, 'q');
      expect(note.text, 'Why not tabs?');
    });

    testWidgets('when you write Why not tabs? and tap Send, '
        'then its thread holds it, with no mark of the question.', (
      tester,
    ) async {
      await showPhoneDecision(tester, backend, PhoneDecisionPage.p13.id);

      await tester.enterText(
        onDecision(find.byType(EditableText)),
        'Why not tabs?',
      );
      await tester.pump();
      await tapAndSettle(tester, onDecision(find.byType(SendButton)));

      expect(
        wordsIn(tester, onDecision(find.byType(DecisionThread))),
        allOf(contains('Why not tabs?'), isNot(contains('on the question'))),
      );
    });

    testWidgets('when you tap Send with nothing written, '
        'then nothing goes to the server.', (tester) async {
      await showPhoneDecision(tester, backend, PhoneDecisionPage.p13.id);

      await tapAndSettle(tester, onDecision(find.byType(SendButton)));

      expect(backend.decided, isEmpty);
    });

    testWidgets(
      "when you write Why not tabs?, tap A's dot, press Send as the pages move and lift it once A's page shows, "
      'then nothing goes to the server.',
      (tester) async {
        await showPhoneDecision(tester, backend, PhoneDecisionPage.p13.id);

        await tester.enterText(decisionField, 'Why not tabs?');
        await tester.pump();
        await tester.tap(onDecision(find.bySemanticsLabel('Option A')));
        await tester.pump();
        final finger = await tester.startGesture(
          tester.getCenter(onDecision(find.byType(SendButton))),
        );
        await pumpUntilPagesTurn(tester);
        await finger.up();
        await settle(tester);

        expect(backend.decided, isEmpty);
      },
    );

    testWidgets('when you write Why not tabs? and swipe to A, '
        "then A's field holds Why not tabs?.", (tester) async {
      await showPhoneDecision(tester, backend, PhoneDecisionPage.p13.id);

      await tester.enterText(
        onDecision(find.byType(EditableText)),
        'Why not tabs?',
      );
      await swipeToOption(tester, pages: 1);

      expect(
        tester.widget<EditableText>(decisionField).controller.text,
        'Why not tabs?',
      );
    });
  });

  group("Given Search's empty state, a decision with no captures,", () {
    late FakeBackend backend;

    setUp(() => backend = PhoneDecisionPage.backend());

    testWidgets('when its screen shows, '
        'then its options in brief count no captures.', (tester) async {
      await showPhoneDecision(tester, backend, DecisionsPage.search.id);

      expect(wordsIn(tester, onDecision(find.byType(PageView))), [
        'Search: empty state',
        'A',
        'A blank page',
        'B',
        'Recent searches first',
        'Recommended',
        'THREAD',
        'No notes yet.',
      ]);
    });

    testWidgets('when you swipe to A, '
        'then its page has no capture or bar, its title and words alone.', (
      tester,
    ) async {
      await showPhoneDecision(tester, backend, DecisionsPage.search.id);

      await swipeLeft(tester);

      expect(wordsIn(tester, onDecision(find.byType(PageView))), [
        'A',
        'A blank page',
      ]);
    });
  });

  group("Given P13's B rewritten to run longer than its page,", () {
    late FakeBackend backend;

    setUp(() {
      final long = [
        for (var line = 1; line <= 40; line++)
          'Line $line of why bottom tabs keep every area one tap away.',
      ].join(' ');
      backend = PhoneDecisionPage.backend(
        views: {
          PhoneDecisionPage.p13.id: DecisionView(
            version: 1,
            blocks: [
              for (final block in PhoneDecisionPage.p13View.blocks)
                block.id == 'B'
                    ? DecisionBlock(id: 'B', title: 'Bottom tabs', text: long)
                    : block,
            ],
            captures: PhoneDecisionPage.p13Captures,
          ),
        },
      );
    });

    testWidgets("when you swipe to B's page, "
        'then its capture stays in sight at the top, over its bar.', (
      tester,
    ) async {
      await showPhoneDecision(tester, backend, PhoneDecisionPage.p13.id);

      await tapAndSettle(tester, onDecision(find.text('Bottom tabs')));

      final room = tester.getRect(
        find
            .ancestor(
              of: onDecision(find.byType(CaptureWell)),
              matching: find.byType(OptionRoom),
            )
            .first,
      );
      final capture = tester.getRect(onDecision(find.byType(CaptureWell)));
      expect(capture.top, moreOrLessEquals(room.top, epsilon: 1));
      expect(capture.height, greaterThan(0));
      expect(
        capture.bottom,
        lessThanOrEqualTo(
          tester.getRect(onDecision(find.byType(CaptureBar))).top,
        ),
      );
    });

    testWidgets(
      "when you swipe to B's page, "
      "then B's words scroll under its bar, down to the page's room's foot.",
      (tester) async {
        await showPhoneDecision(tester, backend, PhoneDecisionPage.p13.id);

        await tapAndSettle(tester, onDecision(find.text('Bottom tabs')));

        final room = tester.getRect(
          find
              .ancestor(
                of: onDecision(find.byType(CaptureWell)),
                matching: find.byType(OptionRoom),
              )
              .first,
        );
        final words = onDecision(find.byType(SingleChildScrollView));
        expect(
          tester.getRect(words).top,
          greaterThanOrEqualTo(
            tester.getRect(onDecision(find.byType(CaptureBar))).bottom,
          ),
        );
        expect(
          tester.getRect(words).bottom,
          moreOrLessEquals(room.bottom, epsilon: 1),
        );
        expect(
          tester
              .state<ScrollableState>(
                find.descendant(of: words, matching: find.byType(Scrollable)),
              )
              .position
              .maxScrollExtent,
          greaterThan(0),
        );
      },
    );
  });

  testWidgets("Given reduced motion, P13's screen, "
      "when you tap B's brief, "
      "then B's page shows at once.", (tester) async {
    setReducedMotion(tester);
    await showPhoneDecision(
      tester,
      PhoneDecisionPage.backend(),
      PhoneDecisionPage.p13.id,
    );

    await tester.tap(onDecision(find.text('Bottom tabs')));
    await tester.pump();

    expect(wordsOnDecision(bWords), findsOneWidget);
    expect(onDecision(find.text(PhoneDecisionPage.p13Question)), findsNothing);
  });

  group("Given P13's A page, its v1 seen,", () {
    late FakeBackend backend;

    setUp(
      () => backend = PhoneDecisionPage.backend(
        decisions: PhoneDecisionPage.decisionsWith(
          PhoneDecisionPage.p13.copyWith(seenVersion: 1),
        ),
      ),
    );

    // Tells its agent's rewrite of A as v2, as the server does: with the
    // patch in its thread.
    void agentRewritesA() => backend.patch(
      PhoneDecisionPage.p13.id,
      DecisionView(
        version: 2,
        blocks: [
          for (final block in PhoneDecisionPage.p13View.blocks)
            block.id == 'A'
                ? const DecisionBlock(
                    id: 'A',
                    title: 'Home is the only root',
                    text: 'Needs you, then chats. No bottom tabs.',
                    recommended: true,
                  )
                : block,
        ],
        captures: PhoneDecisionPage.p13Captures,
        thread: [
          DecisionEntry(
            kind: DecisionEntryKind.patch,
            at: DateTime(2026, 11, 6, 14, 35),
            block: 'A',
            version: 2,
          ),
        ],
      ),
    );

    testWidgets("when its agent rewrites A's words as v2, "
        "then A's page shows them, marked changed.", (tester) async {
      await showPhoneDecision(tester, backend, PhoneDecisionPage.p13.id);
      await swipeLeft(tester);

      agentRewritesA();
      await deliver(tester);
      await deliver(tester);
      await settle(tester);

      expect(wordsIn(tester, onDecision(find.byType(PageView))), [
        'Chat',
        'Home',
        '412',
        '360',
        'A',
        'Home is the only root',
        'RECOMMENDED',
        'changed',
        'Needs you, then chats. No bottom tabs.',
      ]);
    });

    testWidgets("when its agent rewrites A's words as v2, "
        "and you go to B's page and back, "
        'then A is still marked changed.', (tester) async {
      await showPhoneDecision(tester, backend, PhoneDecisionPage.p13.id);
      await swipeLeft(tester);

      agentRewritesA();
      await deliver(tester);
      await deliver(tester);
      await settle(tester);
      await swipeLeft(tester);
      await swipeRight(tester);

      expect(onDecision(find.text('changed')), findsOneWidget);
    });
  });

  group(
    "Given P13 the one decision waiting on you, its A page, As drawn. written in its field,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = PhoneDecisionPage.backend(
          decisions: PhoneDecisionPage.p13Alone,
        ),
      );

      Future<void> writeOnA(WidgetTester tester) async {
        await showPhoneDecision(tester, backend, PhoneDecisionPage.p13.id);
        await swipeToOption(tester, pages: 1);
        await tester.enterText(decisionField, 'As drawn.');
        await tester.pump();
      }

      testWidgets('when you tap Answer, '
          'then the server takes your answer of A, with As drawn.', (
        tester,
      ) async {
        await writeOnA(tester);

        await tapAndSettle(tester, answerButton);

        final (id, answer) = backend.decided.single;
        expect(id, PhoneDecisionPage.p13.id);
        expect(answer.kind, DecisionEntryKind.answer);
        expect(answer.options, ['A']);
        expect(answer.text, 'As drawn.');
      });

      testWidgets('when you tap Answer, '
          "then P13's screen goes.", (tester) async {
        await writeOnA(tester);

        await tapAndSettle(tester, answerButton);

        expect(screenOf(PhoneDecisionPage.p13.id), findsNothing);
      });

      testWidgets(
        'when you tap Answer, '
        "then midway P13's screen is sliding off to the right, as ← takes it.",
        (tester) async {
          await writeOnA(tester);

          await tester.tap(answerButton);
          await tester.pump();
          await tester.pump(midMotion);

          expect(
            tester.getTopLeft(find.byType(DecisionScreen)).dx,
            inExclusiveRange(0, phoneDrawing.width),
          );
        },
      );

      testWidgets(
        "when you drag back to the question's page, "
        'then a little in Answer still shows, partly, as its room folds away with it.',
        (tester) async {
          await writeOnA(tester);

          await tester.drag(
            onDecision(find.byType(PageView)),
            const Offset(300, 0),
          );
          await tester.pump();
          await tester.pump(midMotion ~/ 2);

          expect([
            opacityOf(tester, answerButton),
            drawnShareOf(
              tester,
              find.ancestor(of: answerButton, matching: find.byType(Button)),
            ),
          ], everyElement(inExclusiveRange(0, 1)));
        },
      );

      testWidgets(
        "when you drag back to the question's page, and tap where Answer stood as it fades, "
        'then the server takes nothing.',
        (tester) async {
          await writeOnA(tester);
          final answer = tester.getCenter(answerButton);

          await tester.drag(
            onDecision(find.byType(PageView)),
            const Offset(300, 0),
          );
          await tester.pump();
          await tester.pump(midMotion);
          await tester.tapAt(answer);
          await tester.pump();
          await settle(tester);

          expect(backend.decided, isEmpty);
        },
      );

      testWidgets(
        "when you tap B's dot, press Answer as the pages move and lift it once B's page shows, "
        'then the server takes nothing.',
        (tester) async {
          await writeOnA(tester);

          await tester.tap(onDecision(find.bySemanticsLabel('Option B')));
          await tester.pump();
          final finger = await tester.startGesture(
            tester.getCenter(answerButton),
          );
          await pumpUntilPagesTurn(tester);
          await finger.up();
          await settle(tester);

          expect(backend.decided, isEmpty);
        },
      );

      testWidgets('when you tap Answer, and open P13 again, '
          'then its thread ends in your answer.', (tester) async {
        await writeOnA(tester);

        await tapAndSettle(tester, answerButton);
        await openPhoneDecision(tester, PhoneDecisionPage.p13.id);

        final words = wordsIn(tester, onDecision(find.byType(PageView)));
        // When stands between them.
        expect(
          (words[words.length - 3], words.last),
          ('answered A', 'As drawn.'),
        );
      });

      testWidgets('when you swipe on to B, '
          "then B's field holds As drawn.", (tester) async {
        await writeOnA(tester);

        await swipeLeft(tester);

        expect(
          tester.widget<EditableText>(decisionField).controller.text,
          'As drawn.',
        );
      });

      testWidgets('when you swipe on to B with the keyboard up, '
          'then the field keeps the keys.', (tester) async {
        await writeOnA(tester);
        await tester.showKeyboard(decisionField);

        await swipeLeft(tester);

        expect(
          tester.widget<EditableText>(decisionField).focusNode.hasFocus,
          isTrue,
        );
      });

      testWidgets('when you swipe on to B and tap Answer, '
          'then the server takes your answer of B, with As drawn.', (
        tester,
      ) async {
        await writeOnA(tester);

        await swipeLeft(tester);
        await tapAndSettle(tester, answerButton);

        final (id, answer) = backend.decided.single;
        expect(id, PhoneDecisionPage.p13.id);
        expect(answer.kind, DecisionEntryKind.answer);
        expect(answer.options, ['B']);
        expect(answer.text, 'As drawn.');
      });

      testWidgets('when you swipe on to B and tap Answer, '
          "then P13's screen goes.", (tester) async {
        await writeOnA(tester);

        await swipeLeft(tester);
        await tapAndSettle(tester, answerButton);

        expect(screenOf(PhoneDecisionPage.p13.id), findsNothing);
      });

      testWidgets("when you swipe back to the question's page and tap Send, "
          'then the server takes As drawn. as a note, not as an answer of A.', (
        tester,
      ) async {
        await writeOnA(tester);

        await swipeRight(tester);
        await tapAndSettle(tester, onDecision(find.byType(SendButton)));

        final (_, note) = backend.decided.single;
        expect(note.kind, DecisionEntryKind.note);
        expect(note.text, 'As drawn.');
      });
    },
  );

  testWidgets(
    "Given P13 the one decision waiting on you, its answer of A on its way from A's page, "
    'when you open its More, and the server then takes the answer, '
    "then P13's screen goes, the menu with it.",
    (tester) async {
      final takes = Completer<void>();
      final backend = PhoneDecisionPage.backend(
        decisions: PhoneDecisionPage.p13Alone,
      )..decidedAfter = takes.future;
      await showPhoneDecision(tester, backend, PhoneDecisionPage.p13.id);
      await swipeToOption(tester, pages: 1);
      await tapAndSettle(tester, answerButton);

      await tapAndSettle(tester, onDecision(find.bySemanticsLabel('More')));
      final menu = find.text('History').evaluate().length;
      takes.complete();
      await tester.pump();
      await settle(tester);

      expect(
        (
          menuOpened: menu,
          screens: screenOf(PhoneDecisionPage.p13.id).evaluate().length,
          menus: find.text('History').evaluate().length,
        ),
        (menuOpened: 1, screens: 0, menus: 0),
      );
    },
  );

  testWidgets(
    "Given P13 the one decision waiting on you, its A page, and the server slow to take answers, "
    "when you tap Answer and swipe back to the question's page, and the server then takes the answer, "
    "then P13's screen goes, as ← takes it.",
    (tester) async {
      final takes = Completer<void>();
      final backend = PhoneDecisionPage.backend(
        decisions: PhoneDecisionPage.p13Alone,
      )..decidedAfter = takes.future;
      await showPhoneDecision(tester, backend, PhoneDecisionPage.p13.id);
      await swipeToOption(tester, pages: 1);

      await tapAndSettle(tester, answerButton);
      await swipeRight(tester);
      takes.complete();
      await tester.pump();
      await settle(tester);

      expect(find.byType(DecisionScreen), findsNothing);
    },
  );

  group(
    "Given P13's A page, As drawn. written in its field, and a server that refuses answers to P13 as settled already,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = PhoneDecisionPage.backend();
        backend.refusals[PhoneDecisionPage.p13.id] = 'P13 is settled already';
      });

      Future<void> writeOnA(WidgetTester tester) async {
        await showPhoneDecision(tester, backend, PhoneDecisionPage.p13.id);
        await swipeToOption(tester, pages: 1);
        await tester.enterText(decisionField, 'As drawn.');
        await tester.pump();
      }

      testWidgets('when you tap Answer, '
          'then the field still holds As drawn.', (tester) async {
        await writeOnA(tester);

        await tapAndSettle(tester, answerButton);

        expect(
          tester.widget<EditableText>(decisionField).controller.text,
          'As drawn.',
        );
      });

      testWidgets('when you tap Answer, '
          'then why it was not sent stands under the field.', (tester) async {
        await writeOnA(tester);

        await tapAndSettle(tester, answerButton);

        final notSent = onDecision(
          find.text('Not sent · P13 is settled already'),
        );
        expect(
          tester.getRect(notSent).top >= tester.getRect(decisionField).bottom,
          isTrue,
        );
      });
    },
  );

  testWidgets(
    "Given P13's A page, your answer of it with As drawn. refused as settled already, and the server taking notes, "
    "when you swipe back to the question's page and tap Send, "
    'then the server takes As drawn. as a note on the question.',
    (tester) async {
      final backend = PhoneDecisionPage.backend();
      backend.refusals[PhoneDecisionPage.p13.id] = 'P13 is settled already';
      await showPhoneDecision(tester, backend, PhoneDecisionPage.p13.id);
      await swipeToOption(tester, pages: 1);
      await tester.enterText(decisionField, 'As drawn.');
      await tapAndSettle(tester, answerButton);
      backend.refusals.remove(PhoneDecisionPage.p13.id);

      await swipeRight(tester);
      await tapAndSettle(tester, onDecision(find.byType(SendButton)));

      final (_, note) = backend.decided.single;
      expect(note.kind, DecisionEntryKind.note);
      expect(note.pin, 'q');
      expect(note.text, 'As drawn.');
    },
  );

  group("Given P3's option 1 page, of several choices,", () {
    late FakeBackend backend;

    setUp(() => backend = PhoneDecisionPage.backend());

    testWidgets('when you tap Tick 1, '
        'then it reads Ticked.', (tester) async {
      await showPhoneDecision(tester, backend, DecisionsPage.p3.id);
      await swipeLeft(tester);

      await tapAndSettle(tester, onDecision(find.text('Tick 1')));

      expect(onDecision(find.text('Ticked')), findsOneWidget);
    });

    testWidgets(
      'when you tap Tick 1, '
      'then a screen reader hears Ticked as chosen, on what it taps (A595).',
      (tester) async {
        await showPhoneDecision(tester, backend, DecisionsPage.p3.id);
        await swipeLeft(tester);

        await tapAndSettle(tester, onDecision(find.text('Tick 1')));

        final ticked = screenReaderNodes()
            .map((node) => node.getSemanticsData())
            .singleWhere((heard) => heard.label == 'Ticked');
        expect(
          (
            chosen: ticked.flagsCollection.isSelected,
            taps: ticked.hasAction(SemanticsAction.tap),
          ),
          (chosen: Tristate.isTrue, taps: true),
        );
      },
    );

    testWidgets('when it shows, '
        'then the field stands over Tick 1 and Answer, side by side.', (
      tester,
    ) async {
      await showPhoneDecision(tester, backend, DecisionsPage.p3.id);

      await swipeLeft(tester);

      final tick = tester.getRect(onDecision(buttonSaying('Tick 1')));
      final answer = tester.getRect(onDecision(buttonSaying('Answer')));
      expect(
        [
          tick.top >= tester.getRect(decisionField).bottom,
          tick.center.dy == answer.center.dy,
          tick.right <= answer.left,
        ],
        [true, true, true],
      );
    });

    testWidgets('when it shows, '
        'then Answer takes no tap, with nothing ticked.', (tester) async {
      await showPhoneDecision(tester, backend, DecisionsPage.p3.id);

      await swipeLeft(tester);

      expect(takesTap(tester, onDecision(buttonSaying('Answer'))), isFalse);
    });

    testWidgets('when you tap Tick 1, '
        'then Answer beside it takes a tap.', (tester) async {
      await showPhoneDecision(tester, backend, DecisionsPage.p3.id);
      await swipeLeft(tester);

      await tapAndSettle(tester, onDecision(find.text('Tick 1')));

      expect(takesTap(tester, onDecision(buttonSaying('Answer 1'))), isTrue);
    });

    testWidgets('when you tap Tick 1, and then Ticked, '
        'then it reads Tick 1 again, Answer taking no tap.', (tester) async {
      await showPhoneDecision(tester, backend, DecisionsPage.p3.id);
      await swipeLeft(tester);

      await tapAndSettle(tester, onDecision(find.text('Tick 1')));
      await tapAndSettle(tester, onDecision(find.text('Ticked')));

      expect(onDecision(find.text('Tick 1')), findsOneWidget);
      expect(takesTap(tester, onDecision(buttonSaying('Answer'))), isFalse);
    });
  });

  group(
    'Given P3 the one decision waiting on you, with 1 and 3 ticked, of several choices,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = PhoneDecisionPage.backend(
          decisions: [
            DecisionsPage.observacoesQuestion,
            DecisionsPage.screenCheck,
            DecisionsPage.p3,
          ],
        ),
      );

      Future<void> tickOneAndThree(WidgetTester tester) async {
        await showPhoneDecision(tester, backend, DecisionsPage.p3.id);
        await swipeLeft(tester);
        await tapAndSettle(tester, onDecision(find.text('Tick 1')));
        await swipeLeft(tester);
        await swipeLeft(tester);
        await tapAndSettle(tester, onDecision(find.text('Tick 3')));
      }

      testWidgets("when you write Both. in 3's field and tap Answer, "
          'then the server takes your answer of 1 and 3, with Both.', (
        tester,
      ) async {
        await tickOneAndThree(tester);

        await tester.enterText(decisionField, 'Both.');
        await tester.pump();
        await tapAndSettle(tester, answerButton);

        final (id, answer) = backend.decided.single;
        expect(id, DecisionsPage.p3.id);
        expect(answer.options, ['1', '3']);
        expect(answer.text, 'Both.');
      });

      testWidgets(
        "when you write Which is cheaper? on the question's page, send it and swipe back to 3, "
        'then 3 reads Ticked, over Answer 1, 3.',
        (tester) async {
          await tickOneAndThree(tester);

          await swipeRight(tester);
          await swipeRight(tester);
          await swipeRight(tester);
          await tester.enterText(decisionField, 'Which is cheaper?');
          await tester.pump(draftPause);
          await deliver(tester);
          await tapAndSettle(tester, onDecision(find.byType(SendButton)));
          await deliver(tester);
          await swipeLeft(tester);
          await swipeLeft(tester);
          await swipeLeft(tester);

          expect(
            (
              notes: [
                for (final (_, note) in backend.decided) note.text,
              ].join(),
              ticked: onDecision(buttonSaying('Ticked')).evaluate().length,
              answers: onDecision(
                buttonSaying('Answer 1, 3'),
              ).evaluate().length,
            ),
            (notes: 'Which is cheaper?', ticked: 1, answers: 1),
          );
        },
      );

      testWidgets(
        "when you tap Answer, its agent replies, and you open P3 again at 3's page, "
        "then neither 1 nor 3 stays ticked, 3's page offering Tick 3 and an Answer that takes no tap.",
        (tester) async {
          await tickOneAndThree(tester);

          await tapAndSettle(tester, answerButton);
          backend.replyToDecision(DecisionsPage.p3.id, 'Which goes first?');
          await deliver(tester);
          await settle(tester);
          await openPhoneDecision(tester, DecisionsPage.p3.id);
          await swipeLeft(tester);
          await swipeLeft(tester);
          await swipeLeft(tester);

          // An option's Answer takes a tap while any option is ticked.
          expect(onDecision(find.text('Tick 3')), findsOneWidget);
          expect(takesTap(tester, onDecision(buttonSaying('Answer'))), isFalse);
        },
      );
    },
  );

  group('Given P3 rewritten with six choices, all six ticked,', () {
    late FakeBackend backend;

    setUp(
      () => backend = PhoneDecisionPage.backend(
        views: {
          DecisionsPage.p3.id: const DecisionView(
            version: 1,
            blocks: [
              DecisionBlock(id: 'q', text: 'What should this include?'),
              DecisionBlock(id: '1', title: 'Captures', text: ''),
              DecisionBlock(id: '2', title: 'Live view', text: ''),
              DecisionBlock(id: '3', title: 'Spike', text: ''),
              DecisionBlock(id: '4', title: 'Keyboard controls', text: ''),
              DecisionBlock(id: '5', title: 'Both themes', text: ''),
              DecisionBlock(id: '6', title: 'Smoke tests', text: ''),
            ],
          ),
        },
      ),
    );

    testWidgets(
      "when you write a six-line note in 6's field over a keyboard 360 tall, "
      'then Answer stands above the keyboard, to tap.',
      (tester) async {
        await showPhoneDecision(tester, backend, DecisionsPage.p3.id);
        for (final option in ['1', '2', '3', '4', '5', '6']) {
          await swipeLeft(tester);
          await tapAndSettle(tester, onDecision(find.text('Tick $option')));
        }

        await tester.showKeyboard(decisionField);
        tester.view.viewInsets = const FakeViewPadding(bottom: 360);
        await tester.enterText(
          decisionField,
          'Keep the captures.\nKeep the live view.\nRun the spike first.\n'
          'Compare both.\nShow the result.\nThen build it.',
        );
        await tester.pump();

        expect(
          tester.getRect(answerButton).bottom,
          lessThanOrEqualTo(phoneDrawing.height - 360),
        );
        expect(answerButton.hitTestable(), findsOneWidget);
      },
    );
  });

  group(
    "Given the screen of Observações's screen check, nothing else on you,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = PhoneDecisionPage.backend(
          decisions: [DecisionsPage.screenCheck],
        ),
      );

      testWidgets('when it shows, '
          'then it has no dots, its one page the question.', (tester) async {
        await showPhoneDecision(tester, backend, DecisionsPage.screenCheck.id);

        expect(find.bySemanticsLabel('The question'), findsNothing);
      });

      testWidgets('when you tap Done, '
          'then the server takes your answer as done.', (tester) async {
        await showPhoneDecision(tester, backend, DecisionsPage.screenCheck.id);

        await tapAndSettle(tester, onDecision(find.text('Done')));

        final (id, answer) = backend.decided.single;
        expect(id, DecisionsPage.screenCheck.id);
        expect(answer.kind, DecisionEntryKind.answer);
        expect(answer.options, isEmpty);
      });

      testWidgets('when you tap Done, '
          'then its screen goes, as ← takes it.', (tester) async {
        await showPhoneDecision(tester, backend, DecisionsPage.screenCheck.id);

        await tapAndSettle(tester, onDecision(find.text('Done')));

        expect(find.byType(DecisionScreen), findsNothing);
      });
    },
  );

  group(
    "Given the screen of Observações's screen check, and a server that refuses answers to it as settled already,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = PhoneDecisionPage.backend();
        backend.refusals[DecisionsPage.screenCheck.id] =
            'C1 is settled already';
      });

      testWidgets(
        'when you tap Done, '
        "then the screen it passed on to says C1 wasn't answered, and why (A425's answer 1).",
        (tester) async {
          await showPhoneDecision(
            tester,
            backend,
            DecisionsPage.screenCheck.id,
          );

          await tapAndSettle(tester, onDecision(find.text('Done')));

          expect(
            onDecision(find.text("C1 wasn't answered · C1 is settled already")),
            findsOneWidget,
          );
        },
      );

      testWidgets(
        "when you tap Done, and then Open C1 on the line saying it wasn't answered, "
        "then C1's screen says why it was not sent.",
        (tester) async {
          await showPhoneDecision(
            tester,
            backend,
            DecisionsPage.screenCheck.id,
          );
          await tapAndSettle(tester, onDecision(find.text('Done')));

          await tapAndSettle(tester, onDecision(find.text('Open C1')));

          expect(
            find.descendant(
              of: screenOf(DecisionsPage.screenCheck.id),
              matching: find.text('Not sent · C1 is settled already'),
            ),
            findsOneWidget,
          );
        },
      );
    },
  );

  group(
    "Given the screen of Observações's release, a check asking for a go, nothing else waiting on you,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = PhoneDecisionPage.backend(
          decisions: [
            DecisionsPage.observacoesQuestion,
            DecisionsPage.releaseCheck,
          ],
        ),
      );

      testWidgets('when it shows, '
          'then it offers Approve, and no Done.', (tester) async {
        await showPhoneDecision(tester, backend, DecisionsPage.releaseCheck.id);

        expect(
          [
            onDecision(find.widgetWithText(Button, 'Approve')),
            onDecision(find.text('Done')),
          ].map((words) => words.evaluate().length),
          [1, 0],
        );
      });

      testWidgets('when you tap Approve, '
          'then the server takes your answer.', (tester) async {
        await showPhoneDecision(tester, backend, DecisionsPage.releaseCheck.id);

        await tapAndSettle(tester, onDecision(find.text('Approve')));

        final (id, answer) = backend.decided.single;
        expect(id, DecisionsPage.releaseCheck.id);
        expect(answer.kind, DecisionEntryKind.answer);
        expect(answer.options, isEmpty);
      });
    },
  );

  group(
    "Given the screen of Observações's release, a check asking for a go, approved at 14:41 and waiting on Observações,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = PhoneDecisionPage.backend(
          decisions: [
            DecisionsPage.releaseCheck.copyWith(
              waitsOn: () => WaitsOn.agent,
              answered: () => const [],
            ),
          ],
          views: {
            DecisionsPage.releaseCheck.id: DecisionsPage.releaseApprovedView,
          },
        ),
      );

      testWidgets('when it shows, '
          'then its band says you approved it, and it waits on Observações.', (
        tester,
      ) async {
        await showPhoneDecision(tester, backend, DecisionsPage.releaseCheck.id);

        expect(
          onDecision(
            find.text(
              'You approved at 14:41, so it waits on Observações until it '
              'settles it or replies. You can still add notes.',
            ),
          ),
          findsOneWidget,
        );
      });

      testWidgets(
        'when it shows, '
        "then its app bar's second line reads Approved · waits on Observações, naming it once (L605).",
        (tester) async {
          await showPhoneDecision(
            tester,
            backend,
            DecisionsPage.releaseCheck.id,
          );

          expect(
            onDecision(find.text('Approved · waits on Observações')),
            findsOneWidget,
          );
        },
      );
    },
  );

  testWidgets(
    "Given the screen of Observações's release, a check asking for a go, approved at 14:41 and settled at 14:44, "
    'when it shows, '
    "then its band, and its thread's answer and settle, read Approved.",
    (tester) async {
      await showPhoneDecision(
        tester,
        PhoneDecisionPage.backend(
          decisions: [
            DecisionsPage.releaseCheck.copyWith(state: DecisionState.settled),
          ],
          views: {
            DecisionsPage.releaseCheck.id:
                DecisionsPage.releaseCheckSettledView,
          },
        ),
        DecisionsPage.releaseCheck.id,
      );

      expect(onDecision(find.text('Approved at 14:44')), findsOneWidget);
      expect(onDecision(find.text('Approved')), findsNWidgets(2));
    },
  );

  group("Given P13 answered A, its screen on A's page,", () {
    late FakeBackend backend;

    setUp(
      () => backend = PhoneDecisionPage.backend(
        views: {PhoneDecisionPage.p13.id: PhoneDecisionPage.p13Answered},
      ),
    );

    testWidgets('when its agent settles it on A and you swipe back, '
        'then it shows it settled on A at 14:34, as you answered.', (
      tester,
    ) async {
      await showPhoneDecision(
        tester,
        backend,
        PhoneDecisionPage.p13.id,
        at: afterTheSettle,
      );
      await swipeLeft(tester);

      agentSettlesP13OnA(backend);
      await deliver(tester);
      await settle(tester);
      await swipeRight(tester);

      expect(
        onDecision(find.text('Settled on A at 14:34, as you answered')),
        findsOneWidget,
      );
    });

    testWidgets('when its agent settles it on A, '
        "then A's page stays, over a field that reopens it (A383; A434).", (
      tester,
    ) async {
      await showPhoneDecision(
        tester,
        backend,
        PhoneDecisionPage.p13.id,
        at: afterTheSettle,
      );
      await swipeLeft(tester);

      agentSettlesP13OnA(backend);
      await deliver(tester);
      await settle(tester);

      expect(wordsOnDecision(aWords), findsOneWidget);
      expect(
        tester.getSemantics(onDecision(find.bySemanticsLabel('Option A'))),
        isSemantics(isSelected: true),
      );
      expect(onDecision(find.text('Write to reopen it')), findsOneWidget);
    });

    testWidgets('when its agent settles it on A, '
        'then midway Answer is fading out under its field (A434).', (
      tester,
    ) async {
      await showPhoneDecision(
        tester,
        backend,
        PhoneDecisionPage.p13.id,
        at: afterTheSettle,
      );
      await swipeLeft(tester);

      agentSettlesP13OnA(backend);
      await deliver(tester);
      await tester.pump(midMotion);

      expect(opacityOf(tester, answerButton), inExclusiveRange(0, 1));
    });

    testWidgets('when its agent settles it on A, '
        "then its app bar's second line reads Design pages · settled.", (
      tester,
    ) async {
      await showPhoneDecision(
        tester,
        backend,
        PhoneDecisionPage.p13.id,
        at: afterTheSettle,
      );

      agentSettlesP13OnA(backend);
      await deliver(tester);
      await settle(tester);

      expect(onDecision(find.text('Design pages · settled')), findsOneWidget);
    });

    testWidgets('when its agent settles it on A, '
        "then midway its app bar's second line is fading to settled.", (
      tester,
    ) async {
      await showPhoneDecision(
        tester,
        backend,
        PhoneDecisionPage.p13.id,
        at: afterTheSettle,
      );

      agentSettlesP13OnA(backend);
      await deliver(tester);
      await tester.pump(midMotion);

      expect(
        opacityOf(tester, onDecision(find.text('Design pages · settled'))),
        inExclusiveRange(0, 1),
      );
    });
  });

  testWidgets(
    'Given P13 settled on A, '
    'when its screen opens, '
    'then it shows how it was settled, its question, its context, its options, its commits, its thread and the field that reopens it (A383; A434).',
    (tester) async {
      final backend = PhoneDecisionPage.backend(
        decisions: PhoneDecisionPage.decisionsWith(
          PhoneDecisionPage.p13.copyWith(state: DecisionState.settled),
        ),
        views: {PhoneDecisionPage.p13.id: PhoneDecisionPage.p13Settled},
      );

      await showPhoneDecision(
        tester,
        backend,
        PhoneDecisionPage.p13.id,
        at: afterTheSettle,
      );

      expect(wordsIn(tester, find.byType(DecisionScreen)), [
        'P13 · Shell',
        'v1',
        'Design pages · settled',
        'Settled on A at 14:34, as you answered',
        'How does the phone navigate?',
        PhoneDecisionPage.p13View.context,
        'A',
        'Home is the only root',
        'Recommended · 8 captures, frozen',
        'B',
        'Bottom tabs',
        'Its captures were deleted at settle',
        'COMMITS',
        'None yet.',
        'THREAD',
        '· 2',
        'answered A',
        '14:33',
        'As drawn.',
        'Design pages · 14:34',
        PhoneDecisionPage.p13Reply.text!,
        'Settled on A',
        'Write to reopen it',
      ]);
    },
  );

  testWidgets('Given P13 built by 3 commits, '
      'when its screen opens, '
      'then it says it was settled on A, built by 3 commits.', (tester) async {
    final backend = PhoneDecisionPage.backend(
      decisions: PhoneDecisionPage.decisionsWith(
        PhoneDecisionPage.p13.copyWith(state: DecisionState.built),
      ),
      views: {
        PhoneDecisionPage.p13.id: PhoneDecisionPage.p13Settled.copyWith(
          commits: DecisionsPage.rowsCommits,
        ),
      },
    );

    await showPhoneDecision(
      tester,
      backend,
      PhoneDecisionPage.p13.id,
      at: afterTheSettle,
    );

    expect(
      onDecision(
        find.text('Settled on A at 14:34, as you answered, built by 3 commits'),
      ),
      findsOneWidget,
    );
  });

  testWidgets(
    'Given P13 waiting, its v1 seen, marked with a reply you have not seen, '
    'when its screen shows, '
    'then the window tells the server you saw it, with no version.',
    (tester) async {
      final backend = PhoneDecisionPage.backend(
        decisions: PhoneDecisionPage.decisionsWith(
          PhoneDecisionPage.p13.copyWith(seenVersion: 1, replyUnseen: true),
        ),
      );

      await showPhoneDecision(tester, backend, PhoneDecisionPage.p13.id);

      expect(backend.seen, [(PhoneDecisionPage.p13.id, null)]);
    },
  );

  testWidgets('Given P13 at v2, the newest you had seen v1, '
      'when its screen shows, '
      'then the window tells the server you saw v2.', (tester) async {
    final backend = PhoneDecisionPage.backend(
      decisions: PhoneDecisionPage.decisionsWith(
        PhoneDecisionPage.p13.copyWith(latestVersion: 2, seenVersion: 1),
      ),
      views: {
        PhoneDecisionPage.p13.id: DecisionView(
          version: 2,
          blocks: PhoneDecisionPage.p13View.blocks,
          captures: PhoneDecisionPage.p13Captures,
        ),
      },
    );

    await showPhoneDecision(tester, backend, PhoneDecisionPage.p13.id);

    expect(backend.seen, [(PhoneDecisionPage.p13.id, 2)]);
  });

  testWidgets("Given P13's screen, its v1 and its replies all seen, "
      'when its agent replies, as the server marks it, '
      'then the window tells the server you saw it, with no version.', (
    tester,
  ) async {
    final backend = PhoneDecisionPage.backend(
      decisions: PhoneDecisionPage.decisionsWith(
        PhoneDecisionPage.p13.copyWith(seenVersion: 1),
      ),
    );
    await showPhoneDecision(tester, backend, PhoneDecisionPage.p13.id);

    backend.decisions = PhoneDecisionPage.decisionsWith(
      PhoneDecisionPage.p13.copyWith(seenVersion: 1, replyUnseen: true),
    );
    await deliver(tester);

    expect(backend.seen, [(PhoneDecisionPage.p13.id, null)]);
  });
}
