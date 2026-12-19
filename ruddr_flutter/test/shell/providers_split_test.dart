import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/machine.dart';
import 'package:ruddr_flutter/src/shell/providers_panel.dart'
    show AddSubscription;
import 'package:ruddr_flutter/src/theme/motion.dart';
import 'package:ruddr_flutter/src/theme/palette.dart';
import 'package:ruddr_flutter/src/widgets/glide_size.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';

import '../support/agents.dart' show grok, withGrok;
import '../support/builds.dart';
import '../support/captures.dart' show paintWindow;
import '../support/keys.dart';
import '../support/machine.dart';
import '../support/machine_fixtures.dart';
import '../support/motion.dart';
import '../support/system.dart';
import '../support/threads.dart' show restOn;

// Each provider's figure on the status bar opens Providers with its agent
// alone, another figure's click swapping it in place, and Shift+click on
// any opens them all, every figure lit as one ground (providers-split/p1 A;
// subscriptions.md, *A panel per provider*; page 75, split.html v3).

/// Claude, Codex, Antigravity and Grok, each with its windows read, in the
/// registry's order.
FakeBackend fourProviders() =>
    FakeBackend(machine: UsageDrawn.withGrok, described: withGrok);

final grokMark = agentMarkOf(grok);

/// A window where every one of the four agents' figures stands whole on the
/// bar; one where Grok's folds behind Providers' button; and one where
/// Antigravity's folds too (L365).
const wholeBar = Size(1920, 1080);
const grokFolded = Size(1480, 800);
const twoFolded = Size(1280, 800);

/// The agents Providers shows, by name, from its top.
String agentsInProviders(WidgetTester tester) {
  final names = [
    for (final name in ['Claude', 'Codex', 'Antigravity', 'Grok'])
      if (inProvidersPanel(find.text(name)).evaluate().isNotEmpty) name,
  ];
  double top(String name) =>
      tester.getRect(inProvidersPanel(find.text(name)).first).top;
  return (names..sort((a, b) => top(a).compareTo(top(b)))).join(', ');
}

/// What draws Providers' rows, from [agent]'s head on: the glide nearest
/// around its head, which glides them as another figure swaps them.
Finder providersRowsFrom(String agent) => find
    .ancestor(
      of: inProvidersPanel(find.text(agent)),
      matching: find.byType(GlideSize),
    )
    .first;

/// Whether any of what [finder] finds is drawn, through the fades around
/// it: none for nothing found.
bool drawnAnywhere(WidgetTester tester, Finder finder) => [
  for (final (index, _) in finder.evaluate().indexed)
    drawnOpacityOf(tester, finder.at(index)),
].any((opacity) => opacity > 0);

/// What stands lit on the status bar ([litOnBar]), by name: each agent's
/// figure, and ✳, Providers' button.
String litNames(WidgetTester tester) => [
  for (final glyph in litOnBar(tester))
    if (glyph == claudeMark)
      'Claude'
    else if (glyph == codexMark)
      'Codex'
    else if (glyph == antigravityMark)
      'Antigravity'
    else if (glyph == grokMark)
      'Grok'
    else if (glyph == Glyphs.limit)
      '✳'
    else
      '$glyph',
].join(', ');

/// How far the one ground under every agent's figure stands lit, from 0
/// to 1, as Shift+click lights them (split.html's `.q-prov.lit`).
double allLit(WidgetTester tester) {
  final raised = Palette.of(tester.element(statusBar)).hoverRaised;
  bool ground(Widget widget) =>
      widget is DecoratedBox &&
      widget.decoration is BoxDecoration &&
      (widget.decoration as BoxDecoration).color?.withValues(alpha: 1) ==
          raised.withValues(alpha: 1);
  Set<Element> under(GlyphData figure) => find
      .ancestor(of: barFigure(figure), matching: find.byWidgetPredicate(ground))
      .evaluate()
      .toSet();
  final both = under(claudeMark).intersection(under(grokMark)).single;
  final colour =
      ((both.widget as DecoratedBox).decoration as BoxDecoration).color!;
  return colour.a / raised.a;
}

void main() {
  group('Given the four providers on the status bar, each whole,', () {
    late FakeBackend backend;

    setUp(() {
      backend = fourProviders();
    });

    testWidgets(
      "when Codex's figure is clicked, "
      "then Providers stands over the bar's left end with Codex's rows alone, its figure lit (providers-split/p1 A).",
      (tester) async {
        await showDesktop(tester, backend, window: wholeBar);

        await openProvidersPanel(tester, codexMark);

        expect(
          (
            agents: agentsInProviders(tester),
            left: tester.getRect(providersPanel).left,
            lit: litNames(tester),
          ),
          (agents: 'Codex', left: tester.getRect(statusBar).left, lit: 'Codex'),
        );
      },
    );

    testWidgets("when Codex's figure is clicked twice, "
        'then Providers closes, no figure lit (providers-split/p1 A).', (
      tester,
    ) async {
      await showDesktop(tester, backend, window: wholeBar);
      await openProvidersPanel(tester, codexMark);
      final open = tester.any(providersPanel);

      await openProvidersPanel(tester, codexMark);

      expect(
        (open: open, now: tester.any(providersPanel), lit: litNames(tester)),
        (open: true, now: false, lit: ''),
      );
    });

    testWidgets(
      "when the pointer rests on Codex's figure, "
      'then its tip ends with Shift+click: all providers (providers-split/p1 A).',
      (tester) async {
        await showDesktop(tester, backend, window: wholeBar);

        await restOn(tester, barFigure(codexMark));

        expect(
          tipSays(
            barFigure(codexMark),
            'Codex: 68% of the week left, resets in 6 days 7 hours · '
            'Shift+click: all providers',
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      "when Claude's figure is Shift+clicked, "
      "then Providers shows every agent in the bar's order, every figure lit (providers-split/p1 A).",
      (tester) async {
        await showDesktop(tester, backend, window: wholeBar);

        await shiftClickProviders(tester, claudeMark);

        expect(
          (agents: agentsInProviders(tester), lit: litNames(tester)),
          (
            agents: 'Claude, Codex, Antigravity, Grok',
            lit: 'Claude, Codex, Antigravity, Grok',
          ),
        );
      },
    );

    testWidgets(
      "when Claude's figure is Shift+clicked and half a change of state passes, "
      'then the one ground under every figure is drawn partly, as it fades in (motion.md).',
      (tester) async {
        await showDesktop(tester, backend, window: wholeBar);
        final before = allLit(tester);

        await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
        await tester.tap(onBar(barFigure(claudeMark)));
        await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
        await tester.pump();
        await tester.pump(midMotion);

        expect(before, 0.0);
        expect(allLit(tester), allOf(greaterThan(0), lessThan(1)));
      },
    );
  });

  testWidgets(
    "Given the four providers, Claude's Providers open, "
    "when Codex's figure is clicked, "
    "then Providers swaps to Codex's rows alone, Codex's figure lit and Claude's no longer (providers-split/p1 A).",
    (tester) async {
      await showDesktop(tester, fourProviders(), window: wholeBar);
      await openProvidersPanel(tester, claudeMark);

      await openProvidersPanel(tester, codexMark);

      expect(
        (agents: agentsInProviders(tester), lit: litNames(tester)),
        (agents: 'Codex', lit: 'Codex'),
      );
    },
  );

  testWidgets(
    "Given the four providers, Codex's Providers opened alone and closed, then Claude's open, "
    "when Codex's figure is clicked and a short motion passes, "
    "then the same panel shows Codex's rows at once and its height steps toward Codex's at each frame from Claude's, its foot on the bar in every frame (providers-split/p1 A; motion.md).",
    (tester) async {
      await showDesktop(tester, fourProviders(), window: wholeBar);
      await openProvidersPanel(tester, codexMark);
      final codexAlone = tester.getRect(providersPanel).height;
      await openProvidersPanel(tester, codexMark);
      await openProvidersPanel(tester, claudeMark);
      final claudeAlone = tester.getRect(providersPanel);
      final panel = tester.element(providersPanel);

      await tester.tap(onBar(barFigure(codexMark)));
      await tester.pump();
      final agents = agentsInProviders(tester);
      final frames = [
        tester.getRect(providersPanel),
        ...await eachFrame(
          tester,
          Motion.full.short,
          () => tester.getRect(providersPanel),
        ),
      ];

      expect(
        (
          differ: codexAlone != claudeAlone.height,
          same: identical(tester.element(providersPanel), panel),
          agents: agents,
          feet: {
            for (final frame in frames) frame.bottom.toStringAsFixed(1),
          }.join(' '),
        ),
        (
          differ: true,
          same: true,
          agents: 'Codex',
          feet: claudeAlone.bottom.toStringAsFixed(1),
        ),
      );
      expect(frames.first.height, claudeAlone.height);
      expect([
        for (final frame in frames) frame.height,
      ], stepsEachFrameTo(codexAlone));
    },
  );

  testWidgets(
    "Given reduced motion, the four providers, Codex's Providers opened alone and closed, then Claude's open, "
    "when Codex's figure is clicked, "
    "then the next frame shows Codex's rows at Codex's height, nothing moving (providers-split/p1 A; motion.md).",
    (tester) async {
      setReducedMotion(tester);
      await showDesktop(tester, fourProviders(), window: wholeBar);
      await openProvidersPanel(tester, codexMark);
      final codexAlone = tester.getRect(providersPanel);
      await openProvidersPanel(tester, codexMark);
      await openProvidersPanel(tester, claudeMark);
      final claudeAlone = tester.getRect(providersPanel).height;

      await tester.tap(onBar(barFigure(codexMark)));
      await tester.pump();

      expect(
        (
          differ: claudeAlone != codexAlone.height,
          agents: agentsInProviders(tester),
          rect: tester.getRect(providersPanel),
          moving: moving(tester),
        ),
        (differ: true, agents: 'Codex', rect: codexAlone, moving: false),
      );
    },
  );

  testWidgets("Given the four providers, Claude's Providers open, "
      "when Grok's month is read again at 41% used, "
      "then nothing in Claude's rows builds again (providers-split/p1 A).", (
    tester,
  ) async {
    final backend = fourProviders();
    await showDesktop(tester, backend, window: wholeBar);
    await openProvidersPanel(tester, claudeMark);

    final work = await workUnder(providersRowsFrom('Claude'), () async {
      backend.machine = UsageDrawn.withGrok.copyWith(
        remaining: [
          ...UsageDrawn.machine.remaining,
          UsageWindow(
            vendor: UsageDrawn.grok,
            kind: UsageWindowKind.other,
            usedPercent: 41,
            resetsAt: UsageDrawn.monthEnds,
            minutes: UsageDrawn.month,
            readAt: UsageDrawn.grokReadAt,
          ),
        ],
      );
      await tester.pump();
      await tester.pump();
    });

    expect(work.built, 0);
  });

  testWidgets(
    "Given the four providers, Claude's Providers open with its Add a subscription in the panel's place, "
    "when Codex's figure is clicked and, once the panel's height has glided to Codex's, the pointer goes onto its week's row, "
    "then the row, lit, shows its ground past its words on both sides as over them (providers-split/p1 A; A354).",
    (tester) async {
      await showDesktop(tester, fourProviders(), window: wholeBar);
      await openProvidersPanel(tester, claudeMark);
      await tapInProviders(tester, addSubscriptionButton);
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      addTearDown(mouse.removePointer);
      await mouse.addPointer(location: Offset.zero);

      await tester.tap(onBar(barFigure(codexMark)));
      // The swap's first frame, then the glide of the panel's height; then
      // the pointer onto the week's row, the frame its ground starts to
      // light in, and a moment of it, inside the fade the swap skips.
      await tester.pump();
      await tester.pump(Motion.full.short);
      await mouse.moveTo(tester.getCenter(windowName('Week')));
      await tester.pump();
      await tester.pump((Motion.full.medium - Motion.full.short) ~/ 2);
      final painted = await paintWindow(tester);

      final week = windowName('Week');
      final ground = tester.getRect(groundUnder(tester, week));
      final over = groundOver(painted, ground, words: tester.getRect(week));
      expect(
        pastEdgesOf(
          painted,
          ground: ground,
          view: tester.getRect(providersView),
        ),
        (start: over, end: over, top: null, bottom: null),
      );
    },
  );

  group(
    "Given the four providers, Claude's Providers open with its Add a subscription in the panel's place,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = fourProviders();
      });

      testWidgets(
        "when Codex's figure is clicked, "
        "then the same panel shows Codex's rows alone in the form's place, Codex's figure lit (providers-split/p1 A).",
        (tester) async {
          await showDesktop(tester, backend, window: wholeBar);
          await openProvidersPanel(tester, claudeMark);
          await tapInProviders(tester, addSubscriptionButton);
          final adding = tester.any(find.byType(AddSubscription));
          final panel = tester.element(providersPanel);

          await openProvidersPanel(tester, codexMark);

          expect(
            (
              adding: adding,
              same: identical(tester.element(providersPanel), panel),
              form: tester.any(find.byType(AddSubscription)),
              agents: agentsInProviders(tester),
              lit: litNames(tester),
            ),
            (
              adding: true,
              same: true,
              form: false,
              agents: 'Codex',
              lit: 'Codex',
            ),
          );
        },
      );

      testWidgets(
        "when Codex's figure is clicked, "
        "then the next frame draws Codex's rows whole in the form's place, the form gone (providers-split/p1 A).",
        (tester) async {
          await showDesktop(tester, backend, window: wholeBar);
          await openProvidersPanel(tester, claudeMark);
          await tapInProviders(tester, addSubscriptionButton);
          final form = drawnOpacityOf(tester, find.byType(AddSubscription));

          await tester.tap(onBar(barFigure(codexMark)));
          await tester.pump();

          expect(
            (
              form: form,
              codex: drawnOpacityOf(
                tester,
                inProvidersPanel(find.text('Codex')),
              ),
              formNow: drawnAnywhere(tester, find.byType(AddSubscription)),
            ),
            (form: 1.0, codex: 1.0, formNow: false),
          );
        },
      );

      testWidgets(
        "when Codex's figure is Shift+clicked, "
        "then the next frame draws every agent's rows whole in the form's place, the form gone (providers-split/p1 A).",
        (tester) async {
          await showDesktop(tester, backend, window: wholeBar);
          await openProvidersPanel(tester, claudeMark);
          await tapInProviders(tester, addSubscriptionButton);
          final form = drawnOpacityOf(tester, find.byType(AddSubscription));

          await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
          await tester.tap(onBar(barFigure(codexMark)));
          await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
          await tester.pump();

          expect(
            (
              form: form,
              claude: drawnOpacityOf(
                tester,
                inProvidersPanel(find.text('Claude')),
              ),
              grok: drawnOpacityOf(tester, inProvidersPanel(find.text('Grok'))),
              formNow: drawnAnywhere(tester, find.byType(AddSubscription)),
            ),
            (form: 1.0, claude: 1.0, grok: 1.0, formNow: false),
          );
        },
      );

      testWidgets(
        "when Codex's figure is Shift+clicked, "
        "then the same panel shows every agent's rows in the form's place, every figure lit (providers-split/p1 A).",
        (tester) async {
          await showDesktop(tester, backend, window: wholeBar);
          await openProvidersPanel(tester, claudeMark);
          await tapInProviders(tester, addSubscriptionButton);
          final adding = tester.any(find.byType(AddSubscription));
          final panel = tester.element(providersPanel);

          await shiftClickProviders(tester, codexMark);

          expect(
            (
              adding: adding,
              same: identical(tester.element(providersPanel), panel),
              form: tester.any(find.byType(AddSubscription)),
              agents: agentsInProviders(tester),
              lit: litNames(tester),
            ),
            (
              adding: true,
              same: true,
              form: false,
              agents: 'Claude, Codex, Antigravity, Grok',
              lit: 'Claude, Codex, Antigravity, Grok',
            ),
          );
        },
      );
    },
  );

  group(
    "Given the four providers on the status bar, each whole, every agent's Providers open from Shift+click on Claude's figure,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = fourProviders();
      });

      testWidgets(
        "when Grok's figure is clicked, "
        "then Providers keeps Grok's rows alone, Grok's figure lit (providers-split/p1 A).",
        (tester) async {
          await showDesktop(tester, backend, window: wholeBar);
          await shiftClickProviders(tester, claudeMark);

          await openProvidersPanel(tester, grokMark);

          expect(
            (agents: agentsInProviders(tester), lit: litNames(tester)),
            (agents: 'Grok', lit: 'Grok'),
          );
        },
      );

      testWidgets("when Codex's figure is Shift+clicked, "
          'then Providers closes, no figure lit (providers-split/p1 A).', (
        tester,
      ) async {
        await showDesktop(tester, backend, window: wholeBar);
        await shiftClickProviders(tester, claudeMark);
        final open = tester.any(providersPanel);

        await shiftClickProviders(tester, codexMark);

        expect(
          (open: open, now: tester.any(providersPanel), lit: litNames(tester)),
          (open: true, now: false, lit: ''),
        );
      });
    },
  );

  testWidgets(
    "Given the four providers, Grok's figure folded behind Providers' button for room, "
    "when Providers' button is clicked, "
    "then Providers shows Grok's rows alone, the button lit (providers-split/p1 A).",
    (tester) async {
      await showDesktop(tester, fourProviders(), window: grokFolded);
      await settle(tester);

      await openMachinePanel(tester, barFigure(Glyphs.limit));

      expect(
        (agents: agentsInProviders(tester), lit: litNames(tester)),
        (agents: 'Grok', lit: '✳'),
      );
    },
  );

  testWidgets(
    "Given the four providers, Antigravity's and Grok's figures folded behind Providers' button for room, "
    "when Providers' button is clicked, "
    "then Providers shows Antigravity's rows and Grok's under them, the button lit (providers-split/p1 A).",
    (tester) async {
      await showDesktop(tester, fourProviders(), window: twoFolded);
      await settle(tester);

      await openMachinePanel(tester, barFigure(Glyphs.limit));

      expect(
        (agents: agentsInProviders(tester), lit: litNames(tester)),
        (agents: 'Antigravity, Grok', lit: '✳'),
      );
    },
  );

  testWidgets(
    "Given the four providers, Antigravity's and Grok's figures folded behind Providers' button for room, "
    "when Claude's figure is Shift+clicked, "
    "then Providers shows every agent in the bar's order, Claude's and Codex's figures and Providers' button lit (providers-split/p1 A).",
    (tester) async {
      await showDesktop(tester, fourProviders(), window: twoFolded);
      await settle(tester);

      await shiftClickProviders(tester, claudeMark);

      expect(
        (agents: agentsInProviders(tester), lit: litNames(tester)),
        (agents: 'Claude, Codex, Antigravity, Grok', lit: 'Claude, Codex, ✳'),
      );
    },
  );

  group("Given the four providers, Codex's Providers open,", () {
    late FakeBackend backend;

    setUp(() {
      backend = fourProviders();
    });

    testWidgets('when Escape is pressed, '
        'then Providers closes, no figure lit (panels/p1 A).', (tester) async {
      await showDesktop(tester, backend, window: wholeBar);
      await openProvidersPanel(tester, codexMark);
      final open = tester.any(providersPanel);

      await pressKey(tester, LogicalKeyboardKey.escape);
      await tester.pump();
      await tester.pump(motionLimit);
      await tester.pump();

      expect(
        (open: open, now: tester.any(providersPanel), lit: litNames(tester)),
        (open: true, now: false, lit: ''),
      );
    });

    testWidgets("when its ✕ is clicked, "
        'then Providers closes, no figure lit (panels/p1 A).', (tester) async {
      await showDesktop(tester, backend, window: wholeBar);
      await openProvidersPanel(tester, codexMark);
      final open = tester.any(providersPanel);

      await tapInProviders(tester, iconInProviders('Close'));

      expect(
        (open: open, now: tester.any(providersPanel), lit: litNames(tester)),
        (open: true, now: false, lit: ''),
      );
    });

    testWidgets("when the window's middle is clicked, outside it, "
        'then Providers closes, no figure lit (panels/p1 A).', (tester) async {
      await showDesktop(tester, backend, window: wholeBar);
      await openProvidersPanel(tester, codexMark);
      final open = tester.any(providersPanel);

      await tester.tapAt(wholeBar.center(Offset.zero));
      await tester.pump();
      await tester.pump(motionLimit);
      await tester.pump();

      expect(
        (open: open, now: tester.any(providersPanel), lit: litNames(tester)),
        (open: true, now: false, lit: ''),
      );
    });
  });

  testWidgets(
    'Given the four providers on the phone, '
    "when the providers' half of Home's foot is tapped, "
    "then one sheet shows every agent in the registry's order (providers-split/p1 A).",
    (tester) async {
      await showPhone(tester, fourProviders());

      await openProvidersSheet(tester);

      expect(
        (
          sheets: providersPanel.evaluate().length,
          agents: agentsInProviders(tester),
        ),
        (sheets: 1, agents: 'Claude, Codex, Antigravity, Grok'),
      );
    },
  );
}
