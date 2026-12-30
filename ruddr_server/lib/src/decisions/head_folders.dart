part of 'decision_service.dart';

/// The folders the reviews' languages read their heads in (S162, S875): a
/// PR's worktree at its head, a local branch's that's checked out nowhere,
/// and a team's unit's, each made by Ruddr and holding none of what a
/// `dart pub get` writes. What a review shows is read from git and waits for
/// none of this: only what a language's server answers does ([ready]).
///
/// **One folder's states** ([_HeadFolder]), each head asked of it ([ask]) in
/// turn:
///
///     asked ─► made ─► its packages, each: waits ─► runs ─► ended ─► put back ─► whole
///       ▲        └─► your word ─┘ ([_WhoseCode])                       │
///       └── another head is asked: what runs is stopped first ◄────────┘
///
/// - **Made**: its worktree stands at the head, in its clone's line, which
///   holds nothing else of it. One that can't be is said, and why, until it's
///   asked again: by you ([again]; S933), or as its review is read again.
/// - **Your word**: what a pull request brings from somebody you don't work with
///   runs nothing until you say so ([_WhoseCode]; S961). Its packages are named,
///   and none begins; its folder is yours to open meanwhile. A stop leaves it
///   there, for the next server.
/// - **Its packages**: at each package root of a file the review changes
///   whose language has one, its configuring runs once, offline
///   ([Language.configuring]), [atOnce] at a time over every folder: the one
///   a file is asked of goes first, beside those that run ([ready], [first]).
///   One that holds the configuration runs nothing. One that fails is said,
///   and why, and its files are read without it, until you try it again, which
///   may download what it lacks ([again]; L725).
/// - **Put back** ([ReviewGit.putBack]): what git tracks or doesn't ignore,
///   as it was made, once every one of its packages ended or was stopped.
/// - **Whole**: it's yours to open and to edit from here on. Nothing of
///   Ruddr's writes in it again until its review has another head, neither a
///   base that moves alone nor a restart.
///
/// **A server started again** goes on from what it finds: a note beside the
/// folder ([_noteOf]), there from its first write to the last, says what was
/// under way. With none, a folder at its head is whole, whatever you changed
/// in it: nothing runs there, and nothing is put back. With one, what the
/// packages' runs had written is put back first, and those left run.
///
/// The same head asked again is the one under way, or done: nothing is
/// prepared twice.
final class _HeadFolders {
  _HeadFolders(this._reviews);

  final ReviewService _reviews;

  DecisionService get _decisions => _reviews._decisions;

  /// How many packages are prepared at once, over every folder: each takes a
  /// core and the disk, which the agents need too.
  static const atOnce = 2;

  /// Each folder as last asked, by its path.
  final _folders = <String, _HeadFolder>{};

  /// The packages that wait for their run, in the order their folders named
  /// them.
  final _waiting = <_HeadPackage>[];
  var _running = 0;

  /// Counts the asks for a file's package, so the last asked goes first.
  var _asks = 0;
  var _closed = false;

  /// The folder at [path] as last asked; null for none since the server
  /// started.
  _HeadFolder? operator [](String path) => _folders[path];

  /// Has [layout]'s folder, at [path], made and its packages prepared, unless
  /// it's that already, or under way. With [made], it was just made so; with
  /// [resumes], it was by a server before, and only what that one left under
  /// way is done. Returns whether that begins now: each review that reads it is
  /// told how it goes from there. Where it doesn't, nothing more of it may come,
  /// as where another review of the same head had it made: who asked tells where
  /// it stands (S1003).
  bool ask(
    String path,
    _HeadLayout layout, {
    bool made = false,
    bool resumes = false,
  }) {
    if (_closed) return false;
    _ClonesAtRest.neededAgain(path);
    final before = _folders[path];
    if (before != null &&
        before.layout.head == layout.head &&
        !before.failed &&
        !before.stopped) {
      return false;
    }
    final stood = !made && isThere(path, of: before);
    before?.stop();
    final folder = _folders[path] = _HeadFolder(path, layout, stood: stood);
    folder.done = _prepare(
      folder,
      after: before?.done,
      made: made,
      resumes: resumes,
    );
    return true;
  }

  /// Has the folder at [path] made once more where it couldn't be (S933).
  /// Where some of its packages couldn't be prepared, those alone are, by
  /// what may download ([Configuring.againArguments]; L725): it stands as it
  /// is meanwhile, read as before, and the others stay prepared. Nothing for
  /// one with neither, for one still under way, and for one not asked since
  /// the server started.
  void again(String path) {
    final before = _folders[path];
    if (_closed || before == null || !before.ended || before.stopped) return;
    if (before.why != null) {
      ask(path, before.layout);
      return;
    }
    if (!before.packages.any((package) => package.why != null)) return;
    _ClonesAtRest.neededAgain(path);
    final folder = _folders[path] = _HeadFolder(
      path,
      before.layout,
      stood: true,
      again: true,
      earlier: before.packages,
    );
    folder.done = _prepare(
      folder,
      after: before.done,
      made: true,
      resumes: false,
    );
  }

  /// Whether there's a folder at [path] to open: one that's whole, or was at
  /// an earlier head while the next is laid out there; [of] this server's
  /// ask, its last unless given.
  bool isThere(String path, {_HeadFolder? of}) {
    final folder = of ?? _folders[path];
    if (folder != null) {
      return folder.stands || folder.ended && !folder.failed && !folder.stopped;
    }
    return Directory(path).existsSync() && !_noteOf(path).existsSync();
  }

  /// Whose code may run moved ([_WhoseCode.moved]): each folder whose packages
  /// waited for it, and may be prepared now, goes on.
  void letGo() {
    for (final MapEntry(key: path, value: folder) in _folders.entries) {
      if (folder.waits && _reviews._whose.mayRunIn(path)) {
        folder.word!.complete();
      }
    }
  }

  /// Stops what's under way in the folder at [path], and gives it back once
  /// nothing of it runs there: for one that makes it itself, or a review that
  /// closed, which another open goes on from. With [forgets], its folder goes.
  Future<void> leave(String path, {bool forgets = false}) async {
    final folder = _folders[path];
    if (folder != null) {
      folder.stop();
      // It stays till then, so one asked meanwhile waits for it.
      await folder.done;
      if (identical(_folders[path], folder)) _folders.remove(path);
    }
    if (!forgets) return;
    final note = _noteOf(path);
    if (note.existsSync()) await note.delete();
  }

  /// Done once the folder at [path] stands at its head, or couldn't be made;
  /// at once for one never asked.
  Future<void> made(String path) async {
    while (true) {
      final folder = _folders[path];
      if (folder == null) return;
      await folder.made.future;
      if (identical(_folders[path], folder)) return;
    }
  }

  /// Done once the package that holds [file], by its path in the folder at
  /// [path], is prepared, which goes before the others; with no [file], once
  /// all of them are. At once for a folder never asked, or a file of no
  /// package that's prepared.
  Future<void> ready(String path, [String? file]) async {
    while (true) {
      final folder = _folders[path];
      if (folder == null) return;
      if (file != null) first(path, file);
      await folder.listed.future;
      await (file == null ? folder.done : folder.packageOf(file)?.ended.future);
      if (identical(_folders[path], folder)) return;
    }
  }

  /// Whether [file], by its path in the folder at [path], can be read there
  /// now, its package prepared ([ready]).
  bool isReady(String path, String file) {
    final folder = _folders[path];
    if (folder == null) return isThere(path);
    return folder.listed.isCompleted &&
        (folder.packageOf(file)?.ended.isCompleted ?? true);
  }

  /// Has the package that holds [file], by its path in the folder at [path],
  /// go before those that wait, as the file in front of you.
  void first(String path, String file) {
    final folder = _folders[path];
    if (folder == null) return;
    folder.asked[file] = ++_asks;
    folder.packageOf(file)?.asked = _asks;
    _next();
  }

  /// Stops what's under way, and waits for it to end.
  Future<void> close() async {
    _closed = true;
    for (final folder in _folders.values) {
      folder.stop();
    }
    _waiting.clear();
    await Future.wait([for (final folder in _folders.values) folder.done]);
  }

  Future<void> _prepare(
    _HeadFolder folder, {
    required Future<void>? after,
    required bool made,
    required bool resumes,
  }) async {
    final _HeadFolder(:path, :layout) = folder;
    try {
      await after;
      if (folder.stopped) return;
      if (!made) {
        final left = await _leftOf(path);
        final stands = resumes || await _standsAt(path, layout.at);
        if (stands && left == null) {
          // Whole already: what's in it since is yours.
          folder.made.complete();
          return;
        }
        folder.begun = true;
        _reviews._folderMoved(path);
        if (!stands || left == null || !await _goesOn(folder, left)) {
          if (resumes) {
            // What its review knows can't lay it out: its round's next read
            // does.
            folder.failed = true;
            return;
          }
          await _note(path, _HeadStep.folder, layout.head);
          await _layOut(layout);
        }
      }
      folder.begun = true;
      await _note(path, _HeadStep.packages, layout.head);
      if (folder.stopped) return;
      folder.made.complete();
      _reviews._folderMoved(path);
      await _packagesOf(folder);
      if (!folder.stopped) await _noteOf(path).delete();
    } on Object catch (error) {
      folder
        ..failed = true
        ..why = _whyNot(error);
      _decisions._log('$path: its code\'s folder not made: $error');
    } finally {
      folder.end();
      if (!folder.stopped) {
        _reviews._folderMoved(path, whole: !folder.stands && !folder.failed);
      }
    }
  }

  /// Why a folder couldn't be made, in one line for people (S933), from the
  /// [error] its making ended with: git's words, or the system's.
  static String _whyNot(Object error) => switch (error) {
    TookTooLong(:final limit) => tookTooLongLine(limit),
    ProcessException(:final executable) => didNotStartLine(executable),
    FileSystemException(:final message, :final osError) => faultLineOf(
      osError?.message ?? message,
      _unmade,
    ),
    ReviewWorktreeException(:final message) ||
    ReviewGitException(:final message) => faultLineOf(
      message.replaceAll(_gitSays, ''),
      _unmade,
    ),
    _ => 'Something went wrong as it was made.',
  };

  /// What git begins a failure's line with.
  static final _gitSays = RegExp('^(?:fatal|error): ', multiLine: true);

  /// How git and the system say what keeps a folder from being made.
  static const List<Fault> _unmade = [
    (
      line: 'No space left on device|Disk quota exceeded',
      told: "There's no room left for it on this PC",
    ),
    (
      line: 'Permission denied|Read-only file system',
      told: "Ruddr can't write where it goes",
    ),
    (
      line: r"^'(.+)' already exists\.?$",
      told: r'Something named $1 already stands where it goes',
    ),
  ];

  /// Has the folder at [path], one of the server's clones' that nobody needs
  /// (S863), be laid out by the next ask of it, as it won't hold its head's
  /// files from here on. Nothing of it is under way ([leave]).
  Future<void> rest(String path, String head) =>
      _note(path, _HeadStep.folder, head);

  /// Whether the folder at [path] is to be laid out by the next ask of it: at
  /// rest ([rest]), or cut off as it was made.
  Future<bool> isUnlaid(String path) async => switch (await _leftOf(path)) {
    final left? => !left.isMade,
    null => false,
  };

  /// Where what's under way in the folder at [path] is noted, beside it: its
  /// step, its head, and what it holds as made once its packages are to run
  /// ([_note]).
  static File _noteOf(String path) => File('$path$making');

  /// What the name of a folder's note ends with, after the folder's own.
  static const making = '.making';

  static Future<void> _note(
    String path,
    _HeadStep step,
    String head, [
    String? prepared,
  ]) async {
    final note = _noteOf(path);
    await note.parent.create(recursive: true);
    await note.writeAsString(
      '${[step.name, head, ?prepared].join(' ')}\n',
      flush: true,
    );
  }

  /// What a server before, or a stop, left under way in the folder at [path];
  /// null for nothing. A note that says nothing it knows is of a folder half
  /// made.
  static Future<_HeadLeft?> _leftOf(String path) async {
    final note = _noteOf(path);
    if (!note.existsSync()) return null;
    final words = (await note.readAsString()).trim().split(' ');
    return (
      isMade: words.first == _HeadStep.packages.name,
      head: words.elementAtOrNull(1),
      prepared: words.elementAtOrNull(2),
    );
  }

  /// Whether [folder] goes on from what was [left] of it: made at its head,
  /// with what its packages' runs wrote in it by then put back.
  Future<bool> _goesOn(_HeadFolder folder, _HeadLeft left) async {
    if (!left.isMade || left.head != folder.layout.head) return false;
    final prepared = left.prepared;
    if (prepared == null) return true;
    try {
      await _reviews._git.putBack(
        folder.path,
        prepared,
        (await _reviews._git.commitOf(folder.path, 'HEAD'))!,
        store: _reviews._store,
      );
      return true;
    } on Object catch (error) {
      _decisions._log('${folder.path}: not put back as prepared: $error');
      return false;
    }
  }

  /// Whether the folder at [path] is at commit [at].
  Future<bool> _standsAt(String path, String at) async {
    if (!await Directory(path).exists()) return false;
    try {
      return await _reviews._git.commitOf(path, 'HEAD') == at;
    } on ReviewGitException {
      return false;
    }
  }

  /// Makes the folder [layout] says, in its clone's line for one of the
  /// server's, where none of its files' hooks runs ([ReviewGit.letNoHookRun]);
  /// [afresh], once the one there is removed.
  Future<void> _layOut(_HeadLayout layout, {bool afresh = false}) {
    final _HeadLayout(:repository, :name, :what) = layout;
    Future<void> make() async {
      if (layout.inClone) await _reviews._clone.letNoHookRun(repository);
      if (afresh) {
        await _reviews._worktrees.removeAt(repository, name, what: what);
      }
      await _reviews._worktrees.prepareAt(
        repository,
        name,
        layout.at,
        patches: layout.patches,
        generators: layout.generators,
        what: what,
      );
    }

    return layout.inClone ? _reviews._inClone(repository, make) : make();
  }

  /// Prepares [folder]'s packages, once they may be ([_WhoseCode]), then puts it
  /// back as it was made. One that can't be put back is made again, with nothing
  /// run there: its servers answer from the files they open, as after a failed
  /// run.
  Future<void> _packagesOf(_HeadFolder folder) async {
    final roots = await _rootsOf(folder);
    if (roots.isEmpty || folder.stopped) return;
    folder.list([
      // Those prepared before, as the ones that failed are again.
      for (final each in folder.earlier)
        if (!roots.containsKey(each.dir))
          _HeadPackage(folder, each.dir, each.language)..end(),
      for (final MapEntry(key: dir, value: language) in roots.entries)
        _HeadPackage(folder, dir, language),
    ]);
    if (!_reviews._whose.mayRunIn(folder.path)) {
      await _reviews._whose.learn();
      if (folder.stopped) return;
    }
    if (!_reviews._whose.mayRunIn(folder.path)) {
      final stood = folder.stands;
      final word = folder.word = Completer<void>();
      _reviews._folderMoved(folder.path, whole: !stood);
      await word.future;
      if (folder.stopped) return;
    }
    final git = _reviews._git;
    final String head;
    final String prepared;
    try {
      head = (await git.commitOf(folder.path, 'HEAD'))!;
      prepared =
          await git.notCommitted(
            folder.path,
            head,
            store: _reviews._store,
          ) ??
          head;
    } on Object catch (error) {
      // Nothing runs where nothing could put it back.
      _decisions._log(
        '${folder.path}: its head not taken, nothing run: $error',
      );
      return;
    }
    await _note(
      folder.path,
      _HeadStep.packages,
      folder.layout.head,
      prepared,
    );
    if (folder.stopped) return;
    _waiting.addAll(
      folder.packages.where((package) => !package.ended.isCompleted),
    );
    _next();
    _reviews._folderMoved(folder.path);
    await Future.wait([
      for (final package in folder.packages) package.ended.future,
    ]);
    // Stopped too, so nothing they wrote is left in it for the next start.
    try {
      await git.putBack(folder.path, prepared, head, store: _reviews._store);
    } on Object catch (error) {
      _decisions._log('${folder.path}: not put back as prepared: $error');
      if (!folder.stopped && !folder.layout.resumed) {
        await _layOut(folder.layout, afresh: true);
      }
    }
    // What was read of them before they were there is read again.
    _reviews._servers.moved(folder.path);
  }

  /// The package roots in [folder] whose configuration isn't written, by
  /// their paths, each with its language: those of the files the review
  /// changes since its base, whose language has one.
  Future<Map<String, Language>> _rootsOf(_HeadFolder folder) async {
    final List<String> changed;
    try {
      changed = await _reviews._git.changedSince(
        folder.path,
        folder.layout.base,
      );
    } on ReviewGitException catch (error) {
      _decisions._log(
        '${folder.path}: its changes not read: ${error.message}',
      );
      return const {};
    }
    final roots = <String, Language>{};
    for (final path in changed) {
      final language = _decisions.languages.of(path);
      final configuring = language?.configuring;
      if (language == null || configuring == null) continue;
      for (var dir = _folderOf(path); ; dir = _folderOf(dir)) {
        if (await File(
          '${folder.path}/${_inFolder(dir, configuring.root)}',
        ).exists()) {
          // A member's configuration is its workspace's, written over it.
          if (dir.isNotEmpty &&
              await _isMember(folder.path, dir, configuring)) {
            continue;
          }
          if (!await File(
            '${folder.path}/${_inFolder(dir, configuring.writes)}',
          ).exists()) {
            roots[dir] ??= language;
          }
          break;
        }
        if (dir.isEmpty) break;
      }
    }
    return roots;
  }

  /// Whether the package at [dir] of the folder at [path] is a member of the
  /// one over it, which prepares it too ([Configuring.isMember]).
  static Future<bool> _isMember(
    String path,
    String dir,
    Configuring configuring,
  ) async {
    final isMember = configuring.isMember;
    if (isMember == null) return false;
    try {
      return isMember(
        await File('$path/$dir/${configuring.root}').readAsString(),
      );
    } on FileSystemException {
      return false;
    }
  }

  /// Starts the packages that wait, while fewer than [atOnce] run: the last
  /// one asked for first, then in their order. One that a file was asked of
  /// starts beside two that run, as you wait for it.
  void _next() {
    _waiting.removeWhere((package) => package.ended.isCompleted);
    while (!_closed && _waiting.isNotEmpty) {
      final package = _waiting.reduce((a, b) => b.asked > a.asked ? b : a);
      if (_running >= (package.asked > 0 ? atOnce + 1 : atOnce)) return;
      _waiting.remove(package);
      package.begun = true;
      _running++;
      unawaited(
        _run(package).whenComplete(() {
          _running--;
          package.end();
          if (!package.folder.stopped) {
            _reviews._folderMoved(package.folder.path);
          }
          _next();
        }),
      );
    }
  }

  /// Runs [package]'s language's configuring at its root, the one that may
  /// download as you tried it again. One that fails, or runs out of its time,
  /// is logged and said: [ReviewService.configureWithin] in all, or, as it may
  /// download, [ReviewService.configureQuietWithin] with nothing said.
  Future<void> _run(_HeadPackage package) async {
    final _HeadPackage(:folder, :dir, :language) = package;
    final configuring = language.configuring!;
    final (arguments, faults) = switch (configuring.againArguments) {
      final again? when folder.again => (again, configuring.againFaults),
      _ => (configuring.arguments, configuring.faults),
    };
    final downloads = folder.again && configuring.againArguments != null;
    final root = dir.isEmpty ? folder.path : '${folder.path}/$dir';
    final words = [language.command.first, ...arguments].join(' ');
    try {
      final run = await Process.start(
        language.command.first,
        arguments,
        workingDirectory: root,
        // Its git asks at no terminal, which a server has none of.
        environment: {...language.environment, 'GIT_TERMINAL_PROMPT': '0'},
      );
      package.began(run);
      _reviews._folderMoved(folder.path);
      // Each word one that may download says gives it its time again.
      final quiet = _decisions.quietWatch()..start();
      List<int> hears(List<int> said) {
        quiet.reset();
        return said;
      }

      final said = run.stderr
          .map(hears)
          .transform(systemEncoding.decoder)
          .join();
      run.stdout.listen(hears);
      final (code, all) = await endedWithin(
        run,
        downloads
            ? ReviewService.configureQuietWithin
            : ReviewService.configureWithin,
        // What it said counts too: a program it left can hold it open.
        () async {
          final code = await run.exitCode;
          return (code, code == 0 ? '' : await said);
        },
        executable: language.command.first,
        arguments: arguments,
        timer: (within, then) => downloads
            ? Timer.periodic(const Duration(seconds: 1), (looks) {
                if (quiet.elapsed < within) return;
                looks.cancel();
                then();
              })
            : Timer(within, then),
      );
      if (code == 0 || folder.stopped) return;
      package.why = faultLineOf(all, faults);
      _decisions._log('$root: `$words` failed: ${all.trim()}');
    } on TookTooLong catch (error) {
      if (folder.stopped) return;
      package.why = downloads
          ? wentQuietLine(error.limit)
          : tookTooLongLine(error.limit);
      _decisions._log('$root: `$words`: ${error.message}');
    } on ProcessException catch (error) {
      package.why = didNotStartLine(language.command.first);
      _decisions._log('$root: `$words` didn\'t run: ${error.message}');
    }
  }

  /// The folder holding [path], by its path from the same root; empty for
  /// the root's own.
  static String _folderOf(String path) =>
      path.contains('/') ? path.substring(0, path.lastIndexOf('/')) : '';

  /// [name] in folder [dir], both by their paths from the same root.
  static String _inFolder(String dir, String name) =>
      dir.isEmpty ? name : '$dir/$name';
}

/// What a head folder holds: the worktree [name] of [repository], at [at]
/// with [patches] applied ([ReviewWorktrees.prepareAt]), whose packages are
/// those of its files changed since [base].
final class _HeadLayout {
  const _HeadLayout({
    required this.repository,
    required this.name,
    required this.at,
    required this.base,
    required this.head,
    required this.what,
    this.patches = const [],
    this.generators = const [],
    this.inClone = true,
    this.resumed = false,
  });

  final String repository;
  final String name;
  final String at;
  final String base;

  /// The commit it holds the files of: [at], or a unit's round's, its patches
  /// over it.
  final String head;
  final FolderWorkView what;
  final List<String> patches;
  final List<LandGenerator> generators;

  /// Whether [repository] is a clone of the server's, whose writes go one at
  /// a time ([ReviewService._inClone]).
  final bool inClone;

  /// Whether a server before made it, by what this one doesn't know, as a
  /// unit's round's patches: it can't be laid out again from here.
  final bool resumed;
}

/// What's under way in a head folder, as its note says it.
enum _HeadStep { folder, packages }

/// What a head folder's note says was left of it: whether it was made at
/// [head], and the commit of what it held as made, once its packages were to
/// run.
typedef _HeadLeft = ({bool isMade, String? head, String? prepared});

/// One head folder as asked ([_HeadFolders]).
final class _HeadFolder {
  _HeadFolder(
    this.path,
    this.layout, {
    required this.stood,
    this.again = false,
    this.earlier = const [],
  });

  final String path;
  final _HeadLayout layout;

  /// Whether a folder stood whole at [path] as it was asked, at an earlier
  /// head's files or at this one's.
  final bool stood;

  /// Whether you tried its packages that failed again, which may download
  /// what they lack.
  final bool again;

  /// The packages it had, as those of them that failed are prepared again
  /// ([_HeadFolders.again]).
  final List<_HeadPackage> earlier;

  /// Done once it stands at its head, or won't.
  final made = Completer<void>();

  /// Done once its packages are known, or none will be.
  final listed = Completer<void>();

  /// Done once nothing of it runs any more.
  late final Future<void> done;

  /// Its packages, in the order of the files that need them.
  List<_HeadPackage> packages = const [];

  /// Done once its packages may run, for one that waits, or waited, for your
  /// word, or as it's stopped; null for one that never had to.
  Completer<void>? word;

  /// Whether its packages wait for your word.
  bool get waits => !(word?.isCompleted ?? true);

  /// Whether a folder stands whole at [path], whatever is under way: one did as
  /// it was asked, or it was yours to open while it waited for your word.
  bool get stands => stood || word != null;

  /// The files asked for, each with its place among all asks.
  final asked = <String, int>{};

  /// Whether there's anything to do for it, as it isn't whole already.
  var begun = false;

  /// Whether another head took its place, its review left it, or the server
  /// stops, before it was whole.
  var stopped = false;

  /// Whether it couldn't be made: the next ask makes it again.
  var failed = false;

  /// Why it couldn't be, in one line for people; null for one that was, or
  /// that its unit's next round makes.
  String? why;

  /// Whether nothing of it is left to do.
  var ended = false;

  /// The package of [packages] whose folder holds [file], the nearest over it.
  _HeadPackage? packageOf(String file) {
    _HeadPackage? nearest;
    for (final package in packages) {
      if (package.dir.isNotEmpty && !file.startsWith('${package.dir}/')) {
        continue;
      }
      if (nearest == null || package.dir.length > nearest.dir.length) {
        nearest = package;
      }
    }
    return nearest;
  }

  /// Its packages are [now], those of files asked for already before the
  /// rest.
  void list(List<_HeadPackage> now) {
    packages = now;
    for (final MapEntry(key: file, value: at) in asked.entries) {
      packageOf(file)?.asked = at;
    }
    listed.complete();
  }

  /// Stops its runs, and lets go of who waits for it: they wait for what took
  /// its place.
  void stop() {
    if (stopped || ended) return;
    stopped = true;
    if (waits) word!.complete();
    for (final package in packages) {
      package.stop();
    }
  }

  /// Nothing more of it comes, for whoever waits for one of its packages either.
  void end() {
    ended = true;
    for (final package in packages) {
      package.end();
    }
    if (!made.isCompleted) made.complete();
    if (!listed.isCompleted) listed.complete();
  }
}

/// A package of a head folder, prepared by its language's configuring at
/// [dir], its root's path there, empty for the folder's own.
final class _HeadPackage {
  _HeadPackage(this.folder, this.dir, this.language);

  final _HeadFolder folder;
  final String dir;
  final Language language;

  /// Done once its run ended, or won't begin.
  final ended = Completer<void>();

  /// Its place among the asks for a file; 0 for none.
  var asked = 0;

  /// Why it couldn't be prepared, in one line for people; null for one that
  /// was, or wasn't yet.
  String? why;

  /// Whether its run was begun: it ends as that does.
  var begun = false;
  Process? _process;

  /// Whether it runs now.
  bool get runs => begun && !ended.isCompleted;

  void began(Process process) {
    _process = process;
    if (folder.stopped) process.kill(ProcessSignal.sigkill);
  }

  /// Ends one that waits at once, and one that runs as its process does.
  void stop() {
    _process?.kill(ProcessSignal.sigkill);
    if (!begun) end();
  }

  void end() {
    if (!ended.isCompleted) ended.complete();
  }
}
