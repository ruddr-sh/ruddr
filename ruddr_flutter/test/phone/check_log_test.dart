import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/check_log.dart';
import 'package:ruddr_flutter/src/model/review_checks.dart';
import 'package:ruddr_flutter/src/phone/app_bar.dart';
import 'package:ruddr_flutter/src/widgets/buttons.dart';

import '../support/check_logs.dart';
import '../support/code_cursor.dart' show linesStoodOnIn;
import '../support/pages.dart' show letPageSettle;
import '../support/phone_issues.dart' show goBack;
import '../support/pull_asks.dart' show inAskSheet;
import '../support/pull_checks.dart';
import '../support/review_find.dart' show typeInReviewFind, wordsInReviewFind;
import '../support/review_fixtures.dart';
import '../support/reviews.dart';

// A check's log on the phone (A750; design page 149, *On the phone*): a screen
// of its own over the list of checks, which Back returns to. The desktop's is in
// test/shell/check_log_test.dart.

/// The bar on show: its title, and what stands under it.
List<String> _barRead(WidgetTester tester) => [
  for (final text in tester.widgetList<Text>(
    find.descendant(of: find.byType(PhoneAppBar), matching: find.byType(Text)),
  ))
    ?text.data,
];

/// The button [label] in the bar.
Finder _inBar(String label) => find.descendant(
  of: find.byType(PhoneAppBar),
  matching: find.byWidgetPredicate(
    (widget) => widget is IconButtonGhost && widget.label == label,
  ),
);

/// What the ask's box holds.
String _box(WidgetTester tester) => tester
    .widget<EditableText>(inAskSheet(find.byType(EditableText)))
    .controller
    .text;

void main() {
  group("Given PR #212's checks on the phone, one of two failed and its log kept,", () {
    late FakeBackend backend;

    setUp(() => backend = CheckLogs.backend());

    testWidgets(
      'when Checks is tapped, '
      'then their list stands alone, the one that failed over which of its kind it is.',
      (tester) async {
        await openReviewOnPhone(tester, backend);

        await openChecks(tester);

        expect(
          {'log': checkLog.evaluate().length, 'read': checksRead(tester)},
          {
            'log': 0,
            'read': [
              'Failed | 1',
              CheckLogs.kind,
              '✕ | 10 min 54 s',
              CheckLogs.which,
              '1 passed',
            ],
          },
        );
      },
    );

    testWidgets(
      'when the one that failed is tapped, '
      'then its log fills the screen, the bar reading its kind over which of it it is.',
      (tester) async {
        await openLogOnPhone(tester, backend);

        expect(
          {
            'bar': _barRead(tester),
            'fills': tester.getRect(checkLog) == tester.getRect(checksView),
          },
          {
            'bar': [CheckLogs.kind, CheckLogs.which],
            'fills': true,
          },
        );
      },
    );

    testWidgets(
      'when the one that failed is tapped, '
      'then the step it failed at is open at its last line, its head at the top of its lines.',
      (tester) async {
        await openLogOnPhone(tester, backend);

        expect(
          {
            'last': logShown(tester).last,
            'head': tester.getTopLeft(stepRow(CheckLogs.testStep)).dy,
          },
          {
            'last': '140 ${CheckLogs.exitWords}',
            'head': moreOrLessEquals(tester.getTopLeft(logCode).dy, epsilon: 1),
          },
        );
      },
    );

    testWidgets(
      'when the one that failed is tapped, '
      'then a line under the bar says how long it took and that it passes on main.',
      (tester) async {
        await openLogOnPhone(tester, backend);

        expect(
          inLog(
            find.text(
              'Failed after 10 min 54 s · passes on main',
              findRichText: true,
            ),
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets('when the one that failed is tapped and you go back, '
        "then the review's list stands again, on its Checks.", (tester) async {
      await openLogOnPhone(tester, backend);

      await goBack(tester);

      expect(
        {
          'key': reviewKeyChosen(tester),
          'log': checkLog.evaluate().length,
          'row': checkLine(CheckLogs.failed.name).evaluate().length,
        },
        {'key': 'Checks', 'log': 0, 'row': 1},
      );
    });

    testWidgets('when a path of a file of the PR is tapped in the log, '
        'then the code shows that line.', (tester) async {
      await openLogOnPhone(tester, backend);

      await pressInLine(
        tester,
        '  ${CheckLogs.changedPath} 2:3  the picker keeps the last pick',
        CheckLogs.pathStart,
      );

      expect(linesStoodOnIn(tester, phoneCode), [
        "  test('Given a model picked, …', () {});",
      ]);
    });

    testWidgets(
      'when a path of a file of the PR is tapped in the log and you go back, '
      'then the log stands where you left it.',
      (tester) async {
        await openLogOnPhone(tester, backend);
        final stood = logShown(tester);
        await pressInLine(
          tester,
          '  ${CheckLogs.changedPath} 2:3  the picker keeps the last pick',
          CheckLogs.pathStart,
        );

        await goBack(tester);

        expect(logShown(tester), stood);
      },
    );

    testWidgets(
      "when a path of a file of the PR is tapped in the log, a new commit's checks come and you go back, "
      'then the log stands where you left it, under its own name.',
      (tester) async {
        await openLogOnPhone(tester, backend);
        final stood = logShown(tester);
        await pressInLine(
          tester,
          '  ${CheckLogs.changedPath} 2:3  the picker keeps the last pick',
          CheckLogs.pathStart,
        );
        backend.tellReview(
          MadeChecks.reviewOf(
            MadeChecks.of([
              CheckLogs.row('job/9', 'Analyze', ReviewChecksState.passed),
            ], head: ReviewPage.third),
          ),
        );
        await letPageSettle(tester);

        await goBack(tester);

        expect(
          {
            'bar': _barRead(tester).join(' · '),
            'log': logShown(tester).join('\n'),
          },
          {
            'bar': '${CheckLogs.kind} · ${CheckLogs.which}',
            'log': stood.join('\n'),
          },
        );
      },
    );

    testWidgets(
      'when the glass in the bar is tapped and image 5 is typed, '
      'then the step that holds it opens at that line, and Find says 1 of 1.',
      (tester) async {
        await openLogOnPhone(tester, backend);
        await pressOn(tester, _inBar('Find in this log'));

        await findInLog(tester, 'image 5');

        expect(
          {
            'says': logFindSays(tester),
            'shown': logShown(tester).contains('5 runner image, part 5'),
          },
          {'says': '1 of 1', 'shown': true},
        );
      },
    );

    testWidgets('when the glass in the bar is tapped and you go back, '
        "then the check's name is back in the bar, its log still there.", (
      tester,
    ) async {
      await openLogOnPhone(tester, backend);
      await pressOn(tester, _inBar('Find in this log'));

      await goBack(tester);

      expect(
        {
          'finds': logFind.evaluate().length,
          'bar': _barRead(tester).first,
          'log': checkLog.evaluate().length,
        },
        {'finds': 0, 'bar': CheckLogs.kind, 'log': 1},
      );
    });

    testWidgets('when a line of the log is held and Ask an agent is tapped, '
        'then the box holds the ask, that line quoted after it.', (
      tester,
    ) async {
      await openLogOnPhone(tester, backend);
      await tester.longPress(
        find.descendant(
          of: logCode,
          matching: lineTextReading(CheckLogs.errorWords),
        ),
      );
      await letPageSettle(tester);

      await pressOn(tester, logButton('Ask an agent'));

      expect(
        _box(tester),
        '${CheckLogs.kind} (${CheckLogs.which}) failed on #212: find why.\n\n'
        '```\n${CheckLogs.errorWords}\n```',
      );
    });
  });

  testWidgets(
    "Given PR #212's failed check on the phone, run at the commit before its last, a file its log names as that commit has it, "
    'when that path is tapped in the log, '
    "then that line of it comes up in the page's sheet, the log under it.",
    (tester) async {
      final backend = CheckLogs.backend()
        ..setCheck(
          CheckLogs.readOf(CheckLogs.failed, commit: ReviewPage.first),
          lines: CheckLogs.lines,
        )
        ..reviewLinksGiven[(CheckLogs.otherPath, '#L41')] = (
          path: CheckLogs.otherPath,
          heading: null,
          text: [for (var n = 1; n <= 60; n++) 'final tide$n = $n;'].join('\n'),
        );
      await openLogOnPhone(tester, backend);

      await pressInLine(
        tester,
        '  ${CheckLogs.otherPath} 41:7  tideAt',
        CheckLogs.otherPath,
      );

      expect(
        {
          'log': checkLog.evaluate().length,
          'holds': peekedLines(tester).contains('final tide41 = 41;'),
        },
        {'log': 1, 'holds': true},
      );
    },
  );

  testWidgets(
    "Given PR #212's failed check on the phone, whose log GitHub no longer has, "
    'when it is tapped, '
    'then its place says so.',
    (tester) async {
      final backend = CheckLogs.backend()
        ..setCheck(
          CheckLogs.readOf(
            CheckLogs.failed,
            log: const CheckLog(state: CheckLogState.gone),
          ),
        );

      await openLogOnPhone(tester, backend);

      expect(inLog(find.text('GitHub no longer has this log')), findsOneWidget);
    },
  );

  testWidgets(
    "Given PR #212's failed check on the phone, whose last 20 lines come first, its log left scrolled up from them, "
    'when it is tapped again and the log is dragged before the lines there come, '
    'then the log stays where the drag took it as they do.',
    (tester) async {
      final backend = CheckLogs.backend()..checkTail = 20;
      await openLogOnPhone(tester, backend);
      await scrollLog(tester, -1500);
      await goBack(tester);
      await pressReviewKey(tester, 'Files');
      final lines = Completer<void>();
      backend.checkLinesHeld = lines.future;
      await openChecks(tester);

      await pressOn(tester, checkLine(CheckLogs.failed.name));
      final opened = firstLineRead(tester);
      await tester.drag(logCode, const Offset(0, -300));
      await letPageSettle(tester);
      final reached = firstLineRead(tester);
      lines.complete();
      await letPageSettle(tester);

      final (:line, :at) = firstLineRead(tester);
      expect(
        {
          'scrolled': reached.line > opened.line,
          'line': line,
          'at': at,
          'came': inLog(
            lineTextReading(CheckLogs.tide(line)),
          ).evaluate().isNotEmpty,
        },
        {
          'scrolled': true,
          'line': reached.line,
          'at': moreOrLessEquals(reached.at, epsilon: 1),
          'came': true,
        },
      );
    },
  );

  testWidgets("Given PR #212's running check on the phone, "
      'when it is tapped, '
      'then its steps stand as they go, with no Find in its bar.', (
    tester,
  ) async {
    final backend = CheckLogs.backend(
      MadeChecks.of([CheckLogs.running, CheckLogs.analyze]),
    )..setCheck(CheckLogs.runs);

    await openLogOnPhone(tester, backend, name: CheckLogs.running.name);

    expect(
      {
        // To the second, which goes on as the test does.
        'under': inLog(
          find.textContaining(RegExp(r'^4 min \d+ s so far$')),
        ).evaluate().length,
        'finds': _inBar('Find in this log').evaluate().length,
      },
      {'under': 1, 'finds': 0},
    );
  });

  testWidgets("Given PR #212's checks on the phone, twelve of one kind failed, "
      'when that kind is tapped, '
      'then the first few of it open under it, by what tells them apart.', (
    tester,
  ) async {
    await openReviewOnPhone(tester, CheckLogs.backend(CheckLogs.many));
    await openChecks(tester);

    await pressOn(tester, inChecks(find.text(CheckLogs.kind)));

    final read = checksRead(tester);
    expect(read.skip(read.indexOf('station 1, ubuntu-latest')).take(6), [
      'station 1, ubuntu-latest',
      'station 2, ubuntu-latest',
      'station 3, ubuntu-latest',
      'station 4, ubuntu-latest',
      'station 5, ubuntu-latest',
      '7 more',
    ]);
  });

  group(
    "Given PR #212's checks on the phone, twelve of a kind and two of another failed,",
    () {
      const named =
          '  ${CheckLogs.changedPath} 2:3  the picker keeps the last pick';
      late FakeBackend backend;

      setUp(
        () => backend = CheckLogs.backend(CheckLogs.many)
          ..setCheck(
            CheckLogs.readOf(CheckLogs.windows),
            lines: CheckLogs.lines,
          )
          ..setCheck(
            CheckLogs.readOf(CheckLogs.station12),
            lines: CheckLogs.lines,
          ),
      );

      testWidgets(
        'when windows is typed in Find a check, a path in the log of the one it finds is tapped and you go back twice, '
        'then the list stands as Find left it.',
        (tester) async {
          await openReviewOnPhone(tester, backend);
          await openChecks(tester);
          await typeInReviewFind(tester, 'windows');
          await pressOn(tester, inChecks(rowNamed('windows-latest')));
          await pressInLine(tester, named, CheckLogs.pathStart);

          await goBack(tester);
          await goBack(tester);

          expect(
            {
              'typed': wordsInReviewFind(tester),
              'kinds': inChecks(find.text(CheckLogs.kind)).evaluate().length,
              'finds': inChecks(rowNamed('windows-latest')).evaluate().length,
            },
            {'typed': 'windows', 'kinds': 0, 'finds': 1},
          );
        },
      );

      testWidgets(
        "when a kind is opened whole, the list is scrolled, a path in its last one's log is tapped and you go back twice, "
        'then the list stands open and scrolled as you left it.',
        (tester) async {
          await openReviewOnPhone(tester, backend);
          await openChecks(tester);
          await pressOn(tester, inChecks(find.text(CheckLogs.kind)));
          await pressOn(tester, inChecks(find.text('7 more')));
          await tester.drag(reviewList, const Offset(0, -240));
          await letPageSettle(tester);
          final last = inChecks(rowNamed('station 12, ubuntu-latest'));
          final stood = tester.getTopLeft(last).dy;
          await pressOn(tester, last);
          await pressInLine(tester, named, CheckLogs.pathStart);

          await goBack(tester);
          await goBack(tester);

          expect(
            tester.getTopLeft(last).dy,
            moreOrLessEquals(stood, epsilon: 1),
          );
        },
      );
    },
  );

  testWidgets(
    "Given PR #212's checks on the phone, on a server from before logs, "
    'when the one that failed is tapped, '
    'then their list stays, with no log over it.',
    (tester) async {
      final backend = MadeChecks.backend(MadeChecks.drawn);
      await openReviewOnPhone(tester, backend);
      await openChecks(tester);

      await pressOn(tester, checkLine(MadeChecks.failedName));

      expect(
        {
          'log': checkLog.evaluate().length,
          'row': checkLine(MadeChecks.failedName).evaluate().length,
        },
        {'log': 0, 'row': 1},
      );
    },
  );
}
