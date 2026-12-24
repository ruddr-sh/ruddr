import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/backend.dart' show Backend;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/model/review.dart';
import 'package:ruddr_flutter/src/model/review_tests.dart';

import 'fixtures.dart' show Projects;
import 'review_fixtures.dart' show ReviewPage;

/// A review as the server tells its state (A462; S626), whole or by what
/// moved: `lib/picker.dart`'s changes c1 and c2, `lib/menu.dart`'s m1 and
/// `test/picker_test.dart`'s t1, two lines of two tests, in two commits; its
/// state, [stateOf], with nothing marked but what a scenario says.
abstract final class ToldReview {
  static const picker = 'lib/picker.dart';
  static const menu = 'lib/menu.dart';
  static const pickerTest = 'test/picker_test.dart';
  static const base = ReviewPage.base;
  static const first = ReviewPage.first;
  static const second = ReviewPage.second;

  /// t1's first line and its second, each a test's own.
  static const picksPart = 't1@1-1';
  static const keepsPart = 't1@2-2';

  static wire.ReviewFile _file(
    String path,
    Map<String, List<String>> changes,
  ) => wire.ReviewFile(
    path: path,
    status: wire.ReviewFileStatus.changed,
    generated: false,
    binary: false,
    changes: [
      for (final (at, MapEntry(key: id, value: lines))
          in changes.entries.indexed)
        wire.ReviewChange(
          id: id,
          oldStart: at * 100,
          oldCount: 0,
          newStart: at * 100 + 1,
          newCount: lines.length,
          added: lines.length,
          commits: [first],
          lines: [
            for (final (line, text) in lines.indexed)
              wire.ReviewLine(
                kind: wire.ReviewLineKind.added,
                newLine: at * 100 + 1 + line,
                text: text,
                commit: first,
              ),
          ],
        ),
    ],
  );

  /// The review as it opens, where [state] says, else with nothing moved.
  static wire.ReviewEvent snapshot([wire.ReviewState? state]) =>
      wire.ReviewEvent(
        kind: wire.ReviewEventKind.snapshot,
        view: wire.ReviewView(
          pageId: ReviewPage.id.value,
          source: wire.ReviewSource.branch,
          branch: 'picker',
          baseBranch: 'main',
          base: base,
          head: second,
          files: [
            _file(picker, {
              'c1': ['final picked = models.first;'],
              'c2': ['keep(picked);'],
            }),
            _file(menu, {
              'm1': ['final open = false;'],
            }),
            _file(pickerTest, {
              't1': ["test('picks', picks);", "test('keeps', keeps);"],
            }),
          ],
          commits: [
            wire.ReviewCommit(
              sha: first,
              subject: 'feat: Pick a model by its name',
              author: 'app-implementer',
              at: DateTime.utc(2026, 11, 6, 13),
              files: [picker, menu],
              changes: ['c1', 'm1'],
            ),
            wire.ReviewCommit(
              sha: second,
              subject: 'fix: Keep the picked model',
              author: 'app-implementer',
              at: DateTime.utc(2026, 11, 6, 14),
              files: [picker, pickerTest],
            ),
          ],
        ),
        state: state ?? stateOf(),
      );

  /// The review as it opens, its files' lines not read yet, as the server
  /// sends them (S224).
  static wire.ReviewEvent bare() {
    final told = snapshot();
    return told.copyWith(
      view: told.view!.copyWith(
        files: [
          for (final file in told.view!.files)
            file.copyWith(
              changes: [
                for (final change in file.changes) change.copyWith(lines: []),
              ],
            ),
        ],
      ),
    );
  }

  /// The lines of its file at [path], as the server reads them once it shows.
  static wire.ReviewChanges linesOf(String path) => wire.ReviewChanges(
    base: base,
    head: second,
    path: path,
    changes: snapshot().view!.files
        .singleWhere((file) => file.path == path)
        .changes,
  );

  /// A row of the state's, as `(lib/picker.dart, toReview, 1 of 2 marked)`.
  static wire.ReviewRow row(
    String key,
    wire.ReviewGroup group, {
    int? marked,
    int? of,
  }) => wire.ReviewRow(key: key, group: group, changes: of, marked: marked);

  /// Where it stands, whole: each row as given, else to review with none of
  /// its changes marked, the second commit's lens not read yet.
  static wire.ReviewState stateOf({
    String? seenHead,
    DateTime? seenAt,
    List<wire.ReviewSeen> seen = const [],
    List<String> marked = const [],
    List<String> parts = const [],
    List<String> since = const [second],
    List<wire.ReviewNoteLines> lines = const [],
    List<wire.ReviewRow> rows = const [],
    String? ask,
  }) {
    final given = {for (final row in rows) row.key: row};
    wire.ReviewRow rowOf(String key, int? of) =>
        given[key] ??
        row(
          key,
          wire.ReviewGroup.toReview,
          marked: of == null ? null : 0,
          of: of,
        );
    return wire.ReviewState(
      pageId: ReviewPage.id.value,
      head: second,
      seenHead: seenHead,
      seenAt: seenAt,
      seen: seen,
      marked: marked,
      parts: parts,
      since: since,
      files: [rowOf(picker, 2), rowOf(menu, 1), rowOf(pickerTest, 1)],
      commits: [rowOf(first, 2), rowOf(second, null)],
      changed: [],
      lines: lines,
      resolvedBases: [],
      ask: ask,
    );
  }

  /// Its state whole, as a server from before moves tells every move.
  static wire.ReviewEvent whole(wire.ReviewState state) =>
      wire.ReviewEvent(kind: wire.ReviewEventKind.state, state: state);

  /// What moved since the state before it, at the same [head], and nothing
  /// else.
  static wire.ReviewEvent moved({
    String head = second,
    String? seenHead,
    DateTime? seenAt,
    List<String> marked = const [],
    List<String> unmarked = const [],
    List<String> parts = const [],
    List<String> partsGone = const [],
    List<wire.ReviewRow> files = const [],
    List<wire.ReviewRow> commits = const [],
    List<wire.ReviewSeen>? seen,
    List<String>? since,
    List<wire.ReviewNoteLines>? lines,
    List<String>? resolvedBases,
    String? ask,
  }) => wire.ReviewEvent(
    kind: wire.ReviewEventKind.moved,
    move: wire.ReviewStateMove(
      pageId: ReviewPage.id.value,
      head: head,
      seenHead: seenHead,
      seenAt: seenAt,
      marked: marked,
      unmarked: unmarked,
      parts: parts,
      partsGone: partsGone,
      files: files,
      commits: commits,
      seen: seen,
      since: since,
      lines: lines,
      resolvedBases: resolvedBases,
      ask: ask,
    ),
  );

  /// Its two tests, picks and keeps, each a line of t1.
  static const tests = ReviewTests(
    head: second,
    files: [
      ReviewTestFile(
        path: pickerTest,
        added: 2,
        calls: [
          ReviewTestCall(
            key: 'picks',
            kind: ReviewTestKind.test,
            status: ReviewTestStatus.added,
            title: 'picks',
            sentence: 'picks',
            line: 1,
            end: 1,
            added: 1,
            ownAdded: 1,
            parts: [picksPart],
          ),
          ReviewTestCall(
            key: 'keeps',
            kind: ReviewTestKind.test,
            status: ReviewTestStatus.added,
            title: 'keeps',
            sentence: 'keeps',
            line: 2,
            end: 2,
            added: 1,
            ownAdded: 1,
            parts: [keepsPart],
          ),
        ],
      ),
    ],
  );
}

/// The review's chat, its page with [thread], and its review as [server], a
/// backend over a server's wire, follows it, asked for each file as it shows.
class ReviewOverServer extends FakeBackend {
  ReviewOverServer(this.server, {List<PageEntry> thread = const []})
    : super(
        chats: [ReviewPage.chat],
        projects: Projects.all,
        pages: [ReviewPage.row],
        pageViews: {ReviewPage.id: ReviewPage.viewOf(thread)},
      );

  final Backend server;

  @override
  Stream<Review> watchReview(PageId page) => server.watchReview(page);

  @override
  void showReviewFile(
    PageId page,
    String path, {
    bool opened = false,
    bool again = false,
  }) => server.showReviewFile(page, path, opened: opened, again: again);
}
