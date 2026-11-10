import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/decision_card.dart';
import 'package:ruddr_flutter/src/shell/decision_view.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/decision_fixtures.dart';
import '../support/decision_panel.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/system.dart';
import 'from_agents_test.dart' show tapLine;

/// Starts the app as a desktop drawing on [backend], and shows [chat]'s
/// thread, its cards with their decisions.
Future<void> showChatOn(
  WidgetTester tester,
  FakeBackend backend,
  ChatId chat,
) async {
  setDesktopDrawingSize(tester);
  await pumpApp(tester, backend: backend);
  await readDecisions(tester);
  await showChat(tester, chat);
  await settle(tester);
}

/// Shows [chat]'s thread as the phone holds it, on [backend], its cards
/// with their decisions.
Future<void> showPhoneChatOn(
  WidgetTester tester,
  FakeBackend backend,
  ChatId chat,
) async {
  setPhoneDrawingSize(tester);
  await pumpFrame(tester, PhoneChat(chat: chat), backend: backend);
  await readDecisions(tester);
  await settle(tester);
}

/// The decision card in the open chat's thread.
Finder get decisionCard => find.byType(DecisionCardView);

/// The words the decision card draws, in reading order.
List<String> cardWords(WidgetTester tester) => wordsIn(tester, decisionCard);

/// The words the decision lines in the open chat's thread draw, line by
/// line from the top, as the thread reads them.
List<String> lineWords(WidgetTester tester) {
  final lines = [
    for (final element in find.byType(DecisionLineView).evaluate())
      (
        top: (element.renderObject! as RenderBox).localToGlobal(Offset.zero).dy,
        line: element,
      ),
  ]..sort((a, b) => a.top.compareTo(b.top));
  return [
    for (final (top: _, :line) in lines)
      ...wordsIn(tester, find.byElementPredicate((each) => each == line)),
  ];
}

void main() {
  group("Given Design pages' thread with P8's card, P8 waiting at v2,", () {
    late FakeBackend backend;

    setUp(
      () => backend = DecisionsPage.backend(
        views: {DecisionsPage.p8.id: DecisionsPage.p8Thread},
        threads: {
          DecisionsPage.designPages.id: DecisionsPage.designPagesThread,
        },
      ),
    );

    testWidgets(
      'when the chat shows, '
      'then the card reads its kind, topic and time, its question and its options with their captures, over Open decision.',
      (tester) async {
        await showChatOn(tester, backend, DecisionsPage.designPages.id);

        expect(cardWords(tester), [
          'DECISION',
          'topic: Shell · P8',
          '14:31',
          "Where does the live app's window go?",
          'A',
          'Docked, with Expand',
          '8 captures',
          'B',
          'Always its own window',
          '8 captures',
          'Open decision',
        ]);
      },
    );

    testWidgets(
      'when you open the run under its card, which rests on the patch, '
      'then its lines read your note on A with its words, and the patch to v2 of A.',
      (tester) async {
        await showChatOn(tester, backend, DecisionsPage.designPages.id);

        await tapLine(tester, 'Patched P8');

        expect(lineWords(tester), [
          'Your note on P8 · A',
          'Pop-out or the expand button that we have already added',
          'Patched P8',
          'v2 · A',
        ]);
      },
    );

    testWidgets('when Open decision is clicked, '
        'then P8 opens in the side panel.', (tester) async {
      await showChatOn(tester, backend, DecisionsPage.designPages.id);

      await tester.tap(
        find.descendant(of: decisionCard, matching: find.text('Open decision')),
      );
      await settle(tester);

      expect(
        wordsIn(tester, find.byType(DecisionPane)),
        contains(DecisionsPage.p8Question),
      );
    });

    testWidgets(
      "when P8's agent settles it on A, "
      "then the card's foot says Settled on A beside Open decision, and B counts no captures.",
      (tester) async {
        await showChatOn(tester, backend, DecisionsPage.designPages.id);

        backend
          ..tellView(DecisionsPage.p8.id, DecisionsPage.p8Settled)
          ..decisions = DecisionsPage.decisionsWith(
            DecisionsPage.p8.copyWith(state: DecisionState.settled),
          );
        await deliver(tester);
        await settle(tester);

        expect(cardWords(tester), [
          'DECISION',
          'topic: Shell · P8',
          '14:31',
          "Where does the live app's window go?",
          'A',
          'Docked, with Expand',
          '8 captures',
          'B',
          'Always its own window',
          'Settled on A',
          'Open decision',
        ]);
      },
    );

    testWidgets("when P8's agent settles it on A, "
        'then halfway through Settled on A shows partly as it fades in.', (
      tester,
    ) async {
      await showChatOn(tester, backend, DecisionsPage.designPages.id);

      backend
        ..tellView(DecisionsPage.p8.id, DecisionsPage.p8Settled)
        ..decisions = DecisionsPage.decisionsWith(
          DecisionsPage.p8.copyWith(state: DecisionState.settled),
        );
      await deliver(tester);
      await tester.pump(midMotion);

      expect(
        opacityOf(
          tester,
          find.descendant(
            of: decisionCard,
            matching: find.text('Settled on A'),
          ),
        ),
        inExclusiveRange(0, 1),
      );
    });

    testWidgets("when P8's agent settles it on A, "
        "then nothing moves any more within motion.md's limit.", (
      tester,
    ) async {
      await showChatOn(tester, backend, DecisionsPage.designPages.id);

      backend
        ..tellView(DecisionsPage.p8.id, DecisionsPage.p8Settled)
        ..decisions = DecisionsPage.decisionsWith(
          DecisionsPage.p8.copyWith(state: DecisionState.settled),
        );
      await deliver(tester);
      await tester.pump(motionLimit);

      expect(tester.hasRunningAnimations, isFalse);
    });
  });

  testWidgets(
    "Given reduced motion, Design pages' thread with P8's card, P8 waiting at v2, "
    "when P8's agent settles it on A, "
    'then one frame shows Settled on A whole, and nothing moves.',
    (tester) async {
      setReducedMotion(tester);
      final backend = DecisionsPage.backend(
        views: {DecisionsPage.p8.id: DecisionsPage.p8Thread},
        threads: {
          DecisionsPage.designPages.id: DecisionsPage.designPagesThread,
        },
      );
      await showChatOn(tester, backend, DecisionsPage.designPages.id);

      backend
        ..tellView(DecisionsPage.p8.id, DecisionsPage.p8Settled)
        ..decisions = DecisionsPage.decisionsWith(
          DecisionsPage.p8.copyWith(state: DecisionState.settled),
        );
      await deliver(tester);

      expect(
        (
          opacityOf(
            tester,
            find.descendant(
              of: decisionCard,
              matching: find.text('Settled on A'),
            ),
          ),
          tester.hasRunningAnimations,
        ),
        (1.0, false),
      );
    },
  );

  testWidgets("Given Design pages' thread with P8's card, P8 waiting at v1, "
      'when its agent patches A, as v2, '
      "then the card reads A's new title.", (tester) async {
    final backend = DecisionsPage.backend(
      threads: {DecisionsPage.designPages.id: DecisionsPage.designPagesThread},
    );
    await showChatOn(tester, backend, DecisionsPage.designPages.id);

    backend.tellView(DecisionsPage.p8.id, DecisionsPage.p8Patched);
    await deliver(tester);
    await settle(tester);

    expect(cardWords(tester), [
      'DECISION',
      'topic: Shell · P8',
      '14:31',
      "Where does the live app's window go?",
      'A',
      'Docked, with Expand',
      '8 captures',
      'B',
      'Always its own window',
      '8 captures',
      'Open decision',
    ]);
  });

  testWidgets(
    "Given Design pages' thread once P8 settled on your answer of A, "
    "when you open the run under its card, which rests on the coordinator's words on the settle, "
    "then your answer's line reads You answered P8, with A's title.",
    (tester) async {
      await showChatOn(
        tester,
        DecisionsPage.backend(
          decisions: DecisionsPage.decisionsWith(
            DecisionsPage.p8.copyWith(state: DecisionState.settled),
          ),
          views: {DecisionsPage.p8.id: DecisionsPage.p8Settled},
          threads: {
            DecisionsPage.designPages.id:
                DecisionsPage.designPagesSettledThread,
          },
        ),
        DecisionsPage.designPages.id,
      );

      await tapLine(
        tester,
        "Settled P8 on A. B's captures are gone, and the implementer builds A "
        'next.',
      );

      expect(lineWords(tester), [
        'Your note on P8 · A',
        'Pop-out or the expand button that we have already added',
        'Patched P8',
        'v2 · A',
        'You answered P8',
        'A · Docked, with Expand',
      ]);
    },
  );

  testWidgets(
    "Given Design pages' thread with P17's card, Design pages going on with A, "
    'when the chat shows, '
    "then the card's head says it goes on with A, in place of its time.",
    (tester) async {
      await showChatOn(
        tester,
        DecisionsPage.backend(
          decisions: DecisionsPage.decisionsWith(DecisionsPage.p17),
          threads: {
            DecisionsPage.designPages.id: [
              DecisionCard(
                id: 'decision:17',
                at: DateTime(2026, 11, 6, 14, 31),
                decision: DecisionsPage.p17.id,
              ),
            ],
          },
        ),
        DecisionsPage.designPages.id,
      );

      expect(cardWords(tester).take(3), [
        'DECISION',
        'topic: Shell · P17',
        'Not blocking · goes on with A',
      ]);
    },
  );

  testWidgets("Given Brief's thread with P3's card, of several choices, "
      'when the chat shows, '
      "then the card's head says it takes several.", (tester) async {
    await showChatOn(
      tester,
      DecisionsPage.backend(
        threads: {DecisionsPage.brief.id: DecisionsPage.briefThread},
      ),
      DecisionsPage.brief.id,
    );

    expect(cardWords(tester).take(3), [
      'DECISION',
      'topic: Prototypes · P3 · several',
      '10:24',
    ]);
  });

  group("Given Observações's thread with its list's check card,", () {
    late FakeBackend backend;

    setUp(
      () => backend = DecisionsPage.backend(
        threads: {
          ChatState.observacoes.id: [DecisionsPage.listCheckCard],
        },
      ),
    );

    testWidgets(
      'when the chat shows, '
      'then the card reads Check, its topic and time, its question and its context, over Done and Note.',
      (tester) async {
        await showChatOn(tester, backend, ChatState.observacoes.id);

        expect(cardWords(tester), [
          'CHECK',
          'topic: Observacoes · C1',
          '14:06',
          'Observações list',
          'The list is ready to check in the live app.',
          'Done',
          'Note',
        ]);
      },
    );

    testWidgets('when Done is clicked, '
        'then your answer goes at once, with no note.', (tester) async {
      await showChatOn(tester, backend, ChatState.observacoes.id);

      await tester.tap(
        find.descendant(of: decisionCard, matching: find.text('Done')),
      );
      await deliver(tester);

      expect(
        [
          for (final (decision, entry) in backend.decided)
            [decision, entry.kind, entry.options, entry.version, entry.text],
        ],
        [
          [
            DecisionsPage.listCheck.id,
            DecisionEntryKind.answer,
            <String>[],
            1,
            null,
          ],
        ],
      );
    });

    testWidgets('when Note is clicked, '
        'then the check opens in the side panel, its field taking your keys.', (
      tester,
    ) async {
      await showChatOn(tester, backend, ChatState.observacoes.id);

      await tester.tap(
        find.descendant(of: decisionCard, matching: find.text('Note')),
      );
      await settle(tester);

      expect(
        tester.widget<EditableText>(decisionWords).focusNode.hasFocus,
        isTrue,
      );
    });
  });

  testWidgets(
    "Given Observações's thread with its list's check card and your Done on it at 14:10, "
    'when the chat shows, '
    'then its line reads You answered C1, Done.',
    (tester) async {
      final done = DecisionEntry(
        id: 'n1',
        kind: DecisionEntryKind.answer,
        at: DateTime(2026, 11, 6, 14, 10),
        version: 1,
      );
      await showChatOn(
        tester,
        DecisionsPage.backend(
          threads: {
            ChatState.observacoes.id: [
              DecisionsPage.listCheckCard,
              DecisionLine(
                id: 'decision:31:n1',
                at: done.at,
                decision: DecisionsPage.listCheck.id,
                entry: done,
              ),
            ],
          },
        ),
        ChatState.observacoes.id,
      );

      expect(lineWords(tester), ['You answered C1', 'Done']);
    },
  );

  testWidgets("Given the phone, Design pages' thread with P8's card, "
      'when the chat shows, '
      'then the card ends in Open decision, as on the desktop.', (
    tester,
  ) async {
    await showPhoneChatOn(
      tester,
      DecisionsPage.backend(
        views: {DecisionsPage.p8.id: DecisionsPage.p8Thread},
        threads: {
          DecisionsPage.designPages.id: DecisionsPage.designPagesThread,
        },
      ),
      DecisionsPage.designPages.id,
    );

    expect(cardWords(tester), [
      'DECISION',
      'topic: Shell · P8',
      '14:31',
      "Where does the live app's window go?",
      'A',
      'Docked, with Expand',
      '8 captures',
      'B',
      'Always its own window',
      '8 captures',
      'Open decision',
    ]);
  });

  testWidgets(
    "Given the phone, Observações's thread with its list's check card, "
    'when the chat shows, '
    'then the card offers Done and Note, as on the desktop.',
    (tester) async {
      await showPhoneChatOn(
        tester,
        DecisionsPage.backend(
          threads: {
            ChatState.observacoes.id: [DecisionsPage.listCheckCard],
          },
        ),
        ChatState.observacoes.id,
      );

      expect(cardWords(tester), [
        'CHECK',
        'topic: Observacoes · C1',
        '14:06',
        'Observações list',
        'The list is ready to check in the live app.',
        'Done',
        'Note',
      ]);
    },
  );
}
