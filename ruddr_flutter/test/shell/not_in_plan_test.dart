import 'package:flutter/gestures.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show ProviderScope;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/thread_state.dart' show threadProvider;
import 'package:ruddr_flutter/src/shell/thread_view.dart' show ThreadView;

import '../support/agents.dart' show grok;
import '../support/app.dart';
import '../support/captures.dart' show setDesktopDrawingSize;
import '../support/focus.dart';
import '../support/pause_all.dart';
import '../support/picker_fixtures.dart';
import 'agent_card_models_test.dart' show backendOn, grokBeyondItsTabs;
import 'agent_card_test.dart' show pick, rowsOf;
import 'attention_test.dart' show inThread, threadButton;
import 'decisions_rail_test.dart' show rowsUnder;
import 'interrupted_test.dart' show panelButton, rowLine;
import 'pause_held_test.dart' show heldLineSaying;

// A model its plan leaves out, in the window (S506, A348): a Grok chat
// whose turn stopped on a model Grok's plan doesn't include says so, by
// the model's name as Grok names it, on its row, in Needs you and in
// Interrupted, "GPT-6 Luna isn't in Grok's plan · pick another model". Its
// stop's card offers Pick another model in Resume's place, which opens its
// agent's card as /model does, and Ruddr resumes it on the model you pick.

/// When Design pages' turn stopped on GPT-6 Luna: three minutes before the
/// picker page's 16:13.
final stoppedAt = DateTime(2026, 11, 12, 16, 10);

/// Design pages on Grok running [model] · high, its server listing Grok's
/// models beyond its tabs, its turn stopped at [stoppedAt] as [model] isn't
/// in Grok's plan, its agent at rest and waiting for you since.
FakeBackend stoppedOn(String model) =>
    backendOn(
      PickerPage.on(
        grok.kind,
        RunsOn(model, 'high'),
      ).copyWith(since: stoppedAt),
      const [grokBeyondItsTabs],
    )..endsShort(
      PickerPage.designPages.id,
      Interruption(
        cause: InterruptionCause.notInPlan,
        model: model,
        since: stoppedAt,
        waitsForYouSince: stoppedAt,
      ),
    );

/// Starts the app in a desktop window at the picker page's time on
/// [backend], and lets what the server told come in.
Future<void> showWindow(WidgetTester tester, FakeBackend backend) async {
  setDesktopDrawingSize(tester);
  await pumpApp(tester, backend: backend, clock: drawingClock(PickerPage.now));
  await deliver(tester);
}

/// Clicks the open chat's stop's Pick another model, and waits for the
/// agent's card it asks for to have grown.
Future<void> pickAnotherModel(WidgetTester tester) async {
  await tester.tap(threadButton('Pick another model'));
  await opens(tester);
}

/// The open thread's last [count] lines of Ruddr's notices and of yours,
/// in its order, each by its words, one of yours that waits to go in
/// marked so.
List<String> lastLinesOf(WidgetTester tester, ChatId chat, int count) {
  final lines = [
    for (final item in ProviderScope.containerOf(
      tester.element(find.byType(ThreadView)),
    ).read(threadProvider(chat)).items)
      switch (item) {
        Notice(:final text) => text,
        YourMessage(:final text, held: true) => '$text (waits to go in)',
        YourMessage(:final text) => text,
        _ => null,
      },
  ].nonNulls.toList();
  return lines.sublist(lines.length - count);
}

/// Grok's lists, as [grokBeyondItsTabs], its own GPT-6 Luna · high, what a
/// chat launched on its own runs on.
final grokOwnOnLuna = AgentModels(
  agent: grokBeyondItsTabs.agent,
  models: grokBeyondItsTabs.models,
  efforts: grokBeyondItsTabs.efforts,
  listed: grokBeyondItsTabs.listed,
  own: const RunsOn('GPT-6 Luna', 'high'),
);

void main() {
  group(
    "Given Design pages on Grok running GPT-6 Luna · high, stopped at 16:10 as GPT-6 Luna isn't in Grok's plan, on the desktop,",
    () {
      late FakeBackend backend;

      setUp(() => backend = stoppedOn('GPT-6 Luna'));

      testWidgets(
        'when the window shows, '
        "then its row reads that it stopped, GPT-6 Luna isn't in Grok's plan, pick another model.",
        (tester) async {
          await showWindow(tester, backend);

          expect(
            rowLine(
              "Stopped · GPT-6 Luna isn't in Grok's plan · pick another model",
            ),
            findsOneWidget,
          );
        },
      );

      testWidgets(
        'when Focus lists Needs you, '
        "then Design pages stands under it, its line saying it stopped, GPT-6 Luna isn't in Grok's plan, pick another model.",
        (tester) async {
          await showWindow(tester, backend);

          await lookThrough(tester, 'Focus');

          expect(rowsUnder(tester, 'NEEDS YOU'), [
            "Design pages | 3 min | Stopped · GPT-6 Luna isn't in Grok's plan · pick another model | gold 1",
          ]);
        },
      );

      testWidgets(
        "when the bar's count is clicked, "
        "then Pause all's Interrupted heads its row GPT-6 Luna isn't in Grok's plan.",
        (tester) async {
          await showWindow(tester, backend);

          await tester.tap(
            barSays('1 interrupted'),
            kind: PointerDeviceKind.mouse,
          );
          await opens(tester);

          expect(
            find.descendant(
              of: pausingSheet,
              matching: find.text("GPT-6 Luna isn't in Grok's plan"),
            ),
            findsOneWidget,
          );
        },
      );

      testWidgets(
        "when the bar's count is clicked, "
        "then Interrupted's row says pick another model where a next try goes.",
        (tester) async {
          await showWindow(tester, backend);

          await tester.tap(
            barSays('1 interrupted'),
            kind: PointerDeviceKind.mouse,
          );
          await opens(tester);

          expect(sheetRows(tester), [
            'Design pages · kestrel | pick another model',
          ]);
        },
      );

      testWidgets(
        "when the bar's count is clicked, "
        "then Interrupted offers no Resume all now, which would only meet Grok's plan again.",
        (tester) async {
          await showWindow(tester, backend);

          await tester.tap(
            barSays('1 interrupted'),
            kind: PointerDeviceKind.mouse,
          );
          await opens(tester);

          expect(
            (
              interrupted: find
                  .descendant(
                    of: pausingSheet,
                    matching: find.text('Interrupted'),
                  )
                  .evaluate()
                  .length,
              resumeAll: panelButton('Resume all now').evaluate().length,
            ),
            (interrupted: 1, resumeAll: 0),
          );
        },
      );

      testWidgets(
        'when its chat opens, '
        "then its stop's card reads GPT-6 Luna isn't in Grok's plan, pick another model.",
        (tester) async {
          await showWindow(tester, backend);

          await showChat(tester, PickerPage.designPages.id);

          expect(
            inThread("GPT-6 Luna isn't in Grok's plan · pick another model"),
            findsOneWidget,
          );
        },
      );

      testWidgets('when its chat opens, '
          "then its stop's card offers Pick another model in Resume's place.", (
        tester,
      ) async {
        await showWindow(tester, backend);

        await showChat(tester, PickerPage.designPages.id);

        expect(
          (
            pick: threadButton('Pick another model').evaluate().length,
            resume: threadButton('Resume').evaluate().length,
          ),
          (pick: 1, resume: 0),
        );
      });

      testWidgets(
        'when its chat opens, '
        "and its stop's Pick another model is clicked, "
        "then its agent's card opens, its Model row marking GPT-6 Luna after Grok's tabs.",
        (tester) async {
          await showWindow(tester, backend);
          await showChat(tester, PickerPage.designPages.id);

          await pickAnotherModel(tester);

          final models = rowsOf(tester).first;
          expect(
            [models.values, models.chosen],
            [
              ['Composer', 'Grok 4.6', 'Grok 4.7', 'GPT-6 Luna'],
              'GPT-6 Luna',
            ],
          );
        },
      );

      testWidgets('when its chat opens, '
          "and its stop's Pick another model is clicked, "
          'and Grok 4.7 is picked in its card, '
          'then Ruddr is asked to run it on Grok 4.7 at high.', (tester) async {
        await showWindow(tester, backend);
        await showChat(tester, PickerPage.designPages.id);
        await pickAnotherModel(tester);

        await pick(tester, 'Grok 4.7');

        expect(backend.picks, [
          (PickerPage.designPages.id, const RunsOn('Grok 4.7', 'high')),
        ]);
      });

      testWidgets('when its chat opens, '
          "and its stop's Pick another model is clicked, "
          'and Grok 4.7 is picked in its card, '
          'then its row reads as the resumed chat, its latest message.', (
        tester,
      ) async {
        await showWindow(tester, backend);
        await showChat(tester, PickerPage.designPages.id);
        await pickAnotherModel(tester);

        await pick(tester, 'Grok 4.7');

        expect(rowLine('On it: round 2 of the picker.'), findsOneWidget);
      });

      testWidgets(
        'when its chat opens, '
        "and its stop's Pick another model is clicked, "
        'and medium alone is picked on its Effort row, '
        "then its row still reads that it stopped, GPT-6 Luna isn't in Grok's plan, pick another model.",
        (tester) async {
          await showWindow(tester, backend);
          await showChat(tester, PickerPage.designPages.id);
          await pickAnotherModel(tester);

          await pick(tester, 'medium');

          expect(
            rowLine(
              "Stopped · GPT-6 Luna isn't in Grok's plan · pick another model",
            ),
            findsOneWidget,
          );
        },
      );

      testWidgets('when its chat opens, '
          'and a message is sent from its composer, '
          'then the message waits to go in, as nothing tries Grok again.', (
        tester,
      ) async {
        await showWindow(tester, backend);
        await showChat(tester, PickerPage.designPages.id);

        await sendFromComposer(tester, 'Keep checking the picker.');
        await opens(tester);

        expect(heldLineSaying('Waiting to be sent · '), findsOneWidget);
      });

      testWidgets(
        'when its chat opens, '
        'and a message is sent from its composer, '
        "and its stop's Pick another model is clicked and Grok 4.7 picked in its card, "
        'then the message goes in after Continue where you stopped.',
        (tester) async {
          await showWindow(tester, backend);
          await showChat(tester, PickerPage.designPages.id);
          await sendFromComposer(tester, 'Keep checking the picker.');
          await opens(tester);

          await pickAnotherModel(tester);
          await pick(tester, 'Grok 4.7');

          expect(lastLinesOf(tester, PickerPage.designPages.id, 2), [
            'Continue where you stopped.',
            'Keep checking the picker.',
          ]);
        },
      );
    },
  );

  group(
    "Given Design pages stopped at 16:10 as GPT-6 Luna isn't in Grok's plan, "
    'and Sync v2 that lost its connection at 16:13, its next try at 16:14, on the desktop,',
    () {
      late FakeBackend backend;

      setUp(() {
        backend = stoppedOn('GPT-6 Luna')
          ..endsShort(
            const ChatId(13),
            Interruption(
              cause: InterruptionCause.connection,
              since: PickerPage.now,
              nextTryAt: PickerPage.now.add(const Duration(minutes: 1)),
            ),
          );
      });

      testWidgets(
        "when the bar's count is clicked and Resume all now in Interrupted, "
        'then Ruddr tries Sync v2 alone, Design pages waiting on for another model.',
        (tester) async {
          await showWindow(tester, backend);
          await tester.tap(
            barSays('2 interrupted · next try 16:14'),
            kind: PointerDeviceKind.mouse,
          );
          await opens(tester);

          await tester.tap(panelButton('Resume all now'));
          await opens(tester);

          expect(backend.triedByResumeAll, [const ChatId(13)]);
        },
      );
    },
  );

  group(
    "Given Design pages on Grok, Grok 4.7 picked after GPT-6 Luna wasn't in Grok's plan, its try on Grok 4.7 at 16:14, on the desktop,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend =
            backendOn(
              PickerPage.on(
                grok.kind,
                const RunsOn('GPT-6 Luna', 'high'),
              ).copyWith(
                since: stoppedAt,
                pick: const RunsOn('Grok 4.7', 'high'),
              ),
              const [grokBeyondItsTabs],
            )..endsShort(
              PickerPage.designPages.id,
              Interruption(
                cause: InterruptionCause.notInPlan,
                model: 'GPT-6 Luna',
                since: PickerPage.now,
                nextTryAt: PickerPage.now.add(const Duration(minutes: 1)),
              ),
            );
      });

      testWidgets(
        'when the window shows, '
        "then its row reads GPT-6 Luna isn't in Grok's plan, trying again at 16:14.",
        (tester) async {
          await showWindow(tester, backend);

          expect(
            rowLine("GPT-6 Luna isn't in Grok's plan · trying again at 16:14"),
            findsOneWidget,
          );
        },
      );

      testWidgets("when the bar's count is clicked, "
          "then Interrupted's row says it tries again at 16:14.", (
        tester,
      ) async {
        await showWindow(tester, backend);

        await tester.tap(
          barSays('1 interrupted · next try 16:14'),
          kind: PointerDeviceKind.mouse,
        );
        await opens(tester);

        expect(sheetRows(tester), [
          'Design pages · kestrel | trying again at 16:14',
        ]);
      });
    },
  );

  group(
    "Given Design pages on Grok, launched on Grok's own GPT-6 Luna · high, stopped at 16:10 as GPT-6 Luna isn't in Grok's plan before its session named what it runs on, on the desktop,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend =
            backendOn(
              PickerPage.on(grok.kind, null).copyWith(since: stoppedAt),
              [grokOwnOnLuna],
            )..endsShort(
              PickerPage.designPages.id,
              Interruption(
                cause: InterruptionCause.notInPlan,
                model: 'GPT-6 Luna',
                since: stoppedAt,
                waitsForYouSince: stoppedAt,
              ),
            );
      });

      testWidgets(
        'when its chat opens, '
        "and its stop's Pick another model is clicked, "
        "then its agent's card opens, its Model row marking GPT-6 Luna after Grok's tabs.",
        (tester) async {
          await showWindow(tester, backend);
          await showChat(tester, PickerPage.designPages.id);

          await pickAnotherModel(tester);

          final models = rowsOf(tester).first;
          expect(
            [models.values, models.chosen],
            [
              ['Composer', 'Grok 4.6', 'Grok 4.7', 'GPT-6 Luna'],
              'GPT-6 Luna',
            ],
          );
        },
      );

      testWidgets(
        'when its chat opens, '
        "and its stop's Pick another model is clicked, "
        'and Grok 4.7 is picked in its card, '
        "then Ruddr is asked to run it on Grok 4.7 at high, Grok's own effort.",
        (tester) async {
          await showWindow(tester, backend);
          await showChat(tester, PickerPage.designPages.id);
          await pickAnotherModel(tester);

          await pick(tester, 'Grok 4.7');

          expect(backend.picks, [
            (PickerPage.designPages.id, const RunsOn('Grok 4.7', 'high')),
          ]);
        },
      );

      testWidgets(
        'when its chat opens, '
        "and its stop's Pick another model is clicked, "
        'and medium alone is picked on its Effort row, '
        "then its row still reads that it stopped, GPT-6 Luna isn't in Grok's plan, pick another model.",
        (tester) async {
          await showWindow(tester, backend);
          await showChat(tester, PickerPage.designPages.id);
          await pickAnotherModel(tester);

          await pick(tester, 'medium');

          expect(
            rowLine(
              "Stopped · GPT-6 Luna isn't in Grok's plan · pick another model",
            ),
            findsOneWidget,
          );
        },
      );
    },
  );
}
