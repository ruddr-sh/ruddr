// A462's app probe: what the app's one thread spends on a mark in a review
// of 45, 1,394 and 5,793 files (docs/probes/s606-review-of-any-size.md, the
// app's half), its state told whole and told by its move (S626). It times
// decoding the event off the wire, making the review of it, and, in the app
// with the review given the window, its list on Files, the frames that show
// it, in this debug build; and the frames of a file's lines as they come, as
// each file you go to next reads them. The reviews are made up at those
// sizes: times and sizes only.
//
//   flutter test tool/probes/a462_review_move_probe.dart
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/server_backend.dart';
import 'package:ruddr_flutter/src/shell/review_list.dart' show ReviewProgress;

import '../../test/support/app.dart';
import '../../test/support/fake_api.dart';
import '../../test/support/fonts.dart';
import '../../test/support/heard.dart';
import '../../test/support/review_fixtures.dart';
import '../../test/support/reviews.dart';
import '../../test/support/told_moves.dart' show ReviewOverServer;

/// A review's size: its files, each of so many changes, in its commits.
typedef Size3 = ({int files, int changes, int commits});

const small = (files: 45, changes: 4, commits: 9);
const branch = (files: 1394, changes: 3, commits: 220);
const repository = (files: 5793, changes: 1, commits: 1);

const _head = 'c2c2c2c2c2c2c2c2c2c2c2c2c2c2c2c2c2c2c2c2';

String _pathOf(int n) =>
    'atlas_server/lib/src/part_${'${n ~/ 25}'.padLeft(3, '0')}/'
    'piece_of_atlas_${'$n'.padLeft(5, '0')}.dart';
String _shaOf(int n) => '$n'.padLeft(40, 'a');
String _idOf(int file, int change) => '$file-$change'.padLeft(40, '0');

List<String> _changesOf(Size3 size, int file) => [
  for (var n = 0; n < size.changes; n++) _idOf(file, n),
];

/// The files commit [n] of [size]'s wrote.
Iterable<int> _filesOf(Size3 size, int n) sync* {
  for (var at = n; at < size.files; at += size.commits) {
    yield at;
  }
}

wire.ReviewView viewOf(Size3 size) => wire.ReviewView(
  pageId: ReviewPage.id.value,
  source: wire.ReviewSource.branch,
  branch: 'atlas-moves',
  baseBranch: 'main',
  base: ReviewPage.base,
  head: _head,
  files: [
    for (var n = 0; n < size.files; n++)
      wire.ReviewFile(
        path: _pathOf(n),
        status: wire.ReviewFileStatus.changed,
        generated: false,
        binary: false,
        changes: [
          for (final (at, id) in _changesOf(size, n).indexed)
            wire.ReviewChange(
              id: id,
              oldStart: at * 40 + 1,
              oldCount: 1,
              newStart: at * 40 + 1,
              newCount: 2,
              added: 2,
              removed: 1,
              commits: [_shaOf(n % size.commits)],
              lines: [],
            ),
        ],
      ),
  ],
  commits: [
    for (var n = 0; n < size.commits; n++)
      wire.ReviewCommit(
        sha: _shaOf(n),
        subject: 'feat: Atlas moves, part $n',
        author: 'atlas',
        at: DateTime.utc(2026, 12, 1).add(Duration(minutes: n)),
        files: [for (final file in _filesOf(size, n)) _pathOf(file)],
        changes: [
          for (final file in _filesOf(size, n)) ..._changesOf(size, file),
        ],
      ),
  ],
);

/// Where it stands with each change of [marked] files marked.
wire.ReviewState stateOf(Size3 size, Set<int> marked) => wire.ReviewState(
  pageId: ReviewPage.id.value,
  head: _head,
  seenHead: _head,
  marked: [for (final file in marked) ..._changesOf(size, file)],
  parts: [],
  since: [],
  files: [for (var n = 0; n < size.files; n++) fileRowOf(size, n, marked)],
  commits: [
    for (var n = 0; n < size.commits; n++) commitRowOf(size, n, marked),
  ],
  changed: [],
  lines: [],
  resolvedBases: [],
);

wire.ReviewRow _row(String key, int changes, int marked) => wire.ReviewRow(
  key: key,
  group: changes == marked
      ? wire.ReviewGroup.reviewed
      : wire.ReviewGroup.toReview,
  changes: changes,
  marked: marked,
);

wire.ReviewRow fileRowOf(Size3 size, int n, Set<int> marked) =>
    _row(_pathOf(n), size.changes, marked.contains(n) ? size.changes : 0);

wire.ReviewRow commitRowOf(Size3 size, int n, Set<int> marked) {
  final files = _filesOf(size, n);
  return _row(
    _shaOf(n),
    files.length * size.changes,
    files.where(marked.contains).length * size.changes,
  );
}

/// [size]'s server, each file's lines read as it shows.
FakeApi _apiOf(Size3 size) => FakeApi()
  ..reviewChangesOf.addAll({
    for (final file in viewOf(size).files)
      (ReviewPage.id.value, file.path): wire.ReviewChanges(
        base: ReviewPage.base,
        head: _head,
        path: file.path,
        changes: [
          for (final change in file.changes)
            change.copyWith(
              lines: [
                for (var line = 0; line < change.newCount; line++)
                  wire.ReviewLine(
                    kind: wire.ReviewLineKind.added,
                    newLine: change.newStart + line,
                    text: 'final atlas$line = moves($line);',
                  ),
              ],
            ),
        ],
      ),
  });

void say(String line) {
  // ignore: avoid_print
  print('A462 app $line');
}

double _median(List<int> took) => (took..sort())[took.length ~/ 2] / 1000;

/// The events that mark file [n], those before it marked, as each app gets
/// them: the state whole.
wire.ReviewEvent wholeOf(Size3 size, int n) => wire.ReviewEvent(
  kind: wire.ReviewEventKind.state,
  state: stateOf(size, {for (var file = 0; file <= n; file++) file}),
);

/// The same mark, as an app that reads moves gets it.
wire.ReviewEvent movedOf(Size3 size, int n) => wire.ReviewEvent(
  kind: wire.ReviewEventKind.moved,
  move: wire.ReviewStateMove(
    pageId: ReviewPage.id.value,
    head: _head,
    seenHead: _head,
    marked: _changesOf(size, n),
    unmarked: [],
    parts: [],
    partsGone: [],
    files: [
      fileRowOf(size, n, {n}),
    ],
    commits: [
      commitRowOf(size, n % size.commits, {
        for (var file = 0; file <= n; file++) file,
      }),
    ],
  ),
);

/// The event that brings file [n] under Waiting on you, those before it
/// there, as its agent's answer to your note does: the state whole.
wire.ReviewEvent answeredWholeOf(Size3 size, int n) {
  final state = stateOf(size, {});
  return wire.ReviewEvent(
    kind: wire.ReviewEventKind.state,
    state: state.copyWith(
      files: [
        for (final (at, row) in state.files.indexed)
          at <= n ? _answered(size, at) : row,
      ],
    ),
  );
}

/// The same answer, as an app that reads moves gets it.
wire.ReviewEvent answeredOf(Size3 size, int n) {
  final marked = movedOf(size, n);
  return marked.copyWith(
    move: marked.move!.copyWith(
      marked: [],
      files: [_answered(size, n)],
      commits: [],
    ),
  );
}

wire.ReviewRow _answered(Size3 size, int n) => wire.ReviewRow(
  key: _pathOf(n),
  group: wire.ReviewGroup.waitingOnYou,
  changes: size.changes,
  marked: 0,
);

const marks = 7;

/// Each mark's decoding and the review made of it, with no window, each
/// the median of [marks].
Future<void> timeRead(
  String name,
  Size3 size,
  wire.ReviewEvent Function(Size3 size, int n) eventOf,
) async {
  final api = FakeApi();
  final reviews = Heard(ServerBackend(api).watchReview(ReviewPage.id));
  await pumpEventQueue();
  final stream = api.reviewStreams[ReviewPage.id.value]!.last
    ..add(
      wire.ReviewEvent(
        kind: wire.ReviewEventKind.snapshot,
        view: viewOf(size),
        state: stateOf(size, {}),
      ),
    );
  await reviews.next;
  final decode = <int>[];
  final make = <int>[];
  var kb = 0.0;
  for (var n = 0; n < marks; n++) {
    final sent = jsonEncode(eventOf(size, n));
    kb = utf8.encode(sent).length / 1024;
    final watch = Stopwatch()..start();
    final event = wire.ReviewEvent.fromJson(
      jsonDecode(sent) as Map<String, dynamic>,
    );
    decode.add(watch.elapsedMicroseconds);
    final next = reviews.next;
    watch.reset();
    stream.add(event);
    final review = await next;
    make.add(watch.elapsedMicroseconds);
    expect(review.state.marked.length, (n + 1) * size.changes);
  }
  say(
    '$name files=${size.files} kb=${kb.toStringAsFixed(1)} '
    'decode=${_median(decode)}ms make=${_median(make)}ms',
  );
}

/// Each event's frames in the app, from its arrival, the review given the
/// window: the median of [marks]; each takes [takes] changes off what's left.
Future<void> timeShown(
  WidgetTester tester,
  String name,
  Size3 size,
  wire.ReviewEvent Function(Size3 size, int n) eventOf, {
  required int takes,
}) async {
  final api = _apiOf(size);
  await startWithReview(tester, ReviewOverServer(ServerBackend(api)));
  await openReviewExpanded(tester);
  final stream = api.reviewStreams[ReviewPage.id.value]!.last
    ..add(
      wire.ReviewEvent(
        kind: wire.ReviewEventKind.snapshot,
        view: viewOf(size),
        state: stateOf(size, {}),
      ),
    );
  await deliver(tester);
  await tester.pump(const Duration(seconds: 1));
  await tester.pump(const Duration(seconds: 1));
  final left = inReviewList(find.byType(ReviewProgress));
  int leftNow() => tester.widget<ReviewProgress>(left).left;
  expect(leftNow(), size.files * size.changes);
  final took = <int>[];
  for (var n = 0; n < marks; n++) {
    final event = eventOf(size, n);
    final watch = Stopwatch()..start();
    stream.add(event);
    await deliver(tester);
    took.add(watch.elapsedMicroseconds);
    expect(leftNow(), size.files * size.changes - (n + 1) * takes);
    // What it glides is over before the next.
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
  }
  say('$name files=${size.files} shown=${_median(took)}ms');
}

/// The frames of a file's lines as they come, the review given the window:
/// the median of [marks], each of a file not read before.
Future<void> timeLines(WidgetTester tester, String name, Size3 size) async {
  final api = _apiOf(size);
  final server = ServerBackend(api);
  await startWithReview(tester, ReviewOverServer(server));
  await openReviewExpanded(tester);
  api.reviewStreams[ReviewPage.id.value]!.last.add(
    wire.ReviewEvent(
      kind: wire.ReviewEventKind.snapshot,
      view: viewOf(size),
      state: stateOf(size, {}),
    ),
  );
  await deliver(tester);
  await tester.pump(const Duration(seconds: 1));
  await tester.pump(const Duration(seconds: 1));
  final took = <int>[];
  for (var n = 0; n < marks; n++) {
    final path = _pathOf(size.files - 1 - n);
    final watch = Stopwatch()..start();
    server.showReviewFile(ReviewPage.id, path);
    await deliver(tester);
    took.add(watch.elapsedMicroseconds);
    expect(
      api.calls.where((call) => call.first == 'reviewChanges').last.last,
      path,
    );
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
  }
  say('$name files=${size.files} shown=${_median(took)}ms');
}

void main() {
  setUpAll(loadAppFonts);

  test('times reading a mark at each size, its state whole', () async {
    await timeRead('warm-up', small, wholeOf);
    await timeRead('whole', small, wholeOf);
    await timeRead('whole', branch, wholeOf);
    await timeRead('whole', repository, wholeOf);
  });

  test('times reading a mark at each size, told by its move', () async {
    await timeRead('warm-up', small, movedOf);
    await timeRead('moved', small, movedOf);
    await timeRead('moved', branch, movedOf);
    await timeRead('moved', repository, movedOf);
  });

  testWidgets('warms the app up', (tester) async {
    await timeShown(tester, 'warm-up', small, wholeOf, takes: small.changes);
  });

  testWidgets('times showing a mark of 45 files, its state whole', (
    tester,
  ) async {
    await timeShown(tester, 'whole', small, wholeOf, takes: small.changes);
  });

  testWidgets('times showing a mark of 1,394 files, its state whole', (
    tester,
  ) async {
    await timeShown(tester, 'whole', branch, wholeOf, takes: branch.changes);
  });

  testWidgets('times showing a mark of 5,793 files, its state whole', (
    tester,
  ) async {
    await timeShown(
      tester,
      'whole',
      repository,
      wholeOf,
      takes: repository.changes,
    );
  });

  testWidgets('times showing a mark of 45 files, told by its move', (
    tester,
  ) async {
    await timeShown(tester, 'moved', small, movedOf, takes: small.changes);
  });

  testWidgets('times showing a mark of 1,394 files, told by its move', (
    tester,
  ) async {
    await timeShown(tester, 'moved', branch, movedOf, takes: branch.changes);
  });

  testWidgets('times showing a mark of 5,793 files, told by its move', (
    tester,
  ) async {
    await timeShown(
      tester,
      'moved',
      repository,
      movedOf,
      takes: repository.changes,
    );
  });

  testWidgets('times showing an answer in 45 files, its state whole', (
    tester,
  ) async {
    await timeShown(tester, 'answer whole', small, answeredWholeOf, takes: 0);
  });

  testWidgets('times showing an answer in 1,394 files, its state whole', (
    tester,
  ) async {
    await timeShown(tester, 'answer whole', branch, answeredWholeOf, takes: 0);
  });

  testWidgets('times showing an answer in 5,793 files, its state whole', (
    tester,
  ) async {
    await timeShown(
      tester,
      'answer whole',
      repository,
      answeredWholeOf,
      takes: 0,
    );
  });

  testWidgets('times showing an answer in 45 files, told by its move', (
    tester,
  ) async {
    await timeShown(tester, 'answer moved', small, answeredOf, takes: 0);
  });

  testWidgets('times showing an answer in 1,394 files, told by its move', (
    tester,
  ) async {
    await timeShown(tester, 'answer moved', branch, answeredOf, takes: 0);
  });

  testWidgets('times showing an answer in 5,793 files, told by its move', (
    tester,
  ) async {
    await timeShown(tester, 'answer moved', repository, answeredOf, takes: 0);
  });

  testWidgets("times showing a file's lines as they come, of 45 files", (
    tester,
  ) async {
    await timeLines(tester, 'lines', small);
  });

  testWidgets("times showing a file's lines as they come, of 1,394 files", (
    tester,
  ) async {
    await timeLines(tester, 'lines', branch);
  });

  testWidgets("times showing a file's lines as they come, of 5,793 files", (
    tester,
  ) async {
    await timeLines(tester, 'lines', repository);
  });
}
