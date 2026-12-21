import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/chat.dart' show AgentKind;
import 'package:ruddr_flutter/src/model/machine.dart';
import 'package:ruddr_flutter/src/shell/bar_windows.dart';
import 'package:ruddr_flutter/src/widgets/buttons.dart';
import 'package:ruddr_flutter/src/widgets/popover.dart' show MenuPanel;

import '../support/captures.dart';
import '../support/decision_panel.dart' show wordsIn;
import '../support/keys.dart' show tipSays;
import '../support/machine.dart';
import '../support/machine_fixtures.dart';
import '../support/system.dart';
import '../support/templates.dart' show buttonSaying;
import '../support/threads.dart' show restOn;
import 'machine_test.dart' show pageBackend, showSearchWithMachine;

// Captures of Providers and the status bar with two subscriptions weighed
// by their plans (A167), for the coordinator to hold to the providers page
// (design/subscriptions/providers.html): `#folded` after the move, before
// it, and with Fable's eye off; `#bar` with its tip, and Fable hidden;
// `#open` opened per subscription, and Add with its plan; and `#codex`'s
// Reset now with nothing used; and Second out of its week with no reading
// of it (A220). Then design page 66's (design/machine/panels.html, A238):
// `#desk-folded`, Second out, resting on the week's words; `#desk-pace`,
// opened, resting on Main's week's mark; `#desk-open`, opened; `#desk-out`,
// both out; and the phone's `#phone-two`, both out, and `#phone-tap`, a tap
// on Codex's week.

/// Claude's combined row's head in Providers.
final claudeHead = inProvidersPanel(find.text('Claude'));

/// This device keeping Fable's figure off the status bar.
final fableHidden = [
  barWindowsHiddenAtStartProvider.overrideWithValue({
    (AgentKind.claude, 'Fable'),
  }),
];

/// Design page 24's PC with Codex's week all left, as just after a reset,
/// and Claude's subscriptions after the move.
Machine codexAllLeft() {
  final machine = PlansDrawn.machineWith();
  return machine.copyWith(
    remaining: [
      for (final window in machine.remaining)
        if (window.vendor == AgentKind.codex)
          UsageWindow(
            vendor: AgentKind.codex,
            kind: window.kind,
            usedPercent: 0,
            resetsAt: window.resetsAt,
            minutes: window.minutes,
            readAt: window.readAt,
          )
        else
          window,
    ],
  );
}

void main() {
  testWidgets(
    "Given Search's chat with Claude's subscriptions after the move, Main on Ultra out of its week and Second on Max, in the light theme, "
    'when Providers opens from Claude and the window is captured, '
    "then the capture shows Claude's one row, its week 33% left in all resetting in 1d 12h, Second's.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showSearchWithMachine(tester, PlansDrawn.machineWith());

      await openProvidersPanel(tester, claudeMark);
      await captureWindow(tester, 'providers-folded-fa.light');

      expect(
        wordsOfVendor(tester, 'Claude'),
        containsAllInOrder(['Week', '33% left', 'resets in 1d 12h']),
      );
    },
  );

  testWidgets(
    "Given Search's chat with Claude's subscriptions before the move, Main on Ultra with 1% of its week left and Second on Max, in the light theme, "
    'when Providers opens from Claude and the window is captured, '
    "then the capture shows Claude's one row with its week first, no 5 hours over it.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showSearchWithMachine(
        tester,
        PlansDrawn.machineWith(PlansDrawn.before),
      );

      await openProvidersPanel(tester, claudeMark);
      await captureWindow(tester, 'providers-folded-fb.light');

      expect(wordsOfVendor(tester, 'Claude').sublist(0, 4), [
        'Claude',
        '2 subscriptions · read 2 min ago',
        'Week',
        '33% left',
      ]);
    },
  );

  testWidgets(
    "Given Search's chat with Claude's subscriptions after the move, Fable kept off the status bar, in the light theme, "
    'when Providers opens from Claude and the window is captured, '
    "then the capture shows Fable's eye crossed.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showSearchWithMachine(
        tester,
        PlansDrawn.machineWith(),
        overrides: fableHidden,
      );

      await openProvidersPanel(tester, claudeMark);
      await captureWindow(tester, 'providers-folded-fo.light');

      expect(iconInProviders('Show on the status bar'), findsOneWidget);
    },
  );

  testWidgets(
    "Given Search's chat with Claude's subscriptions after the move, in the light theme, "
    "when the pointer rests on the status bar's Claude and the window is captured, "
    "then the capture shows its tip saying Claude's 2 subscriptions have 33% of the week left in all.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showSearchWithMachine(tester, PlansDrawn.machineWith());

      await restOn(tester, barFigure(claudeMark));
      await captureWindow(tester, 'providers-bar-fix.light');

      expect(
        tipSays(
          barFigure(claudeMark),
          "Claude, 2 subscriptions: 33% of the week left in all · Second's resets Sun 02:31, Main's Mon 12:31 · Shift+click: all providers",
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    "Given Search's chat with Claude's subscriptions after the move, Fable kept off the status bar, in the light theme, "
    "when the pointer rests on the status bar's Claude and the window is captured, "
    "then the capture shows the status bar's Claude with its week and its 5 hours, no Fable after them, and its tip.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showSearchWithMachine(
        tester,
        PlansDrawn.machineWith(),
        overrides: fableHidden,
      );

      await restOn(tester, barFigure(claudeMark));
      await captureWindow(tester, 'providers-bar-hid.light');

      // After its 5 hours, the next provider's figure, and its tip over it.
      expect(barWords(tester).sublist(0, 6), [
        '33%',
        '1d 12h',
        '·',
        '91%',
        '5 h',
        '68%',
      ]);
      expect(
        tipSays(
          barFigure(claudeMark),
          "Claude, 2 subscriptions: 33% of the week left in all · Second's resets Sun 02:31, Main's Mon 12:31 · Shift+click: all providers",
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    "Given Search's chat with Claude's subscriptions after the move, in the light theme, "
    'when Providers opens from Claude, its head opens it per subscription, and the window is captured, '
    "then the capture shows Providers opened per subscription, Main's head saying none until Mon 12:31.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showSearchWithMachine(tester, PlansDrawn.machineWith());
      await openProvidersPanel(tester, claudeMark);

      await tapInProviders(tester, inProvidersPanel(find.text('Claude')));
      await captureWindow(tester, 'providers-open-fix.light');

      expect(
        inProvidersPanel(find.text('none until Mon 12:31')),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    "Given Search's chat with Claude's subscriptions after the move, in the dark theme, "
    'when Providers opens from Claude, its head opens it per subscription, and the window is captured, '
    "then the capture shows Providers opened per subscription, Main's head saying none until Mon 12:31.",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showSearchWithMachine(tester, PlansDrawn.machineWith());
      await openProvidersPanel(tester, claudeMark);

      await tapInProviders(tester, inProvidersPanel(find.text('Claude')));
      await captureWindow(tester, 'providers-open-fix.dark');

      expect(
        inProvidersPanel(find.text('none until Mon 12:31')),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    "Given Search's chat with Claude's subscriptions after the move, in the light theme, "
    "when Second's plan chip is clicked in Providers opened per subscription, and the window is captured, "
    "then the capture shows the plan's menu, with Pro, Max and Ultra.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showSearchWithMachine(tester, PlansDrawn.machineWith());
      await openProvidersPanel(tester, claudeMark);
      await tapInProviders(tester, inProvidersPanel(find.text('Claude')));

      await tapInProviders(tester, inProvidersPanel(find.text('Max')));
      await captureWindow(tester, 'providers-open-plan.light');

      expect(wordsIn(tester, find.byType(MenuPanel)), ['Pro', 'Max', 'Ultra']);
    },
  );

  testWidgets(
    "Given Search's chat with Claude's subscriptions after the move, in the light theme, "
    'when Add a subscription opens with Third, its token and Max, and the window is captured, '
    'then the capture shows Add on, its plan picked.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showSearchWithMachine(tester, PlansDrawn.machineWith());
      await openProvidersPanel(tester, claudeMark);

      await tapInProviders(tester, addSubscriptionButton);
      await typeSubscription(
        tester,
        name: 'Third',
        token: 'sk-ant-oat01-capture',
      );
      await tapInProviders(tester, inProvidersPanel(find.text('Max')));
      await captureWindow(tester, 'providers-open-add.light');

      expect(
        tester.widget<Button>(inAdding(buttonSaying('Add'))).onPressed,
        isNotNull,
      );
    },
  );

  testWidgets(
    "Given Search's chat with Codex's week all left, as just after a reset, in the light theme, "
    'when Providers opens from Codex, the pointer rests on Reset now, and the window is captured, '
    "then the capture shows Reset now's tip saying Nothing to reset.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showSearchWithMachine(tester, codexAllLeft());
      await openProvidersPanel(tester, codexMark);

      await restOn(tester, inProvidersPanel(buttonSaying('Reset now')));
      await captureWindow(tester, 'providers-codex-fix.light');

      expect(
        tipSays(
          inProvidersPanel(buttonSaying('Reset now')),
          'Nothing to reset',
        ),
        findsOneWidget,
      );
    },
  );

  group(
    "Given Search's chat with Main on Ultra with 46% of its week left, and Second on Max out of its week until Sun 02:31 with no reading of it,",
    () {
      final machine = PlansDrawn.machineWith([
        PlansDrawn.mainWith(weekUsed: 54),
        PlansDrawn.secondReading(
          plan: SubscriptionPlan.max,
          back: PlansDrawn.secondResets,
          windows: const [],
        ),
      ]);

      testWidgets(
        'in the light theme, '
        'when Providers opens from Claude and the window is captured, '
        "then the capture shows Claude's week 30% left in all, resetting in 1d 12h as Second comes back.",
        (tester) async {
          setSystemBrightness(tester, Brightness.light);
          await showSearchWithMachine(tester, machine);

          await openProvidersPanel(tester, claudeMark);
          await captureWindow(tester, 'providers-unread-out.light');

          expect(
            wordsOfVendor(tester, 'Claude'),
            containsAllInOrder(['Week', '30% left', 'resets in 1d 12h']),
          );
        },
      );

      testWidgets(
        'in the dark theme, '
        'when Providers opens from Claude and the window is captured, '
        "then the capture shows Claude's week 30% left in all, resetting in 1d 12h as Second comes back.",
        (tester) async {
          setSystemBrightness(tester, Brightness.dark);
          await showSearchWithMachine(tester, machine);

          await openProvidersPanel(tester, claudeMark);
          await captureWindow(tester, 'providers-unread-out.dark');

          expect(
            wordsOfVendor(tester, 'Claude'),
            containsAllInOrder(['Week', '30% left', 'resets in 1d 12h']),
          );
        },
      );

      testWidgets(
        'in the light theme, '
        "when the pointer rests on the status bar's Claude and the window is captured, "
        "then the capture shows its tip saying Claude's 2 subscriptions have 30% of the week left in all.",
        (tester) async {
          setSystemBrightness(tester, Brightness.light);
          await showSearchWithMachine(tester, machine);

          await restOn(tester, barFigure(claudeMark));
          await captureWindow(tester, 'providers-bar-unread-out.light');

          expect(
            tipSays(
              barFigure(claudeMark),
              "Claude, 2 subscriptions: 30% of the week left in all · Second's resets Sun 02:31, Main's Mon 12:31 · Shift+click: all providers",
            ),
            findsOneWidget,
          );
        },
      );

      testWidgets(
        'in the dark theme, '
        "when the pointer rests on the status bar's Claude and the window is captured, "
        "then the capture shows its tip saying Claude's 2 subscriptions have 30% of the week left in all.",
        (tester) async {
          setSystemBrightness(tester, Brightness.dark);
          await showSearchWithMachine(tester, machine);

          await restOn(tester, barFigure(claudeMark));
          await captureWindow(tester, 'providers-bar-unread-out.dark');

          expect(
            tipSays(
              barFigure(claudeMark),
              "Claude, 2 subscriptions: 30% of the week left in all · Second's resets Sun 02:31, Main's Mon 12:31 · Shift+click: all providers",
            ),
            findsOneWidget,
          );
        },
      );
    },
  );

  group(
    "Given Search's chat with design page 66's Second out: Main on Ultra with 93% of its week left and new chats on it, and Second on Max out of its week until Sun 02:31,",
    () {
      final machine = PlansDrawn.machineWith(PlansDrawn.secondOutOnly);

      testWidgets(
        'in the light theme, '
        "when Providers opens from Claude, the pointer rests on its week's words, and the window is captured, "
        "then the capture shows the week resetting in 1d 12h, its tip naming Second's reset and Main's.",
        (tester) async {
          setSystemBrightness(tester, Brightness.light);
          await showSearchWithMachine(tester, machine);
          await openProvidersPanel(tester, claudeMark);
          final words = textOnRow(
            tester,
            windowName('Week', first: true),
            'resets in 1d 12h',
          );

          await restOn(tester, words);
          await captureWindow(tester, 'providers-66-folded.light');

          expect(
            tipSays(words, "Second's week resets Sun 02:31 · Main's Mon 12:31"),
            findsOneWidget,
          );
        },
      );

      testWidgets(
        'in the dark theme, '
        "when Providers opens from Claude, the pointer rests on its week's words, and the window is captured, "
        "then the capture shows the week resetting in 1d 12h, its tip naming Second's reset and Main's.",
        (tester) async {
          setSystemBrightness(tester, Brightness.dark);
          await showSearchWithMachine(tester, machine);
          await openProvidersPanel(tester, claudeMark);
          final words = textOnRow(
            tester,
            windowName('Week', first: true),
            'resets in 1d 12h',
          );

          await restOn(tester, words);
          await captureWindow(tester, 'providers-66-folded.dark');

          expect(
            tipSays(words, "Second's week resets Sun 02:31 · Main's Mon 12:31"),
            findsOneWidget,
          );
        },
      );

      testWidgets(
        'in the light theme, '
        "when Providers opens from Claude, its head opens it per subscription, the pointer rests on Main's week's pace mark, and the window is captured, "
        'then the capture shows its tip saying it lasts past its reset, with room for 19 times this pace.',
        (tester) async {
          setSystemBrightness(tester, Brightness.light);
          await showSearchWithMachine(tester, machine);
          await openProvidersPanel(tester, claudeMark);
          await tapInProviders(tester, claudeHead);
          final mark = paceMarkOn(tester, barBeside(tester, '93% left'));

          await restOn(tester, mark);
          await captureWindow(tester, 'providers-66-pace.light');

          expect(
            tipSays(
              mark,
              'At this pace it lasts past its reset, with room for 19× this pace',
            ),
            findsOneWidget,
          );
        },
      );

      testWidgets(
        'in the light theme, '
        'when Providers opens from Claude, its head opens it per subscription, and the window is captured, '
        "then the capture shows Second's plan chip with no border, and no pace mark on Second's windows.",
        (tester) async {
          setSystemBrightness(tester, Brightness.light);
          await showSearchWithMachine(tester, machine);
          await openProvidersPanel(tester, claudeMark);

          await tapInProviders(tester, claudeHead);
          await captureWindow(tester, 'providers-66-open.light');

          expect(
            paceMarkOn(tester, barBeside(tester, '0% left')),
            findsNothing,
          );
        },
      );

      testWidgets(
        'in the dark theme, '
        'when Providers opens from Claude, its head opens it per subscription, and the window is captured, '
        "then the capture shows Second's plan chip with no border, and no pace mark on Second's windows.",
        (tester) async {
          setSystemBrightness(tester, Brightness.dark);
          await showSearchWithMachine(tester, machine);
          await openProvidersPanel(tester, claudeMark);

          await tapInProviders(tester, claudeHead);
          await captureWindow(tester, 'providers-66-open.dark');

          expect(
            paceMarkOn(tester, barBeside(tester, '0% left')),
            findsNothing,
          );
        },
      );
    },
  );

  group(
    "Given Search's chat with design page 66's both out: Main out of its week until Mon 12:31 with new chats still starting on it, and Second on Max out of its own until Sun 02:31,",
    () {
      final machine = PlansDrawn.machineWith(PlansDrawn.bothOut);

      testWidgets(
        'in the light theme, '
        'when Providers opens from Shift+click on Claude and the window is captured, '
        "then the capture shows Claude's bars with no pace mark, Codex's alone keeping its own.",
        (tester) async {
          setSystemBrightness(tester, Brightness.light);
          await showSearchWithMachine(tester, machine);

          await shiftClickProviders(tester, claudeMark);
          await captureWindow(tester, 'providers-66-out.light');

          expect(paceMarksInProviders(tester), 1);
        },
      );

      testWidgets(
        'on the phone, in the light theme, '
        "when Providers' sheet opens and the screen is captured, "
        "then the capture shows each of Claude's windows on one line, its week resetting in 1d 12h and Fable's too, as Second comes back with its part (A378), with no word of a pace.",
        (tester) async {
          setSystemBrightness(tester, Brightness.light);
          await showPhone(tester, pageBackend(machine));

          await openProvidersSheet(tester);
          await captureWindow(tester, 'providers-66-phone.light');

          expect(
            wordsOfVendor(tester, 'Claude'),
            containsAllInOrder([
              'Week',
              '0% left',
              '1d 12h',
              'Fable · week',
              '0% left',
              '1d 12h',
            ]),
          );
        },
      );

      testWidgets(
        'on the phone, in the dark theme, '
        "when Providers' sheet opens and the screen is captured, "
        "then the capture shows each of Claude's windows on one line, its week resetting in 1d 12h and Fable's too, as Second comes back with its part (A378), with no word of a pace.",
        (tester) async {
          setSystemBrightness(tester, Brightness.dark);
          await showPhone(tester, pageBackend(machine));

          await openProvidersSheet(tester);
          await captureWindow(tester, 'providers-66-phone.dark');

          expect(
            wordsOfVendor(tester, 'Claude'),
            containsAllInOrder([
              'Week',
              '0% left',
              '1d 12h',
              'Fable · week',
              '0% left',
              '1d 12h',
            ]),
          );
        },
      );

      testWidgets(
        'on the phone, in the light theme, '
        "when Providers' sheet opens, Codex's week's row is tapped, and the screen is captured, "
        'then the capture shows its tip saying when it runs out at this pace, over its row on its ground.',
        (tester) async {
          setSystemBrightness(tester, Brightness.light);
          await showPhone(tester, pageBackend(machine));
          await openProvidersSheet(tester);

          await tapInProviders(tester, inProvidersPanel(find.text('68% left')));
          await captureWindow(tester, 'providers-66-phone-tap.light');

          expect(
            tipSays(
              inProvidersPanel(find.text('68% left')),
              'At this pace it runs out Sun 02:35, 5 days before it resets',
            ),
            findsOneWidget,
          );
        },
      );
    },
  );
}
