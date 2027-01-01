import 'dart:async';

import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/backend.dart' show Refused;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/check_log.dart';
import 'package:ruddr_flutter/src/model/review.dart';
import 'package:ruddr_flutter/src/shell/check_log_view.dart';
import 'package:ruddr_flutter/src/widgets/turning.dart' show TurningRing;
import '../support/app.dart' show turnWheel;
import '../support/chat_find.dart' show litIn;
import '../support/check_logs.dart';
import '../support/code_cursor.dart' show caretIn, dragWords;
import '../support/keys.dart' show findTip, pressKey;
import '../support/pages.dart' show letPageSettle;
import '../support/pull_asks.dart' show inAskSheet;
import '../support/pull_checks.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/row_selection.dart';

// A check's log in its review on the desktop (A750; check-logs/p1 A; design
// page 149): beside the list of checks, over its pane's whole height, open at
// the end of the step the check failed at. The phone's is in
// test/phone/check_log_test.dart.

/// Where the bottom of the log's line reading [text] stands.
double _footOf(WidgetTester tester, String text) => tester
    .getRect(find.descendant(of: logCode, matching: lineTextReading(text)))
    .bottom;

/// What the ask's box holds.
String _box(WidgetTester tester) => tester
    .widget<EditableText>(inAskSheet(find.byType(EditableText)))
    .controller
    .text;

void main() {
  group("Given PR #212's review, one of its two checks failed and its log kept,", () {
    late FakeBackend backend;

    setUp(() => backend = CheckLogs.backend());

    testWidgets(
      'when the check that failed is clicked, '
      'then its log stands in the code\'s place, beside their list, over the same height (check-logs/p1 A).',
      (tester) async {
        await openLogOn(tester, backend);

        final log = tester.getRect(checkLog);
        final list = tester.getRect(reviewList);
        expect(
          {
            'starts': log.left,
            'ends': log.right,
            'height': (log.top, log.bottom),
          },
          {
            'starts': moreOrLessEquals(list.right, epsilon: 1),
            'ends': tester.getRect(theReview).right,
            'height': (list.top, list.bottom),
          },
        );
      },
    );

    testWidgets('when the check that failed is clicked, '
        'then its row is the one lit in the list.', (tester) async {
      await openLogOn(tester, backend);

      expect(
        rowSelectionOf(tester, within: reviewList)?.rect,
        rectMoreOrLessEquals(
          tester.getRect(checkLine(CheckLogs.failed.name)),
          epsilon: 1,
        ),
      );
    });

    testWidgets(
      'when the check that failed is clicked, '
      'then the step it failed at is open at its last line, the steps after it on one line under that.',
      (tester) async {
        await openLogOn(tester, backend);

        expect(
          {'last': logShown(tester).last, 'rows': logRows(tester)},
          {
            'last': '140 ${CheckLogs.exitWords}',
            'rows': [
              '${CheckLogs.testStep}, 10 min 11 s',
              'The stations read',
              '2 steps after it, 3 s',
            ],
          },
        );
      },
    );

    testWidgets(
      'when the check that failed is clicked, '
      "then its head stands at the log's top, over the lines you read of it.",
      (tester) async {
        await openLogOn(tester, backend);

        expect(
          tester.getTopLeft(stepRow(CheckLogs.testStep)).dy,
          moreOrLessEquals(tester.getTopLeft(logCode).dy, epsilon: 1),
        );
      },
    );

    testWidgets(
      'when the check that failed is clicked and the log is scrolled to its start, '
      'then each step before stands on a line of its own, and the command it ran folds to one.',
      (tester) async {
        await openLogOn(tester, backend);

        await scrollLog(tester, -10000);

        expect(
          {
            'rows': logRows(tester).take(5).toList(),
            'first': logShown(tester).first,
          },
          {
            'rows': [
              'Set up job, 2 s',
              'Check out the code, 2 s',
              'Set up Dart, 9 s',
              '${CheckLogs.testStep}, 10 min 11 s',
              CheckLogs.command,
            ],
            'first': '35 ${CheckLogs.tide(35)}',
          },
        );
      },
    );

    testWidgets(
      'when the check that failed is clicked, the log is scrolled to its start and Set up job is clicked, '
      'then its lines open under it, where it stood.',
      (tester) async {
        await openLogOn(tester, backend);
        await scrollLog(tester, -10000);
        final stood = tester.getTopLeft(stepRow('Set up job'));

        await pressOn(tester, stepRow('Set up job'));

        expect(
          {
            'at': tester.getTopLeft(stepRow('Set up job')),
            'first': logShown(tester).first,
          },
          {'at': stood, 'first': '1 runner image, part 1'},
        );
      },
    );

    testWidgets(
      'when the check that failed is clicked, then the head of the step it failed at, and the log is scrolled to its start, '
      'then that step is folded to its line, and the steps before stand as they did.',
      (tester) async {
        await openLogOn(tester, backend);

        await pressOn(tester, stepRow(CheckLogs.testStep));
        await scrollLog(tester, -10000);

        expect(
          {'rows': logRows(tester), 'lines': logShown(tester)},
          {
            'rows': [
              'Set up job, 2 s',
              'Check out the code, 2 s',
              'Set up Dart, 9 s',
              '${CheckLogs.testStep}, 10 min 11 s',
              '2 steps after it, 3 s',
            ],
            'lines': isEmpty,
          },
        );
      },
    );

    testWidgets(
      'when the check that failed is clicked, then 2 steps after it, and the log is scrolled down by two rows, '
      'then both stand under it by their names.',
      (tester) async {
        await openLogOn(tester, backend);

        await pressOn(tester, stepRow('2 steps after it'));
        await scrollLog(tester, 2 * CheckLogView.step);

        expect(logRows(tester).reversed.take(3), [
          'Clean up, 1 s',
          'Save the cache, 2 s',
          '2 steps after it, 3 s',
        ]);
      },
    );

    testWidgets(
      'when the check that failed is clicked, '
      "then the log's head says how long it took and that it passes on main.",
      (tester) async {
        await openLogOn(tester, backend);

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

    testWidgets(
      'when the check that failed is clicked and the path of a file of the PR is clicked in the log, '
      'then the code shows that file, the cursor on that line.',
      (tester) async {
        await openLogOn(tester, backend);

        await pressInLine(
          tester,
          '  ${CheckLogs.changedPath} 2:3  the picker keeps the last pick',
          CheckLogs.changedPath,
        );

        expect(
          {
            'checks': checksView.evaluate().length,
            'on': caretIn(tester, reviewCode)?.line,
          },
          {'checks': 0, 'on': "  test('Given a model picked, …', () {});"},
        );
      },
    );

    testWidgets(
      'when the check that failed is clicked, the log is scrolled up, the code is opened from the list and that check is clicked again, '
      'then the log stands where you left it.',
      (tester) async {
        await openLogOn(tester, backend);
        await scrollLog(tester, -300);
        final stood = logShown(tester);
        await openCodeFromList(tester);

        await openLogAgain(tester);

        expect(logShown(tester), stood);
      },
    );

    testWidgets(
      'when the check that failed is clicked, two lines of the log are selected and Ask an agent is clicked, '
      'then the box holds the ask, the two lines quoted after it.',
      (tester) async {
        await openLogOn(tester, backend);
        await dragWords(
          tester,
          logCode,
          text: CheckLogs.errorWords,
          word: 'The',
          toText: CheckLogs.exitWords,
          toWord: 'code',
        );

        await pressOn(tester, logButton('Ask an agent'));

        expect(
          {
            'asks': _box(tester).split('\n').first,
            'quotes': _box(tester).contains('kestrel drew 23 points, not 24\n'),
            'fenced': _box(tester).endsWith('\n```'),
          },
          {
            'asks':
                '${CheckLogs.kind} (${CheckLogs.which}) failed on #212: find why.',
            'quotes': true,
            'fenced': true,
          },
        );
      },
    );

    testWidgets(
      'when the check that failed is clicked and Ctrl+F is pressed, '
      "then the cursor is in the log's own Find, in its head (check-logs/p1).",
      (tester) async {
        await openLogOn(tester, backend);

        await pressKey(tester, LogicalKeyboardKey.keyF, ctrl: true);
        await letPageSettle(tester);

        expect(logFindHasKeys(tester), isTrue);
      },
    );

    testWidgets(
      'when the check that failed is clicked and Find in this log is clicked, '
      'then the log stays where it stood under it.',
      (tester) async {
        await openLogOn(tester, backend);
        final stood = (tester.getRect(logCode), logShown(tester).first);

        await pressOn(tester, logButton('Find in this log'));

        expect((tester.getRect(logCode), logShown(tester).first), stood);
      },
    );

    testWidgets(
      'when the check that failed is clicked and part 150 is typed in Find in this log, '
      'then it goes to that line, in a step after the one it failed at.',
      (tester) async {
        await openLogOn(tester, backend);
        await pressOn(tester, logButton('Find in this log'));

        await findInLog(tester, 'part 150');

        expect(
          {
            'says': logFindSays(tester),
            'shown': logShown(tester).contains('150 saved the cache, part 150'),
          },
          {'says': '1 of 1', 'shown': true},
        );
      },
    );

    testWidgets(
      'when the check that failed is clicked and image 5 is typed in Find in this log, '
      'then the step that holds it opens at that line, and it says 1 of 1.',
      (tester) async {
        await openLogOn(tester, backend);
        await pressOn(tester, logButton('Find in this log'));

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

    testWidgets(
      'when the check that failed is clicked, image 5 is found in the log and Escape is pressed, '
      'then the log goes back to where you read, its name back in its head.',
      (tester) async {
        await openLogOn(tester, backend);
        final last = _footOf(tester, CheckLogs.exitWords);
        await pressOn(tester, logButton('Find in this log'));
        await findInLog(tester, 'image 5');

        await pressKey(tester, LogicalKeyboardKey.escape);
        await letPageSettle(tester);

        expect(
          {
            'finds': logFind.evaluate().length,
            'last': _footOf(tester, CheckLogs.exitWords),
          },
          {'finds': 0, 'last': moreOrLessEquals(last, epsilon: 1)},
        );
      },
    );

    testWidgets(
      'when the check that failed is clicked, image 5 is found in the log and Enter is pressed, '
      'then Find goes, and the log stays at that line.',
      (tester) async {
        await openLogOn(tester, backend);
        await pressOn(tester, logButton('Find in this log'));
        await findInLog(tester, 'image 5');

        await pressKey(tester, LogicalKeyboardKey.enter);
        await letPageSettle(tester);

        expect(
          {
            'finds': logFind.evaluate().length,
            'shown': logShown(tester).contains('5 runner image, part 5'),
          },
          {'finds': 0, 'shown': true},
        );
      },
    );

    testWidgets(
      'when the check that failed is clicked, env is found in a group of the log, Enter is pressed and the group is clicked, '
      'then it folds over the line that was found.',
      (tester) async {
        await openLogOn(tester, backend);
        await pressOn(tester, logButton('Find in this log'));
        await findInLog(tester, 'env');
        await pressKey(tester, LogicalKeyboardKey.enter);
        await letPageSettle(tester);
        final found = logShown(tester).contains('33 env: STATION=kestrel');

        await pressOn(tester, inLog(rowNamed(CheckLogs.command)));

        expect(
          {
            'found': found,
            'shown': logShown(tester).contains('33 env: STATION=kestrel'),
            'group': logRows(tester).contains(CheckLogs.command),
          },
          {'found': true, 'shown': false, 'group': true},
        );
      },
    );

    testWidgets(
      'when the check that failed is clicked, env is found in a group of the log, the code is opened from the list and that check is clicked again, '
      'then the log stands as you left it, that group open.',
      (tester) async {
        await openLogOn(tester, backend);
        await pressOn(tester, logButton('Find in this log'));
        await findInLog(tester, 'env');
        await pressKey(tester, LogicalKeyboardKey.enter);
        await letPageSettle(tester);
        final stood = logShown(tester);
        await openCodeFromList(tester);

        await openLogAgain(tester);

        expect(
          {
            'log': logShown(tester).join('\n'),
            'found': logShown(tester).contains('33 env: STATION=kestrel'),
          },
          {'log': stood.join('\n'), 'found': true},
        );
      },
    );

    testWidgets(
      'when the check that failed is clicked, the code is opened from the list, a new commit comes with a check that failed and that one is clicked, '
      "then the new commit's log opens beside the list.",
      (tester) async {
        await openLogOn(tester, backend);
        await openCodeFromList(tester);
        backend
          ..setCheck(CheckLogs.ran, lines: CheckLogs.ranLines)
          ..tellReview(
            MadeChecks.reviewOf(
              MadeChecks.of([CheckLogs.ranOut], head: ReviewPage.third),
            ),
          );
        await letPageSettle(tester);
        await openChecks(tester);

        await pressOn(tester, checkLine(CheckLogs.ranOut.name));

        expect(logShown(tester).last, '30 ${CheckLogs.exitWords}');
      },
    );

    testWidgets(
      'when the check that failed is clicked and a new commit comes, its checks passing, '
      'then the log you read stays, beside a list with nothing failed.',
      (tester) async {
        await openLogOn(tester, backend);
        final stood = logShown(tester);

        backend.tellReview(
          MadeChecks.reviewOf(
            MadeChecks.of([
              CheckLogs.row('job/9', 'Analyze', ReviewChecksState.passed),
            ], head: ReviewPage.third),
          ),
        );
        await letPageSettle(tester);

        expect(
          {
            'log': logShown(tester),
            'failed': inChecks(find.text('Failed')).evaluate().length,
          },
          {'log': stood, 'failed': 0},
        );
      },
    );
  });

  testWidgets("Given PR #212's failed check, which fails on main too, "
      'when the check that failed is clicked, '
      "then the log's head says that it fails on main too.", (tester) async {
    final backend = CheckLogs.backend()
      ..setCheck(
        CheckLogs.readOf(CheckLogs.failed, onBase: CheckOnBase.failed),
        lines: CheckLogs.lines,
      );

    await openLogOn(tester, backend);

    expect(
      inLog(
        find.text(
          'Failed after 10 min 54 s · fails on main too',
          findRichText: true,
        ),
      ),
      findsOneWidget,
    );
  });

  testWidgets("Given PR #212's failed check, which main doesn't have, "
      'when the check that failed is clicked, '
      "then the log's head says nothing of main.", (tester) async {
    final backend = CheckLogs.backend()
      ..setCheck(
        CheckLogs.readOf(CheckLogs.failed, onBase: CheckOnBase.notThere),
        lines: CheckLogs.lines,
      );

    await openLogOn(tester, backend);

    expect(
      inLog(find.text('Failed after 10 min 54 s', findRichText: true)),
      findsOneWidget,
    );
  });

  testWidgets(
    "Given PR #212's failed check, run at the commit before its last, a file its log names as that commit has it, "
    'when that path is clicked in the log, '
    'then that line of it opens under the line that names it, the log still there.',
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
      await openLogOn(tester, backend);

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
    "Given PR #212's failed check, run at the commit before its last, whose log names Makefile:12, a file of no extension, "
    'when that name is clicked in the log, '
    'then that line of it opens under the line that names it.',
    (tester) async {
      const lines = [
        CheckLogLine('make tides'),
        CheckLogLine('Makefile:12: recipe failed', mark: CheckLineMark.error),
      ];
      final backend = CheckLogs.backend()
        ..setCheck(
          CheckLogs.oneStepOf(
            CheckLogs.failed,
            lines,
            commit: ReviewPage.first,
          ),
          lines: lines,
        )
        ..checkFilesGiven['Makefile'] = 'Makefile'
        ..reviewLinksGiven[('Makefile', '#L12')] = (
          path: 'Makefile',
          heading: null,
          text: [
            for (var n = 1; n <= 30; n++) 'tide$n: dart run $n',
          ].join('\n'),
        );
      await openLogOn(tester, backend);

      await pressInLine(tester, 'Makefile:12: recipe failed', 'Makefile');

      expect(peekedLines(tester), contains('tide12: dart run 12'));
    },
  );

  group(
    "Given PR #212's failed check, whose log names a file of the PR in its first lines and one that isn't there in its last,",
    () {
      const named =
          '  ${CheckLogs.changedPath} 2:3  the picker keeps the last pick';
      late FakeBackend backend;

      setUp(() {
        final lines = [
          const CheckLogLine('the tests begin'),
          const CheckLogLine(named),
          for (var n = 3; n <= 159; n++) CheckLogLine(CheckLogs.tide(n)),
          const CheckLogLine(
            'gone/tide.dart:3: not found',
            mark: CheckLineMark.error,
          ),
        ];
        backend = CheckLogs.backend()
          ..setCheck(
            CheckLogs.oneStepOf(CheckLogs.failed, lines),
            lines: lines,
          );
      });

      testWidgets(
        'when the log is scrolled to its start before the server says where its last line leads, and the path there is clicked once it has, '
        'then the code shows that file, the cursor on that line.',
        (tester) async {
          final says = Completer<void>();
          backend.checkFilesHeld = says.future;
          await openLogOn(tester, backend);
          await scrollLog(tester, -10000);

          says.complete();
          await letPageSettle(tester);
          await pressInLine(tester, named, CheckLogs.changedPath);

          expect(
            {
              'checks': checksView.evaluate().length,
              'on': caretIn(tester, reviewCode)?.line,
            },
            {'checks': 0, 'on': "  test('Given a model picked, …', () {});"},
          );
        },
      );

      testWidgets(
        "when the log is scrolled to its start while the server can't say where its paths lead, and the one there is clicked a minute after it can, "
        'then the code shows that file, the cursor on that line.',
        (tester) async {
          backend.checkFilesFail = const Refused('No answer', passes: true);
          await openLogOn(tester, backend);
          await scrollLog(tester, -10000);

          backend.checkFilesFail = null;
          await tester.pump(const Duration(minutes: 1));
          await letPageSettle(tester);
          await pressInLine(tester, named, CheckLogs.changedPath);

          expect(
            {
              'checks': checksView.evaluate().length,
              'on': caretIn(tester, reviewCode)?.line,
            },
            {'checks': 0, 'on': "  test('Given a model picked, …', () {});"},
          );
        },
      );
    },
  );

  group(
    "Given PR #212's failed check, whose log has two lines between the step it failed at and the next,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = CheckLogs.backend()
          ..setCheck(
            CheckLogs.readOf(
              CheckLogs.failed,
              log: const CheckLog(
                state: CheckLogState.kept,
                firstLine: 1,
                lastLine: 6,
              ),
              steps: const [
                CheckStep(
                  number: 1,
                  name: CheckLogs.testStep,
                  state: ReviewChecksState.failed,
                  firstLine: 1,
                  lastLine: 3,
                ),
                CheckStep(
                  number: 2,
                  name: 'Clean up',
                  state: ReviewChecksState.passed,
                  firstLine: 6,
                  lastLine: 6,
                ),
              ],
            ),
            lines: const [
              CheckLogLine('read part 5'),
              CheckLogLine('took 5 s'),
              CheckLogLine(CheckLogs.exitWords, mark: CheckLineMark.error),
              CheckLogLine('the engine left its core'),
              CheckLogLine('the engine is gone'),
              CheckLogLine('cleaned up'),
            ],
          ),
      );

      testWidgets(
        'when the check that failed is clicked, '
        'then those lines stand folded between the two steps, by how many they are.',
        (tester) async {
          await openLogOn(tester, backend);

          expect(logRows(tester), [
            CheckLogs.testStep,
            '2 more lines',
            'Clean up',
          ]);
        },
      );

      testWidgets(
        'when the check that failed is clicked and core is typed in Find in this log, '
        'then they open at the line that holds it.',
        (tester) async {
          await openLogOn(tester, backend);
          await pressOn(tester, logButton('Find in this log'));

          await findInLog(tester, 'core');

          expect(
            {
              'says': logFindSays(tester),
              'shown': logShown(tester).contains('4 the engine left its core'),
            },
            {'says': '1 of 1', 'shown': true},
          );
        },
      );

      testWidgets(
        'when the check that failed is clicked and part 5 is typed in Find in this log, '
        'then the words are lit in the line that holds both, and in no other.',
        (tester) async {
          await openLogOn(tester, backend);
          await pressOn(tester, logButton('Find in this log'));

          await findInLog(tester, 'part 5');

          expect(litIn(tester, logCode), ['part', '5']);
        },
      );
    },
  );

  group(
    "Given PR #212's failed check, whose log has a line written over itself, one with a link and one that hides the cursor midway,",
    () {
      late FakeBackend backend;

      setUp(() {
        const lines = [
          CheckLogLine('Resolving packages 10%\rDownloading packages 100%'),
          CheckLogLine(
            'see \x1b]8;;https://tides.example/\x1b\\the tide table'
            '\x1b]8;;\x1b\\',
          ),
          CheckLogLine('reading \x1b[?25lkestrel\x1b[?25h'),
          CheckLogLine(CheckLogs.exitWords, mark: CheckLineMark.error),
        ];
        backend = CheckLogs.backend()
          ..setCheck(
            CheckLogs.oneStepOf(CheckLogs.failed, lines),
            lines: lines,
          );
      });

      testWidgets('when the check that failed is clicked, '
          'then each line reads as a terminal would show it.', (tester) async {
        await openLogOn(tester, backend);

        expect(logShown(tester), [
          '1 Downloading packages 100%',
          '2 see the tide table',
          '3 reading kestrel',
          '4 ${CheckLogs.exitWords}',
        ]);
      });

      testWidgets(
        'when the check that failed is clicked and resolving 10% is typed in Find in this log, '
        'then none is found, as the line no longer says it.',
        (tester) async {
          await openLogOn(tester, backend);
          await pressOn(tester, logButton('Find in this log'));

          await findInLog(tester, 'resolving 10%');

          expect(logFindSays(tester), 'No results');
        },
      );

      testWidgets(
        'when the check that failed is clicked and downloading 100% is typed in Find in this log, '
        'then those words are lit in the one line that says them.',
        (tester) async {
          await openLogOn(tester, backend);
          await pressOn(tester, logButton('Find in this log'));

          await findInLog(tester, 'downloading 100%');

          expect(
            {'says': logFindSays(tester), 'lit': litIn(tester, logCode)},
            {
              'says': '1 of 1',
              'lit': ['Downloading', '100%'],
            },
          );
        },
      );

      testWidgets(
        'when the check that failed is clicked and example is typed in Find in this log, '
        "then none is found, as the link's address isn't shown.",
        (tester) async {
          await openLogOn(tester, backend);
          await pressOn(tester, logButton('Find in this log'));

          await findInLog(tester, 'example');

          expect(logFindSays(tester), 'No results');
        },
      );

      testWidgets(
        'when the check that failed is clicked and "reading kestrel" is typed in Find in this log, in quotes, '
        'then those words are lit in the one line that says them.',
        (tester) async {
          await openLogOn(tester, backend);
          await pressOn(tester, logButton('Find in this log'));

          await findInLog(tester, '"reading kestrel"');

          expect(
            {'says': logFindSays(tester), 'lit': litIn(tester, logCode)},
            {
              'says': '1 of 1',
              'lit': ['reading kestrel'],
            },
          );
        },
      );
    },
  );

  group(
    "Given PR #212's failed check, whose last 20 lines come first, its log scrolled until the command it ran stands at its top,",
    () {
      late FakeBackend backend;
      late ({double at, List<String> lines}) stood;

      setUp(() => backend = CheckLogs.backend()..checkTail = 20);

      ({double at, List<String> lines}) stands(WidgetTester tester) => (
        at: tester.getTopLeft(stepRow(CheckLogs.command)).dy,
        lines: logShown(tester),
      );

      Future<void> scrolled(WidgetTester tester) async {
        await openLogOn(tester, backend);
        await scrollLog(tester, -10000);
        await scrollLog(
          tester,
          tester.getTopLeft(stepRow(CheckLogs.command)).dy -
              tester.getTopLeft(logCode).dy,
        );
        stood = stands(tester);
      }

      testWidgets(
        'when the code is opened from the list and the check is clicked again, '
        'then that command stands there again.',
        (tester) async {
          await scrolled(tester);
          await openCodeFromList(tester);

          await openLogAgain(tester);

          expect(stands(tester).at, moreOrLessEquals(stood.at, epsilon: 1));
          expect(stands(tester).lines, stood.lines);
        },
      );

      testWidgets(
        'when the code is opened from the list, the check is clicked again and the wheel is turned before the lines there come, '
        'then the log stays where the wheel took it as they do.',
        (tester) async {
          await scrolled(tester);
          await openCodeFromList(tester);
          final lines = Completer<void>();
          backend.checkLinesHeld = lines.future;

          await openLogAgain(tester);
          final opened = firstLineRead(tester);
          await turnWheel(tester, tester.getCenter(logCode), 400);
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

      testWidgets(
        'when a line far down is found in the log and Escape is pressed, '
        'then that command stands there again.',
        (tester) async {
          await scrolled(tester);
          await pressOn(tester, logButton('Find in this log'));
          await findInLog(tester, 'exit code');

          await pressKey(tester, LogicalKeyboardKey.escape);
          await letPageSettle(tester);

          expect(stands(tester).at, moreOrLessEquals(stood.at, epsilon: 1));
          expect(stands(tester).lines, stood.lines);
        },
      );
    },
  );

  testWidgets(
    "Given PR #212's failed check, on a server that says the first 10 of the lines a Find holds, "
    'when table is typed in Find in this log, '
    'then it says which you are on of the first 10.',
    (tester) async {
      final backend = CheckLogs.backend()..checkFoundMost = 10;
      await openLogOn(tester, backend);
      await pressOn(tester, logButton('Find in this log'));

      await findInLog(tester, 'table');

      expect(logFindSays(tester), '10 of the first 10');
    },
  );

  testWidgets(
    "Given PR #212's failed check, on a server that gives 20 lines of its log at a time, "
    'when the check that failed is clicked and the log is scrolled to its start, '
    'then the lines there are read too.',
    (tester) async {
      final backend = CheckLogs.backend()
        ..checkTail = 20
        ..checkLinesMost = 20;
      await openLogOn(tester, backend);

      await scrollLog(tester, -10000);

      expect(logShown(tester).first, '35 ${CheckLogs.tide(35)}');
    },
  );

  group(
    "Given PR #212's review, each of its checks passed and their logs kept,",
    () {
      late FakeBackend backend;

      setUp(
        () =>
            backend = CheckLogs.backend(MadeChecks.of([CheckLogs.analyze]))
              ..setCheck(
                CheckRead(
                  id: CheckLogs.analyze.id,
                  commit: ReviewPage.second,
                  steps: const [
                    CheckStep(
                      number: 1,
                      name: 'Analyze the app',
                      state: ReviewChecksState.passed,
                      firstLine: 1,
                      lastLine: 2,
                    ),
                  ],
                  log: const CheckLog(
                    state: CheckLogState.kept,
                    firstLine: 1,
                    lastLine: 2,
                  ),
                ),
                lines: const [
                  CheckLogLine('Analyzing the app'),
                  CheckLogLine('No issues found'),
                ],
              ),
      );

      testWidgets(
        'when Checks is clicked, 1 passed is opened and Analyze is clicked, '
        'then its log stands beside the list, its steps folded.',
        (tester) async {
          await openChecksOn(tester, backend);
          await pressOn(tester, inChecks(find.text('1 passed')));

          await pressOn(tester, checkLine('Analyze'));

          expect(
            {
              'starts': tester.getRect(checkLog).left,
              'rows': logRows(tester),
              'lines': logShown(tester),
            },
            {
              'starts': moreOrLessEquals(
                tester.getRect(reviewList).right,
                epsilon: 1,
              ),
              'rows': ['Analyze the app'],
              'lines': isEmpty,
            },
          );
        },
      );
    },
  );

  group("Given PR #212's review, a check of it running at its third step,", () {
    late FakeBackend backend;

    setUp(
      () => backend = CheckLogs.backend(
        MadeChecks.of([CheckLogs.running, CheckLogs.analyze]),
      )..setCheck(CheckLogs.runs),
    );

    testWidgets(
      'when it is clicked, '
      'then its steps stand as they go, and that its log comes once it ends.',
      (tester) async {
        await openChecksOn(tester, backend);

        await pressOn(tester, checkLine(CheckLogs.running.name));

        expect(
          {
            'head': inLog(
              find.text('5 min so far · 2 of 4 steps done', findRichText: true),
            ).evaluate().length,
            // To the second, which goes on as the test does.
            'under': inLog(
              find.textContaining(RegExp(r'^4 min \d+ s so far$')),
            ).evaluate().length,
            'says': inLog(
              find.text('Its log comes once it ends.'),
            ).evaluate().length,
          },
          {'head': 1, 'under': 1, 'says': 1},
        );
      },
    );

    testWidgets(
      'when it is clicked and it fails, '
      "then the ✕ in its log's head stands where its ring did, level with its name.",
      (tester) async {
        double middleOf(Finder mark) => tester.getCenter(inLog(mark).first).dy;
        await openChecksOn(tester, backend);
        await pressOn(tester, checkLine(CheckLogs.running.name));
        final ring = middleOf(find.byType(TurningRing));

        backend
          ..setCheck(CheckLogs.ran, lines: CheckLogs.ranLines)
          ..tellReview(
            MadeChecks.reviewOf(
              MadeChecks.of([CheckLogs.ranOut, CheckLogs.analyze]),
            ),
          );
        await letPageSettle(tester);

        final name = middleOf(
          find.text(CheckLogs.running.name, findRichText: true),
        );
        expect(ring, moreOrLessEquals(name, epsilon: .5));
        expect(middleOf(find.text('✕')), moreOrLessEquals(name, epsilon: .5));
      },
    );

    testWidgets(
      'when Checks is clicked and it fails with no log open, '
      'then it goes to Failed there, and no log opens by itself (review-list/p1 A).',
      (tester) async {
        await openChecksOn(tester, backend);

        backend
          ..setCheck(CheckLogs.ran, lines: CheckLogs.ranLines)
          ..tellReview(
            MadeChecks.reviewOf(
              MadeChecks.of([CheckLogs.ranOut, CheckLogs.analyze]),
            ),
          );
        await letPageSettle(tester);

        expect(
          {
            'read': checksRead(tester).join(', '),
            'log': checkLog.evaluate().length,
          },
          {
            'read':
                'Failed | 1, ✕ | ${CheckLogs.kind} | 5 min 20 s, station harbor, ubuntu-latest, 1 passed',
            'log': 0,
          },
        );
      },
    );

    testWidgets(
      'when it is clicked and it fails at its tests, '
      'then its steps keep their places, and its log opens under the one it failed at.',
      (tester) async {
        await openChecksOn(tester, backend);
        await pressOn(tester, checkLine(CheckLogs.running.name));
        final stood = tester
            .getTopLeft(inLog(find.text(CheckLogs.testStep)))
            .dy;

        backend
          ..setCheck(CheckLogs.ran, lines: CheckLogs.ranLines)
          ..tellReview(
            MadeChecks.reviewOf(
              MadeChecks.of([CheckLogs.ranOut, CheckLogs.analyze]),
            ),
          );
        await letPageSettle(tester);

        expect(
          {
            'at': tester.getTopLeft(inLog(find.text(CheckLogs.testStep))).dy,
            'first': logShown(tester).first,
          },
          {'at': stood, 'first': '5 ${CheckLogs.tide(5)}'},
        );
      },
    );
  });

  testWidgets(
    "Given PR #212's failed check, whose log GitHub no longer has, "
    'when it is clicked, '
    'then its place says so, from when it was and how long the repository keeps them.',
    (tester) async {
      final backend = CheckLogs.backend()
        ..setCheck(
          CheckLogs.readOf(
            CheckLogs.failed,
            log: const CheckLog(state: CheckLogState.gone, keptDays: 90),
          ),
        );

      await openLogOn(tester, backend);

      expect(
        inLog(find.textContaining(', and rocket-sled keeps logs for 90 days.')),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    "Given PR #212's failed check, whose log the server couldn't read, "
    'when it is clicked and Try again is clicked once it can, '
    'then its log stands there, open at its end.',
    (tester) async {
      final backend = CheckLogs.backend()
        ..checksFail = const Refused('GitHub gave no answer', passes: true);
      await openLogOn(tester, backend);

      backend.checksFail = null;
      await pressOn(tester, inLog(findTip('Try again')));

      expect(logShown(tester).last, '140 ${CheckLogs.exitWords}');
    },
  );

  group(
    "Given PR #212's review, 14 of its 30 checks failed, twelve of one kind,",
    () {
      late FakeBackend backend;

      setUp(() => backend = CheckLogs.backend(CheckLogs.many));

      testWidgets('when Checks is clicked, '
          'then each kind stands on one line, with how many of it failed.', (
        tester,
      ) async {
        await openChecksOn(tester, backend);

        expect(checksRead(tester), [
          'Failed | 14',
          'Integration tests | 12 of 15',
          'Charts | 2 of 2',
          '16 passed',
        ]);
      });

      testWidgets(
        'when Checks is clicked and the integration tests are opened, '
        'then the first few of them stand under them.',
        (tester) async {
          await openChecksOn(tester, backend);

          await pressOn(tester, inChecks(find.text(CheckLogs.kind)));

          expect(checksRead(tester).sublist(1, 8), [
            'Integration tests | 12 of 15',
            'station 1, ubuntu-latest',
            'station 2, ubuntu-latest',
            'station 3, ubuntu-latest',
            'station 4, ubuntu-latest',
            'station 5, ubuntu-latest',
            '7 more',
          ]);
        },
      );

      testWidgets(
        'when Checks is clicked, the integration tests are opened and 7 more is clicked, '
        'then all twelve stand under their kind.',
        (tester) async {
          await openChecksOn(tester, backend);
          await pressOn(tester, inChecks(find.text(CheckLogs.kind)));

          await pressOn(tester, inChecks(find.text('7 more')));

          expect(
            inChecks(find.text('station 12, ubuntu-latest')),
            findsOneWidget,
          );
        },
      );

      testWidgets('when Checks is clicked and 16 passed is opened, '
          'then those that passed stand by kind too, the most first.', (
        tester,
      ) async {
        await openChecksOn(tester, backend);

        await pressOn(tester, inChecks(find.text('16 passed')));

        final read = checksRead(tester);
        expect(read.sublist(read.indexOf('16 passed')), [
          '16 passed',
          'Unit tests | 12',
          'Integration tests | 3',
          'Analyze',
        ]);
      });

      testWidgets(
        'when Checks is clicked and windows is typed in Find a check, '
        'then it alone stands, under its kind.',
        (tester) async {
          await openChecksOn(tester, backend);

          await tester.enterText(
            inReviewList(find.byType(EditableText)),
            'windows',
          );
          await letPageSettle(tester);

          expect(checksRead(tester), [
            'Failed | 1',
            'Charts',
            'windows-latest',
          ]);
        },
      );
    },
  );

  testWidgets(
    "Given PR #212's review, one of a kind's two checks failed and the other running, "
    'when the one that runs is clicked and it fails, '
    'then its kind stands open under Failed on the two, its own row lit.',
    (tester) async {
      final backend = CheckLogs.backend(
        MadeChecks.of([CheckLogs.failed, CheckLogs.running]),
      )..setCheck(CheckLogs.runs);
      await openChecksOn(tester, backend);
      await pressOn(tester, inChecks(find.text(CheckLogs.kind)).last);
      await pressOn(tester, checkLine(CheckLogs.running.name));

      backend
        ..setCheck(CheckLogs.ran, lines: CheckLogs.ranLines)
        ..tellReview(
          MadeChecks.reviewOf(
            MadeChecks.of([CheckLogs.failed, CheckLogs.ranOut]),
          ),
        );
      await letPageSettle(tester);

      expect(
        {
          'read': checksRead(tester).join(', '),
          'lit': reviewRowsLit(tester).join(' / '),
        },
        {
          'read':
              'Failed | 2, ${CheckLogs.kind} | 2 of 2, station harbor, ubuntu-latest, ${CheckLogs.which}',
          'lit': '${CheckLogs.running.name}, failed, 5 min 20 s',
        },
      );
    },
  );

  testWidgets(
    "Given PR #212's review, one of a kind's three checks failed and two passed, "
    'when the one that failed is clicked under its kind, '
    'then that kind stands with how many of it failed, open on that one.',
    (tester) async {
      final backend = CheckLogs.backend(
        MadeChecks.of([
          CheckLogs.failed,
          for (final station in const ['atlas', 'tide'])
            CheckLogs.row(
              'job/$station',
              '${CheckLogs.kind} (station $station, ubuntu-latest)',
              ReviewChecksState.passed,
            ),
        ]),
      );

      await openChecksOn(tester, backend);
      await pressOn(tester, inChecks(find.text(CheckLogs.kind)));

      await pressOn(tester, checkLine(CheckLogs.failed.name));

      expect(checksRead(tester).take(3), [
        'Failed | 1',
        '${CheckLogs.kind} | 1 of 3',
        CheckLogs.which,
      ]);
    },
  );

  testWidgets(
    "Given PR #212's review docked beside its chat, with no room for a log beside its checks, the log of the one that failed open over them, "
    'when All checks is clicked, '
    'then their list stands there again (check-logs/p1).',
    (tester) async {
      await startWithReview(tester, CheckLogs.backend());
      await openReviewDocked(tester);
      await showReviewList(tester);
      await openChecks(tester);
      final row = checkLine(CheckLogs.failed.name);
      await pressOn(tester, row);
      final under = row.hitTestable().evaluate().length;

      await pressOn(tester, logButton('All checks'));

      expect(
        {
          'under': under,
          'row': row.hitTestable().evaluate().length,
          'key': reviewKeyChosen(tester),
        },
        {'under': 0, 'row': 1, 'key': 'Checks'},
      );
    },
  );

  testWidgets(
    "Given PR #212's review docked beside its chat, with no room for a log beside its list, the log of the check that failed open over the list, which was turned to Files since, "
    'when All checks is clicked, '
    'then the list stands there on Checks, that check lit, as its log is open still (check-logs/p1).',
    (tester) async {
      await startWithReview(tester, CheckLogs.backend());
      await openReviewDocked(tester);
      await showReviewList(tester);
      await openChecks(tester);
      await pressOn(tester, checkLine(CheckLogs.failed.name));
      await showReviewList(tester);
      await pressReviewKey(tester, 'Files');
      await showReviewList(tester);

      await pressOn(tester, logButton('All checks'));

      expect(
        {
          'key': reviewKeyChosen(tester),
          'lit': reviewRowsLit(tester).join(', '),
        },
        {
          'key': 'Checks',
          'lit': '${CheckLogs.failed.name}, failed, 10 min 54 s',
        },
      );
    },
  );

  testWidgets(
    "Given PR #212's review on a server from before logs, 14 of its 30 checks failed, twelve of one kind, "
    'when Checks is clicked, '
    'then their list stands alone, each on a row of its own.',
    (tester) async {
      final backend = MadeChecks.backend(CheckLogs.many);
      await startWithReview(tester, backend, size: checksWindow);
      await openReviewExpanded(tester);

      await openChecksAlone(tester);

      expect(
        {'log': checkLog.evaluate().length, 'read': checksRead(tester).take(3)},
        {
          'log': 0,
          'read': [
            'Failed | 14',
            '✕ | Charts (ubuntu-latest)  failed at Run the integration tests | 2 min',
            '✕ | Charts (windows-latest)  failed at Run the integration tests | 2 min',
          ],
        },
      );
    },
  );
}
