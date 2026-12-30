import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/acts.dart' show Acts;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart' show ChatId;
import 'package:ruddr_flutter/src/model/chat_model.dart';
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/shell/decision_card.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart'
    show decisionFieldProvider;
import 'package:ruddr_flutter/src/shell/decision_view.dart';
import 'package:ruddr_flutter/src/widgets/count_pill.dart';

import '../support/app.dart';
import '../support/calls.dart' show containerOf;
import '../support/decision_fixtures.dart';
import '../support/decision_panel.dart';
import '../support/fixtures.dart' show Projects;
import '../support/focus.dart' show chatRowOf;
import '../support/motion.dart';
import '../support/semantics.dart';

// Your answer is an act of yours (A425; motion.md: "Motion never delays an
// action"): from the frame you give it, the decision stands answered, its
// card folded and its counts fallen, and the panel passes on, the server
// held a while; one the server refuses comes back, said where you are
// (A425's answer 1), and one with no answer past its wait says it's on its
// way (A425's answer 2).

/// P8's first option's title.
const p8A = 'Docked, with Pop out';

/// The side panel's decision whose id is [id].
Finder paneOf(DecisionId id) => find.byWidgetPredicate(
  (widget) => widget is DecisionPane && widget.id == id,
);

/// The gold count on the row of the chat named [name]: what waits on you.
int goldOn(WidgetTester tester, String name) => tester
    .widget<CountBadge>(
      find.descendant(
        of: chatRowOf(name),
        matching: find.byWidgetPredicate(
          (widget) => widget is CountBadge && widget.gold,
        ),
      ),
    )
    .count;

/// What the check's card in the chat says at its foot, before its buttons.
Finder onCard(String words) => find.descendant(
  of: find.byType(DecisionCardView),
  matching: find.text(words),
);

/// Picks P8's A in the panel and lets the pick show, then clicks Answer A,
/// and draws the frame after the click.
Future<void> answerP8WithA(WidgetTester tester) async {
  await tester.tap(inPanel(find.text(p8A)));
  await settle(tester);
  await tester.tap(footButton('Answer A'));
  await tester.pump();
}

void main() {
  readsSemantics();

  group(
    'Given P8 and P10 waiting on you in Design pages, and P3 in Brief, P8 in the side panel, the server holding your answers,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = DecisionsPage.backend(
          decisions: [DecisionsPage.p3, DecisionsPage.p8, DecisionsPage.p10],
          clock: Clock.fixed(DateTime(2026, 11, 6, 14, 41)),
        ),
      );

      testWidgets(
        'when you answer A, '
        'then the panel shows P10 under a band saying P8 was answered with A, while the server holds it.',
        (tester) async {
          holdAnswers(backend);
          await showDecision(tester, backend, DecisionsPage.p8.id);

          await answerP8WithA(tester);
          await settle(tester);

          expect(
            (
              p10: paneOf(DecisionsPage.p10.id).evaluate().length,
              band: inPanel(
                find.text(
                  'P8 answered with A, and it waits on Design pages. Next, '
                  'the one left here.',
                ),
              ).evaluate().length,
            ),
            (p10: 1, band: 1),
          );
        },
      );

      testWidgets(
        'when you answer A, '
        "then in the frame you answer it Design pages' row counts 1 on gold, P10 alone.",
        (tester) async {
          holdAnswers(backend);
          await showDecision(tester, backend, DecisionsPage.p8.id);

          await answerP8WithA(tester);

          expect(goldOn(tester, 'Design pages'), 1);
        },
      );

      testWidgets('when you answer A and the server refuses it, '
          "then the band over P10 says P8 wasn't answered, and why.", (
        tester,
      ) async {
        final held = holdAnswers(backend);
        backend.refusals[DecisionsPage.p8.id] = 'settled meanwhile';
        await showDecision(tester, backend, DecisionsPage.p8.id);
        await answerP8WithA(tester);

        held.complete();
        await deliver(tester);
        await settle(tester);

        expect(
          inPanel(find.text("P8 wasn't answered · settled meanwhile")),
          findsOneWidget,
        );
      });

      testWidgets('when you answer A and the server refuses it, '
          "then Design pages' row counts 2 on gold again.", (tester) async {
        final held = holdAnswers(backend);
        backend.refusals[DecisionsPage.p8.id] = 'settled meanwhile';
        await showDecision(tester, backend, DecisionsPage.p8.id);
        await answerP8WithA(tester);

        held.complete();
        await deliver(tester);
        await settle(tester);

        expect(goldOn(tester, 'Design pages'), 2);
      });

      testWidgets(
        'when you answer A, the server refuses it and Open P8 is clicked, '
        "then P8's field says it wasn't sent, and why.",
        (tester) async {
          final held = holdAnswers(backend);
          backend.refusals[DecisionsPage.p8.id] = 'settled meanwhile';
          await showDecision(tester, backend, DecisionsPage.p8.id);
          await answerP8WithA(tester);
          held.complete();
          await deliver(tester);
          await settle(tester);

          await tester.tap(inPanel(find.text('Open P8')));
          await settle(tester);

          expect(
            find.descendant(
              of: paneOf(DecisionsPage.p8.id),
              matching: find.text('Not sent · settled meanwhile'),
            ),
            findsOneWidget,
          );
        },
      );

      testWidgets(
        'when you answer A and the server takes it, '
        'then the panel shows P10 under its band, as it did as you answered.',
        (tester) async {
          final held = holdAnswers(backend);
          await showDecision(tester, backend, DecisionsPage.p8.id);
          await answerP8WithA(tester);

          held.complete();
          await deliver(tester);
          await settle(tester);

          expect(
            (
              p10: paneOf(DecisionsPage.p10.id).evaluate().length,
              band: inPanel(
                find.textContaining('P8 answered with A'),
              ).evaluate().length,
            ),
            (p10: 1, band: 1),
          );
        },
      );
    },
  );

  testWidgets(
    'Given P8 alone waiting on you in Design pages, in the side panel of a desktop window, the server holding your answers, '
    'when you answer A, write "Docked reads best." and press Enter, and the server takes them, '
    'then it takes your answer, and then your note, which the box sent after it (A426).',
    (tester) async {
      final backend = DecisionsPage.backend(
        decisions: [DecisionsPage.p8],
        clock: Clock.fixed(DateTime(2026, 11, 6, 14, 41)),
      );
      final held = holdAnswers(backend);
      await showDecision(
        tester,
        backend,
        DecisionsPage.p8.id,
        frame: FakeFrame(),
      );
      await answerP8WithA(tester);
      await settle(tester);

      await writeInDecision(tester, 'Docked reads best.');
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      held.complete();
      await deliver(tester);
      await settle(tester);

      expect(
        [for (final (_, entry) in backend.decided) entry.kind].join(', '),
        'DecisionEntryKind.answer, DecisionEntryKind.note',
      );
    },
  );

  group(
    "Given Observações's screen check on its card in the chat, the server holding your answers,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = DecisionsPage.backend(
          decisions: [DecisionsPage.screenCheck],
          views: {DecisionsPage.screenCheck.id: DecisionsPage.screenCheckView},
          threads: {
            DecisionsPage.screenCheck.chat: [DecisionsPage.screenCheckCard],
          },
        ),
      );

      /// Opens Observações, its card in its thread.
      Future<void> showTheCard(WidgetTester tester) async {
        await pumpApp(tester, backend: backend);
        await readDecisions(tester);
        await showChat(tester, DecisionsPage.screenCheck.chat);
        await settle(tester);
      }

      testWidgets(
        'when its Done is clicked, '
        'then in the frame you click it the card reads Done · waits on Observações.',
        (tester) async {
          holdAnswers(backend);
          await showTheCard(tester);

          await tester.tap(onCard('Done'));
          await tester.pump();

          expect(onCard('Done · waits on Observações'), findsOneWidget);
        },
      );

      testWidgets(
        'when its Done is clicked and the server answers nothing in 10 s, '
        'then the card reads Done · on its way.',
        (tester) async {
          holdAnswers(backend);
          await showTheCard(tester);

          await tester.tap(onCard('Done'));
          await tester.pump();
          await tester.pump(Acts.wait);
          await tester.pump();

          expect(onCard('Done · on its way'), findsOneWidget);
        },
      );
    },
  );

  testWidgets(
    "Given Observações's screen check on its card in the chat, its chat's model trailing the decisions' list, "
    'when its Done is clicked, and the server takes it and its list tells it, '
    'then the card still reads Done · waits on Observações while the model hasn\'t told it (A425).',
    (tester) async {
      final backend = _ModelTrails(
        decisions: [DecisionsPage.screenCheck],
        views: {DecisionsPage.screenCheck.id: DecisionsPage.screenCheckView},
        threads: {
          DecisionsPage.screenCheck.chat: [DecisionsPage.screenCheckCard],
        },
      );
      await pumpApp(tester, backend: backend);
      await readDecisions(tester);
      await showChat(tester, DecisionsPage.screenCheck.chat);
      await settle(tester);
      backend.trails = true;

      await tester.tap(onCard('Done'));
      await deliver(tester);
      await settle(tester);

      expect(onCard('Done · waits on Observações'), findsOneWidget);
    },
  );

  testWidgets(
    "Given Observações's screen check, the server holding your answers, "
    'when its card and its panel both give Done in one frame, '
    'then the server is asked for one answer (A425).',
    (tester) async {
      final backend = DecisionsPage.backend(
        decisions: [DecisionsPage.screenCheck],
        views: {DecisionsPage.screenCheck.id: DecisionsPage.screenCheckView},
      );
      final held = holdAnswers(backend);
      await pumpApp(tester, backend: backend);
      await readDecisions(tester);
      final field = containerOf(
        tester,
      ).read(decisionFieldProvider(DecisionsPage.screenCheck.id).notifier);

      final card = field.done(
        DecisionsPage.screenCheck,
        DecisionsPage.screenCheckView,
      );
      final panel = field.give(
        DecisionsPage.screenCheck,
        DecisionsPage.screenCheckView,
        done: true,
      );
      await tester.pump();
      held.complete();
      await deliver(tester);
      await Future.wait([card, panel]);
      await settle(tester);

      expect(backend.decided.length, 1);
    },
  );
}

/// [DecisionsPage.backend]'s, the chats' models telling no decision's
/// change once [trails], as models that trail the decisions' list do.
class _ModelTrails extends FakeBackend {
  _ModelTrails({
    required super.decisions,
    required Map<DecisionId, DecisionView> views,
    required super.threads,
  }) : super(
         chats: DecisionsPage.chats,
         projects: Projects.all,
         decisionViews: {...DecisionsPage.views, ...views},
       );

  bool trails = false;

  @override
  Stream<ChatModelChange> watchModels({
    LargestChatView? view,
    Map<ChatId, String> Function()? holds,
    ChatId? Function()? opens,
    ValueListenable<bool>? rests,
  }) => super
      .watchModels(view: view, holds: holds, opens: opens, rests: rests)
      .where(
        (change) =>
            !(trails &&
                (change is ChatDecisionChanged || change is ChatDecisionMoved)),
      );
}
