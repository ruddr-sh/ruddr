import 'dart:convert';

import '../generated/protocol.dart';

/// What moved of a review's view at a new head (S665; [ReviewViewMove]),
/// as each stream that reads its moves is told it: made once a head, as
/// every stream at it asks the same, and compared by each entry's text, as
/// JSON, made once a view's list and kept while that list is held.
final class ReviewViewMoves {
  /// Each list's entries' texts, by their keys.
  final _texts = Expando<Map<String, String>>();

  /// Each view's move, with the view it was told from, held weakly: held,
  /// it would hold the one before it too, and so every view a review ever
  /// had, while its last is held.
  final _told = Expando<(WeakReference<ReviewView>, ReviewViewMove?)>();

  /// What moved of the view from [before], the one a stream told last, to
  /// [after]: its scalars, its files and commits that moved or came, at
  /// their places, those that went, and its folders, units and pushes
  /// where they moved. Null where places can't tell it, and its view goes
  /// whole: the files, or the commits, that stay aren't in their order, one
  /// of them is listed twice, as a file turned into a symlink is, or one of
  /// those three lists went to none.
  ReviewViewMove? of(ReviewView before, ReviewView after) {
    if (_told[after] case (final from, final move)
        when identical(
          from.target,
          before,
        )) {
      return move;
    }
    final move = _moveOf(before, after);
    _told[after] = (WeakReference(before), move);
    return move;
  }

  ReviewViewMove? _moveOf(ReviewView before, ReviewView after) {
    final files = _listMoveOf(
      before.files,
      after.files,
      (file) => file.path,
    );
    final commits = _listMoveOf(
      before.commits,
      after.commits,
      (commit) => commit.key ?? commit.sha,
    );
    if (files == null || commits == null) return null;
    final (foldersGone, folders) = _movedWhole(before.folders, after.folders);
    final (unitsGone, units) = _movedWhole(before.units, after.units);
    final (pushesGone, pushes) = _movedWhole(before.pushes, after.pushes);
    if (foldersGone || unitsGone || pushesGone) return null;
    return ReviewViewMove(
      pageId: after.pageId,
      source: after.source,
      url: after.url,
      title: after.title,
      branch: after.branch,
      baseBranch: after.baseBranch,
      base: after.base,
      head: after.head,
      path: after.path,
      wslDistro: after.wslDistro,
      files: files.moved,
      filesAt: files.at,
      filesGone: files.gone,
      commits: commits.moved,
      commitsAt: commits.at,
      commitsGone: commits.gone,
      folders: folders,
      units: units,
      pushes: pushes,
    );
  }

  /// The entries of [after] that moved from [before]'s of their keys, or
  /// came, in their order, with their places, and the keys of those that
  /// went. Null where those that stay aren't in their order, or a key names
  /// two entries.
  ({List<T> moved, List<int> at, List<String> gone})? _listMoveOf<T>(
    List<T> before,
    List<T> after,
    String Function(T entry) keyOf,
  ) {
    final was = _textsOf(before, keyOf);
    final now = _textsOf(after, keyOf);
    if (was.length != before.length || now.length != after.length) return null;
    final placeOf = {
      for (final (at, entry) in before.indexed) keyOf(entry): at,
    };
    final moved = <T>[];
    final at = <int>[];
    var last = -1;
    for (final (place, entry) in after.indexed) {
      final key = keyOf(entry);
      if (placeOf[key] case final old?) {
        if (old < last) return null;
        last = old;
        if (was[key] == now[key]) continue;
      }
      moved.add(entry);
      at.add(place);
    }
    return (
      moved: moved,
      at: at,
      gone: [
        for (final entry in before)
          if (!now.containsKey(keyOf(entry))) keyOf(entry),
      ],
    );
  }

  /// [entries]' texts, as JSON, by their keys: made once a list.
  Map<String, String> _textsOf<T>(
    List<T> entries,
    String Function(T entry) keyOf,
  ) => _texts[entries] ??= {
    for (final entry in entries) keyOf(entry): jsonEncode(entry),
  };
}

/// Whether [after] went to none from [before]'s list, and [after] where it
/// isn't [before], null where it is.
(bool, List<T>?) _movedWhole<T>(List<T>? before, List<T>? after) {
  if (after == null) return (before != null, null);
  if (before != null && jsonEncode(before) == jsonEncode(after)) {
    return (false, null);
  }
  return (false, after);
}
