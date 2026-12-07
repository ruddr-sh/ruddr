import 'dart:io';

import 'repositories.dart';

/// The one folder Ruddr leaves in a repository (machine.md, *The team's
/// scratch*): `.ruddr/`, at the top of a worktree, which holds a unit's
/// review and land worktrees (ReviewWorktrees) and the pages' files
/// (S305; [pages]), kept out of the repository's status by its
/// `info/exclude` ([keepOutOfStatus]). In the home of the machine the
/// agents run on, it holds the folders of the chats in no project
/// ([noProjectIn]).
abstract final class RuddrFolder {
  /// Its name, at the top of a worktree.
  static const name = '.ruddr';

  /// The folder of the chats in no project (S353; agents.md, Chats with
  /// no project) in [home]: `~/.ruddr/agents/no_project`, where each such
  /// chat has a folder of its own ([ofChat]).
  static String noProjectIn(String home) =>
      Repositories.withHome('~/$name/agents/no_project', home);

  /// Makes [home]'s folder of the chats in no project ([noProjectIn]),
  /// with the folders it's in, as the server starts (L354): a draft's
  /// lists in No project are asked of its agent there before any chat
  /// there has started.
  static Future<void> makeNoProject(String home) =>
      Directory(noProjectIn(home)).create(recursive: true);

  /// Chat [chatId]'s own folder, a chat's in no project, in [home]:
  /// `~/.ruddr/agents/no_project/<its number>`.
  static String ofChat(String home, int chatId) =>
      '${noProjectIn(home)}/$chatId';

  /// Whether [folder] is [home]'s folder of the chats in no project
  /// ([noProjectIn]) itself: a new chat's there starts in a folder of its
  /// own in it ([ofChat]).
  static bool namesNoProject(String home, String folder) =>
      folder == noProjectIn(home);

  /// Whether [folder] is [home]'s folder of the chats in no project
  /// ([noProjectIn]) or a folder in it: in no project, so it makes none.
  static bool inNoProject(String home, String folder) {
    final root = noProjectIn(home);
    return folder == root || folder.startsWith('$root/');
  }

  /// Where a page's file goes, from the top of a worktree, as `ruddr page
  /// new` writes it (S305).
  static const pages = '$name/pages';

  /// Keeps [name] out of the status of the repository whose common git
  /// folder is [common], in its `info/exclude`, every worktree's: one line,
  /// added when no line is it as git reads one ([_readAs]).
  static Future<void> keepOutOfStatus(String common) async {
    const line = '/$name/';
    final exclude = File('$common/info/exclude');
    final text = await exclude.exists() ? await exclude.readAsString() : '';
    if (text.split('\n').any((each) => _readAs(each) == line)) return;
    await exclude.parent.create(recursive: true);
    await exclude.writeAsString(
      '${text.isEmpty || text.endsWith('\n') ? text : '$text\n'}$line\n',
    );
  }

  /// [line] of an exclude file, its `\n` split off, as git reads it when
  /// it ends in a slash: the carriage return of a Windows line ending left
  /// off, then its trailing spaces, which no backslash can quote after a
  /// slash; a tab stays, part of the pattern (gitignore(5)).
  static String _readAs(String line) =>
      (line.endsWith('\r') ? line.substring(0, line.length - 1) : line)
          .replaceFirst(RegExp(r' +$'), '');
}
