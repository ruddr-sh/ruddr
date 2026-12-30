import 'dart:async';

import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell.dart' show Shell;
import 'package:ruddr_flutter/src/shell/startup.dart'
    show
        FootLine,
        FootLineView,
        FootWslFailed,
        serverFoundAtStartProvider,
        startLineProvider;
import 'package:ruddr_flutter/src/shell/status_bar.dart';
import 'package:ruddr_flutter/src/shell/wsl.dart';
import 'package:ruddr_flutter/src/widgets/zoom.dart';

import '../shell/startup_test.dart' show loseServer;
import '../support/app.dart' show FakeFrame, deliver, drawingClock, pumpApp;
import '../support/first_minutes.dart';
import '../support/machine.dart';
import '../support/machine_fixtures.dart';
import '../support/motion.dart' show eachFrame, motionLimit, stepsEachFrameTo;
import '../support/captures.dart' show setDesktopDrawingSize;
import '../support/phone.dart' show Ground, pumpFrame, setPhoneDrawingSize;
import '../support/wsl.dart';

// The window's start line in the phone's frame (A401's round 4; startup.md,
// *The app, on Windows*): on a desktop narrowed to the phone's frame, a
// foot under whatever shows holds it whenever it says something, as the
// status bar does in the wide frame, with the same words and buttons, and
// nothing otherwise; a phone has none.

/// A desktop window narrowed to the phone's frame.
const narrow = Size(550, 800);

/// A desktop window as wide as a desktop drawing.
const wide = Size(1280, 800);

/// The foot under the phone's frame.
Finder get startFoot => find.byType(StartLineFoot);

/// [finder]'s widgets in the foot under the phone's frame.
Finder inStartFoot(Finder finder) =>
    find.descendant(of: startFoot, matching: finder);

/// How many start lines each frame's foot holds: the narrow one's, and
/// the status bar's.
({int narrow, int bar}) linesHeld() => (
  narrow: inStartFoot(find.byType(FootLineView)).evaluate().length,
  bar: onBar(find.byType(FootLineView)).evaluate().length,
);

/// What WSL says as it fails to start with no distribution to start, as
/// `wsl.exe` words it.
const noDistributions =
    'Windows Subsystem for Linux has no installed distributions. '
    "Use 'wsl.exe --list --online' to list available distributions and "
    "'wsl.exe --install <Distro>' to install.";

/// What the foot says once that failure came.
const failedSays = "Couldn't start WSL · $noDistributions";

/// The largest text Windows' Accessibility settings give, 225%.
const largestText = 2.25;

/// What the narrow frame's foot says, and whether every word of it stands
/// inside the window, none cut: no line of its text runs past its room,
/// and its room past the window's.
({String? says, bool inside}) reasonRead(WidgetTester tester) {
  final window =
      Offset.zero & tester.view.physicalSize / tester.view.devicePixelRatio;
  final texts = inStartFoot(find.byType(RichText));
  final inside = texts.evaluate().every((element) {
    final paragraph = element.renderObject! as RenderParagraph;
    final rect = tester.getRect(find.byWidget(element.widget));
    return !paragraph.didExceedMaxLines &&
        window.contains(rect.topLeft) &&
        rect.right <= window.right + .01 &&
        rect.bottom <= window.bottom + .01;
  });
  return (says: footSays(tester), inside: inside);
}

/// The narrow frame's foot alone, at the foot of a window [window] big, as
/// the frame stands it, its start line saying [line]: the rest of the frame
/// draws nothing, so that what the foot does with its room is all there is.
Future<void> showFootAlone(
  WidgetTester tester, {
  required Size window,
  required FootLine line,
}) async {
  setDesktopDrawingSize(tester);
  tester.view.physicalSize = window;
  await pumpFrame(
    tester,
    const Ground(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Spacer(),
          Zoom(factor: Shell.zoom, child: StartLineFoot()),
        ],
      ),
    ),
    overrides: [startLineProvider.overrideWithBuild((_, _) => line)],
  );
  await tester.pump(motionLimit);
}

/// Starts the app on [backend] in a desktop's window narrowed to the phone's
/// frame, WSL as [wsl] has it, as [showDesktop] does, but said to be a
/// desktop's: a test's app stands for a phone by the size its window starts at,
/// and a phone keeps its frame however wide its window goes (A655).
Future<void> showNarrowedDesktop(
  WidgetTester tester,
  FakeBackend backend,
  FakeWsl wsl,
) async {
  setDesktopDrawingSize(tester);
  tester.view.physicalSize = narrow;
  await pumpApp(
    tester,
    backend: backend,
    frame: FakeFrame(),
    clock: drawingClock(MachinePage.readAt),
    onPhone: false,
    overrides: [wslProvider.overrideWithValue(wsl)],
  );
  await deliver(tester);
}

/// Clicks [words] in the narrow frame's foot, and lets what it asks answer.
Future<void> clickOnStartFoot(WidgetTester tester, String words) async {
  await tester.tap(inStartFoot(find.text(words)));
  await tester.pump();
  await tester.pump();
}

void main() {
  group(
    "Given the window on Windows narrowed to the phone's frame, 550 by 800, its server's machine read, and WSL off, Ubuntu its default and none running,",
    () {
      late FakeBackend backend;
      late FakeWsl wsl;

      setUp(() {
        backend = FakeBackend(machine: MachinePage.drawn);
        wsl = FakeWsl(defaultName: 'Ubuntu');
      });

      testWidgets('when the window opens, '
          'then its foot says nothing, and holds no line.', (tester) async {
        await showDesktop(
          tester,
          backend,
          window: narrow,
          overrides: [wslProvider.overrideWithValue(wsl)],
        );

        expect(
          (says: footSays(tester), held: linesHeld()),
          (says: null, held: (narrow: 0, bar: 0)),
        );
      });

      testWidgets('when the server is lost, '
          "then its foot says WSL isn't running beside Start the WSL.", (
        tester,
      ) async {
        await showDesktop(
          tester,
          backend,
          window: narrow,
          overrides: [wslProvider.overrideWithValue(wsl)],
        );

        await loseServer(tester, backend);
        await tester.pump(motionLimit);

        expect(
          (says: footSays(tester), held: linesHeld()),
          (
            says: "WSL isn't running · Start the WSL",
            held: (narrow: 1, bar: 0),
          ),
        );
      });

      testWidgets(
        'when the server is lost, '
        "then its foot opens in place at each frame, to the status bar's height.",
        (tester) async {
          await showDesktop(
            tester,
            backend,
            window: narrow,
            overrides: [wslProvider.overrideWithValue(wsl)],
          );

          backend.loseServer(after: const Duration(seconds: 3));
          final seen = await eachFrame(
            tester,
            motionLimit,
            () => tester.getSize(startFoot).height,
          );

          expect(seen, stepsEachFrameTo(StatusBar.height));
        },
      );

      testWidgets('when the server is lost and Start the WSL is clicked, '
          'then WSL is started in its default.', (tester) async {
        await showDesktop(
          tester,
          backend,
          window: narrow,
          overrides: [wslProvider.overrideWithValue(wsl)],
        );
        await loseServer(tester, backend);
        await tester.pump(motionLimit);

        await clickOnStartFoot(tester, 'Start the WSL');

        expect(wsl.starts, [null]);
      });

      testWidgets(
        'when the server is lost, Start the WSL clicked, and WSL takes more than half a second, '
        'then its foot says Starting WSL… until it has.',
        (tester) async {
          final starting = wsl.held = Completer<void>();
          await showDesktop(
            tester,
            backend,
            window: narrow,
            overrides: [wslProvider.overrideWithValue(wsl)],
          );
          await loseServer(tester, backend);
          await tester.pump(motionLimit);

          await clickOnStartFoot(tester, 'Start the WSL');
          await tester.pump(const Duration(milliseconds: 600));
          final says = footSays(tester);
          starting.complete();
          await tester.pump();

          expect(says, 'Starting WSL…');
        },
      );

      testWidgets(
        'when the server is lost, the window widened to 1280 by 800, then narrowed again, '
        'then the line stands in the narrow foot, then in the status bar, then in the narrow foot again, one at a time.',
        (tester) async {
          await showNarrowedDesktop(tester, backend, wsl);
          await loseServer(tester, backend);
          await tester.pump(motionLimit);

          final narrowFirst = linesHeld();
          tester.view.physicalSize = wide;
          await tester.pump();
          await tester.pump(motionLimit);
          final wideThen = linesHeld();
          tester.view.physicalSize = narrow;
          await tester.pump();
          await tester.pump(motionLimit);

          expect(
            [narrowFirst, wideThen, linesHeld()],
            [(narrow: 1, bar: 0), (narrow: 0, bar: 1), (narrow: 1, bar: 0)],
          );
        },
      );

      testWidgets(
        'when the server is lost, Start the WSL clicked, WSL taking more than half a second, and the window widened to 1280 by 800 once Starting WSL… shows, '
        "then the status bar says Starting WSL… from the wide frame's first frame (A401's round 5 ruling).",
        (tester) async {
          final starting = wsl.held = Completer<void>();
          await showNarrowedDesktop(tester, backend, wsl);
          await loseServer(tester, backend);
          await tester.pump(motionLimit);
          await clickOnStartFoot(tester, 'Start the WSL');
          await tester.pump(const Duration(milliseconds: 600));

          tester.view.physicalSize = wide;
          await tester.pump();
          final first = (says: footSays(tester), held: linesHeld());
          starting.complete();
          await tester.pump();

          expect(first, (says: 'Starting WSL…', held: (narrow: 0, bar: 1)));
        },
      );

      testWidgets(
        'when the server is lost and Start the WSL is clicked twice, 16 ms apart, as its foot folds away, '
        "then WSL is started once (A401's round 5 ruling).",
        (tester) async {
          final starting = wsl.held = Completer<void>();
          await showDesktop(
            tester,
            backend,
            window: narrow,
            overrides: [wslProvider.overrideWithValue(wsl)],
          );
          await loseServer(tester, backend);
          await tester.pump(motionLimit);

          await tester.tap(inStartFoot(find.text('Start the WSL')));
          await tester.pump(const Duration(milliseconds: 16));
          await tester.tap(
            inStartFoot(find.text('Start the WSL')),
            warnIfMissed: false,
          );
          await tester.pump();
          final starts = [...wsl.starts];
          starting.complete();
          await tester.pump();

          expect(starts, [null]);
        },
      );
    },
  );

  group(
    'Given the window on Windows at 1280 by 800, its server\'s machine read, and WSL off, Ubuntu its default and none running, its start held,',
    () {
      late FakeBackend backend;
      late FakeWsl wsl;
      late Completer<void> starting;

      setUp(() {
        backend = FakeBackend(machine: MachinePage.drawn);
        starting = Completer<void>();
        wsl = FakeWsl(defaultName: 'Ubuntu', stopsLate: false)..held = starting;
      });

      testWidgets(
        'when the server is lost, Start the WSL clicked on the status bar, and the window narrowed to 550 by 800 once Starting WSL… shows, '
        "then the narrow frame's foot stands whole, saying Starting WSL…, from its first frame (A401's round 5 ruling).",
        (tester) async {
          await showDesktop(
            tester,
            backend,
            window: wide,
            overrides: [wslProvider.overrideWithValue(wsl)],
          );
          await loseServer(tester, backend);
          await tester.pump(motionLimit);
          await tester.tap(onBar(find.text('Start the WSL')));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 600));

          tester.view.physicalSize = narrow;
          await tester.pump();
          final first = (
            says: footSays(tester),
            held: linesHeld(),
            height: tester.getSize(startFoot).height,
          );
          starting.complete();
          await tester.pump();

          expect(first, (
            says: 'Starting WSL…',
            held: (narrow: 1, bar: 0),
            height: StatusBar.height,
          ));
        },
      );
    },
  );

  group(
    "Given the window on Windows narrowed to the phone's frame, 550 by 800, on Home, its server's machine read, and WSL running Ubuntu,",
    () {
      late FakeBackend backend;
      late FakeWsl wsl;

      setUp(() {
        backend = FakeBackend(machine: MachinePage.drawn);
        wsl = FakeWsl(defaultName: 'Ubuntu', running: {'Ubuntu'});
      });

      testWidgets(
        'when the server is lost, '
        "then the window's foot alone says so, and Home's foot says nothing of the server (A401's round 5 ruling).",
        (tester) async {
          await showDesktop(
            tester,
            backend,
            window: narrow,
            overrides: [wslProvider.overrideWithValue(wsl)],
          );

          await loseServer(tester, backend);
          await tester.pump(motionLimit);

          expect(
            (
              window: inStartFoot(
                find.text("Can't reach the server"),
              ).evaluate().length,
              everywhere: find.text("Can't reach the server").evaluate().length,
              home: find.text("Can't reach your server").evaluate().length,
            ),
            (window: 1, everywhere: 1, home: 0),
          );
        },
      );
    },
  );

  group(
    "Given the narrow frame's foot alone at the window's foot, as the frame stands it, the start line saying WSL couldn't start as it holds no distributions,",
    () {
      testWidgets(
        'when the window is 400 by 800, '
        "then the foot reads WSL's reason whole, inside the window (A401's round 5 ruling).",
        (tester) async {
          await showFootAlone(
            tester,
            window: const Size(400, 800),
            line: const FootWslFailed(noDistributions),
          );

          expect(reasonRead(tester), (says: failedSays, inside: true));
        },
      );

      testWidgets(
        "when the window is 320 by 800 with Windows' largest text, "
        "then the foot reads WSL's reason whole, inside the window (A401's round 5 ruling).",
        (tester) async {
          tester.platformDispatcher.textScaleFactorTestValue = largestText;
          addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

          await showFootAlone(
            tester,
            window: const Size(320, 800),
            line: const FootWslFailed(noDistributions),
          );

          expect(reasonRead(tester), (says: failedSays, inside: true));
        },
      );
    },
  );

  group(
    "Given the window on Windows narrowed to the phone's frame, 550 by 800, its server's machine read, and WSL off, which fails to start as The distribution is being updated.,",
    () {
      late FakeBackend backend;
      late FakeWsl wsl;

      setUp(() {
        backend = FakeBackend(machine: MachinePage.drawn);
        wsl = FakeWsl()
          ..failure = const WslFailed('The distribution is being updated.');
      });

      testWidgets('when the server is lost and Start the WSL is clicked, '
          "then its foot says it couldn't start WSL, in WSL's words.", (
        tester,
      ) async {
        await showDesktop(
          tester,
          backend,
          window: narrow,
          overrides: [wslProvider.overrideWithValue(wsl)],
        );
        await loseServer(tester, backend);
        await tester.pump(motionLimit);

        await clickOnStartFoot(tester, 'Start the WSL');

        expect(
          footSays(tester),
          "Couldn't start WSL · The distribution is being updated.",
        );
      });
    },
  );

  group(
    "Given Windows' first start in a window narrowed to the phone's frame, 550 by 800, its server not found as the window started, and WSL off, Ubuntu its default,",
    () {
      late FakeWsl wsl;

      setUp(() => wsl = FakeWsl(defaultName: 'Ubuntu'));

      testWidgets(
        'when the window opens, and WSL refuses to start, The distribution is being updated., '
        "then Ruddr's stop says WSL couldn't start, in its words, over a foot that holds no line of it (A459).",
        (tester) async {
          wsl.failure = const WslFailed('The distribution is being updated.');
          await startFirst(
            tester,
            ServerNotUpYet(),
            window: narrow,
            overrides: [
              wslProvider.overrideWithValue(wsl),
              serverFoundAtStartProvider.overrideWithValue(false),
            ],
          );
          await letItMove(tester);

          expect(
            [firstSays(tester), footSays(tester), linesHeld()],
            [
              [
                'Setting up Ruddr',
                "WSL couldn't start · The distribution is being updated.",
                'Try again',
              ],
              isNull,
              (narrow: 0, bar: 0),
            ],
          );
        },
        variant: TargetPlatformVariant.only(TargetPlatform.windows),
      );

      testWidgets('when the window opens, '
          'then WSL is started in its default, with no click (A459).', (
        tester,
      ) async {
        await startFirst(
          tester,
          ServerNotUpYet(),
          window: narrow,
          overrides: [
            wslProvider.overrideWithValue(wsl),
            serverFoundAtStartProvider.overrideWithValue(false),
          ],
        );
        await letItMove(tester);

        expect(wsl.starts, [null]);
      }, variant: TargetPlatformVariant.only(TargetPlatform.windows));
    },
  );

  testWidgets("Given an Android phone, its server's machine read, "
      'when its server is lost, '
      "then nothing stands under Home as the window's start line.", (
    tester,
  ) async {
    final backend = FakeBackend(machine: MachinePage.drawn);
    setPhoneDrawingSize(tester);
    await pumpApp(tester, backend: backend, frame: null);

    await loseServer(tester, backend);
    await tester.pump(motionLimit);

    expect(startFoot, findsNothing);
  });
}
