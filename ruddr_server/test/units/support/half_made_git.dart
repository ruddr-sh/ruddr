import 'dart:io';

import 'package:test/test.dart';

import '../../support/executables.dart';
import '../../support/scratch_files.dart' show takeAway;

/// A git as slow between its steps as a loaded machine's (S703): each
/// `worktree add` of its keeps a worktree half made for a while first, as
/// git itself leaves one between them, its record there and its
/// `commondir` empty. Of several under way at once, each keeps its own
/// longer than the one before, so the first to go on meets one half made,
/// and dies on it; and each `worktree list` waits a while before it reads
/// them. It fails what [fail] names, and notes in [died] each command on
/// worktrees and each fetch that failed.
///
/// Not a HeldGit, which holds one read by its last argument, nor a
/// NotingGit, which fails nothing. Gone after the test or group that made
/// it.
final class HalfMadeGit {
  HalfMadeGit._(this._folder);

  final String _folder;

  /// The git to run in its place.
  String get path => '$_folder/git';

  /// Makes one, its folder of its own.
  static Future<HalfMadeGit> make() async {
    final folder = await Directory('/dev/shm').createTemp('half-git.');
    addTearDown(() => takeAway(folder));
    final git = HalfMadeGit._(folder.path);
    final own = '${Process.runSync('sh', ['-c', 'command -v git']).stdout}'
        .trim();
    writeExecutable(
      git.path,
      '''
#!/bin/bash
here='${folder.path}'
line=" \$* "
if [ -f "\$here/fails" ]; then
  { read -r command; read -r times; read -r words; } < "\$here/fails"
  if [[ "\$line" == *"\$command"* ]]; then
    if [ -f "\$here/holds" ]; then
      : > "\$here/held"
      while [ -f "\$here/holds" ]; do sleep 0.02; done
    fi
    if [ "\$times" = always ] || mv "\$here/fails" "\$here/failed.\$\$" 2>/dev/null; then
      echo "\$words" >&2
      exit 128
    fi
  fi
fi
if [[ "\$line" == *" worktree add "* ]]; then
  common=\$('$own' -C "\$2" rev-parse --path-format=absolute --git-common-dir)
  half="\$common/worktrees/half-\$\$"
  mkdir -p "\$half"
  echo held > "\$half/locked"
  echo /nowhere/.git > "\$half/gitdir"
  : > "\$half/commondir"
  : > "\$here/half"
  sleep "\$((\$(ls -d "\$common"/worktrees/half-* | wc -l) * 3))e-1"
  rm -rf "\$half"
fi
if [[ "\$line" == *" worktree list "* ]]; then
  : > "\$here/listing"
  sleep 0.2
fi
case "\$line" in
  *" worktree "*|*" fetch "*)
    '$own' "\$@" 2> "\$here/said.\$\$"
    status=\$?
    cat "\$here/said.\$\$" >&2
    [ \$status = 0 ] || echo "\$line: \$(head -n 1 "\$here/said.\$\$")" >> "\$here/died"
    exit \$status
    ;;
esac
exec '$own' "\$@"
''',
    );
    return git;
  }

  /// Whether it has begun a worktree, half made for now.
  bool get halfMade => File('$_folder/half').existsSync();

  /// Whether it has begun a list of worktrees.
  bool get listing => File('$_folder/listing').existsSync();

  /// Each command on worktrees and each fetch that failed, but by [fail],
  /// a line each: its arguments, then git's words.
  List<String> get died => switch (File('$_folder/died')) {
    final file when file.existsSync() => file.readAsLinesSync(),
    _ => const [],
  };

  /// Fails the next command whose arguments hold [command], never run, with
  /// [words], or, [always], each such command till [mend].
  void fail(String command, {required String words, required bool always}) {
    final draft = File('$_folder/fails.draft')
      ..writeAsStringSync('$command\n${always ? 'always' : 'once'}\n$words\n');
    draft.renameSync('$_folder/fails');
  }

  /// Has what [fail] named wait, once run, till [letFail], as a disk slow to
  /// say it's full.
  void holdFailing() => File('$_folder/holds').writeAsStringSync('');

  /// Whether a command waits so.
  bool get holdsOne => File('$_folder/held').existsSync();

  /// Fails what waits.
  void letFail() => File('$_folder/holds').deleteSync();

  /// Runs what [fail] named again.
  void mend() => File('$_folder/fails').deleteSync();
}
