import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/backend.dart' show Refused;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart' show AgentKind;
import 'package:ruddr_flutter/src/model/machine.dart';
import 'package:ruddr_flutter/src/shell/bar_windows.dart';
import 'package:ruddr_flutter/src/shell/providers_panel.dart';
import 'package:ruddr_flutter/src/widgets/buttons.dart';
import 'package:ruddr_flutter/src/widgets/chips.dart' show TabMark;
import 'package:ruddr_flutter/src/widgets/glyph.dart';

import '../support/app.dart' show deliver;
import '../support/keys.dart' show tipSays;
import '../support/machine.dart';
import '../support/machine_fixtures.dart';
import '../support/motion.dart';
import '../support/semantics.dart' show heardOf;
import '../support/templates.dart' show buttonSaying;
import '../support/threads.dart' show restOn;

// Claude's subscriptions weighed by their plans (the providers page,
// design/subscriptions/providers.html; subscriptions.md, *Providers*;
// providers/p1 A, p2 A, p3 A; A167): the five hours only where they bind,
// the status bar's week in all, a model's eye, the opened heads, the plan
// at Add and on a token's row, and Codex's Reset now with nothing used.

/// Claude's combined row's head in Providers.
final claudeHead = inProvidersPanel(find.text('Claude'));

/// Add a subscription's Add.
final addButton = inAdding(buttonSaying('Add'));

/// The icon button in Providers whose label says [label], as it's drawn.
IconButtonGhost iconSaying(WidgetTester tester, String label) =>
    tester.widget<IconButtonGhost>(iconInProviders(label));

/// The lines drawn round what [finder] finds, as a box's border.
Set<Widget> linesRound(WidgetTester tester, Finder finder) => tester
    .widgetList(
      find.ancestor(
        of: finder,
        matching: find.byWidgetPredicate(
          (widget) =>
              widget is Container &&
              widget.decoration is BoxDecoration &&
              (widget.decoration as BoxDecoration).border != null,
        ),
      ),
    )
    .toSet();

/// Design page 24's PC with Codex's week all left, as just after a reset,
/// its account holding 2 resets.
Machine codexAllLeft() => ProvidersDrawn.machine.copyWith(
  remaining: [
    for (final window in ProvidersDrawn.machine.remaining)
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

/// The fake backend, holding its answer to the first plan set on a
/// subscription's row until [answerFirst]: the server hasn't set it yet.
class HoldsFirstPlan extends FakeBackend {
  HoldsFirstPlan({super.machine});

  /// The first plan set's answer, made as it's asked, in the test's own
  /// time, which its pumps run.
  Completer<void>? _first;

  /// The server sets the first plan, and answers it.
  void answerFirst() => _first!.complete();

  @override
  Future<void> setSubscriptionPlan(int id, SubscriptionPlan plan) async {
    if (_first == null) {
      final first = _first = Completer<void>();
      await first.future;
    }
    await super.setSubscriptionPlan(id, plan);
  }
}

/// The fake backend answering each plan set on a subscription's row at
/// once, and telling the machine's reading of it only at [tellPlans], as
/// the server reads the machine again after it answers.
class TellsPlansLater extends FakeBackend {
  TellsPlansLater({super.machine});

  final _set = <(int, SubscriptionPlan)>[];

  /// The machine's next reading comes, with each plan set since the last.
  Future<void> tellPlans() async {
    for (final (id, plan) in [..._set]) {
      await super.setSubscriptionPlan(id, plan);
    }
    _set.clear();
  }

  /// The machine's next reading comes with subscription [id] on [plan], as
  /// another device set it.
  Future<void> tellPlanSetElsewhere(int id, SubscriptionPlan plan) =>
      super.setSubscriptionPlan(id, plan);

  @override
  Future<void> setSubscriptionPlan(int id, SubscriptionPlan plan) async =>
      _set.add((id, plan));
}

/// The fake backend whose connection drops under each plan set on a
/// subscription's row before the server got it: its readings keep the
/// plans it had.
class LosesPlans extends FakeBackend {
  LosesPlans({super.machine});

  /// The machine's next reading comes, as it read it before.
  void readAgain() => machine = machine;

  @override
  Future<void> setSubscriptionPlan(int id, SubscriptionPlan plan) async =>
      throw StateError('Connection closed');
}

void main() {
  group(
    "Given the providers page's subscriptions after the move: Main on Ultra, out of its week for 2d 22h with Fable's own all left, and Second on Max with 91% of its five hours and 99% of its week left, 8 chats on it and new chats starting on it,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = FakeBackend(machine: PlansDrawn.machineWith());
      });

      testWidgets(
        'when you click Claude, '
        "then Claude's one row reads the 5 hours 91% left, Second's alone, resetting in 4h 33m; the week 33% left, Second's 99% weighed as Max beside Main's none as Ultra, resetting in 1d 12h, Second's; and Fable 33% left, Second's week's 99% as its part, as it reports no Fable week of its own (A378), resetting in 2d 22h, Main's.",
        (tester) async {
          await showDesktop(tester, backend);

          await openProvidersPanel(tester, claudeMark);

          expect(wordsOfVendor(tester, 'Claude'), [
            'Claude',
            '2 subscriptions · read 2 min ago',
            '5 h',
            '91% left',
            'resets in 4h 33m',
            'Week',
            '33% left',
            'resets in 1d 12h',
            'Fable · week',
            '33% left',
            'resets in 2d 22h',
            'Second · 8 chats',
            'Main · none until Mon 12:31',
          ]);
        },
      );

      testWidgets(
        'when you click Claude, '
        "then the week's bar fills Second's part alone, its 99% of Max's 5 weeks of the 15 both plans hold.",
        (tester) async {
          await showDesktop(tester, backend);

          await openProvidersPanel(tester, claudeMark);

          final (:fill, :track) = fillOf(
            tester,
            barBeside(tester, 'resets in 1d 12h'),
          );
          expect(
            fill.width / track.width,
            moreOrLessEquals(.99 * 5 / 15, epsilon: .005),
          );
        },
      );

      testWidgets(
        'when the window opens, '
        "then the status bar's Claude reads the week's 33% in all with Second's 1d 12h, then its 5 hours' 91% and Fable's 33% each after a dot, Second's part its week's room (A378), with no subscription's name.",
        (tester) async {
          await showDesktop(tester, backend);

          expect(barWords(tester).sublist(0, 9), [
            '33%',
            '1d 12h',
            '·',
            '91%',
            '5 h',
            '·',
            '33%',
            'Fable · week',
            '68%',
          ]);
        },
      );

      testWidgets(
        "when you rest the pointer on the status bar's Claude, "
        "then its tip says Claude's 2 subscriptions have 33% of the week left in all, Second's week resetting Sun 02:31 and Main's Mon 12:31.",
        (tester) async {
          await showDesktop(tester, backend);

          await restOn(tester, barFigure(claudeMark));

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
        'when Home opens on the phone, '
        "then its foot's Claude reads the week's 33% in all, with no name, then Codex's 68%.",
        (tester) async {
          await showPhone(tester, backend);

          expect(footWords(tester).sublist(0, 2), ['33%', '68%']);
        },
      );

      testWidgets(
        "when you click Claude, rest on Fable · week's row and click its eye, "
        "then the status bar's Claude reads its week and its 5 hours, with no Fable.",
        (tester) async {
          await showDesktop(tester, backend);
          await openProvidersPanel(tester, claudeMark);

          await clickEye(tester, windowName('Fable · week'));

          expect(barWords(tester).sublist(0, 6), [
            '33%',
            '1d 12h',
            '·',
            '91%',
            '5 h',
            '68%',
          ]);
        },
      );

      testWidgets(
        "when you click Claude, rest on Fable · week's row and click its eye, "
        'then the eye is drawn crossed.',
        (tester) async {
          await showDesktop(tester, backend);
          await openProvidersPanel(tester, claudeMark);

          await clickEye(tester, windowName('Fable · week'));

          expect(
            iconSaying(tester, 'Show on the status bar').glyph,
            Glyphs.eyeOff,
          );
        },
      );

      testWidgets(
        "when you click Claude, rest on Fable · week's row, click its eye, and click the crossed eye, "
        "then the status bar's Claude reads Fable's 33% again after its 5 hours (A378).",
        (tester) async {
          await showDesktop(tester, backend);
          await openProvidersPanel(tester, claudeMark);
          await clickEye(tester, windowName('Fable · week'));

          await tapInProviders(
            tester,
            iconInProviders('Show on the status bar'),
          );

          expect(barWords(tester).sublist(0, 9), [
            '33%',
            '1d 12h',
            '·',
            '91%',
            '5 h',
            '·',
            '33%',
            'Fable · week',
            '68%',
          ]);
        },
      );

      testWidgets(
        "when you click Claude, rest on Fable · week's row and click its eye, "
        "then Fable's figure on the status bar folds away in place over the frames that follow, from all of its width to none.",
        (tester) async {
          await showDesktop(tester, backend);
          await openProvidersPanel(tester, claudeMark);
          final full = tester.getSize(barText('Fable · week')).width;
          await restOn(tester, windowName('Fable · week'));

          await tester.tap(eyeOn(tester, windowName('Fable · week')));
          await tester.pump();
          final drawn = await eachFrame(
            tester,
            motionLimit,
            () => barText('Fable · week').evaluate().isEmpty
                ? 0.0
                : uncutOf(tester, barText('Fable · week')).width,
          );

          expect(
            (drawn.any((width) => width > 0 && width < full), drawn.last),
            (true, 0.0),
          );
        },
      );

      testWidgets(
        "when you click Claude, rest on Fable · week's row, click its eye, and half a change of state passes, "
        'then the open eye and the crossed one are both drawn, each partly, as one fades into the other.',
        (tester) async {
          await showDesktop(tester, backend);
          await openProvidersPanel(tester, claudeMark);
          await restOn(tester, windowName('Fable · week'));

          await tester.tap(eyeOn(tester, windowName('Fable · week')));
          await tester.pump();
          await tester.pump(midMotion);

          final eye = iconInProviders('Show on the status bar');
          expect([
            for (final glyph in [Glyphs.eye, Glyphs.eyeOff])
              drawnOpacityOf(
                tester,
                find.descendant(
                  of: eye,
                  matching: find.byWidgetPredicate(
                    (widget) => widget is Glyph && widget.data == glyph,
                  ),
                ),
              ),
          ], everyElement(allOf(greaterThan(0), lessThan(1))));
        },
      );

      testWidgets(
        'when you click Claude and its head, '
        "then Main's head reads its plan, Ultra, and none until Mon 12:31, and Second's its plan's chip, Max, and its 8 chats, over their own windows.",
        (tester) async {
          await showDesktop(tester, backend);
          await openProvidersPanel(tester, claudeMark);

          await tapInProviders(tester, claudeHead);

          expect(wordsOfVendor(tester, 'Claude'), [
            'Claude',
            '2 subscriptions · read 2 min ago',
            'Main',
            'Ultra',
            'none until Mon 12:31',
            'Week',
            '0% left',
            'resets in 2d 22h',
            'Fable · week',
            '100% left',
            'resets in 2d 22h',
            'Second',
            'Max',
            '8 chats',
            '5 h',
            '91% left',
            'resets in 4h 33m',
            'Week',
            '99% left',
            'resets in 1d 12h',
          ]);
        },
      );

      testWidgets(
        'when you click Claude and its head, '
        "then no line goes round Second's subscription that doesn't go round Claude's head: they part by space alone.",
        (tester) async {
          await showDesktop(tester, backend);
          await openProvidersPanel(tester, claudeMark);

          await tapInProviders(tester, claudeHead);

          expect(
            linesRound(
              tester,
              inProvidersPanel(find.text('Second')),
            ).difference(linesRound(tester, claudeHead)),
            isEmpty,
          );
        },
      );

      testWidgets(
        "when you click Claude, its head and Second's plan, and pick Ultra, "
        "then the server is given Second's id and Ultra.",
        (tester) async {
          await showDesktop(tester, backend);
          await openProvidersPanel(tester, claudeMark);
          await tapInProviders(tester, claudeHead);
          await tapInProviders(tester, inProvidersPanel(find.text('Max')));

          await tapInProviders(tester, inPlanMenu(find.text('Ultra')));

          expect(backend.plansSet, [(1, SubscriptionPlan.ultra)]);
        },
      );

      testWidgets(
        "when you click Claude, its head and Second's plan, and pick Ultra, "
        "then Second's chip reads Ultra.",
        (tester) async {
          await showDesktop(tester, backend);
          await openProvidersPanel(tester, claudeMark);
          await tapInProviders(tester, claudeHead);
          await tapInProviders(tester, inProvidersPanel(find.text('Max')));

          await tapInProviders(tester, inPlanMenu(find.text('Ultra')));
          await deliver(tester);

          final words = providersWords(tester);
          expect(words[words.indexOf('Second') + 1], 'Ultra');
        },
      );
    },
  );

  group(
    "Given Main on Ultra with 46% of its week left, and Second on Max out of its week until Sun 02:31 with no reading of it, as after a restart that forgot it,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = FakeBackend(
          machine: PlansDrawn.machineWith([
            PlansDrawn.mainWith(weekUsed: 54),
            PlansDrawn.secondReading(
              plan: SubscriptionPlan.max,
              back: PlansDrawn.secondResets,
              windows: const [],
            ),
          ]),
        );
      });

      testWidgets(
        'when you click Claude, '
        "then the week reads 30% left in all, Main's 46% weighed as Ultra beside Second's none as Max, resetting in 1d 12h as Second comes back.",
        (tester) async {
          await showDesktop(tester, backend);

          await openProvidersPanel(tester, claudeMark);

          expect(
            wordsOfVendor(tester, 'Claude'),
            containsAllInOrder(['Week', '30% left', 'resets in 1d 12h']),
          );
        },
      );

      testWidgets(
        'when you click Claude, '
        "then the week's bar fills Main's part alone, its 46% of Ultra's 10 weeks of the 15 both plans hold.",
        (tester) async {
          await showDesktop(tester, backend);

          await openProvidersPanel(tester, claudeMark);

          final (:fill, :track) = fillOf(tester, barBeside(tester, '30% left'));
          expect(
            fill.width / track.width,
            moreOrLessEquals(.46 * 10 / 15, epsilon: .005),
          );
        },
      );

      testWidgets(
        'when the window opens, '
        "then the status bar's Claude reads the week's 30% in all, with Second's return in 1d 12h.",
        (tester) async {
          await showDesktop(tester, backend);

          expect(barWords(tester).sublist(0, 2), ['30%', '1d 12h']);
        },
      );

      testWidgets(
        "when you rest the pointer on the status bar's Claude, "
        "then its tip says Claude's 2 subscriptions have 30% of the week left in all, Second's week back Sun 02:31 and Main's resetting Mon 12:31.",
        (tester) async {
          await showDesktop(tester, backend);

          await restOn(tester, barFigure(claudeMark));

          expect(
            tipSays(
              barFigure(claudeMark),
              "Claude, 2 subscriptions: 30% of the week left in all · Second's resets Sun 02:31, Main's Mon 12:31 · Shift+click: all providers",
            ),
            findsOneWidget,
          );
        },
      );

      testWidgets('when Home opens on the phone, '
          "then its foot's Claude reads the week's 30% in all.", (
        tester,
      ) async {
        await showPhone(tester, backend);

        expect(footWords(tester).first, '30%');
      });
    },
  );

  group(
    'Given Main on Ultra with 46% of its week left, and Second on Max in its week with no reading of it,',
    () {
      late FakeBackend backend;

      setUp(() {
        backend = FakeBackend(
          machine: PlansDrawn.machineWith([
            PlansDrawn.mainWith(weekUsed: 54),
            PlansDrawn.secondReading(
              plan: SubscriptionPlan.max,
              back: null,
              windows: const [],
            ),
          ]),
        );
      });

      testWidgets(
        'when you click Claude, '
        "then the week reads Main's 46% left in all, resetting in 2d 22h with Main's, Second standing out of it.",
        (tester) async {
          await showDesktop(tester, backend);

          await openProvidersPanel(tester, claudeMark);

          expect(
            wordsOfVendor(tester, 'Claude'),
            containsAllInOrder(['Week', '46% left', 'resets in 2d 22h']),
          );
        },
      );

      testWidgets(
        'when the window opens, '
        "then the status bar's Claude reads Main's 46% with Main's reset in 2d 22h.",
        (tester) async {
          await showDesktop(tester, backend);

          expect(barWords(tester).sublist(0, 2), ['46%', '2d 22h']);
        },
      );
    },
  );

  group(
    'Given Main on Ultra with no reading yet, and Second on Max out of its week until Sun 02:31 with no reading of it,',
    () {
      late FakeBackend backend;

      setUp(() {
        backend = FakeBackend(
          machine: PlansDrawn.machineWith([
            PlansDrawn.mainUnread,
            PlansDrawn.secondReading(
              plan: SubscriptionPlan.max,
              back: PlansDrawn.secondResets,
              windows: const [],
            ),
          ]),
        );
      });

      testWidgets(
        'when the window opens, '
        "then the status bar's Claude reads the week's 0% in all, with Second's return in 1d 12h.",
        (tester) async {
          await showDesktop(tester, backend);

          expect(barWords(tester).sublist(0, 2), ['0%', '1d 12h']);
        },
      );

      testWidgets(
        'when you click Claude, '
        'then the week reads 0% left in all, resetting in 1d 12h as Second comes back.',
        (tester) async {
          await showDesktop(tester, backend);

          await openProvidersPanel(tester, claudeMark);

          expect(
            wordsOfVendor(tester, 'Claude'),
            containsAllInOrder(['Week', '0% left', 'resets in 1d 12h']),
          );
        },
      );
    },
  );

  testWidgets(
    'Given Main on Ultra with 46% of its week left, and Second on Max out of its week until Sun 02:31, its week read with none used and no reset, as a reading past its reset is sent, '
    'when the window opens, '
    "then the status bar's Claude reads the week's 30% in all, with Second's return in 1d 12h.",
    (tester) async {
      final backend = FakeBackend(
        machine: PlansDrawn.machineWith([
          PlansDrawn.mainWith(weekUsed: 54),
          PlansDrawn.secondReading(
            plan: SubscriptionPlan.max,
            back: PlansDrawn.secondResets,
            windows: [
              UsageWindow(
                vendor: AgentKind.claude,
                kind: UsageWindowKind.week,
                usedPercent: 0,
                minutes: WindowLength.week,
                readAt: PlansDrawn.readAt,
              ),
            ],
          ),
        ]),
      );

      await showDesktop(tester, backend);

      expect(barWords(tester).sublist(0, 2), ['30%', '1d 12h']);
    },
  );

  testWidgets(
    'Given Main on Ultra with 46% of its week left, and Second on Max out of its week for 1m 20s more with no reading of it, '
    'when the window opens and 21 seconds pass with no new reading, '
    "then the status bar's Claude counts Second's return down to 1m.",
    (tester) async {
      final backend = FakeBackend(
        machine: PlansDrawn.machineWith([
          PlansDrawn.mainWith(weekUsed: 54),
          PlansDrawn.secondReading(
            plan: SubscriptionPlan.max,
            back: PlansDrawn.now.add(const Duration(minutes: 1, seconds: 20)),
            windows: const [],
          ),
        ]),
      );

      await showDesktop(tester, backend);
      await tester.pump(const Duration(seconds: 21));

      expect(barWords(tester).sublist(0, 2), ['30%', '1m']);
    },
  );

  group(
    'Given Main on Ultra with 46% of its week left, and Second on Max out of its week for 95 seconds more, its week read all used and resetting in 50 seconds, as a limit it met keeps it out past its reading\'s reset,',
    () {
      late FakeBackend backend;

      setUp(() {
        backend = FakeBackend(
          machine: PlansDrawn.machineWith([
            PlansDrawn.mainWith(weekUsed: 54),
            PlansDrawn.secondReading(
              plan: SubscriptionPlan.max,
              back: PlansDrawn.now.add(const Duration(seconds: 95)),
              windows: [
                PlansDrawn.window(
                  UsageWindowKind.week,
                  100,
                  PlansDrawn.now.add(const Duration(seconds: 50)),
                ),
              ],
            ),
          ]),
        );
      });

      testWidgets(
        'when the window opens, '
        "then the status bar's Claude counts down to Second's return in 2m, as Providers says it.",
        (tester) async {
          await showDesktop(tester, backend);

          expect(barWords(tester).sublist(0, 2), ['30%', '2m']);
        },
      );

      testWidgets(
        "when you rest the pointer on the status bar's Claude, "
        "then its tip says Second's week resets at its return, 14:32, then Main's Mon 12:31.",
        (tester) async {
          await showDesktop(tester, backend);

          await restOn(tester, barFigure(claudeMark));

          expect(
            tipSays(
              barFigure(claudeMark),
              "Claude, 2 subscriptions: 30% of the week left in all · Second's resets 14:32, Main's Mon 12:31 · Shift+click: all providers",
            ),
            findsOneWidget,
          );
        },
      );
    },
  );

  group(
    "Given the providers page's subscriptions after the move, Second on Max, and the server holding its answer to the first plan set on Second's row,",
    () {
      late HoldsFirstPlan backend;

      setUp(() {
        backend = HoldsFirstPlan(machine: PlansDrawn.machineWith());
      });

      testWidgets(
        "when you click Claude, its head and Second's plan, and pick Ultra, "
        "then Second's chip reads Ultra before the server answers.",
        (tester) async {
          await showDesktop(tester, backend);
          await openProvidersPanel(tester, claudeMark);
          await tapInProviders(tester, claudeHead);
          await tapInProviders(tester, planChip);

          await tapInProviders(tester, inPlanMenu(find.text('Ultra')));

          final words = providersWords(tester);
          expect(words[words.indexOf('Second') + 1], 'Ultra');
        },
      );

      testWidgets(
        "when you pick Ultra on Second's row, then Max, and the server answers, "
        "then Second's chip reads Max, the plan you picked last.",
        (tester) async {
          await showDesktop(tester, backend);
          await openProvidersPanel(tester, claudeMark);
          await tapInProviders(tester, claudeHead);
          await tapInProviders(tester, planChip);
          await tapInProviders(tester, inPlanMenu(find.text('Ultra')));

          await tapInProviders(tester, planChip);
          await tapInProviders(tester, inPlanMenu(find.text('Max')));
          backend.answerFirst();
          await deliver(tester);

          final words = providersWords(tester);
          expect(words[words.indexOf('Second') + 1], 'Max');
        },
      );
    },
  );

  group(
    "Given the providers page's subscriptions after the move, Second on Max, and the server answering a plan set before its next reading tells it,",
    () {
      late TellsPlansLater backend;

      setUp(() {
        backend = TellsPlansLater(machine: PlansDrawn.machineWith());
      });

      testWidgets("when you pick Ultra on Second's row and the server answers, "
          "then Second's chip still reads Ultra.", (tester) async {
        await showDesktop(tester, backend);
        await openProvidersPanel(tester, claudeMark);
        await tapInProviders(tester, claudeHead);
        await tapInProviders(tester, planChip);

        await tapInProviders(tester, inPlanMenu(find.text('Ultra')));
        await deliver(tester);

        final words = providersWords(tester);
        expect(words[words.indexOf('Second') + 1], 'Ultra');
      });

      testWidgets(
        "when you pick Ultra on Second's row, the server answers, you pick Max, and the server's readings come, "
        "then Second's chip reads Max, the plan the server set last.",
        (tester) async {
          await showDesktop(tester, backend);
          await openProvidersPanel(tester, claudeMark);
          await tapInProviders(tester, claudeHead);
          await tapInProviders(tester, planChip);
          await tapInProviders(tester, inPlanMenu(find.text('Ultra')));
          await deliver(tester);

          await tapInProviders(tester, planChip);
          await tapInProviders(tester, inPlanMenu(find.text('Max')));
          await deliver(tester);
          await backend.tellPlans();
          await deliver(tester);

          final words = providersWords(tester);
          expect(
            (words[words.indexOf('Second') + 1], backend.plansSet.last),
            ('Max', (1, SubscriptionPlan.max)),
          );
        },
      );

      testWidgets(
        "when you pick Ultra on Second's row, the server answers, and its next reading has Second on Pro, "
        "then Second's chip reads Pro.",
        (tester) async {
          await showDesktop(tester, backend);
          await openProvidersPanel(tester, claudeMark);
          await tapInProviders(tester, claudeHead);
          await tapInProviders(tester, planChip);
          await tapInProviders(tester, inPlanMenu(find.text('Ultra')));
          await deliver(tester);

          await backend.tellPlanSetElsewhere(1, SubscriptionPlan.pro);
          await deliver(tester);

          final words = providersWords(tester);
          expect(words[words.indexOf('Second') + 1], 'Pro');
        },
      );
    },
  );

  testWidgets(
    "Given the providers page's subscriptions after the move, Second on Max, and a server refusing to set a plan, "
    "when you pick Ultra on Second's row, "
    "then Second's chip reads Max again, and the refusal is reported.",
    (tester) async {
      final backend = FakeBackend(machine: PlansDrawn.machineWith())
        ..planRefusal = const Refused('no subscription 1');
      await showDesktop(tester, backend);
      await openProvidersPanel(tester, claudeMark);
      await tapInProviders(tester, claudeHead);
      await tapInProviders(tester, planChip);

      await tapInProviders(tester, inPlanMenu(find.text('Ultra')));
      final refusal = tester.takeException();

      final words = providersWords(tester);
      expect(
        (
          words[words.indexOf('Second') + 1],
          switch (refusal) {
            Refused(:final reason) => reason,
            _ => refusal,
          },
        ),
        ('Max', 'no subscription 1'),
      );
    },
  );

  group(
    "Given the providers page's subscriptions before the move: Main on Ultra, with 1% of its week left, no five hours of its own and new chats on it, and Second on Max with all its five hours and 97% of its week left,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = FakeBackend(
          machine: PlansDrawn.machineWith(PlansDrawn.before),
        );
      });

      testWidgets(
        'when you click Claude, '
        "then Claude's one row reads no 5 hours, Main's week left without them, and the week 33% left in all, resetting in 1d 12h, Second's, and Fable's 99%, Main's all left beside Second's week's 97% as its part, as it reports no Fable week of its own (A378), resetting in 2d 22h, Main's.",
        (tester) async {
          await showDesktop(tester, backend);

          await openProvidersPanel(tester, claudeMark);

          expect(wordsOfVendor(tester, 'Claude'), [
            'Claude',
            '2 subscriptions · read 2 min ago',
            'Week',
            '33% left',
            'resets in 1d 12h',
            'Fable · week',
            '99% left',
            'resets in 2d 22h',
            'Main · 8 chats',
            'Second · no chats',
          ]);
        },
      );

      testWidgets(
        'when the window opens, '
        "then the status bar's Claude reads the week's 33% in all with Second's 1d 12h, then Fable's 99% after a dot, Second's part its week's room (A378), with no 5 hours.",
        (tester) async {
          await showDesktop(tester, backend);

          expect(barWords(tester).sublist(0, 6), [
            '33%',
            '1d 12h',
            '·',
            '99%',
            'Fable · week',
            '68%',
          ]);
        },
      );
    },
  );

  group(
    "Given Main and Second as after the move, Second read 11 minutes ago,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = FakeBackend(
          machine: PlansDrawn.machineWith([
            PlansDrawn.mainWith(weekUsed: 100, out: true),
            PlansDrawn.secondWith(
              hoursUsed: 9,
              weekUsed: 1,
              readAt: PlansDrawn.now.subtract(const Duration(minutes: 11)),
            ),
          ]),
        );
      });

      testWidgets('when you click Claude and its head, '
          "then Second's head says it was read 11 min ago.", (tester) async {
        await showDesktop(tester, backend);
        await openProvidersPanel(tester, claudeMark);

        await tapInProviders(tester, claudeHead);

        expect(providersWords(tester), contains('read 11 min ago'));
      });
    },
  );

  testWidgets(
    "Given Main and Second as after the move, Second read 9 minutes and 50 seconds ago, "
    "when you click Claude and its head, and 15 seconds pass, "
    "then Second's head says it was read 10 min ago.",
    (tester) async {
      final backend = FakeBackend(
        machine: PlansDrawn.machineWith([
          PlansDrawn.mainWith(weekUsed: 100, out: true),
          PlansDrawn.secondWith(
            hoursUsed: 9,
            weekUsed: 1,
            readAt: PlansDrawn.now.subtract(
              const Duration(minutes: 9, seconds: 50),
            ),
          ),
        ]),
      );
      await showDesktop(tester, backend);
      await openProvidersPanel(tester, claudeMark);
      await tapInProviders(tester, claudeHead);

      await tester.pump(const Duration(seconds: 15));

      expect(providersWords(tester), contains('read 10 min ago'));
    },
  );

  testWidgets(
    "Given design page 24's providers, Claude read 2 minutes and 50 seconds ago, "
    'when you click Claude, and 15 seconds pass, '
    "then Claude's head says it was read 3 min ago.",
    (tester) async {
      final backend = FakeBackend(
        machine: ProvidersDrawn.machine.copyWith(
          providers: [
            ProviderReading(
              vendor: AgentKind.claude,
              readAt: ProvidersDrawn.now.subtract(
                const Duration(minutes: 2, seconds: 50),
              ),
            ),
            ProviderReading(
              vendor: AgentKind.codex,
              readAt: ProvidersDrawn.codexReadAt,
              resetsLeft: 2,
            ),
          ],
        ),
      );
      await showDesktop(tester, backend);
      await openProvidersPanel(tester, claudeMark);

      await tester.pump(const Duration(seconds: 15));

      expect(wordsOfVendor(tester, 'Claude'), contains('read 3 min ago'));
    },
  );

  testWidgets(
    'Given this device keeping Fable hidden from the status bar, and the providers page\'s subscriptions after the move, '
    'when the window opens, '
    "then the status bar's Claude reads its week and its 5 hours, with no Fable.",
    (tester) async {
      final backend = FakeBackend(machine: PlansDrawn.machineWith());

      await showDesktop(
        tester,
        backend,
        overrides: [
          barWindowsHiddenAtStartProvider.overrideWithValue({
            (AgentKind.claude, 'Fable'),
          }),
        ],
      );

      expect(barWords(tester).sublist(0, 6), [
        '33%',
        '1d 12h',
        '·',
        '91%',
        '5 h',
        '68%',
      ]);
    },
  );

  group('Given Claude with Main alone, as design page 24 draws it,', () {
    late FakeBackend backend;

    setUp(() {
      backend = FakeBackend(machine: ProvidersDrawn.machine);
    });

    testWidgets('when you click Claude and Add a subscription, '
        'then no plan stands picked.', (tester) async {
      await showDesktop(tester, backend);
      await openProvidersPanel(tester, claudeMark);

      await tapInProviders(tester, addSubscriptionButton);

      expect(inAdding(find.byType(TabMark)), findsNothing);
    });

    testWidgets('when you type Second and its token in Add a subscription, '
        'then Add stays off, with no plan picked.', (tester) async {
      await showDesktop(tester, backend);
      await openProvidersPanel(tester, claudeMark);
      await tapInProviders(tester, addSubscriptionButton);

      await typeSubscription(
        tester,
        name: 'Second',
        token: 'sk-ant-oat01-probe',
      );

      expect(tester.widget<Button>(addButton).onPressed, isNull);
    });

    testWidgets(
      'when you type Second and its token in Add a subscription and pick Pro, '
      'then Add is on.',
      (tester) async {
        await showDesktop(tester, backend);
        await openProvidersPanel(tester, claudeMark);
        await tapInProviders(tester, addSubscriptionButton);
        await typeSubscription(
          tester,
          name: 'Second',
          token: 'sk-ant-oat01-probe',
        );

        await tapInProviders(tester, inAdding(find.text('Pro')));

        expect(tester.widget<Button>(addButton).onPressed, isNotNull);
      },
    );

    testWidgets("when you rest the pointer on Claude's + in Providers, "
        'then its tip says Add a subscription.', (tester) async {
      await showDesktop(tester, backend);
      await openProvidersPanel(tester, claudeMark);

      await restOn(tester, addSubscriptionButton);

      expect(
        tipSays(addSubscriptionButton, 'Add a subscription'),
        findsOneWidget,
      );
    });
  });

  group(
    "Given Codex's week all left, as just after a reset, its account holding 2 resets,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = FakeBackend(machine: codexAllLeft());
      });

      testWidgets('when you click Codex, '
          'then Reset now is off.', (tester) async {
        await showDesktop(tester, backend);

        await openProvidersPanel(tester, codexMark);

        expect(
          tester
              .widget<Button>(inProvidersPanel(buttonSaying('Reset now')))
              .onPressed,
          isNull,
        );
      });

      testWidgets(
        'when you click Codex, '
        'then a screen reader hears Reset now, off, with Nothing to reset (A629).',
        (tester) async {
          final semantics = tester.ensureSemantics();
          await showDesktop(tester, backend);

          await openProvidersPanel(tester, codexMark);

          expect(heardOf(tester, inProvidersPanel(find.text('Reset now'))), (
            name: 'Reset now',
            tip: 'Nothing to reset',
            off: true,
          ));
          semantics.dispose();
        },
      );

      testWidgets('when you click Codex and rest the pointer on Reset now, '
          'then its tip says Nothing to reset.', (tester) async {
        await showDesktop(tester, backend);
        await openProvidersPanel(tester, codexMark);
        final resetNow = inProvidersPanel(buttonSaying('Reset now'));

        await restOn(tester, resetNow);

        expect(tipSays(resetNow, 'Nothing to reset'), findsOneWidget);
      });
    },
  );

  testWidgets(
    "Given design page 24's providers, Codex with 68% of its week left, and Reset now's confirm open on the desktop, "
    'when a reading shows every Codex window 100% left, '
    "then a screen reader hears the confirm's Reset now, off, with Nothing to reset (A629).",
    (tester) async {
      final semantics = tester.ensureSemantics();
      final backend = FakeBackend(machine: ProvidersDrawn.machine);
      await showDesktop(tester, backend);
      await openProvidersPanel(tester, codexMark);
      await tapInProviders(tester, inProvidersPanel(buttonSaying('Reset now')));

      await tellMachine(tester, backend, codexAllLeft());

      expect(
        heardOf(
          tester,
          find.descendant(
            of: find.byType(ResetSheet),
            matching: find.text('Reset now'),
          ),
        ),
        (name: 'Reset now', tip: 'Nothing to reset', off: true),
      );
      semantics.dispose();
    },
  );

  testWidgets(
    "Given design page 24's providers, Codex with 68% of its week left, and Reset now's confirm open, "
    'when a reading shows every Codex window 100% left, '
    "then the confirm's Reset now is off.",
    (tester) async {
      final backend = FakeBackend(machine: ProvidersDrawn.machine);
      await showDesktop(tester, backend);
      await openProvidersPanel(tester, codexMark);
      await tapInProviders(tester, inProvidersPanel(buttonSaying('Reset now')));

      await tellMachine(tester, backend, codexAllLeft());

      expect(
        tester
            .widget<Button>(
              find.descendant(
                of: find.byType(ResetSheet),
                matching: buttonSaying('Reset now'),
              ),
            )
            .onPressed,
        isNull,
      );
    },
  );

  group(
    "Given the providers page's subscriptions after the move, Second on Max, and the connection dropping under each plan set before the server gets it,",
    () {
      late LosesPlans backend;

      setUp(() {
        backend = LosesPlans(machine: PlansDrawn.machineWith());
      });

      Future<void> pickUltra(WidgetTester tester) async {
        await showDesktop(tester, backend);
        await openProvidersPanel(tester, claudeMark);
        await tapInProviders(tester, claudeHead);
        await tapInProviders(tester, planChip);
        await tapInProviders(tester, inPlanMenu(find.text('Ultra')));
      }

      testWidgets(
        "when you pick Ultra on Second's row, "
        "then Second's chip reads Ultra until the machine's next reading, the dropped connection reported.",
        (tester) async {
          await pickUltra(tester);
          final reported = tester.takeException();

          final words = providersWords(tester);
          expect(
            (chip: words[words.indexOf('Second') + 1], reported: '$reported'),
            (chip: 'Ultra', reported: 'Bad state: Connection closed'),
          );
        },
      );

      testWidgets(
        "when you pick Ultra on Second's row and the machine's next reading comes, "
        "then Second's chip reads Max again, the plan the server has, the dropped connection reported (A426).",
        (tester) async {
          await pickUltra(tester);
          final reported = tester.takeException();

          backend.readAgain();
          await deliver(tester);

          final words = providersWords(tester);
          expect(
            (chip: words[words.indexOf('Second') + 1], reported: '$reported'),
            (chip: 'Max', reported: 'Bad state: Connection closed'),
          );
        },
      );
    },
  );
}
