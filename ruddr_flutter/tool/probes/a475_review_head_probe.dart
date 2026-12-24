// A475's app probe: what the app's one thread spends on a new head in a
// review of 45, 1,394 and 5,793 files (docs/probes/s606-review-of-any-size.md,
// the app's half), told whole and told by what moved (S665): a commit of one
// file, and one that adds a file. It times decoding the event off the wire,
// making the review of it, and, in the app with the review given the window,
// a file open and its list on Files, the frames that show it, in this debug
// build. The reviews are A462's, made up at those sizes: times and sizes
// only.
//
//   flutter test tool/probes/a475_review_head_probe.dart
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/server_backend.dart';
import 'package:ruddr_flutter/src/shell/review_list.dart' show ReviewInReview;

import '../../test/support/app.dart';
import '../../test/support/fake_api.dart';
import '../../test/support/fonts.dart';
import '../../test/support/heard.dart';
import '../../test/support/review_fixtures.dart';
import '../../test/support/reviews.dart';
import '../../test/support/told_moves.dart' show ReviewOverServer;
import 'a462_review_move_probe.dart' as a462;

const heads = 7;

String _headOf(int n) => 'd$n'.padRight(40, '0');

/// What each head's commit does: writes in a file, or adds one.
enum Commit { ofOneFile, addingOne }

/// A review of [size] after so many commits, each [commit]'s.
class Heads {
  Heads(this.size, this.commit)
    : view = a462
          .viewOf(size)
          .copyWith(folders: [_folderAt(_headOf(0))], head: _headOf(0)),
      state = a462.stateOf(size, {}).copyWith(head: _headOf(0));

  final a462.Size3 size;
  final Commit commit;
  wire.ReviewView view;
  wire.ReviewState state;
  var _n = 0;

  static wire.ReviewFolderView _folderAt(String head) => wire.ReviewFolderView(
    key: '',
    name: 'atlas',
    branch: 'atlas-moves',
    baseBranch: 'main',
    base: ReviewPage.base,
    head: head,
    started: true,
    path: '/work/atlas',
  );

  wire.ReviewEvent get snapshot => wire.ReviewEvent(
    kind: wire.ReviewEventKind.snapshot,
    view: view,
    state: state,
  );

  /// The next commit's head, told whole and by what moved.
  ({wire.ReviewEvent whole, wire.ReviewEvent moved}) next() {
    final n = ++_n;
    final head = _headOf(n);
    // In sight in the list, beside the one that's open.
    final at = n + 2;
    final was = view.files[at];
    final adds = commit == Commit.addingOne;
    final file = adds
        ? was.copyWith(
            path: was.path.replaceFirst('.dart', '_and.dart'),
            status: wire.ReviewFileStatus.added,
            changes: [
              was.changes.first.copyWith(
                id: 'new$n'.padLeft(40, '0'),
                commits: [head],
              ),
            ],
          )
        : was.copyWith(
            changes: [
              was.changes.first.copyWith(
                id: 'new$n'.padLeft(40, '0'),
                added: 3,
                newCount: 3,
                commits: [...was.changes.first.commits, head],
              ),
              ...was.changes.skip(1),
            ],
          );
    final place = adds ? at + 1 : at;
    final written = wire.ReviewCommit(
      sha: head,
      subject: 'fix: Atlas moves on, $n',
      author: 'atlas',
      at: DateTime.utc(2026, 12, 2).add(Duration(minutes: n)),
      files: [file.path],
    );
    final row = wire.ReviewRow(
      key: file.path,
      group: wire.ReviewGroup.toReview,
      changes: file.changes.length,
      marked: 0,
    );
    final commitRow = wire.ReviewRow(
      key: head,
      group: wire.ReviewGroup.toReview,
    );
    final since = [...state.since, head];
    final folders = [_folderAt(head)];
    view = view.copyWith(
      head: head,
      folders: folders,
      files: [...view.files.take(place), file, ...view.files.skip(at + 1)],
      commits: [...view.commits, written],
    );
    state = state.copyWith(
      head: head,
      since: since,
      files: [...state.files.take(place), row, ...state.files.skip(at + 1)],
      commits: [...state.commits, commitRow],
    );
    return (
      whole: wire.ReviewEvent(
        kind: wire.ReviewEventKind.head,
        view: view,
        state: state,
      ),
      moved: wire.ReviewEvent(
        kind: wire.ReviewEventKind.headMoved,
        viewMove: wire.ReviewViewMove(
          pageId: view.pageId,
          source: view.source,
          branch: view.branch,
          baseBranch: view.baseBranch,
          base: view.base,
          head: head,
          files: [file],
          filesAt: [place],
          filesGone: [],
          commits: [written],
          commitsAt: [view.commits.length - 1],
          commitsGone: [],
          folders: folders,
        ),
        move: wire.ReviewStateMove(
          pageId: view.pageId,
          head: head,
          seenHead: state.seenHead,
          marked: [],
          unmarked: [],
          parts: [],
          partsGone: [],
          files: [row],
          commits: [commitRow],
          since: since,
        ),
      ),
    );
  }

  /// The lines of its file at [path], as the server reads them at its head.
  wire.ReviewChanges changesOf(String path) {
    final file = view.files.firstWhere((file) => file.path == path);
    return wire.ReviewChanges(
      base: view.base,
      head: view.head,
      path: path,
      changes: [
        for (final change in file.changes)
          change.copyWith(
            lines: [
              wire.ReviewLine(
                kind: wire.ReviewLineKind.removed,
                oldLine: change.oldStart,
                text: 'final atlas = keep(${change.oldStart});',
              ),
              for (var line = 0; line < change.newCount; line++)
                wire.ReviewLine(
                  kind: wire.ReviewLineKind.added,
                  newLine: change.newStart + line,
                  text: 'final atlas$line = move(${change.newStart});',
                ),
            ],
          ),
      ],
    );
  }
}

void say(String line) {
  // ignore: avoid_print
  print('A475 app $line');
}

double _median(List<int> took) => (took..sort())[took.length ~/ 2] / 1000;

/// Each head's decoding and the review made of it, with no window, told
/// [whole] or by what moved.
Future<void> timeRead(String name, Heads review, {required bool whole}) async {
  final api = FakeApi();
  final reviews = Heard(ServerBackend(api).watchReview(ReviewPage.id));
  await pumpEventQueue();
  final stream = api.reviewStreams[ReviewPage.id.value]!.last
    ..add(review.snapshot);
  await reviews.next;
  final decode = <int>[];
  final make = <int>[];
  var kb = 0.0;
  for (var n = 0; n < heads; n++) {
    final told = review.next();
    final sent = jsonEncode(whole ? told.whole : told.moved);
    kb = utf8.encode(sent).length / 1024;
    final watch = Stopwatch()..start();
    final event = wire.ReviewEvent.fromJson(
      jsonDecode(sent) as Map<String, dynamic>,
    );
    decode.add(watch.elapsedMicroseconds);
    final next = reviews.next;
    watch.reset();
    stream.add(event);
    final read = await next;
    make.add(watch.elapsedMicroseconds);
    expect(read.head, review.view.head);
  }
  say(
    '$name files=${review.size.files} kb=${kb.toStringAsFixed(1)} '
    'decode=${_median(decode)}ms make=${_median(make)}ms',
  );
}

/// Each head's frames in the app, from its arrival, the review given the
/// window with its first file open, its lines read.
Future<void> timeShown(
  WidgetTester tester,
  String name,
  Heads review, {
  required bool whole,
}) async {
  final api = FakeApi();
  void readsLines() {
    for (final file in review.view.files.take(12)) {
      api.reviewChangesOf[(ReviewPage.id.value, file.path)] = review.changesOf(
        file.path,
      );
    }
  }

  readsLines();
  await startWithReview(tester, ReviewOverServer(ServerBackend(api)));
  await openReviewExpanded(tester);
  final stream = api.reviewStreams[ReviewPage.id.value]!.last
    ..add(review.snapshot);
  await deliver(tester);
  await tester.pump(const Duration(seconds: 1));
  await tester.pump(const Duration(seconds: 1));
  final took = <int>[];
  for (var n = 0; n < heads; n++) {
    final told = review.next();
    readsLines();
    final watch = Stopwatch()..start();
    stream.add(whole ? told.whole : told.moved);
    await deliver(tester);
    took.add(watch.elapsedMicroseconds);
    final shown = tester.widget<ReviewInReview>(
      inReviewList(find.byType(ReviewInReview)),
    );
    expect(
      (shown.files, shown.added),
      (
        review.view.files.length,
        review.view.files.fold<int>(
          0,
          (all, file) =>
              all + file.changes.fold(0, (all, change) => all + change.added),
        ),
      ),
    );
    // What it glides is over before the next.
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
  }
  say('$name files=${review.size.files} shown=${_median(took)}ms');
}

void main() {
  setUpAll(loadAppFonts);

  test('times reading a head told whole at each size', () async {
    await timeRead('warm-up', Heads(a462.small, .ofOneFile), whole: true);
    await timeRead('whole', Heads(a462.small, .ofOneFile), whole: true);
    await timeRead('whole', Heads(a462.branch, .ofOneFile), whole: true);
    await timeRead('whole', Heads(a462.repository, .ofOneFile), whole: true);
  });

  test('times reading a head told by what moved at each size', () async {
    await timeRead('warm-up', Heads(a462.small, .ofOneFile), whole: false);
    await timeRead('moved', Heads(a462.small, .ofOneFile), whole: false);
    await timeRead('moved', Heads(a462.branch, .ofOneFile), whole: false);
    await timeRead('moved', Heads(a462.repository, .ofOneFile), whole: false);
  });

  for (final (told, whole) in [('whole', true), ('moved', false)]) {
    testWidgets('warms the app up, $told', (tester) async {
      final review = Heads(a462.small, .ofOneFile);
      await timeShown(tester, 'warm-up $told', review, whole: whole);
    });

    for (final size in [a462.small, a462.branch, a462.repository]) {
      testWidgets('times showing a commit of one file, ${size.files} $told', (
        tester,
      ) async {
        final review = Heads(size, .ofOneFile);
        await timeShown(tester, 'of one $told', review, whole: whole);
      });

      testWidgets('times showing a commit adding one, ${size.files} $told', (
        tester,
      ) async {
        final review = Heads(size, .addingOne);
        await timeShown(tester, 'adding one $told', review, whole: whole);
      });
    }
  }
}
