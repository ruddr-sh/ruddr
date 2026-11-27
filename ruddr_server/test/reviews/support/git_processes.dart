import 'dart:io';

/// A git running on this machine, as `/proc` lists it: its pid and its
/// arguments after the program.
typedef GitProcess = ({int pid, List<String> args});

/// The gits running now that read [repository], a repository's top, by its
/// path or its git folder's, in their arguments (S205): those a test's
/// server started there, as no other test's names that folder, a script
/// run as git (`HeldGit`'s) among them, with the shells it runs. Read from
/// `/proc`, so on Linux, where the server runs.
List<GitProcess> gitsReading(String repository) {
  final real = Directory(repository).resolveSymbolicLinksSync();
  final named = {repository, real, '$repository/.git', '$real/.git'};
  final running = <GitProcess>[];
  for (final entry in _processes()) {
    final pid = int.tryParse(entry.path.substring('/proc/'.length));
    if (pid == null) continue;
    final List<String> words;
    try {
      words = File('/proc/$pid/cmdline').readAsStringSync().split('\x00');
    } on FileSystemException {
      // Gone as it was listed.
      continue;
    }
    // Git, or a shell running a script named git.
    final program = [
      for (final word in words.take(2)) word.split('/').last,
    ].indexOf('git');
    if (program < 0 || (program == 1 && words.first.split('/').last != 'sh')) {
      continue;
    }
    final args = [
      for (final word in words.skip(program + 1))
        if (word.isNotEmpty) word,
    ];
    final reads = args.any(
      (arg) =>
          named.contains(arg) ||
          (arg.startsWith('--git-dir=') &&
              named.contains(arg.substring('--git-dir='.length))),
    );
    if (reads) running.add((pid: pid, args: args));
  }
  return running;
}

/// The pids of the `git cat-file --batch` running for [repository], as
/// [gitsReading] finds them.
List<int> batchesReading(String repository) => [
  for (final git in gitsReading(repository))
    if (git.args.contains('cat-file') && git.args.contains('--batch')) git.pid,
];

/// What `/proc` lists now: listed again when a process ends as it's listed,
/// which fails the listing.
List<FileSystemEntity> _processes() {
  for (var tries = 1; ; tries++) {
    try {
      return Directory('/proc').listSync(followLinks: false);
    } on FileSystemException {
      if (tries == 10) rethrow;
    }
  }
}
