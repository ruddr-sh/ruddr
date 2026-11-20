import 'package:flutter/foundation.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../model/chat_thread.dart';
import '../model/files.dart';
import '../model/project.dart';
import 'find_field.dart';

// Code's Files in the window (A118; review.md, *Round 3*, Files; round 3 of
// design page 4, `#d-files`): which worktree of the project's repository it
// reads, the file open and the line in front of you there, the tree's open
// folders, and what the server tells of each, read while Files shows.

/// Where project [ProjectId]'s Files stands (A118's answer 10): the
/// worktree picked, by its full path, none for the main one; the file
/// open, by its path from the worktree's top; the tree's folders open, by
/// their paths; the line in front of you in the file, the last you clicked,
/// noted or found, which Open in VS Code opens; how many times something
/// asked the code to go there, as a found line does; and the thread whose
/// card is focused in the margin. The window keeps it while it runs.
@immutable
class FilesPlace {
  const FilesPlace({
    this.worktree,
    this.file,
    this.open = const {},
    this.line,
    this.goes = 0,
    this.focused,
  });

  final String? worktree;
  final String? file;
  final Set<String> open;
  final int? line;
  final int goes;
  final ChatThreadId? focused;

  FilesPlace _with({
    String? file,
    bool noFile = false,
    Set<String>? open,
    int? line,
    bool noLine = false,
    int? goes,
    ChatThreadId? focused,
    bool noFocus = false,
  }) => FilesPlace(
    worktree: worktree,
    file: noFile ? null : file ?? this.file,
    open: open ?? this.open,
    line: noLine ? null : line ?? this.line,
    goes: goes ?? this.goes,
    focused: noFocus ? null : focused ?? this.focused,
  );

  @override
  bool operator ==(Object other) =>
      other is FilesPlace &&
      other.worktree == worktree &&
      other.file == file &&
      setEquals(other.open, open) &&
      other.line == line &&
      other.goes == goes &&
      other.focused == focused;

  @override
  int get hashCode => Object.hash(
    worktree,
    file,
    Object.hashAllUnordered(open),
    line,
    goes,
    focused,
  );
}

/// Moves project [ProjectId]'s Files.
class FilesPlaces extends Notifier<FilesPlace> {
  @override
  FilesPlace build() => const FilesPlace();

  /// Reads worktree [path]: its tree closed, no file open.
  void pick(String path) {
    if (path == state.worktree) return;
    state = FilesPlace(worktree: path);
  }

  /// Opens the file at [path], its folders open in the tree so that its
  /// row shows; at [line], the code going there, as a found line does.
  void openFile(String path, {int? line}) {
    final folders = path.split('/')..removeLast();
    state = state._with(
      file: path,
      open: {
        ...state.open,
        for (var at = 1; at <= folders.length; at++) folders.take(at).join('/'),
      },
      line: line,
      noLine: line == null && path != state.file,
      goes: line == null ? null : state.goes + 1,
      noFocus: path != state.file,
    );
  }

  /// Closes the file open, as Back does on the phone.
  void closeFile() =>
      state = state._with(noFile: true, noLine: true, noFocus: true);

  /// Opens folder [path] in the tree, or closes it.
  void toggle(String path) => state = state._with(
    open: state.open.contains(path)
        ? {...state.open}.difference({path})
        : {...state.open, path},
  );

  /// Puts [line] in front of you, as a click on it does.
  void at(int line) => state = state._with(line: line);

  /// Focuses [thread]'s card, or none.
  void focus(ChatThreadId? thread) => state = thread == null
      ? state._with(noFocus: true)
      : state._with(focused: thread);
}

/// Where each project's Files stands, for the window's life.
final filesPlaceProvider =
    NotifierProvider.family<FilesPlaces, FilesPlace, ProjectId>(
      (_) => FilesPlaces(),
    );

/// Project [ProjectId]'s repository's worktrees, its main one first, read
/// as Files shows.
final filesWorktreesProvider = FutureProvider.autoDispose
    .family<List<FilesWorktree>, ProjectId>(
      (ref, project) => ref.watch(backendProvider).filesWorktrees(project),
      retry: (_, _) => null,
    );

/// The worktree [place] reads of [worktrees]: the one picked while it's
/// still there, else the main one, else the first.
FilesWorktree? shownWorktreeOf(
  List<FilesWorktree> worktrees,
  FilesPlace place,
) =>
    worktrees.where((each) => each.path == place.worktree).firstOrNull ??
    worktrees.where((each) => each.main).firstOrNull ??
    worktrees.firstOrNull;

/// The worktree project [ProjectId]'s Files reads, once its worktrees are
/// read.
final filesWorktreeProvider = Provider.autoDispose
    .family<FilesWorktree?, ProjectId>((ref, project) {
      final worktrees = ref.watch(filesWorktreesProvider(project)).value;
      if (worktrees == null) return null;
      return shownWorktreeOf(worktrees, ref.watch(filesPlaceProvider(project)));
    });

/// A folder of a project's worktree, its top for the empty path.
typedef FilesFolder = ({ProjectId project, String worktree, String folder});

/// What [FilesFolder] holds, its folders first.
final filesTreeProvider = FutureProvider.autoDispose
    .family<List<FilesEntry>, FilesFolder>(
      (ref, at) => ref
          .watch(backendProvider)
          .filesTree(at.project, at.worktree, at.folder),
      retry: (_, _) => null,
    );

/// A file of a project's worktree, by its path from the worktree's top.
typedef FilesAt = ({ProjectId project, String worktree, String path});

/// The file at [FilesAt], as it stands, with its language's tokens.
final filesFileProvider = FutureProvider.autoDispose.family<FilesFile, FilesAt>(
  (ref, at) =>
      ref.watch(backendProvider).filesFile(at.project, at.worktree, at.path),
  retry: (_, _) => null,
);

/// What Find looks for in a project's worktree.
typedef FilesWords = ({ProjectId project, String worktree, String words});

/// What Find finds for [FilesWords]: files by name, then lines by words.
final filesFoundProvider = FutureProvider.autoDispose
    .family<FilesFound, FilesWords>(
      (ref, at) => ref
          .watch(backendProvider)
          .filesFind(at.project, at.worktree, at.words),
      retry: (_, _) => null,
    );

/// What the Find of project [ProjectId]'s Files looks for, while it shows.
final filesFindProvider = NotifierProvider.autoDispose
    .family<FindText, String, ProjectId>((_) => FindText());

/// A project's worktree, whose files' notes Files' margin holds.
typedef FilesNotesAt = ({ProjectId project, String worktree});

/// The threads on lines of [FilesNotesAt]'s files, each chat's, in the order
/// they were started, as they change.
final filesNotesProvider = StreamProvider.autoDispose
    .family<List<ChatThread>, FilesNotesAt>(
      (ref, at) =>
          ref.watch(backendProvider).watchFilesNotes(at.project, at.worktree),
      retry: (_, _) => null,
    );

/// The threads of [notes] on the file at [path], in its lines' order.
List<ChatThread> notesOnFile(List<ChatThread> notes, String path) => [
  for (final thread in notes)
    if (thread.lines?.path == path) thread,
]..sort((a, b) => a.lines!.first.compareTo(b.lines!.first));

/// What Files says of [lines] of its file, as a card's `.on` does:
/// `socket_path.dart 7–13`, or one line's number alone.
String filesLinesLabel(String path, int first, int last) {
  final name = path.split('/').last;
  return first == last ? '$name $first' : '$name $first–$last';
}
