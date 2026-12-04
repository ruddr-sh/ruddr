import 'dart:io';

/// The one folder Ruddr leaves in a repository (machine.md, *The team's
/// scratch*): `.ruddr/`, at the top of a worktree, which holds a unit's
/// review and land worktrees (ReviewWorktrees) and the pages' files
/// (S305; [pages]), kept out of the repository's status by its
/// `info/exclude` ([keepOutOfStatus]).
abstract final class RuddrFolder {
  /// Its name, at the top of a worktree.
  static const name = '.ruddr';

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
