import 'dart:async';
import 'dart:io' show SocketException;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/backend.dart' show Refused;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/machine.dart';
import 'package:ruddr_flutter/src/shell/bring_in_view.dart' show BringInView;
import 'package:ruddr_flutter/src/phone/home.dart' show Home;
import 'package:ruddr_flutter/src/shell/new_chat.dart' show newChatProvider;
import 'package:ruddr_flutter/src/shell/project_view.dart' show ProjectOverview;
import 'package:ruddr_flutter/src/shell/roles_view.dart' show RolesTeamsView;
import 'package:ruddr_flutter/src/shell/server_setup.dart' show SetupFailed;
import 'package:ruddr_flutter/src/shell/startup.dart'
    show StartStep, serverFoundAtStartProvider;
import 'package:ruddr_flutter/src/shell/wsl.dart' show WslFailed, wslProvider;
import 'package:url_launcher/url_launcher.dart' show LaunchMode;

import '../support/app.dart' show composerField, railBringIn, tapPlus;
import '../support/bring_in.dart' show BringInPage, bringInButton;
import '../support/calls.dart' show containerOf;
import '../support/first_minutes.dart';
import '../support/fixtures.dart' show MadeUp, Projects;
import '../support/links.dart';
import '../support/motion.dart'
    show eachFrame, fadesEachFrameAway, motionLimit, stepsEachFrameTo;
import '../support/server_setup.dart';
import '../support/system.dart' show setReducedMotion;
import '../support/templates.dart' show openRolesAndTeams;
import '../support/wsl.dart' show FakeWsl, footSays;
import 'projects_rail_test.dart' show viewLink;
import 'server_setup_flow_test.dart' show linuxCarrying;
import 'startup_test.dart' show loseServer;

// A first start goes one thing at a time, over a line of what's done and
// what's next (A401; startup.md, *The first minutes*; design page 104): on
// Windows WSL, then Ruddr, An agent and Your first chat, a Mac and Linux
// without WSL. Ruddr's server and hc go in by themselves, named only when
// one fails, whose words try again; an agent goes in from its tile, then
// signs in in your browser; then a new chat on it opens by itself, or your
// running agents. What's there already is passed by itself, and a later
// start shows it only for a stop left undone.

/// What each of the registry's agents lacks here, as the server names it:
/// its command, Antigravity's `agy`.
final claudeMissing = gapOf('claude', agent: AgentKind.claude);
final codexMissing = gapOf('codex', agent: AgentKind.codex);
final antigravityMissing = gapOf('agy', agent: antigravity);
final grokMissing = gapOf('grok', agent: grok);

/// What the server finds missing with no agent here.
final everyAgentMissing = [
  claudeMissing,
  codexMissing,
  antigravityMissing,
  grokMissing,
];

/// The tiles' names, as the registry's programs, in its order.
const programs = ['Claude Code', 'Codex', 'Antigravity CLI', 'Grok Build'];

/// The words Ruddr's stop says on Windows while it works.
const ruddrOnWindows = [
  'Setting up Ruddr',
  'Its server, inside WSL. Then it looks for your agents.',
];

/// The words the agents' stop says on Windows, over its tiles.
const pickOnWindows = [
  'Which agent do you use?',
  'Ruddr installs it in WSL, and you sign in with your own plan.',
  ...programs,
];

/// The words Codex's sign-in says, over Sign in and Another agent.
const signInToCodex = [
  'Sign in to Codex',
  "With your own plan, on its maker's page in your browser. Ruddr never "
      'sees your password.',
  'Sign in',
  'Another agent',
];

final windows = TargetPlatformVariant.only(TargetPlatform.windows);

/// The new chat open now, by its agent; none while none is.
AgentKind? newChatOn(WidgetTester tester) =>
    containerOf(tester).read(newChatProvider)?.kind;

/// How far the line's track is filled, of its length.
double lineFilled(WidgetTester tester) => tester
    .widget<FractionallySizedBox>(
      find.descendant(
        of: firstLine,
        matching: find.byKey(const ValueKey(#filled)),
      ),
    )
    .widthFactor!;

/// How opaque [words] stand, as their stop's words cross-fade.
double opacityOf(WidgetTester tester, String words) => tester
    .widget<FadeTransition>(
      find
          .ancestor(of: find.text(words), matching: find.byType(FadeTransition))
          .first,
    )
    .opacity
    .value;

/// How far down [words] stand, their top in the window.
double topOf(WidgetTester tester, String words) =>
    tester.getTopLeft(find.text(words)).dy;

/// How opaque [words] stand as they go, while they're drawn; none once
/// they're gone.
double? goingOpacityOf(WidgetTester tester, String words) =>
    find.text(words).evaluate().isEmpty ? null : opacityOf(tester, words);

/// Which of [programs]' tiles a click reaches, in their order.
List<String> tilesInReach(List<String> programs) => [
  for (final program in programs)
    if (tileOf(program).hitTestable().evaluate().isNotEmpty) program,
];

/// The words the line stands with, in its order.
List<String> lineWords(WidgetTester tester) => [
  for (final text
      in find.descendant(of: firstLine, matching: find.byType(Text)).evaluate())
    (text.widget as Text).data ?? '',
];

/// Which of [programs]' tiles stand past the view's edges, in part or
/// whole.
List<String> tilesPastTheView(WidgetTester tester, List<String> programs) {
  final view = tester.getRect(firstMinutes);
  return [
    for (final program in programs)
      if (view.intersect(tester.getRect(tileOf(program))) !=
          tester.getRect(tileOf(program)))
        program,
  ];
}

void main() {
  group(
    "Given Windows' first start, no server found on its ports as it started, its WSL there and stopped, Ubuntu its default,",
    () {
      late FakeBackend backend;
      late FakeWsl wsl;

      setUp(() {
        backend = notAnsweringYet();
        wsl = FakeWsl(defaultName: 'Ubuntu');
      });

      testWidgets(
        'when the window opens, and its server answers once WSL started, with hc here and every agent missing, '
        'then WSL was started with no click, and it goes on to your agent (A459).',
        (tester) async {
          await startFirst(
            tester,
            backend,
            overrides: [
              wslProvider.overrideWithValue(wsl),
              serverFoundAtStartProvider.overrideWithValue(false),
            ],
          );
          await letItMove(tester);

          await answerWith(
            tester,
            backend,
            readingWith(missing: everyAgentMissing),
          );
          await letItMove(tester);

          expect(
            [wsl.starts, firstSays(tester)],
            [
              [null],
              pickOnWindows,
            ],
          );
        },
        variant: windows,
      );

      testWidgets(
        'when the window opens, and WSL refuses to start, The distribution is being updated., '
        "then Ruddr's stop says WSL couldn't start, in its words, with Try again, and the foot says nothing of it (A459).",
        (tester) async {
          wsl.failure = const WslFailed('The distribution is being updated.');

          await startFirst(
            tester,
            backend,
            overrides: [
              wslProvider.overrideWithValue(wsl),
              serverFoundAtStartProvider.overrideWithValue(false),
            ],
          );
          await letItMove(tester);

          expect(
            [firstSays(tester), footSays(tester)],
            [
              [
                'Setting up Ruddr',
                "WSL couldn't start · The distribution is being updated.",
                'Try again',
              ],
              isNull,
            ],
          );
        },
        variant: windows,
      );

      testWidgets(
        'when the window opens, WSL refuses to start, The distribution is being updated., and Try again is clicked, '
        'then WSL is asked to start again in its default (A459).',
        (tester) async {
          wsl.failure = const WslFailed('The distribution is being updated.');
          await startFirst(
            tester,
            backend,
            overrides: [
              wslProvider.overrideWithValue(wsl),
              serverFoundAtStartProvider.overrideWithValue(false),
            ],
          );
          await letItMove(tester);

          await tester.tap(firstButton('Try again'));
          await letItMove(tester);

          expect(wsl.starts, [null, null]);
        },
        variant: windows,
      );
    },
  );

  group(
    "Given Windows' first start, its look for a server on its ports going on still, and WSL off, Ubuntu its default,",
    () {
      late FakeWsl wsl;

      setUp(() => wsl = FakeWsl(defaultName: 'Ubuntu'));

      testWidgets('when the window opens, '
          'then WSL is neither asked nor started.', (tester) async {
        await startFirst(
          tester,
          notAnsweringYet(),
          overrides: [
            wslProvider.overrideWithValue(wsl),
            lookingUntil(Completer()),
          ],
        );
        await letItMove(tester);

        expect(wsl.asks, 0);
        expect(wsl.starts, isEmpty);
      }, variant: windows);

      testWidgets(
        'when the window opens, and the look ends with none found, '
        'then WSL is started with no click, as no server has answered here yet.',
        (tester) async {
          final look = Completer<Uri?>();
          await startFirst(
            tester,
            notAnsweringYet(),
            overrides: [wslProvider.overrideWithValue(wsl), lookingUntil(look)],
          );

          look.complete(null);
          await letItMove(tester);

          expect(wsl.starts, [null]);
        },
        variant: windows,
      );
    },
  );

  testWidgets(
    "Given Windows' first start, no server found on its ports as it started, its WSL running Ubuntu, its default, "
    'when its server answers with hc and every agent here, the first minutes over, then WSL is shut down and the server lost, '
    'then the foot offers Start the WSL, WSL started by nothing but you (A459; round 1).',
    (tester) async {
      final backend = notAnsweringYet();
      final wsl = FakeWsl(running: {'Ubuntu'}, defaultName: 'Ubuntu');
      await startFirst(
        tester,
        backend,
        overrides: [
          wslProvider.overrideWithValue(wsl),
          serverFoundAtStartProvider.overrideWithValue(false),
        ],
      );
      await letItMove(tester);

      await answerWith(tester, backend, readingWith());
      await letItMove(tester);
      wsl.runningNow.clear();
      await loseServer(tester, backend);
      await letItMove(tester);

      expect(
        [firstMinutes.evaluate().length, wsl.starts, footSays(tester)],
        [0, isEmpty, "WSL isn't running · Start the WSL"],
      );
    },
    variant: windows,
  );

  group(
    "Given Windows' first start, no build of Ruddr run here before, its server not answering yet,",
    () {
      late FakeBackend backend;

      setUp(() => backend = notAnsweringYet());

      testWidgets(
        'when the window opens, '
        "then its line stands with WSL done, Ruddr the stop it's at, then An agent and Your first chat.",
        (tester) async {
          await startFirst(tester, backend);

          expect(lineStands(tester), [
            'WSL ✓',
            'Ruddr ●',
            'An agent',
            'Your first chat',
          ]);
        },
        variant: windows,
      );

      testWidgets('when the window opens, '
          "then each stop's dot stands on the line's track.", (tester) async {
        await startFirst(tester, backend);

        expect(dotsOffTrack(tester), [
          closeTo(0, .01),
          closeTo(0, .01),
          closeTo(0, .01),
          closeTo(0, .01),
        ]);
      }, variant: windows);

      testWidgets(
        'when the window opens, '
        'then it says Setting up Ruddr, its server inside WSL, with nothing to press.',
        (tester) async {
          await startFirst(tester, backend);

          expect(firstSays(tester), ruddrOnWindows);
        },
        variant: windows,
      );

      testWidgets(
        'when the server answers, hc here and every agent missing, '
        "then it asks which agent you use, over a tile for each agent, in the registry's order.",
        (tester) async {
          await startFirst(tester, backend);

          await answerWith(
            tester,
            backend,
            readingWith(missing: everyAgentMissing),
          );
          await letItMove(tester);

          expect(firstSays(tester), pickOnWindows);
        },
        variant: windows,
      );

      testWidgets(
        'when the server answers, hc here and every agent missing, '
        "then its line stands with WSL and Ruddr done, and An agent the stop it's at.",
        (tester) async {
          await startFirst(tester, backend);

          await answerWith(
            tester,
            backend,
            readingWith(missing: everyAgentMissing),
          );
          await letItMove(tester);

          expect(lineStands(tester), [
            'WSL ✓',
            'Ruddr ✓',
            'An agent ●',
            'Your first chat',
          ]);
        },
        variant: windows,
      );

      testWidgets('when the server answers adding hc, every agent missing, '
          'then it says Setting up Ruddr still, naming no hc.', (tester) async {
        await startFirst(tester, backend);

        await answerWith(
          tester,
          backend,
          readingWith(
            missing: [hcGap, ...everyAgentMissing],
            adding: const MachineAdding('hc'),
          ),
        );
        await letItMove(tester);

        expect(firstSays(tester), ruddrOnWindows);
      }, variant: windows);

      testWidgets(
        "when the server answers adding hc, every agent missing, then hc here, its add still under way as it starts hc's core, its core not answering yet, "
        "then it says Setting up Ruddr still, with no Try again (A459).",
        (tester) async {
          await startFirst(tester, backend);
          await answerWith(
            tester,
            backend,
            readingWith(
              missing: [hcGap, ...everyAgentMissing],
              adding: const MachineAdding('hc', attempt: 1),
            ),
          );
          await letItMove(tester);

          await answerWith(
            tester,
            backend,
            readingWith(
              missing: everyAgentMissing,
              adding: const MachineAdding('hc', attempt: 1),
              coreAnswers: false,
            ),
          );
          await letItMove(tester);

          expect(firstSays(tester), ruddrOnWindows);
        },
        variant: windows,
      );

      testWidgets(
        "when the server answers adding hc, every agent missing, then hc here and its core answering, its add still under way, "
        "then it says Setting up Ruddr still, with no agent's tile to pick (A459).",
        (tester) async {
          await startFirst(tester, backend);
          await answerWith(
            tester,
            backend,
            readingWith(
              missing: [hcGap, ...everyAgentMissing],
              adding: const MachineAdding('hc', attempt: 1),
            ),
          );
          await letItMove(tester);

          await answerWith(
            tester,
            backend,
            readingWith(
              missing: everyAgentMissing,
              adding: const MachineAdding('hc', attempt: 1),
            ),
          );
          await letItMove(tester);

          expect(firstSays(tester), ruddrOnWindows);
        },
        variant: windows,
      );

      testWidgets('when the server answers, every agent missing, '
          "then the agents' words fade in as Ruddr's fade out.", (
        tester,
      ) async {
        await startFirst(tester, backend);

        answers(backend, readingWith(missing: everyAgentMissing));
        final seen = await eachFrame(
          tester,
          motionLimit,
          () => (
            agents: opacityOf(tester, 'Which agent do you use?'),
            ruddr: goingOpacityOf(tester, 'Setting up Ruddr'),
          ),
        );

        expect(
          [
            [for (final frame in seen) frame.agents],
            [for (final frame in seen) frame.ruddr],
          ],
          [stepsEachFrameTo(1), fadesEachFrameAway],
        );
      }, variant: windows);

      testWidgets('when the server answers, every agent missing, '
          "then the agents' words rise into their place as they come.", (
        tester,
      ) async {
        await startFirst(tester, backend);

        answers(backend, readingWith(missing: everyAgentMissing));
        final seen = await eachFrame(
          tester,
          motionLimit,
          () => topOf(tester, 'Which agent do you use?'),
        );
        final place = topOf(tester, 'Which agent do you use?');

        expect(seen, stepsEachFrameTo(place));
      }, variant: windows);

      testWidgets('when the server answers, every agent missing, '
          'then the line fills on from Ruddr, under way, to An agent.', (
        tester,
      ) async {
        await startFirst(tester, backend);

        answers(backend, readingWith(missing: everyAgentMissing));
        final seen = await eachFrame(
          tester,
          motionLimit,
          () => lineFilled(tester),
        );

        expect(seen, stepsEachFrameTo(2 / 3));
      }, variant: windows);

      testWidgets(
        'when the system turns motion off, and the server answers, every agent missing, '
        'then one frame shows the agents alone, the line filled to An agent.',
        (tester) async {
          setReducedMotion(tester);
          await startFirst(tester, backend);

          answers(backend, readingWith(missing: everyAgentMissing));
          await tester.pump();
          await tester.pump();

          expect(
            (
              ruddr: find.text('Setting up Ruddr').evaluate().length,
              filled: lineFilled(tester),
            ),
            (ruddr: 0, filled: 2 / 3),
          );
        },
        variant: windows,
      );

      testWidgets(
        'when the server answers with hc and Claude here, Claude signed in, '
        'then a new chat opens on Claude in its place, with nothing pressed.',
        (tester) async {
          await startFirst(tester, backend);

          await answerWith(
            tester,
            backend,
            readingWith(
              missing: [codexMissing, antigravityMissing, grokMissing],
            ),
          );
          await letItMove(tester);

          expect(
            (first: firstMinutes.evaluate().length, chat: newChatOn(tester)),
            (first: 0, chat: AgentKind.claude),
          );
        },
        variant: windows,
      );

      testWidgets('when a server whose reading tells no logins answers, '
          'then the first minutes go, and nothing opens in their place.', (
        tester,
      ) async {
        await startFirst(tester, backend);

        await answerWith(tester, backend, const Machine(coreAnswers: true));
        await letItMove(tester);

        expect(
          (first: firstMinutes.evaluate().length, chat: newChatOn(tester)),
          (first: 0, chat: null),
        );
      }, variant: windows);
    },
  );

  testWidgets(
    "Given Windows' first start, no build of Ruddr run here before, its server not answering yet, Claude running in kestrel, "
    'when the server answers with hc and Claude here, Claude signed in, '
    'then Bring in shows your running agents in place of a new chat.',
    (tester) async {
      final backend = FakeBackend(
        described: FakeAgents.registry,
        found: BringInPage.found,
      )..firstReading = Completer<void>().future;
      await startFirst(tester, backend);

      await answerWith(
        tester,
        backend,
        readingWith(missing: [codexMissing, antigravityMissing, grokMissing]),
      );
      await letItMove(tester);

      expect(
        (
          bringIn: find.byType(BringInView).evaluate().length,
          chat: newChatOn(tester),
        ),
        (bringIn: 1, chat: null),
      );
    },
    variant: windows,
  );

  group(
    "Given a Mac's first start, no build of Ruddr run here before, its server not answering yet,",
    () {
      late FakeBackend backend;

      setUp(() => backend = notAnsweringYet());

      testWidgets(
        'when the window opens, '
        "then its line stands with Ruddr the stop it's at, then An agent and Your first chat.",
        (tester) async {
          await startFirst(tester, backend);

          expect(lineStands(tester), [
            'Ruddr ●',
            'An agent',
            'Your first chat',
          ]);
        },
        variant: TargetPlatformVariant.only(TargetPlatform.macOS),
      );

      testWidgets(
        'when the window opens, '
        'then it says Setting up Ruddr, its server on this Mac, with nothing to press.',
        (tester) async {
          await startFirst(tester, backend);

          expect(firstSays(tester), [
            'Setting up Ruddr',
            'Its server, on this Mac. Then it looks for your agents.',
          ]);
        },
        variant: TargetPlatformVariant.only(TargetPlatform.macOS),
      );

      testWidgets(
        'when the server answers, hc here and every agent missing, '
        'then it asks which agent you use, with no WSL to name, over a tile for each agent.',
        (tester) async {
          await startFirst(tester, backend);

          await answerWith(
            tester,
            backend,
            readingWith(missing: everyAgentMissing),
          );
          await letItMove(tester);

          expect(firstSays(tester), [
            'Which agent do you use?',
            'Ruddr installs it, and you sign in with your own plan.',
            ...programs,
          ]);
        },
        variant: TargetPlatformVariant.only(TargetPlatform.macOS),
      );
    },
  );

  group(
    "Given Linux's first start, no build of Ruddr run here before, its server not answering yet,",
    () {
      late FakeBackend backend;

      setUp(() => backend = notAnsweringYet());

      testWidgets(
        'when the window opens, '
        "then its line stands with Ruddr the stop it's at, then An agent and Your first chat.",
        (tester) async {
          await startFirst(tester, backend);

          expect(lineStands(tester), [
            'Ruddr ●',
            'An agent',
            'Your first chat',
          ]);
        },
        variant: TargetPlatformVariant.only(TargetPlatform.linux),
      );

      testWidgets(
        'when the window opens, '
        'then it says Setting up Ruddr, its server on this PC, with nothing to press.',
        (tester) async {
          await startFirst(tester, backend);

          expect(firstSays(tester), [
            'Setting up Ruddr',
            'Its server, on this PC. Then it looks for your agents.',
          ]);
        },
        variant: TargetPlatformVariant.only(TargetPlatform.linux),
      );

      testWidgets(
        'when the server answers, hc here and every agent missing, '
        'then it asks which agent you use, with no WSL to name, over a tile for each agent.',
        (tester) async {
          await startFirst(tester, backend);

          await answerWith(
            tester,
            backend,
            readingWith(missing: everyAgentMissing),
          );
          await letItMove(tester);

          expect(firstSays(tester), [
            'Which agent do you use?',
            'Ruddr installs it, and you sign in with your own plan.',
            ...programs,
          ]);
        },
        variant: TargetPlatformVariant.only(TargetPlatform.linux),
      );
    },
  );

  group(
    "Given Windows' first start, its server answering with hc here and every agent missing,",
    () {
      late FakeBackend backend;

      setUp(() => backend = notAnsweringYet());

      testWidgets('when Claude Code is clicked, '
          'then the server is asked to add claude.', (tester) async {
        await startFirst(tester, backend);
        await answerWith(
          tester,
          backend,
          readingWith(missing: everyAgentMissing),
        );

        await tester.tap(tileOf('Claude Code'));
        await letItMove(tester);

        expect(backend.added, ['claude']);
      }, variant: windows);

      testWidgets('when Codex is clicked, '
          'then the server is asked to add codex.', (tester) async {
        await startFirst(tester, backend);
        await answerWith(
          tester,
          backend,
          readingWith(missing: everyAgentMissing),
        );

        await tester.tap(tileOf('Codex'));
        await letItMove(tester);

        expect(backend.added, ['codex']);
      }, variant: windows);

      testWidgets('when Antigravity CLI is clicked, '
          'then the server is asked to add agy, its command.', (tester) async {
        await startFirst(tester, backend);
        await answerWith(
          tester,
          backend,
          readingWith(missing: everyAgentMissing),
        );

        await tester.tap(tileOf('Antigravity CLI'));
        await letItMove(tester);

        expect(backend.added, ['agy']);
      }, variant: windows);

      testWidgets('when Grok Build is clicked, '
          'then the server is asked to add grok.', (tester) async {
        await startFirst(tester, backend);
        await answerWith(
          tester,
          backend,
          readingWith(missing: everyAgentMissing),
        );

        await tester.tap(tileOf('Grok Build'));
        await letItMove(tester);

        expect(backend.added, ['grok']);
      }, variant: windows);

      testWidgets('when Codex is clicked, '
          "then its tile says Installing… in its name's place.", (
        tester,
      ) async {
        await startFirst(tester, backend);
        await answerWith(
          tester,
          backend,
          readingWith(missing: everyAgentMissing),
        );

        await tester.tap(tileOf('Codex'));
        await letItMove(tester);

        expect(
          [for (final program in programs) tileSays(tester, program)],
          ['Claude Code', 'Installing…', 'Antigravity CLI', 'Grok Build'],
        );
      }, variant: windows);

      testWidgets('when Codex is clicked, and Claude Code after it, '
          'then the server is asked to add codex alone.', (tester) async {
        await startFirst(tester, backend);
        await answerWith(
          tester,
          backend,
          readingWith(missing: everyAgentMissing),
        );

        await tester.tap(tileOf('Codex'));
        await letItMove(tester);
        await tester.tap(tileOf('Claude Code'));
        await letItMove(tester);

        expect(backend.added, ['codex']);
      }, variant: windows);

      testWidgets(
        'when Codex is clicked, and its installer fails, npm ERR! code ETIMEDOUT, '
        "then it says Codex couldn't be installed, in its installer's words, with Try again.",
        (tester) async {
          await startFirst(tester, backend);
          await answerWith(
            tester,
            backend,
            readingWith(missing: everyAgentMissing),
          );

          await tester.tap(tileOf('Codex'));
          await letItMove(tester);
          backend.addEnded(failed: 'npm ERR! code ETIMEDOUT');
          await letItMove(tester);

          expect(firstSays(tester), [
            'Which agent do you use?',
            "Codex couldn't be installed · npm ERR! code ETIMEDOUT.",
            ...programs,
            'Try again',
          ]);
        },
        variant: windows,
      );

      testWidgets(
        'when Codex is clicked, its installer fails, and Try again is clicked, '
        'then the server is asked to add codex again.',
        (tester) async {
          await startFirst(tester, backend);
          await answerWith(
            tester,
            backend,
            readingWith(missing: everyAgentMissing),
          );

          await tester.tap(tileOf('Codex'));
          await letItMove(tester);
          backend.addEnded(failed: 'npm ERR! code ETIMEDOUT');
          await letItMove(tester);
          await tester.tap(firstButton('Try again'));
          await letItMove(tester);

          expect(backend.added, ['codex', 'codex']);
        },
        variant: windows,
      );

      testWidgets(
        "when Codex is clicked, its installer fails, and Try again is clicked, the server's reading not telling it under way yet, "
        "then Codex's tile says Installing… in its name's place (A459).",
        (tester) async {
          await startFirst(tester, backend);
          await answerWith(
            tester,
            backend,
            readingWith(missing: everyAgentMissing),
          );

          await tester.tap(tileOf('Codex'));
          await letItMove(tester);
          backend.addEnded(failed: 'npm ERR! code ETIMEDOUT');
          await letItMove(tester);
          backend.addTold = Completer<void>().future;
          await tester.tap(firstButton('Try again'));
          await letItMove(tester);

          expect(
            [for (final program in programs) tileSays(tester, program)],
            ['Claude Code', 'Installing…', 'Antigravity CLI', 'Grok Build'],
          );
        },
        variant: windows,
      );

      testWidgets(
        "when Codex is clicked, its installer fails, Try again is clicked, and its second attempt fails in the same words, the server's reading never telling it under way, "
        "then it says Codex couldn't be installed, in its installer's words, with Try again (A459).",
        (tester) async {
          await startFirst(tester, backend);
          await answerWith(
            tester,
            backend,
            readingWith(missing: everyAgentMissing),
          );

          await tester.tap(tileOf('Codex'));
          await letItMove(tester);
          backend.addEnded(failed: 'npm ERR! code ETIMEDOUT');
          await letItMove(tester);
          backend.addTold = Completer<void>().future;
          await tester.tap(firstButton('Try again'));
          await letItMove(tester);
          await answerWith(
            tester,
            backend,
            readingWith(
              missing: everyAgentMissing,
              adding: const MachineAdding(
                'codex',
                failed: 'npm ERR! code ETIMEDOUT',
                attempt: 2,
              ),
            ),
          );
          await letItMove(tester);

          expect(firstSays(tester), [
            'Which agent do you use?',
            "Codex couldn't be installed · npm ERR! code ETIMEDOUT.",
            ...programs,
            'Try again',
          ]);
        },
        variant: windows,
      );

      testWidgets(
        "when the server refuses to add Codex, There's no room left in WSL., and Codex is clicked, "
        "then it says Codex couldn't be installed, in the server's words.",
        (tester) async {
          backend.addRefusal = const Refused("There's no room left in WSL.");
          await startFirst(tester, backend);
          await answerWith(
            tester,
            backend,
            readingWith(missing: everyAgentMissing),
          );

          await tester.tap(tileOf('Codex'));
          await letItMove(tester);

          expect(firstSays(tester), [
            'Which agent do you use?',
            "Codex couldn't be installed · There's no room left in WSL.",
            ...programs,
            'Try again',
          ]);
        },
        variant: windows,
      );

      testWidgets(
        'when Codex is clicked, the server restarts, its reading with no add under way and Codex still missing, and Codex is clicked again, '
        'then the server is asked to add codex again.',
        (tester) async {
          await startFirst(tester, backend);
          await answerWith(
            tester,
            backend,
            readingWith(missing: everyAgentMissing),
          );

          await tester.tap(tileOf('Codex'));
          await letItMove(tester);
          await answerWith(
            tester,
            backend,
            readingWith(missing: everyAgentMissing),
          );
          await letItMove(tester);
          await tester.tap(tileOf('Codex'));
          await letItMove(tester);

          expect(backend.added, ['codex', 'codex']);
        },
        variant: windows,
      );

      testWidgets('when Grok Build is clicked, and it goes in, '
          'then it asks to sign in to Grok Build, the agent you picked.', (
        tester,
      ) async {
        await startFirst(tester, backend);
        await answerWith(
          tester,
          backend,
          readingWith(missing: everyAgentMissing),
        );

        await tester.tap(tileOf('Grok Build'));
        await letItMove(tester);
        backend.addEnded();
        await letItMove(tester);

        expect(firstSays(tester), [
          'Sign in to Grok Build',
          "With your own plan, on its maker's page in your browser. Ruddr "
              'never sees your password.',
          'Sign in',
          'Another agent',
        ]);
      }, variant: windows);
    },
  );

  group(
    "Given Windows' first start, its server answering with hc and Codex here, Codex signed out, the other agents missing,",
    () {
      late FakeBackend backend;
      late OpenedLinks links;

      setUp(() {
        backend = notAnsweringYet();
        links = OpenedLinks();
      });

      /// What the server reads of this machine: Codex here, its login not.
      Machine codexSignedOut() => readingWith(
        missing: [claudeMissing, antigravityMissing, grokMissing],
        signedOut: [AgentKind.codex],
      );

      testWidgets('when it shows, '
          'then it asks to sign in to Codex, with Sign in and Another agent.', (
        tester,
      ) async {
        await startFirst(tester, backend, overrides: [links.override]);

        await answerWith(tester, backend, codexSignedOut());
        await letItMove(tester);

        expect(firstSays(tester), signInToCodex);
      }, variant: windows);

      testWidgets('when Sign in is clicked, '
          "then your browser opens at Codex's maker's page.", (tester) async {
        await startFirst(tester, backend, overrides: [links.override]);
        await answerWith(tester, backend, codexSignedOut());

        await tester.tap(firstButton('Sign in'));
        await letItMove(tester);

        expect(links.opened, [
          (
            Uri.parse(FakeBackend.agentSignInLinkOf(AgentKind.codex)),
            LaunchMode.externalApplication,
          ),
        ]);
      }, variant: windows);

      testWidgets(
        "when Sign in is clicked, and the server answers that Codex opened its maker's page itself, "
        "then the app opens no page of its own, Sign in, in your browser… and Cancel in Sign in's place.",
        (tester) async {
          backend.agentSignInOpensItsPage = true;
          await startFirst(tester, backend, overrides: [links.override]);
          await answerWith(tester, backend, codexSignedOut());

          await tester.tap(firstButton('Sign in'));
          await letItMove(tester);

          expect(
            [links.opened, firstSays(tester)],
            [
              isEmpty,
              [...signInToCodex.take(2), 'Sign in, in your browser…', 'Cancel'],
            ],
          );
        },
        variant: windows,
      );

      testWidgets('when Sign in is clicked, '
          'then Sign in, in your browser… and Cancel stand in its place.', (
        tester,
      ) async {
        await startFirst(tester, backend, overrides: [links.override]);
        await answerWith(tester, backend, codexSignedOut());

        await tester.tap(firstButton('Sign in'));
        await letItMove(tester);

        expect(firstSays(tester), [
          ...signInToCodex.take(2),
          'Sign in, in your browser…',
          'Cancel',
        ]);
      }, variant: windows);

      testWidgets("when Sign in is clicked, and Codex's login reads in, "
          'then a new chat opens on Codex in its place.', (tester) async {
        await startFirst(tester, backend, overrides: [links.override]);
        await answerWith(tester, backend, codexSignedOut());

        await tester.tap(firstButton('Sign in'));
        await letItMove(tester);
        backend.agentSignedIn(AgentKind.codex);
        await letItMove(tester);

        expect(
          (first: firstMinutes.evaluate().length, chat: newChatOn(tester)),
          (first: 0, chat: AgentKind.codex),
        );
      }, variant: windows);

      testWidgets(
        "when Sign in is clicked, the server ends Codex's sign-in with Codex still signed out, and Sign in is clicked again, "
        "then your browser opens at Codex's maker's page again, for the new try.",
        (tester) async {
          await startFirst(tester, backend, overrides: [links.override]);
          await answerWith(tester, backend, codexSignedOut());

          await tester.tap(firstButton('Sign in'));
          await letItMove(tester);
          await answerWith(tester, backend, codexSignedOut());
          await letItMove(tester);
          await tester.tap(firstButton('Sign in'));
          await letItMove(tester);

          expect(links.opened, [
            (
              Uri.parse(FakeBackend.agentSignInLinkOf(AgentKind.codex)),
              LaunchMode.externalApplication,
            ),
            (
              Uri.parse(FakeBackend.agentSignInLinkOf(AgentKind.codex)),
              LaunchMode.externalApplication,
            ),
          ]);
        },
        variant: windows,
      );

      testWidgets(
        "when Sign in is clicked, Roles and teams opened, Claude starts running in kestrel meanwhile, and Codex's login reads in, "
        'then Roles and teams stands still, Bring in waiting behind it.',
        (tester) async {
          await startFirst(tester, backend, overrides: [links.override]);
          await answerWith(tester, backend, codexSignedOut());

          await tester.tap(firstButton('Sign in'));
          await letItMove(tester);
          await openRolesAndTeams(tester);
          await letItMove(tester);
          backend.found = BringInPage.found;
          backend.agentSignedIn(AgentKind.codex);
          await letItMove(tester);

          expect(
            (
              roles: find.byType(RolesTeamsView).evaluate().length,
              bringIn: find.byType(BringInView).evaluate().length,
            ),
            (roles: 1, bringIn: 0),
          );
        },
        variant: windows,
      );

      testWidgets(
        "when Sign in is clicked, Claude starts running in kestrel meanwhile, and Codex's login reads in, "
        'then Bring in shows your running agents in place of a new chat.',
        (tester) async {
          await startFirst(tester, backend, overrides: [links.override]);
          await answerWith(tester, backend, codexSignedOut());

          await tester.tap(firstButton('Sign in'));
          await letItMove(tester);
          backend.found = BringInPage.found;
          backend.agentSignedIn(AgentKind.codex);
          await letItMove(tester);

          expect(
            (
              bringIn: find.byType(BringInView).evaluate().length,
              chat: newChatOn(tester),
            ),
            (bringIn: 1, chat: null),
          );
        },
        variant: windows,
      );

      testWidgets('when Sign in is clicked, then Cancel, '
          'then Sign in and Another agent stand again.', (tester) async {
        await startFirst(tester, backend, overrides: [links.override]);
        await answerWith(tester, backend, codexSignedOut());

        await tester.tap(firstButton('Sign in'));
        await letItMove(tester);
        await tester.tap(firstButton('Cancel'));
        await letItMove(tester);

        expect(firstSays(tester), signInToCodex);
      }, variant: windows);

      testWidgets('when Sign in is clicked, then Cancel, '
          'then the server is asked to stop its sign-in.', (tester) async {
        await startFirst(tester, backend, overrides: [links.override]);
        await answerWith(tester, backend, codexSignedOut());

        await tester.tap(firstButton('Sign in'));
        await letItMove(tester);
        await tester.tap(firstButton('Cancel'));
        await letItMove(tester);

        expect(backend.agentSignInCancels, 1);
      }, variant: windows);

      testWidgets(
        'when Sign in is clicked, then Cancel, then Sign in again while the server still ends the first, and it ends, '
        "then your browser opens at Codex's page again, with Sign in, in your browser… and Cancel (A459).",
        (tester) async {
          final cancelEnds = Completer<void>();
          backend.agentSignInCancelHeld = cancelEnds.future;
          await startFirst(tester, backend, overrides: [links.override]);
          await answerWith(tester, backend, codexSignedOut());

          await tester.tap(firstButton('Sign in'));
          await letItMove(tester);
          await tester.tap(firstButton('Cancel'));
          await letItMove(tester);
          await tester.tap(firstButton('Sign in'));
          await letItMove(tester);
          cancelEnds.complete();
          await letItMove(tester);

          expect(
            [links.opened.length, firstSays(tester)],
            [
              2,
              [...signInToCodex.take(2), 'Sign in, in your browser…', 'Cancel'],
            ],
          );
        },
        variant: windows,
      );

      testWidgets(
        'when Sign in is clicked, then Cancel, then Sign in again while the server still ends the first, and the server reads it ended before its Cancel answers, '
        "then your browser opens at Codex's page again, with Sign in, in your browser… and Cancel (A459).",
        (tester) async {
          final cancelEnds = Completer<void>();
          backend.agentSignInCancelHeld = cancelEnds.future;
          await startFirst(tester, backend, overrides: [links.override]);
          await answerWith(tester, backend, codexSignedOut());

          await tester.tap(firstButton('Sign in'));
          await letItMove(tester);
          await tester.tap(firstButton('Cancel'));
          await letItMove(tester);
          await tester.tap(firstButton('Sign in'));
          await letItMove(tester);
          await answerWith(tester, backend, codexSignedOut());
          await letItMove(tester);
          cancelEnds.complete();
          await letItMove(tester);

          expect(
            [links.opened.length, firstSays(tester)],
            [
              2,
              [...signInToCodex.take(2), 'Sign in, in your browser…', 'Cancel'],
            ],
          );
        },
        variant: windows,
      );

      testWidgets(
        "when the server's connection breaks as Sign in is clicked, "
        "then it says the server couldn't be reached, and the error's own words go to the log alone (L700).",
        (tester) async {
          backend.agentSignInRefusal = const SocketException(
            'Connection reset by peer',
          );
          await startFirst(tester, backend, overrides: [links.override]);
          await answerWith(tester, backend, codexSignedOut());

          await tester.tap(firstButton('Sign in'));
          await letItMove(tester);

          expect(
            (firstSays(tester)[1], tester.takeException()),
            ("Couldn't reach the server", backend.agentSignInRefusal),
          );
        },
        variant: windows,
      );

      testWidgets(
        "when the server refuses Codex's sign-in, Codex's login page didn't answer., and Sign in is clicked, "
        "then it says so in the server's words, with Sign in and Another agent.",
        (tester) async {
          backend.agentSignInRefusal = const Refused(
            "Codex's login page didn't answer.",
          );
          await startFirst(tester, backend, overrides: [links.override]);
          await answerWith(tester, backend, codexSignedOut());

          await tester.tap(firstButton('Sign in'));
          await letItMove(tester);

          expect(firstSays(tester), [
            'Sign in to Codex',
            "Codex's login page didn't answer.",
            'Sign in',
            'Another agent',
          ]);
        },
        variant: windows,
      );
    },
  );

  testWidgets(
    "Given Windows' first start in a window 800 wide, its server answering with hc here and every agent missing, "
    'when the window opens, '
    "then each agent's tile stands whole in the view.",
    (tester) async {
      final backend = FakeBackend(described: FakeAgents.registry)
        ..machine = readingWith(missing: everyAgentMissing);

      await startFirst(tester, backend, window: const Size(800, 700));
      await letItMove(tester);

      expect(tilesPastTheView(tester, programs), isEmpty);
    },
    variant: windows,
  );

  testWidgets(
    "Given Windows' first start in a window 800 by 600, its server answering with hc here and every agent missing, "
    'when the window opens, '
    "then a click reaches each agent's tile.",
    (tester) async {
      final backend = FakeBackend(described: FakeAgents.registry)
        ..machine = readingWith(missing: everyAgentMissing);

      await startFirst(tester, backend, window: const Size(800, 600));
      await letItMove(tester);

      expect(tilesInReach(programs), programs);
    },
    variant: windows,
  );

  testWidgets(
    "Given Windows' first start in a window 550 by 800, the phone's frame, its server answering with hc here and every agent missing, "
    'when the window opens, '
    "then the agents' stop stands in Home's place, with a tile for each agent.",
    (tester) async {
      final backend = FakeBackend(described: FakeAgents.registry)
        ..machine = readingWith(missing: everyAgentMissing);

      await startFirst(tester, backend, window: const Size(550, 800));
      await letItMove(tester);

      expect(firstSays(tester), pickOnWindows);
    },
    variant: windows,
  );

  testWidgets(
    "Given Windows' first start in a window 400 by 800, the phone's frame, its server answering with hc here and every agent missing, "
    'when the window opens, '
    "then the line keeps its four dots on its track, An agent's words alone under them.",
    (tester) async {
      final backend = FakeBackend(described: FakeAgents.registry)
        ..machine = readingWith(missing: everyAgentMissing);

      await startFirst(tester, backend, window: const Size(400, 800));
      await letItMove(tester);

      expect(
        [lineWords(tester), dotsOffTrack(tester)],
        [
          ['An agent'],
          [closeTo(0, .01), closeTo(0, .01), closeTo(0, .01), closeTo(0, .01)],
        ],
      );
    },
    variant: windows,
  );

  testWidgets(
    "Given an Android screen as big as a desktop's, no build of Ruddr run on it before, its server reading hc here and every agent missing, "
    'when it opens, '
    'then no first minutes show, as a phone pairs with a PC that had its own.',
    (tester) async {
      final backend = FakeBackend(described: FakeAgents.registry)
        ..machine = readingWith(missing: everyAgentMissing);

      await startFirst(tester, backend);
      await letItMove(tester);

      expect(firstMinutes, findsNothing);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.android),
  );

  testWidgets(
    "Given an Android phone, no build of Ruddr run on it before, its server reading hc here and every agent missing, "
    'when it opens, '
    'then Home shows, no first minutes in its place.',
    (tester) async {
      final backend = FakeBackend(described: FakeAgents.registry)
        ..machine = readingWith(missing: everyAgentMissing);

      await startFirst(tester, backend, window: const Size(412, 915));
      await letItMove(tester);

      expect(
        (
          home: find.byType(Home).evaluate().length,
          first: firstMinutes.evaluate().length,
        ),
        (home: 1, first: 0),
      );
    },
    variant: TargetPlatformVariant.only(TargetPlatform.android),
  );

  group(
    "Given Windows' first start at the agents' stop, its server answering with hc here and every agent missing, no project yet,",
    () {
      late FakeBackend backend;

      setUp(
        () =>
            backend = FakeBackend(described: FakeAgents.registry, projects: [])
              ..machine = readingWith(missing: everyAgentMissing),
      );

      testWidgets('when + is clicked, '
          "then a new chat's composer shows in the stop's place.", (
        tester,
      ) async {
        await startFirst(tester, backend);
        await letItMove(tester);

        await tapPlus(tester);
        await letItMove(tester);

        expect(composerField.hitTestable(), findsOneWidget);
      }, variant: windows);

      testWidgets('when + is clicked, and Projects chosen, '
          "then the agents' stop shows again.", (tester) async {
        await startFirst(tester, backend);
        await letItMove(tester);

        await tapPlus(tester);
        await letItMove(tester);
        await tester.tap(viewLink('Projects'));
        await letItMove(tester);

        expect(firstSays(tester), pickOnWindows);
      }, variant: windows);

      testWidgets('when Bring in is clicked in the rail, '
          "then Bring in shows in the stop's place.", (tester) async {
        await startFirst(tester, backend);
        await letItMove(tester);

        await tester.tap(railBringIn);
        await letItMove(tester);

        expect(find.byType(BringInView), findsOneWidget);
      }, variant: windows);

      testWidgets('when Bring in is clicked in the rail, and Not now, '
          "then the agents' stop shows again.", (tester) async {
        await startFirst(tester, backend);
        await letItMove(tester);

        await tester.tap(railBringIn);
        await letItMove(tester);
        await tester.tap(bringInButton('Not now'));
        await letItMove(tester);

        expect(firstSays(tester), pickOnWindows);
      }, variant: windows);
    },
  );

  group(
    "Given Windows' first start at the agents' stop, its server answering with hc here and every agent missing, the project larch,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = FakeBackend(
          described: FakeAgents.registry,
          projects: [Projects.larch],
        )..machine = readingWith(missing: everyAgentMissing),
      );

      testWidgets('when Projects is chosen, '
          "then larch's overview shows in the stop's place.", (tester) async {
        await startFirst(tester, backend);
        await letItMove(tester);

        await tester.tap(viewLink('Projects'));
        await letItMove(tester);

        expect(find.byType(ProjectOverview), findsOneWidget);
      }, variant: windows);

      testWidgets('when Projects is chosen, then Chats, '
          "then the agents' stop shows again.", (tester) async {
        await startFirst(tester, backend);
        await letItMove(tester);

        await tester.tap(viewLink('Projects'));
        await letItMove(tester);
        await tester.tap(viewLink('Chats'));
        await letItMove(tester);

        expect(firstSays(tester), pickOnWindows);
      }, variant: windows);
    },
  );

  group(
    "Given Windows' first start, its server answering with hc and Grok Build here, Grok Build signed out, signing in with a Cursor account or a Grok account, the other agents missing,",
    () {
      late FakeBackend backend;
      late OpenedLinks links;

      setUp(() {
        backend = notAnsweringYet();
        links = OpenedLinks();
      });

      /// What the server reads of this machine: Grok Build here, its login
      /// not, with its two kinds of account.
      Machine grokSignedOut() => readingWith(
        missing: [claudeMissing, codexMissing, antigravityMissing],
        signedOut: [grok],
        signInWays: grokWays,
      );

      testWidgets(
        'when it shows, '
        'then it asks to sign in to Grok Build, over a tile for each kind of account, in its order, and Another agent.',
        (tester) async {
          await startFirst(tester, backend, overrides: [links.override]);

          await answerWith(tester, backend, grokSignedOut());
          await letItMove(tester);

          expect(firstSays(tester), [
            'Sign in to Grok Build',
            "With your own plan, on its maker's page in your browser. Ruddr "
                'never sees your password.',
            'Cursor account',
            'Grok account',
            'Another agent',
          ]);
        },
        variant: windows,
      );

      testWidgets(
        'when Cursor account is clicked, '
        "then the server is asked for Grok Build's sign-in with a Cursor account.",
        (tester) async {
          await startFirst(tester, backend, overrides: [links.override]);
          await answerWith(tester, backend, grokSignedOut());

          await tester.tap(firstButton('Cursor account'));
          await letItMove(tester);

          expect(backend.agentSignIns, [(grok, 'cursor')]);
        },
        variant: windows,
      );

      testWidgets(
        'when Grok account is clicked, '
        "then the server is asked for Grok Build's sign-in with a Grok account.",
        (tester) async {
          await startFirst(tester, backend, overrides: [links.override]);
          await answerWith(tester, backend, grokSignedOut());

          await tester.tap(firstButton('Grok account'));
          await letItMove(tester);

          expect(backend.agentSignIns, [(grok, 'grok')]);
        },
        variant: windows,
      );

      testWidgets(
        'when Cursor account is clicked, '
        "then Sign in, in your browser… and Cancel stand in the tiles' place.",
        (tester) async {
          await startFirst(tester, backend, overrides: [links.override]);
          await answerWith(tester, backend, grokSignedOut());

          await tester.tap(firstButton('Cursor account'));
          await letItMove(tester);

          expect(firstSays(tester).skip(2), [
            'Sign in, in your browser…',
            'Cancel',
          ]);
        },
        variant: windows,
      );

      testWidgets('when Cursor account is clicked, then Cancel, '
          'then both tiles stand again, over Another agent.', (tester) async {
        await startFirst(tester, backend, overrides: [links.override]);
        await answerWith(tester, backend, grokSignedOut());

        await tester.tap(firstButton('Cursor account'));
        await letItMove(tester);
        await tester.tap(firstButton('Cancel'));
        await letItMove(tester);

        expect(firstSays(tester).skip(2), [
          'Cursor account',
          'Grok account',
          'Another agent',
        ]);
      }, variant: windows);
    },
  );

  group(
    "Given Windows' first start, its server answering with hc's install failed, as its installer did, every agent missing,",
    () {
      late FakeBackend backend;

      setUp(() => backend = notAnsweringYet());

      /// What the server reads of this machine: hc's install failed.
      Machine hcFailed() => readingWith(
        missing: [hcGap, ...everyAgentMissing],
        adding: const MachineAdding(
          'hc',
          failed:
              'Its installer failed. Install it in a terminal, and Ruddr finds '
              'it.',
        ),
      );

      testWidgets(
        'when it shows, '
        "then it says hc couldn't be installed, and what to do, with Try again.",
        (tester) async {
          await startFirst(tester, backend);

          await answerWith(tester, backend, hcFailed());
          await letItMove(tester);

          expect(firstSays(tester), [
            'Setting up Ruddr',
            "hc couldn't be installed · Its installer failed. Install it in a "
                'terminal, and Ruddr finds it.',
            'Try again',
          ]);
        },
        variant: windows,
      );

      testWidgets('when Try again is clicked, '
          'then the server is asked to add hc.', (tester) async {
        await startFirst(tester, backend);
        await answerWith(tester, backend, hcFailed());

        await tester.tap(firstButton('Try again'));
        await letItMove(tester);

        expect(backend.added, ['hc']);
      }, variant: windows);

      testWidgets('when Try again is clicked, '
          'then it says Setting up Ruddr again, with nothing to press.', (
        tester,
      ) async {
        await startFirst(tester, backend);
        await answerWith(tester, backend, hcFailed());

        await tester.tap(firstButton('Try again'));
        await letItMove(tester);

        expect(firstSays(tester), ruddrOnWindows);
      }, variant: windows);

      testWidgets(
        'when Try again is clicked, and hc goes in before a reading tells its add, the next reading telling hc here and no add, '
        'then it goes on to your agent (A459; round 1).',
        (tester) async {
          await startFirst(tester, backend);
          await answerWith(tester, backend, hcFailed());
          backend.addTold = Completer<void>().future;

          await tester.tap(firstButton('Try again'));
          await letItMove(tester);
          await answerWith(
            tester,
            backend,
            readingWith(missing: everyAgentMissing),
          );
          await letItMove(tester);

          expect(firstSays(tester), pickOnWindows);
        },
        variant: windows,
      );
    },
  );

  group(
    "Given Windows' first start, its server answering with every agent missing and hc's core not answering, its start refused, hc server start ended with 1,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = notAnsweringYet()
          ..coreStartRefused =
              "hc didn't start. Try again, or run `hc server start` in a "
              'terminal.';
      });

      testWidgets(
        'when it shows, '
        "then it says hc's core couldn't start, with Try again, in the foot's place.",
        (tester) async {
          await startFirst(tester, backend);

          await answerWith(
            tester,
            backend,
            readingWith(missing: everyAgentMissing, coreAnswers: false),
          );
          await letItMove(tester);

          expect(
            [firstSays(tester), footSays(tester)],
            [
              ['Setting up Ruddr', "hc's core couldn't start.", 'Try again'],
              isNull,
            ],
          );
        },
        variant: windows,
      );

      testWidgets('when Try again is clicked, '
          "then it says so in the server's words alone, with Try again.", (
        tester,
      ) async {
        await startFirst(tester, backend);
        await answerWith(
          tester,
          backend,
          readingWith(missing: everyAgentMissing, coreAnswers: false),
        );
        await letItMove(tester);

        await tester.tap(firstButton('Try again'));
        await letItMove(tester);

        expect(firstSays(tester), [
          'Setting up Ruddr',
          "hc didn't start. Try again, or run `hc server start` in a "
              'terminal.',
          'Try again',
        ]);
      }, variant: windows);

      testWidgets('when Try again is clicked, then Try again again, '
          'then the server is asked twice to start its core.', (tester) async {
        await startFirst(tester, backend);
        await answerWith(
          tester,
          backend,
          readingWith(missing: everyAgentMissing, coreAnswers: false),
        );
        await letItMove(tester);

        await tester.tap(firstButton('Try again'));
        await letItMove(tester);
        await tester.tap(firstButton('Try again'));
        await letItMove(tester);

        expect(backend.coreStarts, 2);
      }, variant: windows);
    },
  );

  group("Given Windows' first start, its server adding hc, every agent missing,", () {
    late FakeBackend backend;

    setUp(() {
      backend = notAnsweringYet();
    });

    /// The server adds hc, every agent missing.
    Future<void> addsHc(WidgetTester tester) async {
      await startFirst(tester, backend);
      await answerWith(
        tester,
        backend,
        readingWith(
          missing: [hcGap, ...everyAgentMissing],
          adding: const MachineAdding('hc', attempt: 1),
        ),
      );
      await letItMove(tester);
    }

    /// hc is in, and its core didn't start, for [why].
    Future<void> coreFails(WidgetTester tester, {required String why}) async {
      await answerWith(
        tester,
        backend,
        readingWith(
          missing: everyAgentMissing,
          coreAnswers: false,
          coreFailure: why,
        ),
      );
      await letItMove(tester);
    }

    testWidgets(
      "when hc is in and its core didn't start, as no systemd user manager answers, "
      "then it says why, with Try again, before any was clicked.",
      (tester) async {
        await addsHc(tester);

        await coreFails(tester, why: 'no systemd user manager answers');

        expect(
          [firstSays(tester), backend.coreStarts],
          [
            [
              'Setting up Ruddr',
              "No systemd user manager answers.",
              'Try again',
            ],
            0,
          ],
        );
      },
      variant: windows,
    );

    testWidgets(
      "when hc is in and its core didn't start, as no systemd user manager answers, and Try again starts it, "
      'then it goes on to your agent.',
      (tester) async {
        await addsHc(tester);
        await coreFails(tester, why: 'no systemd user manager answers');

        await tester.tap(firstButton('Try again'));
        await letItMove(tester);

        expect(firstSays(tester), pickOnWindows);
      },
      variant: windows,
    );

    testWidgets(
      "when hc is in and its core didn't start, as no systemd user manager answers, and Try again fails as hc server start ended with 1, "
      "then it says that hc server start ended with 1, with Try again.",
      (tester) async {
        backend.coreStartRefused = 'hc server start ended with 1';
        await addsHc(tester);
        await coreFails(tester, why: 'no systemd user manager answers');

        await tester.tap(firstButton('Try again'));
        await letItMove(tester);

        expect(firstSays(tester), [
          'Setting up Ruddr',
          "hc server start ended with 1.",
          'Try again',
        ]);
      },
      variant: windows,
    );
  });

  group(
    "Given Linux's first start, carrying the server b7, none found as the window started, systemd with no unit of its,",
    () {
      late FakeBackend backend;
      late FakeServerSetup setup;

      setUp(() {
        backend = notAnsweringYet();
        setup = FakeServerSetup();
      });

      testWidgets(
        "when install.sh ends, and the server answers with hc and Claude here, Claude signed in, as hc's core starts, "
        "then Ruddr's stop stands, no new chat opened before the core answers.",
        (tester) async {
          setup.held = Completer();
          await startFirst(
            tester,
            backend,
            overrides: linuxCarrying('b7', setup: setup, found: false),
          );

          setup.held!.complete();
          await letItMove(tester);
          await answerWith(
            tester,
            backend,
            readingWith(
              missing: [codexMissing, antigravityMissing, grokMissing],
              coreAnswers: false,
            ),
          );
          await letItMove(tester);

          expect(
            (says: firstSays(tester).firstOrNull, chat: newChatOn(tester)),
            (says: 'Setting up Ruddr', chat: null),
          );
        },
        variant: TargetPlatformVariant.only(TargetPlatform.linux),
      );

      testWidgets(
        "when install.sh ends, the server answers with hc and Claude here, Claude signed in, as hc's core starts, and the core's time passes with no answer, "
        "then Ruddr's stop says hc's core couldn't start, with Try again, no new chat opened.",
        (tester) async {
          setup.held = Completer();
          await startFirst(
            tester,
            backend,
            overrides: linuxCarrying('b7', setup: setup, found: false),
          );

          setup.held!.complete();
          await letItMove(tester);
          await answerWith(
            tester,
            backend,
            readingWith(
              missing: [codexMissing, antigravityMissing, grokMissing],
              coreAnswers: false,
            ),
          );
          await letItMove(tester);
          await tester.pump(StartStep.core.within);
          await letItMove(tester);

          expect(
            [firstSays(tester), newChatOn(tester)],
            [
              ['Setting up Ruddr', "hc's core couldn't start.", 'Try again'],
              isNull,
            ],
          );
        },
        variant: TargetPlatformVariant.only(TargetPlatform.linux),
      );

      testWidgets(
        'when install.sh fails, curl: (6) Could not resolve host, '
        "then it says Ruddr's server couldn't be installed, in install.sh's words, with Try again.",
        (tester) async {
          setup.failure = const SetupFailed('curl: (6) Could not resolve host');

          await startFirst(
            tester,
            backend,
            overrides: linuxCarrying('b7', setup: setup, found: false),
          );
          await letItMove(tester);

          expect(firstSays(tester), [
            'Setting up Ruddr',
            "Ruddr's server couldn't be installed · curl: (6) Could not resolve host.",
            'Try again',
          ]);
        },
        variant: TargetPlatformVariant.only(TargetPlatform.linux),
      );

      testWidgets(
        'when install.sh fails, curl: (6) Could not resolve host, and Try again is clicked, '
        'then install.sh runs again.',
        (tester) async {
          setup.failure = const SetupFailed('curl: (6) Could not resolve host');
          await startFirst(
            tester,
            backend,
            overrides: linuxCarrying('b7', setup: setup, found: false),
          );
          await letItMove(tester);

          await tester.tap(firstButton('Try again'));
          await letItMove(tester);

          expect(setup.installs, [null, null]);
        },
        variant: TargetPlatformVariant.only(TargetPlatform.linux),
      );

      testWidgets(
        'when install.sh runs, and 600 ms pass, '
        "then the foot says nothing of it, Ruddr's stop saying it in the chat's place.",
        (tester) async {
          setup.held = Completer();
          await startFirst(
            tester,
            backend,
            overrides: linuxCarrying('b7', setup: setup, found: false),
          );

          await tester.pump(const Duration(milliseconds: 600));

          expect(
            (foot: footSays(tester), first: firstMinutes.evaluate().length),
            (foot: null, first: 1),
          );
        },
        variant: TargetPlatformVariant.only(TargetPlatform.linux),
      );
    },
  );

  group(
    'Given a later start, a server of Ruddr\'s having answered here before, and not yet now,',
    () {
      late FakeBackend backend;

      setUp(() => backend = notAnsweringYet());

      testWidgets('when the window opens, '
          'then no first minutes show.', (tester) async {
        await startFirst(tester, backend, later: true);

        expect(firstMinutes, findsNothing);
      }, variant: windows);

      testWidgets(
        'when the server answers with no chat, hc here and every agent missing, '
        'then it asks which agent you use, the stop left.',
        (tester) async {
          await startFirst(tester, backend, later: true);

          await answerWith(
            tester,
            backend,
            readingWith(missing: everyAgentMissing),
          );
          await letItMove(tester);

          expect(firstSays(tester), pickOnWindows);
        },
        variant: windows,
      );

      testWidgets(
        'when the server answers with no chat, hc and Claude here, Claude signed in, '
        'then a new chat opens on Claude, with no first minutes (L633).',
        (tester) async {
          await startFirst(tester, backend, later: true);

          await answerWith(
            tester,
            backend,
            readingWith(
              missing: [codexMissing, antigravityMissing, grokMissing],
            ),
          );
          await letItMove(tester);

          expect(
            (first: firstMinutes.evaluate().length, chat: newChatOn(tester)),
            (first: 0, chat: AgentKind.claude),
          );
        },
        variant: windows,
      );
    },
  );

  testWidgets(
    "Given a later start, a server of Ruddr's having answered here before, which holds Map tiles' chat, "
    'when the server answers with hc here and every agent missing, '
    'then no first minutes show.',
    (tester) async {
      final backend = FakeBackend(
        chats: [MadeUp.mapTiles],
        described: FakeAgents.registry,
      )..firstReading = Completer<void>().future;
      await startFirst(tester, backend, later: true);

      await answerWith(
        tester,
        backend,
        readingWith(missing: everyAgentMissing),
      );
      await letItMove(tester);

      expect(firstMinutes, findsNothing);
    },
    variant: windows,
  );
}
