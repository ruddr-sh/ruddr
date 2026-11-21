import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import '../agents/outside_sessions.dart';
import '../generated/protocol.dart';
import '../reviews/review_git.dart';

/// A project as the disk's walk takes it: its id and its folder, the main
/// checkout's top.
typedef DiskProject = ({int id, String folder});

/// What [folder] holds on the disk, in bytes; null when it couldn't be
/// measured.
typedef Sizer = Future<int?> Function(String folder);

/// Where the disk goes, by project (S144; machine.md, Where it's kept),
/// sizes only, never what's in a file.
///
/// - **Each project:** its folder, the main checkout; its worktrees, as
///   `git worktree list` names them, wherever they sit, each with its
///   branch; Ruddr's lands and reviews, the checkouts it makes in the
///   project's `.ruddr/`; its agents' scratchpads, Claude's scratch folder
///   under its temporary folder for each of the project's folders; and
///   their sessions, Claude's transcripts under its `projects/` for each of
///   those folders, and Codex's rollouts whose folder is one of them or
///   inside one. A rollout's folder is read once, from its first line, and
///   kept by file. A part inside another counts as its own only.
/// - **Ruddr:** its own data folder.
/// - **The rest:** where WSL runs inside Windows, what WSL uses inside its
///   disk less the projects and Ruddr, C:'s used space less WSL's image,
///   and what the image holds beyond what WSL uses; on a machine of its
///   own, its main disk's used space less the projects and Ruddr.
///
/// Each folder is measured by [sizeOf], one at a time: by default `du`,
/// at the lowest CPU and I/O priority, which reads each file's size and no
/// file, follows no link, and stays on the folder's own disk. A walk runs
/// every [every], on a [watch] whose last reading is older than [stale],
/// and on [measure]; one at a time, a walk asked for while one runs being
/// that one. The reading is kept with its time, until the server stops.
final class DiskService {
  DiskService({
    required this.projects,
    required this.dataFolder,
    required this.machine,
    required this.inVm,
    this.claudeHome,
    this.claudeTemp,
    this.codexHome,
    ReviewGit? git,
    Sizer? sizeOf,
    Future<int?> Function()? diskUsed,
    Duration? every,
    Duration? stale,
    DateTime Function()? now,
    void Function(String message)? log,
  }) : git = git ?? ReviewGit(),
       sizeOf = sizeOf ?? Du().sizeOf,
       diskUsed = diskUsed ?? mainDiskUsed,
       every = every ?? const Duration(hours: 1),
       stale = stale ?? const Duration(minutes: 10),
       _now = now ?? DateTime.now,
       _log = log ?? ((_) {});

  /// The projects now, in the order they were made.
  final Future<List<DiskProject>> Function() projects;

  /// Ruddr's own data folder (S137).
  final String dataFolder;

  /// The machine's figures now, for Windows' C: and WSL's disk image.
  final Machine Function() machine;

  /// Whether WSL runs this server inside Windows.
  final bool inVm;

  /// Claude's home, whose `projects/` holds its transcripts by folder; null
  /// measures no Claude sessions.
  final String? claudeHome;

  /// Claude's temporary folder, `claude-<uid>`, which holds its scratch
  /// folders by folder; null measures no scratchpads.
  final String? claudeTemp;

  /// Codex's home, whose `sessions/` holds its rollouts; null measures no
  /// Codex sessions.
  final String? codexHome;

  /// The git that lists a project's worktrees, as Files lists them.
  final ReviewGit git;

  /// What a folder holds, as [Du] measures it.
  final Sizer sizeOf;

  /// The main disk's used space, as [mainDiskUsed] reads it: WSL's own disk
  /// where WSL runs inside Windows.
  final Future<int?> Function() diskUsed;

  /// How often a walk runs in the background.
  final Duration every;

  /// How old a reading may be for [watch] to send it with no walk after.
  final Duration stale;

  final DateTime Function() _now;
  final void Function(String message) _log;

  /// The folder Ruddr's lands and reviews are made in, in a repository's
  /// main checkout (`ReviewWorktrees.folder`).
  static const checkouts = '.ruddr';

  DiskReading? _reading;
  Future<void>? _walking;
  Timer? _timer;
  var _closed = false;
  final _changes = StreamController<DiskEvent>.broadcast();

  /// Each rollout's folder, as its first line named it, by its path.
  final _rolloutFolders = <String, String>{};

  /// The last reading; null before the first walk ended.
  DiskReading? get reading => _reading;

  /// Whether a walk runs now.
  bool get measuring => _walking != null;

  /// Starts the walks every [every].
  void start() {
    _timer ??= Timer.periodic(every, (_) => unawaited(measure()));
  }

  /// Stops the walks and ends the streams.
  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    _timer?.cancel();
    await _changes.close();
  }

  /// The last reading, first, then each new one; with a walk at once when
  /// there's none, or the last is older than [stale], as when Disk opens.
  Stream<DiskEvent> watch() {
    StreamSubscription<DiskEvent>? changes;
    late final StreamController<DiskEvent> controller;
    controller = StreamController<DiskEvent>(
      onListen: () {
        final reading = _reading;
        if (reading != null) {
          controller.add(DiskEvent(kind: DiskEventKind.reading, disk: reading));
        }
        changes = _changes.stream.listen(
          controller.add,
          onDone: controller.close,
        );
        if (reading == null || _now().difference(reading.at) > stale) {
          unawaited(measure());
        }
      },
      onCancel: () => changes?.cancel(),
    );
    return controller.stream;
  }

  /// Measures now: the walk under way, when one is.
  Future<void> measure() {
    if (_closed) return Future.value();
    return _walking ??= _walk().whenComplete(() => _walking = null);
  }

  Future<void> _walk() async {
    try {
      final rollouts = await _rollouts();
      final measured = <ProjectDisk>[];
      for (final project in await projects()) {
        if (_closed) return;
        measured.add(await _project(project, rollouts));
      }
      final ruddr = await sizeOf(dataFolder);
      final used = await diskUsed();
      if (_closed) return;
      final kept = [
        for (final project in measured) _heldBy(project),
        ruddr ?? 0,
      ].fold(0, (sum, size) => sum + size);
      int? less(int? whole, int part) =>
          whole == null ? null : max(0, whole - part);
      final figures = machine();
      final image = figures.wslDiskHolds;
      final (total, free) = (figures.diskTotal, figures.diskFree);
      final reading = DiskReading(
        at: _now().toUtc(),
        projects: measured,
        ruddr: ruddr,
        wslOther: inVm ? less(used, kept) : null,
        windowsOther: !inVm || total == null || free == null || image == null
            ? null
            : max(0, total - free - image),
        wslFree: !inVm || image == null || used == null
            ? null
            : max(0, image - used),
        other: inVm ? null : less(used, kept),
      );
      _reading = reading;
      if (!_changes.isClosed) {
        _changes.add(DiskEvent(kind: DiskEventKind.reading, disk: reading));
      }
    } catch (error) {
      _log('measuring the disk failed: $error');
    }
  }

  /// What [project] holds, all its parts together.
  static int _heldBy(ProjectDisk project) => [
    project.folder,
    for (final worktree in project.worktrees) worktree.size,
    project.checkouts,
    project.scratchpads,
    project.claudeSessions,
    project.codexSessions,
  ].fold(0, (sum, size) => sum + (size ?? 0));

  Future<ProjectDisk> _project(
    DiskProject project,
    List<({File file, String? folder})> rollouts,
  ) async {
    final main = _bare(project.folder);
    final listed = await _worktreesOf(main);
    final inside = '$main/$checkouts/';
    final worktrees = [
      for (final worktree in listed)
        if (!worktree.path.startsWith(inside)) worktree,
    ];
    final made = [
      for (final worktree in listed)
        if (worktree.path.startsWith(inside)) worktree.path,
    ];
    final folders = [main, for (final w in worktrees) w.path, ...made];

    // Each folder whole, one at a time, then each less those inside it.
    final whole = <String, int?>{};
    for (final folder in folders) {
      whole[folder] = await sizeOf(folder);
    }
    int? own(String folder) {
      final size = whole[folder];
      if (size == null) return null;
      bool holds(String outer, String inner) => inner.startsWith('$outer/');
      final nested = [
        for (final other in folders)
          if (holds(folder, other) &&
              !folders.any(
                (between) => holds(folder, between) && holds(between, other),
              ))
            other,
      ];
      return max(0, nested.fold(size, (left, n) => left - (whole[n] ?? 0)));
    }

    final scratch = await _claudeFolders(claudeTemp, folders);
    final sessions = await _claudeFolders(
      claudeHome == null ? null : '$claudeHome/projects',
      folders,
    );
    int? codex;
    if (codexHome != null) {
      codex = 0;
      for (final rollout in rollouts) {
        final ran = rollout.folder;
        if (ran == null ||
            !folders.any((f) => ran == f || ran.startsWith('$f/'))) {
          continue;
        }
        try {
          codex = codex! + await rollout.file.length();
        } on FileSystemException {
          // A rollout gone since the listing holds nothing.
        }
      }
    }
    return ProjectDisk(
      projectId: project.id,
      folder: own(main),
      worktrees: [
        for (final worktree in worktrees)
          WorktreeDisk(
            path: worktree.path,
            branch: worktree.branch,
            size: own(worktree.path),
          ),
      ],
      checkouts: made.isEmpty
          ? 0
          : made
                .map(own)
                .fold<int?>(
                  0,
                  (sum, size) =>
                      sum == null || size == null ? null : sum + size,
                ),
      checkoutCount: made.length,
      scratchpads: scratch?.size,
      scratchpadFolders: scratch?.count ?? 0,
      claudeSessions: sessions?.size,
      codexSessions: codex,
    );
  }

  /// What Claude keeps in [base] for each of [folders], its folder there
  /// named after each (`OutsideSessions.claudeProjectOf`), together, and
  /// how many such folders there are; a link there, as a rename leaves
  /// one, isn't one. Null for no [base].
  Future<({int size, int count})?> _claudeFolders(
    String? base,
    List<String> folders,
  ) async {
    if (base == null) return null;
    final kept = {
      for (final folder in folders)
        '$base/${OutsideSessions.claudeProjectOf(folder)}',
    };
    var size = 0;
    var count = 0;
    for (final path in kept) {
      final type = await FileSystemEntity.type(path, followLinks: false);
      if (type != FileSystemEntityType.directory) continue;
      count++;
      size += await sizeOf(path) ?? 0;
    }
    return (size: size, count: count);
  }

  /// The worktrees of [main]'s repository but [main] itself, as
  /// [ReviewGit.worktreesOf] lists them, wherever they sit, each with its
  /// branch, null for one detached: a bare one, and one whose folder is
  /// gone, left out; none for a folder in no repository. [main] is the
  /// project's folder, the repository's first worktree or, in a bare one,
  /// any of them.
  Future<List<({String path, String? branch})>> _worktreesOf(
    String main,
  ) async {
    final List<({String path, String? branch, String? head})> listed;
    try {
      listed = await git.worktreesOf(main);
    } on ReviewGitException {
      return const [];
    } on ProcessException {
      return const [];
    }
    final itself = _real(main);
    return [
      for (final worktree in listed)
        if (_real(_bare(worktree.path)) != itself)
          (path: _bare(worktree.path), branch: worktree.branch),
    ];
  }

  /// [folder] with its links resolved, as git names a worktree; as it is
  /// when it can't be resolved.
  static String _real(String folder) {
    try {
      return Directory(folder).resolveSymbolicLinksSync();
    } on FileSystemException {
      return folder;
    }
  }

  /// Codex's rollouts now, each with the folder it ran in.
  Future<List<({File file, String? folder})>> _rollouts() async {
    final home = codexHome;
    if (home == null) return const [];
    final rollouts = <({File file, String? folder})>[];
    await for (final file in OutsideSessions.rolloutsIn(home)) {
      final path = file.path;
      // Kept once read: one whose first line isn't there yet is read again
      // by the next walk.
      var folder = _rolloutFolders[path];
      if (folder == null) {
        folder = await OutsideSessions.rolloutFolder(file);
        if (folder != null) _rolloutFolders[path] = folder;
      }
      rollouts.add((file: file, folder: folder == null ? null : _bare(folder)));
    }
    return rollouts;
  }

  /// [folder] without a trailing separator, `/` itself aside.
  static String _bare(String folder) =>
      folder.length > 1 && folder.endsWith('/')
      ? folder.replaceFirst(RegExp(r'/+$'), '')
      : folder;

  /// The main disk's used space, in bytes, as `df -P -k` gives it: `/`'s,
  /// or on a Mac its data volume's, which holds the home.
  static Future<int?> mainDiskUsed() async {
    final volume = Platform.isMacOS ? '/System/Volumes/Data' : '/';
    try {
      final result = await Process.run('df', ['-P', '-k', volume]);
      if (result.exitCode != 0) return null;
      final lines = LineSplitter.split(result.stdout as String).toList();
      if (lines.length < 2) return null;
      final fields = lines[1].trim().split(RegExp(r'\s+'));
      if (fields.length < 3) return null;
      final kib = int.tryParse(fields[2]);
      return kib == null ? null : kib * 1024;
    } on ProcessException {
      return null;
    }
  }
}

/// `du`'s measure of a folder (S144): the blocks its files take, by their
/// sizes, as `du -skx` gives them, reading no file, following no link and
/// staying on the folder's own disk; at the lowest CPU priority, and on
/// Linux at the idle I/O class too, so a walk gives way to everything
/// else.
final class Du {
  /// Runs [command] before the folder in place of the default, its total
  /// in [unit]s, as a test does.
  Du({List<String>? command, this.unit = 1024}) : _fixed = command;

  final List<String>? _fixed;

  /// The bytes in a unit of the total: `-k`'s KiB.
  final int unit;

  /// Whether `ionice` runs it: on Linux, until a run finds none.
  var _idle = !Platform.isMacOS;

  List<String> get _command =>
      _fixed ??
      [
        'nice',
        '-n',
        '19',
        if (_idle) ...['ionice', '-c', '3'],
        'du',
        '-skx',
      ];

  /// What [folder] holds, in bytes; null when `du` gives no total. One it
  /// couldn't read all of still gives what it read.
  Future<int?> sizeOf(String folder) async {
    final command = _command;
    final ProcessResult result;
    try {
      result = await Process.run(command.first, [
        ...command.skip(1),
        '--',
        folder,
      ]);
    } on ProcessException {
      return null;
    }
    // nice's word for a program it can't find.
    if (result.exitCode == 127 && _fixed == null && _idle) {
      _idle = false;
      return sizeOf(folder);
    }
    final first = LineSplitter.split(result.stdout as String).firstOrNull;
    final units = int.tryParse(first?.split(RegExp(r'\s')).first ?? '');
    return units == null ? null : units * unit;
  }
}
