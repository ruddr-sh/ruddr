import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/check_log.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/model/review.dart';
import 'package:ruddr_flutter/src/model/review_tests.dart';

import 'pages.dart' show pagesTime;
import 'review_fixtures.dart';

/// A pull request as design page 155 draws its review (A788; review-list/p1 A),
/// every word of it made up: harbor's #5710, six files of 27 changes in two
/// commits, two threads that wait on you and one answered, and one of its 456
/// checks failed.
abstract final class KeysReview {
  static const url = 'https://github.com/harbor-dev/harbor/pull/5710';
  static const title = 'fix: Read a tide table with an hour missing';

  static const _first = '4a1f0c2000000000000000000000000000000000';
  static const _head = '9d20b7c000000000000000000000000000000000';

  static const entry = 'changelog.d/tide-table-gap.md';
  static const table = 'harbor_tides/lib/src/tide_table.dart';
  static const reader = 'harbor_tides/lib/src/tide_reader.dart';
  static const chart = 'harbor_tides/lib/src/tide_chart.dart';
  static const gapTest = 'harbor_tides/test/tide_gap_test.dart';
  static const readerTest = 'harbor_tides/test/tide_reader_test.dart';

  /// Its files, each with how many changes it has and the lines they add and
  /// remove, the reader's first change as the page draws it.
  static final files = [
    _file(entry, 1, added: 2, commit: _head),
    _file(table, 9, added: 41, removed: 6),
    _file(
      reader,
      5,
      added: 62,
      removed: 18,
      first: const ReviewChange(
        id: '$reader 1',
        oldStart: 9,
        oldCount: 5,
        newStart: 9,
        newCount: 8,
        commits: [_first],
        lines: [
          ReviewLine(
            kind: ReviewLineKind.context,
            oldLine: 9,
            newLine: 9,
            text: 'TideTable readTable(List<Row> rows) {',
          ),
          ReviewLine(
            kind: ReviewLineKind.context,
            oldLine: 10,
            newLine: 10,
            text: '  final readings = <DateTime, Reading>{};',
          ),
          ReviewLine(
            kind: ReviewLineKind.context,
            oldLine: 11,
            newLine: 11,
            text: '  for (final row in rows) {',
          ),
          ReviewLine(
            kind: ReviewLineKind.added,
            newLine: 12,
            text: '    if (row.level == null) continue;',
            commit: _first,
          ),
          ReviewLine(
            kind: ReviewLineKind.added,
            newLine: 13,
            text: '    readings[row.hour] = Reading(row.level!);',
            commit: _first,
          ),
          ReviewLine(
            kind: ReviewLineKind.context,
            oldLine: 12,
            newLine: 14,
            text: '  }',
          ),
          ReviewLine(
            kind: ReviewLineKind.context,
            oldLine: 13,
            newLine: 15,
            text: '  return TideTable(readings);',
          ),
          ReviewLine(
            kind: ReviewLineKind.context,
            oldLine: 14,
            newLine: 16,
            text: '}',
          ),
        ],
      ),
    ),
    _file(chart, 3, added: 38, removed: 12, commit: _head),
    _file(gapTest, 7, added: 63, commit: _head),
    _file(readerTest, 2, added: 12, removed: 12),
  ];

  /// The file at [path], of [changes] that together add [added] lines and remove
  /// [removed], written by [commit]; [first] in place of its first, when given.
  static ReviewFile _file(
    String path,
    int changes, {
    required int added,
    int removed = 0,
    String commit = _first,
    ReviewChange? first,
  }) {
    final counted = first == null ? changes : changes - 1;
    final adds =
        added - (first?.lines.where((line) => line.commit != null).length ?? 0);
    int partOf(int all, int at) =>
        all ~/ counted + (at < all % counted ? 1 : 0);
    var line = first == null ? 1 : 40;
    ReviewChange next(int at) {
      final start = line;
      line += partOf(adds, at) + 20;
      return ReviewChange(
        id: '$path ${changes - counted + at + 1}',
        oldStart: start,
        oldCount: partOf(removed, at),
        newStart: start,
        newCount: partOf(adds, at),
        commits: [commit],
        lines: [
          for (var n = 0; n < partOf(removed, at); n++)
            ReviewLine(
              kind: ReviewLineKind.removed,
              oldLine: start + n,
              text: 'the hour ${start + n} read as low tide',
              commit: commit,
            ),
          for (var n = 0; n < partOf(adds, at); n++)
            ReviewLine(
              kind: ReviewLineKind.added,
              newLine: start + n,
              text: 'the hour ${start + n} left empty',
              commit: commit,
            ),
        ],
      );
    }

    return ReviewFile(
      path: path,
      status: removed == 0 ? ReviewFileStatus.added : ReviewFileStatus.changed,
      changes: [?first, for (var at = 0; at < counted; at++) next(at)],
    );
  }

  static List<String> _changesOf(String commit) => [
    for (final file in files)
      for (final change in file.changes)
        if (change.commits.contains(commit)) change.id,
  ];

  static final commits = [
    _commit(_first, 'fix: Read a missing hour as none'),
    _commit(_head, 'fix: Leave a gap in the chart'),
  ];
  static ReviewCommit _commit(String sha, String subject) => ReviewCommit(
    sha: sha,
    subject: subject,
    author: 'you-there',
    at: DateTime(2026, 11, 6, sha == _first ? 13 : 14),
    files: [
      for (final file in files)
        if (file.changes.any((change) => change.commits.contains(sha)))
          file.path,
    ],
    changes: _changesOf(sha),
  );

  /// How it stands with every change of the files at [read] marked reviewed.
  static ReviewState stateOf({Set<String> read = const {}}) {
    final marked = <String>{
      for (final file in files)
        if (read.contains(file.path))
          for (final change in file.changes) change.id,
    };
    ReviewRow row(String key, List<String> changes) => ReviewRow(
      key: key,
      group: changes.every(marked.contains)
          ? ReviewGroup.reviewed
          : ReviewGroup.toReview,
      changes: changes.length,
      marked: changes.where(marked.contains).length,
    );
    return ReviewState(
      head: _head,
      seenHead: _head,
      marked: marked,
      files: [
        for (final file in files)
          row(file.path, [for (final change in file.changes) change.id]),
      ],
      commits: [
        for (final commit in commits) row(commit.sha, _changesOf(commit.sha)),
      ],
    );
  }

  /// Its conversation, and tvaldez's thread on its reader.
  static final github = ReviewGitHub(
    login: 'you-there',
    talk: [
      ReviewTalk(
        kind: ReviewTalkKind.description,
        who: 'you-there',
        at: DateTime(2026, 11, 6, 13),
        body:
            'A table with an hour missing read as low tide at that hour. It stays empty now, and the chart leaves a gap. Fixes #5702.',
      ),
      ReviewTalk(
        kind: ReviewTalkKind.push,
        who: 'you-there',
        at: DateTime(2026, 11, 6, 14),
        commits: const [_head],
      ),
      ReviewTalk(
        kind: ReviewTalkKind.review,
        who: 'tvaldez',
        at: DateTime(2026, 11, 6, 14, 5),
        body: 'Reads well. Two questions on the lines.',
        state: ReviewTalkState.commented,
        threads: const [501],
      ),
      ReviewTalk(
        kind: ReviewTalkKind.comment,
        who: 'mira-k',
        at: DateTime(2026, 11, 6, 14, 10),
        body:
            'The chart reads right on my side, a gap where the hour is missing.',
      ),
    ],
    threads: [
      ReviewGitHubThread(
        id: 501,
        path: reader,
        line: 12,
        side: CodeSide.head,
        commit: _head,
        comments: [
          ReviewGitHubComment(
            id: 501,
            who: 'tvaldez',
            at: DateTime(2026, 11, 6, 14, 5),
            body: 'Would a null hour reach the older readers too?',
          ),
        ],
      ),
    ],
  );

  static PageEntry _said(
    PageEntryKind kind,
    String id,
    String note,
    int minute,
    String words, {
    String? path,
  }) => PageEntry(
    kind: kind,
    at: DateTime(2026, 11, 6, 14, minute),
    id: id,
    note: note,
    words: words,
    path: path,
    text: path == null ? null : '    return reading?.level;',
    address: path == null ? null : _head,
  );

  /// Your two notes on its lines, their agent's replies, and your last word on
  /// the chart's.
  static final thread = [
    _said(
      PageEntryKind.note,
      'n1',
      'n1',
      0,
      'Does the phone keep its own copy?',
      path: '$table:43',
    ),
    _said(
      PageEntryKind.reply,
      'n2',
      'n1',
      2,
      'No. Both read this one, so the gap shows on the phone too.',
    ),
    _said(
      PageEntryKind.note,
      'n3',
      'n3',
      3,
      'How wide is the gap?',
      path: '$chart:71',
    ),
    _said(PageEntryKind.reply, 'n4', 'n3', 4, 'As wide as the hour missing.'),
    _said(
      PageEntryKind.write,
      'n5',
      'n3',
      6,
      'Good. Leave the gap as wide as the hour.',
    ),
  ];

  static ReviewChecksRow _check(
    String id,
    String name,
    ReviewChecksState state,
    Duration took,
  ) => ReviewChecksRow(
    id: id,
    name: name,
    state: state,
    startedAt: pagesTime.subtract(const Duration(minutes: 20)),
    endedAt: pagesTime.subtract(const Duration(minutes: 20)).add(took),
    url: 'https://github.com/harbor-dev/harbor/actions/runs/9/$id',
    step: state == ReviewChecksState.failed ? _testStep : null,
  );

  static const _testStep = 'Run integration tests against embedded PG';

  static final failed = _check(
    'job/1',
    'Integration tests (embedded PG, tide_server (tagged), ubuntu-latest)',
    ReviewChecksState.failed,
    const Duration(minutes: 10, seconds: 54),
  );
  static final checks = ReviewChecks(
    head: _head,
    checks: 456,
    failedChecks: 1,
    failingCheck: failed.name,
    rows: [
      failed,
      for (var n = 1; n <= 451; n++)
        _check(
          'unit/$n',
          'Unit tests ($n of 451)',
          ReviewChecksState.passed,
          const Duration(minutes: 1),
        ),
      for (var n = 1; n <= 4; n++)
        _check(
          'deploy/$n',
          'Deploy a preview ($n of 4)',
          ReviewChecksState.skipped,
          Duration.zero,
        ),
    ],
  );

  /// The last lines of the failed one's log, from its 977th, whose first 976
  /// say how the stations' tables came in.
  static const _lastLines = [
    'Applied 14 migrations.',
    '',
    '\x1b[32m+15\x1b[0m \x1b[31m-1\x1b[0m: test/integration/tide_gap_test.dart: [a table with an hour missing] keeps the gap \x1b[31m[E]\x1b[0m',
    '  Expected: null',
    '    Actual: <0.0>',
    '',
    '  package:matcher                             expect',
    '  test/integration/tide_gap_test.dart 41:7   main.<fn>.<fn>',
    '',
    "To run this test again: dart test test/integration/tide_gap_test.dart -p vm --plain-name '[a table with an hour missing] keeps the gap'",
    '',
    '09:06:34 station atlas: the table came in 214 ms',
    '09:06:35 station tide: waits for the lock of atlas',
    '09:06:35 station tide: the table came in 96 ms',
    '',
    '\x1b[32m+44\x1b[0m \x1b[31m-1\x1b[0m: Some tests failed.',
    '',
    'Failing tests:',
    '  test/integration/tide_gap_test.dart: [a table with an hour missing] keeps the gap',
    '',
    'Consider enabling the flag chain-stack-traces to receive more detailed exceptions.',
    "For example, 'dart test --chain-stack-traces'.",
  ];
  static final log = [
    for (var n = 1; n < 977; n++)
      CheckLogLine('09:0${n ~/ 200}:17 station atlas: table $n came in 175 ms'),
    for (final line in _lastLines) CheckLogLine(line),
    const CheckLogLine(
      'Process completed with exit code 1.',
      mark: CheckLineMark.error,
    ),
  ];

  static CheckStep _step(
    int number,
    String name,
    int seconds,
    int? firstLine,
    int? lastLine, {
    ReviewChecksState state = ReviewChecksState.passed,
  }) => CheckStep(
    number: number,
    name: name,
    state: state,
    startedAt: pagesTime.subtract(const Duration(minutes: 20)),
    endedAt: pagesTime
        .subtract(const Duration(minutes: 20))
        .add(Duration(seconds: seconds)),
    firstLine: firstLine,
    lastLine: lastLine,
  );
  static final read = CheckRead(
    id: failed.id,
    commit: _head,
    steps: [
      _step(1, 'Set up job', 1, 1, 40),
      _step(2, 'Check out the code', 2, 41, 80),
      _step(3, 'Set up Dart 3.14.1', 9, 81, 120),
      _step(4, 'Fetch embedded PG', 6, 121, 160),
      _step(5, 'Resolve dependencies', 14, 161, 200),
      _step(6, 'Start Redis', 10, 201, 240),
      _step(7, _testStep, 611, 241, 999, state: ReviewChecksState.failed),
      const CheckStep(
        number: 8,
        name: 'Save the cache',
        state: ReviewChecksState.passed,
      ),
      const CheckStep(
        number: 9,
        name: 'Stop Redis',
        state: ReviewChecksState.passed,
      ),
      _step(10, 'Clean up', 1, null, null),
    ],
    log: const CheckLog(state: CheckLogState.kept, firstLine: 1, lastLine: 999),
    onBase: CheckOnBase.passed,
  );

  /// Its nine new tests, in two files.
  static const tests = ReviewTests(
    head: _head,
    files: [
      ReviewTestFile(path: gapTest, added: 7),
      ReviewTestFile(path: readerTest, added: 2),
    ],
  );

  /// Its review, each change of the files at [read] marked reviewed.
  static Review reviewOf({Set<String> read = const {}}) => Review(
    page: ReviewPage.id,
    source: ReviewSource.pr,
    url: url,
    title: title,
    github: github,
    branch: 'tide-gap',
    baseBranch: 'main',
    base: ReviewPage.base,
    head: _head,
    files: files,
    commits: commits,
    state: stateOf(read: read),
  ).withChecks(checks);

  static FakeBackend backend({Set<String> read = const {}}) =>
      ReviewPage.backend(
          review: reviewOf(read: read),
          view: ReviewPage.viewOf(thread),
        )
        ..reviewTestsGiven[ReviewPage.id] = tests
        ..setCheck(KeysReview.read, lines: log);
}
