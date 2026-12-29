import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart' show AgentKind;
import 'package:ruddr_flutter/src/model/machine.dart';
import 'package:ruddr_flutter/src/phone/home.dart';
import 'package:ruddr_flutter/src/widgets/buttons.dart';

import 'package:ruddr_flutter/src/theme/motion.dart';

import '../shell/providers_plans_test.dart' show codexAllLeft;
import '../support/app.dart' show deliver, drawingClock, pumpApp;
import '../support/ask_once.dart';
import '../support/keys.dart' show tipSays;
import '../support/machine.dart';
import '../support/machine_fixtures.dart';
import '../support/motion.dart' show motionLimit, uncutOf;
import '../support/phone.dart'
    show narrowPhone, setPhoneDrawingSize, setWindowSize;
import '../support/semantics.dart' show heardOf;
import '../support/system.dart' show setReducedMotion;
import '../support/templates.dart' show buttonSaying;
import 'state_today_test.dart' show pressBack;

// Providers as the phone's sheet (design page 24, `#p-pprov`; machine.md,
// *Two panels*, *Providers*; A125), from the vendors' half of Home's foot;
// each window one line, saying when it resets as "1d 12h", and a tap on its
// row saying what resting on its mark and its words says on the desktop
// (design page 66, `#phone-one` and `#phone-tap`; A238).

/// What Codex's week says at this pace, as resting on its mark says it on
/// the desktop.
const codexPace = 'At this pace it runs out Sun 02:35, 5 days before it resets';

/// How opaque [tip] stands as drawn now, once shown.
double tipOpacity(WidgetTester tester, String tip) => tester
    .widget<FadeTransition>(
      find
          .ancestor(of: find.text(tip), matching: find.byType(FadeTransition))
          .first,
    )
    .opacity
    .value;

/// Whether [text]'s words stand whole inside the room they're laid out in,
/// none of them past its ends.
bool wholeIn(WidgetTester tester, String text) {
  final paragraph = tester.renderObject<RenderParagraph>(
    find.descendant(
      of: inProvidersPanel(find.text(text)),
      matching: find.byType(RichText),
    ),
  );
  final words = paragraph
      .getBoxesForSelection(
        TextSelection(baseOffset: 0, extentOffset: text.length),
      )
      .single;
  return words.left >= 0 && words.right <= paragraph.size.width;
}

/// Whether [text] stands whole on one line in Providers: none of its
/// words cut short, wrapped or past its ends.
bool wholeOnOneLine(WidgetTester tester, String text) {
  final paragraph = tester.renderObject<RenderParagraph>(
    find.descendant(
      of: inProvidersPanel(find.text(text)),
      matching: find.byType(RichText),
    ),
  );
  final boxes = paragraph.getBoxesForSelection(
    TextSelection(baseOffset: 0, extentOffset: text.length),
  );
  return !paragraph.didExceedMaxLines &&
      boxes.every(
        (box) =>
            box.top == boxes.first.top &&
            box.left >= 0 &&
            box.right <= paragraph.size.width,
      );
}

/// Reset now in Providers' Resets row.
final resetNow = inProvidersPanel(
  find.ancestor(of: find.text('Reset now'), matching: find.byType(Button)),
);

/// What stands of Reset now: whether its question shows, whether
/// Providers' sheet does under it, and how many of Codex's resets were used.
({bool asks, bool sheet, int used}) resetNowStands(FakeBackend backend) => (
  asks: question.evaluate().isNotEmpty,
  sheet: providersPanel.evaluate().isNotEmpty,
  used: backend.codexResets,
);

void main() {
  testWidgets(
    "Given Codex's week all left on the phone, as just after a reset, its account holding 2 resets, "
    "when you tap the vendors' half of Home's foot, "
    'then a screen reader hears Reset now, off, with Nothing to reset (A629).',
    (tester) async {
      final semantics = tester.ensureSemantics();
      await showPhone(tester, FakeBackend(machine: codexAllLeft()));

      await openProvidersSheet(tester);

      expect(heardOf(tester, inProvidersPanel(find.text('Reset now'))), (
        name: 'Reset now',
        tip: 'Nothing to reset',
        off: true,
      ));
      semantics.dispose();
    },
  );

  testWidgets(
    "Given Codex with 68% of its week left, and Reset now's question open on the phone, "
    'when a reading shows every Codex window 100% left, '
    "then a screen reader hears the question's Reset now, off, with Nothing to reset (A629).",
    (tester) async {
      final semantics = tester.ensureSemantics();
      final backend = FakeBackend(machine: ProvidersDrawn.machine);
      await showPhone(tester, backend);
      await openProvidersSheet(tester);
      await tapInProviders(tester, resetNow);

      await tellMachine(tester, backend, codexAllLeft());
      // The question, a route of its own, takes the reading a frame later.
      await tester.pump();

      expect(heardOf(tester, inQuestion(find.text('Reset now'))), (
        name: 'Reset now',
        tip: 'Nothing to reset',
        off: true,
      ));
      semantics.dispose();
    },
  );

  group("Given design page 24's providers, Codex's account holding 2 resets,", () {
    late FakeBackend backend;

    setUp(() {
      backend = FakeBackend(machine: ProvidersDrawn.machine);
    });

    testWidgets("when you tap the vendors' half of Home's foot, "
        'then the Providers panel rises as a sheet across the screen.', (
      tester,
    ) async {
      await showPhone(tester, backend);

      await openProvidersSheet(tester);

      final screen = tester.getRect(find.byType(Home));
      final sheet = tester.getRect(providersPanel);
      expect((sheet.left, sheet.right), (screen.left, screen.right));
      // To the screen's foot, as zoomed sizes add up to it (L128).
      expect(sheet.bottom, greaterThanOrEqualTo(screen.bottom - 1e-9));
    });

    testWidgets(
      "when you tap the vendors' half of Home's foot, Add a subscription and then Android's Back, "
      'then the sheet stays, showing Providers again in the place of Add a Claude subscription (A225).',
      (tester) async {
        await showPhone(tester, backend);
        await openProvidersSheet(tester);
        await tapInProviders(tester, addOn(tester, 'Claude'));
        final adding = inProvidersPanel(
          find.text('Add a Claude subscription', findRichText: true),
        ).evaluate().length;

        await pressBack(tester);

        expect(
          (
            adding: adding,
            providers: inProvidersPanel(
              find.text('Providers', findRichText: true),
            ).evaluate().length,
          ),
          (adding: 1, providers: 1),
        );
      },
    );

    testWidgets(
      "when you tap the vendors' half of Home's foot, "
      "then the sheet reads each vendor and its windows, each on one line saying when it resets, then Codex's 2 resets.",
      (tester) async {
        await showPhone(tester, backend);

        await openProvidersSheet(tester);

        expect(providersWords(tester), [
          'Providers',
          'Claude',
          'read 2 min ago',
          '5 h',
          '82% left',
          '3h 12m',
          'Week',
          '53% left',
          '2d 20h',
          'Fable · week',
          '100% left',
          '2d 20h',
          'Codex',
          'read 1 min ago',
          'Week',
          '68% left',
          '6d 7h',
          'Resets',
          '2 available',
          'Reset now',
        ]);
      },
    );

    testWidgets(
      "when you tap the vendors' half of Home's foot, "
      "then Codex's week says when it resets on its bar's line, after what's left.",
      (tester) async {
        await showPhone(tester, backend);

        await openProvidersSheet(tester);

        final bar = tester.getRect(barBeside(tester, '68% left'));
        final left = tester.getRect(inProvidersPanel(find.text('68% left')));
        final reset = tester.getRect(inProvidersPanel(find.text('6d 7h')));
        expect(
          (
            onLine: reset.top < bar.bottom && reset.bottom > bar.top,
            after: reset.left >= left.right,
          ),
          (onLine: true, after: true),
        );
      },
    );

    testWidgets(
      "when you tap the vendors' half of Home's foot, "
      "then Codex's week's pace mark stands at the share of its week still to run, 6d 7h of 7 days.",
      (tester) async {
        await showPhone(tester, backend);

        await openProvidersSheet(tester);

        final bar = tester.getRect(barBeside(tester, '68% left'));
        final mark = tester.getCenter(
          paceMarkOn(tester, barBeside(tester, '68% left')),
        );
        expect(
          mark.dx,
          moreOrLessEquals(bar.left + bar.width * 151 / 168, epsilon: .5),
        );
      },
    );

    testWidgets(
      "when you tap the vendors' half of Home's foot and then Codex's week's row, "
      'then its tip says when it runs out at this pace, as resting on its mark does on the desktop.',
      (tester) async {
        await showPhone(tester, backend);
        await openProvidersSheet(tester);

        await tapInProviders(tester, inProvidersPanel(find.text('68% left')));

        expect(
          tipSays(inProvidersPanel(find.text('68% left')), codexPace),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      "when you tap the vendors' half of Home's foot and then Codex's week's row, "
      "then the row's ground, the raised hover's, shows under it whole, starting before its words (A354).",
      (tester) async {
        await showPhone(tester, backend);
        await openProvidersSheet(tester);

        await tapInProviders(tester, inProvidersPanel(find.text('68% left')));

        final week = windowName('Week', last: true);
        final ground = tester.getRect(groundUnder(tester, week));
        expect(
          (
            whole:
                uncutOf(tester, groundUnder(tester, week)).intersect(ground) ==
                ground,
            before: ground.left < tester.getRect(week).left,
          ),
          (whole: true, before: true),
        );
      },
    );

    testWidgets(
      "when you tap the vendors' half of Home's foot and then Codex's week's row, "
      "then the row's ground shows under it, the raised hover's.",
      (tester) async {
        await showPhone(tester, backend);
        await openProvidersSheet(tester);

        await tapInProviders(tester, inProvidersPanel(find.text('68% left')));

        final figure = tester.getCenter(
          inProvidersPanel(find.text('68% left')),
        );
        expect(
          [for (final ground in raisedGrounds(tester)) ground.contains(figure)],
          [true],
        );
      },
    );

    testWidgets(
      "when you tap the vendors' half of Home's foot, Codex's week's row, and then the sheet's title, "
      "then the tip and the row's ground, shown after the first tap, go with the second.",
      (tester) async {
        await showPhone(tester, backend);
        await openProvidersSheet(tester);

        await tapInProviders(tester, inProvidersPanel(find.text('68% left')));
        final first = (
          tip: tester.any(find.text(codexPace)),
          grounds: raisedGrounds(tester).length,
        );
        await tapInProviders(tester, inProvidersPanel(find.text('Providers')));
        final second = (
          tip: tester.any(find.text(codexPace)),
          grounds: raisedGrounds(tester).length,
        );

        expect(
          (first: first, second: second),
          (first: (tip: true, grounds: 1), second: (tip: false, grounds: 0)),
        );
      },
    );

    testWidgets(
      "when you tap the vendors' half of Home's foot, and Codex's week's row twice, "
      "then the tip and the row's ground, shown after the first tap, go with the second.",
      (tester) async {
        await showPhone(tester, backend);
        await openProvidersSheet(tester);

        await tapInProviders(tester, inProvidersPanel(find.text('68% left')));
        final first = (
          tip: tester.any(find.text(codexPace)),
          grounds: raisedGrounds(tester).length,
        );
        await tapInProviders(tester, inProvidersPanel(find.text('68% left')));
        final second = (
          tip: tester.any(find.text(codexPace)),
          grounds: raisedGrounds(tester).length,
        );

        expect(
          (first: first, second: second),
          (first: (tip: true, grounds: 1), second: (tip: false, grounds: 0)),
        );
      },
    );

    testWidgets(
      "when you tap the vendors' half of Home's foot, then Codex's week's row, and half a change of state passes, "
      'then its tip is partly shown, fading in.',
      (tester) async {
        await showPhone(tester, backend);
        await openProvidersSheet(tester);

        await tester.tap(inProvidersPanel(find.text('68% left')));
        await tester.pump();
        await tester.pump(Motion.full.short ~/ 2);

        expect(
          tipOpacity(tester, codexPace),
          allOf(greaterThan(0), lessThan(1)),
        );
      },
    );

    testWidgets(
      "when you tap the vendors' half of Home's foot and then Reset now, "
      "then it asks Reset Codex's limits? at the screen's centre, over the whole screen dimmed, Providers' sheet under it, with none used yet (L538).",
      (tester) async {
        await showPhone(tester, backend);
        await openProvidersSheet(tester);

        await tapInProviders(tester, resetNow);

        expect(
          {
            'words': questionWords(tester),
            'centred': questionOffCentre(tester).distance < 1,
            'dimmed': screenDimmed(tester),
            'now': resetNowStands(backend),
          },
          {
            'words': [
              "Reset Codex's limits?",
              "This uses one of the 2 resets your account holds. Codex's limits start again from now.",
              'Cancel',
              'Reset now',
            ],
            'centred': true,
            'dimmed': true,
            'now': (asks: true, sheet: true, used: 0),
          },
        );
      },
    );

    testWidgets(
      "when you tap the vendors' half of Home's foot, Reset now, and Reset now in its question, "
      "then the question goes and Codex's resets read 1 available.",
      (tester) async {
        await showPhone(tester, backend);
        await openProvidersSheet(tester);
        await tapInProviders(tester, resetNow);

        await tapInProviders(tester, inQuestion(find.text('Reset now')));

        expect(
          (
            now: resetNowStands(backend),
            count: tester.any(inProvidersPanel(find.text('1 available'))),
          ),
          (now: (asks: false, sheet: true, used: 1), count: true),
        );
      },
    );

    testWidgets(
      "when you tap the vendors' half of Home's foot, Reset now, and Cancel in its question, "
      "then the question goes, Providers' sheet still open, with none used.",
      (tester) async {
        await showPhone(tester, backend);
        await openProvidersSheet(tester);
        await tapInProviders(tester, resetNow);

        await tapInProviders(tester, inQuestion(find.text('Cancel')));

        expect(resetNowStands(backend), (asks: false, sheet: true, used: 0));
      },
    );

    testWidgets(
      "when you tap the vendors' half of Home's foot, Reset now, and then Back, "
      "then the question goes, Providers' sheet still open, with none used.",
      (tester) async {
        await showPhone(tester, backend);
        await openProvidersSheet(tester);
        await tapInProviders(tester, resetNow);

        await pressBack(tester);

        expect(resetNowStands(backend), (asks: false, sheet: true, used: 0));
      },
    );

    testWidgets(
      "when you tap the vendors' half of Home's foot, Reset now, and then the dimmed screen outside the question, "
      "then the question goes, Providers' sheet still open, with none used.",
      (tester) async {
        await showPhone(tester, backend);
        await openProvidersSheet(tester);
        await tapInProviders(tester, resetNow);

        await tester.tapAt(
          tester.getRect(questionBox).topCenter - const Offset(0, 40),
        );
        await tester.pump();
        await tester.pump(motionLimit);
        await tester.pump();

        expect(resetNowStands(backend), (asks: false, sheet: true, used: 0));
      },
    );
  });

  testWidgets(
    "Given design page 24's providers, Codex with 68% of its week left, and Reset now's question open on the phone, "
    'when a reading shows every Codex window 100% left, '
    "then the question's Reset now is off (n6).",
    (tester) async {
      final backend = FakeBackend(machine: ProvidersDrawn.machine);
      await showPhone(tester, backend);
      await openProvidersSheet(tester);
      await tapInProviders(tester, resetNow);

      await tellMachine(tester, backend, codexAllLeft());
      // The question, a route of its own, takes the reading a frame after
      // the row it's asked from.
      await tester.pump();

      expect(
        tester.widget<Button>(inQuestion(buttonSaying('Reset now'))).onPressed,
        isNull,
      );
    },
  );

  testWidgets(
    "Given Claude's windows as design page 24 draws them, and Codex not read yet, "
    "when you tap the vendors' half of Home's foot, "
    "then Codex says it has no reading yet, with no window's row, as the server sent none, and no resets.",
    (tester) async {
      await showPhone(tester, FakeBackend(machine: ProvidersDrawn.codexUnread));

      await openProvidersSheet(tester);

      final words = providersWords(tester);
      expect(words.sublist(words.indexOf('Codex')), [
        'Codex',
        'no reading yet',
      ]);
    },
  );

  group(
    "Given design page 66's both out: Main out of its week until Mon 12:31 with new chats still starting on it, and Second on Max out of its own until Sun 02:31,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = FakeBackend(
          machine: PlansDrawn.machineWith(PlansDrawn.bothOut),
        );
      });

      testWidgets(
        "when you tap the vendors' half of Home's foot, "
        "then Claude's week says on its line it resets in 1d 12h and Fable's too, as Second comes back with its part (A378), with no word of a pace.",
        (tester) async {
          await showPhone(tester, backend);

          await openProvidersSheet(tester);

          expect(wordsOfVendor(tester, 'Claude'), [
            'Claude',
            '2 subscriptions · read 2 min ago',
            'Week',
            '0% left',
            '1d 12h',
            'Fable · week',
            '0% left',
            '1d 12h',
            'Main · none until Mon 12:31',
            'Second · none until Sun 02:31',
          ]);
        },
      );

      testWidgets(
        "when you tap the vendors' half of Home's foot, "
        "then no pace mark stands on Claude's bars, Codex's week keeping its own.",
        (tester) async {
          await showPhone(tester, backend);

          await openProvidersSheet(tester);

          expect(
            (
              all: paceMarksInProviders(tester),
              codex: paceMarkOn(
                tester,
                barBeside(tester, '68% left'),
              ).evaluate().length,
            ),
            (all: 1, codex: 1),
          );
        },
      );

      testWidgets(
        "when you tap the vendors' half of Home's foot, "
        "then the line under Claude's bars stands further from the last bar than the bars stand apart.",
        (tester) async {
          await showPhone(tester, backend);

          await openProvidersSheet(tester);

          final week = tester.getRect(
            barOn(tester, windowName('Week', first: true)),
          );
          final fable = tester.getRect(barBeside(tester, 'Fable · week'));
          final runs = tester.getRect(
            inProvidersPanel(find.textContaining('Main · none until')),
          );
          expect(runs.top - fable.bottom, greaterThan(fable.top - week.bottom));
        },
      );

      testWidgets(
        "when you tap the vendors' half of Home's foot and then Claude's week's row, "
        "then its tip names each one's reset, Second's week Sun 02:31 then Main's Mon 12:31.",
        (tester) async {
          await showPhone(tester, backend);
          await openProvidersSheet(tester);
          final row = textOnRow(
            tester,
            windowName('Week', first: true),
            '1d 12h',
          );

          await tapInProviders(tester, row);

          expect(
            tipSays(row, "Second's week resets Sun 02:31 · Main's Mon 12:31"),
            findsOneWidget,
          );
        },
      );
    },
  );

  testWidgets(
    "Given design page 66's Second out: Main on Ultra with 93% of its week left and new chats on it, and Second on Max out of its week until Sun 02:31, "
    "when you tap the vendors' half of Home's foot and then Claude's week's row, "
    "then its tip says the week's pace, naming no subscription (L385), then each one's reset, on two lines.",
    (tester) async {
      await showPhone(
        tester,
        FakeBackend(machine: PlansDrawn.machineWith(PlansDrawn.secondOutOnly)),
      );
      await openProvidersSheet(tester);
      final row = textOnRow(tester, windowName('Week', first: true), '1d 12h');

      await tapInProviders(tester, row);

      expect(
        tipSays(
          row,
          'At this pace it lasts past its reset, with room for 36× this pace\n'
          "Second's week resets Sun 02:31 · Main's Mon 12:31",
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    "Given Second on Max, Claude still to confirm its token, on a phone 360 wide, "
    "when you open Providers and tap Claude's head, "
    "then Second's name and that its token isn't confirmed yet are both read whole.",
    (tester) async {
      final first = SubscriptionsDrawn.machine.subscriptions.first;
      await showPhone(
        tester,
        FakeBackend(
          machine: ProvidersDrawn.machine.copyWith(
            subscriptions: [
              first,
              Subscription(
                vendor: first.vendor,
                name: 'Second',
                id: 2,
                plan: SubscriptionPlan.max,
                unconfirmedSince: ProvidersDrawn.now,
              ),
            ],
          ),
        ),
      );
      setWindowSize(tester, narrowPhone);
      await tester.pump();

      await openProvidersSheet(tester);
      await tapInProviders(tester, inProvidersPanel(find.text('Claude')));

      bool cut(String words) => tester
          .renderObject<RenderParagraph>(
            inProvidersPanel(find.text(words, findRichText: true)),
          )
          .didExceedMaxLines;
      expect(
        (name: cut('Second'), token: cut('token not confirmed yet')),
        (name: false, token: false),
      );
    },
  );

  group(
    "Given Second read 6 h ago, at 08:31, and Ruddr's look at it under way since 14:30,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = FakeBackend(
          machine: SubscriptionsDrawn.machineWith(
            second: SubscriptionsDrawn.secondWith(
              readAt: SubscriptionsDrawn.now.subtract(const Duration(hours: 6)),
              lookingSince: SubscriptionsDrawn.now.subtract(
                const Duration(minutes: 1),
              ),
            ),
          ),
        );
      });

      testWidgets(
        "when you tap the vendors' half of Home's foot and then Claude's head, "
        'then Second says reading… in place of when it was read, as on the desktop (S663).',
        (tester) async {
          await showPhone(tester, backend);
          await openProvidersSheet(tester);

          await tapInProviders(tester, inProvidersPanel(find.text('Claude')));

          final words = providersWords(tester);
          expect(
            (
              reading: words.contains('reading…'),
              read: words.contains('read 6 h ago'),
            ),
            (reading: true, read: false),
          );
        },
      );
    },
  );

  group(
    "Given Second read 6 h ago, at 08:31, and Ruddr's last look at it, which brought no figures, ended at 14:29,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = FakeBackend(
          machine: SubscriptionsDrawn.machineWith(
            second: SubscriptionsDrawn.secondWith(
              readAt: SubscriptionsDrawn.now.subtract(const Duration(hours: 6)),
              lookedAt: SubscriptionsDrawn.now.subtract(
                const Duration(minutes: 2),
              ),
            ),
          ),
        );
      });

      testWidgets(
        "when you tap the vendors' half of Home's foot, Claude's head and Second's \"read 6 h ago\", "
        'then its tip says Ruddr checked at 14:29 and Claude reported no usage, as on the desktop (S663).',
        (tester) async {
          await showPhone(tester, backend);
          await openProvidersSheet(tester);
          await tapInProviders(tester, inProvidersPanel(find.text('Claude')));
          final read = inProvidersPanel(
            find.text('read 6 h ago', findRichText: true),
          );

          await tapInProviders(tester, read);

          expect(
            tipSays(read, 'Checked at 14:29. Claude reported no usage.'),
            findsOneWidget,
          );
        },
      );
    },
  );

  testWidgets(
    "Given Ruddr's look at Second, which brought the figures it had, ended 30 seconds ago, "
    "when you tap the vendors' half of Home's foot and then Claude's head, "
    'then Second says it was read just now, as on the desktop (L660).',
    (tester) async {
      final ended = SubscriptionsDrawn.now.subtract(
        const Duration(seconds: 30),
      );
      await showPhone(
        tester,
        FakeBackend(
          machine: SubscriptionsDrawn.machineWith(
            second: SubscriptionsDrawn.secondWith(
              readAt: ended,
              broughtAt: ended,
            ),
          ),
        ),
      );
      await openProvidersSheet(tester);

      await tapInProviders(tester, inProvidersPanel(find.text('Claude')));

      expect(providersWords(tester), contains('read just now'));
    },
  );

  testWidgets(
    "Given Second read 2 h ago, and Ruddr's last look at it, which brought no figures, ended 30 seconds ago, "
    "when you tap the vendors' half of Home's foot and then Claude's head, "
    'then Second says both, whole, as on the desktop (L660).',
    (tester) async {
      await showPhone(
        tester,
        FakeBackend(
          machine: SubscriptionsDrawn.machineWith(
            second: SubscriptionsDrawn.secondWith(
              readAt: SubscriptionsDrawn.now.subtract(const Duration(hours: 2)),
              lookedAt: SubscriptionsDrawn.now.subtract(
                const Duration(seconds: 30),
              ),
            ),
          ),
        ),
      );
      await openProvidersSheet(tester);

      await tapInProviders(tester, inProvidersPanel(find.text('Claude')));

      final says = inProvidersPanel(
        find.text('no new figures · read 2 h ago', findRichText: true),
      );
      expect(
        tester.renderObject<RenderParagraph>(says).didExceedMaxLines,
        isFalse,
      );
    },
  );

  testWidgets(
    "Given Second on Max, out until Sun 02:31, and Ruddr's look at it, which brought its figures, ended 30 seconds ago, "
    "when you tap the vendors' half of Home's foot and then Claude's head, "
    'then its name and "read just now" both stand whole (L660).',
    (tester) async {
      final ended = PlansDrawn.now.subtract(const Duration(seconds: 30));
      await showPhone(
        tester,
        FakeBackend(
          machine: ProvidersDrawn.machine.copyWith(
            subscriptions: [
              PlansDrawn.mainWith(weekUsed: 7),
              PlansDrawn.secondOutWith(readAt: ended, broughtAt: ended),
            ],
          ),
        ),
      );
      await openProvidersSheet(tester);

      await tapInProviders(tester, inProvidersPanel(find.text('Claude')));

      bool cut(String words) => tester
          .renderObject<RenderParagraph>(
            inProvidersPanel(find.text(words, findRichText: true)),
          )
          .didExceedMaxLines;
      expect(
        (name: cut('Second'), says: cut('read just now')),
        (name: false, says: false),
      );
    },
  );

  testWidgets(
    "Given a subscription named after its studio, its token not confirmed yet, and Ruddr's look at it under way, "
    "when you tap the vendors' half of Home's foot and then Claude's head, "
    "then its row still says that it isn't confirmed (S779).",
    (tester) async {
      final now = PlansDrawn.now;
      await showPhone(
        tester,
        FakeBackend(
          machine: ProvidersDrawn.machine.copyWith(
            subscriptions: [
              PlansDrawn.mainWith(weekUsed: 7),
              Subscription(
                vendor: AgentKind.claude,
                id: 2,
                name: 'The harbor studio, second account',
                plan: SubscriptionPlan.max,
                unconfirmedSince: now.subtract(const Duration(minutes: 5)),
                lookingSince: now.subtract(const Duration(seconds: 2)),
              ),
            ],
          ),
        ),
      );
      await openProvidersSheet(tester);

      await tapInProviders(tester, inProvidersPanel(find.text('Claude')));

      final says = inProvidersPanel(
        find.textContaining('not confirmed yet', findRichText: true),
      );
      final row = tester.renderObject<RenderParagraph>(says);
      expect(
        (row.text.toPlainText(), row.didExceedMaxLines),
        ('reading… · token not confirmed yet', false),
      );
    },
  );

  testWidgets(
    "Given a subscription named after its studio, its token not confirmed yet, and Ruddr's look at it, which brought no figures, ended 30 seconds ago, "
    "when you tap the vendors' half of Home's foot and then Claude's head, "
    "then its row still says that it isn't confirmed (S779).",
    (tester) async {
      final now = PlansDrawn.now;
      await showPhone(
        tester,
        FakeBackend(
          machine: ProvidersDrawn.machine.copyWith(
            subscriptions: [
              PlansDrawn.mainWith(weekUsed: 7),
              Subscription(
                vendor: AgentKind.claude,
                id: 2,
                name: 'The harbor studio, second account',
                plan: SubscriptionPlan.max,
                unconfirmedSince: now.subtract(const Duration(minutes: 5)),
                lookedAt: now.subtract(const Duration(seconds: 30)),
              ),
            ],
          ),
        ),
      );
      await openProvidersSheet(tester);

      await tapInProviders(tester, inProvidersPanel(find.text('Claude')));

      final says = inProvidersPanel(
        find.textContaining('not confirmed yet', findRichText: true),
      );
      final row = tester.renderObject<RenderParagraph>(says);
      expect(
        (row.text.toPlainText(), row.didExceedMaxLines),
        ('no new figures · token not confirmed yet', false),
      );
    },
  );

  testWidgets("Given design page 24's providers and reduced motion, "
      "when you tap the vendors' half of Home's foot, then Codex's week's row, and a frame passes, "
      'then its tip shows whole.', (tester) async {
    setReducedMotion(tester);
    await showPhone(tester, FakeBackend(machine: ProvidersDrawn.machine));
    await openProvidersSheet(tester);

    await tester.tap(inProvidersPanel(find.text('68% left')));
    await tester.pump();

    expect(tipOpacity(tester, codexPace), 1);
  });

  testWidgets(
    "Given Main, Claude's one subscription, out of its week until Mon 12:31 with Fable's own all left, "
    "when you tap the vendors' half of Home's foot and then Fable's row, "
    'then no tip says a pace.',
    (tester) async {
      await showPhone(tester, FakeBackend(machine: PlansDrawn.mainAloneOut()));
      await openProvidersSheet(tester);

      await tapInProviders(tester, inProvidersPanel(find.text('Fable · week')));

      expect(tester.any(find.textContaining('At this pace')), isFalse);
    },
  );

  testWidgets("Given design page 24's providers, "
      "when you tap the vendors' half of Home's foot, then Codex's week's row, half a change of state passes, and reduced motion turns on, "
      "then the tip ends shown, its row's ground under it.", (tester) async {
    await showPhone(tester, FakeBackend(machine: ProvidersDrawn.machine));
    await openProvidersSheet(tester);

    await tester.tap(inProvidersPanel(find.text('68% left')));
    await tester.pump();
    await tester.pump(Motion.full.short ~/ 2);
    setReducedMotion(tester);
    await tester.pumpAndSettle();

    expect(
      (
        tip: tipOpacity(tester, codexPace),
        grounds: raisedGrounds(tester).length,
      ),
      (tip: 1, grounds: 1),
    );
  });

  testWidgets(
    "Given Antigravity's Auto pool of a 30-day month, read on December 27th and resetting on January 15th of the next year, "
    "when you tap the vendors' half of Home's foot, "
    'then its row says it resets Jan 15, 2027, whole on its line.',
    (tester) async {
      final now = DateTime(2026, 12, 27, 14, 30);
      setPhoneDrawingSize(tester);
      await pumpApp(
        tester,
        backend: FakeBackend(
          described: FakeAgents.withAntigravity,
          machine: ProvidersDrawn.machine.copyWith(
            remaining: [
              ...ProvidersDrawn.machine.remaining,
              UsageWindow(
                vendor: UsageDrawn.antigravity,
                kind: UsageWindowKind.model,
                name: 'Auto',
                usedPercent: 25,
                resetsAt: DateTime(2027, 1, 15, 14, 30),
                minutes: UsageDrawn.month,
                readAt: now,
              ),
            ],
          ),
        ),
        clock: drawingClock(now),
      );
      await deliver(tester);

      await openProvidersSheet(tester);

      expect(wholeIn(tester, 'Jan 15, 2027'), isTrue);
    },
  );

  group(
    "Given design page 24's providers, Codex's account holding 2 resets, the first expiring Thu 18:00,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = FakeBackend(
          machine: codexResetsExpiring(
            ProvidersDrawn.machine,
            DateTime(2026, 11, 12, 18),
          ),
        );
      });

      testWidgets(
        "when you tap the vendors' half of Home's foot, "
        "then Codex's resets read 2 available · 6d 3h, whole on one line beside Reset now.",
        (tester) async {
          await showPhone(tester, backend);

          await openProvidersSheet(tester);

          final words = providersWords(tester);
          final line = tester.getRect(
            inProvidersPanel(find.text('2 available · 6d 3h')),
          );
          final button = tester.getRect(resetNow).center.dy;
          expect(words.sublist(words.indexOf('Resets')), [
            'Resets',
            '2 available · 6d 3h',
            'Reset now',
          ]);
          expect(
            (
              whole: wholeOnOneLine(tester, '2 available · 6d 3h'),
              beside: line.top < button && button < line.bottom,
            ),
            (whole: true, beside: true),
          );
        },
      );

      testWidgets(
        "when you tap the vendors' half of Home's foot and then Codex's resets' row, "
        'then its tip says The first expires Thu 18:00 (panels n3).',
        (tester) async {
          await showPhone(tester, backend);
          await openProvidersSheet(tester);
          final row = inProvidersPanel(find.text('2 available · 6d 3h'));

          await tapInProviders(tester, row);

          expect(tipSays(row, 'The first expires Thu 18:00'), findsOneWidget);
        },
      );

      testWidgets(
        "when you tap the vendors' half of Home's foot and then Reset now, "
        'then its question opens, with no tip over the row.',
        (tester) async {
          await showPhone(tester, backend);
          await openProvidersSheet(tester);

          await tapInProviders(tester, resetNow);

          expect(
            (
              head: tester.any(inQuestion(find.text("Reset Codex's limits?"))),
              tip: tester.any(find.text('The first expires Thu 18:00')),
            ),
            (head: true, tip: false),
          );
        },
      );
    },
  );

  testWidgets(
    "Given design page 24's providers, Codex's account holding 2 resets, the first expiring 2 minutes 17 seconds after the page was read, "
    "when you tap the vendors' half of Home's foot and the sheet stays open 18 seconds, "
    "then Codex's resets count down to 2 available · 2m.",
    (tester) async {
      await showPhone(
        tester,
        FakeBackend(
          machine: codexResetsExpiring(
            ProvidersDrawn.machine,
            MachinePage.readAt.add(const Duration(minutes: 2, seconds: 17)),
          ),
        ),
      );

      await openProvidersSheet(tester);
      await tester.pump(const Duration(seconds: 18));

      expect(inProvidersPanel(find.text('2 available · 2m')), findsOneWidget);
    },
  );
}
