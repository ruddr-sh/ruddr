import 'dart:async' show Completer;
import 'dart:typed_data' show Uint8List;
import 'dart:ui' show BoxHeightStyle;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/material.dart' show MaterialApp;
import 'package:ruddr_flutter/src/model/page_change.dart';
import 'package:ruddr_flutter/src/shell/page_blocks.dart';
import 'package:ruddr_flutter/src/shell/page_letters.dart';
import 'package:ruddr_flutter/src/shell/page_pictures.dart' show PagePictures;
import 'package:ruddr_flutter/src/shell/page_row.dart';
import 'package:ruddr_flutter/src/shell/page_texts.dart' show picturesBeside;
import 'package:ruddr_flutter/src/theme/palette.dart';
import 'package:ruddr_flutter/src/theme/theme.dart';
import 'package:ruddr_flutter/src/widgets/coming_picture.dart'
    show ComingPicture;

import '../support/readme_page.dart' show badge, dial, logo;

// Where each letter of a Markdown page stands ([PageLook.lettersOf]), which the
// caret, a click and what's selected go by, is where the page draws it
// ([PageBody]), whether its row is built or not (docs.md, *You type into the
// page*; A757).

/// A page with each kind of row that holds words.
const _tides = '''
# Tides at the *old* harbor

High water comes **twelve minutes** later each day at the outer wall, and the `bar` shows an hour before it.

1. Read the gauge at the slipway before the ferry leaves.
   - Write down the wind, and where it comes from.

- [x] Sound the bar

> [!NOTE]
> The [chart](https://example.com/chart) is two years old, and the channel moved since then.

```dart
int minutes(int days) => days * 12; // later each day, whatever the wind does
```

| Day | High water |
|---|---|
| Monday | Before the market opens, at the inner wall |
''';

/// A paragraph with a dial, a picture, between two of its words.
const _dialed = 'The gauge ![dial](dial.png) reads the tide.\n';

/// The rows of [text]'s page, at rest.
List<PageRowRead> _rowsOf(String text) {
  final page = PageChange.read(was: text, now: text, changes: const [])!;
  return [
    for (final (at, part) in page.parts.indexed)
      PageRowRead(part, id: at, cardParts: page.cards[part.card] ?? [part]),
  ];
}

/// Where each letter of [rows] is drawn, down the page and across it, each row in
/// a pane [across] wide.
Future<List<Rect>> _drawn(
  WidgetTester tester,
  List<PageRowRead> rows,
  PageLook look,
  double across,
) async {
  final drawn = <Rect>[];
  for (final row in rows) {
    final form = look.formOf(row, diff: true);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: look.roomIn(across),
            height: look.stoodOf(row, across, form).tall,
            child: PageBody(
              key: ValueKey(row.id),
              row: row,
              look: look,
              across: across,
              form: form,
            ),
          ),
        ),
      ),
    );
    final cells = [for (final cell in row.part.block.words) cell.text];
    for (final words in tester.renderObjectList<RenderParagraph>(
      find.descendant(
        of: find.byType(PageBody),
        matching: find.byType(RichText),
      ),
    )) {
      final text = words.text.toPlainText();
      // An item's number and an alert's name are no letters of the row's.
      if (!cells.contains(text)) continue;
      for (var at = 0; at < text.length; at++) {
        for (final box in words.getBoxesForSelection(
          TextSelection(baseOffset: at, extentOffset: at + 1),
          boxHeightStyle: BoxHeightStyle.max,
        )) {
          drawn.add(box.toRect().shift(words.localToGlobal(Offset.zero)));
        }
      }
    }
  }
  return drawn;
}

/// Where [look] tells that each letter of [rows] stands, as [_drawn] has them.
List<Rect> _told(List<PageRowRead> rows, PageLook look, double across) {
  final told = <Rect>[];
  for (final row in rows) {
    final letters = look.lettersOf(row, across, look.formOf(row, diff: true));
    for (final laid in letters.texts) {
      for (var at = 0; at < laid.text.length; at++) {
        told.addAll(laid.boxesOf(at, at + 1));
      }
    }
    letters.dispose();
  }
  return told;
}

/// The letters of the one paragraph of a page that reads [text], in a pane
/// [across] wide.
LettersLaid _lettersOf(String text, double across) {
  final look = _look();
  final row = _rowsOf(text).single;
  final letters = look.lettersOf(row, across, look.formOf(row, diff: true));
  addTearDown(letters.dispose);
  return letters.texts.single;
}

PageLook _look({PagePictures? pictures}) => PageLook(
  palette: Palette.light,
  scaler: TextScaler.noScaling,
  zoom: 1,
  pictures: pictures,
);

/// A look of the pictures of [row] once each of [files], those it shows by their
/// addresses, came.
Future<PageLook> _pictured(
  PageRowRead row,
  Map<String, Uint8List> files,
) async {
  final pictures = picturesBeside(
    'README.md',
    at: '1',
    read: (path) async => files[path]!,
  );
  addTearDown(pictures.dispose);
  final came = Completer<void>();
  var many = 0;
  pictures
    ..addListener(() {
      if (++many == files.length) came.complete();
    })
    ..wants(row);
  await came.future.timeout(const Duration(seconds: 10));
  return _look(pictures: pictures);
}

/// The letters of [row], a paragraph's, in a pane [across] wide.
LettersLaid _lettersIn(PageRowRead row, PageLook look, double across) {
  final letters = look.lettersOf(row, across, look.formOf(row, diff: true));
  addTearDown(letters.dispose);
  return letters.texts.single;
}

void main() {
  testWidgets(
    'Given a page with each kind of row that holds words, in a pane 1000 wide, '
    'when its rows are drawn, '
    'then each letter stands where the look tells it.',
    (tester) async {
      final (rows, look) = (_rowsOf(_tides), _look());

      final drawn = await _drawn(tester, rows, look, 1000);

      expect(_told(rows, look, 1000), drawn);
    },
  );

  testWidgets(
    'Given a page with each kind of row that holds words, in a pane 460 wide, '
    'when its rows are drawn, their lines wrapping, '
    'then each letter stands where the look tells it.',
    (tester) async {
      final (rows, look) = (_rowsOf(_tides), _look());

      final drawn = await _drawn(tester, rows, look, 460);

      expect(_told(rows, look, 460), drawn);
    },
  );

  testWidgets(
    'Given a page with each kind of row that holds words, in a pane 300 wide, '
    'when its rows are drawn, their lines, code and cells wrapping, '
    'then each letter stands where the look tells it.',
    (tester) async {
      final (rows, look) = (_rowsOf(_tides), _look());

      final drawn = await _drawn(tester, rows, look, 300);

      expect(_told(rows, look, 300), drawn);
    },
  );

  test("Given a page's row edited since its last version, "
      'when its letters are asked for as its diff and as it reads now, '
      'then each has the words of its own.', () {
    final page = PageChange.read(
      was: 'The bar is shallow at low water.',
      now: 'The bar is deep at low water.',
      changes: const [
        [(was: 1, now: null, blank: false), (was: null, now: 1, blank: false)],
      ],
    )!;
    final row = PageRowRead(page.parts.single, id: 0, cardParts: page.parts);
    final look = _look();

    final said = [
      for (final diff in [true, false])
        look
            .lettersOf(row, 1000, look.formOf(row, diff: diff))
            .texts
            .single
            .text,
    ];

    expect(said, [
      'The bar is shallow deep at low water.',
      'The bar is deep at low water.',
    ]);
  });

  test('Given a code block of a line in plain letters and one with an accent, '
      'when their rows are measured, '
      'then a line of the one is as tall as a line of the other.', () {
    final look = PageLook(
      palette: Palette.light,
      scaler: TextScaler.noScaling,
      zoom: 1,
    );
    final rows = _rowsOf('```\nfirst\ntide\nmaré\nlast\n```');

    final talls = [for (final row in rows) look.heightOf(row, 1000)];

    expect(talls[1], talls[2]);
  });

  test('Given a page with a line across, '
      'when its letters are asked for, '
      'then it has none, and a caret stands level with that line.', () {
    final look = _look();
    final row = _rowsOf('---\n').single;

    final form = look.formOf(row, diff: true);
    final letters = look.lettersOf(row, 1000, form);
    addTearDown(letters.dispose);

    final LettersLaid(:text, :caretAt) = letters.texts.single;
    expect(text, isEmpty);
    expect(
      caretAt((letter: 0, ends: false)).center.dy,
      moreOrLessEquals(look.stoodOf(row, 1000, form).tall / 2, epsilon: .5),
    );
  });

  testWidgets(
    'Given a paragraph with a dial, a picture, between two of its words, '
    'when it is drawn, '
    'then the dial stands where the look tells it.',
    (tester) async {
      final row = _rowsOf(_dialed).single;
      final look = await _pictured(row, {'dial.png': dial});

      await _drawn(tester, [row], look, 460);

      expect(
        _lettersIn(row, look, 460).things.single.box,
        rectMoreOrLessEquals(
          tester.getRect(find.byType(ComingPicture)),
          epsilon: .5,
        ),
      );
    },
  );

  group(
    'Given a paragraph with a dial, a picture, between two of its words,',
    () {
      late LettersLaid letters;
      late Rect box;

      setUp(() async {
        final row = _rowsOf(_dialed).single;
        letters = _lettersIn(
          row,
          await _pictured(row, {'dial.png': dial}),
          460,
        );
        box = letters.things.single.box;
      });

      test('when its letters are read, '
          "then they say the dial's name.", () {
        expect(letters.text, 'The gauge dial reads the tide.');
      });

      test('when the left half of the dial is clicked, '
          'then the caret goes right before its name.', () {
        final place = letters.placeAt(box.center - const Offset(4, 0));

        expect(place, (letter: 'The gauge '.length, ends: false));
      });

      test('when the right half of the dial is clicked, '
          'then the caret goes right after its name.', () {
        final place = letters.placeAt(box.center + const Offset(4, 0));

        expect(place, (letter: 'The gauge dial'.length, ends: false));
      });

      test('when a caret before the dial goes a word on, '
          'then it stands after it.', () {
        final to = letters.wordFrom('The gauge '.length, forward: true);

        expect(to, 'The gauge dial'.length);
      });

      test('when a caret after the dial goes a word back, '
          'then it stands before it.', () {
        final to = letters.wordFrom('The gauge dial'.length, forward: false);

        expect(to, 'The gauge '.length);
      });

      test('when one letter of its name is asked for, '
          'then it stands in the whole of the dial.', () {
        final from = 'The gauge d'.length;

        expect(letters.boxesOf(from, from + 1), [box]);
      });
    },
  );

  test('Given three badges in a row, '
      'when they are laid out in a pane that two of them fill, '
      'then each stands whole in it, and none over another.', () async {
    final row = _rowsOf(
      '![build](build.svg) ![coverage](coverage.svg) ![licence](licence.svg)\n',
    ).single;
    final look = await _pictured(row, {
      'build.svg': badge('build', 'passing', width: 96),
      'coverage.svg': badge('coverage', '98%', width: 104),
      'licence.svg': badge('licence', 'MIT', width: 84),
    });

    // Its words have 236 of it, past the room at its sides.
    const pane = 340.0;
    final letters = _lettersIn(row, look, pane);

    final [build, coverage, licence] = [
      for (final thing in letters.things) thing.box,
    ];
    final room = Rect.fromLTRB(0, 0, look.roomIn(pane), letters.rect.bottom);
    expect(
      {
        for (final box in [build, coverage, licence]) room.expandToInclude(box),
      },
      {room},
    );
    expect(build.right, lessThan(coverage.left));
    expect(licence.top, greaterThanOrEqualTo(build.bottom));
  });

  test('Given a paragraph with a picture wider than its pane, '
      'when it is laid out, '
      'then the picture is as wide as the pane, in its own shape.', () async {
    final row = _rowsOf('The ![gauge](logo.svg) reads.\n').single;
    final look = await _pictured(row, {'logo.svg': logo});

    final Rect(:width, :height) = _lettersIn(row, look, 200).things.single.box;

    expect(width, moreOrLessEquals(look.roomIn(200), epsilon: 1));
    expect(width / height, moreOrLessEquals(240 / 64, epsilon: .1));
  });

  group('Given a paragraph whose words go on over several lines,', () {
    late LettersLaid letters;

    setUp(() {
      letters = _lettersOf(
        'High water comes twelve minutes later each day at the outer wall, '
        'and the bar shows an hour before it.',
        300,
      );
    });

    test('when the left half of each letter is clicked, '
        'then the caret goes right before it.', () {
      final clicked = [
        for (var at = 0; at < letters.text.length; at++)
          letters
              .placeAt(
                letters.boxesOf(at, at + 1).single.centerLeft +
                    const Offset(1, 0),
              )
              .letter,
      ];

      expect(clicked, [for (var at = 0; at < letters.text.length; at++) at]);
    });

    test("when the room past its first line's end is clicked, "
        "then the caret stands on that line, at the end of its last word.", () {
      final first = letters.caretAt((letter: 0, ends: false));

      final caret = letters.caretAt(
        letters.placeAt(Offset(letters.rect.right, first.center.dy)),
      );

      expect(
        (top: caret.top, right: caret.left > letters.rect.center.dx),
        (top: first.top, right: true),
      );
    });

    test(
      'when the line of a letter on its second line is asked for, '
      'then it starts where the first ends, past the room between the two.',
      () {
        final first = letters.lineAt((letter: 0, ends: false));

        final second = letters.lineAt((letter: first.end + 1, ends: false));

        expect(second.start, first.end + 1);
      },
    );
  });
}
