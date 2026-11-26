import 'package:flutter/foundation.dart';

// A file's blame (S199; A153; review.md, *Round 4*: blame on the cursor's
// line): each of its lines' commits, who wrote it, when and its subject, a
// line Ruddr's team landed naming its member and its unit, as the review's
// code and Files' end the cursor's line with it.

/// A unit of Ruddr's team that landed a commit (S199): its name, as `S163`,
/// the member who built it, by its name in the team, and the round it
/// landed in.
typedef CodeLanded = ({String unit, String member, int round});

/// A commit a file's blame names: its sha, whether it stands for what isn't
/// committed yet, who wrote it and when, its message's first line, and the
/// units of the team that landed its lines; none of the four for what isn't
/// committed yet, and no units for a commit no land of the team made.
@immutable
class CodeBlameCommit {
  const CodeBlameCommit({
    required this.sha,
    this.uncommitted = false,
    this.author,
    this.at,
    this.subject,
    this.landed = const [],
  });

  final String sha;
  final bool uncommitted;
  final String? author;
  final DateTime? at;
  final String? subject;
  final List<CodeLanded> landed;

  @override
  bool operator ==(Object other) =>
      other is CodeBlameCommit &&
      other.sha == sha &&
      other.uncommitted == uncommitted &&
      other.author == author &&
      other.at == at &&
      other.subject == subject &&
      listEquals(other.landed, landed);

  @override
  int get hashCode => Object.hash(
    sha,
    uncommitted,
    author,
    at,
    subject,
    Object.hashAll(landed),
  );

  @override
  String toString() => 'CodeBlameCommit($sha, $author, $subject, $landed)';
}

/// A file's blame at [head], a review's folder's, or none in Files, whose
/// file is blamed as its text stands: the [commits] its lines came from,
/// and each line's, by its number from 1, as its place in them. A file git
/// can't blame has no lines.
@immutable
class CodeBlame {
  const CodeBlame({
    required this.path,
    this.head,
    this.commits = const [],
    this.lines = const [],
  });

  final String path;
  final String? head;
  final List<CodeBlameCommit> commits;
  final List<int> lines;

  /// Line [number]'s commit; none for a line it doesn't name.
  CodeBlameCommit? on(int number) {
    if (number < 1 || number > lines.length) return null;
    final at = lines[number - 1];
    return at >= 0 && at < commits.length ? commits[at] : null;
  }

  @override
  bool operator ==(Object other) =>
      other is CodeBlame &&
      other.path == path &&
      other.head == head &&
      listEquals(other.commits, commits) &&
      listEquals(other.lines, lines);

  @override
  int get hashCode =>
      Object.hash(path, head, Object.hashAll(commits), Object.hashAll(lines));
}
