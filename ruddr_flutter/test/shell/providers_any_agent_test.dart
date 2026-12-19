import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/semantics.dart' show SemanticsAction;
import 'package:flutter/widgets.dart' show Size;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart' show AgentKind;
import 'package:ruddr_flutter/src/shell/bar_windows.dart';
import 'package:ruddr_flutter/src/widgets/buttons.dart';
import 'package:ruddr_flutter/src/widgets/fold.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';

import '../support/buttons.dart' show paletteOf;
import '../support/captures.dart' show paintWindow;
import '../support/machine.dart';
import '../support/machine_fixtures.dart';
import '../support/motion.dart';
import '../support/semantics.dart';
import '../support/system.dart';
import '../support/threads.dart' show restOn;

// Providers and the status bar for any agent (design page 28's `#usage`;
// other-agents.md, *Usage, read alike*; A192): one row for each window the
// server sends, whatever the agent, each named by its own name and its
// length, and each with its eye, which puts its figure on the status bar or
// takes it off.

/// The words Providers reads from [from], an agent's name, to its end.
List<String> wordsFrom(WidgetTester tester, String from) {
  final words = providersWords(tester);
  return words.sublist(words.indexOf(from));
}

/// The eye on the row whose name [name] finds, as it's drawn.
IconButtonGhost eyeDrawn(WidgetTester tester, Finder name) =>
    tester.widget<IconButtonGhost>(eyeOn(tester, name));

/// Providers' own button on the status bar, its icon, which stands there
/// once no agent keeps a window on it.
Finder get providersDoor => barFigure(Glyphs.limit);

/// How wide what [finder] finds on the status bar stands in its fold.
double foldedWidthOf(WidgetTester tester, Finder finder) => tester
    .getSize(find.ancestor(of: finder, matching: find.byType(Fold)).first)
    .width;

/// Each of design page 28's windows of Claude, Codex and Antigravity, by
/// its agent and its name, as their eyes keep them off the bar.
final everyWindow = {
  (AgentKind.claude, '5 h'),
  (AgentKind.claude, 'Week'),
  (AgentKind.claude, 'Fable · week'),
  (AgentKind.codex, '5 h'),
  (AgentKind.codex, 'Week'),
  (AgentKind('antigravity'), 'Auto · month'),
  (AgentKind('antigravity'), 'API · month'),
};

void main() {
  readsSemantics();

  group(
    "Given Claude, Codex and Antigravity in the registry, with design page 28's windows: Claude's 5 h, its week and Fable's, Codex's 5 h and its week, and Antigravity's Auto and API pools of a 30-day month,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = FakeBackend(
          machine: UsageDrawn.machine,
          described: FakeAgents.withAntigravity,
        );
      });

      testWidgets(
        'when you Shift+click Claude, '
        "then Providers reads each agent under its name with a row for each of its windows, each by its own name and its length: Claude's 5 h, Week and Fable · week, Codex's 5 h, Week and its resets, and Antigravity's Auto · month and API · month, each resetting Dec 1.",
        (tester) async {
          await showDesktop(tester, backend);

          await shiftClickProviders(tester, claudeMark);

          expect(providersWords(tester), [
            'Providers',
            'Claude',
            'read 2 min ago',
            '5 h',
            '82% left',
            'resets in 3h 12m',
            'Week',
            '53% left',
            'resets in 2d 20h',
            'Fable · week',
            '100% left',
            'resets in 2d 20h',
            'Codex',
            'read 1 min ago',
            '5 h',
            '64% left',
            'resets in 1h 40m',
            'Week',
            '68% left',
            'resets in 6d 7h',
            'Resets',
            '2 available',
            'Reset now',
            'Antigravity',
            'read 4 min ago',
            'Auto · month',
            '38% left',
            'resets Dec 1',
            'API · month',
            '90% left',
            'resets Dec 1',
          ]);
        },
      );

      testWidgets(
        'when the window opens, '
        "then the status bar reads every window of each agent, its week leading, or Antigravity's first pool of its month: Claude's week, its 5 h and Fable · week, Codex's week and its 5 h, and Antigravity's Auto and API · month.",
        (tester) async {
          await showDesktop(tester, backend);

          expect(barWords(tester).sublist(0, 18), [
            '53%',
            '2d 20h',
            '·',
            '82%',
            '5 h',
            '·',
            '100%',
            'Fable · week',
            '68%',
            '6d 7h',
            '·',
            '64%',
            '5 h',
            '38%',
            'Dec 1',
            '·',
            '90%',
            'API · month',
          ]);
        },
      );

      testWidgets(
        "when you rest on Claude's 5 h in Providers and click its eye, "
        "then the status bar's Claude reads its week, then Fable · week, with no 5 h.",
        (tester) async {
          await showDesktop(tester, backend);
          await openProvidersPanel(tester, claudeMark);

          await clickEye(tester, windowName('5 h', first: true));

          expect(barWords(tester).sublist(0, 6), [
            '53%',
            '2d 20h',
            '·',
            '100%',
            'Fable · week',
            '68%',
          ]);
        },
      );

      testWidgets(
        "when you click Codex, rest on its Week in Providers and click its eye, "
        "then the status bar's Codex reads its 5 h alone, its time to its reset and its name after its share.",
        (tester) async {
          // Wide enough for Antigravity beside it (L365).
          await showDesktop(tester, backend, window: const Size(1920, 1080));
          await openProvidersPanel(tester, codexMark);

          await clickEye(tester, windowName('Week', last: true));

          expect(barWords(tester).sublist(8, 12), [
            '64%',
            '1h 40m',
            '5 h',
            '38%',
          ]);
        },
      );

      testWidgets(
        "when you rest on Codex's Week in Providers, click its eye, and rest on Claude's Week, "
        "then Codex's Week keeps its eye, drawn crossed, saying it shows the window on the status bar.",
        (tester) async {
          await showDesktop(tester, backend);
          await openProvidersPanel(tester, claudeMark);
          final mouse = await clickEye(tester, windowName('Week', last: true));

          await mouse.moveTo(tester.getCenter(windowName('Week', first: true)));
          await tester.pump();
          await tester.pump(motionLimit);

          final eye = eyeDrawn(tester, windowName('Week', last: true));
          expect(
            (
              eye.glyph,
              eye.label,
              drawnOpacityOf(
                tester,
                eyeOn(tester, windowName('Week', last: true)),
              ),
            ),
            (Glyphs.eyeOff, 'Show on the status bar', 1.0),
          );
        },
      );

      testWidgets(
        "when you click Claude and rest on Fable · week's row, "
        "then Fable · week's eye is drawn, open, and Claude's Week's isn't.",
        (tester) async {
          await showDesktop(tester, backend);
          await openProvidersPanel(tester, claudeMark);

          await restOn(tester, windowName('Fable · week'));

          expect(
            (
              drawnOpacityOf(tester, eyeOn(tester, windowName('Fable · week'))),
              eyeDrawn(tester, windowName('Fable · week')).glyph,
              drawnOpacityOf(
                tester,
                eyeOn(tester, windowName('Week', first: true)),
              ),
            ),
            (1.0, Glyphs.eye, 0.0),
          );
        },
      );

      testWidgets(
        "when you click Claude and rest on Fable · week's row, "
        "then the row's ground, the raised hover's, shows under it whole, past its words on both sides, as page 66's `.wn.hv` (A354).",
        (tester) async {
          await showDesktop(tester, backend);
          await openProvidersPanel(tester, claudeMark);

          await restOn(tester, windowName('Fable · week'));
          final painted = await paintWindow(tester);

          final fable = tester.getRect(windowName('Fable · week'));
          final ground = raisedGrounds(tester).single;
          final raised = paletteOf(tester, providersPanel).hoverRaised;
          expect(
            (
              under: ground.contains(fable.center),
              past: pastEdgesOf(
                painted,
                ground: ground,
                view: tester.getRect(providersView),
              ),
            ),
            (
              under: true,
              past: (start: raised, end: raised, top: null, bottom: null),
            ),
          );
        },
      );

      testWidgets(
        "when you click Claude with a screen reader on, the pointer away from its rows, "
        "then Fable · week's eye, not drawn, offers the screen reader its click.",
        (tester) async {
          final semantics = tester.ensureSemantics();
          await showDesktop(tester, backend);

          await openProvidersPanel(tester, claudeMark);

          final eye = tester
              .getSemantics(
                find.descendant(
                  of: eyeOn(tester, windowName('Fable · week')),
                  matching: find.bySemanticsLabel('Hide from the status bar'),
                ),
              )
              .getSemanticsData();
          semantics.dispose();
          expect(eye.hasAction(SemanticsAction.tap), isTrue);
        },
      );

      testWidgets(
        "when you click Claude, the pointer comes onto Fable · week's row, and half a change of state passes, "
        "then Fable · week's eye is drawn partly, as it fades in.",
        (tester) async {
          await showDesktop(tester, backend);
          await openProvidersPanel(tester, claudeMark);
          final mouse = await tester.createGesture(
            kind: PointerDeviceKind.mouse,
          );
          addTearDown(mouse.removePointer);
          await mouse.addPointer(location: Offset.zero);

          await mouse.moveTo(tester.getCenter(windowName('Fable · week')));
          await tester.pump();
          await tester.pump(midMotion);

          expect(
            drawnOpacityOf(tester, eyeOn(tester, windowName('Fable · week'))),
            allOf(greaterThan(0), lessThan(1)),
          );
        },
      );
    },
  );

  group(
    "Given Gemini's windows beside design page 28's, an agent the registry doesn't describe,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = FakeBackend(
          machine: UsageDrawn.withGemini,
          described: FakeAgents.withAntigravity,
        );
      });

      testWidgets(
        'when you Shift+click Claude, '
        "then Providers reads its windows last, under the name of an agent it doesn't know: Gemini · 5 h, Gemini · week and Others · week.",
        (tester) async {
          await showDesktop(tester, backend);

          await shiftClickProviders(tester, claudeMark);

          expect(wordsFrom(tester, 'Agent'), [
            'Agent',
            'read 1 min ago',
            'Gemini · 5 h',
            '90% left',
            'resets in 2h 5m',
            'Gemini · week',
            '76% left',
            'resets in 4d 2h',
            'Others · week',
            '95% left',
            'resets in 4d 2h',
          ]);
        },
      );
    },
  );

  group(
    "Given Antigravity in the registry with none of its windows read, beside design page 24's Claude and Codex,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = FakeBackend(
          machine: ProvidersDrawn.machine,
          described: FakeAgents.withAntigravity,
        );
      });

      testWidgets(
        'when you Shift+click Claude, '
        'then Providers reads Antigravity last, with no reading yet and no row.',
        (tester) async {
          await showDesktop(tester, backend);

          await shiftClickProviders(tester, claudeMark);

          expect(wordsFrom(tester, 'Antigravity'), [
            'Antigravity',
            'no reading yet',
          ]);
        },
      );
    },
  );

  group(
    "Given design page 28's Claude, Codex and Antigravity with every window kept off the status bar,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = FakeBackend(
          machine: UsageDrawn.machine,
          described: FakeAgents.withAntigravity,
        );
      });

      testWidgets(
        'when the window opens, '
        "then the status bar holds Providers' own button alone, with no agent's mark.",
        (tester) async {
          await showDesktop(
            tester,
            backend,
            overrides: [
              barWindowsHiddenAtStartProvider.overrideWithValue(everyWindow),
            ],
          );
          // The registry's agents, on the bar before their windows came,
          // fold away as they come, all kept off.
          await tester.pump(motionLimit);

          expect(
            (
              door: providersDoor.evaluate().length,
              marks: [
                claudeMark,
                codexMark,
                antigravityMark,
              ].where((mark) => barFigure(mark).evaluate().isNotEmpty).length,
            ),
            (door: 1, marks: 0),
          );
        },
      );

      testWidgets(
        "when Providers' own button is clicked and Claude's Week's eye with it, "
        "then Claude's mark comes back on the status bar, its week's 53% beside it, and the button goes.",
        (tester) async {
          await showDesktop(
            tester,
            backend,
            overrides: [
              barWindowsHiddenAtStartProvider.overrideWithValue(everyWindow),
            ],
          );
          await tester.pump(motionLimit);
          await openMachinePanel(tester, providersDoor);

          await clickEye(tester, windowName('Week', first: true));

          expect(
            (
              claude: barFigure(claudeMark).evaluate().length,
              week: barText('53%').evaluate().isNotEmpty,
              door: providersDoor.evaluate().length,
            ),
            (claude: 1, week: true, door: 0),
          );
        },
      );
    },
  );

  group(
    "Given design page 28's Claude, Codex and Antigravity with every window kept off the status bar but Claude's Week,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = FakeBackend(
          machine: UsageDrawn.machine,
          described: FakeAgents.withAntigravity,
        );
      });

      testWidgets(
        "when you click Claude, rest on its Week, click its eye, and half a change of state passes, "
        "then Providers' own button stands partly grown on the status bar as Claude's mark folds away.",
        (tester) async {
          await showDesktop(
            tester,
            backend,
            overrides: [
              barWindowsHiddenAtStartProvider.overrideWithValue(
                everyWindow.difference({(AgentKind.claude, 'Week')}),
              ),
            ],
          );
          await tester.pump(motionLimit);
          await openProvidersPanel(tester, claudeMark);
          await restOn(tester, windowName('Week', first: true));

          await tester.tap(eyeOn(tester, windowName('Week', first: true)));
          await tester.pump();
          await tester.pump(midMotion);
          final growing = foldedWidthOf(tester, providersDoor);
          await tester.pump(motionLimit);
          final grown = foldedWidthOf(tester, providersDoor);

          expect(growing, inExclusiveRange(0, grown));
        },
      );
    },
  );

  group(
    "Given design page 28's Claude, Codex and Antigravity, Codex's 5 h kept off the status bar,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = FakeBackend(
          machine: UsageDrawn.machine,
          described: FakeAgents.withAntigravity,
        );
      });

      testWidgets(
        "when you click Codex, rest on Codex's Week and click its eye, "
        "then Codex's mark leaves the status bar, with none of its figures, Claude's and Antigravity's standing.",
        (tester) async {
          await showDesktop(
            tester,
            backend,
            overrides: [
              barWindowsHiddenAtStartProvider.overrideWithValue({
                (AgentKind.codex, '5 h'),
              }),
            ],
          );
          await openProvidersPanel(tester, codexMark);

          await clickEye(tester, windowName('Week', last: true));

          expect(
            (
              codex: barFigure(codexMark).evaluate().length,
              claude: barFigure(claudeMark).evaluate().length,
              antigravity: barText('API · month').evaluate().length,
            ),
            (codex: 0, claude: 1, antigravity: 1),
          );
        },
      );
    },
  );

  group(
    "Given design page 28's Claude, Codex and Antigravity, Codex's 5 h kept off the status bar, and reduced motion,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = FakeBackend(
          machine: UsageDrawn.machine,
          described: FakeAgents.withAntigravity,
        );
      });

      testWidgets(
        "when you click Codex, rest on Codex's Week and click its eye, "
        "then one frame takes Codex's mark off the status bar.",
        (tester) async {
          setReducedMotion(tester);
          await showDesktop(
            tester,
            backend,
            overrides: [
              barWindowsHiddenAtStartProvider.overrideWithValue({
                (AgentKind.codex, '5 h'),
              }),
            ],
          );
          await openProvidersPanel(tester, codexMark);
          await restOn(tester, windowName('Week', last: true));

          await tester.tap(eyeOn(tester, windowName('Week', last: true)));
          await tester.pump();

          // The panel open over the bar lays itself out from it each frame,
          // which the tester counts as motion, so the fold's end is read.
          expect(barFigure(codexMark), findsNothing);
        },
      );

      testWidgets(
        "when you click Claude and the pointer comes onto Fable · week's row, "
        "then one frame shows Fable · week's eye whole.",
        (tester) async {
          setReducedMotion(tester);
          await showDesktop(tester, backend);
          await openProvidersPanel(tester, claudeMark);
          final mouse = await tester.createGesture(
            kind: PointerDeviceKind.mouse,
          );
          addTearDown(mouse.removePointer);
          await mouse.addPointer(location: Offset.zero);

          await mouse.moveTo(tester.getCenter(windowName('Fable · week')));
          await tester.pump();

          expect(
            drawnOpacityOf(tester, eyeOn(tester, windowName('Fable · week'))),
            1.0,
          );
        },
      );
    },
  );
}
