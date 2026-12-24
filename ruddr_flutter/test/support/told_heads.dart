import 'dart:convert';

import 'package:ruddr_client/ruddr_client.dart' as wire;

import 'review_fixtures.dart' show ReviewPage;
import 'told_moves.dart';

/// A review's new head as its server tells it (A475; S665): [whole], as to an
/// app from before, and by what moved since the view and the state it told
/// before ([moved]), as the wire's rule has it.
class ToldHead {
  ToldHead(this.view, this.state, {required this.before});

  final wire.ReviewView view;
  final wire.ReviewState state;

  /// The event the server told before it, whose view and state it moves.
  final wire.ReviewEvent before;

  late final whole = wire.ReviewEvent(
    kind: wire.ReviewEventKind.head,
    view: view,
    state: state,
  );

  /// Itself [whole] where the files or the commits that stay aren't in the
  /// order they were, which their places can't say.
  late final moved = _movedFrom(before.view!, before.state!);

  wire.ReviewEvent _movedFrom(
    wire.ReviewView viewWas,
    wire.ReviewState stateWas,
  ) {
    final files = _Moved(viewWas.files, view.files, (file) => file.path);
    final commits = _Moved(viewWas.commits, view.commits, _keyOf);
    if (!files.inOrder || !commits.inOrder) return whole;
    final marks = (was: stateWas.marked.toSet(), now: state.marked.toSet());
    return wire.ReviewEvent(
      kind: wire.ReviewEventKind.headMoved,
      viewMove: wire.ReviewViewMove(
        pageId: view.pageId,
        source: view.source,
        url: view.url,
        title: view.title,
        branch: view.branch,
        baseBranch: view.baseBranch,
        base: view.base,
        head: view.head,
        path: view.path,
        wslDistro: view.wslDistro,
        files: files.come,
        filesAt: files.at,
        filesGone: files.gone,
        commits: commits.come,
        commitsAt: commits.at,
        commitsGone: commits.gone,
        folders: _where(viewWas.folders, view.folders),
        units: _where(viewWas.units, view.units),
        pushes: _where(viewWas.pushes, view.pushes),
      ),
      move: wire.ReviewStateMove(
        pageId: state.pageId,
        head: state.head,
        seenHead: state.seenHead,
        seenAt: state.seenAt,
        marked: [...marks.now.difference(marks.was)],
        unmarked: [...marks.was.difference(marks.now)],
        parts: [],
        partsGone: [],
        files: _Moved(stateWas.files, state.files, (row) => row.key).come,
        commits: _Moved(stateWas.commits, state.commits, (row) => row.key).come,
        since: _where(stateWas.since, state.since),
        lines: _where(stateWas.lines, state.lines),
        ask: state.ask,
      ),
    );
  }

  static String _keyOf(wire.ReviewCommit commit) => commit.key ?? commit.sha;

  static bool _same(Object? was, Object? now) =>
      jsonEncode(was) == jsonEncode(now);

  static List<T>? _where<T>(List<T>? was, List<T>? now) =>
      _same(was, now) ? null : now;
}

/// What moved between two lists of a review's: those that came or aren't
/// what they were, [come], each's place [at], and the keys [gone].
class _Moved<T> {
  _Moved(List<T> was, List<T> now, String Function(T each) keyOf) {
    final had = {for (final each in was) keyOf(each): each};
    final has = {for (final each in now) keyOf(each)};
    for (final (place, each) in now.indexed) {
      if (ToldHead._same(had[keyOf(each)], each)) continue;
      come.add(each);
      at.add(place);
    }
    gone.addAll(had.keys.where((key) => !has.contains(key)));
    inOrder = ToldHead._same(
      [...had.keys.where(has.contains)],
      [...has.where(had.containsKey)],
    );
  }

  final come = <T>[];
  final at = <int>[];
  final gone = <String>[];
  late final bool inOrder;
}

/// [ToldReview] as commits land on it, a head each (A475): its view and its
/// state as the server reads them then.
abstract final class ToldHeads {
  static const third = 'c3c3c3c3c3c3c3c3c3c3c3c3c3c3c3c3c3c3c3c3';
  static const fourth = 'c4c4c4c4c4c4c4c4c4c4c4c4c4c4c4c4c4c4c4c4';
  static const models = 'lib/models.dart';

  /// The commit [sha] of [subject], which wrote in [files].
  static wire.ReviewCommit commit(
    String sha,
    String subject,
    List<String> files,
  ) => wire.ReviewCommit(
    sha: sha,
    subject: subject,
    author: 'app-implementer',
    at: DateTime.utc(2026, 11, 6, 16),
    files: files,
  );

  /// [path] with changes [ids], one line each, written by [commit].
  static wire.ReviewFile file(String path, List<String> ids, String commit) =>
      wire.ReviewFile(
        path: path,
        status: wire.ReviewFileStatus.changed,
        generated: false,
        binary: false,
        changes: [
          for (final (at, id) in ids.indexed)
            wire.ReviewChange(
              id: id,
              oldStart: at * 100,
              oldCount: 0,
              newStart: at * 100 + 1,
              newCount: 1,
              added: 1,
              commits: [commit],
              lines: [],
            ),
        ],
      );

  /// The review after [before], at [head]: its [files] and its [commits],
  /// else as they were, and [marked]; each file and commit to review, those
  /// of [before]'s with the rows they had.
  static ToldHead after(
    wire.ReviewEvent before, {
    required String head,
    List<wire.ReviewFile>? files,
    List<wire.ReviewCommit>? commits,
    List<wire.ReviewPushView>? pushes,
    List<String>? marked,
  }) {
    final view = before.view!;
    final state = before.state!;
    final now = view.copyWith(
      head: head,
      files: files,
      commits: commits,
      pushes: pushes,
    );
    wire.ReviewRow rowOf(
      List<wire.ReviewRow> rows,
      String key,
      int? changes, {
      required bool stays,
    }) =>
        rows.where((row) => stays && row.key == key).firstOrNull ??
        ToldReview.row(
          key,
          wire.ReviewGroup.toReview,
          marked: changes == null ? null : 0,
          of: changes,
        );
    return ToldHead(
      now,
      state.copyWith(
        head: head,
        marked: marked,
        since: [
          for (final commit in now.commits)
            if (commit.sha != ReviewPage.first) commit.key ?? commit.sha,
        ],
        files: [
          for (final file in now.files)
            rowOf(
              state.files,
              file.path,
              file.changes.length,
              stays: view.files.contains(file),
            ),
        ],
        commits: [
          for (final commit in now.commits)
            rowOf(
              state.commits,
              commit.key ?? commit.sha,
              null,
              stays: view.commits.contains(commit),
            ),
        ],
      ),
      before: before,
    );
  }
}
