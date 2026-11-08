/// Whether [name] is a branch name git takes, by `git check-ref-format
/// --branch`'s rule (SPEC §20): not `HEAD`, not starting with `-`, and
/// `refs/heads/<name>` a valid ref. None of its `/`-separated parts is
/// empty, starts with `.` or ends with `.lock`; it has no `..`, no `@{`, no
/// control character, space, `~`, `^`, `:`, `?`, `*`, `[` or `\`, and
/// doesn't end with `.`. Anything else goes, letters of any script too. A
/// name git reads as another branch, such as `@{-1}`, is none.
///
/// The CLI's server checks a branch by it before git makes the worktree,
/// and the transcripts' reader reads a worktree line by it, so both take
/// the same branches.
bool isBranchName(String name) {
  if (name.isEmpty || name == 'HEAD' || name.startsWith('-')) return false;
  if (name.endsWith('.') || name.contains('..') || name.contains('@{')) {
    return false;
  }
  for (final unit in name.codeUnits) {
    if (unit < 0x20 || unit == 0x7f || _refused.contains(unit)) return false;
  }
  for (final part in name.split('/')) {
    if (part.isEmpty || part.startsWith('.') || part.endsWith('.lock')) {
      return false;
    }
  }
  return true;
}

final _refused = ' ~^:?*[\\'.codeUnits.toSet();
