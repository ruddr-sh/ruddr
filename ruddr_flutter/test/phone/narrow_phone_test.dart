import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/phone/pair_with_pc.dart' show privacyLabel;
import 'package:ruddr_flutter/src/shell/chat_filter.dart';
import 'package:ruddr_flutter/src/shell/window_frame.dart' show WindowFrame;
import 'package:ruddr_flutter/src/widgets/buttons.dart';
import 'package:ruddr_flutter/src/widgets/touch_target.dart';

import '../support/app.dart';
import '../support/fixtures.dart' show ChatState;
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/semantics.dart';
import 'demo_root_test.dart' show openOnPairing, tryDemo;

// A narrow phone with its largest text (L513): at 320 wide, Home's bar
// keeps its buttons whole, at their size and their touch, Chats and
// Projects shrinking as one to fit it: never under their size at 100 %
// where that fits, and under it on a phone too narrow for it, as one 320
// wide. A wide button's words shrink within it, as Pair with your PC's
// Scan the code and Type it instead.

/// A phone 320 wide, the narrowest the stores still list, at the phone
/// drawing's height.
final narrowPhone = Size(320, phoneDrawing.height);

/// Home's bar in Chats, by what screen readers call its parts: the two
/// views, then Find, the filter, Bring in and New chat.
const chatsBar = [
  'Chats',
  'Projects',
  'Find',
  ChatFilter.label,
  'Bring in',
  'New chat',
];

/// Home's bar in Projects: the two views, then Find and New project, the
/// filter showing on Chats alone.
const projectsBar = ['Chats', 'Projects', 'Find', 'New project'];

/// Pair with your PC's two ways to pair.
const pairingButtons = ['Scan the code', 'Type it instead'];

/// The wide button [label] names.
Finder buttonNamed(String label) => find.widgetWithText(Button, label);

/// Find's glass on Home's bar.
final findGlass = find.byWidgetPredicate(
  (widget) => widget is IconButtonGhost && widget.label == 'Find',
);

/// Starts the app on a paired phone [size] wide, or in a desktop window
/// that size when it has a [frame], its text at [scale] of its size, and
/// lets it settle on Home, in Projects when [projects].
Future<void> startHome(
  WidgetTester tester, {
  required Size size,
  required double scale,
  WindowFrame? frame,
  bool projects = false,
}) async {
  setWindowSize(tester, size);
  setTextScale(tester, scale);
  await pumpApp(
    tester,
    backend: FakeBackend(chats: ChatState.atRest),
    frame: frame,
    onPhone: frame == null ? null : false,
  );
  await settle(tester);
  if (projects) {
    await tester.tap(find.text('Projects'));
    await settle(tester);
  }
}

/// Opens the app on Pair with your PC, on an Android phone that holds no
/// token, then makes it [narrowPhone] wide, its text at [scale] of its
/// size: [openOnPairing] sizes it as the phone's drawing.
Future<void> openNarrowPairing(
  WidgetTester tester, {
  required double scale,
}) async {
  await openOnPairing(tester);
  setWindowSize(tester, narrowPhone);
  setTextScale(tester, scale);
  await tester.pump();
  await settle(tester);
}

/// What runs over, the first error a layout reported, and how tall each of
/// [buttons] is to touch, as screen readers find it.
({Object? overflow, List<double> touch}) standing(
  WidgetTester tester,
  List<String> buttons,
) => (
  overflow: tester.takeException(),
  touch: [
    for (final button in buttons)
      tester.getSemantics(find.bySemanticsLabel(button).first).rect.height,
  ],
);

/// Whether [label]'s words are cut, drawn with an ellipsis for want of room.
bool cutOff(WidgetTester tester, String label) => tester
    .renderObject<RenderParagraph>(
      find
          .descendant(
            of: find.text(label),
            matching: find.byType(RichText),
            matchRoot: true,
          )
          .first,
    )
    .didExceedMaxLines;

/// The size [label]'s words are drawn at, and their size at 100 %.
({double drawn, double at100}) sizeOf(WidgetTester tester, String label) {
  final paragraph = tester.renderObject<RenderParagraph>(
    find
        .descendant(
          of: find.text(label),
          matching: find.byType(RichText),
          matchRoot: true,
        )
        .first,
  );
  final at100 = paragraph.text.style!.fontSize!;
  return (drawn: paragraph.textScaler.scale(at100), at100: at100);
}

void main() {
  readsSemantics();

  group('Given a paired phone 320 wide, on Home in Chats,', () {
    testWidgets(
      'when its text is at 100 %, '
      'then nothing on its bar runs over, Projects ending before Find, each of its buttons at least 48 px tall to touch.',
      (tester) async {
        await startHome(tester, size: narrowPhone, scale: 1);

        final bar = standing(tester, chatsBar);
        expect(bar.overflow, isNull);
        expect(
          tester.getRect(find.text('Projects')).right,
          lessThanOrEqualTo(tester.getRect(findGlass).left),
        );
        expect(bar.touch, everyElement(greaterThanOrEqualTo(minTouch)));
      },
    );

    testWidgets(
      "when its text is at Android's Largest before 14, 130 %, "
      'then nothing on its bar runs over, Projects ending before Find, each of its buttons at least 48 px tall to touch.',
      (tester) async {
        await startHome(tester, size: narrowPhone, scale: largestBefore14);

        final bar = standing(tester, chatsBar);
        expect(bar.overflow, isNull);
        expect(
          tester.getRect(find.text('Projects')).right,
          lessThanOrEqualTo(tester.getRect(findGlass).left),
        );
        expect(bar.touch, everyElement(greaterThanOrEqualTo(minTouch)));
      },
    );

    testWidgets(
      "when its text is at the phone's largest, 200 %, "
      'then nothing on its bar runs over, Projects ending before Find, each of its buttons at least 48 px tall to touch.',
      (tester) async {
        await startHome(tester, size: narrowPhone, scale: largestText);

        final bar = standing(tester, chatsBar);
        expect(bar.overflow, isNull);
        expect(
          tester.getRect(find.text('Projects')).right,
          lessThanOrEqualTo(tester.getRect(findGlass).left),
        );
        expect(bar.touch, everyElement(greaterThanOrEqualTo(minTouch)));
      },
    );

    testWidgets(
      "when its text is at the phone's largest, 200 %, and Projects is tapped 20 px under the middle of its words, "
      'then Home shows Projects, within its 48 px of touch.',
      (tester) async {
        await startHome(tester, size: narrowPhone, scale: largestText);

        await tester.tapAt(
          tester.getCenter(find.text('Projects')) + const Offset(0, 20),
        );
        await settle(tester);

        expect(find.bySemanticsLabel('New project'), findsOneWidget);
      },
    );

    testWidgets(
      "when its text is at the phone's largest, 200 %, "
      'then Chats and Projects stand whole and shrink alike once their gaps close (L513, A596).',
      (tester) async {
        await startHome(tester, size: narrowPhone, scale: largestText);

        final chats = sizeOf(tester, 'Chats');
        final projects = sizeOf(tester, 'Projects');
        expect(
          (
            same: chats.drawn == projects.drawn,
            shrunk: chats.drawn < largestText * chats.at100,
            whole: !cutOff(tester, 'Chats') && !cutOff(tester, 'Projects'),
          ),
          (same: true, shrunk: true, whole: true),
        );
      },
    );
  });

  testWidgets('Given a paired phone 412 wide, on Home in Chats, '
      'when its text grows to 160 %, '
      'then the gaps narrow and both labels keep the requested size (A596).', (
    tester,
  ) async {
    double gapBetweenLinks() =>
        tester.getTopLeft(find.text('Projects')).dx -
        tester.getTopRight(find.text('Chats')).dx;
    await startHome(tester, size: phoneDrawing, scale: 1);
    final usualGap = gapBetweenLinks();

    const scale = 1.6;
    setTextScale(tester, scale);
    await settle(tester);

    final chats = sizeOf(tester, 'Chats');
    final projects = sizeOf(tester, 'Projects');
    expect(
      (
        chats: chats.drawn / chats.at100,
        projects: projects.drawn / projects.at100,
        tighter: gapBetweenLinks() < usualGap,
        apart:
            tester.getRect(find.text('Projects')).right <=
            tester.getRect(findGlass).left,
      ),
      (chats: scale, projects: scale, tighter: true, apart: true),
    );
  });

  testWidgets(
    'Given Home in Chats on a phone 360 points wide, '
    'when its text grows to the cap, '
    'then both view labels stay whole and separate and Projects ends before Find’s touch target (A596).',
    (tester) async {
      await startHome(tester, size: const Size(360, 800), scale: 1);
      final chats = find.text('Chats');
      final projects = find.text('Projects');
      final projectsTarget = find.ancestor(
        of: projects,
        matching: find.byType(TouchTarget),
      );
      final findTarget = find.descendant(
        of: findGlass,
        matching: find.byType(TouchTarget),
      );

      setTextScale(tester, largestText);
      await settle(tester);

      final projectsTouch = tester.renderObject<RenderTouchTarget>(
        projectsTarget,
      );
      final findTouch = tester.renderObject<RenderTouchTarget>(findTarget);
      final projectsEnd = projectsTouch.localToGlobal(
        projectsTouch.touch.topRight,
      );
      final findStart = findTouch.localToGlobal(findTouch.touch.topLeft);
      expect(
        tester.getRect(chats).right,
        lessThan(tester.getRect(projects).left),
      );
      expect(cutOff(tester, 'Chats'), isFalse);
      expect(cutOff(tester, 'Projects'), isFalse);
      expect(projectsEnd.dx, lessThanOrEqualTo(findStart.dx));
    },
  );

  group('Given a paired phone 320 wide, on Home in Projects,', () {
    testWidgets(
      'when its text is at 100 %, '
      'then nothing on its bar runs over, Projects ending before Find, each of its buttons at least 48 px tall to touch.',
      (tester) async {
        await startHome(tester, size: narrowPhone, scale: 1, projects: true);

        final bar = standing(tester, projectsBar);
        expect(bar.overflow, isNull);
        expect(
          tester.getRect(find.text('Projects')).right,
          lessThanOrEqualTo(tester.getRect(findGlass).left),
        );
        expect(bar.touch, everyElement(greaterThanOrEqualTo(minTouch)));
      },
    );

    testWidgets(
      "when its text is at Android's Largest before 14, 130 %, "
      'then nothing on its bar runs over, Projects ending before Find, each of its buttons at least 48 px tall to touch.',
      (tester) async {
        await startHome(
          tester,
          size: narrowPhone,
          scale: largestBefore14,
          projects: true,
        );

        final bar = standing(tester, projectsBar);
        expect(bar.overflow, isNull);
        expect(
          tester.getRect(find.text('Projects')).right,
          lessThanOrEqualTo(tester.getRect(findGlass).left),
        );
        expect(bar.touch, everyElement(greaterThanOrEqualTo(minTouch)));
      },
    );

    testWidgets(
      "when its text is at the phone's largest, 200 %, "
      'then nothing on its bar runs over, Projects ending before Find, each of its buttons at least 48 px tall to touch.',
      (tester) async {
        await startHome(
          tester,
          size: narrowPhone,
          scale: largestText,
          projects: true,
        );

        final bar = standing(tester, projectsBar);
        expect(bar.overflow, isNull);
        expect(
          tester.getRect(find.text('Projects')).right,
          lessThanOrEqualTo(tester.getRect(findGlass).left),
        );
        expect(bar.touch, everyElement(greaterThanOrEqualTo(minTouch)));
      },
    );
  });

  group(
    'Given an Android phone 320 wide that holds no token, on Pair with your PC,',
    () {
      testWidgets(
        'when its text is at 100 %, '
        'then nothing on it runs over, Scan the code and Type it instead each at least 48 px tall to touch.',
        (tester) async {
          await openNarrowPairing(tester, scale: 1);

          final pairing = standing(tester, pairingButtons);
          expect(pairing.overflow, isNull);
          expect(pairing.touch, everyElement(greaterThanOrEqualTo(minTouch)));
        },
      );

      testWidgets(
        "when its text is at Android's Largest before 14, 130 %, "
        'then nothing on it runs over, Scan the code and Type it instead each at least 48 px tall to touch.',
        (tester) async {
          await openNarrowPairing(tester, scale: largestBefore14);

          final pairing = standing(tester, pairingButtons);
          expect(pairing.overflow, isNull);
          expect(pairing.touch, everyElement(greaterThanOrEqualTo(minTouch)));
        },
      );

      testWidgets(
        "when its text is at the phone's largest, 200 %, "
        'then nothing on it runs over, Scan the code and Type it instead each at least 48 px tall to touch.',
        (tester) async {
          await openNarrowPairing(tester, scale: largestText);

          final pairing = standing(tester, pairingButtons);
          expect(pairing.overflow, isNull);
          expect(pairing.touch, everyElement(greaterThanOrEqualTo(minTouch)));
        },
      );

      testWidgets(
        "when its text is at the phone's largest, 200 %, "
        'then the words of Scan the code and Type it instead are drawn whole, neither cut.',
        (tester) async {
          await openNarrowPairing(tester, scale: largestText);

          expect(
            [for (final label in pairingButtons) cutOff(tester, label)],
            [false, false],
          );
        },
      );

      testWidgets(
        "when its text is at the phone's largest, 200 %, "
        'then what to do, Scan the code, Type it instead, Try a demo and Privacy stand one under the other, none over another, within its width (L556).',
        (tester) async {
          await openNarrowPairing(tester, scale: largestText);

          final stood = [
            for (final each in [
              find.textContaining('Get Ruddr for your PC at ruddr.sh.'),
              buttonNamed('Scan the code'),
              buttonNamed('Type it instead'),
              tryDemo,
              find.text(privacyLabel),
            ])
              tester.getRect(each),
          ];
          expect([
            for (final (index, rect) in stood.indexed)
              (
                under: index == 0 || rect.top >= stood[index - 1].bottom,
                within: rect.left >= 0 && rect.right <= narrowPhone.width,
              ),
          ], List.filled(stood.length, (under: true, within: true)));
        },
      );
    },
  );

  testWidgets(
    'Given a paired desktop window 400 × 800, as narrow as the phone\'s layout, on Home in Chats, '
    'when its text is at 100 %, '
    'then nothing on its bar runs over, Projects ending before Find.',
    (tester) async {
      await startHome(
        tester,
        size: const Size(400, 800),
        scale: 1,
        frame: FakeFrame(),
      );

      expect(tester.takeException(), isNull);
      expect(
        tester.getRect(find.text('Projects')).right,
        lessThanOrEqualTo(tester.getRect(findGlass).left),
      );
    },
  );
}
