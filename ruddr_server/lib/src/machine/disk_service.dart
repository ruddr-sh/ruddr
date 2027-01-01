import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import '../agents/agent_programs.dart';
import '../generated/protocol.dart';
import '../git_folder.dart';
import '../process_tree.dart';
import '../projects/agent_keeps.dart';
import '../reads_aside.dart' show ReadsOver;
import '../reviews/review_git.dart';
import '../server_clock.dart';
import '../starts/limits.dart';
import '../starts/starts.dart';
import 'ecosystems.dart';
import 'folder_paths.dart';

/// A project as the disk's walk takes it: its id and its folder, the main
/// checkout's top.
typedef DiskProject = ({int id, String folder});

/// What [folder] holds on the disk, in bytes; null when it couldn't be
/// measured.
typedef Sizer = Future<int?> Function(String folder);

/// What a folder or a file holds on the disk, in bytes, and when it or
/// anything in it last changed, null when that couldn't be read.
typedef Measured = ({int size, DateTime? newest});

/// What each of [paths] holds, as [Du.own] reads them, by its path; one
/// that couldn't be measured is left out.
typedef Measurer = Future<Map<String, Measured>> Function(List<String> paths);

/// What each of [paths] holds, with each folder in those of them that are
/// [deep], as [Du.measure] reads them in one walk, by its path; one that
/// couldn't be measured is left out.
typedef PartsMeasurer =
    Future<Map<String, Measured>> Function(
      List<String> paths,
      Set<String> deep,
    );

/// Where the disk goes, by project (S144; machine.md, Where it's kept),
/// sizes only, never what's in a file.
///
/// - **Each project:** its folder, the main checkout; its worktrees, as
///   `git worktree list` names them, wherever they sit, each with its
///   branch; Ruddr's lands and reviews, the checkouts it makes in the
///   project's `.ruddr/`; its agents' scratchpads and their sessions, as
///   what each agent keeps by a folder's path says (FolderKeeps.onDisk;
///   S180): Claude's scratch folder under its temporary folder and its
///   transcripts under its `projects/` for each of the project's folders,
///   Codex's rollouts whose folder is one of them or inside one, and
///   Grok's sessions and Antigravity's conversations whose folder, as
///   their records name it, is (S388). A rollout's folder is read once,
///   from its first line, and kept by file.
///   A part inside another counts as its own only.
/// - **A worktree's parts** (S163; machine.md, A worktree's parts), the
///   main checkout's too: the team's scratch, `.ruddr/scratch/` and
///   `.fidelity`; what git ignores, by its name in the folders' table
///   ([Ecosystems.folders]), build outputs and tool caches, those inside a
///   folder it ignores whole too, else the rest it ignores, with what's
///   left of `.ruddr/`; what it neither tracks nor ignores, untracked, as
///   `git ls-files` lists both; the main checkout's `.git`, its git
///   history; and the source, what's left, which git tracks. The walk that
///   measured the folder whole measures its parts instead, so each is
///   walked once: each folder that holds a part, a worktree or a checkout
///   is listed, and counted itself ([ownOf]); the rest are measured whole
///   in one walk ([measureOf]), so a file linked into two of them counts
///   once, a folder git ignores whole that the table doesn't know with
///   each folder in it. Nothing is followed through a link. When it was last used is the newest change the walk
///   read: in what it measured, of each folder it listed, as a file added
///   or taken out changes its folder, or of its HEAD, as its reflog's time
///   says. A Mac's `du` tells no times, so there each part's own time and
///   each folder's count.
/// - **Ruddr:** its own data folder.
/// - **The rest:** where WSL runs inside Windows, what WSL uses inside its
///   disk less the projects and Ruddr, the main disk's used space less
///   what WSL's image holds of it, the blocks its file takes (S332), which
///   is Windows' part on C: and what else lies there on another drive
///   (S920), and what the image holds beyond what WSL uses; on a machine
///   of its
///   own, what its main disk holds, its size less its free space as the
///   machine's head shows them, less the projects and Ruddr: on a Mac,
///   what the System volume and the others sharing the data volume's
///   space hold counts with it (S271).
///
/// Each folder is measured by [sizeOf], one at a time: by default `du`,
/// at the lowest CPU and I/O priority, which reads each file's size and no
/// file, follows no link, and stays on the folder's own disk. A walk runs
/// every [every], on a [watch] whose last reading is older than [stale],
/// and on [measure]; one at a time, a walk asked for while one runs being
/// that one. Each walk is told on [watch] as it starts and as it ends,
/// whatever started it (S363). The reading is kept with its time, until
/// the server stops.
///
/// What a walk runs starts through the server's spawner ([Starts.here];
/// S865), so none forks the server: a `git worktree list` for each
/// project; two `git ls-files`, a `du` and a `stat` for each worktree,
/// however many of its folders it opens; and a `du` for each folder
/// measured whole, as a checkout or an agent's sessions. A walk whose
/// spawner ends fails.
final class DiskService {
  DiskService({
    required this.projects,
    required this.dataFolder,
    required this.machine,
    required this.inVm,
    this.keeps = const [],
    ReviewGit? git,
    Sizer? sizeOf,
    PartsMeasurer? measureOf,
    Measurer? ownOf,
    Future<int?> Function()? diskUsed,
    Duration? every,
    Duration? stale,
    DateTime Function()? now,
    void Function(String message)? log,
  }) : git = git ?? ReviewGit(),
       sizeOf = sizeOf ?? _du.sizeOf,
       measureOf = measureOf ?? (sizeOf == null ? _du.measure : _each(sizeOf)),
       ownOf =
           ownOf ?? (sizeOf == null && measureOf == null ? _du.own : _nothing),
       diskUsed = diskUsed ?? mainDiskUsed,
       every = every ?? const Duration(hours: 1),
       stale = stale ?? const Duration(minutes: 10),
       _now = now ?? serverNow,
       _log = log ?? ((_) {});

  /// The projects now, in the order they were made.
  final Future<List<DiskProject>> Function() projects;

  /// Ruddr's own data folder (S137).
  final String dataFolder;

  /// The machine's figures now, for its main disk and WSL's disk image.
  final Machine Function() machine;

  /// Whether WSL runs this server inside Windows.
  final bool inVm;

  /// What each agent keeps by a folder's path, whose sessions and
  /// scratchpads count as the project's; an agent with none measures
  /// nothing.
  final List<FolderKeeps> keeps;

  /// The git that lists a project's worktrees, as Files lists them.
  final ReviewGit git;

  /// What a folder holds, as [Du] measures it.
  final Sizer sizeOf;

  /// What each of a worktree's parts holds, and when it last changed, in
  /// one walk, as [Du.measure] reads them, with each folder in those of
  /// them git ignores whole that the folders' table doesn't know, so the
  /// table's folders inside one count as theirs; by default, each as
  /// [sizeOf] measures it, with no time and none of its folders, when
  /// [sizeOf] is given alone.
  final PartsMeasurer measureOf;

  /// What each folder walked into to reach a worktree's parts holds
  /// itself, and when it itself last changed, as [Du.own] reads them; by
  /// default none, when [sizeOf] or [measureOf] is given.
  final Measurer ownOf;

  /// The `du` all measure with by default.
  static final _du = Du();

  /// A measure of nothing.
  static Future<Map<String, Measured>> _nothing(List<String> paths) async =>
      const {};

  /// [sizeOf] of each of a list's paths, one at a time, with no time.
  static PartsMeasurer _each(Sizer sizeOf) =>
      (paths, _) async => {
        for (final path in paths)
          if (await sizeOf(path) case final size?)
            path: (size: size, newest: null),
      };

  /// WSL's own disk's used space, where WSL runs inside Windows, as
  /// [mainDiskUsed] reads it.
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
  /// Each event says whether a walk runs (S363): the first, as it stands
  /// then, sent while a walk runs even before any reading; then each
  /// walk's start, with the last reading, and its end, with its own, or
  /// the last when it failed.
  Stream<DiskEvent> watch() {
    StreamSubscription<DiskEvent>? changes;
    late final StreamController<DiskEvent> controller;
    controller = StreamController<DiskEvent>(
      onListen: () {
        final last = _reading;
        if (last == null || _now().difference(last.at) > stale) {
          unawaited(measure());
        }
        // Its walk's start went to those that watched before it.
        if (_reading != null || measuring) controller.add(_event());
        changes = _changes.stream.listen(
          controller.add,
          onDone: controller.close,
        );
      },
      onCancel: () => changes?.cancel(),
    );
    return controller.stream;
  }

  /// Measures now: the walk under way, when one is.
  Future<void> measure() {
    if (_closed) return Future.value();
    return _walking ??= _told();
  }

  /// A walk, told on [watch] as it starts and as it ends (S363).
  Future<void> _told() async {
    _tell(measuring: true);
    try {
      await _walk();
    } finally {
      _walking = null;
      _tell(measuring: false);
    }
  }

  /// Tells each watch the last reading, and whether a walk runs, as
  /// [measuring] says.
  void _tell({required bool measuring}) {
    if (!_changes.isClosed) _changes.add(_event(measuring: measuring));
  }

  /// The last reading's event, and whether a walk runs: as [measuring]
  /// says, or as it stands now.
  DiskEvent _event({bool? measuring}) => DiskEvent(
    kind: DiskEventKind.reading,
    disk: _reading,
    measuring: measuring ?? this.measuring,
  );

  /// Measures the disk, keeping its reading; a walk that fails keeps the
  /// last.
  Future<void> _walk() async {
    try {
      final onDisk = [
        for (final agent in keeps)
          (kind: agent.kind, disk: await agent.onDisk()),
      ];
      final measured = <ProjectDisk>[];
      for (final project in await projects()) {
        if (_closed) return;
        measured.add(await _project(project, onDisk));
      }
      final ruddr = await sizeOf(dataFolder);
      final used = inVm ? await diskUsed() : null;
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
        other: inVm || total == null || free == null
            ? null
            : less(total - free, kept),
        diskName: figures.diskName,
      );
      _reading = reading;
    } catch (error) {
      if (error is! ReadsOver) _log('measuring the disk failed: $error');
    }
  }

  /// What [project] holds, all its parts together.
  static int _heldBy(ProjectDisk project) => [
    project.folder,
    for (final worktree in project.worktrees) worktree.size,
    project.checkouts,
    project.scratchpads,
    for (final sessions in project.agentSessions ?? const <AgentSessions>[])
      sessions.bytes,
  ].fold(0, (sum, size) => sum + (size ?? 0));

  Future<ProjectDisk> _project(
    DiskProject project,
    List<({AgentKind kind, SessionsOnDisk disk})> onDisk,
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
    bool holds(String outer, String inner) => inner.startsWith('$outer/');
    // Each folder's own folders inside it: the nearest, not one inside
    // another of them.
    List<String> nestedIn(String folder) => [
      for (final other in folders)
        if (holds(folder, other) &&
            !folders.any(
              (between) => holds(folder, between) && holds(between, other),
            ))
          other,
    ];

    // Each worktree split into its parts, one at a time, its own folders
    // inside it left out; each checkout, and a worktree that couldn't be
    // split, whole.
    final split = <String, _Split?>{};
    final whole = <String, int?>{};
    for (final folder in folders) {
      final parted = made.contains(folder)
          ? null
          : await _split(
              folder,
              nested: [
                for (final other in folders)
                  if (holds(folder, other)) other,
              ],
              history: folder == main,
            );
      split[folder] = parted;
      if (parted == null) whole[folder] = await sizeOf(folder);
    }
    // What a folder holds with its own folders inside it, and without.
    late final int? Function(String) all;
    int? own(String folder) {
      if (split[folder] case final parted?) return parted.size;
      final size = whole[folder];
      if (size == null) return null;
      return max(
        0,
        nestedIn(folder).fold(size, (left, n) => left - (all(n) ?? 0)),
      );
    }

    all = (folder) {
      final self = own(folder);
      if (self == null) return null;
      if (split[folder] == null) return whole[folder];
      return nestedIn(folder).fold(self, (sum, n) => sum! + (all(n) ?? 0));
    };

    // Each agent's scratchpads, together, with how many folders hold them.
    ({int size, int count})? scratch;
    final sessions = <AgentSessions>[];
    for (final (:kind, :disk) in onDisk) {
      if (await disk.scratchpadsFor(folders, sizeOf) case final pads?) {
        scratch = (
          size: (scratch?.size ?? 0) + pads.size,
          count: (scratch?.count ?? 0) + pads.count,
        );
      }
      sessions.add(
        AgentSessions(agent: kind, bytes: await disk.bytesFor(folders, sizeOf)),
      );
    }
    final measuredDisk = ProjectDisk(
      projectId: project.id,
      folder: own(main),
      folderParts: split[main]?.parts,
      folderUsedAt: split[main]?.usedAt,
      worktrees: [
        for (final worktree in worktrees)
          WorktreeDisk(
            path: worktree.path,
            branch: worktree.branch,
            size: own(worktree.path),
            parts: split[worktree.path]?.parts,
            usedAt: split[worktree.path]?.usedAt,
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
      agentSessions: sessions,
    );
    // The fields of the wire from before agentSessions, each named after
    // its agent, still filled by its program (S180; SPEC §12.1).
    return sessions.fold<ProjectDisk>(
      measuredDisk,
      (disk, each) =>
          programOf(each.agent)?.withNamedSessions(disk, each.bytes) ?? disk,
    );
  }

  /// [folder]'s parts (S163), without [nested], the worktrees and
  /// checkouts inside it, with its git history when it's the main checkout
  /// ([history]): its folders listed down to each part, the rest measured
  /// whole by [measureOf] in one walk, so a file linked into two counts
  /// once, a folder git ignores whole that the folders' table doesn't know
  /// with each folder in it, so the table's folders in it count as theirs,
  /// and each folder listed itself by [ownOf], so the
  /// parts sum to what the folder holds. Null when git can't say what it
  /// tracks and ignores, as for a folder in no repository, or it can't be
  /// listed.
  Future<_Split?> _split(
    String folder, {
    required List<String> nested,
    required bool history,
  }) async {
    final List<String> ignored;
    final List<String> untracked;
    try {
      ignored = await git.ignoredPathsOf(folder);
      untracked = await git.untrackedPathsOf(folder);
    } on ReviewGitException {
      return null;
    } on ProcessException catch (error) {
      if (Du.untold(error)) rethrow;
      return null;
    }
    // Each part's top, by its path from [folder]: Ruddr's own as its
    // scratch and the rest of its folder, whatever git says of them; what
    // git neither tracks nor ignores else; what it ignores, by the folders'
    // table.
    bool ruddrs(String path) =>
        path == _fidelity ||
        path.startsWith('$_fidelity/') ||
        path == checkouts ||
        path.startsWith('$checkouts/');
    final tops = <String, DiskPartKind>{
      for (final entry in untracked)
        if (_bare(entry) case final path when !ruddrs(path))
          path: DiskPartKind.untracked,
      for (final entry in ignored)
        if (_bare(entry) case final path when !ruddrs(path))
          path:
              Ecosystems.folderKindOf(
                path.substring(path.lastIndexOf('/') + 1),
              ) ??
              DiskPartKind.otherIgnored,
    };
    // The tops git ignores that the table doesn't know, whose folders are
    // read by name too.
    final unknown = {
      for (final MapEntry(key: path, value: kind) in tops.entries)
        if (kind == DiskPartKind.otherIgnored) path,
    };
    bool there(String path) =>
        FileSystemEntity.typeSync('$folder/$path', followLinks: false) !=
        FileSystemEntityType.notFound;
    if (there(checkouts)) tops[checkouts] = DiskPartKind.otherIgnored;
    for (final path in [_scratch, _fidelity]) {
      if (there(path)) tops[path] = DiskPartKind.scratch;
    }
    if (history && FileSystemEntity.isDirectorySync('$folder/.git')) {
      tops['.git'] = DiskPartKind.gitHistory;
    }
    final inside = {
      for (final path in nested)
        if (path.startsWith('$folder/')) path.substring(folder.length + 1),
    };
    bool above(String path, String below) => below.startsWith('$path/');

    // The paths measured whole, each with its kind and the part's top it
    // is in, null for the source's; and the folders listed to reach them,
    // each with its own.
    final leaves = <String, ({DiskPartKind kind, String? top})>{};
    final opened = <String, ({DiskPartKind kind, String? top})>{};
    final deep = <String>{};
    Future<void> walk(String path, DiskPartKind kind, String? top) async {
      final at = path.isEmpty ? folder : '$folder/$path';
      opened[at] = (kind: kind, top: top);
      await for (final entry in Directory(at).list(followLinks: false)) {
        final name = entry.path.substring(at.length + 1);
        final child = path.isEmpty ? name : '$path/$name';
        if (inside.contains(child)) continue;
        final own = tops[child];
        final (childKind, childTop) = own == null ? (kind, top) : (own, child);
        if (entry is Directory &&
            (tops.keys.any((t) => above(child, t)) ||
                inside.any((n) => above(child, n)))) {
          await walk(child, childKind, childTop);
        } else {
          leaves[entry.path] = (kind: childKind, top: childTop);
          if (entry is Directory && unknown.contains(child)) {
            deep.add(entry.path);
          }
        }
      }
    }

    try {
      await walk('', DiskPartKind.source, null);
    } on FileSystemException {
      return null;
    }
    final measured = await measureOf([...leaves.keys], deep);
    final own = await ownOf([...opened.keys]);
    final sizes = <DiskPartKind, int>{};
    final ofTop = <String, int>{};
    final found = <DiskPartKind, Set<String>>{};
    DateTime? newest;
    void count(
      ({DiskPartKind kind, String? top}) part,
      Measured? reading, {
      int less = 0,
    }) {
      final size = max(0, (reading?.size ?? 0) - less);
      final (:kind, :top) = part;
      sizes[kind] = (sizes[kind] ?? 0) + size;
      if (top != null) {
        ofTop[top] = (ofTop[top] ?? 0) + size;
        (found[kind] ??= {}).add(top);
      }
      if (reading?.newest case final time?
          when newest == null || time.isAfter(newest!)) {
        newest = time;
      }
    }

    for (final MapEntry(key: path, value: part) in leaves.entries) {
      if (!deep.contains(path)) {
        count(part, measured[path]);
        continue;
      }
      // The outermost folders the table knows in it count as theirs.
      final inner = <String>[];
      final under = [
        for (final key in measured.keys)
          if (key.startsWith('$path/')) key,
      ]..sort((a, b) => a.length.compareTo(b.length));
      for (final key in under) {
        if (inner.any((outer) => key.startsWith('$outer/'))) continue;
        final kind = Ecosystems.folderKindOf(
          key.substring(key.lastIndexOf('/') + 1),
        );
        if (kind == null) continue;
        inner.add(key);
        count((
          kind: kind,
          top: key.substring(folder.length + 1),
        ), measured[key]);
      }
      count(
        part,
        measured[path],
        less: inner.fold(0, (sum, key) => sum + measured[key]!.size),
      );
    }
    for (final MapEntry(key: path, value: part) in opened.entries) {
      count(part, own[path]);
    }
    // Its HEAD's last move, as its reflog says, where its files didn't.
    if (_headMoved(folder) case final moved?
        when newest == null || moved.isAfter(newest!)) {
      newest = moved;
    }

    // A part's top that is a folder of its own, not a link to one.
    bool isFolder(String top) =>
        FileSystemEntity.typeSync('$folder/$top', followLinks: false) ==
        FileSystemEntityType.directory;
    List<String> namesOf(DiskPartKind kind) {
      final byName = <String, int>{};
      for (final top in found[kind] ?? const <String>{}) {
        if (kind == DiskPartKind.scratch && !isFolder(top)) continue;
        final name = kind == DiskPartKind.scratch
            ? top
            : top.substring(top.lastIndexOf('/') + 1);
        byName[name] = (byName[name] ?? 0) + ofTop[top]!;
      }
      return [...byName.keys]..sort((a, b) => byName[b]!.compareTo(byName[a]!));
    }

    int countOf(DiskPartKind kind) {
      if (kind != DiskPartKind.scratch) return found[kind]?.length ?? 0;
      var folders = 0;
      for (final top in found[kind] ?? const <String>{}) {
        if (!isFolder(top)) continue;
        try {
          folders += Directory(
            '$folder/$top',
          ).listSync(followLinks: false).whereType<Directory>().length;
        } on FileSystemException {
          // One gone since holds none.
        }
      }
      return folders;
    }

    return (
      size: sizes.values.fold(0, (sum, size) => sum + size),
      parts: [
        for (final kind in _partOrder)
          if (sizes.containsKey(kind))
            DiskPart(
              kind: kind,
              size: sizes[kind]!,
              names: namesOf(kind),
              count: countOf(kind),
            ),
      ],
      usedAt: newest?.toUtc(),
    );
  }

  /// When [folder]'s HEAD last moved, as its reflog's last change says:
  /// in its `.git`, or for a linked worktree, in the folder its `.git`
  /// file names; null when that can't be read.
  static DateTime? _headMoved(String folder) {
    try {
      final gitDir = gitFolderOf(folder);
      if (gitDir == null) return null;
      final log = File('$gitDir/logs/HEAD');
      return log.existsSync() ? log.lastModifiedSync() : null;
    } on FileSystemException {
      return null;
    }
  }

  /// The team's scratch in a folder (machine-r2/p2 A), and where it was.
  static const _scratch = '$checkouts/scratch';
  static const _fidelity = '.fidelity';

  /// A worktree's parts, in their order.
  static const _partOrder = [
    DiskPartKind.scratch,
    DiskPartKind.buildOutputs,
    DiskPartKind.toolCaches,
    DiskPartKind.source,
    DiskPartKind.untracked,
    DiskPartKind.otherIgnored,
    DiskPartKind.gitHistory,
  ];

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
    } on ProcessException catch (error) {
      if (Du.untold(error)) rethrow;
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
  static String _real(String folder) => FolderPaths.real(folder);

  /// [folder] without a trailing separator, `/` itself aside.
  static String _bare(String folder) =>
      folder.length > 1 && folder.endsWith('/')
      ? folder.replaceFirst(RegExp(r'/+$'), '')
      : folder;

  /// The main disk's used space, in bytes, as [mainDisk] reads it.
  static Future<int?> mainDiskUsed() async => (await mainDisk())?.used;

  /// The main disk's size, its used space and its free space, in bytes,
  /// as `df -P -k` gives them ([mainDiskIn]): `/`'s, or on a Mac its data
  /// volume's, which holds the home (S144, S271); null where it can't be
  /// read.
  static Future<MainDisk?> mainDisk() =>
      diskOf(Platform.isMacOS ? '/System/Volumes/Data' : '/');

  /// The disk [path] is on, as [mainDisk] reads the main one's; null where
  /// it can't be read.
  static Future<MainDisk?> diskOf(String path) async {
    try {
      final result = await Starts.here.run('df', ['-P', '-k', path]);
      if (result.exitCode != 0) return null;
      return mainDiskIn('${result.stdout}');
    } on ProcessException {
      return null;
    }
  }

  /// The disk [output], what `df -P -k` printed of one, tells: its second
  /// line's size, used and available KiB, before its capacity, in bytes,
  /// whatever spaces the filesystem's name holds; null for none.
  static MainDisk? mainDiskIn(String output) {
    final lines = LineSplitter.split(output).toList();
    if (lines.length < 2) return null;
    final figures = RegExp(
      r'(\d+)\s+(\d+)\s+(\d+)\s+\d+%\s',
    ).firstMatch('${lines[1]} ');
    if (figures == null) return null;
    final [total, used, free] = [
      for (final group in [1, 2, 3]) int.parse(figures[group]!) * 1024,
    ];
    return (total: total, used: used, free: free);
  }
}

/// A disk's size, its used space and its free space, in bytes
/// ([DiskService.mainDisk]).
typedef MainDisk = ({int total, int used, int free});

/// A worktree's parts as [DiskService] split it (S163): what it holds
/// without the worktrees and checkouts inside it, its parts, and when it
/// was last used.
typedef _Split = ({int size, List<DiskPart> parts, DateTime? usedAt});

/// `du`'s measure of a folder (S144): the blocks its files take, by their
/// sizes, as `du -skx` gives them, reading no file, following no link and
/// staying on the folder's own disk; at the lowest CPU priority, and on
/// Linux at the idle I/O class too, so a walk gives way to everything
/// else.
final class Du {
  /// Runs [command] before the folder in place of the default, its total
  /// in [unit]s, and counts each block of a folder's own as [block] bytes,
  /// as a test does; with what [environment] adds to the server's, and in
  /// the words of a Mac's tools or GNU's, as [onMac] says.
  Du({
    List<String>? command,
    this.unit = 1024,
    this.block = 512,
    this.environment,
    this.within = hourlyWithin,
    bool? onMac,
  }) : _fixed = command,
       _onMac = onMac ?? Platform.isMacOS;

  final List<String>? _fixed;

  /// The bytes in a unit of the total: `-k`'s KiB.
  final int unit;

  /// The bytes in a block of what a folder takes itself, as `stat` counts
  /// them; 0 for a measure of apparent sizes, in which it takes none.
  final int block;

  /// What its programs' environment adds to the server's, such as a test's
  /// PATH.
  final Map<String, String>? environment;

  /// How long each of its programs may take: until the next walk, unless
  /// told.
  final Duration within;

  final bool _onMac;

  /// Whether `ionice` runs it: on Linux, until a run finds none.
  late var _idle = !_onMac;

  List<String> get _command => _fixed ?? [..._lowest, 'du', '-skx'];

  /// What runs a program at the lowest priority.
  List<String> get _lowest => [
    'nice',
    '-n',
    '19',
    if (_idle) ...['ionice', '-c', '3'],
  ];

  /// Whether `du` tells when what it measures last changed (`--time`):
  /// GNU's does, a Mac's doesn't.
  bool get _timed => !_onMac;

  /// Whether [error] says nothing of the program: the spawner that was to
  /// start it ended, or couldn't start ([Starts]), where the system's own
  /// refusal has a code. What it was asked stays unknown, not nothing.
  static bool untold(ProcessException error) => error.errorCode == 0;

  /// What each of [paths] holds, and when it or anything in it last
  /// changed (S163), as one `du` run reads them all, so a file linked
  /// into two of them counts once, in the first, as `du` counts a folder
  /// holding both: with each folder in those of them that are [deep] too,
  /// by its path, a folder's holding all under it, from the same walk. One
  /// it couldn't read all of still gives what it read, and one it gives
  /// nothing of is left out. Where `du` can't tell times, each holds when
  /// it itself last changed.
  Future<Map<String, Measured>> measure(
    List<String> paths, [
    Set<String> deep = const {},
  ]) async {
    if (paths.isEmpty) return {};
    // Each folder's line is given only for those whose folders are read.
    final command = deep.isEmpty
        ? _command
        : [
            for (final word in _command)
              if (!word.startsWith('-') ||
                  word.startsWith('--') ||
                  !word.contains('s'))
                word
              else if (word.replaceAll('s', '') case final flags
                  when flags != '-')
                flags,
          ];
    final given = paths.toSet();
    final read = await _read(
      command,
      paths,
      kept: (path) =>
          given.contains(path) ||
          deep.any((folder) => path.startsWith('$folder/')),
    );
    return read ?? measure(paths, deep);
  }

  /// What each folder of [folders] holds itself, as the entry of a folder,
  /// none of what's in it counted, and when it itself last changed, as a
  /// file added to it or taken out of it changes it (S163), by its path:
  /// what `du` adds for each folder it walks into, so a folder's parts and
  /// the folders opened to reach them sum to what it holds. One that
  /// couldn't be read is left out. One `stat` tells them all, or one for
  /// each [_fitting] part of them (S865): `du` gives a folder alone only
  /// with all in it left out, so one start for each.
  Future<Map<String, Measured>> own(List<String> folders) async {
    final measured = <String, Measured>{};
    for (final some in _fitting(folders)) {
      final said = await _stat(some);
      if (_onMac) {
        // Which of them it is, counted from 1, as a Mac's `stat` can end no
        // name in a NUL, and its blocks.
        for (final each in RegExp(
          r'^(\d+) (\d+)$',
          multiLine: true,
        ).allMatches(said)) {
          final folder = some[int.parse(each[1]!) - 1];
          measured[folder] = (
            size: int.parse(each[2]!) * block,
            newest: _changedAt(folder),
          );
        }
        continue;
      }
      for (final each in RegExp(
        r'(\d+)\t(-?\d+)\t([^\x00]*)\x00',
      ).allMatches(said)) {
        measured[each[3]!] = (
          // In whole units, as `du` tells it.
          size: (int.parse(each[1]!) * block / unit).ceil() * unit,
          newest: DateTime.fromMillisecondsSinceEpoch(
            int.parse(each[2]!) * 1000,
            isUtc: true,
          ),
        );
      }
    }
    return measured;
  }

  /// What `stat` says of each of [folders]' own blocks, and on Linux when
  /// each last changed; nothing for one that's gone, or when `stat` didn't
  /// start.
  Future<String> _stat(List<String> folders) async {
    final ProcessResult result;
    try {
      final command = [
        ..._lowest,
        'stat',
        if (_onMac) ...['-f', '%@ %b'] else ...['--printf', r'%b\t%Y\t%n\0'],
        '--',
        ...folders,
      ];
      result = await Starts.here.run(
        command.first,
        command.sublist(1),
        environment: environment,
        stdoutEncoding: const Utf8Codec(allowMalformed: true),
        within: within,
      );
    } on ProcessException catch (error) {
      if (untold(error)) rethrow;
      return '';
    }
    // nice's word for a program it can't find.
    if (result.exitCode == 127 && _idle) {
      _idle = false;
      return _stat(folders);
    }
    return result.stdout as String;
  }

  /// [paths], in order, in parts that each fit a command: a Mac's holds
  /// 1 MiB, its environment and a pointer to each argument with it.
  static Iterable<List<String>> _fitting(List<String> paths) sync* {
    const most = 256 * 1024;
    var part = <String>[];
    var takes = 0;
    for (final path in paths) {
      final more = utf8.encode(path).length + 9;
      if (part.isNotEmpty && takes + more > most) {
        yield part;
        part = [];
        takes = 0;
      }
      part.add(path);
      takes += more;
    }
    if (part.isNotEmpty) yield part;
  }

  /// When [path] itself last changed, a link's own time; null when that
  /// can't be read.
  static DateTime? _changedAt(String path) {
    try {
      final stat = FileSystemEntity.isLinkSync(path)
          ? Link(path).statSync()
          : FileStat.statSync(path);
      return stat.type == FileSystemEntityType.notFound
          ? null
          : stat.modified.toUtc();
    } on FileSystemException {
      return null;
    }
  }

  /// What `du`'s [command] reads of [paths], each path it gives that is
  /// [kept] (by default, all) with what it holds and when it or anything
  /// in it last changed, by its path, read as `du` writes them, so no more
  /// than those is kept: GNU's with their times, NUL after each, its paths
  /// from its input, so none is too long a command; a Mac's a line each,
  /// its paths as arguments, each with when it itself last changed. Null
  /// when `ionice` wasn't found, so the run goes again without it.
  Future<Map<String, Measured>?> _read(
    List<String> command,
    List<String> paths, {
    bool Function(String path)? kept,
  }) async {
    final Process process;
    try {
      process = await Starts.here.start(command.first, [
        ...command.skip(1),
        if (_timed) ...[
          '--time',
          '--time-style=+%s',
          '-0',
          '--files0-from=-',
        ] else ...[
          '--',
          ...paths,
        ],
      ], environment: environment);
    } on ProcessException catch (error) {
      if (untold(error)) rethrow;
      return {};
    }
    if (_timed) {
      process.stdin.add(utf8.encode(paths.map((path) => '$path\x00').join()));
    }
    unawaited(process.stdin.close().catchError((_) {}));
    unawaited(process.stderr.drain<void>());
    final measured = <String, Measured>{};
    void entry(String entry) {
      final first = entry.indexOf('\t');
      if (first < 0) return;
      final units = int.tryParse(entry.substring(0, first));
      if (units == null) return;
      final second = _timed ? entry.indexOf('\t', first + 1) : first;
      if (second < 0) return;
      final path = entry.substring(second + 1);
      if (kept != null && !kept(path)) return;
      final seconds = _timed
          ? int.tryParse(entry.substring(first + 1, second))
          : null;
      measured[path] = (
        size: units * unit,
        newest: !_timed
            ? _changedAt(path)
            : seconds == null
            ? null
            : DateTime.fromMillisecondsSinceEpoch(seconds * 1000, isUtc: true),
      );
    }

    // Each entry as `du` ends it: NUL with `-0`, else a line.
    final end = _timed ? '\x00' : '\n';
    var rest = '';
    final code = await endedWithin(process, within, () async {
      await for (final chunk in process.stdout.transform(
        const Utf8Decoder(allowMalformed: true),
      )) {
        final entries = '$rest$chunk'.split(end);
        rest = entries.removeLast();
        entries.forEach(entry);
      }
      return process.exitCode;
    }, executable: 'du');
    // Under 0, it was killed: what it told may be cut short, and the walk
    // fails rather than count it as all there is.
    if (code < 0) {
      throw ProcessException(command.first, const ['du'], 'killed', code);
    }
    entry(rest);
    // nice's word for a program it can't find.
    if (code == 127 && _fixed == null && _idle) {
      _idle = false;
      return null;
    }
    return measured;
  }

  /// What [folder] holds, in bytes; null when `du` gives no total. One it
  /// couldn't read all of still gives what it read.
  Future<int?> sizeOf(String folder) async {
    final command = _command;
    final ProcessResult result;
    try {
      result = await Starts.here.run(
        command.first,
        [
          ...command.skip(1),
          '--',
          folder,
        ],
        environment: environment,
        within: within,
      );
    } on ProcessException catch (error) {
      if (untold(error)) rethrow;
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
