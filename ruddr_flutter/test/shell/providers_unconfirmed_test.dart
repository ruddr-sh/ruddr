import 'dart:async';

import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/widgets.dart' show RichText;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart' show AgentKind;
import 'package:ruddr_flutter/src/model/machine.dart';

import '../support/app.dart' show deliver;
import '../support/ask_once.dart';
import '../support/machine.dart';
import '../support/machine_fixtures.dart';
import '../support/motion.dart' show motionLimit;
import '../support/templates.dart' show buttonSaying, iconButtonSaying;
import '../support/threads.dart' show restOn;

// A Claude subscription added while Claude is slow to answer (S779;
// subscriptions.md, *Add a subscription*): Add says it asks Claude, then
// what became of it, "Added" included while Claude hasn't confirmed its
// token; Providers says so on its row until Claude has, and in its place
// that Claude refused it, with Add again and Remove.

/// Opens Add a subscription in [tester]'s Providers, open already, and
/// fills it in with Second, its token and Max.
Future<void> fillInSecond(WidgetTester tester) async {
  await tapInProviders(tester, addOn(tester, 'Claude'));
  await typeSubscription(tester, name: 'Second', token: 'sk-ant-oat01-probe');
  await tapInProviders(tester, inAdding(find.text('Max')));
}

/// What Add a subscription says under its token in [tester], and its
/// buttons: what stands between the token and what Ruddr does with it, then
/// its last words, from the end of why the plan is asked.
({List<String> says, List<String> buttons}) addingSays(WidgetTester tester) {
  final words = providersWords(tester);
  return (
    says: words.sublist(
      words.indexOf('sk-ant-oat01-…') + 1,
      words.indexWhere((each) => each.startsWith('Ruddr keeps it in its')),
    ),
    buttons: words.sublist(
      words.indexWhere((each) => each.startsWith('The plan information')) + 1,
    ),
  );
}

/// Claude with Main alone, and Second, on Max, which it refused the token
/// of after it was added.
Machine secondRefused() => ProvidersDrawn.machine.copyWith(
  providers: [
    for (final reading in ProvidersDrawn.machine.providers)
      if (reading.vendor == AgentKind.claude)
        reading.withRefused([
          (id: 2, name: 'Second', plan: SubscriptionPlan.max, status: 401),
        ])
      else
        reading,
  ],
);

void main() {
  testWidgets('Given a server whose Claude is still to answer of a token, '
      'when you add Second, '
      'then Add reads Asking Claude…, with nothing said of it yet.', (
    tester,
  ) async {
    final answered = Completer<void>();
    await showDesktop(
      tester,
      FakeBackend(machine: ProvidersDrawn.machine)
        ..subscriptionHeld = answered.future,
    );
    await openProvidersPanel(tester, claudeMark);
    await fillInSecond(tester);

    await tapInProviders(tester, inAdding(buttonSaying('Add')));

    final (:says, :buttons) = addingSays(tester);
    expect(
      [says, buttons],
      [
        isEmpty,
        ['Cancel', 'Asking Claude…'],
      ],
    );
  });

  testWidgets('Given a server whose Claude is still to answer of a token, '
      'when you add Second, press Add again, and Claude then takes the token, '
      'then the server was asked to add Second once.', (tester) async {
    final answered = Completer<void>();
    final backend = FakeBackend(machine: ProvidersDrawn.machine)
      ..subscriptionHeld = answered.future;
    await showDesktop(tester, backend);
    await openProvidersPanel(tester, claudeMark);
    await fillInSecond(tester);

    await tapInProviders(tester, inAdding(buttonSaying('Add')));
    await tapInProviders(tester, inAdding(buttonSaying('Asking Claude…')));
    answered.complete();
    await deliver(tester);

    expect(
      [for (final each in backend.addedSubscriptions) each.name],
      ['Second'],
    );
  });

  group("Given a server whose Claude doesn't answer in time of a token,", () {
    late FakeBackend backend;

    setUp(() {
      backend = FakeBackend(machine: ProvidersDrawn.machine)
        ..subscriptionUnconfirmed = true;
    });

    /// Adds Second in [tester]'s Providers, kept unconfirmed.
    Future<void> addSecond(WidgetTester tester) async {
      await showDesktop(tester, backend);
      await openProvidersPanel(tester, claudeMark);
      await fillInSecond(tester);
      await tapInProviders(tester, inAdding(buttonSaying('Add')));
      await deliver(tester);
    }

    testWidgets(
      'when you add Second, '
      "then Add says it's added and that Claude hasn't confirmed its token yet, with Done alone.",
      (tester) async {
        await addSecond(tester);

        final (:says, :buttons) = addingSays(tester);
        expect(
          [says, buttons],
          [
            ["Added. Claude hasn't confirmed its token yet."],
            ['Done'],
          ],
        );
      },
    );

    testWidgets(
      'when you add Second and press Done, '
      'then Providers names Second under the combined bars, its token not confirmed yet.',
      (tester) async {
        await addSecond(tester);

        await tapInProviders(tester, inAdding(buttonSaying('Done')));
        await tester.pump(motionLimit);
        await tester.pump();

        expect(
          providersWords(tester),
          containsAllInOrder([
            'Providers',
            'Second · no chats · token not confirmed yet',
          ]),
        );
      },
    );

    /// Claude's figures on [tester]'s status bar: what comes before Codex's
    /// 68%.
    List<String> claudeOnBar(WidgetTester tester) => [
      ...barWords(tester).takeWhile((words) => words != '68%'),
    ];

    /// What Providers says is left in [tester], window by window, and
    /// Claude's figures on the status bar.
    List<Object> figuresIn(WidgetTester tester) => [
      [
        for (final words in providersWords(tester))
          if (words.endsWith('% left')) words,
      ],
      claudeOnBar(tester),
    ];

    testWidgets(
      'when you add Second, '
      "then the status bar reads Main's figures as before, its five hours among them.",
      (tester) async {
        await showDesktop(tester, backend);
        final before = claudeOnBar(tester);

        await openProvidersPanel(tester, claudeMark);
        await fillInSecond(tester);
        await tapInProviders(tester, inAdding(buttonSaying('Add')));
        await deliver(tester);

        expect([before.contains('82%'), claudeOnBar(tester)], [true, before]);
      },
    );

    testWidgets(
      'when you add Second and press Done, '
      "then Providers and the status bar read Main's figures as before, its five hours among them.",
      (tester) async {
        await showDesktop(tester, backend);
        await openProvidersPanel(tester, claudeMark);
        final before = figuresIn(tester);

        await fillInSecond(tester);
        await tapInProviders(tester, inAdding(buttonSaying('Add')));
        await deliver(tester);
        await tapInProviders(tester, inAdding(buttonSaying('Done')));
        await tester.pump(motionLimit);
        await tester.pump();

        expect(
          [before.first, figuresIn(tester)],
          [
            ['82% left', '53% left', '100% left'],
            before,
          ],
        );
      },
    );

    testWidgets(
      'when you add Second, press Done, and Claude then refuses its token with 401, '
      "then Providers and the status bar read Main's figures as before, its five hours among them.",
      (tester) async {
        await showDesktop(tester, backend);
        await openProvidersPanel(tester, claudeMark);
        final before = figuresIn(tester);

        await fillInSecond(tester);
        await tapInProviders(tester, inAdding(buttonSaying('Add')));
        await deliver(tester);
        await tapInProviders(tester, inAdding(buttonSaying('Done')));
        backend.answersSubscription(1, refused: 401);
        await deliver(tester);
        await tester.pump(motionLimit);
        await tester.pump();

        expect(
          [before.first, figuresIn(tester)],
          [
            ['82% left', '53% left', '100% left'],
            before,
          ],
        );
      },
    );

    testWidgets("when you add Second, press Done and open Claude's row, "
        "then Second's head says its token isn't confirmed yet.", (
      tester,
    ) async {
      await addSecond(tester);
      await tapInProviders(tester, inAdding(buttonSaying('Done')));
      await tester.pump(motionLimit);
      await tester.pump();

      await tapInProviders(tester, inProvidersPanel(find.text('Claude')));

      final words = providersWords(tester);
      expect(words.sublist(words.indexOf('Second')).take(4), [
        'Second',
        'Max',
        'token not confirmed yet',
        'no chats',
      ]);
    });

    testWidgets('when you add Second, and Claude then takes its token, '
        'then Providers comes back with Second, no longer unconfirmed.', (
      tester,
    ) async {
      await addSecond(tester);

      backend.answersSubscription(1);
      await deliver(tester);
      await tester.pump(motionLimit);
      await tester.pump();

      expect(
        providersWords(tester),
        containsAllInOrder(['Providers', 'Second · no chats']),
      );
    });

    testWidgets(
      'when you add Second, and Claude then refuses its token with 401, '
      "then Add says Claude didn't accept the token, with Add again.",
      (tester) async {
        await addSecond(tester);

        backend.answersSubscription(1, refused: 401);
        await deliver(tester);

        final (:says, :buttons) = addingSays(tester);
        expect(
          [says, buttons],
          [
            ["Claude didn't accept the token (401)"],
            ['Cancel', 'Add again'],
          ],
        );
      },
    );
  });

  testWidgets(
    'Given the phone, and a server whose Claude is still to answer of a token, '
    'when you add Second, '
    'then Add reads Asking Claude…, with nothing said of it yet.',
    (tester) async {
      final answered = Completer<void>();
      await showPhone(
        tester,
        FakeBackend(machine: ProvidersDrawn.machine)
          ..subscriptionHeld = answered.future,
      );
      await openProvidersSheet(tester);
      await fillInSecond(tester);

      await tapInProviders(tester, inAdding(buttonSaying('Add')));

      final (:says, :buttons) = addingSays(tester);
      expect(
        [says, buttons],
        [
          isEmpty,
          ['Cancel', 'Asking Claude…'],
        ],
      );
    },
  );

  group(
    "Given the phone, and a server whose Claude doesn't answer in time of a token,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = FakeBackend(machine: ProvidersDrawn.machine)
          ..subscriptionUnconfirmed = true;
      });

      /// Adds Second in the sheet of [tester]'s Providers, kept unconfirmed.
      Future<void> addSecond(WidgetTester tester) async {
        await showPhone(tester, backend);
        await openProvidersSheet(tester);
        await fillInSecond(tester);
        await tapInProviders(tester, inAdding(buttonSaying('Add')));
        await deliver(tester);
      }

      testWidgets(
        'when you add Second, '
        "then Add says it's added and that Claude hasn't confirmed its token yet, with Done alone.",
        (tester) async {
          await addSecond(tester);

          final (:says, :buttons) = addingSays(tester);
          expect(
            [says, buttons],
            [
              ["Added. Claude hasn't confirmed its token yet."],
              ['Done'],
            ],
          );
        },
      );

      testWidgets('when you add Second, and Claude then takes its token, '
          'then Providers comes back with Second, no longer unconfirmed.', (
        tester,
      ) async {
        await addSecond(tester);

        backend.answersSubscription(1);
        await deliver(tester);
        await tester.pump(motionLimit);
        await tester.pump();

        expect(
          providersWords(tester),
          containsAllInOrder(['Providers', 'Second · no chats']),
        );
      });

      testWidgets(
        'when you add Second, and Claude then refuses its token with 401, '
        "then Add says Claude didn't accept the token, with Add again.",
        (tester) async {
          await addSecond(tester);

          backend.answersSubscription(1, refused: 401);
          await deliver(tester);

          final (:says, :buttons) = addingSays(tester);
          expect(
            [says, buttons],
            [
              ["Claude didn't accept the token (401)"],
              ['Cancel', 'Add again'],
            ],
          );
        },
      );
    },
  );

  group(
    'Given Main alone, and Second, on Max, which Claude refused the token of after you added it,',
    () {
      late FakeBackend backend;

      setUp(() {
        backend = FakeBackend(machine: secondRefused());
      });

      testWidgets(
        'when you open Providers, '
        "then Second stands under Claude's windows, saying Claude didn't accept this token alone.",
        (tester) async {
          await showDesktop(tester, backend);

          await openProvidersPanel(tester, claudeMark);

          final words = wordsOfVendor(tester, 'Claude');
          expect(words.sublist(words.indexOf('Second')), [
            'Second',
            "Claude didn't accept this token",
          ]);
        },
      );

      testWidgets(
        'when you open Providers, rest on Second and click Add Second again, '
        'then Add stands with its name and its plan in, its token to paste.',
        (tester) async {
          await showDesktop(tester, backend);
          await openProvidersPanel(tester, claudeMark);
          await restOn(tester, inProvidersPanel(find.text('Second')));

          await tapInProviders(tester, iconButtonSaying('Add Second again'));
          await tester.enterText(
            subscriptionField('Its token'),
            'sk-ant-oat01-new',
          );
          await tester.pump();
          await tapInProviders(tester, inAdding(buttonSaying('Add')));
          await deliver(tester);

          expect(
            [
              backend.addedSubscriptions,
              backend.machine.providers.any(
                (reading) => reading.refused.isNotEmpty,
              ),
            ],
            [
              [
                (
                  name: 'Second',
                  token: 'sk-ant-oat01-new',
                  plan: SubscriptionPlan.max,
                ),
              ],
              false,
            ],
          );
        },
      );

      testWidgets(
        'when you open Providers, rest on Second and click its Remove, '
        'then it asks once, saying its token is forgotten already.',
        (tester) async {
          await showDesktop(tester, backend);
          await openProvidersPanel(tester, claudeMark);
          await restOn(tester, inProvidersPanel(find.text('Second')));

          await tapInProviders(tester, iconButtonSaying('Remove Second'));

          expect(questionWords(tester), [
            'Remove Second?',
            'Ruddr removed this token, as Claude refused it.',
            'Cancel',
            'Remove',
          ]);
        },
      );

      testWidgets('when you remove Second in Providers, '
          'then the server is told, and its row goes.', (tester) async {
        await showDesktop(tester, backend);
        await openProvidersPanel(tester, claudeMark);
        await restOn(tester, inProvidersPanel(find.text('Second')));
        await tapInProviders(tester, iconButtonSaying('Remove Second'));

        await tapInProviders(tester, inQuestion(find.text('Remove')));
        await deliver(tester);
        await tester.pump(motionLimit);
        await tester.pump();

        expect(
          [
            backend.removedSubscriptions,
            inProvidersPanel(find.text('Second')).evaluate().length,
          ],
          [
            [2],
            0,
          ],
        );
      });

      testWidgets(
        "when you open Providers' sheet on the phone, "
        'then Add Second again and Remove Second stand in reach, with no pointer to rest, and why Claude refused it reads whole.',
        (tester) async {
          await showPhone(tester, backend);

          await openProvidersSheet(tester);

          final why = tester.renderObject<RenderParagraph>(
            find.descendant(
              of: inProvidersPanel(
                find.text("Claude didn't accept this token"),
              ),
              matching: find.byType(RichText),
            ),
          );
          expect(
            (
              iconButtonSaying(
                'Add Second again',
              ).hitTestable().evaluate().length,
              iconButtonSaying('Remove Second').hitTestable().evaluate().length,
              why.didExceedMaxLines,
            ),
            (1, 1, false),
          );
        },
      );
    },
  );
}
