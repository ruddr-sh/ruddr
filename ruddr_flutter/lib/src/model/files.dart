import 'package:flutter/foundation.dart';
import 'package:ruddr_client/line_marks.dart';

import 'chat.dart';
import 'chat_thread.dart' show ChatThreadId;

// A project's repository as Code's Files reads it (A118; S132; S148;
// review.md, *Round 3*, Files): its worktrees, what each holds, a file of
// it as it stands, its language's tokens asked after it, and what Find
// finds there.

/// What a worktree of a project's repository is, as Files' picker lists it:
/// one of the repository's, Ruddr's own under `.ruddr/`, or a member's
/// check, detached or in a folder git ignores; the picker folds the last
/// two.
enum FilesWorktreeKind { worktree, ruddr, check }

/// A worktree of a project's repository (S132's `FilesWorktree`): its full
/// path, which Files' calls name it by, and its own name; its branch, none
/// for a detached HEAD; whether it's the main one, listed first; what it
/// is, and, folded, the worktree it folds under, by its path; the chats
/// working there, the latest first; and the one that last wrote there, none
/// for none.
@immutable
class FilesWorktree {
  const FilesWorktree({
    required this.path,
    required this.name,
    this.branch,
    this.main = false,
    this.kind = FilesWorktreeKind.worktree,
    this.within,
    this.chats = const [],
    this.answers,
  });

  final String path;
  final String name;
  final String? branch;
  final bool main;
  final FilesWorktreeKind kind;
  final String? within;
  final List<ChatId> chats;
  final ChatId? answers;

  /// Whether the picker folds it under another, as Ruddr's own and a
  /// member's check.
  bool get folded => kind != FilesWorktreeKind.worktree;

  @override
  bool operator ==(Object other) =>
      other is FilesWorktree &&
      other.path == path &&
      other.name == name &&
      other.branch == branch &&
      other.main == main &&
      other.kind == kind &&
      other.within == within &&
      listEquals(other.chats, chats) &&
      other.answers == answers;

  @override
  int get hashCode => Object.hash(
    path,
    name,
    branch,
    main,
    kind,
    within,
    Object.hashAll(chats),
    answers,
  );

  @override
  String toString() => 'FilesWorktree($name, $branch)';
}

/// What a worktree holds (S132's `FilesEntry`): a folder, or a file git
/// tracks or doesn't ignore, by its own name and its path from the
/// worktree's top; or what a folder on this machine holds, its path as
/// the folder was written, `~/` kept, and its whole path, `~` expanded by
/// the server's home, which a file's chip sends (S252), none for a
/// worktree's.
typedef FilesEntry = ({String name, String path, String? full, bool folder});

/// A file of a worktree as it stands there (S132's `FilesFile`): its
/// worktree and its path from there, its full path, its size in bytes; its
/// text, none for a binary file or one over 4 MB; its text's hash, which
/// its language's tokens are asked by (S148); its language's id, as
/// `dart`, none for none; and WSL's distro the server runs in, which Open
/// in VS Code reaches it through, none outside WSL (S141).
@immutable
class FilesFile {
  const FilesFile({
    required this.worktree,
    required this.path,
    required this.full,
    this.size = 0,
    this.text,
    this.hash,
    this.language,
    this.wslDistro,
    this.notes,
  });

  final String worktree;
  final String path;
  final String full;
  final int size;
  final String? text;
  final String? hash;
  final String? language;
  final String? wslDistro;

  /// Where each thread on its lines stands in its text (A617): one that
  /// isn't here came since it was read. None from a server before that.
  final Map<ChatThreadId, FilesStanding>? notes;

  /// Its lines, as its numbers count them from 1, split once for each
  /// read of it (A164), as its rows, its head and its colours read them;
  /// none for no text.
  List<String> get lines => switch (text) {
    final text? => _lines[this] ??= fileLinesOf(text),
    null => const [],
  };

  /// What its lines are known by ([lineMarksOf]), made once for each read of
  /// it, as its lines are split.
  String get marks => _marks[this] ??= lineMarksOf(lines);

  @override
  bool operator ==(Object other) =>
      other is FilesFile &&
      other.worktree == worktree &&
      other.path == path &&
      other.full == full &&
      other.size == size &&
      other.text == text &&
      other.hash == hash &&
      other.language == language &&
      other.wslDistro == wslDistro &&
      mapEquals(other.notes, notes);

  @override
  int get hashCode =>
      Object.hash(worktree, path, full, size, text, hash, language, wslDistro);
}

/// Each read file's lines, once split. A file is const, as Files'
/// fixtures are, so it can't hold them in a late field of its own.
final _lines = Expando<List<String>>('file lines');
final _marks = Expando<String>('file marks');

/// [text]'s lines, as a file's numbers count them: the last one ending in
/// a line break adds none after it.
List<String> fileLinesOf(String text) {
  final lines = text.split('\n');
  if (lines.length > 1 && lines.last.isEmpty) lines.removeLast();
  return [for (final line in lines) lineTextOf(line)];
}

/// [line] of a file as its text reads: with none of the carriage return that
/// Windows' line end leaves on it.
String lineTextOf(String line) =>
    line.endsWith('\r') ? line.substring(0, line.length - 1) : line;

/// A line of a worktree's file holding the words Find looked for (S132's
/// `FilesMatch`): its file, from the worktree's top, its number, from 1,
/// and its text.
typedef FilesMatch = ({String path, int line, String text});

/// What Find finds of one kind (S209): the files by name, or the lines by
/// words, at most as many as the server gives, and whether it found more.
typedef FilesNamesFound = ({List<String> names, bool more});
typedef FilesLinesFound = ({List<FilesMatch> lines, bool more});

/// What Files' Find found in a worktree (S132's `findByName` and
/// `findWords`): the files whose names hold the words, the closest first,
/// then the lines that hold them, in the files' order; and whether more
/// were found than each.
typedef FilesFound = ({
  List<String> names,
  bool moreNames,
  List<FilesMatch> lines,
  bool moreLines,
});

/// Where a thread on a file's lines stands in a text of it (A617): on
/// [lines], from 1, moved by what came and went above them since it was
/// written; none once it's outdated, one of them changed or gone, and what
/// they read as it was written on them, [were], instead.
@immutable
class FilesStanding {
  const FilesStanding.on(({int first, int last}) this.lines) : were = const [];
  const FilesStanding.outdated(this.were) : lines = null;

  final ({int first, int last})? lines;
  final List<String> were;

  @override
  bool operator ==(Object other) =>
      other is FilesStanding &&
      other.lines == lines &&
      listEquals(other.were, were);

  @override
  int get hashCode => Object.hash(lines, Object.hashAll(were));
}

/// The lines a note of yours on a file is on as you read them (A617): what
/// they read, and the marks of all the lines of that text ([FilesFile.marks]),
/// by which they're found in what the file reads since.
@immutable
class FilesNoted {
  const FilesNoted({required this.lines, required this.marks});

  /// What a box or a send kept ([toJson]); none for what isn't one.
  static FilesNoted? ofJson(Object? json) => switch (json) {
    {'lines': final List<Object?> lines, 'marks': final String marks} =>
      FilesNoted(lines: [for (final line in lines) '$line'], marks: marks),
    _ => null,
  };

  final List<String> lines;
  final String marks;

  Map<String, Object?> toJson() => {'lines': lines, 'marks': marks};
}

/// The lines of a worktree's file a thread is on (S132's `ChatThread`
/// place): the worktree, by its full path, the file from there, and its
/// first and last lines, from 1, as the file had them as you wrote.
typedef FilesLines = ({String folder, String path, int first, int last});

/// Where a link in a worktree's Markdown file leads (A731): a file, by its path
/// from the worktree's top, and the heading of it that the link names, as its
/// anchor is written, if one.
typedef FilesLinked = ({String path, String? heading});

/// A position in a worktree's file, as a hover or a definition asks it: its
/// worktree, its file from there, its line, from 1, and where its name
/// starts in it.
typedef FilesPosition = ({String worktree, String path, int line, int start});
