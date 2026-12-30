import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/code_grammar.dart' show CodeGrammar;
import 'package:ruddr_flutter/src/model/highlight.dart' show CodeKind;
import 'package:ruddr_flutter/src/model/review.dart';
import 'package:ruddr_flutter/src/shell/review_state.dart';
import 'package:ruddr_flutter/src/theme/highlight.dart' show codeColorOf;

import '../support/app.dart' show closeSidePanel;
import '../support/calls.dart' show containerOf;
import '../support/pages.dart' show letPageSettle;
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import 'review_language_test.dart' show paletteOf;

// In a long review, the file you stop at takes its colours before those you
// passed on the way there, whole, each file as it's ready (A732).

/// Line [line] of the [name] of a made-up port, some 65 characters: 400 of them
/// are longer than what's waited for ([CodeGrammar.readsNow]), and 150 aren't.
String _lineOf(String name, int line) =>
    "final $name$line = 'line $line'; // Its colours on their way.";

/// The path of the port's file [number].
String _berth(int number) => 'lib/berth$number.dart';

/// The review of the branch "stages", sent in stages, of ten files of the port,
/// [_berth], each adding [lines] lines of Dart no other test reads, by [port].
FakeBackend _tenBerths(String port, {int lines = 400}) => stagedReview(
  [
    for (var number = 1; number <= 10; number++)
      addedFile(_berth(number), 'b$number', [
        for (var line = 1; line <= lines; line++)
          _lineOf('${port}Berth${number}Line', line),
      ], by: ReviewPage.second),
  ],
  commits: [
    stagesCommit(ReviewPage.second, 'feat: Ten berths', [
      for (var number = 1; number <= 10; number++) 'b$number',
    ]),
  ],
);

/// The review's files whose lines have their colours now.
List<String> _coloured(WidgetTester tester) {
  final window = containerOf(tester);
  final grammar = window.read(changesGrammarProvider);
  return [
    for (final file
        in window.read(reviewProvider(ReviewPage.id)).requireValue.files)
      if (grammar.of(file).head.isNotEmpty) file.path,
  ];
}

/// The review's files, each as its lines take their colours, from now on.
List<String> _asTheyColour(WidgetTester tester) {
  final came = <String>[];
  containerOf(tester).listen(reviewColoursProvider(ReviewPage.id), (_, _) {
    came.addAll(_coloured(tester).where((path) => !came.contains(path)));
  });
  return came;
}

/// Holds the thread that reads the long texts, once it was sent one, until
/// what it returns is called, or the test ends.
void Function() _holdsColours() {
  final goesOn = CodeGrammar.shared.holdReading();
  addTearDown(goesOn);
  return goesOn;
}

/// Has the thread that reads the long texts take the first it's asked, which it
/// then stays on while it's held ([_holdsColours]), the others waiting: it
/// stands in the machine's time ([startCodeThread]), and so is sent a text once
/// that goes on.
Future<void> _firstIsRead(WidgetTester tester) =>
    tester.runAsync(() => Future<void>.value());

/// Scrolls the review's code to its file [number], at the view's top, its lines
/// coming as it shows.
Future<void> _scrollTo(WidgetTester tester, int number) async {
  final layout = codeLayoutIn(tester, reviewCode);
  final head = layout.rows.indexWhere((row) => row.file.path == _berth(number));
  codeScrollOf(tester).jumpTo(layout.offsetOf(head));
  await letPageSettle(tester);
}

/// Scrolls the review's code through its files from the second to [last].
Future<void> _scrollThrough(WidgetTester tester, {required int last}) async {
  for (var number = 2; number <= last; number++) {
    await _scrollTo(tester, number);
  }
}

/// Opens the review given the window, on All changes.
Future<void> _openAllChanges(WidgetTester tester) async {
  await openReviewExpanded(tester);
  await tester.tap(inReviewList(find.text('Commits')));
  await letPageSettle(tester);
  await tester.tap(inReviewList(find.text('All changes')));
  await letPageSettle(tester);
}

/// Lets every colour asked for so far come.
Future<void> _letColoursCome(WidgetTester tester) async {
  await codeThreadAnswered(tester);
  await letPageSettle(tester);
}

void main() {
  setUpAll(startCodeThread);

  testWidgets(
    'Given the review of ten files of 400 lines, its colours still on the first, '
    'when you scroll through its files to the tenth, and the colours go on, '
    'then the tenth has its colours right after the first (A732).',
    (tester) async {
      await startWithReview(tester, _tenBerths('scrolled'));
      final goesOn = _holdsColours();
      await _openAllChanges(tester);
      await _firstIsRead(tester);
      final came = _asTheyColour(tester);

      await _scrollThrough(tester, last: 10);
      goesOn();
      await _letColoursCome(tester);

      expect(came.take(2), [_berth(1), _berth(10)]);
    },
  );

  testWidgets(
    'Given the review of ten files of 400 lines, its colours still on the first, '
    'when you open the second, the third and the tenth from its list, and the colours go on, '
    'then the tenth has its colours right after the first (A732).',
    (tester) async {
      await startWithReview(tester, _tenBerths('clicked'));
      final goesOn = _holdsColours();
      await openReviewExpanded(tester);
      await _firstIsRead(tester);
      final came = _asTheyColour(tester);

      for (final number in [2, 3, 10]) {
        await tester.tap(inReviewList(find.text('berth$number.dart')));
        await letPageSettle(tester);
      }
      goesOn();
      await _letColoursCome(tester);

      expect(came.take(2), [_berth(1), _berth(10)]);
    },
  );

  testWidgets(
    'Given the review of ten files of 150 lines, their lines all sent at once and its colours still on the first, '
    'when you scroll straight to the tenth, and the colours go on, '
    'then the tenth has its colours right after the first (A732).',
    (tester) async {
      await startWithReview(
        tester,
        _tenBerths('short', lines: 150)..sendsStaged = false,
      );
      final goesOn = _holdsColours();
      await _openAllChanges(tester);
      await _firstIsRead(tester);
      final came = _asTheyColour(tester);

      await _scrollTo(tester, 10);
      goesOn();
      await _letColoursCome(tester);

      expect(came.take(2), [_berth(1), _berth(10)]);
    },
  );

  testWidgets(
    'Given the review of ten files of 400 lines scrolled through to the third, and closed with its colours still on the first, '
    'when they go on, and it opens again on the third with none more read, '
    'then the third draws its final in the colour of a keyword (A732).',
    (tester) async {
      await startWithReview(tester, _tenBerths('closed'));
      final goesOn = _holdsColours();
      await _openAllChanges(tester);
      await _firstIsRead(tester);
      await _scrollThrough(tester, last: 3);
      await closeSidePanel(tester);

      goesOn();
      await _letColoursCome(tester);
      _holdsColours();
      await openReviewExpanded(tester);

      expect(
        colourOf(tester, codeTextOf(_lineOf('closedBerth3Line', 1)), 'final'),
        codeColorOf(CodeKind.keyword, paletteOf(tester)),
      );
    },
  );

  test(
    'Given a file of 800 lines whose last 400 changed, read by those alone and then whole, neither come, '
    'when it goes next, '
    'then it keeps the colours of all its lines (A732).',
    () async {
      final lines = [
        for (var line = 1; line <= 800; line++) _lineOf('wholeLine', line),
      ];
      final file = ReviewFile(
        path: 'lib/whole.dart',
        changes: [
          ReviewChange(
            id: 'w1',
            newStart: 401,
            newCount: 400,
            lines: [
              for (var line = 401; line <= 800; line++)
                ReviewLine(
                  kind: ReviewLineKind.added,
                  newLine: line,
                  text: lines[line - 1],
                ),
            ],
          ),
        ],
      );
      final grammar = ChangesGrammar();
      final before = CodeGrammar.shared.readAllSoon([
        for (final ahead in ['first', 'second'])
          (
            [
              for (var line = 1; line <= 400; line++) _lineOf(ahead, line),
            ].join('\n'),
            'dart',
          ),
      ]);
      final read = [
        grammar.readFiles([file]),
        grammar.readFiles([
          file,
        ], textsOf: (_, side) => side == CodeSide.head ? lines : null),
      ];

      grammar.next([file]);
      await Future.wait([before, ...read]);

      expect(grammar.of(file).head, hasLength(800));
    },
  );
}
