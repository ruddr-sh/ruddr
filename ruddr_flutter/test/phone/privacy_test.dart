import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/backend/token_keep.dart';
import 'package:ruddr_flutter/src/phone/pair_with_pc.dart';
import 'package:ruddr_flutter/src/shell/changes_state.dart'
    show installedVersionProvider;
import 'package:ruddr_flutter/src/shell/feedback.dart' show AnswerSheet;
import 'package:ruddr_flutter/src/shell/whats_new.dart';
import 'package:url_launcher/url_launcher.dart' show LaunchMode;

import '../support/app.dart';
import '../support/captures.dart';
import '../support/fixtures.dart' show ChatState;
import '../support/links.dart';
import '../support/machine.dart' show openMachineSheet;
import '../support/motion.dart';
import '../support/pair_with_pc.dart' show studioKept;
import '../support/phone.dart';
import '../support/system.dart';
import 'demo_root_test.dart' show openOnPairing, tryDemo;

// Privacy, on the phone (L498; design page 101's #privacy, pins 18 and 19;
// page 77's phone-door): the stores want Ruddr's privacy page reachable in
// the app. Machine's sheet shows it on a line of its own under Ruddr's
// version, and Pair with your PC on its foot's last line, muted, under Try
// a demo; a tap on either opens ruddr.sh/privacy in the phone's browser.

/// Privacy, wherever it stands.
final privacy = find.text(privacyLabel);

/// Send feedback, on Privacy's line at Machine's sheet's foot.
final sendFeedback = find.text(AnswerSheet.title);

/// Ruddr's version at Machine's sheet's foot, as [startPaired] stamps it.
final version = find.text('Ruddr 0.320.0');

/// Starts the app on a paired phone, at rest, its build stamped 0.320.0,
/// its links opening into [links], and lets it settle on Home.
Future<void> startPaired(WidgetTester tester, OpenedLinks links) async {
  await pumpApp(
    tester,
    backend: FakeBackend(chats: ChatState.atRest),
    overrides: [
      installedVersionProvider.overrideWithValue('0.320.0'),
      links.override,
    ],
  );
  await settle(tester);
}

/// Of each of [texts], whether it shows its words whole: none past its
/// lines, none cut by what holds it, and none past the screen's edges.
List<bool> wholeOn(WidgetTester tester, List<Finder> texts) {
  final screen = Offset.zero & tester.view.physicalSize;
  return [
    for (final text in texts)
      () {
        final paragraph = tester.renderObject<RenderParagraph>(
          find
              .descendant(
                of: text,
                matching: find.byType(RichText),
                matchRoot: true,
              )
              .first,
        );
        final rect = tester.getRect(text);
        return !paragraph.didExceedMaxLines &&
            uncutOf(tester, text).intersect(rect) == rect &&
            screen.intersect(rect) == rect;
      }(),
  ];
}

void main() {
  group('Given a paired phone on Home,', () {
    late OpenedLinks links;

    setUp(() {
      links = OpenedLinks();
    });

    testWidgets(
      "when Machine's sheet opens, "
      "then Privacy stands at the start of a line of its own under Ruddr's version.",
      (tester) async {
        setPhoneDrawingSize(tester);
        await startPaired(tester, links);

        await openMachineSheet(tester);

        final privacyAt = tester.getRect(privacy);
        final versionAt = tester.getRect(version);
        expect(
          (
            under: privacyAt.top >= versionAt.bottom,
            start: (privacyAt.left - versionAt.left).abs() < 1,
          ),
          (under: true, start: true),
        );
      },
    );

    testWidgets(
      "when Machine's sheet opens and Privacy is tapped, "
      "then Ruddr's privacy page opens in the phone's browser, outside the app.",
      (tester) async {
        setPhoneDrawingSize(tester);
        await startPaired(tester, links);
        await openMachineSheet(tester);

        await tester.tap(privacy);
        await settle(tester);

        expect(links.opened, [
          (Uri.parse(privacyPage), LaunchMode.externalApplication),
        ]);
      },
    );

    testWidgets("when Machine's sheet opens and What's new is tapped, "
        "then What's new's sheet rises, and no page opens.", (tester) async {
      setPhoneDrawingSize(tester);
      await startPaired(tester, links);
      await openMachineSheet(tester);

      await tester.tap(find.text("What's new"));
      await settle(tester);

      expect(
        (
          sheet: find.byType(WhatsNewSheet).evaluate().length,
          opened: links.opened.length,
        ),
        (sheet: 1, opened: 0),
      );
    });

    testWidgets(
      "when Machine's sheet opens on a phone 320 wide, at the phone's largest text, 200 %, "
      "then Ruddr's version, What's new and Privacy each show their words whole.",
      (tester) async {
        setWindowSize(tester, Size(320, phoneDrawing.height));
        setTextScale(tester, largestText);
        await startPaired(tester, links);

        await openMachineSheet(tester);

        expect(wholeOn(tester, [version, find.text("What's new"), privacy]), [
          true,
          true,
          true,
        ]);
      },
    );

    testWidgets(
      "when Machine's sheet opens on the phone's drawing, at 100 %, "
      "then Send feedback stands across from Privacy, on its line, ending where What's new ends.",
      (tester) async {
        setPhoneDrawingSize(tester);
        await startPaired(tester, links);

        await openMachineSheet(tester);

        final feedbackAt = tester.getRect(sendFeedback);
        expect(
          feedbackAt.center.dy,
          moreOrLessEquals(tester.getRect(privacy).center.dy),
        );
        expect(
          feedbackAt.right,
          moreOrLessEquals(tester.getRect(find.text("What's new")).right),
        );
      },
    );

    testWidgets(
      "when Machine's sheet opens on a phone 320 wide, at the phone's largest text, 200 %, "
      'then Send feedback stands under Privacy, its words whole.',
      (tester) async {
        setWindowSize(tester, Size(320, phoneDrawing.height));
        setTextScale(tester, largestText);
        await startPaired(tester, links);

        await openMachineSheet(tester);

        expect(
          tester.getRect(sendFeedback).top,
          greaterThanOrEqualTo(tester.getRect(privacy).bottom),
        );
        expect(wholeOn(tester, [sendFeedback]), [true]);
      },
    );
  });

  group('Given an Android phone that holds no token, on Pair with your PC,', () {
    late OpenedLinks links;

    setUp(() {
      links = OpenedLinks();
    });

    testWidgets(
      'when it shows, '
      'then Privacy stands under Try a demo, apart from it, at the foot of the screen.',
      (tester) async {
        await openOnPairing(tester, overrides: [links.override]);

        final privacyAt = tester.getRect(privacy);
        final screen = tester.getRect(find.byType(PairWithPcScreen));
        expect(
          (
            under: privacyAt.top >= tester.getRect(tryDemo).bottom,
            inside: screen.contains(privacyAt.bottomCenter),
          ),
          (under: true, inside: true),
        );
      },
    );

    testWidgets(
      'when Privacy is tapped, '
      "then Ruddr's privacy page opens in the phone's browser, outside the app.",
      (tester) async {
        await openOnPairing(tester, overrides: [links.override]);

        await tester.tap(privacy);
        await settle(tester);

        expect(links.opened, [
          (Uri.parse(privacyPage), LaunchMode.externalApplication),
        ]);
      },
    );

    testWidgets(
      "when it shows on a phone 320 wide, at the phone's largest text, 200 %, "
      'then Try a demo and Privacy each show their words whole.',
      (tester) async {
        await openOnPairing(tester, overrides: [links.override]);

        setWindowSize(tester, Size(320, phoneDrawing.height));
        setTextScale(tester, largestText);
        await tester.pump();
        // Its foot comes after its group as it scrolls, on a screen too
        // short for both.
        await tester.ensureVisible(privacy);
        await tester.pump();

        expect(wholeOn(tester, [tryDemo, privacy]), [true, true]);
      },
    );
  });

  testWidgets(
    'Given an Android phone that holds no token and keeps Studio-PC, as after its PC reset its pairing, on Pair with your PC, '
    'when Privacy is tapped, '
    "then Ruddr's privacy page opens in the phone's browser, outside the app.",
    (tester) async {
      final links = OpenedLinks();
      await openOnPairing(
        tester,
        keep: MemoryTokens(null, studioKept),
        overrides: [links.override],
      );

      await tester.tap(privacy);
      await settle(tester);

      expect(links.opened, [
        (Uri.parse(privacyPage), LaunchMode.externalApplication),
      ]);
    },
  );

  testWidgets(
    "Given a paired phone on Home, whose phone's browser doesn't open, "
    "when Machine's sheet opens and Privacy is tapped, "
    "then the app reports that it couldn't open Ruddr's privacy page.",
    (tester) async {
      setPhoneDrawingSize(tester);
      await startPaired(tester, OpenedLinks(opens: false));
      await openMachineSheet(tester);

      await tester.tap(privacy);
      await settle(tester);

      final error = tester.takeException();
      expect(error, isA<StateError>());
    },
  );

  testWidgets('Given a paired phone on Home, in the light theme, '
      "when Machine's sheet opens and is captured, "
      'then the capture is the size of the drawing.', (tester) async {
    setPhoneDrawingSize(tester);
    setSystemBrightness(tester, Brightness.light);
    await startPaired(tester, OpenedLinks());
    await openMachineSheet(tester);

    final size = await captureWindow(tester, 'privacy-machine.light');

    expect(size, phoneDrawing);
  });

  testWidgets('Given a paired phone on Home, in the dark theme, '
      "when Machine's sheet opens and is captured, "
      'then the capture is the size of the drawing.', (tester) async {
    setPhoneDrawingSize(tester);
    setSystemBrightness(tester, Brightness.dark);
    await startPaired(tester, OpenedLinks());
    await openMachineSheet(tester);

    final size = await captureWindow(tester, 'privacy-machine.dark');

    expect(size, phoneDrawing);
  });

  testWidgets('Given an Android phone that holds no token, in the light theme, '
      'when Pair with your PC is captured, '
      'then the capture is the size of the drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.light);
    await openOnPairing(tester);

    final size = await captureWindow(tester, 'privacy-pair.light');

    expect(size, phoneDrawing);
  });

  testWidgets('Given an Android phone that holds no token, in the dark theme, '
      'when Pair with your PC is captured, '
      'then the capture is the size of the drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.dark);
    await openOnPairing(tester);

    final size = await captureWindow(tester, 'privacy-pair.dark');

    expect(size, phoneDrawing);
  });
}
