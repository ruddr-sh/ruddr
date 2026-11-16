import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'review_diff.dart';

/// What git said when a review's read failed.
final class ReviewGitException implements Exception {
  const ReviewGitException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// A commit as git's log gives it (S115).
typedef GitCommit = ({
  String sha,
  List<String> parents,
  String author,
  DateTime at,
  String subject,
});

/// The git a review reads (S115): a chat's branch in its own folder, where
/// nothing is written (no optional locks either), or a PR's code in the
/// server's clone. Every read takes its text as UTF-8, a malformed byte
/// read as U+FFFD, and paths as written (`core.quotePath` off).
final class ReviewGit {
  ReviewGit({this.git = 'git', this.environment});

  /// The git to run.
  final String git;

  /// What git's environment adds to the server's, such as a test's scratch
  /// configuration.
  final Map<String, String>? environment;

  static const _text = Utf8Codec(allowMalformed: true);

  /// The branch [folder] has checked out; null for a detached HEAD.
  Future<String?> branchOf(String folder) async {
    final result = await _run(folder, [
      'symbolic-ref',
      '-q',
      '--short',
      'HEAD',
    ]);
    final branch = '${result.stdout}'.trim();
    return result.exitCode == 0 && branch.isNotEmpty ? branch : null;
  }

  /// The commit [rev] names in [folder]'s repository; null for none.
  Future<String?> commitOf(String folder, String rev) async {
    final result = await _run(folder, [
      'rev-parse',
      '-q',
      '--verify',
      '$rev^{commit}',
    ]);
    final sha = '${result.stdout}'.trim();
    return result.exitCode == 0 && sha.isNotEmpty ? sha : null;
  }

  /// The default branch of [folder]'s repository: the one its `origin`'s
  /// HEAD names, else `main` or `master` where it has one, else git's
  /// `init.defaultBranch`, else `main`.
  Future<String> defaultBranchOf(String folder) async {
    final origin = await _run(folder, [
      'symbolic-ref',
      '-q',
      '--short',
      'refs/remotes/origin/HEAD',
    ]);
    final named = '${origin.stdout}'.trim();
    if (origin.exitCode == 0 && named.startsWith('origin/')) {
      return named.substring('origin/'.length);
    }
    for (final name in ['main', 'master']) {
      if (await commitOf(folder, 'refs/heads/$name') != null) return name;
    }
    final configured = await _run(folder, ['config', 'init.defaultBranch']);
    final name = '${configured.stdout}'.trim();
    return configured.exitCode == 0 && name.isNotEmpty ? name : 'main';
  }

  /// The commit branch [name] is at in [folder]'s repository: its own
  /// branch, else `origin`'s; null for neither.
  Future<String?> branchCommitOf(String folder, String name) async =>
      await commitOf(folder, 'refs/heads/$name') ??
      await commitOf(folder, 'refs/remotes/origin/$name');

  /// Where [a] and [b] last met; null for no common commit.
  Future<String?> mergeBase(String folder, String a, String b) async {
    final result = await _run(folder, ['merge-base', a, b]);
    final sha = '${result.stdout}'.trim();
    return result.exitCode == 0 && sha.isNotEmpty ? sha : null;
  }

  /// The commits [head] holds that [base] doesn't, parents before
  /// children, the oldest first.
  Future<List<GitCommit>> commits(
    String folder,
    String base,
    String head,
  ) async {
    final out = await _out(folder, [
      'log',
      '--topo-order',
      '--reverse',
      '--format=%H%x1f%P%x1f%an%x1f%aI%x1f%s%x1e',
      '$base..$head',
    ]);
    return [
      for (final record in out.split('\x1e'))
        if (record.trim().split('\x1f') case [
          final sha,
          final parents,
          final author,
          final at,
          final subject,
        ])
          (
            sha: sha,
            parents: parents.isEmpty ? const <String>[] : parents.split(' '),
            author: author,
            at: DateTime.parse(at).toUtc(),
            subject: subject,
          ),
    ];
  }

  /// The commits of [among] that [from] doesn't hold, in [among]'s order;
  /// all of them for a [from] the repository lacks.
  Future<List<String>> notIn(
    String folder,
    String from,
    List<String> among,
  ) async {
    if (among.isEmpty) return const [];
    final result = await _run(folder, ['rev-list', ...among, '^$from']);
    if (result.exitCode != 0) return among;
    final left = '${result.stdout}'.split('\n').toSet();
    return [
      for (final sha in among)
        if (left.contains(sha)) sha,
    ];
  }

  /// [commit]'s message's first line.
  Future<String> subjectOf(String folder, String commit) async =>
      (await _out(folder, ['log', '-1', '--format=%s', commit])).trim();

  /// The commits of [among] that [range] holds changing one of [paths],
  /// the oldest first.
  Future<List<String>> touching(
    String folder,
    String range,
    List<String> paths,
    Set<String> among,
  ) async {
    final out = await _out(folder, [
      'log',
      '--topo-order',
      '--reverse',
      '--format=%H',
      range,
      '--',
      ...paths,
    ]);
    return [
      for (final sha in out.split('\n'))
        if (among.contains(sha.trim())) sha.trim(),
    ];
  }

  /// The diff from [from] to [to], its files and their hunks, only of
  /// [paths] when given.
  Future<List<DiffFile>> diff(
    String folder,
    String from,
    String to, {
    List<String>? paths,
    int context = 3,
  }) async {
    final args = [
      ...diffArguments.where((arg) => !arg.startsWith('--unified=')),
      '--unified=$context',
      from,
      to,
      if (paths != null) ...['--', ...paths],
    ];
    final raw = await _out(folder, [
      'diff',
      '--raw',
      '-z',
      '--no-abbrev',
      ...args,
    ]);
    final patch = await _out(folder, ['diff', ...args]);
    return parseDiff(raw, patch);
  }

  /// The commit each line of [path] at the end of [range] came from, by
  /// its number there, as `git blame --porcelain` gives it; with
  /// [reverse], each line of [path] at the range's start, by the last
  /// commit it was in; with [lines], those alone. Empty when git can't
  /// blame it.
  Future<Map<int, String>> blame(
    String folder,
    String range,
    String path, {
    bool reverse = false,
    ({int first, int last})? lines,
  }) async {
    final result = await _run(folder, [
      'blame',
      '--porcelain',
      if (reverse) '--reverse',
      if (lines != null) '-L${lines.first},${lines.last}',
      range,
      '--',
      path,
    ]);
    if (result.exitCode != 0) return const {};
    final commits = <int, String>{};
    String? sha;
    int? number;
    for (final line in '${result.stdout}'.split('\n')) {
      if (line.startsWith('\t')) {
        if (sha != null && number != null) commits[number] = sha;
        continue;
      }
      if (_blameHead.firstMatch(line) case final match?) {
        sha = match.group(1);
        number = int.parse(match.group(2)!);
      }
    }
    return commits;
  }

  static final _blameHead = RegExp(r'^([0-9a-f]{40}) \d+ (\d+)(?: \d+)?$');

  /// [path]'s text at [commit]; null for a commit or file it lacks, and
  /// for a folder's path, whose listing `git show` would print.
  Future<String?> show(String folder, String commit, String path) async {
    final result = await _run(folder, ['cat-file', 'blob', '$commit:$path']);
    return result.exitCode == 0 ? '${result.stdout}' : null;
  }

  /// The absolute path of [folder]'s repository's common git folder, where
  /// its refs are.
  Future<String> commonDirOf(String folder) async => (await _out(folder, [
    'rev-parse',
    '--path-format=absolute',
    '--git-common-dir',
  ])).trim();

  /// The top of [folder]'s working tree; null for a folder in no
  /// repository.
  Future<String?> topOf(String folder) async {
    final result = await _run(folder, ['rev-parse', '--show-toplevel']);
    final top = '${result.stdout}'.trim();
    return result.exitCode == 0 && top.isNotEmpty ? top : null;
  }

  /// Makes [folder] an empty repository of its own, with nothing checked
  /// out, when it isn't one.
  Future<void> init(String folder) async {
    await Directory(folder).create(recursive: true);
    if (await File('$folder/.git/HEAD').exists()) return;
    await _out(folder, ['init', '-q']);
  }

  /// Fetches [refspecs] from [url] into [folder]'s repository, asking
  /// [gh] for GitHub's credentials, never a prompt.
  Future<void> fetch(
    String folder,
    String url,
    List<String> refspecs, {
    required String gh,
  }) => _out(folder, [
    '-c',
    'credential.helper=',
    '-c',
    'credential.helper=!${_quoted(gh)} auth git-credential',
    'fetch',
    '-q',
    '--no-tags',
    '--no-write-fetch-head',
    url,
    ...refspecs,
  ]);

  static String _quoted(String word) => "'${word.replaceAll("'", r"'\''")}'";

  /// The verb of git's [args], past their `-c` settings.
  static String _verbOf(List<String> args) {
    for (var at = 0; at < args.length; at++) {
      if (args[at] == '-c') {
        at++;
      } else if (!args[at].startsWith('-')) {
        return args[at];
      }
    }
    return args.isEmpty ? '' : args.first;
  }

  Future<String> _out(String folder, List<String> args) async {
    final result = await _run(folder, args);
    if (result.exitCode != 0) {
      final words = '${result.stderr}'.trim();
      throw ReviewGitException(
        'git ${_verbOf(args)}: '
        '${words.isEmpty ? 'exit ${result.exitCode}' : words}',
      );
    }
    return '${result.stdout}';
  }

  /// Writes [commit]'s files, as `git archive` gives them, into the folder
  /// [into], made for them (S116): nothing is written in [folder]'s
  /// repository.
  ///
  /// Throws [ReviewGitException] with what git or tar said.
  Future<void> exportTo(String folder, String commit, String into) async {
    await Directory(into).create(recursive: true);
    final archive = await Process.start(
      git,
      ['-C', folder, 'archive', '--format=tar', commit],
      environment: {
        ...?environment,
        'GIT_TERMINAL_PROMPT': '0',
        'GIT_OPTIONAL_LOCKS': '0',
      },
    );
    final tar = await Process.start('tar', ['-x', '-C', into]);
    final said = [
      archive.stderr.transform(_text.decoder).join(),
      tar.stderr.transform(_text.decoder).join(),
    ];
    unawaited(tar.stdout.drain<void>());
    try {
      await archive.stdout.pipe(tar.stdin);
    } on Object {
      // tar ended before the archive did: its exit says why.
      archive.kill();
    }
    final (archived, extracted) = await (archive.exitCode, tar.exitCode).wait;
    if (archived != 0 || extracted != 0) {
      final words = (await Future.wait(said)).join(' ').trim();
      throw ReviewGitException(
        'git archive: ${words.isEmpty ? 'exit $archived, tar $extracted' : words}',
      );
    }
  }

  Future<ProcessResult> _run(String folder, List<String> args) => Process.run(
    git,
    ['-C', folder, '-c', 'core.quotePath=false', ...args],
    environment: {
      ...?environment,
      'GIT_TERMINAL_PROMPT': '0',
      'GIT_OPTIONAL_LOCKS': '0',
    },
    stdoutEncoding: _text,
    stderrEncoding: _text,
  );
}
