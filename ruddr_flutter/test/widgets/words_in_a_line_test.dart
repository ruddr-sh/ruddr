import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/material.dart';
import 'package:ruddr_flutter/src/shell/issue_glance.dart' show IssueHeadline;
import 'package:ruddr_flutter/src/theme/form_factor.dart';
import 'package:ruddr_flutter/src/theme/theme.dart';

import '../phone/staged_test.dart' show openSearchOnThePhone;
import '../shell/staged_picture_test.dart' show gauge, stageFromThePhone;
import '../shell/staged_test.dart' show searchStaging, stack;
import '../support/motion.dart' show settle;
import '../support/phone.dart' show setPhoneDrawingSize, setTextScale;
import '../support/words_in_a_line.dart';

// What stands among a line's words with words of its own (L711): as large as
// the words around it, whatever the size the phone's text is set to.

/// How tall [words] are drawn, on their one line.
double heightOf(WidgetTester tester, String words) =>
    tester.getRect(find.text(words, findRichText: true)).height;

/// How far apart the name's line and the words' may stand and still be of one
/// size: each line's box is a whole number of pixels tall, the name's before
/// it grows and the words' after, so that at 200 % they round up to one and a
/// half apart. Drawn twice as large, the name would stand twice as tall.
const _rounding = 2.0;

/// Opens the staged list of Search on the phone, its text at [scale]: "Keep
/// it." and, with no words, gauge.png.
Future<void> openStagedAt(WidgetTester tester, double scale) async {
  setTextScale(tester, scale);
  final backend = searchStaging(['Keep it.']);
  await stageFromThePhone(backend, gauge);
  await openSearchOnThePhone(tester, backend);
  await tester.longPress(stack);
  await settle(tester);
}

/// Draws issue #4007's head on the phone, its number GitHub's door, its text
/// at [scale].
Future<void> drawIssueAt(WidgetTester tester, double scale) async {
  setPhoneDrawingSize(tester);
  setTextScale(tester, scale);
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      home: FormFactorScope(
        formFactor: FormFactor.phone,
        child: Scaffold(
          body: IssueHeadline(
            number: 4007,
            issue: null,
            now: DateTime(2026, 11, 23, 12),
            onGitHub: () {},
          ),
        ),
      ),
    ),
  );
}

/// How tall issue #4007's number is drawn.
double numberHeight(WidgetTester tester) => tester
    .getRect(
      find.byWidgetPredicate(
        (widget) =>
            widget is RichText &&
            widget.text.toPlainText(includePlaceholders: false) == '#4007 ',
      ),
    )
    .height;

void main() {
  testWidgets(
    'Given "Keep it." and gauge.png staged on a phone with its text at 100 %, '
    'when the staged list opens, '
    "then the picture's name is as tall as the words.",
    (tester) async {
      await openStagedAt(tester, 1);

      expect(
        heightOf(tester, 'gauge.png'),
        moreOrLessEquals(heightOf(tester, 'Keep it.'), epsilon: _rounding),
      );
    },
  );

  testWidgets(
    'Given "Keep it." and gauge.png staged on a phone with its text at 130 %, '
    'when the staged list opens, '
    "then the picture's name is as tall as the words.",
    (tester) async {
      await openStagedAt(tester, 1.3);

      expect(
        heightOf(tester, 'gauge.png'),
        moreOrLessEquals(heightOf(tester, 'Keep it.'), epsilon: _rounding),
      );
    },
  );

  testWidgets(
    'Given "Keep it." and gauge.png staged on a phone with its text at 200 %, '
    'when the staged list opens, '
    "then the picture's name is as tall as the words.",
    (tester) async {
      await openStagedAt(tester, 2);

      expect(
        heightOf(tester, 'gauge.png'),
        moreOrLessEquals(heightOf(tester, 'Keep it.'), epsilon: _rounding),
      );
    },
  );

  testWidgets("Given issue #4007's head on a phone with its text at 100 %, "
      'when the text grows to 130 %, '
      'then its number grows as much, once.', (tester) async {
    await drawIssueAt(tester, 1);
    final before = numberHeight(tester);

    await drawIssueAt(tester, 1.3);

    expect(numberHeight(tester), moreOrLessEquals(before * 1.3, epsilon: 1));
  });

  testWidgets("Given issue #4007's head on a phone with its text at 100 %, "
      'when the text grows to 200 %, '
      'then its number grows as much, once.', (tester) async {
    await drawIssueAt(tester, 1);
    final before = numberHeight(tester);

    await drawIssueAt(tester, 2);

    expect(numberHeight(tester), moreOrLessEquals(before * 2, epsilon: 1));
  });

  test("Given a widget's code that puts a name in a line with a WidgetSpan, "
      'when the guard reads it, '
      'then it names that line.', () {
    const source = '''
final line = TextSpan(
  children: [
    WidgetSpan(
      child: Text(name),
    ),
  ],
);
''';

    final found = plainPiecesIn('lib/src/shell/line.dart', source);

    expect(found, ['lib/src/shell/line.dart:3: WidgetSpan(']);
  });

  test("Given a widget's code whose WidgetSpan is room between two words, "
      'when the guard reads it, '
      'then it names none.', () {
    const source = 'const room = WidgetSpan(child: SizedBox(width: 6));';

    final found = plainPiecesIn('lib/src/shell/line.dart', source);

    expect(found, isEmpty);
  });

  test('Given code whose WidgetSpan is room at the middle of its line, '
      'when the guard reads it, '
      'then it names none.', () {
    const source = '''
const room = WidgetSpan(
  alignment: PlaceholderAlignment.middle,
  child: SizedBox.shrink(),
);
''';

    final found = plainPiecesIn('lib/src/shell/line.dart', source);

    expect(found, isEmpty);
  });

  test('Given code that puts a name at the middle of a line with a WidgetSpan, '
      'when the guard reads it, '
      'then it names that line.', () {
    const source = '''
final piece = WidgetSpan(
  alignment: PlaceholderAlignment.middle,
  child: Text(name),
);
''';

    final found = plainPiecesIn('lib/src/shell/line.dart', source);

    expect(found, ['lib/src/shell/line.dart:1: final piece = WidgetSpan(']);
  });

  test("Given the app's code, "
      'when the guard reads it, '
      'then every piece in a line grows once, as AmongWords.', () {
    expect(plainPiecesInLib(), isEmpty);
  });
}
