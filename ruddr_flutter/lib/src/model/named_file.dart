import 'package:flutter/foundation.dart';

import 'project.dart' show ProjectId;

/// A file as Files reads it: its project, the worktree it's in, by its full
/// path, and its path from that worktree's top.
typedef FileIn = ({ProjectId project, String worktree, String path});

/// The words of a text that may name files, and when it was written: a
/// chat's message, as its agent or you wrote it.
typedef TextNaming = ({DateTime at, List<String> words});

/// What words of a chat's text name (A529), such as `harbor_view.dart` or
/// `lib/harbor.dart:42`: the file, or the few of one name to choose from
/// when its agent touched none of them; and the lines they give, first to
/// last, none for none.
@immutable
class NamedFile {
  const NamedFile(this.files, {this.first, this.last});

  final List<FileIn> files;
  final int? first;
  final int? last;

  /// What its words read as in a chip: the file's own name, and the lines
  /// they give, `socket_path.dart:9` or `socket_path.dart:9-12`.
  String get name => [
    files.first.path.split('/').last,
    if (first case final first?)
      last == null || last == first ? '$first' : '$first-$last',
  ].join(':');

  /// What tells each of [files] from the others, in their order: the end of
  /// its path with a folder at least, as long as it takes for none before it
  /// to have the same; its whole path, after its worktree's folder, where
  /// that tells them apart alone.
  List<String> get labels {
    final given = <String>[];
    for (final file in files) {
      final parts = file.path.split('/');
      String ending(int count) =>
          parts.sublist(parts.length - count.clamp(1, parts.length)).join('/');
      var count = 2;
      while (count < parts.length && given.contains(ending(count))) {
        count++;
      }
      final label = ending(count);
      given.add(
        given.contains(label)
            ? '${file.worktree.split('/').last}/${file.path}'
            : label,
      );
    }
    return given;
  }

  @override
  bool operator ==(Object other) =>
      other is NamedFile &&
      listEquals(other.files, files) &&
      other.first == first &&
      other.last == last;

  @override
  int get hashCode => Object.hash(Object.hashAll(files), first, last);
}
