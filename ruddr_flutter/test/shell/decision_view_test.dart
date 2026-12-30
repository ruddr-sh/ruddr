import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/shell/decision_text.dart';
import 'package:ruddr_flutter/src/shell/decision_view.dart';
import 'package:ruddr_flutter/src/widgets/written_words.dart' show WrittenPart;

import '../support/app.dart';
import '../support/decision_fixtures.dart';
import '../support/decision_panel.dart';
import '../support/diagrams.dart' show drawnDiagrams;
import '../support/motion.dart';
import '../support/pngs.dart';
import '../support/phone.dart' show setWindowSize;
import '../support/semantics.dart';
import '../support/system.dart';

/// The words of what [finder] finds in the panel, in order.
List<String?> textsIn(WidgetTester tester, Finder finder) => [
  for (final piece
      in find
          .descendant(
            of: inPanel(finder),
            matching: find.byWidgetPredicate(
              (widget) => widget is Text || widget is WrittenPart,
            ),
          )
          .evaluate())
    if (piece.widget case final Text text
        when piece.findAncestorWidgetOfExactType<WrittenPart>() == null)
      text.data
    else if (piece.widget is WrittenPart)
      [
        for (final row in tester.widgetList<Text>(
          find.descendant(
            of: find.byElementPredicate((each) => identical(each, piece)),
            matching: find.byType(Text),
          ),
        ))
          row.textSpan!.toPlainText(),
      ].join(),
];

/// What each of the panel's commits' rows says, top to bottom: its short
/// sha, its subject and its day, those it has.
List<String> commitsOf(WidgetTester tester) => [
  for (final sha in inPanel(
    find.textContaining(RegExp(r'^[0-9a-f]{7}$')),
  ).evaluate())
    [
      for (final text in tester.widgetList<Text>(
        find.descendant(
          of: find
              .ancestor(
                of: find.byElementPredicate((element) => element == sha),
                matching: find.byType(Row),
              )
              .first,
          matching: find.byType(Text),
        ),
      ))
        if (text.data case final words? when words.isNotEmpty) words,
    ].join(' | '),
];

/// The capture the panel shows by its option and the bar's choice, as
/// `A, desktop, 2560, light`.
Finder captureOf(String label) => inPanel(find.bySemanticsLabel(label));

/// The image of the capture named [name], as the panel draws it.
Finder imageOf(String name) => inPanel(
  find.byWidgetPredicate(
    (widget) => widget is Image && widget.semanticLabel == name,
  ),
);

/// P8 settled on A at 14:44, its view as its agent settled it.
FakeBackend p8Settled() => DecisionsPage.backend(
  decisions: DecisionsPage.decisionsWith(
    DecisionsPage.p8.copyWith(state: DecisionState.settled, latestVersion: 2),
  ),
  views: {DecisionsPage.p8.id: DecisionsPage.p8Settled},
);

/// Search's P2, built by 3 commits.
FakeBackend rowsBuilt() => DecisionsPage.backend(
  decisions: DecisionsPage.decisionsWith(DecisionsPage.rows),
);

/// Shell P17, its agent going on with A.
FakeBackend p17Goes() => DecisionsPage.backend(
  decisions: DecisionsPage.decisionsWith(DecisionsPage.p17),
);

/// Shell P10, with its table, its diagram and its code reference.
FakeBackend p10Embeds() => DecisionsPage.backend(
  decisions: DecisionsPage.decisionsWith(DecisionsPage.p10),
);

void main() {
  readsSemantics();

  testWidgets('Given P8 waiting at v1, '
      'when it shows in the side panel, '
      'then its header reads P8, Shell, v1 and Waits on you.', (tester) async {
    await showDecision(tester, DecisionsPage.backend(), DecisionsPage.p8.id);

    expect(
      [
        for (final words in ['P8', 'Shell', 'v1', 'Waits on you'])
          inPanel(find.text(words)).evaluate().length,
      ],
      [1, 1, 1, 1],
    );
  });

  testWidgets('Given P17, its agent going on with A, '
      'when it shows in the side panel, '
      'then its header says it goes on with A.', (tester) async {
    await showDecision(tester, p17Goes(), DecisionsPage.p17.id);

    expect(inPanel(find.text('Goes on with A')), findsOneWidget);
  });

  testWidgets(
    'Given P17, its agent going on with A, '
    'when it shows in the side panel, '
    'then its band says Design pages goes on with A until you answer, and what another answer redoes.',
    (tester) async {
      await showDecision(tester, p17Goes(), DecisionsPage.p17.id);

      expect(
        inPanel(
          find.text(
            'Design pages goes on with A until you answer. '
            'Another answer redoes what it built on A.',
          ),
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets('Given P17, its agent going on with A, '
      'when it shows in the side panel, '
      'then A says Design pages goes on with it until you answer.', (
    tester,
  ) async {
    await showDecision(tester, p17Goes(), DecisionsPage.p17.id);

    expect(
      inOption(
        "A. What's new and needs your move",
        'Design pages goes on with this one until you answer',
      ),
      findsOneWidget,
    );
  });

  testWidgets(
    'Given P17, its agent going on with A, and your answer C with it, '
    'when it shows in the side panel, '
    'then A says Design pages goes on with it, and no longer until when.',
    (tester) async {
      await showDecision(
        tester,
        DecisionsPage.backend(
          decisions: DecisionsPage.decisionsWith(
            DecisionsPage.p17.copyWith(
              waitsOn: () => WaitsOn.agent,
              answered: () => const [
                TitledOption('C', 'Your whole review queue'),
              ],
            ),
          ),
        ),
        DecisionsPage.p17.id,
      );

      expect(
        inOption(
          "A. What's new and needs your move",
          'Design pages goes on with this one',
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets("Given Observações's screen, a check its agent goes on without, "
      'when it shows in the side panel, '
      'then its header says it is not blocking.', (tester) async {
    await showDecision(
      tester,
      DecisionsPage.backend(),
      DecisionsPage.screenCheck.id,
    );

    expect(
      find.descendant(
        of: find.byType(DecisionHeader),
        matching: find.text('Not blocking'),
      ),
      findsOneWidget,
    );
  });

  testWidgets(
    'Given P8 settled on A at 14:44, on your answer of A, '
    'when it shows in the side panel that day, '
    'then its header says Settled and its band, on A at 14:44, as you answered.',
    (tester) async {
      await showDecision(tester, p8Settled(), DecisionsPage.p8.id);

      expect(
        (
          inPanel(find.text('Settled')).evaluate().length,
          inPanel(
            find.text('Settled on A at 14:44, as you answered'),
          ).evaluate().length,
        ),
        (1, 1),
      );
    },
  );

  testWidgets(
    'Given P8 settled on A at 14:44, on your answer of A, in the side panel that day, '
    'when midnight passes, '
    'then its band says it was settled on Nov 6, as you answered.',
    (tester) async {
      await showDecision(tester, p8Settled(), DecisionsPage.p8.id);

      await tester.pump(const Duration(hours: 10));

      expect(
        inPanel(find.text('Settled on A on Nov 6, as you answered')),
        findsOneWidget,
      );
    },
  );

  testWidgets('Given P8 settled on A, '
      'when it shows in the side panel, '
      'then A is the choice made, ticked, and B is not.', (tester) async {
    await showDecision(tester, p8Settled(), DecisionsPage.p8.id);

    expect(
      [
        tester.getSemantics(optionOf('A. Docked, with Expand')),
        tester.getSemantics(optionOf('B. Always its own window')),
      ],
      [isSemantics(isChecked: true), isSemantics(isChecked: false)],
    );
  });

  testWidgets('Given P8 settled on A, '
      'when it shows in the side panel, '
      "then A keeps its 8 captures, frozen, and B's were deleted.", (
    tester,
  ) async {
    await showDecision(tester, p8Settled(), DecisionsPage.p8.id);

    expect(
      (
        inOption(
          'A. Docked, with Expand',
          '8 captures, frozen',
        ).evaluate().length,
        inOption(
          'B. Always its own window',
          'Its captures were deleted at settle',
        ).evaluate().length,
      ),
      (1, 1),
    );
  });

  testWidgets('Given P8 settled on A with no commits linked yet, '
      'when it shows in the side panel, '
      'then its commits say none yet.', (tester) async {
    await showDecision(tester, p8Settled(), DecisionsPage.p8.id);

    expect(inPanel(find.text('None yet.')), findsOneWidget);
  });

  testWidgets(
    "Given P8 waiting in the side panel in the light theme, B's desktop capture showing, "
    'when its agent settles it on A, '
    "then midway B's capture is folding away in place.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      final backend = DecisionsPage.backend();
      await showDecision(tester, backend, DecisionsPage.p8.id);
      final open = foldShown(tester, imageOf('b.desktop.2560.light.png'));

      agentSettlesP8OnA(backend);
      await deliver(tester);
      await tester.pump(midMotion);

      expect(
        foldShown(tester, imageOf('b.desktop.2560.light.png')),
        inExclusiveRange(0, open),
      );
    },
  );

  testWidgets('Given P8 waiting in the side panel, '
      'when its agent settles it on A, '
      'then midway its band is opening in over the question.', (tester) async {
    final backend = DecisionsPage.backend();
    await showDecision(tester, backend, DecisionsPage.p8.id);

    agentSettlesP8OnA(backend);
    await deliver(tester);
    await tester.pump(midMotion);
    final band = inPanel(find.text('Settled on A at 14:44'));
    final opening = foldShown(tester, band);
    await settle(tester);

    expect(opening, inExclusiveRange(0, foldShown(tester, band)));
  });

  testWidgets('Given P8 waiting in the side panel, '
      'when its agent settles it on A, '
      'then midway its commits are opening in under its options.', (
    tester,
  ) async {
    final backend = DecisionsPage.backend();
    await showDecision(tester, backend, DecisionsPage.p8.id);

    agentSettlesP8OnA(backend);
    await deliver(tester);
    await tester.pump(midMotion);
    final commits = inPanel(find.text('COMMITS'));
    final opening = foldShown(tester, commits);
    await settle(tester);

    expect(opening, inExclusiveRange(0, foldShown(tester, commits)));
  });

  testWidgets(
    "Given P8 waiting in the side panel in the light theme, B's desktop capture showing, "
    'when its agent settles it on A, '
    "then within motion.md's limit B's capture is gone and its band and commits show whole.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      final backend = DecisionsPage.backend();
      await showDecision(tester, backend, DecisionsPage.p8.id);

      agentSettlesP8OnA(backend);
      await deliver(tester);
      await tester.pump(motionLimit);

      bool whole(Finder finder) =>
          uncutOf(tester, finder).height >= tester.getRect(finder).height;
      expect(
        (
          imageOf('b.desktop.2560.light.png').evaluate().length,
          whole(inPanel(find.text('Settled on A at 14:44'))),
          whole(inPanel(find.text('COMMITS'))),
        ),
        (0, true, true),
      );
    },
  );

  testWidgets(
    'Given P8 waiting in the side panel of a window 520 high, in the light theme, scrolled down to B, '
    'when its agent settles it on B, '
    'then B stays where it is, midway and once it rests (A434).',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      final backend = DecisionsPage.backend();
      await showDecision(tester, backend, DecisionsPage.p8.id);
      setWindowSize(tester, const Size(1280, 520));
      await settle(tester);
      final b = optionOf('B. Always its own window');
      unawaited(Scrollable.ensureVisible(tester.element(b)));
      await settle(tester);
      final stood = tester.getTopLeft(b).dy;

      agentSettlesP8(backend, 'B');
      await deliver(tester);
      await tester.pump(midMotion);
      final midway = tester.getTopLeft(b).dy;
      await settle(tester);

      expect([
        midway,
        tester.getTopLeft(b).dy,
      ], everyElement(moreOrLessEquals(stood)));
    },
  );

  testWidgets('Given P8 waiting, expanded over the window, '
      'when its agent settles it on A, '
      'then midway its band is opening in over the question.', (tester) async {
    final backend = DecisionsPage.backend();
    await showDecision(tester, backend, DecisionsPage.p8.id, expanded: true);

    agentSettlesP8OnA(backend);
    await deliver(tester);
    await tester.pump(midMotion);
    final band = inPanel(find.text('Settled on A at 14:44'));
    final opening = foldShown(tester, band);
    await settle(tester);

    expect(opening, inExclusiveRange(0, foldShown(tester, band)));
  });

  testWidgets('Given P8 waiting, expanded over the window, '
      'when its agent settles it on A, '
      'then midway its commits are opening in under its options.', (
    tester,
  ) async {
    final backend = DecisionsPage.backend();
    await showDecision(tester, backend, DecisionsPage.p8.id, expanded: true);

    agentSettlesP8OnA(backend);
    await deliver(tester);
    await tester.pump(midMotion);
    final commits = inPanel(find.text('COMMITS'));
    final opening = foldShown(tester, commits);
    await settle(tester);

    expect(opening, inExclusiveRange(0, foldShown(tester, commits)));
  });

  testWidgets(
    "Given reduced motion, P8 waiting in the side panel in the light theme, B's desktop capture showing, "
    'when its agent settles it on A, '
    "then one frame shows it settled, B's capture gone and its band and commits whole.",
    (tester) async {
      setReducedMotion(tester);
      setSystemBrightness(tester, Brightness.light);
      final backend = DecisionsPage.backend();
      await showDecision(tester, backend, DecisionsPage.p8.id);

      agentSettlesP8OnA(backend);
      await deliver(tester);

      bool whole(Finder finder) =>
          uncutOf(tester, finder).height >= tester.getRect(finder).height;
      expect(
        (
          imageOf('b.desktop.2560.light.png').evaluate().length,
          whole(inPanel(find.text('Settled on A at 14:44'))),
          whole(inPanel(find.text('COMMITS'))),
        ),
        (0, true, true),
      );
    },
  );

  testWidgets(
    "Given P8 waiting in the side panel in the light theme, B's desktop capture showing, "
    'when its row turns settled before its thread brings the settle, '
    "then B's capture still shows, whole.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      final backend = DecisionsPage.backend();
      await showDecision(tester, backend, DecisionsPage.p8.id);
      final open = foldShown(tester, imageOf('b.desktop.2560.light.png'));

      backend.decisions = DecisionsPage.decisionsWith(
        DecisionsPage.p8.copyWith(state: DecisionState.settled),
      );
      await deliver(tester);
      await settle(tester);

      expect(foldShown(tester, imageOf('b.desktop.2560.light.png')), open);
    },
  );

  testWidgets(
    "Given Search's P2 settled on B on Nov 5 and built by three commits, "
    'when it shows in the side panel on Nov 6, '
    'then its header says Built and its band, on B on Nov 5, built by 3 commits.',
    (tester) async {
      await showDecision(tester, rowsBuilt(), DecisionsPage.rows.id);

      expect(
        (
          inPanel(find.text('Built')).evaluate().length,
          inPanel(
            find.text('Settled on B on Nov 5, built by 3 commits'),
          ).evaluate().length,
        ),
        (1, 1),
      );
    },
  );

  testWidgets(
    "Given Search's P2 built by a commit written on Nov 5 and two on Nov 6, e2a7c13 the newest, "
    'when it shows in the side panel, '
    'then its commits are listed newest first, each with its short sha, its subject and the day it was written.',
    (tester) async {
      await showDecision(tester, rowsBuilt(), DecisionsPage.rows.id);

      expect(commitsOf(tester), [
        'e2a7c13 | Tests for compact result rows | Nov 6',
        '51f0b7d | One line of context per result | Nov 6',
        '9c41e2a | Compact result rows | Nov 5',
      ]);
    },
  );

  testWidgets(
    "Given Search's P2 built by a commit the repository doesn't hold, "
    'when it shows in the side panel, '
    'then its commit shows its short sha alone.',
    (tester) async {
      await showDecision(
        tester,
        DecisionsPage.backend(
          decisions: DecisionsPage.decisionsWith(DecisionsPage.rows),
          views: {
            DecisionsPage.rows.id: DecisionsPage.rowsView.copyWith(
              commits: const [
                DecisionCommit('7d3e9a1c5b8f2d4a6c0e1b3f5a7d9c2e4b6f8a0d'),
              ],
            ),
          },
        ),
        DecisionsPage.rows.id,
      );

      expect(commitsOf(tester), ['7d3e9a1']);
    },
  );

  testWidgets(
    "Given Search's P2 built by commits written on Nov 5 and 6, in the side panel on New Year's Eve, "
    "when New Year's Day comes, "
    'then each commit gives its day with its year.',
    (tester) async {
      await showDecision(
        tester,
        rowsBuilt(),
        DecisionsPage.rows.id,
        clock: drawingClock(DateTime(2026, 12, 31, 23)),
      );

      await tester.pump(const Duration(hours: 1));

      expect(commitsOf(tester), [
        'e2a7c13 | Tests for compact result rows | Nov 6, 2026',
        '51f0b7d | One line of context per result | Nov 6, 2026',
        '9c41e2a | Compact result rows | Nov 5, 2026',
      ]);
    },
  );

  testWidgets('Given P8, of one option, '
      'when it shows in the side panel, '
      'then A and B are radio buttons, neither picked.', (tester) async {
    await showDecision(tester, DecisionsPage.backend(), DecisionsPage.p8.id);

    expect(
      [
        for (final label in [
          'A. Docked, with Pop out',
          'B. Always its own window',
        ])
          tester.getSemantics(optionOf(label)),
      ],
      everyElement(
        isSemantics(
          hasCheckedState: true,
          isChecked: false,
          isInMutuallyExclusiveGroup: true,
        ),
      ),
    );
  });

  testWidgets('Given P3, of several choices, '
      'when it shows in the side panel, '
      'then its options are checkboxes, none ticked.', (tester) async {
    await showDecision(tester, DecisionsPage.backend(), DecisionsPage.p3.id);

    expect(
      [
        for (final label in [
          '1. Captures and the live view in the app',
          '2. The B harness in Larch',
          '3. A spike before C',
        ])
          tester.getSemantics(optionOf(label)),
      ],
      everyElement(
        isSemantics(
          hasCheckedState: true,
          isChecked: false,
          isInMutuallyExclusiveGroup: false,
        ),
      ),
    );
  });

  testWidgets('Given P8 in the side panel, nothing picked, '
      'when A is clicked, '
      'then A is picked and B is not.', (tester) async {
    await showDecision(tester, DecisionsPage.backend(), DecisionsPage.p8.id);

    await tester.tap(inPanel(find.text('Docked, with Pop out')));
    await tester.pump();

    expect(
      [
        for (final label in [
          'A. Docked, with Pop out',
          'B. Always its own window',
        ])
          tester.getSemantics(optionOf(label)),
      ],
      [isSemantics(isChecked: true), isSemantics(isChecked: false)],
    );
  });

  testWidgets('Given P8, its agent recommending A, '
      'when it shows in the side panel, '
      'then A carries Recommended and B does not.', (tester) async {
    await showDecision(tester, DecisionsPage.backend(), DecisionsPage.p8.id);

    expect(
      [
        for (final label in [
          'A. Docked, with Pop out',
          'B. Always its own window',
        ])
          find
              .descendant(
                of: optionOf(label),
                matching: find.text('RECOMMENDED'),
              )
              .evaluate()
              .length,
      ],
      [1, 0],
    );
  });

  testWidgets("Given P8 waiting, each option with 8 of its 16 captures, "
      'when it shows in the side panel, '
      'then each option says it has 8 captures.', (tester) async {
    await showDecision(tester, DecisionsPage.backend(), DecisionsPage.p8.id);

    expect(
      (
        inOption('A. Docked, with Pop out', '8 captures').evaluate().length,
        inOption('B. Always its own window', '8 captures').evaluate().length,
      ),
      (1, 1),
    );
  });

  testWidgets(
    "Given P8's captures, of the desktop and the phone, at 2560 and 1920, light and dark, "
    'when it shows in the side panel, '
    'then its bar switches the states by their names, the widths widest first, and the themes light before dark.',
    (tester) async {
      await showDecision(tester, DecisionsPage.backend(), DecisionsPage.p8.id);
      double leftOf(Finder finder) => tester.getRect(finder).left;

      expect([
        leftOf(inPanel(find.text('Desktop'))) <
            leftOf(inPanel(find.text('Phone'))),
        leftOf(inPanel(find.text('Phone'))) <
            leftOf(inPanel(find.text('2560'))),
        leftOf(inPanel(find.text('2560'))) < leftOf(inPanel(find.text('1920'))),
        leftOf(inPanel(find.text('1920'))) <
            leftOf(inPanel(find.bySemanticsLabel('Light'))),
        leftOf(inPanel(find.bySemanticsLabel('Light'))) <
            leftOf(inPanel(find.bySemanticsLabel('Dark'))),
      ], everyElement(isTrue));
    },
  );

  testWidgets(
    "Given Search's P2, whose captures are all of its results, at two widths, light and dark, "
    'when it shows in the side panel, '
    'then its bar switches the widths and the themes, and leaves the one state out.',
    (tester) async {
      await showDecision(tester, rowsBuilt(), DecisionsPage.rows.id);

      expect(
        [
          for (final words in ['420', '360', 'Results'])
            inPanel(find.text(words)).evaluate().length,
        ],
        [1, 1, 0],
      );
    },
  );

  testWidgets('Given P3, with no captures, '
      'when it shows in the side panel, '
      'then it has no capture bar.', (tester) async {
    await showDecision(tester, DecisionsPage.backend(), DecisionsPage.p3.id);

    expect(inPanel(find.text('Captures')), findsNothing);
  });

  testWidgets(
    'Given the app in the dark theme, '
    'when P8 shows in the side panel, '
    "then each option shows its dark capture, the bar's first state at its widest width.",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);

      await showDecision(tester, DecisionsPage.backend(), DecisionsPage.p8.id);

      expect(
        (
          captureOf('A, desktop, 2560, dark').evaluate().length,
          captureOf('B, desktop, 2560, dark').evaluate().length,
        ),
        (1, 1),
      );
    },
  );

  testWidgets('Given P8 in the side panel, in the light theme, '
      'when Phone is clicked on its bar, '
      'then every option shows its phone capture.', (tester) async {
    setSystemBrightness(tester, Brightness.light);
    await showDecision(tester, DecisionsPage.backend(), DecisionsPage.p8.id);

    await tester.tap(inPanel(find.text('Phone')));
    await tester.pump();
    await settle(tester);

    expect(
      (
        captureOf('A, phone, 2560, light').evaluate().length,
        captureOf('B, phone, 2560, light').evaluate().length,
      ),
      (1, 1),
    );
  });

  testWidgets('Given P8 in the side panel, in the light theme, '
      'when Phone is clicked on its bar, '
      "then midway both options' phone captures are fading in together.", (
    tester,
  ) async {
    setSystemBrightness(tester, Brightness.light);
    await showDecision(tester, DecisionsPage.backend(), DecisionsPage.p8.id);

    await tester.tap(inPanel(find.text('Phone')));
    await tester.pump();
    await tester.pump(midMotion);

    expect([
      opacityOf(tester, imageOf('a.phone.2560.light.png')),
      opacityOf(tester, imageOf('b.phone.2560.light.png')),
    ], everyElement(inExclusiveRange(0, 1)));
  });

  testWidgets("Given P8 without B's phone capture at 1920 in the light theme, "
      'when Phone and 1920 are clicked on its bar, '
      'then B shows a well that says No picture.', (tester) async {
    setSystemBrightness(tester, Brightness.light);
    final backend = DecisionsPage.backend(
      views: {
        DecisionsPage.p8.id: DecisionsPage.p8View.copyWith(
          captures: [
            for (final name in DecisionsPage.p8Captures)
              if (name != 'b.phone.1920.light.png') name,
          ],
        ),
      },
    );
    await showDecision(tester, backend, DecisionsPage.p8.id);

    await tester.tap(inPanel(find.text('Phone')));
    await tester.tap(inPanel(find.text('1920')));
    await tester.pump();
    await settle(tester);

    expect(
      find.descendant(
        of: captureOf('B, phone, 1920, light, no picture'),
        matching: find.text('No picture'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('Given P8 in the side panel, '
      "when its agent replaces its captures, the names staying, "
      "then the panel reads A's again.", (tester) async {
    setSystemBrightness(tester, Brightness.light);
    final backend = DecisionsPage.backend();
    await showDecision(tester, backend, DecisionsPage.p8.id);
    int readsOfA() => backend.capturesRead
        .where(
          (read) => read == (DecisionsPage.p8.id, 'a.desktop.2560.light.png'),
        )
        .length;
    final before = readsOfA();

    backend.tellView(
      DecisionsPage.p8.id,
      DecisionsPage.p8View.copyWith(capturesRead: 1),
    );
    await deliver(tester);
    await settle(tester);

    expect(readsOfA(), before + 1);
  });

  testWidgets('Given P8 at v1 in the side panel, '
      'when its agent patches A in v2, '
      "then the panel shows v2, with A's new title.", (tester) async {
    final backend = DecisionsPage.backend();
    await showDecision(tester, backend, DecisionsPage.p8.id);

    backend.patch(DecisionsPage.p8.id, DecisionsPage.p8Patched);
    await readDecisions(tester);

    expect(
      (
        find
            .descendant(
              of: find.byType(DecisionHeader),
              matching: find.text('v2'),
            )
            .evaluate()
            .length,
        inPanel(find.text('Docked, with Expand')).evaluate().length,
      ),
      (1, 1),
    );
  });

  testWidgets(
    "Given P8 at v1 in the side panel in the light theme, A's desktop capture read, "
    'when its agent replaces that capture under its own name and patches A in v2, '
    "then A's capture shows the new one.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      final backend = DecisionsPage.backend();
      await showDecision(tester, backend, DecisionsPage.p8.id);
      final replaced = (Pixels(
        16,
        10,
      )..fill(const Rect.fromLTWH(0, 0, 16, 10), const Color(0xFF123456))).png;

      backend.setCapture(
        DecisionsPage.p8.id,
        'a.desktop.2560.light.png',
        replaced,
      );
      backend.patch(DecisionsPage.p8.id, DecisionsPage.p8Patched);
      await readDecisions(tester);
      await settle(tester);

      expect(
        (tester.widget<Image>(imageOf('a.desktop.2560.light.png')).image
                as MemoryImage)
            .bytes,
        replaced,
      );
    },
  );

  testWidgets('Given P10, its context holding a table, '
      'when it shows in the side panel, '
      'then its table shows each row, RAM in use with 53 of 80 GB · 67%.', (
    tester,
  ) async {
    await showDecision(tester, p10Embeds(), DecisionsPage.p10.id);

    expect(
      tester.getRect(inPanel(find.text('53 of 80 GB · 67%'))).center.dy,
      moreOrLessEquals(
        tester.getRect(inPanel(find.text('RAM in use'))).center.dy,
        epsilon: 1,
      ),
    );
  });

  testWidgets("Given P10, its context referring to .wslconfig's lines 1 to 2, "
      'when it shows in the side panel, '
      'then the reference shows the file and its lines.', (tester) async {
    await showDecision(tester, p10Embeds(), DecisionsPage.p10.id);

    expect(inPanel(find.text(r'%UserProfile%\.wslconfig:1–2')), findsOneWidget);
  });

  testWidgets(
    "Given P3, its context referring to PROTOTYPES.md's lines 113 to 116, which the server read, "
    'when it shows in the side panel, '
    'then the reference shows the file and its lines over each line and its number.',
    (tester) async {
      await showDecision(tester, DecisionsPage.backend(), DecisionsPage.p3.id);

      expect(textsIn(tester, find.byType(CodeReference)), [
        'PROTOTYPES.md:113–116',
        '113',
        DecisionsPage.p3Lines.lines[0],
        '114',
        DecisionsPage.p3Lines.lines[1],
        '115',
        DecisionsPage.p3Lines.lines[2],
        '116',
        DecisionsPage.p3Lines.lines[3],
      ]);
    },
  );

  testWidgets(
    "Given P3, its context referring to PROTOTYPES.md's lines 113 to 116, which the server couldn't read, "
    'when it shows in the side panel, '
    'then the reference shows the file and its lines alone.',
    (tester) async {
      await showDecision(
        tester,
        DecisionsPage.backend(
          views: {
            DecisionsPage.p3.id: DecisionView(
              version: 1,
              blocks: DecisionsPage.p3View.blocks,
            ),
          },
        ),
        DecisionsPage.p3.id,
      );

      expect(textsIn(tester, find.byType(CodeReference)), [
        'PROTOTYPES.md:113–116',
      ]);
    },
  );

  testWidgets(
    "Given a decision whose context refers to .wslconfig's lines 1 to 2 and to notes.md's line 3, and whose option A refers to notes.md's line 7, each read by the server, "
    'when it shows in the side panel, '
    'then each reference shows its own lines.',
    (tester) async {
      await showDecision(
        tester,
        DecisionsPage.backend(
          views: {
            DecisionsPage.p10.id: const DecisionView(
              version: 1,
              blocks: [
                DecisionBlock(id: 'q', text: DecisionsPage.p10Question),
                DecisionBlock(
                  id: 'ctx',
                  text:
                      '[[%UserProfile%\\.wslconfig:1-2]]\n'
                      '\n'
                      '[[docs/notes.md:3]]',
                ),
                DecisionBlock(
                  id: 'A',
                  title: 'Windows only',
                  text: '[[docs/notes.md:7]]',
                ),
              ],
              code: [
                DecisionCode(
                  block: 'ctx',
                  reference: r'%UserProfile%\.wslconfig:1-2',
                  firstLine: 1,
                  lines: ['[wsl2]', 'memory=60GB'],
                ),
                DecisionCode(
                  block: 'ctx',
                  reference: 'docs/notes.md:3',
                  firstLine: 3,
                  lines: ['Watch C: only.'],
                ),
                DecisionCode(
                  block: 'A',
                  reference: 'docs/notes.md:7',
                  firstLine: 7,
                  lines: ['G: is the backup drive.'],
                ),
              ],
            ),
          },
          decisions: DecisionsPage.decisionsWith(DecisionsPage.p10),
        ),
        DecisionsPage.p10.id,
      );

      expect(textsIn(tester, find.byType(CodeReference)), [
        r'%UserProfile%\.wslconfig:1–2',
        '1',
        '[wsl2]',
        '2',
        'memory=60GB',
        'docs/notes.md:3',
        '3',
        'Watch C: only.',
        'docs/notes.md:7',
        '7',
        'G: is the backup drive.',
      ]);
    },
  );

  testWidgets(
    'Given P10, its context holding a mermaid diagram, '
    'when it shows in the side panel, '
    'then the diagram draws as its diagram rather than its code (mermaid/p1 A).',
    (tester) async {
      await showDecision(tester, p10Embeds(), DecisionsPage.p10.id);

      expect(
        (
          code: inPanel(
            find.textContaining('flowchart LR', findRichText: true),
          ).evaluate().length,
          diagrams: inPanel(drawnDiagrams).evaluate().length,
        ),
        (code: 0, diagrams: 1),
      );
    },
  );

  testWidgets('Given P8 in the side panel, '
      'when Expand gives it the window, '
      'then A and B stand side by side, A on the left, their tops level.', (
    tester,
  ) async {
    await showDecision(
      tester,
      DecisionsPage.backend(),
      DecisionsPage.p8.id,
      expanded: true,
    );

    final a = tester.getRect(optionOf('A. Docked, with Pop out'));
    final b = tester.getRect(optionOf('B. Always its own window'));
    expect((a.right < b.left, a.top), (true, b.top));
  });

  testWidgets('Given P8 in the side panel, light, '
      'when Expand gives it the window and Phone is clicked on its bar, '
      'then once docked again its options still show their phone captures.', (
    tester,
  ) async {
    setSystemBrightness(tester, Brightness.light);
    await showDecision(
      tester,
      DecisionsPage.backend(),
      DecisionsPage.p8.id,
      expanded: true,
    );
    await tester.tap(inPanel(find.text('Phone')));
    await tester.pump();

    await tester.tap(find.bySemanticsLabel('Collapse'));
    await tester.pump();
    await settle(tester);

    expect(captureOf('A, phone, 2560, light'), findsOneWidget);
  });
}
