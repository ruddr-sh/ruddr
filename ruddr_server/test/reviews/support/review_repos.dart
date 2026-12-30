import 'dart:async';
import 'dart:io';

import 'package:ruddr_server/src/starts/starts.dart';
import 'package:test/test.dart';

import '../../chats/support/chat_world.dart' show scratchGit;
import '../../support/put_executables.dart' show putExecutable;
import '../../support/scratch_files.dart' show takeAway;

/// Runs git with [args] in [repository], as the tests' committer, its
/// dates [at] when given, as `2026-11-15T09:00:00Z`, and returns what it
/// printed, trimmed.
Future<String> gitIn(
  String repository,
  List<String> args, {
  String? at,
}) async {
  final result = await Starts.here.run(
    'git',
    [
      '-C',
      repository,
      '-c',
      'user.name=Test',
      '-c',
      'user.email=test@example.com',
      ...args,
    ],
    environment: {
      ...scratchGit,
      'GIT_AUTHOR_DATE': ?at,
      'GIT_COMMITTER_DATE': ?at,
    },
  );
  if (result.exitCode != 0) {
    throw StateError('git ${args.join(' ')}: ${result.stderr}');
  }
  return '${result.stdout}'.trim();
}

/// Commits [message] on [branch] of [repository], made from the commit
/// checked out when it is new, at [at]: each of [files] written with its
/// text, or removed with null, and each of [moves] renamed, from its key
/// to its value, first. Given [beforeItMoves], [branch] moves to the commit
/// only once that is done with its hash: a hold it sets on what's read of
/// the commit stands before a follow of the branch can read it (S969); the
/// commit checked out is then its parent. Returns the commit's hash.
Future<String> commitChanges(
  String repository,
  String message, {
  required String branch,
  required String at,
  Map<String, String?> files = const {},
  Map<String, String> moves = const {},
  Future<void> Function(String commit)? beforeItMoves,
}) async {
  await gitIn(repository, ['checkout', '-q', '-B', branch]);
  for (final MapEntry(key: from, value: to) in moves.entries) {
    await Directory(
      '$repository/$to',
    ).parent.create(recursive: true);
    await gitIn(repository, ['mv', from, to]);
  }
  for (final MapEntry(key: path, value: text) in files.entries) {
    final file = File('$repository/$path');
    if (text == null) {
      await gitIn(repository, ['rm', '-q', path]);
    } else {
      await file.parent.create(recursive: true);
      await file.writeAsString(text);
      await gitIn(repository, ['add', path]);
    }
  }
  if (beforeItMoves != null) {
    return _commitTree(
      repository,
      message,
      branch: branch,
      at: at,
      tree: await gitIn(repository, ['write-tree']),
      parent: 'HEAD',
      beforeItMoves: beforeItMoves,
    );
  }
  await gitIn(repository, [
    'commit',
    '-q',
    '--allow-empty',
    '-m',
    message,
  ], at: at);
  return gitIn(repository, ['rev-parse', 'HEAD']);
}

/// Makes [tree] the commit [message] over [parent] in [repository], at
/// [at], and moves [branch] to it, no folder's files or index with it: only
/// from [was], when given, and once [beforeItMoves], given the commit's hash,
/// is done. Returns that hash.
Future<String> _commitTree(
  String repository,
  String message, {
  required String branch,
  required String at,
  required String tree,
  required String parent,
  String? was,
  Future<void> Function(String commit)? beforeItMoves,
}) async {
  final commit = await gitIn(repository, [
    'commit-tree',
    tree,
    '-p',
    parent,
    '-m',
    message,
  ], at: at);
  await beforeItMoves?.call(commit);
  await gitIn(repository, ['update-ref', 'refs/heads/$branch', commit, ?was]);
  return commit;
}

/// Commits [message] on [branch] of [repository] as a push to it does,
/// checked out nowhere, at [at]: each of [files] written with its text in
/// an index of its own, so no folder's work moves as it's made, and the
/// branch moved to it at once (S665). Returns the commit's hash.
Future<String> commitOn(
  String repository,
  String message, {
  required String branch,
  required String at,
  required Map<String, String> files,
}) async {
  final folder = await Directory.systemTemp.createTemp('index.');
  try {
    final index = {'GIT_INDEX_FILE': '${folder.path}/index'};
    Future<String> git(List<String> args) async {
      final result = await Starts.here.run(
        'git',
        [
          '-C',
          repository,
          '-c',
          'user.name=Test',
          '-c',
          'user.email=test@example.com',
          ...args,
        ],
        environment: {
          ...scratchGit,
          ...index,
        },
      );
      if (result.exitCode != 0) {
        throw StateError('git ${args.join(' ')}: ${result.stderr}');
      }
      return '${result.stdout}'.trim();
    }

    final was = await git(['rev-parse', branch]);
    await git(['read-tree', was]);
    for (final MapEntry(key: path, value: text) in files.entries) {
      final written = File('${folder.path}/text')..writeAsStringSync(text);
      final blob = await git(['hash-object', '-w', written.path]);
      await git(['update-index', '--add', '--cacheinfo', '100644,$blob,$path']);
    }
    return await _commitTree(
      repository,
      message,
      branch: branch,
      at: at,
      tree: await git(['write-tree']),
      parent: was,
      was: was,
    );
  } finally {
    await takeAway(folder);
  }
}

/// [count] numbered lines, as `line 1` to `line 5`, each ended by a
/// newline, with [replaced] in place of the lines it numbers.
String numberedLines(int count, {Map<int, String> replaced = const {}}) => [
  for (var line = 1; line <= count; line++)
    '${replaced[line] ?? 'line $line'}\n',
].join();

/// A git for a test that holds one read of a file's text (S117): [git], a
/// script in a scratch folder gone after the test, run with
/// [environment], is git's own, except that the first
/// `git cat-file blob <commit>:<path>` naming what [hold] names waits
/// until [release], [held] once it does, its process noted ([heldEnded]).
/// A `git cat-file --batch` reads
/// its objects as they're asked, each noted in [calls] as
/// `cat-file --batch <name>`, and the first one a hold names, or the next
/// one when the hold names `--batch`, waits so too, before git reads it
/// (S205): as a review reads its objects through one long-lived batch.
/// Every call naming last what [fail] names fails (S517), and every one
/// naming last what [holdEach] names waits until [release] (S668).
final class HeldGit {
  HeldGit._(this._folder);

  final String _folder;

  /// Makes one, released and gone after the test or group that made it.
  static Future<HeldGit> make() async {
    final folder = await Directory('/dev/shm').createTemp('held-git.');
    final held = HeldGit._(folder.path);
    addTearDown(() async {
      await held.release();
      await takeAway(folder);
    });
    await putExecutable(
      '${folder.path}/git',
      '#!/bin/sh\n'
          '# git, each call noted in "calls"; but the first call whose last\n'
          '# argument "armed" names, as a blob\'s read or an archive\'s commit,\n'
          '# or a listing of the blobs of the commit it names as\n'
          '# list:<commit>, waits for "go"; and the first whose last argument\n'
          '# "answered" names runs, then waits for "go" before it gives what it\n'
          '# read, deaf to SIGTERM as it waits once "deaf" is there.\n'
          'printf "%s\\n" "\$*" >> "\$RUDDR_HOLD/calls"\n'
          'for last; do :; done\n'
          'printf "%s %s\\n" "\$\$" "\$last" >> "\$RUDDR_HOLD/pids"\n'
          '# A batch: each object asked, noted, waits when a hold names it, or\n'
          '# names --batch, before git reads it.\n'
          'case " \$* " in\n'
          '  *" cat-file --batch "*)\n'
          '    while IFS= read -r name; do\n'
          '      printf "cat-file --batch %s\\n" "\$name" >> "\$RUDDR_HOLD/calls"\n'
          '      for hold in armed answered; do\n'
          '        named=\$(cat "\$RUDDR_HOLD/\$hold" 2>/dev/null)\n'
          '        if [ -n "\$named" ] &&\n'
          '            { [ "\$named" = "\$name" ] || [ "\$named" = --batch ]; } &&\n'
          '            mv "\$RUDDR_HOLD/\$hold" "\$RUDDR_HOLD/taken" 2>/dev/null; then\n'
          '          echo \$\$ > "\$RUDDR_HOLD/held"\n'
          '          while [ -d "\$RUDDR_HOLD" ] && [ ! -e "\$RUDDR_HOLD/go" ]; do\n'
          '            sleep 0.01\n'
          '          done\n'
          '        fi\n'
          '      done\n'
          '      printf "%s\\n" "\$name"\n'
          '    done | git "\$@"\n'
          '    exit \$?\n'
          '    ;;\n'
          'esac\n'
          '# Every call whose last argument "failing" names fails, as git does\n'
          '# on a path it can\'t read.\n'
          'failing=\$(cat "\$RUDDR_HOLD/failing" 2>/dev/null)\n'
          'if [ -n "\$failing" ] && [ "\$last" = "\$failing" ]; then\n'
          '  if [ -e "\$RUDDR_HOLD/unreached" ]; then\n'
          '    ms=\$(wc -l < "\$RUDDR_HOLD/calls")\n'
          '    echo "fatal: Failed to connect to github.com port 443 after \$ms ms" >&2\n'
          '    exit 128\n'
          '  fi\n'
          '  echo "fatal: no such path \$last" >&2\n'
          '  exit 128\n'
          'fi\n'
          'after=\$(cat "\$RUDDR_HOLD/answered" 2>/dev/null)\n'
          '# One a command names alone, when "answered-by" names one.\n'
          'by=\$(cat "\$RUDDR_HOLD/answered-by" 2>/dev/null)\n'
          'if [ -n "\$by" ]; then\n'
          '  case " \$* " in *" \$by "*) ;; *) after= ;; esac\n'
          'fi\n'
          'if [ -n "\$after" ] && [ "\$last" = "\$after" ] &&\n'
          '    mv "\$RUDDR_HOLD/answered" "\$RUDDR_HOLD/taken" 2>/dev/null; then\n'
          '  git "\$@" > "\$RUDDR_HOLD/answer"\n'
          '  status=\$?\n'
          '  if [ -e "\$RUDDR_HOLD/deaf" ]; then trap "" TERM; fi\n'
          '  echo \$\$ > "\$RUDDR_HOLD/held"\n'
          '  while [ -d "\$RUDDR_HOLD" ] && [ ! -e "\$RUDDR_HOLD/go" ]; do\n'
          '    sleep 0.01\n'
          '  done\n'
          '  cat "\$RUDDR_HOLD/answer"\n'
          '  exit \$status\n'
          'fi\n'
          '# Every call whose last argument "each" names waits for "go".\n'
          'each=\$(cat "\$RUDDR_HOLD/each" 2>/dev/null)\n'
          'if [ -n "\$each" ] && [ "\$last" = "\$each" ]; then\n'
          '  echo \$\$ > "\$RUDDR_HOLD/held"\n'
          '  while [ -d "\$RUDDR_HOLD" ] && [ ! -e "\$RUDDR_HOLD/go" ]; do\n'
          '    sleep 0.01\n'
          '  done\n'
          'fi\n'
          'listed=\n'
          'case " \$* " in\n'
          '  *" --name-only "*) ;;\n'
          '  *" ls-tree "*) listed="list:\$last" ;;\n'
          'esac\n'
          'held=\$(cat "\$RUDDR_HOLD/armed" 2>/dev/null)\n'
          'if [ -n "\$held" ] &&\n'
          '    { [ "\$last" = "\$held" ] || [ "\$listed" = "\$held" ]; } &&\n'
          '    mv "\$RUDDR_HOLD/armed" "\$RUDDR_HOLD/taken" 2>/dev/null; then\n'
          '  echo \$\$ > "\$RUDDR_HOLD/held"\n'
          '  while [ -d "\$RUDDR_HOLD" ] && [ ! -e "\$RUDDR_HOLD/go" ]; do\n'
          '    sleep 0.01\n'
          '  done\n'
          'fi\n'
          'exec git "\$@"\n',
    );
    return held;
  }

  /// The script to run as git.
  String get git => '$_folder/git';

  /// What it runs with, beside git's own.
  Map<String, String> get environment => {'RUDDR_HOLD': _folder};

  /// Holds the next read of [path]'s text at [commit], as `git show`
  /// reads it, or a batch.
  Future<void> hold(String commit, String path) =>
      File('$_folder/armed').writeAsString('$commit:$path');

  /// Holds the next listing of [commit]'s blobs (S172), as a review reads
  /// the first text it needs at that commit, a fold's or an ask's.
  Future<void> holdListing(String commit) =>
      File('$_folder/armed').writeAsString('list:$commit');

  /// Holds the next export of [commit]'s files, as a review's base folder
  /// is written (`git archive`, its last argument the commit).
  Future<void> holdExport(String commit) =>
      File('$_folder/armed').writeAsString(commit);

  /// Holds the next call whose last argument is [last], as `index` names
  /// a working tree's index when its follow asks git for its path (S130);
  /// for `--batch`, the next object a batch reads, and for an object's
  /// name, as a blob's id, its next read by a batch (S205).
  Future<void> holdLast(String last) =>
      File('$_folder/armed').writeAsString(last);

  /// Holds every call from now on whose last argument is [last], until
  /// [release]d, whoever makes it: as git slow to say what is on main
  /// holds the server's follow of main as much as a show (S668), so no
  /// call one of them had under way takes a hold meant for the other.
  Future<void> holdEach(String last) =>
      File('$_folder/each').writeAsString(last);

  /// Holds what the next call whose last argument is [last] answers, git
  /// run already: it's given once [release]d, as a read of a state that
  /// has moved on since (S185), such as a listing of the worktrees with
  /// `-z`. For `--batch`, the next object a batch reads waits before git
  /// reads it (S205): an object read by its id reads the same either way.
  /// With [command], the next such call of that git command alone, as a
  /// file's `blame` after its `check-ignore` (S517).
  Future<void> holdAnswer(String last, {String? command}) async {
    if (command != null) {
      await File('$_folder/answered-by').writeAsString(command);
    }
    await File('$_folder/answered').writeAsString(last);
  }

  /// Holds what the next call whose last argument is [last] answers, as
  /// [holdAnswer] does, its process deaf to SIGTERM as it waits (S229), as
  /// a git that doesn't end on it: SIGKILL alone ends it before [release].
  Future<void> holdAnswerDeaf(String last) async {
    await File('$_folder/deaf').writeAsString('');
    await holdAnswer(last);
  }

  /// Fails every call from now on whose last argument is [last], as git
  /// does on a path it can't read: status 128, its words on stderr (S517),
  /// as each blame of a file, forward and in reverse, names it last.
  Future<void> fail(String last) =>
      File('$_folder/failing').writeAsString(last);

  /// Fails every call from now on whose last argument is [last], as git's
  /// fetch does with GitHub out of its reach (S712): in new words each time,
  /// "Failed to connect to github.com port 443 after 134 ms", as curl counts
  /// how long it tried.
  Future<void> failToConnect(String last) async {
    await File('$_folder/unreached').writeAsString('');
    await fail(last);
  }

  /// Whether the read held waits.
  bool get held => File('$_folder/held').existsSync();

  /// Whether the call held ended (S229): its process, the one that waits
  /// for [release], is gone, its answer given or its git stopped. False
  /// while none was held.
  bool get heldEnded {
    final held = File('$_folder/held');
    if (!held.existsSync()) return false;
    final pid = held.readAsStringSync().trim();
    return pid.isNotEmpty && !Directory('/proc/$pid').existsSync();
  }

  /// Each call made through it, its arguments as one line, in order.
  Future<List<String>> calls() async {
    final noted = File('$_folder/calls');
    return await noted.exists() ? noted.readAsLines() : const <String>[];
  }

  /// Whether a call whose last argument is [last] was made, and each such
  /// ended, its process gone (S911).
  Future<bool> ran(String last) async {
    final noted = File('$_folder/pids');
    if (!await noted.exists()) return false;
    final pids = [
      for (final line in await noted.readAsLines())
        if (line.split(' ') case [
          final pid,
          ...final words,
        ] when words.join(' ') == last)
          pid,
    ];
    return pids.isNotEmpty &&
        !pids.any((pid) => Directory('/proc/$pid').existsSync());
  }

  /// How many `git cat-file --batch` were started through it (S205).
  Future<int> batchesStarted() async => [
    for (final call in await calls())
      if (call.endsWith(' cat-file --batch')) call,
  ].length;

  /// Lets the read held go on.
  Future<void> release() async {
    if (await Directory(_folder).exists()) {
      await File('$_folder/go').writeAsString('');
    }
  }
}

/// A hook in a repository, git's `reference-transaction`, that holds its
/// next move of a ref to a commit once git has prepared it, until
/// [release]d (S691): as `git reset --hard` has written the files and the
/// index of where it goes, and not yet moved the branch there.
final class HeldRefMove {
  HeldRefMove._(this._folder);

  final String _folder;

  /// Holds [repository]'s next move of [ref], in full, to [to]; released,
  /// its hook's folder gone, after the test or group that made it.
  static Future<HeldRefMove> make(
    String repository, {
    required String ref,
    required String to,
  }) async {
    final folder = await Directory('/dev/shm').createTemp('held-ref.');
    final held = HeldRefMove._(folder.path);
    addTearDown(() async {
      await held.release();
      await takeAway(folder);
    });
    await File('${folder.path}/armed').writeAsString('$to $ref');
    final hooks = await Directory(
      '$repository/.git/hooks',
    ).create(recursive: true);
    await putExecutable(
      '${hooks.path}/reference-transaction',
      '#!/bin/sh\n'
          'hold=${folder.path}\n'
          r'''
# The move "armed" names, as "<commit> <ref>", waits for "go" once git
# prepared it, the files and the index it wrote before it already there.
[ "$1" = prepared ] || exit 0
while read -r old new ref; do
  if [ "$new $ref" = "$(cat "$hold/armed" 2>/dev/null)" ] &&
      mv "$hold/armed" "$hold/taken" 2>/dev/null; then
    while [ -d "$hold" ] && [ ! -e "$hold/go" ]; do
      sleep 0.01
    done
  fi
done
exit 0
''',
    );
    return held;
  }

  /// Lets the move held go on, and none after it hold.
  Future<void> release() async {
    if (await Directory(_folder).exists()) {
      await File('$_folder/go').writeAsString('');
    }
  }
}

/// Moves [branch], checked out in [repository], to a new commit of
/// [message] at [at] over [parent], holding the files of [like], a commit:
/// the branch first, then, once [read] waited for a read of it there, its
/// files and its index (S691). So no read finds them over [parent], as one
/// that began before the branch moved would. Returns the commit's hash.
Future<String> commitBranchFirst(
  String repository,
  String message, {
  required String branch,
  required String at,
  required String parent,
  required String like,
  required Future<void> Function() read,
}) async {
  final commit = await _commitTree(
    repository,
    message,
    branch: branch,
    at: at,
    tree: '$like^{tree}',
    parent: parent,
  );
  await read();
  await gitIn(repository, ['reset', '-q', '--hard']);
  return commit;
}

/// The folders' watches the decisions' follows make (S130), each the
/// folder's own [Directory.watch], counted as they start and end, the next
/// end held when armed: a test's stop of the server can come while one
/// waits. Released after the test or group that made it.
final class HeldWatches {
  HeldWatches() {
    addTearDown(release);
  }

  var _started = 0;
  var _ended = 0;
  Completer<void>? _armed;
  Completer<void>? _holding;

  /// How many watches started, and how many ended.
  int get started => _started;
  int get ended => _ended;

  /// Whether the end held waits.
  bool get held => _holding != null;

  /// What the decisions watch a folder with.
  Stream<FileSystemEvent> watch(Directory folder) {
    _started++;
    StreamSubscription<FileSystemEvent>? watching;
    late final StreamController<FileSystemEvent> events;
    events = StreamController<FileSystemEvent>(
      onListen: () {
        watching = folder.watch().listen(
          events.add,
          onError: events.addError,
          onDone: events.close,
        );
      },
      onCancel: () async {
        await watching?.cancel();
        if (_armed case final go?) {
          _armed = null;
          _holding = go;
          await go.future;
        }
        _ended++;
      },
    );
    return events.stream;
  }

  /// Holds the next watch's end until [release].
  void holdNextEnd() => _armed = Completer<void>();

  /// Lets the end held go on, and none after it hold.
  void release() {
    final holding = _holding ?? _armed;
    _armed = null;
    _holding = null;
    if (holding != null && !holding.isCompleted) holding.complete();
  }
}

/// A bare repository of its own, as GitHub keeps a PR's repository, gone
/// after the test or group that made it. Returns its path.
Future<String> bareRepository() async {
  final parent = await Directory('/dev/shm').createTemp('bare.');
  addTearDown(() => parent.delete(recursive: true));
  final path = '${parent.path}/rocket-sled.git';
  await Directory(path).create();
  await gitIn(path, ['init', '-q', '--bare']);
  return path;
}

/// Pushes [commit] of [repository] to [bare] as its ref [ref], as
/// `refs/heads/main` or GitHub's `refs/pull/7/head`.
Future<void> pushTo(
  String repository,
  String bare,
  String commit,
  String ref,
) => gitIn(repository, ['push', '-q', '--force', bare, '$commit:$ref']);
