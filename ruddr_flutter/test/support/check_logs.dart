import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/check_log.dart';
import 'package:ruddr_flutter/src/model/review.dart';
import 'package:ruddr_flutter/src/shell/check_log_view.dart';
import 'package:ruddr_flutter/src/shell/find_field.dart' show FindField;
import 'package:ruddr_flutter/src/shell/list_groups.dart' show ListButton;
import 'package:ruddr_flutter/src/shell/review_code.dart'
    show
        ReviewCode,
        ReviewLineRow,
        ReviewPeek,
        ReviewPeekLine,
        ReviewPhoneCode,
        ReviewPhoneLine;
import 'package:ruddr_flutter/src/widgets/buttons.dart';

import 'descendant.dart';
import 'pages.dart' show letPageSettle, pagesTime;
import 'pull_checks.dart';
import 'review_fixtures.dart';
import 'reviews.dart';
import 'selection.dart' show wordsLinesIn;

/// A window with room for the review's list, its checks and a log beside them.
const checksWindow = Size(1480, 900);

/// The checks of PR #212 as design page 149 draws them (A750), every word of
/// them made up: a tide station's integration tests, run on three stations, one
/// of them failed, and what each run writes in its log.
abstract final class CheckLogs {
  static const kind = 'Integration tests';
  static const which = 'station kestrel, ubuntu-latest';

  /// The one that failed, after 10 min 54 s, and one that runs, for a little over
  /// 5 min.
  static final failed = row(
    'job/1',
    '$kind ($which)',
    ReviewChecksState.failed,
    took: const Duration(minutes: 10, seconds: 54),
  );
  static final running = row(
    'job/2',
    '$kind (station harbor, ubuntu-latest)',
    ReviewChecksState.running,
    took: const Duration(minutes: 5, seconds: 10),
  );

  /// The one that ran, once it failed.
  static final ranOut = row(
    'job/2',
    '$kind (station harbor, ubuntu-latest)',
    ReviewChecksState.failed,
    took: const Duration(minutes: 5, seconds: 20),
  );

  static final analyze = row(
    'job/3',
    'Analyze',
    ReviewChecksState.passed,
    took: const Duration(minutes: 1, seconds: 48),
  );

  /// A check named [name] that stands as [state], over [took] ago while it runs.
  static ReviewChecksRow row(
    String id,
    String name,
    ReviewChecksState state, {
    Duration took = const Duration(minutes: 2),
  }) => ReviewChecksRow(
    id: id,
    name: name,
    state: state,
    startedAt: pagesTime.subtract(took),
    endedAt: state == ReviewChecksState.running ? null : pagesTime,
    url: 'https://github.com/acme/rocket-sled/actions/runs/9/$id',
    step: state == ReviewChecksState.failed ? testStep : null,
  );

  static const testStep = 'Run the integration tests';

  /// What the step the check failed at runs, a file of the PR and one it doesn't
  /// change, which its log names.
  static const command = 'dart test integration_test --reporter expanded';
  static const changedPath = ReviewPage.pickerTest;
  static const otherPath = 'ruddr_flutter/test/support/tides.dart';

  /// How both begin: the phone's first row of a line that names one holds that
  /// much of it, wherever the line wraps.
  static const pathStart = 'ruddr_flutter/';

  /// Its log, 160 lines of six steps: the fourth failed.
  static final lines = <CheckLogLine>[
    for (var n = 1; n <= 10; n++) CheckLogLine('runner image, part $n'),
    for (var n = 11; n <= 20; n++) CheckLogLine('fetched ref $n'),
    for (var n = 21; n <= 30; n++) CheckLogLine('unpacked the SDK, part $n'),
    // 31: the command it ran, folded, to 34.
    const CheckLogLine(command, mark: CheckLineMark.group),
    const CheckLogLine('shell: bash'),
    const CheckLogLine('env: STATION=kestrel'),
    const CheckLogLine('', mark: CheckLineMark.groupEnd),
    for (var n = 35; n <= 120; n++) CheckLogLine(tide(n)),
    // 121: a group of its own, to 125.
    const CheckLogLine('The stations read', mark: CheckLineMark.group),
    const CheckLogLine('station atlas: 24 hours read'),
    const CheckLogLine('station kestrel: 23 hours read'),
    const CheckLogLine('station harbor: 24 hours read'),
    const CheckLogLine('', mark: CheckLineMark.groupEnd),
    for (var n = 126; n <= 135; n++) CheckLogLine(tide(n)),
    // 136 to 140: the test that failed, coloured as its runner writes it.
    const CheckLogLine(
      '\x1b[32m+15\x1b[0m \x1b[31m-1\x1b[0m: the picker keeps the last pick \x1b[31m[E]\x1b[0m',
    ),
    const CheckLogLine('  $changedPath 2:3  the picker keeps the last pick'),
    const CheckLogLine('  $otherPath 41:7  tideAt'),
    const CheckLogLine(errorWords, mark: CheckLineMark.error),
    const CheckLogLine(exitWords, mark: CheckLineMark.error),
    for (var n = 141; n <= 150; n++) CheckLogLine('saved the cache, part $n'),
    for (var n = 151; n <= 160; n++) CheckLogLine('cleaned up, part $n'),
  ];
  static const errorWords = 'The chart of kestrel drew 23 points, not 24';
  static const exitWords = 'Process completed with exit code 1.';

  /// Line [n] of the tests' own, which begins with its time.
  static String tide(int n) =>
      '09:06:17 station kestrel: table $n came in 175 ms';

  static CheckStep _step(
    int number,
    String name, {
    ReviewChecksState state = ReviewChecksState.passed,
    int seconds = 2,
    String? runs,
    (int, int)? lines,
  }) => CheckStep(
    number: number,
    name: name,
    state: state,
    startedAt: pagesTime.subtract(const Duration(minutes: 11)),
    endedAt: pagesTime
        .subtract(const Duration(minutes: 11))
        .add(Duration(seconds: seconds)),
    runs: runs,
    firstLine: lines?.$1,
    lastLine: lines?.$2,
  );

  /// The steps of one that failed at its fourth.
  static final steps = [
    _step(1, 'Set up job', lines: (1, 10)),
    _step(2, 'Check out the code', lines: (11, 20)),
    _step(3, 'Set up Dart', seconds: 9, lines: (21, 30)),
    _step(
      4,
      testStep,
      state: ReviewChecksState.failed,
      seconds: 611,
      runs: command,
      lines: (31, 140),
    ),
    _step(5, 'Save the cache', lines: (141, 150)),
    _step(6, 'Clean up', seconds: 1, lines: (151, 160)),
  ];

  /// What the check of [row] did once it failed, its log kept, its base standing
  /// as [onBase].
  static CheckRead readOf(
    ReviewChecksRow row, {
    CheckOnBase? onBase = CheckOnBase.passed,
    String commit = ReviewPage.second,
    CheckLog log = const CheckLog(
      state: CheckLogState.kept,
      firstLine: 1,
      lastLine: 160,
    ),
    List<CheckStep>? steps,
  }) => CheckRead(
    id: row.id,
    commit: commit,
    steps: steps ?? CheckLogs.steps,
    log: log,
    onBase: onBase,
  );

  /// What [running] does: two of its steps over, the tests under way for 4 min
  /// 20 s and one to come.
  static final runs = CheckRead(
    id: running.id,
    commit: ReviewPage.second,
    steps: [
      _step(1, 'Set up job'),
      _step(2, 'Check out the code'),
      CheckStep(
        number: 3,
        name: testStep,
        state: ReviewChecksState.running,
        startedAt: pagesTime.subtract(const Duration(minutes: 4, seconds: 20)),
      ),
      const CheckStep(
        number: 4,
        name: 'Clean up',
        state: ReviewChecksState.running,
      ),
    ],
    log: const CheckLog(state: CheckLogState.coming),
  );

  /// The same once it failed at its tests, whose log is 30 lines.
  static final ranLines = [
    for (var n = 1; n <= 29; n++) CheckLogLine(tide(n)),
    const CheckLogLine(exitWords, mark: CheckLineMark.error),
  ];
  static final ran = CheckRead(
    id: running.id,
    commit: ReviewPage.second,
    steps: [
      _step(1, 'Set up job', lines: (1, 2)),
      _step(2, 'Check out the code', lines: (3, 4)),
      _step(
        3,
        testStep,
        state: ReviewChecksState.failed,
        seconds: 270,
        lines: (5, 30),
      ),
      _step(4, 'Clean up', state: ReviewChecksState.skipped),
    ],
    log: const CheckLog(state: CheckLogState.kept, firstLine: 1, lastLine: 30),
    onBase: CheckOnBase.failed,
  );

  /// What the check of [row], run at [commit], did in one step, which failed at
  /// the last of the [lines] of its log.
  static CheckRead oneStepOf(
    ReviewChecksRow row,
    List<CheckLogLine> lines, {
    String commit = ReviewPage.second,
  }) => readOf(
    row,
    commit: commit,
    log: CheckLog(
      state: CheckLogState.kept,
      firstLine: 1,
      lastLine: lines.length,
    ),
    steps: [
      _step(
        1,
        testStep,
        state: ReviewChecksState.failed,
        lines: (1, lines.length),
      ),
    ],
  );

  /// PR #212 on a server that reads logs, with [checks], one failed and Analyze
  /// passed unless given, the failed one's log kept, its base passing.
  static FakeBackend backend([ReviewChecks? checks]) =>
      MadeChecks.backend(checks ?? MadeChecks.of([failed, analyze]))
        ..setCheck(readOf(failed), lines: lines)
        ..checkFilesGiven.addAll({
          changedPath: changedPath,
          otherPath: otherPath,
        });

  /// The first of the twelve of [many], the last of them, and the charts' on
  /// Windows.
  static final station1 = _station(1);
  static final station12 = _station(12);
  static final windows = row(
    'charts/windows-latest',
    'Charts (windows-latest)',
    ReviewChecksState.failed,
  );
  static ReviewChecksRow _station(int n) => row(
    'job/${100 + n}',
    '$kind (station $n, ubuntu-latest)',
    ReviewChecksState.failed,
  );

  /// Thirty checks: twelve of the integration tests' fifteen failed, both of the
  /// charts', and the rest passed.
  static final many = MadeChecks.of([
    for (var n = 1; n <= 12; n++) _station(n),
    for (var n = 13; n <= 15; n++)
      row(
        'job/${100 + n}',
        '$kind (station $n, ubuntu-latest)',
        ReviewChecksState.passed,
      ),
    row(
      'charts/ubuntu-latest',
      'Charts (ubuntu-latest)',
      ReviewChecksState.failed,
    ),
    windows,
    for (var n = 1; n <= 12; n++)
      row('unit/$n', 'Unit tests ($n of 12)', ReviewChecksState.passed),
    analyze,
  ]);
}

/// Opens PR #212's review of [backend] given a [window], its list on its checks.
Future<void> openChecksOn(
  WidgetTester tester,
  FakeBackend backend, {
  Size window = checksWindow,
}) async {
  await startWithReview(tester, backend, size: window);
  await openReviewExpanded(tester);
  await openChecks(tester);
}

/// The same, then clicks the check that failed there ([CheckLogs.failed]), whose
/// log opens in the code's place.
Future<void> openLogOn(
  WidgetTester tester,
  FakeBackend backend, {
  Size window = checksWindow,
}) async {
  await openChecksOn(tester, backend, window: window);
  await pressOn(tester, checkLine(CheckLogs.failed.name));
}

/// From a check's log, opens the code from the review's list, whose Files hold
/// it; and the log of the one that failed again, from its Checks.
Future<void> openCodeFromList(WidgetTester tester) async {
  await pressReviewKey(tester, 'Files');
  await pressOn(tester, inReviewList(find.text('picker.dart')).first);
}

Future<void> openLogAgain(WidgetTester tester) async {
  await openChecks(tester);
  await pressOn(tester, checkLine(CheckLogs.failed.name));
}

/// The same on the phone, then taps the check [name] in its list.
Future<void> openLogOnPhone(
  WidgetTester tester,
  FakeBackend backend, {
  String name = '${CheckLogs.kind} (${CheckLogs.which})',
}) async {
  await openReviewOnPhone(tester, backend);
  await openChecks(tester);
  await tester.tap(checkLine(name));
  await letPageSettle(tester);
}

/// The log on show, and what [finder] finds in it.
Finder get checkLog => find.byType(CheckLogView);
Finder inLog(Finder finder) => descendant(of: checkLog, matching: finder);

/// Its rows, the desktop's code or the phone's.
Finder get logCode => inLog(
  find.byWidgetPredicate(
    (widget) => widget is ReviewCode || widget is ReviewPhoneCode,
  ),
);

/// Each line of the log in sight, its number and its words, from the top.
List<String> logShown(WidgetTester tester) => codeShownIn(tester, logCode);

/// The first line of the log whole in sight under the head of the step that
/// failed, by its number, and where its top stands.
({int line, double at}) firstLineRead(WidgetTester tester) {
  final under = tester.getRect(stepRow(CheckLogs.testStep)).bottom;
  final rows = descendant(
    of: logCode,
    matching: find.byWidgetPredicate(
      (widget) => widget is ReviewLineRow || widget is ReviewPhoneLine,
    ),
  );
  return [
    for (final row in rows.evaluate())
      (
        line: switch (row.widget) {
          ReviewLineRow(:final row) ||
          ReviewPhoneLine(:final row) => row.line.newLine!,
          _ => 0,
        },
        at: tester.getTopLeft(find.byElementPredicate((it) => it == row)).dy,
      ),
    // But for less than a pixel, as the log itself has it.
  ].firstWhere((row) => row.at > under - 1);
}

/// The row of the log, or of the checks' list, that [words] name.
Finder rowNamed(String words) => find.ancestor(
  of: find.text(words, findRichText: true),
  matching: find.byType(ListButton),
);
Finder stepRow(String name) => inLog(rowNamed(name)).first;

/// The steps, groups and lines of its own that the log has in sight, by their
/// words, from the top down.
List<String> logRows(WidgetTester tester) {
  final rows = [
    for (final row in inLog(find.byType(ListButton)).evaluate())
      (
        at: tester.getTopLeft(find.byElementPredicate((it) => it == row)).dy,
        words: (row.widget as ListButton).label ?? '',
      ),
  ]..sort((a, b) => a.at.compareTo(b.at));
  return [for (final row in rows) row.words];
}

/// Clicks, or taps, [finder] and waits out what that moves.
Future<void> pressOn(WidgetTester tester, Finder finder) async {
  await tester.tap(finder);
  await letPageSettle(tester);
}

/// Clicks, or taps, [words] in the log's line reading [line].
Future<void> pressInLine(WidgetTester tester, String line, String words) async {
  final at = wordsLinesIn(
    tester,
    descendant(of: logCode, matching: lineTextReading(line)),
    words,
  ).first.center;
  await tester.tapAt(at);
  await letPageSettle(tester);
}

/// Scrolls the log [by] logical px, down for more than none.
Future<void> scrollLog(WidgetTester tester, double by) async {
  final scroll = codeScrollIn(tester, logCode);
  scroll.jumpTo(
    math.min(math.max(0, scroll.pixels + by), scroll.maxScrollExtent),
  );
  await letPageSettle(tester);
}

/// The Find in the log's head, and what it says at its end.
Finder get logFind => find.byWidgetPredicate(
  (widget) => widget is FindField && widget.hint == CheckLogFind.hint,
);
String? logFindSays(WidgetTester tester) =>
    tester.widget<FindField>(logFind).says;

/// Whether what you type goes in the log's Find.
bool logFindHasKeys(WidgetTester tester) => tester
    .widget<EditableText>(
      descendant(of: logFind, matching: find.byType(EditableText)),
    )
    .focusNode
    .hasFocus;

/// Types [words] in the log's Find, and waits until it looked.
Future<void> findInLog(WidgetTester tester, String words) async {
  await tester.enterText(
    descendant(of: logFind, matching: find.byType(EditableText)),
    words,
  );
  await tester.pump(const Duration(milliseconds: 400));
  await letPageSettle(tester);
}

/// The button [label] in the log's head or foot.
Finder logButton(String label) => inLog(
  find.byWidgetPredicate(
    (widget) =>
        widget is IconButtonGhost && widget.label == label ||
        widget is Button && widget.label == label,
  ),
);

/// The lines of the file a path opened in place, by their words.
List<String> peekedLines(WidgetTester tester) => [
  for (final line in tester.widgetList<ReviewPeekLine>(
    descendant(
      of: find.byType(ReviewPeek),
      matching: find.byType(ReviewPeekLine),
    ),
  ))
    line.text,
];
