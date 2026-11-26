import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'review_diff.dart';

/// What git said when a review's read failed.
final class ReviewGitException implements Exception {
  const ReviewGitException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// A commit as git's log gives it (S115): its message's first line, and
/// its whole message (S199), as [ReviewGit.messageOf] keeps it.
typedef GitCommit = ({
  String sha,
  List<String> parents,
  String author,
  DateTime at,
  String subject,
  String message,
});

/// A commit a file's blame names (S199): who wrote it, when, in UTC, and
/// its message's first line.
typedef GitBlamed = ({String author, DateTime at, String subject});

/// A file's blame as git gives it (S115, S199): each line's commit, by its
/// number from 1, and where it was in that commit, its origin: the file's
/// path there, as a rename since leaves it, and its number in it; and each
/// of those commits, by its sha. A line not committed yet is
/// [ReviewGit.notCommittedSha]'s.
typedef GitBlame = ({
  Map<int, String> lines,
  Map<int, ({String path, int line})> origins,
  Map<String, GitBlamed> commits,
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
  /// children, the oldest first, each with its whole message (S199).
  Future<List<GitCommit>> commits(
    String folder,
    String base,
    String head,
  ) async {
    // Each commit ended by a NUL, which no message holds, its message
    // last, so what it holds is its own.
    final out = await _out(folder, [
      'log',
      '--topo-order',
      '--reverse',
      '--format=%H%x1f%P%x1f%an%x1f%aI%x1f%s%x1f%B%x00',
      '$base..$head',
    ]);
    return [
      for (final record in out.split('\x00'))
        if (_fieldsOf(record.trimLeft(), 6) case [
          final sha,
          final parents,
          final author,
          final at,
          final subject,
          final message,
        ])
          (
            sha: sha,
            parents: parents.isEmpty ? const <String>[] : parents.split(' '),
            author: author,
            at: DateTime.parse(at).toUtc(),
            subject: subject,
            message: messageOf(message),
          ),
    ];
  }

  /// A commit's whole message as [raw], git's or GitHub's, holds it, its
  /// ending newlines left out (S199): every other character kept, as the
  /// spaces a message kept verbatim starts its lines with.
  static String messageOf(String raw) => raw.replaceFirst(_endingLines, '');

  static final _endingLines = RegExp(r'[\r\n]+$');

  /// [record]'s first [count] fields, split by the unit separator, the
  /// last holding the rest whole; fewer for one that holds fewer.
  static List<String> _fieldsOf(String record, int count) {
    final fields = <String>[];
    var from = 0;
    while (fields.length < count - 1) {
      final at = record.indexOf('\x1f', from);
      if (at < 0) break;
      fields.add(record.substring(from, at));
      from = at + 1;
    }
    return [...fields, record.substring(from)];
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
  /// [paths] when given, pathspecs as git takes them; with [hunks] false,
  /// its files alone, their statuses, paths and blobs, none of their lines
  /// read (S160). With [fileMost], no more than that many bytes of one
  /// file's lines' text are held as it's read ([PatchBlocks]): a file's
  /// past them comes [DiffFile.cut], with no hunks (S202).
  Future<List<DiffFile>> diff(
    String folder,
    String from,
    String to, {
    List<String>? paths,
    int context = 3,
    bool hunks = true,
    int? fileMost,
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
    if (!hunks) return parseDiff(raw, '');
    if (fileMost == null) {
      return parseDiff(raw, await _out(folder, ['diff', ...args]));
    }
    final blocks = PatchBlocks(most: fileMost);
    await _streamed(folder, ['diff', ...args], blocks.add);
    return parseDiffBlocks(raw, [
      for (final block in blocks.close())
        block == null ? null : blockLinesOf(_text.decode(block)),
    ]);
  }

  /// The commits [range] holds that changed each of [paths], each from
  /// the repository's top, by its path, the oldest first, as one `git log`
  /// finds them (S160): a renamed file's under the path each commit named
  /// it by, its paths at both ends asked.
  ///
  /// Throws [ReviewGitException] with what git said.
  Future<Map<String, List<String>>> touchedBy(
    String folder,
    String range,
    List<String> paths,
  ) async {
    if (paths.isEmpty) return const {};
    final out = await _out(folder, [
      'log',
      '--topo-order',
      '--reverse',
      '--no-renames',
      '--format=%x1e%H',
      '--name-only',
      '-z',
      range,
      '--',
      for (final path in paths) ':(top,literal)$path',
    ]);
    final touched = <String, List<String>>{};
    // Each commit: its separator, its sha and a NUL, then a newline and
    // its paths, each ended by a NUL.
    for (final record in out.split('\x1e')) {
      final [sha, ...paths] = record.split('\x00');
      if (sha.isEmpty) continue;
      for (final path in paths) {
        final name = path.startsWith('\n') ? path.substring(1) : path;
        if (name.isNotEmpty) (touched[name] ??= []).add(sha);
      }
    }
    return touched;
  }

  /// The commit each line of [path] at the end of [range] came from, by
  /// its number there, as [blameOf] gives it; with [reverse], each line of
  /// [path] at the range's start, by the last commit it was in; with
  /// [lines], those alone. Empty when git can't blame it.
  Future<Map<int, String>> blame(
    String folder,
    String range,
    String path, {
    bool reverse = false,
    ({int first, int last})? lines,
  }) async =>
      (await blameOf(
        folder,
        path,
        at: range,
        reverse: reverse,
        lines: lines,
      ))?.lines ??
      const {};

  /// The sha git's blame gives a line not committed yet.
  static const notCommittedSha = '0000000000000000000000000000000000000000';

  /// The blame of the file at [path], from [folder]'s repository's top, as
  /// `git blame --porcelain` gives it (S115, S199): at [at], a commit or
  /// the end of a range, else of [contents], its bytes as they stand, over
  /// the repository's HEAD, a line HEAD lacks [notCommittedSha]'s; with
  /// [reverse] and [lines], as [blame] says. Null when git can't blame it,
  /// as a file the repository doesn't hold.
  Future<GitBlame?> blameOf(
    String folder,
    String path, {
    String? at,
    List<int>? contents,
    bool reverse = false,
    ({int first, int last})? lines,
  }) => _blameOf(
    folder,
    path,
    at: at,
    contents: contents,
    reverse: reverse,
    lines: lines,
  );

  /// [blameOf], git run with [adding] in its environment.
  Future<GitBlame?> _blameOf(
    String folder,
    String path, {
    String? at,
    List<int>? contents,
    bool reverse = false,
    ({int first, int last})? lines,
    Map<String, String>? adding,
  }) async {
    final result = await _run(
      folder,
      [
        'blame',
        '--porcelain',
        if (reverse) '--reverse',
        if (lines != null) '-L${lines.first},${lines.last}',
        if (contents != null) ...['--contents', '-'],
        ?at,
        '--',
        path,
      ],
      adding: adding,
      input: contents,
    );
    if (result.exitCode != 0) return null;
    final shas = <int, String>{};
    final origins = <int, ({String path, int line})>{};
    final commits = <String, GitBlamed>{};
    // What each commit's first group says of it, as it comes.
    final said = <String, Map<String, String>>{};
    // Each commit's path, as its last group named it: git names it again
    // only where it changes.
    final pathOf = <String, String>{};
    String? sha;
    int? origin;
    int? number;
    for (final line in '${result.stdout}'.split('\n')) {
      if (line.startsWith('\t')) {
        if (sha != null && origin != null && number != null) {
          shas[number] = sha;
          origins[number] = (path: pathOf[sha] ?? path, line: origin);
        }
        continue;
      }
      if (_blameHead.firstMatch(line) case final match?) {
        sha = match.group(1);
        origin = int.parse(match.group(2)!);
        number = int.parse(match.group(3)!);
        continue;
      }
      if (sha != null && line.startsWith('filename ')) {
        pathOf[sha] = line.substring('filename '.length);
      }
      final space = line.indexOf(' ');
      if (sha != null && space > 0) {
        (said[sha] ??= {})[line.substring(0, space)] ??= line.substring(
          space + 1,
        );
      }
    }
    for (final MapEntry(key: sha, value: fields) in said.entries) {
      final time = int.tryParse(fields['author-time'] ?? '');
      commits[sha] = (
        author: fields['author'] ?? '',
        at: DateTime.fromMillisecondsSinceEpoch(
          (time ?? 0) * 1000,
          isUtc: true,
        ),
        subject: fields['summary'] ?? '',
      );
    }
    return (lines: shas, origins: origins, commits: commits);
  }

  static final _blameHead = RegExp(r'^([0-9a-f]{40}) (\d+) (\d+)(?: \d+)?$');

  /// The paths of the files the patch at [patch] changes, each from the
  /// top of [folder]'s repository, as git reads it (`git apply --numstat`):
  /// a renamed file's old and new ones. None for one git can't read, as a
  /// patch that's gone.
  Future<Set<String>> pathsOfPatch(String folder, String patch) async {
    final result = await _run(folder, ['apply', '--numstat', '-z', patch]);
    if (result.exitCode != 0) return const {};
    // Each file's counts and its path, a renamed one's path empty and its
    // old and new ones after it.
    final paths = <String>{};
    final fields = '${result.stdout}'.split('\x00');
    for (var at = 0; at < fields.length; at++) {
      final counted = fields[at].split('\t');
      if (counted.length < 3) continue;
      final named = counted.sublist(2).join('\t');
      if (named.isNotEmpty) {
        paths.add(named);
      } else if (at + 2 < fields.length) {
        paths.addAll([fields[at + 1], fields[at + 2]]);
        at += 2;
      }
    }
    return paths;
  }

  /// Which of [patches], applied in order over [commit]'s first parent,
  /// wrote each line of the file at [path] in [commit], by its number there
  /// (S199): the patch's place among them. A land of several units' patches
  /// is applied again so, each patch a commit of its own, as the land
  /// applied them (`git apply --cached`, in order), then blamed over that
  /// parent; a line none wrote isn't named. Its commits go in a scratch
  /// store, gone after: nothing is written in [folder]'s repository. Null
  /// when they can't be applied there, or don't give [commit]'s file again.
  Future<Map<int, int>?> linesByPatch(
    String folder,
    String commit,
    List<String> patches,
    String path,
  ) async {
    final parent = await commitOf(folder, '$commit^');
    if (parent == null || patches.isEmpty) return null;
    final scratch = await Directory.systemTemp.createTemp('ruddr-patches.');
    try {
      final store = '${scratch.path}/objects';
      final made = <String>[];
      var at = parent;
      for (final (index, patch) in patches.indexed) {
        at = await patched(
          folder,
          at,
          [patch],
          store: store,
          message: 'Patch ${index + 1}',
          author: 'Ruddr',
        );
        made.add(at);
      }
      final objects = (await _out(folder, [
        'rev-parse',
        '--path-format=absolute',
        '--git-path',
        'objects',
      ])).trim();
      final reading = {
        'GIT_OBJECT_DIRECTORY': store,
        'GIT_ALTERNATE_OBJECT_DIRECTORIES': objects,
      };
      // The file as applied again, and as the land wrote it.
      final ends = await _run(folder, [
        'rev-parse',
        '$at:$path',
        '$commit:$path',
      ], adding: reading);
      final blobs = '${ends.stdout}'.trim().split('\n');
      if (ends.exitCode != 0 ||
          blobs.length != 2 ||
          blobs.first != blobs.last) {
        return null;
      }
      final blamed = await _blameOf(
        folder,
        path,
        at: '$parent..$at',
        adding: reading,
      );
      if (blamed == null) return null;
      return {
        for (final MapEntry(key: line, value: sha) in blamed.lines.entries)
          if (made.indexOf(sha) case final index when index >= 0) line: index,
      };
    } on ReviewGitException {
      return null;
    } finally {
      await scratch.delete(recursive: true);
    }
  }

  /// The paths of the files [commit] holds, each from its repository's
  /// top (S160).
  ///
  /// Throws [ReviewGitException] with what git said.
  Future<List<String>> pathsAt(String folder, String commit) async => [
    for (final path in (await _out(folder, [
      'ls-tree',
      '-r',
      '-z',
      '--full-tree',
      '--name-only',
      commit,
    ])).split('\x00'))
      if (path.isNotEmpty) path,
  ];

  /// Which of [paths], each from the repository's top, [commit] holds with
  /// a line that [pattern], an extended regular expression, matches among
  /// their first [within] lines, as `git grep` finds them, binary files
  /// left out (S160).
  ///
  /// Throws [ReviewGitException] with what git said.
  Future<Set<String>> headedAt(
    String folder,
    String commit,
    List<String> paths, {
    required String pattern,
    required int within,
  }) async {
    final prefix = '$commit:';
    final headed = <String>{};
    // So many at a time that their arguments stay well within the system's
    // room for them.
    for (var start = 0; start < paths.length; start += _pathsAtOnce) {
      final result = await _run(folder, [
        'grep',
        '--full-name',
        '--color=never',
        '-z',
        '-n',
        '-I',
        '-E',
        '-e',
        pattern,
        commit,
        '--',
        for (final path in paths.skip(start).take(_pathsAtOnce))
          ':(top,literal)$path',
      ]);
      // 1 is none found.
      if (result.exitCode == 1) continue;
      if (result.exitCode != 0) {
        throw ReviewGitException('git grep: ${'${result.stderr}'.trim()}');
      }
      // Each line found: <commit>:<path>, NUL, its number, NUL, its text.
      for (final line in '${result.stdout}'.split('\n')) {
        final parts = line.split('\x00');
        if (parts.length < 3 || !parts[0].startsWith(prefix)) continue;
        final number = int.tryParse(parts[1]);
        if (number != null && number <= within) {
          headed.add(parts[0].substring(prefix.length));
        }
      }
    }
    return headed;
  }

  static const _pathsAtOnce = 2000;

  /// The blob of each file [commit] holds, by its path from the
  /// repository's top (S172): a submodule's commit and a folder are none.
  ///
  /// Throws [ReviewGitException] with what git said.
  Future<Map<String, String>> blobsAt(String folder, String commit) async {
    final blobs = <String, String>{};
    // Each entry: <mode> SP <type> SP <object> TAB <path>, NUL.
    for (final entry in (await _out(folder, [
      'ls-tree',
      '-r',
      '-z',
      '--full-tree',
      commit,
    ])).split('\x00')) {
      final tab = entry.indexOf('\t');
      if (tab < 0) continue;
      final fields = entry.substring(0, tab).split(' ');
      if (fields.length == 3 && fields[1] == 'blob') {
        blobs[entry.substring(tab + 1)] = fields[2];
      }
    }
    return blobs;
  }

  /// The texts of [blobs] (S172), by their ids, read at once
  /// (`git cat-file --batch`), each as UTF-8, a malformed byte read as
  /// U+FFFD, as [show] reads one; one [folder]'s repository lacks, or
  /// that isn't a blob, is left out.
  ///
  /// Throws [ReviewGitException] when git can't read them.
  Future<Map<String, String>> blobTexts(
    String folder,
    List<String> blobs,
  ) async {
    if (blobs.isEmpty) return const {};
    final Process process;
    try {
      process = await Process.start(
        git,
        ['-C', folder, 'cat-file', '--batch'],
        environment: {
          ...?environment,
          'GIT_TERMINAL_PROMPT': '0',
          'GIT_OPTIONAL_LOCKS': '0',
        },
      );
    } on ProcessException catch (error) {
      throw ReviewGitException('git cat-file: ${error.message}');
    }
    final out = BytesBuilder(copy: false);
    final err = BytesBuilder(copy: false);
    final read = Future.wait([
      process.stdout.forEach(out.add),
      process.stderr.forEach(err.add),
    ]);
    process.stdin.write(blobs.map((blob) => '$blob\n').join());
    await process.stdin.close();
    await read;
    final code = await process.exitCode;
    if (code != 0) {
      throw ReviewGitException(
        'git cat-file: ${_text.decode(err.takeBytes()).trim()}',
      );
    }
    final bytes = out.takeBytes();
    final texts = <String, String>{};
    var at = 0;
    // Each object: <id> SP <type> SP <size> LF <its bytes> LF, or
    // <name> SP missing LF.
    while (at < bytes.length) {
      var end = at;
      while (end < bytes.length && bytes[end] != 10) {
        end++;
      }
      final header = _text.decode(bytes.sublist(at, end)).split(' ');
      at = end + 1;
      if (header.length != 3) continue;
      final size = int.tryParse(header[2]);
      if (size == null || at + size > bytes.length) break;
      if (header[1] == 'blob') {
        texts[header[0]] = _text.decode(bytes.sublist(at, at + size));
      }
      at += size + 1;
    }
    return texts;
  }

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

  /// The full path of [folder]'s working tree's index (S130).
  Future<String> indexOf(String folder) async => (await _out(folder, [
    'rev-parse',
    '--path-format=absolute',
    '--git-path',
    'index',
  ])).trim();

  /// The paths [folder]'s working tree changes since commit [base], each
  /// from its top (S162): those git tracks that differ, and those it
  /// doesn't track and doesn't ignore.
  ///
  /// Throws [ReviewGitException] with what git said.
  Future<List<String>> changedSince(String folder, String base) async => {
    for (final listed in [
      await _out(folder, ['diff', '--name-only', '-z', base]),
      await _out(folder, ['ls-files', '-z', '--others', '--exclude-standard']),
    ])
      for (final path in listed.split('\x00'))
        if (path.isNotEmpty) path,
  }.toList();

  /// Puts [folder]'s working tree back as [kept] holds it (S162): a
  /// commit [notCommitted] made of it over [head], in [store], or [head]
  /// itself. What git doesn't ignore and differs from it is written back
  /// from it, or removed where [kept] doesn't hold it; what git ignores
  /// stays. Neither the index nor the repository's objects are written.
  ///
  /// Throws [ReviewGitException] with what git said, or
  /// [FileSystemException] for a file that can't be removed.
  Future<void> putBack(
    String folder,
    String kept,
    String head, {
    required String store,
  }) async {
    final now = await notCommitted(folder, head, store: store) ?? head;
    if (now == kept) return;
    final listed = (await _out(folder, [
      'diff',
      '--name-status',
      '-z',
      '--no-renames',
      kept,
      now,
    ])).split('\x00');
    final restored = <String>[];
    for (var at = 0; at + 1 < listed.length; at += 2) {
      final (status, path) = (listed[at], listed[at + 1]);
      if (status == 'A') {
        await File('$folder/$path').delete();
      } else {
        restored.add(path);
      }
    }
    if (restored.isEmpty) return;
    await _out(
      folder,
      ['restore', '--source=$kept', '--worktree', '--', ...restored],
      // Each path as written, never a pattern.
      adding: {'GIT_LITERAL_PATHSPECS': '1'},
    );
  }

  /// Whether [folder]'s working tree ignores [path], a path in it (S130),
  /// as its `.gitignore` files and its repository's exclude say.
  Future<bool> ignores(String folder, String path) async =>
      (await _run(folder, ['check-ignore', '-q', '--', path])).exitCode == 0;

  /// The folders of [top]'s working tree that hold no file git tracks and
  /// that it doesn't ignore (S148): empty ones, and ones holding only files
  /// it ignores or doesn't track, those git lists whole as untracked, each
  /// by its path from [top], the outermost of those nested. A repository
  /// or worktree in a folder of it is left out, as git leaves it.
  ///
  /// Throws [ReviewGitException] with what git said.
  Future<List<String>> untrackedFoldersOf(String top) async => [
    for (final path in await untrackedPathsOf(top))
      if (path.length > 1 &&
          path.endsWith('/') &&
          FileSystemEntity.typeSync('$top/$path.git') ==
              FileSystemEntityType.notFound)
        path.substring(0, path.length - 1),
  ];

  /// What [top]'s working tree ignores (S163; machine.md, A worktree's
  /// parts): each folder git ignores whole, with `/` after it, and each
  /// file it ignores outside those, by its path from [top]. A repository
  /// or worktree in a folder of it is left out, as git leaves it.
  ///
  /// Throws [ReviewGitException] with what git said.
  Future<List<String>> ignoredPathsOf(String top) =>
      _othersOf(top, ['--ignored', '--exclude-standard']);

  /// What [top]'s working tree holds that git neither tracks nor ignores
  /// (S148, S163): each folder it holds nothing git tracks in, whole, with
  /// `/` after it, and each file outside those, by its path from [top].
  ///
  /// Throws [ReviewGitException] with what git said.
  Future<List<String>> untrackedPathsOf(String top) =>
      _othersOf(top, ['--exclude-standard']);

  /// What `git ls-files --others --directory` lists of [top]'s working
  /// tree with [flags], each path by its path from [top], a folder with
  /// `/` after it.
  Future<List<String>> _othersOf(String top, List<String> flags) async {
    final listed = await _out(top, [
      'ls-files',
      '-z',
      '--others',
      ...flags,
      '--directory',
    ]);
    return [
      for (final path in listed.split('\x00'))
        if (path.isNotEmpty) path,
    ];
  }

  /// Which of [paths], each in [folder]'s working tree, it ignores, as
  /// [ignores] says of one, all asked at once (S148), given to git on its
  /// stdin.
  ///
  /// Throws [ReviewGitException] with what git said.
  Future<Set<String>> ignoredOf(String folder, List<String> paths) async {
    if (paths.isEmpty) return const {};
    final process = await Process.start(
      git,
      [
        '-C',
        folder,
        '-c',
        'core.quotePath=false',
        'check-ignore',
        '--stdin',
        '-z',
      ],
      environment: {
        ...?environment,
        'GIT_TERMINAL_PROMPT': '0',
        'GIT_OPTIONAL_LOCKS': '0',
      },
    );
    final out = process.stdout.transform(_text.decoder).join();
    final said = process.stderr.transform(_text.decoder).join();
    process.stdin.add(_text.encode('${paths.join('\x00')}\x00'));
    await process.stdin.close();
    final code = await process.exitCode;
    // 1 when it ignores none of them.
    if (code > 1) {
      final words = (await said).trim();
      throw ReviewGitException(
        'git check-ignore: ${words.isEmpty ? 'exit $code' : words}',
      );
    }
    return {
      for (final path in (await out).split('\x00'))
        if (path.isNotEmpty) path,
    };
  }

  /// Whether [top], a working tree's top, is in a folder the working tree
  /// around it ignores (S130), as a worktree made under `scratch/` with
  /// `scratch/` in its repository's `.gitignore` is: a review leaves it
  /// out, and Files folds it as a member's check (S132).
  Future<bool> inIgnored(String top) async {
    final cut = top.lastIndexOf('/');
    if (cut <= 0) return false;
    final around = await topOf(top.substring(0, cut));
    if (around == null || !top.startsWith('$around/')) return false;
    return ignores(around, top.substring(around.length + 1));
  }

  /// The top of [folder]'s working tree; null for a folder in no
  /// repository.
  Future<String?> topOf(String folder) async {
    final result = await _run(folder, ['rev-parse', '--show-toplevel']);
    final top = '${result.stdout}'.trim();
    return result.exitCode == 0 && top.isNotEmpty ? top : null;
  }

  /// The worktrees of [folder]'s repository (S132; review.md, Round 3,
  /// Files), as `git worktree list` gives them, the main one first: each
  /// one's path, its branch, null for a detached HEAD, and its commit,
  /// null for none yet. A bare one, and one whose folder went (prunable),
  /// are left out.
  ///
  /// Throws [ReviewGitException] with what git said.
  Future<List<({String path, String? branch, String? head})>> worktreesOf(
    String folder,
  ) async {
    final out = await _out(folder, ['worktree', 'list', '--porcelain', '-z']);
    final worktrees = <({String path, String? branch, String? head})>[];
    String? path;
    String? branch;
    String? head;
    var left = false;
    void take() {
      if (path case final path? when !left) {
        worktrees.add((path: path, branch: branch, head: head));
      }
      path = branch = head = null;
      left = false;
    }

    for (final field in out.split('\x00')) {
      if (field.isEmpty) {
        take();
      } else if (field.startsWith('worktree ')) {
        path = field.substring('worktree '.length);
      } else if (field.startsWith('HEAD ')) {
        final sha = field.substring('HEAD '.length);
        head = RegExp(r'^0+$').hasMatch(sha) ? null : sha;
      } else if (field.startsWith('branch ')) {
        final ref = field.substring('branch '.length);
        branch = ref.startsWith('refs/heads/')
            ? ref.substring('refs/heads/'.length)
            : ref;
      } else if (field == 'bare' || field.startsWith('prunable')) {
        left = true;
      }
    }
    take();
    return worktrees;
  }

  /// The files of [top]'s working tree that git doesn't ignore (S132):
  /// those it tracks, still there, and those it doesn't, each by its path
  /// from [top], once, in git's order. A repository or worktree in a
  /// folder of it is left out, as git leaves it.
  ///
  /// Throws [ReviewGitException] with what git said.
  Future<List<String>> filesOf(String top) async {
    final listed = await _out(top, [
      'ls-files',
      '-z',
      '--cached',
      '--others',
      '--exclude-standard',
    ]);
    final gone = {
      for (final path in (await _out(top, [
        'ls-files',
        '-z',
        '--deleted',
      ])).split('\x00'))
        if (path.isNotEmpty) path,
    };
    final seen = <String>{};
    return [
      for (final path in listed.split('\x00'))
        if (path.isNotEmpty &&
            !path.endsWith('/') &&
            !gone.contains(path) &&
            seen.add(path))
          path,
    ];
  }

  /// The lines of [top]'s working tree's files that hold [words], case
  /// aside, as `git grep` finds them (S132): its tracked files' and those
  /// it doesn't track or ignore, binary ones left out; each line's file,
  /// from [top], its number from 1, and its text. At most [most], and
  /// whether more were there, the search stopped by its pid once they
  /// were. With [folder], [top] is a folder in no repository (S212),
  /// searched as it stands, every file but those under a dot-folder.
  ///
  /// Throws [ReviewGitException] with what git said.
  Future<({List<({String path, int line, String text})> lines, bool more})>
  grep(
    String top,
    String words, {
    required int most,
    bool folder = false,
  }) async {
    final process = await Process.start(
      git,
      [
        '-C',
        top,
        '-c',
        'core.quotePath=false',
        'grep',
        if (folder) '--no-index' else '--untracked',
        '-I',
        '-n',
        '-i',
        '-F',
        '--null',
        '-e',
        words,
        '--',
        if (folder) ':(exclude,glob)**/.*/**',
      ],
      environment: {
        ...?environment,
        'GIT_TERMINAL_PROMPT': '0',
        'GIT_OPTIONAL_LOCKS': '0',
      },
    );
    final said = process.stderr.transform(_text.decoder).join();
    final lines = <({String path, int line, String text})>[];
    var more = false;
    await for (final line
        in process.stdout
            .transform(_text.decoder)
            .transform(const LineSplitter())) {
      // Its file, NUL, its number, NUL, its text.
      final file = line.indexOf('\x00');
      final number = file < 0 ? -1 : line.indexOf('\x00', file + 1);
      if (number < 0) continue;
      if (lines.length == most) {
        more = true;
        break;
      }
      lines.add((
        path: line.substring(0, file),
        line: int.parse(line.substring(file + 1, number)),
        text: line.substring(number + 1),
      ));
    }
    if (more) process.kill();
    final code = await process.exitCode;
    final told = (await said).trim();
    // 1 is none found.
    if (!more && code != 0 && code != 1) {
      throw ReviewGitException(
        'git grep: ${told.isEmpty ? 'exit $code' : told}',
      );
    }
    return (lines: lines, more: more);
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

  Future<String> _out(
    String folder,
    List<String> args, {
    Map<String, String>? adding,
  }) async {
    final result = await _run(folder, args, adding: adding);
    if (result.exitCode != 0) {
      final words = '${result.stderr}'.trim();
      throw ReviewGitException(
        'git ${_verbOf(args)}: '
        '${words.isEmpty ? 'exit ${result.exitCode}' : words}',
      );
    }
    return '${result.stdout}';
  }

  /// The commit of what [folder]'s working tree holds that [head], its
  /// branch's commit, doesn't (S130): every change git doesn't ignore,
  /// staged or not, files it doesn't track among them, as one commit
  /// over [head], its dates and author [head]'s, so the same working tree
  /// gives the same commit. Its objects are written in [store], an
  /// object folder of the server's own, the repository's objects read
  /// through it, and its index is a copy of the folder's: nothing is
  /// written in the repository. Null when the working tree holds nothing
  /// more. A reader of it reads [store] as an alternate
  /// (`GIT_ALTERNATE_OBJECT_DIRECTORIES`).
  ///
  /// Throws [ReviewGitException] with what git said.
  Future<String?> notCommitted(
    String folder,
    String head, {
    required String store,
  }) async {
    final paths = (await _out(folder, [
      'rev-parse',
      '--path-format=absolute',
      '--git-path',
      'index',
      '--git-path',
      'objects',
    ])).trim().split('\n');
    final (index, objects) = (paths.first, paths.last);
    for (final made in ['info', 'pack']) {
      await Directory('$store/$made').create(recursive: true);
    }
    final copy = File('$store/../indexes/$pid-${_copies++}');
    await copy.parent.create(recursive: true);
    try {
      final writing = {
        'GIT_INDEX_FILE': copy.path,
        'GIT_OBJECT_DIRECTORY': store,
        'GIT_ALTERNATE_OBJECT_DIRECTORIES': objects,
      };
      // The folder's index, as git keeps what it read of each file: only
      // the files changed since are read again.
      if (await File(index).exists()) {
        await File(index).copy(copy.path);
        // As old as the folder's own: git reads anew a file whose stat it
        // took in the instant it wrote that one, which may have changed
        // unseen (racy git); a copy written now would take it as it was.
        await copy.setLastModified(await File(index).lastModified());
      } else {
        await _out(folder, ['read-tree', head], adding: writing);
      }
      final added = await _run(folder, [
        'add',
        '-A',
        '--',
        ':/',
      ], adding: writing);
      if (added.exitCode != 0) {
        // An index git can't take as a copy, as a split one: the head's.
        await _out(folder, ['read-tree', head], adding: writing);
        await _out(folder, ['add', '-A', '--', ':/'], adding: writing);
      }
      final tree = (await _out(folder, [
        'write-tree',
      ], adding: writing)).trim();
      final headTree = (await _out(folder, [
        'rev-parse',
        '$head^{tree}',
      ])).trim();
      if (tree == headTree) return null;
      final when = (await _out(folder, [
        'log',
        '-1',
        '--format=%aI%x1f%cI%x1f%an%x1f%ae',
        head,
      ])).trim().split('\x1f');
      return (await _out(
        folder,
        ['commit-tree', tree, '-p', head, '-m', 'Not committed'],
        adding: {
          ...writing,
          'GIT_AUTHOR_DATE': when[0],
          'GIT_COMMITTER_DATE': when[1],
          'GIT_AUTHOR_NAME': when[2],
          'GIT_AUTHOR_EMAIL': when[3],
          'GIT_COMMITTER_NAME': when[2],
          'GIT_COMMITTER_EMAIL': when[3],
        },
      )).trim();
    } finally {
      if (await copy.exists()) await copy.delete();
    }
  }

  /// A commit in the server's [store] over [at], of [folder]'s
  /// repository, holding [at]'s files with [patches] applied in order
  /// (S131): a team's unit's round as its review reads it, with [message],
  /// written by [author], its member. Nothing is written in [folder]'s
  /// repository: its index is a scratch one, and its objects go in
  /// [store]. [folder] is its working tree's top, which the patches' paths
  /// run from.
  ///
  /// Throws [ReviewGitException] with git's words, as for a patch that
  /// doesn't apply there.
  Future<String> patched(
    String folder,
    String at,
    List<String> patches, {
    required String store,
    required String message,
    required String author,
  }) async {
    final objects = (await _out(folder, [
      'rev-parse',
      '--path-format=absolute',
      '--git-path',
      'objects',
    ])).trim();
    for (final made in ['info', 'pack']) {
      await Directory('$store/$made').create(recursive: true);
    }
    final copy = File('$store/../indexes/$pid-${_copies++}');
    await copy.parent.create(recursive: true);
    try {
      final writing = {
        'GIT_INDEX_FILE': copy.path,
        'GIT_OBJECT_DIRECTORY': store,
        'GIT_ALTERNATE_OBJECT_DIRECTORIES': objects,
      };
      await _out(folder, ['read-tree', at], adding: writing);
      for (final patch in patches) {
        await _out(folder, ['apply', '--cached', patch], adding: writing);
      }
      final tree = (await _out(folder, [
        'write-tree',
      ], adding: writing)).trim();
      return (await _out(
        folder,
        ['commit-tree', tree, '-p', at, '-m', message],
        adding: {
          ...writing,
          'GIT_AUTHOR_NAME': author,
          'GIT_AUTHOR_EMAIL': '',
          'GIT_COMMITTER_NAME': author,
          'GIT_COMMITTER_EMAIL': '',
        },
      )).trim();
    } finally {
      if (await copy.exists()) await copy.delete();
    }
  }

  /// The index copies [notCommitted] and [patched] made, numbered.
  static var _copies = 0;

  /// Each file the diff from [from] to [to] changes, renames found, with
  /// its lines added and removed, a binary one's none: by its path at
  /// [to], and a renamed one's at [from]; only of [paths] when given,
  /// pathspecs as git takes them.
  Future<List<({String path, String? from, int added, int removed})>> numstat(
    String folder,
    String from,
    String to, {
    List<String>? paths,
  }) async {
    final out = await _out(folder, [
      'diff',
      '--numstat',
      '-z',
      '--find-renames',
      '--no-ext-diff',
      '--no-textconv',
      from,
      to,
      if (paths != null) ...['--', ...paths],
    ]);
    final parts = out.split('\x00');
    final files = <({String path, String? from, int added, int removed})>[];
    for (var at = 0; at < parts.length; at++) {
      final record = parts[at];
      if (record.isEmpty) continue;
      final fields = record.split('\t');
      if (fields.length < 3) continue;
      final added = int.tryParse(fields[0]) ?? 0;
      final removed = int.tryParse(fields[1]) ?? 0;
      if (fields[2].isEmpty && at + 2 < parts.length) {
        // A rename: its paths at both ends follow.
        files.add((
          path: parts[at + 2],
          from: parts[at + 1],
          added: added,
          removed: removed,
        ));
        at += 2;
      } else {
        files.add((
          path: fields[2],
          from: null,
          added: added,
          removed: removed,
        ));
      }
    }
    return files;
  }

  /// When [commit] was committed; null for one the repository lacks.
  Future<DateTime?> committedAt(String folder, String commit) async {
    final result = await _run(folder, ['log', '-1', '--format=%cI', commit]);
    if (result.exitCode != 0) return null;
    return DateTime.tryParse('${result.stdout}'.trim())?.toUtc();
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

  /// Runs git with [args] in [folder], as [_run] does, giving what it
  /// prints to [take] as it comes, none of it held here.
  ///
  /// Throws [ReviewGitException] with what git said.
  Future<void> _streamed(
    String folder,
    List<String> args,
    void Function(List<int> bytes) take,
  ) async {
    final Process process;
    try {
      process = await Process.start(
        git,
        ['-C', folder, '-c', 'core.quotePath=false', ...args],
        environment: {
          ...?environment,
          'GIT_TERMINAL_PROMPT': '0',
          'GIT_OPTIONAL_LOCKS': '0',
        },
      );
    } on ProcessException catch (error) {
      throw ReviewGitException('git ${_verbOf(args)}: ${error.message}');
    }
    unawaited(process.stdin.close());
    final said = process.stderr.transform(_text.decoder).join();
    await process.stdout.forEach(take);
    final code = await process.exitCode;
    if (code != 0) {
      final words = (await said).trim();
      throw ReviewGitException(
        'git ${_verbOf(args)}: ${words.isEmpty ? 'exit $code' : words}',
      );
    }
  }

  Future<ProcessResult> _run(
    String folder,
    List<String> args, {
    Map<String, String>? adding,
    List<int>? input,
  }) async {
    final command = ['-C', folder, '-c', 'core.quotePath=false', ...args];
    final variables = {
      ...?environment,
      ...?adding,
      'GIT_TERMINAL_PROMPT': '0',
      'GIT_OPTIONAL_LOCKS': '0',
    };
    if (input == null) {
      return Process.run(
        git,
        command,
        environment: variables,
        stdoutEncoding: _text,
        stderrEncoding: _text,
      );
    }
    // What it reads, written to its input as it runs.
    final process = await Process.start(git, command, environment: variables);
    final out = process.stdout.transform(_text.decoder).join();
    final err = process.stderr.transform(_text.decoder).join();
    try {
      process.stdin.add(input);
      await process.stdin.close();
    } on IOException {
      // It ended before it read it all, which its exit tells.
    }
    final code = await process.exitCode;
    return ProcessResult(process.pid, code, await out, await err);
  }
}
