import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/chat_area.dart';
import 'package:ruddr_flutter/src/shell/pause.dart';
import 'package:ruddr_flutter/src/shell/reopen.dart';
import 'package:ruddr_flutter/src/shell/side_panel.dart';
import 'package:ruddr_flutter/src/theme/palette.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/decision_fixtures.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/page_fixtures.dart' show KestrelPages;
import '../support/pages.dart' show pagesButton;
import '../support/system.dart';
import 'side_panel_test.dart' show showP8;
import 'window_bar_test.dart' show buttonsOf;

/// Finds Reopen.
final reopen = find.byType(ReopenButton);

/// How much of Reopen, across, the clips around it leave to draw.
double shownOf(WidgetTester tester) =>
    tester.getRect(reopen).intersect(uncutOf(tester, reopen)).width;

void main() {
  testWidgets(
    'Given a desktop window running one build, with another installed, '
    'when the app starts, '
    "then Reopen shows in the window's bar, just before its buttons.",
    (tester) async {
      setDesktopDrawingSize(tester);
      await pumpApp(
        tester,
        backend: FakeBackend(chats: ChatState.atRest),
        frame: FakeFrame(),
        overrides: runningBuild('b1', install: FakeInstall(build: 'b2')),
      );
      await settle(tester);

      expect(
        tester.getRect(reopen).right,
        moreOrLessEquals(buttonsOf(tester).left),
      );
    },
  );

  testWidgets(
    'Given a desktop window running one build, with another installed, '
    'when the app starts, '
    "then Reopen is golden, on the accent's fill in the ink drawn on it.",
    (tester) async {
      setDesktopDrawingSize(tester);
      await pumpApp(
        tester,
        backend: FakeBackend(chats: ChatState.atRest),
        frame: FakeFrame(),
        overrides: runningBuild('b1', install: FakeInstall(build: 'b2')),
      );
      await settle(tester);

      final palette = Palette.of(tester.element(reopen));
      final ground = tester.widget<DecoratedBox>(
        find.descendant(of: reopen, matching: find.byType(DecoratedBox)).first,
      );
      final word = tester.widget<Text>(
        find.descendant(of: reopen, matching: find.text(ReopenButton.label)),
      );
      expect(
        (
          fill: (ground.decoration as BoxDecoration).color,
          ink: word.style?.color,
        ),
        (fill: palette.accent, ink: palette.onAccent),
      );
    },
  );

  testWidgets(
    'Given a desktop window running one build, with another installed, '
    'when Search opens, '
    "then Reopen stands level with Pause in Search's header row, as the "
    "row's own controls do.",
    (tester) async {
      setDesktopDrawingSize(tester);
      await pumpApp(
        tester,
        backend: FakeBackend(chats: ChatState.atRest),
        frame: FakeFrame(),
        overrides: runningBuild('b1', install: FakeInstall(build: 'b2')),
      );
      await settle(tester);

      await showChat(tester, ChatState.search.id);
      await settle(tester);

      expect(
        tester.getCenter(reopen).dy,
        moreOrLessEquals(tester.getCenter(find.byType(PauseButton)).dy),
      );
    },
  );

  testWidgets('Given a desktop window running the build installed, '
      'when the app starts, '
      "then the window's bar shows no Reopen.", (tester) async {
    setDesktopDrawingSize(tester);
    await pumpApp(
      tester,
      backend: FakeBackend(chats: ChatState.atRest),
      frame: FakeFrame(),
      overrides: runningBuild('b1', install: FakeInstall(build: 'b1')),
    );
    await settle(tester);

    expect(reopen, findsNothing);
  });

  testWidgets(
    'Given a desktop window with no build named where it is installed, '
    'when the app starts, '
    "then the window's bar shows no Reopen.",
    (tester) async {
      setDesktopDrawingSize(tester);
      await pumpApp(
        tester,
        backend: FakeBackend(chats: ChatState.atRest),
        frame: FakeFrame(),
        overrides: runningBuild('b1', install: FakeInstall()),
      );
      await settle(tester);

      expect(reopen, findsNothing);
    },
  );

  group('Given a desktop window running the build installed,', () {
    testWidgets('when another build is installed, '
        "then Reopen starts opening in before the window's buttons.", (
      tester,
    ) async {
      setDesktopDrawingSize(tester);
      final install = FakeInstall(build: 'b1');
      await pumpApp(
        tester,
        backend: FakeBackend(chats: ChatState.atRest),
        frame: FakeFrame(),
        overrides: runningBuild('b1', install: install),
      );
      await settle(tester);

      install.install('b2');
      await deliver(tester);
      final moving = tester.hasRunningAnimations;
      await tester.pump(midMotion);

      expect(moving, isTrue);
      expect(
        shownOf(tester),
        inExclusiveRange(0, tester.getRect(reopen).width),
      );
    });

    testWidgets('when another build is installed, '
        "then Reopen is open in full within motion.md's limit.", (
      tester,
    ) async {
      setDesktopDrawingSize(tester);
      final install = FakeInstall(build: 'b1');
      await pumpApp(
        tester,
        backend: FakeBackend(chats: ChatState.atRest),
        frame: FakeFrame(),
        overrides: runningBuild('b1', install: install),
      );
      await settle(tester);

      install.install('b2');
      await deliver(tester);
      final moved = await settle(tester);

      expect(moved, lessThanOrEqualTo(motionLimit));
      expect(shownOf(tester), tester.getRect(reopen).width);
    });
  });

  testWidgets(
    'Given reduced motion and a desktop window running the build installed, '
    'when another build is installed, '
    'then one frame shows Reopen in full and nothing moves.',
    (tester) async {
      setReducedMotion(tester);
      setDesktopDrawingSize(tester);
      final install = FakeInstall(build: 'b1');
      await pumpApp(
        tester,
        backend: FakeBackend(chats: ChatState.atRest),
        frame: FakeFrame(),
        overrides: runningBuild('b1', install: install),
      );
      await settle(tester);

      install.install('b2');
      await deliver(tester);

      expect(tester.hasRunningAnimations, isFalse);
      expect(shownOf(tester), tester.getRect(reopen).width);
    },
  );

  testWidgets(
    'Given Retry fix open with its page, its Pages ending its header row, '
    'in a desktop window running the build installed, '
    'when another build is installed, '
    'then its Pages glides aside, clear of Reopen as it opens in.',
    (tester) async {
      setDesktopDrawingSize(tester);
      final install = FakeInstall(build: 'b1');
      await pumpApp(
        tester,
        backend: FakeBackend(
          chats: ChatState.atRest,
          pages: [KestrelPages.offline],
        ),
        frame: FakeFrame(),
        overrides: runningBuild('b1', install: install),
      );
      await showChat(tester, ChatState.retryFix.id);
      await settle(tester);

      install.install('b2');
      await deliver(tester);
      final clear = <bool>[];
      for (var frame = 0; frame < 20; frame++) {
        await tester.pump(motionLimit ~/ 20);
        clear.add(
          tester.getRect(pagesButton).right <
              buttonsOf(tester).left - shownOf(tester),
        );
      }

      expect(clear, everyElement(isTrue));
    },
  );

  group(
    'Given Search open in a desktop window with another build installed,',
    () {
      testWidgets('when Reopen is clicked, '
          'then the installed app is started, and the window closes.', (
        tester,
      ) async {
        setDesktopDrawingSize(tester);
        final frame = FakeFrame();
        final install = FakeInstall(build: 'b2');
        await pumpApp(
          tester,
          backend: FakeBackend(chats: ChatState.atRest),
          frame: frame,
          overrides: runningBuild('b1', install: install),
        );
        await showChat(tester, ChatState.search.id);
        await settle(tester);

        await tester.tap(reopen);
        await tester.pump();

        expect(install.starts, hasLength(1));
        expect(frame.calls, [FrameCall.close]);
      });

      testWidgets('when Reopen is clicked and the app it starts comes up, '
          'then that app opens Search.', (tester) async {
        setDesktopDrawingSize(tester);
        final install = FakeInstall(build: 'b2');
        await pumpApp(
          tester,
          backend: FakeBackend(chats: ChatState.atRest),
          frame: FakeFrame(),
          overrides: runningBuild('b1', install: install),
        );
        await showChat(tester, ChatState.search.id);
        await settle(tester);

        await tester.tap(reopen);
        await tester.pump();
        // The app it starts, as `main` starts it with what it was given.
        await tester.pumpWidget(const SizedBox());
        await pumpApp(
          tester,
          backend: FakeBackend(chats: ChatState.atRest),
          frame: FakeFrame(),
          overrides: startedWith(install.starts.single),
        );
        await settle(tester);

        expect(
          find.descendant(
            of: find.byType(ChatArea),
            matching: find.text(ChatState.search.name),
          ),
          findsOneWidget,
        );
      });

      testWidgets('when Reopen is clicked twice, '
          'then the installed app is started once.', (tester) async {
        setDesktopDrawingSize(tester);
        final install = FakeInstall(build: 'b2');
        await pumpApp(
          tester,
          backend: FakeBackend(chats: ChatState.atRest),
          frame: FakeFrame(),
          overrides: runningBuild('b1', install: install),
        );
        await showChat(tester, ChatState.search.id);
        await settle(tester);

        await tester.tap(reopen);
        await tester.tap(reopen);
        await tester.pump();

        expect(install.starts, hasLength(1));
      });
    },
  );

  group('Given Search open in a desktop window with another build installed '
      'that fails to start,', () {
    final failure = Exception('no app to start');

    testWidgets('when Reopen is clicked, '
        'then the window stays open.', (tester) async {
      setDesktopDrawingSize(tester);
      final frame = FakeFrame();
      await pumpApp(
        tester,
        backend: FakeBackend(chats: ChatState.atRest),
        frame: frame,
        overrides: runningBuild(
          'b1',
          install: FakeInstall(build: 'b2', failure: failure),
        ),
      );
      await showChat(tester, ChatState.search.id);
      await settle(tester);

      await tester.tap(reopen);
      await tester.pump();
      tester.takeException();

      expect(frame.calls, isEmpty);
    });

    testWidgets('when Reopen is clicked, '
        'then the failure is reported.', (tester) async {
      setDesktopDrawingSize(tester);
      await pumpApp(
        tester,
        backend: FakeBackend(chats: ChatState.atRest),
        frame: FakeFrame(),
        overrides: runningBuild(
          'b1',
          install: FakeInstall(build: 'b2', failure: failure),
        ),
      );
      await showChat(tester, ChatState.search.id);
      await settle(tester);

      await tester.tap(reopen);
      await tester.pump();
      final reported = tester.takeException();

      expect(reported, same(failure));
    });
  });

  testWidgets(
    'Given Design pages open in a desktop window with another build installed, '
    'when P8 opens in the side panel beside it, '
    "then the panel's close button ends before Reopen.",
    (tester) async {
      setDesktopDrawingSize(tester);
      await pumpApp(
        tester,
        backend: DecisionsPage.backend(),
        frame: FakeFrame(),
        overrides: runningBuild('b1', install: FakeInstall(build: 'b2')),
      );
      await readDecisions(tester);
      await showChat(tester, DecisionsPage.designPages.id);

      await showP8(tester);

      expect(
        tester
            .getRect(
              find.descendant(
                of: find.byType(SidePanelView),
                matching: findGlyph(Glyphs.x),
              ),
            )
            .right,
        lessThan(tester.getRect(reopen).left),
      );
    },
  );
}
