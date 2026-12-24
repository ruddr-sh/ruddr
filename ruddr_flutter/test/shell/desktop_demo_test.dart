import 'dart:io' show File;

import 'package:flutter/services.dart' show LogicalKeyboardKey, MethodCall;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/app.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/demo/demo_root.dart';
import 'package:ruddr_flutter/src/demo/demo_world.dart';
import 'package:ruddr_flutter/src/model/chat.dart' show AgentKind;
import 'package:ruddr_flutter/src/model/call.dart';
import 'package:ruddr_flutter/src/model/machine.dart';
import 'package:ruddr_flutter/src/shell/chat_area.dart' show ChatArea;
import 'package:ruddr_flutter/src/shell/chat_list.dart' show ChatRow;
import 'package:ruddr_flutter/src/shell/decision_view.dart' show DecisionPane;
import 'package:ruddr_flutter/src/shell/first_minutes.dart';
import 'package:ruddr_flutter/src/shell/handed_view.dart'
    show handedViewProvider;
import 'package:ruddr_flutter/src/shell/live_pages.dart' show livePagesProvider;
import 'package:ruddr_flutter/src/shell/message_text.dart'
    show launchLinkProvider;
import 'package:ruddr_flutter/src/shell/rail_choices.dart'
    show railChoicesAtStartProvider, railChoicesFileProvider;
import 'package:ruddr_flutter/src/shell/side_widths.dart';
import 'package:ruddr_flutter/src/shell/sign_in_start.dart';
import 'package:ruddr_flutter/src/shell/status_bar.dart';
import 'package:ruddr_flutter/src/shell/system_notifications.dart'
    show systemNotificationsProvider;
import 'package:ruddr_flutter/src/shell/theme_choice.dart';
import 'package:ruddr_flutter/src/shell/window_frame.dart';
import 'package:ruddr_flutter/src/shell/window_place.dart';
import 'package:ruddr_flutter/src/shell/wsl.dart' show wslDistroAtStartProvider;
import 'package:ruddr_flutter/src/widgets/toggle_switch.dart' show ToggleSwitch;
import 'package:url_launcher/url_launcher.dart' show LaunchMode;

import '../support/app.dart'
    show
        FakeFrame,
        inChatArea,
        openDecision,
        readDecisions,
        sendFromComposer,
        showChat;
import '../support/calls.dart' show FakeNotifications;
import '../support/captures.dart' show paintWindow;
import '../support/chat_filter.dart'
    show KeptRailChoices, filterButton, filterPanel;
import '../support/decision_panel.dart' show footButton, inPanel;
import '../support/desktop_roots.dart';
import '../support/first_minutes.dart';
import '../support/handed_view.dart' show FakeHandedView, letItRest;
import '../support/keys.dart' show pressKey;
import '../support/motion.dart' show eachFrame, motionLimit, stepsEachFrameTo;
import '../support/registry.dart';
import '../support/side_lines.dart' show dragMouse, railLineOf;
import '../support/system.dart' show setReducedMotion, setSystemBrightness;
import '../support/server_setup.dart' show FakeServerSetup;
import '../support/wsl_pc.dart';
import 'feedback_test.dart' show answerSheet, sendIt;
import 'first_minutes_test.dart'
    show
        antigravityMissing,
        claudeMissing,
        codexMissing,
        everyAgentMissing,
        grokMissing,
        pickOnWindows,
        ruddrOnWindows,
        signInToCodex,
        windows;
import 'window_frame_test.dart' show answerScreens, reportWindow, windowChannel;

// Try a demo opens in the desktop's window too, from each stop of a first
// start, with Leave at its foot (A402; startup.md, *The first minutes*;
// phone.md, *A demo*; page 104 v4, section first): the desktop's shell on
// a root of its own over the demo's backend, as the phone's is, its band
// in the status bar's place; Leave goes back to the stop you left, which
// has moved on with what went on behind the demo; and nothing in it
// reaches outside the window.

/// The words of Try a demo, as a stop's words end with them.
const tryDemoWords = FirstMinutesView.tryDemoLabel;

/// What Ruddr's stop says on a Mac while it works.
const ruddrOnMac = [
  'Setting up Ruddr',
  'Its server, on this Mac. Then it looks for your agents.',
];

/// What Ruddr's stop says on Linux while it works.
const ruddrOnLinux = [
  'Setting up Ruddr',
  'Its server, on this PC. Then it looks for your agents.',
];

/// How many times the open chat of the demo draws [words].
int inDemoChat(String words) => find
    .descendant(
      of: find.byType(ChatArea),
      matching: find.textContaining(words, findRichText: true),
    )
    .evaluate()
    .length;

/// Lets [beats] of the demo's agents pass, and what they bring draw.
Future<void> letBeatsPass(WidgetTester tester, int beats) async {
  for (var beat = 0; beat < beats; beat++) {
    await tester.pump(const Duration(seconds: 1));
  }
  await tester.pump();
  await tester.pump(motionLimit);
}

/// The app of the root that shows, the window's or the demo's.
Finder get shownApp => find.byType(RuddrApp);

/// The last frame of the root that went, under the one that comes.
Finder get wentFrame => find.byKey(const ValueKey(#went));

/// How opaque what [finder] finds stands, as its root comes or goes.
double opacityOf(WidgetTester tester, Finder finder) => tester
    .widget<Opacity>(
      find.ancestor(of: finder, matching: find.byType(Opacity)).first,
    )
    .opacity;

/// Whether the last frame of the root that went stands, whole, as it
/// has no fade of its own: the root that comes fades in over it.
bool wentStands() => wentFrame.evaluate().isNotEmpty;

/// Whether the whole window stands opaque, nothing under it showing
/// through, after each frame until [time] has passed, a screen's frame
/// apart, as [eachFrame] reads (mechanics only).
Future<List<bool>> opaqueEachFrame(WidgetTester tester, Duration time) async {
  const frame = Duration(milliseconds: 16);
  final seen = <bool>[];
  for (var passed = Duration.zero; passed < time; passed += frame) {
    await tester.pump(frame);
    seen.add((await paintWindow(tester)).opaque);
  }
  return seen;
}

/// Whether the list shows a chat named [name].
bool listed(String name) =>
    find.textContaining(name, findRichText: true).evaluate().isNotEmpty;

/// What the server reads of this machine: Codex here, its login not.
Machine codexSignedOut() => readingWith(
  missing: [claudeMissing, antigravityMissing, grokMissing],
  signedOut: [AgentKind.codex],
);

/// What the server reads of this machine: Grok Build here, its login not,
/// with its two kinds of account.
Machine grokSignedOut() => readingWith(
  missing: [claudeMissing, codexMissing, antigravityMissing],
  signedOut: [grok],
  signInWays: grokWays,
);

/// What the server reads of this machine: hc's install failed.
Machine hcFailed() => readingWith(
  missing: [hcGap, ...everyAgentMissing],
  adding: const MachineAdding('hc', failed: "There's no curl on PATH."),
);

/// A theme file that holds in memory what it's given to keep.
class _KeptTheme extends ThemeChoiceFile {
  _KeptTheme() : super(File('kept-in-memory'));

  final written = <ThemeChoice>[];

  @override
  Future<ThemeChoice> read() async => ThemeChoice.auto;

  @override
  Future<void> write(ThemeChoice choice) async => written.add(choice);
}

/// A place file that holds in memory what it's given to keep.
class _KeptPlace extends PlaceFile {
  _KeptPlace() : super(File('kept-in-memory'));

  final written = <WindowPlace>[];

  @override
  Future<WindowPlace?> read() async => null;

  @override
  Future<void> write(WindowPlace place) async => written.add(place);
}

/// Answers window_manager as a restored window at rest would, at 0, 0, 1280
/// by 800, until the test ends.
void answerWindowAt(WidgetTester tester) {
  final messenger = tester.binding.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(
    windowChannel,
    (MethodCall call) async => switch (call.method) {
      'getBounds' => {'x': 0.0, 'y': 0.0, 'width': 1280.0, 'height': 800.0},
      _ => false,
    },
  );
  addTearDown(() => messenger.setMockMethodCallHandler(windowChannel, null));
}

void main() {
  group("Given Ruddr's first start on a PC with no WSL,", () {
    late WslPc pc;

    setUp(() => pc = WslPc(withWsl: false, defaultName: null));

    testWidgets('when the window opens, '
        "then WSL's stop offers Install WSL, then Try a demo (A465).", (
      tester,
    ) async {
      await startFirstRoots(
        tester,
        notAnsweringYet(),
        overrides: windowsOn(pc, FakeServerSetup()),
      );
      await letItMove(tester);

      expect(firstSays(tester).skip(2), ['Install WSL', tryDemoWords]);
    }, variant: windows);

    testWidgets('when Install WSL is clicked, '
        'then Try a demo stands beside Windows is asking you… (A465).', (
      tester,
    ) async {
      await startFirstRoots(
        tester,
        notAnsweringYet(),
        overrides: windowsOn(pc, FakeServerSetup()),
      );
      await letItMove(tester);

      await press(tester, 'Install WSL');

      expect(firstSays(tester).skip(2), [
        'Windows is asking you…',
        tryDemoWords,
      ]);
    }, variant: windows);

    testWidgets('when you say Yes to Windows, '
        'then Installing WSL offers Try a demo alone (A465).', (tester) async {
      await startFirstRoots(
        tester,
        notAnsweringYet(),
        overrides: windowsOn(pc, FakeServerSetup()),
      );
      await letItMove(tester);
      await press(tester, 'Install WSL');

      pc.youSayYes();
      await letItMove(tester);

      expect(
        [firstSays(tester).first, firstSays(tester).skip(2)],
        [
          'Installing WSL',
          [tryDemoWords],
        ],
      );
    }, variant: windows);
  });

  testWidgets(
    "Given Ruddr's first start on a PC with WSL and no distro in it, "
    'when Install WSL is clicked, then Try a demo as Ubuntu downloads, Ubuntu is in, and Leave is clicked, '
    "then WSL's stop has moved on to Ruddr's, its server set up in Ubuntu (A465).",
    (tester) async {
      final setup = FakeServerSetup();
      final pc = WslPc(defaultName: null);
      await startFirstRoots(
        tester,
        notAnsweringYet(),
        overrides: windowsOn(pc, setup),
      );
      await letItMove(tester);
      await press(tester, 'Install WSL');
      await tryTheDemo(tester);

      pc.ubuntuIsIn();
      await letTheRootsMove(tester);
      await letTheRootsMove(tester);
      await leaveTheDemo(tester);

      expect(
        [firstSays(tester), setup.installs.length],
        [
          [...ruddrOnWindows, tryDemoWords],
          1,
        ],
      );
    },
    variant: windows,
  );

  group(
    "Given Windows' first start, no build of Ruddr run here before, its server not answering yet,",
    () {
      late FakeBackend backend;

      setUp(() => backend = notAnsweringYet());

      testWidgets('when the window opens, '
          "then Ruddr's stop offers Try a demo under its words.", (
        tester,
      ) async {
        await startFirstRoots(tester, backend);

        expect(firstSays(tester), [...ruddrOnWindows, tryDemoWords]);
      }, variant: windows);

      testWidgets(
        'when Try a demo is clicked, '
        "then the window shows the demo, its band in the status bar's place.",
        (tester) async {
          await startFirstRoots(tester, backend);

          await tryTheDemo(tester);

          expect(
            (
              band: demoBand.evaluate().length,
              bar: find.byType(StatusBar).evaluate().length,
              first: firstMinutes.evaluate().length,
            ),
            (band: 1, bar: 0, first: 0),
          );
        },
        variant: windows,
      );

      testWidgets('when Try a demo is clicked, '
          "then the demo's chats on its made-up projects stand in the list.", (
        tester,
      ) async {
        await startFirstRoots(tester, backend);

        await tryTheDemo(tester);

        expect(
          (
            mapTiles: listed('Map tiles'),
            search: listed('Search'),
            releaseNotes: listed('Release notes'),
          ),
          (mapTiles: true, search: true, releaseNotes: true),
        );
      }, variant: windows);

      testWidgets(
        'when Try a demo is clicked, '
        "then the demo opens on Release notes, its decision docked beside it, waiting on you (opens-on/p1 A).",
        (tester) async {
          await startFirstRoots(tester, backend);

          await tryTheDemo(tester);
          await readDecisions(tester);

          final pane = tester.widget<DecisionPane>(find.byType(DecisionPane));
          expect(inChatArea('Release notes'), findsOneWidget);
          expect(
            (pane.id, pane.expanded),
            (DemoWorld.releaseNotesLayoutId, false),
          );
          expect(inPanel(find.text('Waits on you')), findsOneWidget);
        },
        variant: windows,
      );

      testWidgets(
        'when Try a demo is clicked, '
        "then Release notes' row stands second in the list, where what needs you puts it, under Map tiles', which asks Allow? (page 121).",
        (tester) async {
          await startFirstRoots(tester, backend);

          await tryTheDemo(tester);
          await readDecisions(tester);

          expect(
            [
              for (final row in tester.widgetList<ChatRow>(
                find.byType(ChatRow),
              ))
                row.chat.name,
            ].take(3),
            ['Map tiles', 'Release notes', 'Docs pass'],
          );
        },
        variant: windows,
      );

      testWidgets('when Try a demo is clicked, then Leave, '
          "then Ruddr's stop shows again.", (tester) async {
        await startFirstRoots(tester, backend);
        await tryTheDemo(tester);

        await leaveTheDemo(tester);

        expect(firstSays(tester), [...ruddrOnWindows, tryDemoWords]);
      }, variant: windows);

      testWidgets(
        'when Try a demo is clicked, the server answers with hc here and every agent missing, and Leave is clicked, '
        'then it asks which agent you use.',
        (tester) async {
          await startFirstRoots(tester, backend);
          await tryTheDemo(tester);
          await answerWith(
            tester,
            backend,
            readingWith(missing: everyAgentMissing),
          );

          await leaveTheDemo(tester);

          expect(firstSays(tester), [...pickOnWindows, tryDemoWords]);
        },
        variant: windows,
      );

      testWidgets(
        'when Try a demo is clicked, '
        "then the demo fades in at each frame as it rises from below to its place, over the last frame of Ruddr's stop, which stands until the demo has come.",
        (tester) async {
          await startFirstRoots(tester, backend);

          await tester.tap(tryDemo);
          final seen = await eachFrame(
            tester,
            motionLimit,
            () => (
              opacity: opacityOf(tester, shownApp),
              top: tester.getTopLeft(shownApp).dy,
              went: wentStands(),
            ),
          );

          expect(
            [
              [for (final frame in seen) frame.opacity],
              [for (final frame in seen) frame.top],
              [for (final frame in seen) frame.went],
            ],
            [
              stepsEachFrameTo(1),
              stepsEachFrameTo(0),
              [for (final frame in seen) frame.opacity < 1],
            ],
          );
        },
        variant: windows,
      );

      testWidgets(
        'when Try a demo is clicked, then Leave, '
        "then Ruddr's stop fades in at each frame as it comes back down from above, over the demo's last frame, which stands until the stop has come.",
        (tester) async {
          await startFirstRoots(tester, backend);
          await tryTheDemo(tester);

          await tester.tap(leave);
          final seen = await eachFrame(
            tester,
            motionLimit,
            () => (
              opacity: opacityOf(tester, shownApp),
              top: tester.getTopLeft(shownApp).dy,
              demo: wentStands(),
            ),
          );

          expect(
            [
              [for (final frame in seen) frame.opacity],
              [for (final frame in seen) frame.top],
              [for (final frame in seen) frame.demo],
            ],
            [
              stepsEachFrameTo(1),
              stepsEachFrameTo(0),
              [for (final frame in seen) frame.opacity < 1],
            ],
          );
        },
        variant: windows,
      );
    },
  );

  group(
    "Given Windows' first start, no build of Ruddr run here before, its server not answering yet, and the system's light theme,",
    () {
      late FakeBackend backend;

      setUp(() => backend = notAnsweringYet());

      testWidgets(
        'when Try a demo is clicked, '
        'then the window stands opaque at each frame as the demo comes, nothing under it showing through.',
        (tester) async {
          setSystemBrightness(tester, Brightness.light);
          await startFirstRoots(tester, backend);

          await tester.tap(tryDemo);
          final opaque = await opaqueEachFrame(tester, motionLimit);

          expect(opaque, allOf(isNotEmpty, everyElement(isTrue)));
        },
        variant: windows,
      );

      testWidgets(
        'when Try a demo is clicked, then Leave, '
        "then the window stands opaque at each frame as Ruddr's stop comes back, nothing under it showing through.",
        (tester) async {
          setSystemBrightness(tester, Brightness.light);
          await startFirstRoots(tester, backend);
          await tryTheDemo(tester);

          await tester.tap(leave);
          final opaque = await opaqueEachFrame(tester, motionLimit);

          expect(opaque, allOf(isNotEmpty, everyElement(isTrue)));
        },
        variant: windows,
      );
    },
  );

  group(
    "Given Windows' first start, no build of Ruddr run here before, its server not answering yet, and reduced motion,",
    () {
      late FakeBackend backend;

      setUp(() => backend = notAnsweringYet());

      testWidgets('when Try a demo is clicked, '
          'then the next frame shows the demo whole, the stop behind it.', (
        tester,
      ) async {
        setReducedMotion(tester);
        await startFirstRoots(tester, backend);

        await tester.tap(tryDemo);
        await tester.pump();

        expect(
          (
            demo: opacityOf(tester, find.byType(RuddrApp)),
            first: firstMinutes.evaluate().length,
          ),
          (demo: 1.0, first: 0),
        );
      }, variant: windows);
    },
  );

  group(
    "Given Windows' first start at the agents' stop, its server answering with hc here and every agent missing,",
    () {
      late FakeBackend backend;

      setUp(() => backend = notAnsweringYet());

      testWidgets('when it shows, '
          'then Try a demo stands under the tiles.', (tester) async {
        await startFirstRoots(tester, backend);

        await answerWith(
          tester,
          backend,
          readingWith(missing: everyAgentMissing),
        );
        await letItMove(tester);

        expect(firstSays(tester), [...pickOnWindows, tryDemoWords]);
      }, variant: windows);

      testWidgets('when Try a demo is clicked, then Leave, '
          'then it asks which agent you use again.', (tester) async {
        await startFirstRoots(tester, backend);
        await answerWith(
          tester,
          backend,
          readingWith(missing: everyAgentMissing),
        );
        await letItMove(tester);
        await tryTheDemo(tester);

        await leaveTheDemo(tester);

        expect(firstSays(tester), [...pickOnWindows, tryDemoWords]);
      }, variant: windows);

      testWidgets(
        "when Codex's tile is clicked, Try a demo, the server reads Codex installed and signed out, and Leave is clicked, "
        'then it asks you to sign in to Codex.',
        (tester) async {
          await startFirstRoots(tester, backend);
          await answerWith(
            tester,
            backend,
            readingWith(missing: everyAgentMissing),
          );
          await letItMove(tester);
          await tester.tap(tileOf('Codex'));
          await letItMove(tester);
          await tryTheDemo(tester);
          await answerWith(tester, backend, codexSignedOut());

          await leaveTheDemo(tester);

          expect(firstSays(tester), [...signInToCodex, tryDemoWords]);
        },
        variant: windows,
      );
    },
  );

  group(
    "Given Windows' first start, its server answering with hc and Codex here, Codex signed out, the other agents missing,",
    () {
      late FakeBackend backend;

      setUp(() => backend = notAnsweringYet());

      testWidgets(
        'when Try a demo is clicked, then Leave, '
        'then it asks you to sign in to Codex again, Try a demo after Sign in and Another agent.',
        (tester) async {
          await startFirstRoots(tester, backend);
          await answerWith(tester, backend, codexSignedOut());
          await letItMove(tester);
          await tryTheDemo(tester);

          await leaveTheDemo(tester);

          expect(firstSays(tester), [...signInToCodex, tryDemoWords]);
        },
        variant: windows,
      );
    },
  );

  group(
    "Given Windows' first start, its server answering with hc and Grok Build here, Grok Build signed out, signing in with a Cursor account or a Grok account, the other agents missing,",
    () {
      late FakeBackend backend;

      setUp(() => backend = notAnsweringYet());

      testWidgets(
        'when Try a demo is clicked, then Leave, '
        'then it asks you to sign in to Grok Build again, Another agent and Try a demo under its two kinds of account.',
        (tester) async {
          await startFirstRoots(tester, backend);
          await answerWith(tester, backend, grokSignedOut());
          await letItMove(tester);
          await tryTheDemo(tester);

          await leaveTheDemo(tester);

          expect(firstSays(tester), [
            'Sign in to Grok Build',
            "With your own plan, on its maker's page in your browser. Ruddr "
                'never sees your password.',
            'Cursor account',
            'Grok account',
            'Another agent',
            tryDemoWords,
          ]);
        },
        variant: windows,
      );
    },
  );

  group(
    "Given Windows' first start, its server answering with hc's install failed, There's no curl on PATH., every agent missing,",
    () {
      late FakeBackend backend;

      setUp(() => backend = notAnsweringYet());

      testWidgets(
        'when Try a demo is clicked, then Leave, '
        "then it says hc couldn't be installed again, Try a demo beside Try again.",
        (tester) async {
          await startFirstRoots(tester, backend);
          await answerWith(tester, backend, hcFailed());
          await letItMove(tester);
          await tryTheDemo(tester);

          await leaveTheDemo(tester);

          expect(firstSays(tester), [
            'Setting up Ruddr',
            "hc couldn't be installed: There's no curl on PATH.",
            'Try again',
            tryDemoWords,
          ]);
        },
        variant: windows,
      );
    },
  );

  group(
    "Given a Mac's first start, no build of Ruddr run here before, its server not answering yet,",
    () {
      late FakeBackend backend;

      setUp(() => backend = notAnsweringYet());

      testWidgets('when Try a demo is clicked, then Leave, '
          "then Ruddr's stop shows again, Try a demo under its words.", (
        tester,
      ) async {
        await startFirstRoots(tester, backend);
        await tryTheDemo(tester);

        await leaveTheDemo(tester);

        expect(firstSays(tester), [...ruddrOnMac, tryDemoWords]);
      }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));
    },
  );

  group(
    "Given Linux's first start, no build of Ruddr run here before, its server not answering yet,",
    () {
      late FakeBackend backend;

      setUp(() => backend = notAnsweringYet());

      testWidgets('when Try a demo is clicked, then Leave, '
          "then Ruddr's stop shows again, Try a demo under its words.", (
        tester,
      ) async {
        await startFirstRoots(tester, backend);
        await tryTheDemo(tester);

        await leaveTheDemo(tester);

        expect(firstSays(tester), [...ruddrOnLinux, tryDemoWords]);
      }, variant: TargetPlatformVariant.only(TargetPlatform.linux));
    },
  );

  group(
    "Given Windows' first start in the demo, its server not answering yet,",
    () {
      late FakeBackend backend;

      setUp(() => backend = notAnsweringYet());

      testWidgets(
        'when Search is sent Is search fast enough? and three beats pass, '
        'then its reply says the search passes its lint.',
        (tester) async {
          await startFirstRoots(tester, backend);
          await tryTheDemo(tester);
          await showChat(tester, DemoWorld.searchId);

          await sendFromComposer(tester, 'Is search fast enough?');
          await letBeatsPass(tester, 3);

          expect(inDemoChat('passes its lint'), 1);
        },
        variant: windows,
      );

      testWidgets("when Map tiles' Allow is clicked and three beats pass, "
          'then its reply says the tile tests pass.', (tester) async {
        await startFirstRoots(tester, backend);
        await tryTheDemo(tester);
        await showChat(tester, DemoWorld.mapTilesId);

        await tester.tap(find.text('Allow'));
        await letBeatsPass(tester, 3);

        expect(inDemoChat('The tile tests pass'), 1);
      }, variant: windows);

      testWidgets(
        "when Release notes' decision is answered A and three beats pass, "
        'then its card in the chat reads it settled on A.',
        (tester) async {
          await startFirstRoots(tester, backend);
          await tryTheDemo(tester);
          await showChat(tester, DemoWorld.releaseNotesId);
          openDecision(tester, DemoWorld.releaseNotesLayoutId);
          await tester.pump();
          await tester.pump(motionLimit);

          await tester.tap(inPanel(find.text('One list, newest first')));
          // Answer A unfolds under the box, taking a click once it stands
          // (A424).
          await tester.pump();
          await tester.pump(motionLimit);
          await tester.tap(footButton('Answer A'));
          await letBeatsPass(tester, 3);

          expect(inDemoChat('Settled · A · One list, newest first'), 1);
        },
        variant: windows,
      );
    },
  );

  // What the demo reaches nothing of, outside the window (phone.md, *A
  // demo*; A401's list): each is the window's root's, and the demo's root
  // takes none of it.
  group("Given Windows' first start, its server not answering yet,", () {
    late FakeBackend backend;

    setUp(() => backend = notAnsweringYet());

    testWidgets(
      "when Try a demo is clicked, Search's chat is opened, Feedback is clicked on the band, and the form's Send it is clicked, "
      'then the form is gone, and the toast says "A demo sends nothing", as on the phone (feedback.md; A402\'s answer).',
      (tester) async {
        await startFirstRoots(tester, backend);
        await tryTheDemo(tester);
        await showChat(tester, DemoWorld.searchId);
        await letBeatsPass(tester, 1);
        await tester.tap(bandFeedback);
        await letBeatsPass(tester, 1);

        await tester.tap(sendIt);
        await tester.pump();
        await tester.pump(motionLimit);

        expect(
          (
            form: answerSheet.evaluate().length,
            toast: find.text(demoSendsNothingWords).evaluate().length,
          ),
          (form: 0, toast: 1),
        );
      },
      variant: windows,
    );

    testWidgets(
      "when Try a demo is clicked, Search's chat is sent https://harbor.example/docs, and its link is clicked, "
      'then the toast says the demo opens no web pages, and no live page opens.',
      (tester) async {
        await startFirstRoots(tester, backend);
        await tryTheDemo(tester);
        await showChat(tester, DemoWorld.searchId);
        await sendFromComposer(tester, 'https://harbor.example/docs');
        await letBeatsPass(tester, 3);

        await tester.tap(
          find
              .descendant(
                of: find.byType(ChatArea),
                matching: find.textContaining(
                  'harbor.example',
                  findRichText: true,
                ),
              )
              .last,
        );
        await tester.pump();
        await tester.pump(motionLimit);

        expect(
          (
            toast: find.text(demoOpensNoWebWords).evaluate().length,
            pages: shownContainer(tester).read(livePagesProvider).pages.isEmpty,
          ),
          (toast: 1, pages: true),
        );
      },
      variant: windows,
    );

    testWidgets(
      "when Try a demo is clicked and the demo's door to apps outside Ruddr, which a review's GitHub and a file's VS Code open through, is asked to open a web page in the browser, "
      'then the toast says the demo opens no web pages, and the door answers that nothing opened.',
      (tester) async {
        await startFirstRoots(tester, backend);
        await tryTheDemo(tester);

        final opened = await shownContainer(tester).read(launchLinkProvider)(
          Uri.parse('https://harbor.example/pull/12'),
          mode: LaunchMode.externalApplication,
        );
        await tester.pump();
        await tester.pump(motionLimit);

        expect(
          (
            toast: find.text(demoOpensNoWebWords).evaluate().length,
            opened: opened,
          ),
          (toast: 1, opened: false),
        );
      },
      variant: windows,
    );

    testWidgets(
      "when its window wrote Ruddr's entry in Startup apps, you changed it, and Try a demo is clicked, "
      'then the entry stays as you changed it.',
      (tester) async {
        final registry = MemoryRegistry();
        await startFirstRoots(
          tester,
          backend,
          overrides: [
            wslDistroAtStartProvider.overrideWithValue('Debian'),
            signInStartProvider.overrideWithValue(
              SignInStart(
                registry: registry,
                executable: r'C:\Users\you\AppData\Local\ruddr\ruddr.exe',
              ),
            ),
          ],
        );
        registry.seed(runKey, 'Ruddr', 'as you changed it');

        await tryTheDemo(tester);

        expect(registry.valueOf(runKey, 'Ruddr'), 'as you changed it');
      },
      variant: windows,
    );

    testWidgets(
      "when Try a demo is clicked and a call of Map tiles' Allow? comes behind the window, "
      "then Windows shows no notification of it.",
      (tester) async {
        final notifications = FakeNotifications();
        final demos = await startFirstRoots(
          tester,
          backend,
          frame: FakeFrame(focused: false),
          overrides: [
            systemNotificationsProvider.overrideWithValue(notifications),
          ],
        );
        await tryTheDemo(tester);

        demos.single.call(
          Call(
            id: 7,
            item: CallItem(CallType.approval, DemoWorld.mapTilesId),
            at: DateTime(2026, 12, 21, 18, 4),
            showAs: CallShow.notification,
            chatName: 'Map tiles',
            avatarSeed: 'd1m4',
          ),
        );
        await tester.pump();
        await tester.pump(motionLimit);

        expect(notifications.shown, isEmpty);
      },
      variant: windows,
    );

    testWidgets('when Try a demo is clicked and the window moves, '
        'then the window keeps no place of it.', (tester) async {
      answerWindowAt(tester);
      answerScreens(tester);
      final places = _KeptPlace();
      final frame = await DesktopFrame.start(places: places);
      await startFirstRoots(tester, backend, frame: frame);
      await tryTheDemo(tester);

      await reportWindow(tester, 'moved');
      await tester.pump();

      expect(places.written, isEmpty);
    }, variant: windows);

    testWidgets(
      "when Try a demo is clicked and the line between the list and the chat is dragged 60 to the right, "
      'then the window keeps the widths it opened with.',
      (tester) async {
        final frame = FakeFrame(sideWidths: const SideWidths(rail: 300));
        await startFirstRoots(tester, backend, frame: frame);
        await tryTheDemo(tester);

        await dragMouse(tester, railLineOf(tester), 60);
        await tester.pump(motionLimit);

        expect(frame.sideWidths, const SideWidths(rail: 300));
      },
      variant: windows,
    );

    testWidgets('when Try a demo is clicked and Ctrl+Shift+L turns its theme, '
        'then the theme the device keeps is written nothing.', (tester) async {
      final kept = _KeptTheme();
      await startFirstRoots(
        tester,
        backend,
        overrides: [themeChoiceFileProvider.overrideWithValue(kept)],
      );
      await tryTheDemo(tester);
      await showChat(tester, DemoWorld.searchId);

      await pressKey(tester, LogicalKeyboardKey.keyL, ctrl: true, shift: true);
      await tester.pump();
      await tester.pump(motionLimit);

      expect(kept.written, isEmpty);
    }, variant: windows);

    testWidgets(
      "when Try a demo is clicked, Search is opened in it, and the window rests, "
      'then the view the window keeps for the next start names none of it.',
      (tester) async {
        final kept = FakeHandedView();
        await startFirstRoots(
          tester,
          backend,
          overrides: [handedViewProvider.overrideWithValue(kept)],
        );
        await tryTheDemo(tester);

        await showChat(tester, DemoWorld.searchId);
        await letItRest(tester);

        expect(kept.kept ?? const [], isEmpty);
      },
      variant: windows,
    );

    testWidgets(
      "when Try a demo is clicked and the list's filter turns Group by project, "
      "then the list's choices the device keeps are written nothing.",
      (tester) async {
        final kept = KeptRailChoices();
        await startFirstRoots(
          tester,
          backend,
          overrides: [
            railChoicesFileProvider.overrideWithValue(kept),
            railChoicesAtStartProvider.overrideWithValue(kept.now),
          ],
        );
        await tryTheDemo(tester);

        await tester.tap(filterButton);
        await tester.pump();
        await tester.pump(motionLimit);
        await tester.tap(
          find.descendant(of: filterPanel, matching: find.byType(ToggleSwitch)),
        );
        await tester.pump();
        await tester.pump(motionLimit);

        expect(kept.wroteAny, isFalse);
      },
      variant: windows,
    );
  });
}
