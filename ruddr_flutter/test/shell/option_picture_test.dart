import 'dart:async';

import 'package:flutter/gestures.dart' show kDoubleTapTimeout;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/shell/decision_field.dart';
import 'package:ruddr_flutter/src/shell/decision_view.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart'
    show PageQuestionShows;
import 'package:ruddr_flutter/src/shell/message_images.dart';
import 'package:ruddr_flutter/src/shell/option_picture.dart';
import 'package:ruddr_flutter/src/shell/side_widths.dart' show SideWidths;
import 'package:ruddr_flutter/src/theme/motion.dart';

import '../support/app.dart';
import '../support/decision_panel.dart';
import '../support/key_stops.dart' show tab, tabTo;
import '../support/motion.dart';
import '../support/option_pictures.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/phone.dart' show setTextScale, setWindowSize;
import '../support/semantics.dart';
import '../support/side_lines.dart' show dragMouse, panelLineOf;
import 'page_one_margin_test.dart' show marginWeb;

// You see an option's picture whole (decisions.md, *You see an option's
// picture whole*; small-r11/p1 A): beside its words where both have room, else
// under them, never taller than two thirds of the decision you see, or in a
// narrow column than what you see, nor larger than its own size; and a click
// opens it over the window, from where ← and → go to the other options'.

const _theirs = Size(1589, 993);

/// As tall as a drawing, and wide enough for a decision over half of it.
const _low = Size(1636, 800);

/// Expects [picture] to show one [own] large whole, in its own shape: at most
/// [share] as tall as what you see, [seen], and no larger than it is.
void _expectWhole(
  Rect picture,
  Size own, {
  required Rect seen,
  double share = 2 / 3,
}) {
  expect(
    picture.width / picture.height,
    moreOrLessEquals(own.width / own.height, epsilon: .1),
  );
  expect(picture.height, lessThanOrEqualTo(seen.height * share + 1));
  expect(picture.width, lessThanOrEqualTo(own.width + 1));
}

/// Expects a picture beside its words, from their top, half the width at most.
void _expectBeside(({Rect words, Rect picture, Rect room, Rect seen}) stand) {
  expect(stand.picture.left, greaterThan(stand.words.right));
  expect(stand.picture.top, moreOrLessEquals(stand.words.top, epsilon: 1));
  expect(stand.picture.width, lessThanOrEqualTo(stand.room.width / 2 + 1));
}

/// Expects a picture under its words, from where they start, the width theirs.
void _expectUnder(({Rect words, Rect picture, Rect room, Rect seen}) stand) {
  expect(stand.picture.top, greaterThanOrEqualTo(stand.words.bottom));
  expect(stand.picture.left, moreOrLessEquals(stand.words.left, epsilon: 1));
  expect(stand.words.width, moreOrLessEquals(stand.room.width, epsilon: 1));
}

/// Opens P9, of [options], in the page's margin, 413 px wide, in a window
/// 1589 × 993.
Future<void> _showInMargin(
  WidgetTester tester,
  List<PicturedOption> options,
) async {
  await startWithPage(
    tester,
    picturedOnPage(options),
    marginWeb(),
    frame: FakeFrame(),
    size: _theirs,
  );
  await openPageExpanded(tester, shows: PageQuestionShows(PagesPage.p9.id));
}

/// Opens the picture of the option [id], scrolled to, by a click on it.
Future<void> _open(WidgetTester tester, String id) async {
  await tester.ensureVisible(wellOf(id));
  await settle(tester);
  await tester.tap(wellOf(id));
  await tester.pump();
  await settle(tester);
}

Future<void> _press(WidgetTester tester, LogicalKeyboardKey key) async {
  await tester.sendKeyEvent(key);
  await tester.pump();
  await settle(tester);
}

/// Clicks the picture opened over the window, which folds back once no second
/// click can come.
Future<void> _shut(WidgetTester tester) async {
  await tester.tap(openedPicture);
  await tester.pump(kDoubleTapTimeout);
  await settle(tester);
}

/// The option whose picture is opened over the window; null while none is.
String? _opened(WidgetTester tester) => [
  for (final name in ['A · On LinkedIn', 'B · On the site'])
    if (openedAs(name).evaluate().isNotEmpty) name,
].singleOrNull;

/// The arrow over the picture that says [label].
Finder _arrow(String label) => find.descendant(
  of: find.byType(WholeImage),
  matching: find.bySemanticsLabel(label),
);

void main() {
  readsSemantics();

  group('Given a decision over most of a window of 1589 × 993,', () {
    testWidgets('when an option has a square picture, '
        'then it stands whole beside its words, which keep 340 px at least.', (
      tester,
    ) async {
      await showPictured(
        tester,
        picturedBackend([optionWith(square, title: 'On LinkedIn')]),
        size: _theirs,
      );

      final stand = standOf(tester, 0);
      _expectWhole(stand.picture, square, seen: stand.seen);
      _expectBeside(stand);
      expect(stand.words.width, greaterThanOrEqualTo(340));
    });

    testWidgets(
      "when an option has a phone's screen, "
      'then it stands whole beside its words, which have the rest of the width.',
      (tester) async {
        await showPictured(
          tester,
          picturedBackend([optionWith(phoneScreen, title: 'On a phone')]),
          size: _theirs,
        );

        final stand = standOf(tester, 0);
        _expectWhole(stand.picture, phoneScreen, seen: stand.seen);
        _expectBeside(stand);
        expect(stand.words.width, greaterThan(stand.room.width / 2));
      },
    );

    testWidgets('when an option has a strip five times as wide as tall, '
        'then it stands whole under its words, as wide as they are.', (
      tester,
    ) async {
      await showPictured(
        tester,
        picturedBackend([optionWith(strip, title: 'Across the page')]),
        size: _theirs,
      );

      final stand = standOf(tester, 0);
      _expectWhole(stand.picture, strip, seen: stand.seen);
      _expectUnder(stand);
      expect(
        stand.picture.width,
        moreOrLessEquals(stand.words.width, epsilon: 1),
      );
    });

    testWidgets('when an option has a picture of 320 × 200, '
        'then it stands at its own size, never enlarged.', (tester) async {
      await showPictured(
        tester,
        picturedBackend([optionWith(small, title: 'An icon')]),
        size: _theirs,
      );

      final stand = standOf(tester, 0);
      expect(stand.picture.width, moreOrLessEquals(small.width, epsilon: 1));
      expect(stand.picture.height, moreOrLessEquals(small.height, epsilon: 1));
    });

    testWidgets(
      'when its options have a square picture, a strip and one their agent never made, '
      'then each stands by its own shape, and the last says it has no picture.',
      (tester) async {
        await showPictured(
          tester,
          picturedBackend([
            optionWith(square, title: 'On LinkedIn'),
            optionWith(strip, title: 'Across the page'),
            optionWith(null, title: 'Neither'),
          ]),
          size: _theirs,
        );

        _expectBeside(standOf(tester, 0));
        _expectUnder(standOf(tester, 1));
        final missing = standOf(tester, 2);
        _expectWhole(missing.picture, square, seen: missing.seen);
        _expectBeside(missing);
        expect(
          find.descendant(of: wellOf('C'), matching: find.text('No picture')),
          findsOneWidget,
        );
      },
    );
  });

  testWidgets(
    'Given an option with a picture of 1080 × 490 and a window of 1589 × 993, '
    'when its decision is given the window, '
    'then the picture stands whole beside its words, which keep 340 px at least.',
    (tester) async {
      await showPictured(
        tester,
        picturedBackend([optionWith(wide, title: 'On the site')]),
        size: _theirs,
        expanded: true,
      );

      final stand = standOf(tester, 0);
      _expectWhole(stand.picture, wide, seen: stand.seen);
      _expectBeside(stand);
      expect(stand.words.width, greaterThanOrEqualTo(340));
    },
  );

  testWidgets(
    "Given an option with a phone's screen and a window of 1589 × 993, "
    'when its decision is given the window, '
    'then the picture stands whole beside its words, no taller than two thirds of the decision you see.',
    (tester) async {
      await showPictured(
        tester,
        picturedBackend([optionWith(phoneScreen, title: 'On a phone')]),
        size: _theirs,
        expanded: true,
      );

      final stand = standOf(tester, 0);
      _expectWhole(stand.picture, phoneScreen, seen: stand.seen);
      _expectBeside(stand);
    },
  );

  testWidgets(
    'Given a decision given the window, its options A and B with pictures, '
    "when you click A's, press →, ← and Escape, then click it again and click it shut, "
    "then it opens on A, goes to B's and back, and folds back both times.",
    (tester) async {
      await showPictured(
        tester,
        picturedBackend([
          optionWith(square, title: 'On LinkedIn'),
          optionWith(wide, title: 'On the site'),
        ]),
        size: _theirs,
        expanded: true,
      );
      final shown = <String?>[];

      await _open(tester, 'A');
      shown.add(_opened(tester));
      await _press(tester, LogicalKeyboardKey.arrowRight);
      shown.add(_opened(tester));
      await _press(tester, LogicalKeyboardKey.arrowLeft);
      shown.add(_opened(tester));
      await _press(tester, LogicalKeyboardKey.escape);
      shown.add(_opened(tester));
      await _open(tester, 'A');
      shown.add(_opened(tester));
      await _shut(tester);
      shown.add(_opened(tester));

      expect(shown, [
        'A · On LinkedIn',
        'B · On the site',
        'A · On LinkedIn',
        null,
        'A · On LinkedIn',
        null,
      ]);
      expect(find.byType(WholeImage), findsNothing);
    },
  );

  group('Given a decision over most of a window of 1636 × 800,', () {
    testWidgets('when an option has a square picture, '
        'then it stands whole beside its words, which keep 340 px at least.', (
      tester,
    ) async {
      await showPictured(
        tester,
        picturedBackend([optionWith(square, title: 'On LinkedIn')]),
        size: _low,
      );

      final stand = standOf(tester, 0);
      _expectWhole(stand.picture, square, seen: stand.seen);
      _expectBeside(stand);
      expect(stand.words.width, greaterThanOrEqualTo(340));
    });

    testWidgets(
      'when an option has a picture of 1080 × 490, more than half as large again under its words, '
      'then it stands whole under them.',
      (tester) async {
        await showPictured(
          tester,
          picturedBackend([optionWith(wide, title: 'On the site')]),
          size: _low,
        );

        final stand = standOf(tester, 0);
        _expectWhole(stand.picture, wide, seen: stand.seen);
        _expectUnder(stand);
      },
    );

    testWidgets('when an option has a square picture and the text is at 200 %, '
        'then it stands whole under its words, which take the width.', (
      tester,
    ) async {
      setTextScale(tester, 2);
      await showPictured(
        tester,
        picturedBackend([optionWith(square, title: 'On LinkedIn')]),
        size: _low,
      );

      final stand = standOf(tester, 0);
      _expectWhole(stand.picture, square, seen: stand.seen);
      _expectUnder(stand);
    });

    testWidgets(
      'when any of its options can be chosen and you click the picture of 2, '
      'then the picture opens and 2 stays as it was, not picked.',
      (tester) async {
        await showPictured(
          tester,
          picturedBackend([
            optionWith(small, title: 'On LinkedIn'),
            optionWith(small, title: 'On the site'),
          ], kind: DecisionKind.several),
          size: _low,
        );

        await _open(tester, '2');

        expect(openedAs('2 · On the site'), findsOneWidget);
        expect(
          [
            for (final mark in tester.widgetList<ChoiceMark>(
              inPanel(find.byType(ChoiceMark)),
            ))
              mark.picked,
          ],
          [false, false],
        );
      },
    );
  });

  testWidgets(
    'Given a decision in the side panel, 472 px wide beside the chat, in a window of 1589 × 993, '
    "when an option has a phone's screen, "
    'then it stands whole under its words, over two thirds as tall as what you see and no taller than that.',
    (tester) async {
      await showPictured(
        tester,
        picturedBackend([optionWith(phoneScreen, title: 'On a phone')]),
        size: _theirs,
        panel: SideWidths.drawnPanel,
      );

      final stand = standOf(tester, 0);
      _expectWhole(stand.picture, phoneScreen, seen: stand.seen, share: 1);
      _expectUnder(stand);
      expect(stand.picture.height, greaterThan(stand.seen.height * 2 / 3));
    },
  );

  group("Given a page's question in its margin, 413 px wide,", () {
    testWidgets('when its options have a square picture and one of 1080 × 490, '
        'then each stands whole under its words, as wide as they are.', (
      tester,
    ) async {
      await _showInMargin(tester, [
        optionWith(square, title: 'On LinkedIn'),
        optionWith(wide, title: 'On the site'),
      ]);

      for (final (at, own) in [square, wide].indexed) {
        final stand = standOf(tester, at);
        _expectWhole(stand.picture, own, seen: stand.seen);
        _expectUnder(stand);
        expect(
          stand.picture.width,
          moreOrLessEquals(stand.words.width, epsilon: 1),
        );
      }
    });

    testWidgets(
      "when an option has a phone's screen, "
      'then it stands whole under its words, over two thirds as tall as what you see and no taller than that.',
      (tester) async {
        await _showInMargin(tester, [
          optionWith(phoneScreen, title: 'On a phone'),
        ]);

        final stand = standOf(tester, 0);
        _expectWhole(stand.picture, phoneScreen, seen: stand.seen, share: 1);
        _expectUnder(stand);
        expect(stand.picture.height, greaterThan(stand.seen.height * 2 / 3));
      },
    );

    testWidgets("when you click an option's picture, "
        'then it opens over the whole window.', (tester) async {
      await _showInMargin(tester, [optionWith(square, title: 'On LinkedIn')]);

      await _open(tester, 'A');

      expect(tester.getRect(find.byType(WholeImage)), Offset.zero & _theirs);
      expect(
        tester.getCenter(openedPicture),
        offsetMoreOrLessEquals(_theirs.center(Offset.zero), epsilon: 1),
      );
    });

    testWidgets(
      "when you click A's picture, press →, ← and Escape, then click it again and click it shut, "
      "then it opens on A, goes to B's and back, and folds back both times.",
      (tester) async {
        await _showInMargin(tester, [
          optionWith(square, title: 'On LinkedIn'),
          optionWith(wide, title: 'On the site'),
        ]);
        final shown = <String?>[];

        await _open(tester, 'A');
        shown.add(_opened(tester));
        await _press(tester, LogicalKeyboardKey.arrowRight);
        shown.add(_opened(tester));
        await _press(tester, LogicalKeyboardKey.arrowLeft);
        shown.add(_opened(tester));
        await _press(tester, LogicalKeyboardKey.escape);
        shown.add(_opened(tester));
        await _open(tester, 'A');
        shown.add(_opened(tester));
        await _shut(tester);
        shown.add(_opened(tester));

        expect(shown, [
          'A · On LinkedIn',
          'B · On the site',
          'A · On LinkedIn',
          null,
          'A · On LinkedIn',
          null,
        ]);
        expect(find.byType(WholeImage), findsNothing);
      },
    );
  });

  group(
    'Given a decision read at the head of B, A over it with a picture beside its words,',
    () {
      final options = [
        optionWith(phoneScreen, title: 'On a phone'),
        optionWith(
          small,
          title: 'On the site',
          words: List.filled(8, optionWords).join('\n\n'),
        ),
      ];

      /// Opens it in a window [_theirs] large, its panel [panel] wide beside
      /// the chat, or as wide as it goes, B's head at the view's top.
      Future<({FakeBackend backend, Rect head})> read(
        WidgetTester tester, {
        double? panel,
      }) async {
        final backend = picturedBackend(options);
        await showPictured(tester, backend, size: _theirs, panel: panel);
        final head = find.text('On the site').hitTestable();
        await tester.drag(
          find.byType(DecisionSight),
          Offset(
            0,
            tester.getRect(find.byType(DecisionSight)).top -
                tester.getRect(find.text('On the site')).top +
                40,
          ),
        );
        await settle(tester);
        return (backend: backend, head: tester.getRect(head));
      }

      testWidgets(
        "when the window is dragged so narrow that A's picture goes under its words, "
        "then B's head stays where it is.",
        (tester) async {
          final (backend: _, :head) = await read(tester);
          _expectBeside(standOf(tester, 0));

          for (var width = _theirs.width; width > 900; width -= 60) {
            setWindowSize(tester, Size(width, _theirs.height));
            await tester.pump();
          }
          await settle(tester);

          _expectUnder(standOf(tester, 0));
          expect(
            tester.getRect(find.text('On the site')).top,
            moreOrLessEquals(head.top, epsilon: 1),
          );
        },
      );

      testWidgets(
        "when its panel, 700 px wide beside the chat, is dragged so narrow that A's picture goes under its words, "
        "then B's head stays where it is.",
        (tester) async {
          final (backend: _, :head) = await read(tester, panel: 700);
          _expectBeside(standOf(tester, 0));

          await dragMouse(tester, panelLineOf(tester), 240);
          await settle(tester);

          _expectUnder(standOf(tester, 0));
          expect(
            tester.getRect(find.text('On the site')).top,
            moreOrLessEquals(head.top, epsilon: 1),
          );
        },
      );

      testWidgets("when its agent puts a strip in the place of A's picture, "
          "then B's head stays where it is, A's strip under its words.", (
        tester,
      ) async {
        final (:backend, :head) = await read(tester);
        final patched = [optionWith(strip, title: 'On a phone'), options.last];

        for (final MapEntry(key: (id, name), :value) in picturesOf(
          patched,
        ).entries) {
          backend.setCapture(id, name, value);
        }
        backend.tellView(
          pictured().id,
          picturedView(patched).copyWith(capturesRead: 1),
        );
        await deliver(tester);
        await settle(tester);

        _expectUnder(standOf(tester, 0));
        expect(
          tester.getRect(find.text('On the site')).top,
          moreOrLessEquals(head.top, epsilon: 1),
        );
      });
    },
  );

  testWidgets(
    "Given options with a phone's screen, a picture of 1080 × 490 and a square one, none come yet, "
    'when their pictures come, '
    'then every option keeps its words and its picture where they stood.',
    (tester) async {
      final far = Completer<void>();
      final backend = picturedBackend([
        optionWith(phoneScreen, title: 'On a phone'),
        optionWith(wide, title: 'On the site'),
        optionWith(square, title: 'On LinkedIn'),
      ])..capturesAfter = far.future;
      await showPictured(tester, backend, size: _low);
      int come() => inPanel(find.byType(Image)).evaluate().length;
      final before = (
        come: come(),
        stand: [for (var at = 0; at < 3; at++) standOf(tester, at)],
      );

      far.complete();
      await deliver(tester);
      await settle(tester);

      expect((before.come, come()), (0, 3));
      expect([
        for (var at = 0; at < 3; at++) standOf(tester, at),
      ], before.stand);
    },
  );

  testWidgets(
    "Given an option with a phone's screen, from a server that doesn't tell its size, not come yet, "
    'when its picture comes, '
    'then it stands whole beside its words.',
    (tester) async {
      final far = Completer<void>();
      final backend = picturedBackend([
        optionWith(phoneScreen, title: 'On a phone'),
      ], sized: false)..capturesAfter = far.future;
      await showPictured(tester, backend, size: _low);

      far.complete();
      await deliver(tester);
      await settle(tester);

      final stand = standOf(tester, 0);
      _expectWhole(stand.picture, phoneScreen, seen: stand.seen);
      _expectBeside(stand);
    },
  );

  testWidgets('Given an option with a square picture beside its words, '
      'when you write ten lines in the box at its foot, '
      'then the picture stays as large as it was.', (tester) async {
    await showPictured(
      tester,
      picturedBackend([optionWith(square, title: 'On LinkedIn')]),
      size: _theirs,
    );
    final before = tester.getRect(wellOf('A')).size;
    final seen = tester.getRect(find.byType(DecisionSight)).height;

    await tester.enterText(
      find.descendant(
        of: find.byType(DecisionFoot),
        matching: find.byType(EditableText),
      ),
      List.filled(10, 'A line.').join('\n'),
    );
    await settle(tester);

    expect(tester.getRect(find.byType(DecisionSight)).height, lessThan(seen));
    expect(tester.getRect(wellOf('A')).size, before);
  });

  testWidgets(
    "Given B's picture beside its one line of words, far taller than they are, "
    'when its agent settles the decision on A, '
    'then B closes up a step each frame as its picture goes.',
    (tester) async {
      final options = [
        optionWith(small, title: 'On LinkedIn'),
        optionWith(square, title: 'On the site', words: 'Under the photo.'),
      ];
      final backend = picturedBackend(options);
      await showPictured(tester, backend, size: _theirs);
      _expectBeside(standOf(tester, 1));
      await tester.ensureVisible(wellOf('B'));
      await settle(tester);

      backend
        ..tellView(
          pictured().id,
          picturedView(options).copyWith(
            captures: [
              for (final name in picturedView(options).captures)
                if (name.startsWith('a.')) name,
            ],
            thread: [
              DecisionEntry(
                kind: DecisionEntryKind.settle,
                at: DateTime(2026, 11, 6, 14, 44),
                options: const ['A'],
              ),
            ],
          ),
        )
        ..decisions = [
          for (final each in backend.decisions)
            each.id == pictured().id
                ? each.copyWith(state: DecisionState.settled)
                : each,
        ];
      await deliver(tester);
      final heights = await eachFrame(
        tester,
        Motion.full.medium + midMotion,
        () => tester.getRect(find.byType(WordsAndPicture).at(1)).height,
      );

      expect(heights, stepsEachFrameTo(heights.last));
      expect(heights.last, lessThan(heights.first));
      expect(wellOf('B'), findsNothing);
    },
  );

  group('Given options A to D in the side panel, all with a picture but C,', () {
    Future<void> show(WidgetTester tester) => showPictured(
      tester,
      picturedBackend([
        optionWith(square, title: 'On LinkedIn', words: 'The whole story.'),
        optionWith(wide, title: 'On the site', words: 'One sentence more.'),
        optionWith(null, title: 'Neither', words: 'As it is today.'),
        optionWith(phoneScreen, title: 'On a phone', words: 'The same.'),
      ]),
      size: _theirs,
    );

    testWidgets("when you click B's picture, "
        'then it opens in the middle of the window, whole, named by B.', (
      tester,
    ) async {
      await show(tester);

      await _open(tester, 'B');

      final drawn = tester.getRect(openedPicture);
      expect(
        drawn.center,
        offsetMoreOrLessEquals(_theirs.center(Offset.zero), epsilon: 1),
      );
      expect(
        drawn.width / drawn.height,
        moreOrLessEquals(wide.width / wide.height, epsilon: .1),
      );
      expect(openedAs('B · On the site'), findsOneWidget);
    });

    testWidgets("when you click B's picture and press →, "
        "then D's shows in the same place, past C, which has none.", (
      tester,
    ) async {
      await show(tester);
      await _open(tester, 'B');

      await _press(tester, LogicalKeyboardKey.arrowRight);

      expect(openedAs('D · On a phone'), findsOneWidget);
      expect(openedAs('B · On the site'), findsNothing);
      expect(
        tester.getCenter(openedPicture),
        offsetMoreOrLessEquals(_theirs.center(Offset.zero), epsilon: 1),
      );
    });

    testWidgets("when you click D's picture and press →, "
        'then D, the last, stays, and only the arrow before can be pressed.', (
      tester,
    ) async {
      await show(tester);
      await _open(tester, 'D');

      await _press(tester, LogicalKeyboardKey.arrowRight);

      expect(openedAs('D · On a phone'), findsOneWidget);
      expect(
        tester.getSemantics(_arrow('The next option')),
        isSemantics(isButton: true, isEnabled: false),
      );
      expect(
        tester.getSemantics(_arrow('The option before')),
        isSemantics(isButton: true, isEnabled: true),
      );
    });

    testWidgets("when you click D's picture and then the arrow after it, "
        'then D, the last, stays open.', (tester) async {
      await show(tester);
      await _open(tester, 'D');

      await tester.tap(_arrow('The next option'));
      await settle(tester);

      expect(openedAs('D · On a phone'), findsOneWidget);
    });

    testWidgets("when you click B's picture and press ← twice, "
        'then A, the first, stays, and only the arrow after can be pressed.', (
      tester,
    ) async {
      await show(tester);
      await _open(tester, 'B');

      await _press(tester, LogicalKeyboardKey.arrowLeft);
      await _press(tester, LogicalKeyboardKey.arrowLeft);

      expect(openedAs('A · On LinkedIn'), findsOneWidget);
      expect(
        tester.getSemantics(_arrow('The option before')),
        isSemantics(isButton: true, isEnabled: false),
      );
      expect(
        tester.getSemantics(_arrow('The next option')),
        isSemantics(isButton: true, isEnabled: true),
      );
    });

    testWidgets(
      "when you click B's picture and then the arrow after, "
      "then midway B's fades out as D's fades in, and the click closes nothing.",
      (tester) async {
        await show(tester);
        await _open(tester, 'B');

        await tester.tap(_arrow('The next option'));
        await tester.pump();
        await tester.pump(midMotion);

        expect(openedPicture, findsNWidgets(2));
        for (final (at, _) in openedPicture.evaluate().indexed) {
          expect(
            drawnOpacityOf(tester, openedPicture.at(at)),
            inExclusiveRange(0, 1),
          );
        }
        await settle(tester);
        expect(openedAs('D · On a phone'), findsOneWidget);
      },
    );

    testWidgets("when you click B's picture, press ← and then Escape, "
        "then it folds back into A's place, the decision as it was.", (
      tester,
    ) async {
      await show(tester);
      await _open(tester, 'B');
      final place = tester.getRect(wellOf('A'));
      await _press(tester, LogicalKeyboardKey.arrowLeft);
      final whole = tester.getRect(openedPicture);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      final rects = <Rect>[];
      await eachFrame(tester, motionLimit, () {
        if (openedPicture.evaluate().isNotEmpty) {
          rects.add(tester.getRect(openedPicture));
        }
      });

      expect(find.byType(WholeImage), findsNothing);
      expect(rects.first.width, greaterThan(rects.last.width));
      expect(
        (rects.last.center - place.center).distance,
        lessThan((whole.center - place.center).distance / 2),
      );
      expect(tester.getRect(wellOf('A')), place);
    });
  });

  testWidgets('Given one option alone with a picture, '
      'when you click it, '
      'then it opens named by its option, with no arrows.', (tester) async {
    await showPictured(
      tester,
      picturedBackend([
        optionWith(square, title: 'On LinkedIn'),
        optionWith(null, title: 'Neither'),
      ]),
      size: _theirs,
    );

    await _open(tester, 'A');

    expect(openedAs('A · On LinkedIn'), findsOneWidget);
    expect(_arrow('The option before'), findsNothing);
    expect(_arrow('The next option'), findsNothing);
  });

  group("Given A's square picture and B's phone's screen, both read,", () {
    final options = [
      optionWith(square, title: 'On LinkedIn'),
      optionWith(phoneScreen, title: 'On a phone'),
    ];

    Finder pictureOf(String id) =>
        find.descendant(of: wellOf(id), matching: find.byType(Image));

    testWidgets(
      'when its agent patches it and they are read again, none come yet, '
      'then both still show whole.',
      (tester) async {
        final backend = picturedBackend(options);
        await showPictured(tester, backend, size: _theirs);

        backend
          ..capturesAfter = Completer<void>().future
          ..tellView(
            pictured().id,
            picturedView(options).copyWith(capturesRead: 1),
          );
        await deliver(tester);
        await settle(tester);

        expect(
          [
            for (final id in ['A', 'B']) opacityOf(tester, pictureOf(id)),
          ],
          [1, 1],
        );
      },
    );

    testWidgets(
      "when its agent replaces A's with a strip and B's comes the same, "
      "then midway A's new one fades in over the last, and B's stays as it was.",
      (tester) async {
        final backend = picturedBackend(options);
        await showPictured(tester, backend, size: _theirs);
        final patched = [optionWith(strip, title: 'On LinkedIn'), options.last];

        for (final MapEntry(key: (id, name), :value) in picturesOf(
          patched,
        ).entries) {
          // Bytes of its own, as each reading of the server's brings.
          backend.setCapture(id, name, Uint8List.fromList(value));
        }
        backend.tellView(
          pictured().id,
          picturedView(patched).copyWith(capturesRead: 1),
        );
        // The view, then the pictures it reads, whose fade starts as they come.
        await deliver(tester);
        await deliver(tester);
        await tester.pump(midMotion);

        expect(pictureOf('A'), findsNWidgets(2));
        expect(opacityOf(tester, pictureOf('A').last), inExclusiveRange(0, 1));
        expect(opacityOf(tester, pictureOf('B')), 1);
      },
    );
  });

  group("Given the keyboard on B's picture,", () {
    final options = [
      optionWith(small, title: 'On LinkedIn'),
      optionWith(small, title: 'On the site'),
    ];

    Future<FakeBackend> show(WidgetTester tester) async {
      final backend = picturedBackend(options);
      await showPictured(tester, backend, size: _theirs);
      // On its option first, which holds it.
      await tabTo(tester, wellOf('B'));
      await tab(tester);
      return backend;
    }

    testWidgets('when you press Enter, '
        'then it opens, B not picked.', (tester) async {
      await show(tester);

      await _press(tester, LogicalKeyboardKey.enter);

      expect(openedAs('B · On the site'), findsOneWidget);
      expect(
        [
          for (final mark in tester.widgetList<ChoiceMark>(
            inPanel(find.byType(ChoiceMark)),
          ))
            mark.picked,
        ],
        [false, false],
      );
    });

    testWidgets('when you press Enter, and Escape once it is open, '
        'then the picture has the keyboard again.', (tester) async {
      await show(tester);
      final had = FocusManager.instance.primaryFocus;

      await _press(tester, LogicalKeyboardKey.enter);
      await _press(tester, LogicalKeyboardKey.escape);

      expect(find.byType(WholeImage), findsNothing);
      expect(FocusManager.instance.primaryFocus, had);
    });

    testWidgets(
      'when its pictures are read again, none come yet, and you press Enter, '
      'then it opens, as the keyboard stayed on it.',
      (tester) async {
        final backend = await show(tester);
        backend
          ..capturesAfter = Completer<void>().future
          ..tellView(
            pictured().id,
            picturedView(options).copyWith(capturesRead: 1),
          );
        await deliver(tester);
        await settle(tester);

        await _press(tester, LogicalKeyboardKey.enter);

        expect(openedAs('B · On the site'), findsOneWidget);
      },
    );
  });

  testWidgets("Given an option's picture, "
      'when a screen reader reads it, '
      'then it hears an image named by its option, which it can press.', (
    tester,
  ) async {
    await showPictured(
      tester,
      picturedBackend([optionWith(small, title: 'On LinkedIn')]),
      size: _theirs,
    );

    final heard = tester.getSemantics(
      inPanel(find.bySemanticsLabel('A, pricing, 1080, light')),
    );

    expect(
      heard,
      isSemantics(isImage: true, isButton: true, hasTapAction: true),
    );
  });
}
