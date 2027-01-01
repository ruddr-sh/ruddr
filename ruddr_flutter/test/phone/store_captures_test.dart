import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/demo/demo_backend.dart';
import 'package:ruddr_flutter/src/demo/demo_world.dart';
import 'package:ruddr_flutter/src/material.dart';
import 'package:ruddr_flutter/src/model/chat.dart' show AgentKind;
import 'package:ruddr_flutter/src/model/machine.dart';
import 'package:ruddr_flutter/src/shell/page_web.dart';
import 'package:ruddr_flutter/src/theme/palette.dart';
import 'package:ruddr_flutter/src/widgets/count_pill.dart' show CountBadge;

import '../fidelity/pages_test.dart' show decodeStill;
import '../support/app.dart';
import '../support/focus.dart' show countsOn;
import '../support/captures.dart';
import '../support/chromium.dart';
import '../support/motion.dart';
import '../support/pages.dart';
import '../support/phone_decision.dart';
import '../support/reviews.dart' show inReviewSheet, openOnPhone, phoneLine;
import '../support/semantics.dart';
import '../support/state_strip.dart' show inToday, nextBlockOf, openState;
import '../support/system.dart';

// The stores' pictures (L499; design page 103): six of the phone's screens
// on the demo's world, made-up projects alone, at each store's size, light
// and dark, with no status bar, frame or rounded corner. Home's foot reads
// as a paired phone's, the machine's figures alone, as no agent is on it:
// a store takes no agent's logo.

/// A store's screen: its name, its size in points and its pixels to a
/// point.
typedef StoreScreen = ({String name, Size points, double ratio});

/// The App Store's, a phone's at 1206 × 2622 pixels, which it scales the
/// others from.
const appStore = (name: 'app-store', points: Size(402, 874), ratio: 3.0);

/// Google Play's, 1080 × 1920 pixels.
const googlePlay = (
  name: 'google-play',
  points: Size(1080 / 2.625, 1920 / 2.625),
  ratio: 2.625,
);

/// When the demo opens for its pictures: an afternoon.
final storeAt = DateTime(2026, 12, 21, 14, 31);

/// The machine Home's foot reads: its figures, and no agent on it.
final storeMachine = Machine(
  cpu: 18,
  ramTotal: 32 << 30,
  ramUsed: 13 << 30,
  diskTotal: 1000 << 30,
  diskFree: 612 << 30,
  providers: const [
    ProviderReading(vendor: AgentKind.claude, state: ProviderReadState.notHere),
    ProviderReading(vendor: AgentKind.codex, state: ProviderReadState.notHere),
  ],
);

/// Starts the app on the demo at [storeAt], on [screen] in [brightness],
/// its foot reading [storeMachine], its pages drawn by [web] when given,
/// and lets its first lists come; [before] runs on its backend first.
Future<DemoBackend> showStore(
  WidgetTester tester,
  StoreScreen screen,
  Brightness brightness, {
  PageWeb? web,
  Future<void> Function(DemoBackend backend)? before,
}) async {
  setSystemBrightness(tester, brightness);
  tester.view
    ..physicalSize = screen.points * screen.ratio
    ..devicePixelRatio = screen.ratio;
  addTearDown(tester.view.reset);
  final clock = drawingClock(storeAt);
  final backend = DemoBackend(clock: clock, machine: storeMachine);
  await before?.call(backend);
  await pumpApp(
    tester,
    backend: backend,
    clock: clock,
    onPhone: true,
    overrides: [if (web != null) pageWebProvider.overrideWithValue(web)],
  );
  await readDecisions(tester);
  return backend;
}

/// Shows Map tiles on [screen], its agent's fix and its Allow? at its
/// foot.
Future<void> showMapTiles(
  WidgetTester tester,
  StoreScreen screen,
  Brightness brightness,
) async {
  await showStore(tester, screen, brightness);
  await showChat(tester, DemoWorld.mapTilesId);
}

/// Shows Home on All on [screen], Map tiles allowed first, so that only
/// Release notes waits on you, and shot as Map tiles' agent runs the tile
/// tests: a beat after the Allow, the demo then ended, its steps after
/// that never coming.
Future<void> showHomeOnAll(
  WidgetTester tester,
  StoreScreen screen,
  Brightness brightness,
) async {
  final backend = await showStore(
    tester,
    screen,
    brightness,
    before: (backend) => backend.answer(
      DemoWorld.mapTilesId,
      DemoWorld.at(storeAt).mapTiles.approvals.single,
      allow: true,
    ),
  );
  await tester.pump(DemoBackend.beat);
  await tester.pump(motionLimit);
  backend.end();
}

/// Shows Release notes' p1 on [screen], over its chat, open on A, its
/// picture drawn.
Future<void> showReleaseNotesOnA(
  WidgetTester tester,
  StoreScreen screen,
  Brightness brightness,
) async {
  await showStore(tester, screen, brightness);
  await showChat(tester, DemoWorld.releaseNotesId);
  openOverChat(
    tester,
    DemoWorld.releaseNotesLayoutId,
    DemoWorld.releaseNotesId,
  );
  await tester.pump();
  await tester.pump(motionLimit);
  await swipeLeft(tester);
  await decodeStill(tester);
}

/// Roboto, Android's own type, as Flutter's material fonts hold it: its
/// regular and its bold, by their weights.
Map<int, Uint8List> get roboto {
  final fonts =
      '${Platform.environment['FLUTTER_ROOT'] ?? (throw StateError('FLUTTER_ROOT names no Flutter'))}'
      '/bin/cache/artifacts/material_fonts';
  return {
    400: File('$fonts/Roboto-Regular.ttf').readAsBytesSync(),
    700: File('$fonts/Roboto-Bold.ttf').readAsBytesSync(),
  };
}

/// The welcome page on [screen] in [brightness], as headless Chromium draws
/// it at the screen's pixels in Roboto, as a phone's system type is, the
/// app's script pinning your note on its second step and ringing it, as
/// its thread's being open does; and where that step stands on the page.
Future<({Uint8List still, Rect step})> welcomeStill(
  StoreScreen screen,
  Brightness brightness,
) async {
  final chromium = await Chromium.start(pixelRatio: screen.ratio);
  try {
    final dark = brightness == Brightness.dark;
    final page = await chromium.show(
      DemoWorld.welcomeHtml,
      dark: dark,
      size: screen.points,
    );
    final accent = (dark ? Palette.dark : Palette.light).accent;
    final hex = (accent.toARGB32() & 0xFFFFFF)
        .toRadixString(16)
        .padLeft(6, '0');
    await page.evaluate('''(async () => {
      const style = document.createElement('style');
      style.textContent = ${jsonEncode([for (final MapEntry(key: weight, value: font) in roboto.entries) '@font-face { font-family: "Roboto"; font-weight: $weight; '
          'src: url(data:font/ttf;base64,${base64Encode(font)}); }', 'body { font-family: "Roboto", sans-serif !important; }'].join('\n'))};
      document.head.append(style);
      await document.fonts.load('400 15px Roboto');
      await document.fonts.load('700 15px Roboto');
      return true;
    })()''');
    await page.evaluate('__ruddr.theme(${jsonEncode({'accent': '#$hex'})})');
    await page.evaluate(
      '__ruddr.layer(${jsonEncode({
        'notes': [
          {'id': 'n1', 'path': '#steps > li:nth-child(2)', 'text': 'Bring in a layer from a file you have.'},
        ],
        'ring': {'path': '#steps > li:nth-child(2)', 'text': 'Bring in a layer from a file you have.'},
      })})',
    );
    await page.nextFrame();
    return (
      still: await page.pixels(Offset.zero & screen.points),
      step: await page.rectOf('#steps > li:nth-child(2)'),
    );
  } finally {
    await chromium.close();
  }
}

/// Shows Onboarding's welcome page on [screen], its note's thread open
/// over it.
Future<void> showWelcomePage(
  WidgetTester tester,
  StoreScreen screen,
  Brightness brightness,
) async {
  final (:still, :step) = (await tester.runAsync(
    () => welcomeStill(screen, brightness),
  ))!;
  await showStore(
    tester,
    screen,
    brightness,
    web: FakePageWeb()
      ..still = still
      ..stillScale = screen.ratio
      ..notePlaces['n1'] = step,
  );
  await showChat(tester, DemoWorld.onboardingId);
  await tester.tap(find.text('Open page'));
  await letPageSettle(tester);
  await openThreads(tester);
  await tester.tap(
    find.descendant(
      of: theSheet,
      matching: find.textContaining('Should this step say'),
    ),
  );
  await letPageSettle(tester);
  await decodeStill(tester);
}

/// Shows Onboarding's team's state on [screen]: Today and Next.
Future<void> showTeamState(
  WidgetTester tester,
  StoreScreen screen,
  Brightness brightness,
) async {
  await showStore(tester, screen, brightness);
  await showChat(tester, DemoWorld.onboardingId);
  await openState(tester);
}

/// Shows Search's review on [screen], its matcher's changes open from
/// Waiting on you, your note's thread over them, with its agent's answer.
Future<void> showSearchReview(
  WidgetTester tester,
  StoreScreen screen,
  Brightness brightness,
) async {
  await showStore(tester, screen, brightness, web: FakePageWeb());
  await showChat(tester, DemoWorld.searchId);
  await tester.tap(find.text('Open review'));
  await letPageOpen(tester);
  await openOnPhone(tester, 'match.ts');
}

/// The texts the window draws cut at its left or right edge, or cut short
/// with no … of the app's own.
List<String> textsCut(WidgetTester tester) {
  final window =
      Offset.zero & tester.view.physicalSize / tester.view.devicePixelRatio;
  return [
    for (final element in find.byType(RichText).evaluate())
      if (element.renderObject case final RenderParagraph paragraph
          when paragraph.attached && paragraph.hasSize)
        if (paragraph.localToGlobal(Offset.zero) & paragraph.size
            case final drawn
            when drawn.overlaps(window) &&
                (drawn.left < window.left - .5 ||
                    drawn.right > window.right + .5 ||
                    (paragraph.didExceedMaxLines &&
                        paragraph.overflow != TextOverflow.ellipsis)))
          paragraph.text.toPlainText(),
  ];
}

/// What each picture is for, as the window shows it ([StoreShows]).
typedef StoreShows = bool Function(WidgetTester tester);

/// Map tiles' Allow?, for npm test -- tiles, with its Allow.
bool showsAllow(WidgetTester tester) =>
    find.text('npm test -- tiles').evaluate().length == 1 &&
    find.text('Allow').evaluate().length == 1;

/// One gold count on Home, Release notes': Map tiles' Allow? answered.
bool showsOneCount(WidgetTester tester) =>
    countsOn(tester, 'Release notes') == 'gold 1' &&
    find
            .byWidgetPredicate((widget) => widget is CountBadge && widget.gold)
            .evaluate()
            .length ==
        1;

/// Release notes' p1 on A, its picture drawn.
bool showsOptionA(WidgetTester tester) =>
    onDecision(find.text('One list, newest first')).evaluate().isNotEmpty &&
    onDecision(
      find.byWidgetPredicate(
        (widget) =>
            widget is Image && widget.semanticLabel == DemoWorld.oneListCapture,
      ),
    ).evaluate().isNotEmpty;

/// The welcome page's sheet on your note's thread, its agent's reply in it.
bool showsPageThread(WidgetTester tester) =>
    find
        .descendant(
          of: theSheet,
          matching: find.textContaining(
            'Should this step say which files it takes?',
            findRichText: true,
          ),
        )
        .evaluate()
        .isNotEmpty &&
    find
        .descendant(
          of: theSheet,
          matching: find.textContaining('GeoJSON and CSV', findRichText: true),
        )
        .evaluate()
        .isNotEmpty;

/// Onboarding's Today, Empty map hint landed on its coordinator's lane,
/// and Invites as its implementer's Next, no word in it cut short.
bool showsToday(WidgetTester tester) =>
    inToday(find.text('Empty map hint landed')).evaluate().length == 1 &&
    nextBlockOf('Invites').evaluate().length == 1 &&
    inToday(find.byType(RichText)).evaluate().every(
      (element) => switch (element.renderObject) {
        final RenderParagraph words => !words.didExceedMaxLines,
        _ => true,
      },
    );

/// The matcher's line 7, with your note's thread over it and its agent's
/// answer.
bool showsReviewNote(WidgetTester tester) =>
    phoneLine(
      'return words.every((word) => haystack.includes(word));',
    ).evaluate().isNotEmpty &&
    inReviewSheet(
      find.textContaining(
        'Does an empty search still match everything?',
        findRichText: true,
      ),
    ).evaluate().isNotEmpty &&
    inReviewSheet(
      find.textContaining('every() is true', findRichText: true),
    ).evaluate().isNotEmpty;

void main() {
  readsSemantics();

  group(
    "Given the demo at 14:31 on 21 December 2026, on the App Store's screen, 402 × 874 points at 3×, in the light theme,",
    () {
      testWidgets(
        'when Map tiles opens and the screen is captured, '
        "then the capture is 1206 × 2622, with its agent's fix and its Allow? at its foot, and no text is cut at an edge.",
        (tester) async {
          await showMapTiles(tester, appStore, Brightness.light);

          final size = await captureWindow(
            tester,
            'stores/app-store/1-chat.light',
          );

          expect(
            (
              size: size,
              shows: showsAllow(tester),
              cut: textsCut(tester).join(' | '),
            ),
            (size: const Size(1206, 2622), shows: true, cut: ''),
          );
        },
      );

      testWidgets(
        'when Home shows on All, Map tiles allowed first, and the screen is captured, '
        "then the capture is 1206 × 2622, with one gold count, Release notes', and no text is cut at an edge.",
        (tester) async {
          await showHomeOnAll(tester, appStore, Brightness.light);

          final size = await captureWindow(
            tester,
            'stores/app-store/2-home.light',
          );

          expect(
            (
              size: size,
              shows: showsOneCount(tester),
              cut: textsCut(tester).join(' | '),
            ),
            (size: const Size(1206, 2622), shows: true, cut: ''),
          );
        },
      );

      testWidgets(
        "when Release notes' p1 opens over its chat on option A and the screen is captured, "
        'then the capture is 1206 × 2622, with its picture drawn, the notes as one list, and no text is cut at an edge.',
        (tester) async {
          await showReleaseNotesOnA(tester, appStore, Brightness.light);

          final size = await captureWindow(
            tester,
            'stores/app-store/3-decision.light',
          );

          expect(
            (
              size: size,
              shows: showsOptionA(tester),
              cut: textsCut(tester).join(' | '),
            ),
            (size: const Size(1206, 2622), shows: true, cut: ''),
          );
        },
      );

      testWidgets(
        "when Onboarding's welcome page opens with your note's thread and the screen is captured, "
        "then the capture is 1206 × 2622, with your note pinned on its second step and its agent's reply, and no text is cut at an edge.",
        (tester) async {
          await showWelcomePage(tester, appStore, Brightness.light);

          final size = await captureWindow(
            tester,
            'stores/app-store/4-page.light',
          );

          expect(
            (
              size: size,
              shows: showsPageThread(tester),
              cut: textsCut(tester).join(' | '),
            ),
            (size: const Size(1206, 2622), shows: true, cut: ''),
          );
        },
      );

      testWidgets(
        "when Onboarding's state opens and the screen is captured, "
        "then the capture is 1206 × 2622, with its team's Today and Next, no word in them cut short, and no text is cut at an edge.",
        (tester) async {
          await showTeamState(tester, appStore, Brightness.light);

          final size = await captureWindow(
            tester,
            'stores/app-store/5-team.light',
          );

          expect(
            (
              size: size,
              shows: showsToday(tester),
              cut: textsCut(tester).join(' | '),
            ),
            (size: const Size(1206, 2622), shows: true, cut: ''),
          );
        },
      );

      testWidgets(
        "when Search's review opens on the matcher, from Waiting on you, and the screen is captured, "
        "then the capture is 1206 × 2622, with your note on its line 7 and its agent's answer, and no text is cut at an edge.",
        (tester) async {
          await showSearchReview(tester, appStore, Brightness.light);

          final size = await captureWindow(
            tester,
            'stores/app-store/6-review.light',
          );

          expect(
            (
              size: size,
              shows: showsReviewNote(tester),
              cut: textsCut(tester).join(' | '),
            ),
            (size: const Size(1206, 2622), shows: true, cut: ''),
          );
        },
      );
    },
  );

  group(
    "Given the demo at 14:31 on 21 December 2026, on the App Store's screen, 402 × 874 points at 3×, in the dark theme,",
    () {
      testWidgets(
        'when Map tiles opens and the screen is captured, '
        "then the capture is 1206 × 2622, with its agent's fix and its Allow? at its foot, and no text is cut at an edge.",
        (tester) async {
          await showMapTiles(tester, appStore, Brightness.dark);

          final size = await captureWindow(
            tester,
            'stores/app-store/1-chat.dark',
          );

          expect(
            (
              size: size,
              shows: showsAllow(tester),
              cut: textsCut(tester).join(' | '),
            ),
            (size: const Size(1206, 2622), shows: true, cut: ''),
          );
        },
      );

      testWidgets(
        'when Home shows on All, Map tiles allowed first, and the screen is captured, '
        "then the capture is 1206 × 2622, with one gold count, Release notes', and no text is cut at an edge.",
        (tester) async {
          await showHomeOnAll(tester, appStore, Brightness.dark);

          final size = await captureWindow(
            tester,
            'stores/app-store/2-home.dark',
          );

          expect(
            (
              size: size,
              shows: showsOneCount(tester),
              cut: textsCut(tester).join(' | '),
            ),
            (size: const Size(1206, 2622), shows: true, cut: ''),
          );
        },
      );

      testWidgets(
        "when Release notes' p1 opens over its chat on option A and the screen is captured, "
        'then the capture is 1206 × 2622, with its picture drawn, the notes as one list, and no text is cut at an edge.',
        (tester) async {
          await showReleaseNotesOnA(tester, appStore, Brightness.dark);

          final size = await captureWindow(
            tester,
            'stores/app-store/3-decision.dark',
          );

          expect(
            (
              size: size,
              shows: showsOptionA(tester),
              cut: textsCut(tester).join(' | '),
            ),
            (size: const Size(1206, 2622), shows: true, cut: ''),
          );
        },
      );

      testWidgets(
        "when Onboarding's welcome page opens with your note's thread and the screen is captured, "
        "then the capture is 1206 × 2622, with your note pinned on its second step and its agent's reply, and no text is cut at an edge.",
        (tester) async {
          await showWelcomePage(tester, appStore, Brightness.dark);

          final size = await captureWindow(
            tester,
            'stores/app-store/4-page.dark',
          );

          expect(
            (
              size: size,
              shows: showsPageThread(tester),
              cut: textsCut(tester).join(' | '),
            ),
            (size: const Size(1206, 2622), shows: true, cut: ''),
          );
        },
      );

      testWidgets(
        "when Onboarding's state opens and the screen is captured, "
        "then the capture is 1206 × 2622, with its team's Today and Next, no word in them cut short, and no text is cut at an edge.",
        (tester) async {
          await showTeamState(tester, appStore, Brightness.dark);

          final size = await captureWindow(
            tester,
            'stores/app-store/5-team.dark',
          );

          expect(
            (
              size: size,
              shows: showsToday(tester),
              cut: textsCut(tester).join(' | '),
            ),
            (size: const Size(1206, 2622), shows: true, cut: ''),
          );
        },
      );

      testWidgets(
        "when Search's review opens on the matcher, from Waiting on you, and the screen is captured, "
        "then the capture is 1206 × 2622, with your note on its line 7 and its agent's answer, and no text is cut at an edge.",
        (tester) async {
          await showSearchReview(tester, appStore, Brightness.dark);

          final size = await captureWindow(
            tester,
            'stores/app-store/6-review.dark',
          );

          expect(
            (
              size: size,
              shows: showsReviewNote(tester),
              cut: textsCut(tester).join(' | '),
            ),
            (size: const Size(1206, 2622), shows: true, cut: ''),
          );
        },
      );
    },
  );

  group(
    "Given the demo at 14:31 on 21 December 2026, on Google Play's screen, 1080 × 1920 pixels at 2.625×, in the light theme,",
    () {
      testWidgets(
        'when Map tiles opens and the screen is captured, '
        "then the capture is 1080 × 1920, with its agent's fix and its Allow? at its foot, and no text is cut at an edge.",
        (tester) async {
          await showMapTiles(tester, googlePlay, Brightness.light);

          final size = await captureWindow(
            tester,
            'stores/google-play/1-chat.light',
          );

          expect(
            (
              size: size,
              shows: showsAllow(tester),
              cut: textsCut(tester).join(' | '),
            ),
            (size: const Size(1080, 1920), shows: true, cut: ''),
          );
        },
      );

      testWidgets(
        'when Home shows on All, Map tiles allowed first, and the screen is captured, '
        "then the capture is 1080 × 1920, with one gold count, Release notes', and no text is cut at an edge.",
        (tester) async {
          await showHomeOnAll(tester, googlePlay, Brightness.light);

          final size = await captureWindow(
            tester,
            'stores/google-play/2-home.light',
          );

          expect(
            (
              size: size,
              shows: showsOneCount(tester),
              cut: textsCut(tester).join(' | '),
            ),
            (size: const Size(1080, 1920), shows: true, cut: ''),
          );
        },
      );

      testWidgets(
        "when Release notes' p1 opens over its chat on option A and the screen is captured, "
        'then the capture is 1080 × 1920, with its picture drawn, the notes as one list, and no text is cut at an edge.',
        (tester) async {
          await showReleaseNotesOnA(tester, googlePlay, Brightness.light);

          final size = await captureWindow(
            tester,
            'stores/google-play/3-decision.light',
          );

          expect(
            (
              size: size,
              shows: showsOptionA(tester),
              cut: textsCut(tester).join(' | '),
            ),
            (size: const Size(1080, 1920), shows: true, cut: ''),
          );
        },
      );

      testWidgets(
        "when Onboarding's welcome page opens with your note's thread and the screen is captured, "
        "then the capture is 1080 × 1920, with your note pinned on its second step and its agent's reply, and no text is cut at an edge.",
        (tester) async {
          await showWelcomePage(tester, googlePlay, Brightness.light);

          final size = await captureWindow(
            tester,
            'stores/google-play/4-page.light',
          );

          expect(
            (
              size: size,
              shows: showsPageThread(tester),
              cut: textsCut(tester).join(' | '),
            ),
            (size: const Size(1080, 1920), shows: true, cut: ''),
          );
        },
      );

      testWidgets(
        "when Onboarding's state opens and the screen is captured, "
        "then the capture is 1080 × 1920, with its team's Today and Next, no word in them cut short, and no text is cut at an edge.",
        (tester) async {
          await showTeamState(tester, googlePlay, Brightness.light);

          final size = await captureWindow(
            tester,
            'stores/google-play/5-team.light',
          );

          expect(
            (
              size: size,
              shows: showsToday(tester),
              cut: textsCut(tester).join(' | '),
            ),
            (size: const Size(1080, 1920), shows: true, cut: ''),
          );
        },
      );

      testWidgets(
        "when Search's review opens on the matcher, from Waiting on you, and the screen is captured, "
        "then the capture is 1080 × 1920, with your note on its line 7 and its agent's answer, and no text is cut at an edge.",
        (tester) async {
          await showSearchReview(tester, googlePlay, Brightness.light);

          final size = await captureWindow(
            tester,
            'stores/google-play/6-review.light',
          );

          expect(
            (
              size: size,
              shows: showsReviewNote(tester),
              cut: textsCut(tester).join(' | '),
            ),
            (size: const Size(1080, 1920), shows: true, cut: ''),
          );
        },
      );
    },
  );

  group(
    "Given the demo at 14:31 on 21 December 2026, on Google Play's screen, 1080 × 1920 pixels at 2.625×, in the dark theme,",
    () {
      testWidgets(
        'when Map tiles opens and the screen is captured, '
        "then the capture is 1080 × 1920, with its agent's fix and its Allow? at its foot, and no text is cut at an edge.",
        (tester) async {
          await showMapTiles(tester, googlePlay, Brightness.dark);

          final size = await captureWindow(
            tester,
            'stores/google-play/1-chat.dark',
          );

          expect(
            (
              size: size,
              shows: showsAllow(tester),
              cut: textsCut(tester).join(' | '),
            ),
            (size: const Size(1080, 1920), shows: true, cut: ''),
          );
        },
      );

      testWidgets(
        'when Home shows on All, Map tiles allowed first, and the screen is captured, '
        "then the capture is 1080 × 1920, with one gold count, Release notes', and no text is cut at an edge.",
        (tester) async {
          await showHomeOnAll(tester, googlePlay, Brightness.dark);

          final size = await captureWindow(
            tester,
            'stores/google-play/2-home.dark',
          );

          expect(
            (
              size: size,
              shows: showsOneCount(tester),
              cut: textsCut(tester).join(' | '),
            ),
            (size: const Size(1080, 1920), shows: true, cut: ''),
          );
        },
      );

      testWidgets(
        "when Release notes' p1 opens over its chat on option A and the screen is captured, "
        'then the capture is 1080 × 1920, with its picture drawn, the notes as one list, and no text is cut at an edge.',
        (tester) async {
          await showReleaseNotesOnA(tester, googlePlay, Brightness.dark);

          final size = await captureWindow(
            tester,
            'stores/google-play/3-decision.dark',
          );

          expect(
            (
              size: size,
              shows: showsOptionA(tester),
              cut: textsCut(tester).join(' | '),
            ),
            (size: const Size(1080, 1920), shows: true, cut: ''),
          );
        },
      );

      testWidgets(
        "when Onboarding's welcome page opens with your note's thread and the screen is captured, "
        "then the capture is 1080 × 1920, with your note pinned on its second step and its agent's reply, and no text is cut at an edge.",
        (tester) async {
          await showWelcomePage(tester, googlePlay, Brightness.dark);

          final size = await captureWindow(
            tester,
            'stores/google-play/4-page.dark',
          );

          expect(
            (
              size: size,
              shows: showsPageThread(tester),
              cut: textsCut(tester).join(' | '),
            ),
            (size: const Size(1080, 1920), shows: true, cut: ''),
          );
        },
      );

      testWidgets(
        "when Onboarding's state opens and the screen is captured, "
        "then the capture is 1080 × 1920, with its team's Today and Next, no word in them cut short, and no text is cut at an edge.",
        (tester) async {
          await showTeamState(tester, googlePlay, Brightness.dark);

          final size = await captureWindow(
            tester,
            'stores/google-play/5-team.dark',
          );

          expect(
            (
              size: size,
              shows: showsToday(tester),
              cut: textsCut(tester).join(' | '),
            ),
            (size: const Size(1080, 1920), shows: true, cut: ''),
          );
        },
      );

      testWidgets(
        "when Search's review opens on the matcher, from Waiting on you, and the screen is captured, "
        "then the capture is 1080 × 1920, with your note on its line 7 and its agent's answer, and no text is cut at an edge.",
        (tester) async {
          await showSearchReview(tester, googlePlay, Brightness.dark);

          final size = await captureWindow(
            tester,
            'stores/google-play/6-review.dark',
          );

          expect(
            (
              size: size,
              shows: showsReviewNote(tester),
              cut: textsCut(tester).join(' | '),
            ),
            (size: const Size(1080, 1920), shows: true, cut: ''),
          );
        },
      );
    },
  );
}
