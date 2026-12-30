import 'dart:async';
import 'dart:io';

import '../agents/agent_service.dart';
import '../chats/pauses.dart';
import '../decisions/decision_service.dart' show PageService;
import '../generated/protocol.dart';
import '../git_runs.dart';
import '../refusals.dart';
import '../starts/starts.dart';
import '../threads/thread_service.dart';
import '../units/team_settings.dart';
import '../worktree_turns.dart';
import 'agent_keeps.dart';
import 'folder_moves.dart';
import 'folder_work.dart';
import 'project_places.dart';
import 'project_service.dart';

/// A project's rename (S129; projects/p1 A; agents.md, Rename): its name
/// is its folder's, and the folder takes it, in the same parent, its
/// agents moving with it. In order:
///
/// 1. It waits for a land or a review running in the project, the
///    server's work ([FolderWork]) in any of its folders: its own, each
///    of its repository's worktrees, and each of its chats', its view
///    saying so.
/// 2. Every agent of the project pauses, as Pause all pauses them
///    (Pauses.pauseEach): one that can't stops the rename before anything
///    moves. Then it waits for that work again, which a last turn may
///    have started, and pauses each agent of it started meanwhile, until
///    none more runs. One rename runs these steps at a time, two
///    projects' too: a later one waits before its first, its view saying
///    so, its agents running on, and then finds its new name still free,
///    as before it waited.
/// 3. The folder moves to its new name, its old path left a link to the
///    new one, so a transcript, a script or an agent's context that names
///    it still reaches it.
/// 4. What each agent keeps by the folder's path moves or is carried
///    ([AgentKeeps]): Claude's folders for its sessions, memories and
///    scratchpads, each old one a link to the new, and Claude's and
///    Codex's trust of the folders inside it. Grok's and Antigravity's
///    sessions stay as they are (S388): Grok runs each in the folder it
///    was started in, which the old path's link reaches, and Antigravity
///    in the folder it's resumed in.
/// 5. The project points at its new folder: its folder, its git
///    directory and its name, each chat's folder inside it, and the
///    team's settings' land, which they name by the project's name. Its
///    repository's linked worktrees find it there: `git worktree repair`
///    for those that moved with it, and the `.git` file of each outside
///    it, which git leaves naming the old path while the link reaches it.
/// 6. Every agent it paused resumes, as it ran, in its new folder.
///
/// A step that fails takes back the ones before it, the last first, and
/// the agents resume where they were: when one doesn't resume in the new
/// folder, those that did pause again first. Units, decisions, pages
/// and threads are kept by the project's id, and stay as they are.
///
/// A project whose folder you moved yourself is pointed at where it is now by
/// the same steps but the third (S837; [pointAt]).
final class ProjectRenames {
  ProjectRenames({
    required this.projects,
    required this.agents,
    required this.pauses,
    required this.keeps,
    FolderWork? work,
    this.teamSettings,
    this.threads,
    this.pages,
    this.places,
    this.git = 'git',
    this.environment,
    this.folderMoved,
    void Function(String message)? log,
    Starts? starts,
  }) : work = work ?? FolderWork.server,
       _log = log ?? ((_) {}),
       _starts = starts ?? Starts.here;

  final ProjectService projects;
  final AgentService agents;
  final Pauses pauses;

  /// What the agents keep by a folder's path.
  final AgentKeeps keeps;

  /// The server's work in the projects' folders, which a rename waits for.
  final FolderWork work;

  /// The team's settings, `team.yaml`, whose `projects:` name each
  /// project's land by the project's name; none, and nothing there is
  /// carried.
  final String? teamSettings;

  /// The chats' threads: Files' notes on lines in the folder move with it
  /// (S132); none, and none move.
  final ThreadService? threads;

  /// The pages, whose files' folder moves with their project's (S845).
  final PageService? pages;

  /// Where a project whose folder is gone could point; none, and none is
  /// pointed anywhere.
  final ProjectPlaces? places;

  /// The git to run, and what its environment adds to the server's.
  final String git;
  final Map<String, String>? environment;

  /// What starts its git runs (S546): the server's own spawner unless
  /// given.
  final Starts _starts;

  /// Told a project's id as its row names its new folder, or its old one
  /// again as a rename is taken back, the first thing after that write:
  /// the reads of its folder under way, as Files', are dropped then and
  /// read again where it is (S185; Files' `moved`). None, and none
  /// are.
  void Function(int projectId)? folderMoved;

  final void Function(String message) _log;

  /// The projects renaming now, and those among them pointed at the folder you
  /// moved them to ([pointAt]).
  final _running = <int>{};
  final _pointing = <int>{};

  /// Holds project [projectId] as [renaming], or no longer, and tells its view,
  /// but for one that's pointed: nothing is renamed there (S837).
  Future<void> _told(int projectId, ProjectRenaming? renaming) => projects
      .renaming(projectId, renaming, told: !_pointing.contains(projectId));

  /// The moves of the renames, one at a time ([_alone]): the latest's
  /// end, and how many move or wait to.
  Future<void> _moves = Future<void>.value();
  var _moving = 0;

  /// Renames project [projectId] to [name], its folder's new name in the
  /// same parent, as the steps above say, and returns it as the rename
  /// ends. Its view says it renames while it runs. Its own name again
  /// renames nothing.
  ///
  /// Throws [AgentException], with nothing moved: `invalid` for a name
  /// that isn't a folder's (empty, with `/`, `.`, `..` or hidden), one
  /// taken in the folder's parent, before it waits or once it has, a
  /// project at the machine's root, or one renaming now; `notFound` for no
  /// such project; `blocked` while one of its agents is blocked; `stopped`
  /// when one didn't pause; `failed` when a step failed, everything taken
  /// back, or an agent didn't resume in its new folder: then those that
  /// did pause again at once, their turns ended as Pause now ends them,
  /// everything is taken back and each resumes where it was; unless one
  /// of them is blocked, on an Allow? or its own dialog, or doesn't
  /// pause, and it stays renamed, saying which.
  ///
  /// [underWay] is told once it can no longer be refused before it waits
  /// or pauses anything, an agent of it blocked then refusing it first,
  /// its view saying it renames: an agent's call of it answers then
  /// (S358), as its own agent pauses at its turn's end with the rest.
  Future<ProjectView> rename(
    int projectId,
    String name, {
    void Function()? underWay,
  }) async {
    final project = await projects.project(projectId);
    final from = project.folder;
    final named = name.trim();
    _checkName(named);
    if (from == '/') {
      throw AgentException(
        kind: AgentErrorKind.invalid,
        message: 'the machine\'s root folder has no name to change',
      );
    }
    final parent = from.substring(0, from.lastIndexOf('/'));
    final to = '$parent/$named';
    if (to == from) return projects.view(projectId);
    return _move(project, to, named, underWay: underWay);
  }

  /// Points project [projectId], whose folder is gone from where it was, at
  /// [folder], where you moved it (S837; agents.md, A project whose folder is
  /// gone), by a rename's steps, the folder's own move but: its agents pause,
  /// what they keep by its path follows, with what they kept at the new one
  /// since, the project, its chats and its worktrees point there, and its
  /// agents resume. A link to it stays at the old place, unless something new
  /// stands there. Its name stays, but one that was its folder's is its new
  /// folder's. No listener is told it renames: nothing does. Returns the
  /// project as it ends.
  ///
  /// [yes] is yours to what the folder holds, where it needs one: it's checked
  /// again once its agents rest, before anything is written. For the folder the
  /// project has already, that's all that changes.
  ///
  /// Throws [AgentException] as [ProjectPlaces.placeFor] and [rename].
  Future<ProjectView> pointAt(
    int projectId,
    String folder, {
    String? yes,
  }) async {
    final places = this.places;
    if (places == null) {
      throw AgentException(
        kind: AgentErrorKind.invalid,
        message: 'this server points no project at another folder',
      );
    }
    final place = await places.placeFor(projectId, folder, yes: yes);
    final to = place.folder;
    final project = await projects.project(projectId);
    if (to == project.folder) {
      projects.refuseRenaming(project);
      return switch (place.mark) {
        final seen? => projects.approve(projectId, seen),
        null => projects.view(projectId),
      };
    }
    String last(String path) => path.substring(path.lastIndexOf('/') + 1);
    final named = project.name == last(project.folder)
        ? last(to)
        : project.name;
    return _move(
      project,
      to,
      named,
      stillThere: () => places.placeFor(projectId, to, yes: yes),
    );
  }

  /// Moves [project] to [to], named [named], as [rename] says, or as
  /// [pointAt] does when you moved its folder there yourself: [stillThere] then
  /// answers its place, or throws, once nothing more is waited for.
  Future<ProjectView> _move(
    Project project,
    String to,
    String named, {
    Future<ProjectPlace> Function()? stillThere,
    void Function()? underWay,
  }) async {
    final byHand = stillThere != null;
    final projectId = project.id!;
    final from = project.folder;
    if (!_running.add(projectId)) {
      throw refusal(
        AgentErrorKind.invalid,
        'project $projectId renames now',
        says: 'This project is being renamed already.',
      );
    }
    if (byHand) _pointing.add(projectId);
    try {
      if (!byHand) await _checkFree(from, to);
      await agents.untilRead();
      // Claude's folder for a new path, taken, refuses it before anything
      // pauses.
      await keeps.plan(
        from,
        to,
        await _foldersOf(project, byHand ? to : from),
        joins: byHand,
      );
      // An agent of it blocked now refuses it before it says it renames,
      // as its pause would (S358).
      pauses.refuseBlocked([for (final chat in _chatsOf(projectId)) chat.id!]);
      await _told(
        projectId,
        ProjectRenaming(name: named, waiting: false),
      );
      underWay?.call();
      await _alone(projectId, named, () async {
        // The agents it paused that haven't resumed yet.
        final paused = <int>[];
        try {
          await _moved(project, to, named, paused, stillThere: stillThere);
        } finally {
          // Those it paused, where the project is, when it stopped
          // before 6.
          await pauses.resumeEach(paused);
        }
      });
    } finally {
      _running.remove(projectId);
      await _told(projectId, null);
      _pointing.remove(projectId);
    }
    return projects.view(projectId);
  }

  /// Steps 1 to 6 of [project]'s rename to [name], its folder's new
  /// path [to], once no other rename runs: each agent it pauses is in
  /// [paused] until it resumes.
  Future<void> _moved(
    Project project,
    String to,
    String name,
    List<int> paused, {
    required Future<ProjectPlace> Function()? stillThere,
  }) async {
    final byHand = stillThere != null;
    final projectId = project.id!;
    final from = project.folder;
    // Where it stands until its own move.
    final stands = byHand ? to : from;
    // 1 and 2. A land or a review in it ends, then every agent of it
    // pauses; and again, for one started meanwhile, until none more runs.
    while (true) {
      await _untilQuiet(projectId, name, await _foldersOf(project, stands));
      final more = await pauses.pauseEach([
        for (final chat in _chatsOf(projectId))
          if (!paused.contains(chat.id)) chat.id!,
      ]);
      if (more.isEmpty) break;
      paused.addAll(more);
    }
    // A name taken while it waited, or something else in the folder you moved.
    if (!byHand) await _checkFree(from, to);
    await stillThere?.call();
    final plan = await keeps.plan(
      from,
      to,
      await _foldersOf(project, stands),
      joins: byHand,
    );
    final undos = Undos();
    try {
      // 3. The folder, with a link in its place.
      if (!byHand) await moveLinked(from, to, undos);
      // 4. What the agents keep by its path.
      await keeps.apply(plan, undos);
      // One you moved leaves its link alone, once what you moved it to is seen
      // to stand there still: through that link, it stands in both.
      final place = await stillThere?.call();
      if (byHand &&
          await FileSystemEntity.type(from, followLinks: false) ==
              FileSystemEntityType.notFound) {
        await Link(from).create(to, recursive: true);
        undos.add('the link $from', () => Link(from).delete());
      }
      // 5. The project, its chats, its land and its worktrees.
      await _point(project, to, name, undos, place: place);
    } on Object catch (error) {
      _log('project $projectId\'s rename to $name failed: $error');
      await undos.run(_log);
      throw refusal(
        AgentErrorKind.failed,
        'nothing moved: ${error is AgentException ? error.message : error}',
        says: switch (error) {
          AgentException(:final says?) => says,
          _ => '${project.name} couldn\'t be renamed, and nothing changed.',
        },
        at: error is AgentException ? error.at : null,
      );
    }
    // 6. Its agents, where it is now.
    final resuming = [...paused];
    paused.clear();
    final notBack = await pauses.resumeEach(resuming);
    if (notBack.isNotEmpty) {
      await _takeBack(projectId, to, undos, [
        for (final chatId in resuming)
          if (!notBack.containsKey(chatId)) chatId,
      ], notBack);
    }
    _log('project $projectId rename to $name, from $from');
  }

  /// Throws [AgentException] `invalid` when [to] isn't free for [from]:
  /// something there but a link to [from], or another project's folder.
  Future<void> _checkFree(String from, String to) async {
    if (!await freeFor(to, from) || await projects.holdsFolder(to)) {
      throw refusal(
        AgentErrorKind.invalid,
        'nothing moved: $to is there already',
        says:
            'There\'s a folder named ${to.split('/').last} there already. Pick '
            'another name.',
      );
    }
  }

  /// The chats of project [projectId].
  List<Chat> _chatsOf(int projectId) => [
    for (final chat in agents.chats.values)
      if (chat.projectId == projectId) chat,
  ];

  /// [project]'s folders as they are now: its own, its repository's
  /// linked worktrees, asked of git where it [stands], and its chats'.
  Future<Set<String>> _foldersOf(Project project, String stands) async => {
    project.folder,
    if (project.gitDir != null) ...await _worktreesOf(stands),
    for (final chat in _chatsOf(project.id!)) chat.cwd,
  };

  /// Runs [moves], project [projectId]'s rename to [name] from its first
  /// wait to its agents' resume, once no other rename's run: what each
  /// carries in Claude's and Codex's configs and the team's settings is
  /// read and written whole, and what it pauses and moves is read once
  /// the one before it is done. Its view says it waits meanwhile.
  Future<void> _alone(
    int projectId,
    String name,
    Future<void> Function() moves,
  ) async {
    final waits = _moving > 0;
    _moving++;
    final before = _moves;
    final mine = Completer<void>();
    _moves = mine.future;
    try {
      if (waits) {
        await _told(
          projectId,
          ProjectRenaming(name: name, waiting: true),
        );
        _log('project $projectId\'s rename waits for another\'s moves');
        await before;
        await _told(
          projectId,
          ProjectRenaming(name: name, waiting: false),
        );
      }
      await moves();
    } finally {
      _moving--;
      mine.complete();
    }
  }

  /// Step 6 failed: [notBack] didn't resume in [to], each with why. Those
  /// that did, [back], pause again at once, their turns ended as Pause
  /// now ends them; then what [undos] keeps is taken back, and each
  /// resumes where it was. When one of [back] is blocked, on an Allow?
  /// or its own dialog, which no pause ends, or doesn't pause, the
  /// rename stays, naming it, those it paused again resuming in [to].
  ///
  /// Throws [AgentException] `failed`, always.
  Future<Never> _takeBack(
    int projectId,
    String to,
    Undos undos,
    List<int> back,
    Map<int, String> notBack,
  ) async {
    final why = [
      for (final MapEntry(:key, :value) in notBack.entries)
        'chat $key didn\'t resume in $to: $value',
    ].join(' · ');
    _log('project $projectId\'s rename failed: $why');
    final names = pauses.namesOf(notBack.keys);
    final stays =
        'It has its new name, but $names couldn\'t resume. Resume '
        '${notBack.length > 1 ? 'each in its' : 'it in its'} chat.';
    final blocks = [for (final chatId in back) ?pauses.blockOf(chatId)];
    if (blocks.isNotEmpty) {
      throw refusal(
        AgentErrorKind.failed,
        '$why · it stays renamed: answer '
        '${blocks.length > 1 ? 'them' : 'it'} first · '
        '${blocks.join(' · ')}',
        says: stays,
      );
    }
    final List<int> again;
    try {
      again = await pauses.pauseEach(back, now: true);
    } on AgentException catch (error) {
      throw refusal(
        AgentErrorKind.failed,
        '$why · it stays renamed: ${error.message}',
        says: stays,
      );
    }
    await undos.run(_log);
    await pauses.resumeEach([...notBack.keys, ...again]);
    throw refusal(
      AgentErrorKind.failed,
      'nothing moved: $why',
      says: 'It keeps its name, as $names couldn\'t resume in the new folder.',
    );
  }

  /// Throws [AgentException] `invalid` for a [name] that isn't a folder's
  /// own: empty, with `/`, `.` or `..`, or hidden.
  static void _checkName(String name) {
    final why = name.isEmpty
        ? 'a project\'s name is its folder\'s, and can\'t be empty'
        : name.contains('/') || name.contains('\x00')
        ? 'a folder\'s name has no / in it: $name'
        : name == '.' || name == '..'
        ? '$name is no folder\'s name'
        : name.startsWith('.')
        ? 'a project\'s folder isn\'t hidden: $name'
        : null;
    if (why != null) {
      throw AgentException(kind: AgentErrorKind.invalid, message: why);
    }
  }

  /// Waits until none of the server's work runs in any of [folders],
  /// project [projectId]'s, its view naming the work it waits for
  /// meanwhile (L199): the one running longest, then, once that ends, the
  /// next, such as a land queued behind it.
  Future<void> _untilQuiet(
    int projectId,
    String name,
    Set<String> folders,
  ) async {
    var running = work.oldestIn(folders);
    if (running == null) return;
    FolderWorkView? told;
    for (; running != null; running = work.oldestIn(folders)) {
      final what = running.what;
      if (told == null ||
          what.kind != told.kind ||
          !_same(what.units, told.units)) {
        await _told(
          projectId,
          ProjectRenaming(name: name, waiting: true, waitsFor: what),
        );
        _log(
          'project $projectId\'s rename waits for ${_named(what)} in '
          '${running.folder}',
        );
        told = what;
      }
      await running.ended;
    }
    await _told(
      projectId,
      ProjectRenaming(name: name, waiting: false),
    );
  }

  /// [what] as the log names it: `A126 and L190's land`, `S148's review`,
  /// or `a review` with no unit.
  static String _named(FolderWorkView what) {
    final kind = what.kind == FolderWorkKind.land ? 'land' : 'review';
    final units = what.units;
    return switch (units.length) {
      0 => 'a $kind',
      1 => '${units.single}\'s $kind',
      _ =>
        '${units.sublist(0, units.length - 1).join(', ')} and '
            '${units.last}\'s $kind',
    };
  }

  static bool _same(List<String> a, List<String> b) =>
      a.length == b.length &&
      Iterable<int>.generate(a.length).every((i) => a[i] == b[i]);

  /// Step 5: [project], its folder moved to [to], points there, named
  /// [name], and so do its chats in it, Files' notes on lines in it (S132)
  /// and its repository's worktrees, each step kept in [undos]. A
  /// worktree beside the folder, with its notes, stays as it is. One you moved
  /// yourself has its git directory as its [place] has it, and what you said yes
  /// to there.
  Future<void> _point(
    Project project,
    String to,
    String name,
    Undos undos, {
    required ProjectPlace? place,
  }) async {
    final from = project.folder;
    final gitDir = project.gitDir;
    final movedGit = place != null
        ? place.gitDir
        : gitDir != null && holds(from, gitDir)
        ? movedTo(gitDir, from, to)
        : gitDir;
    await projects.moved(
      project.id!,
      folder: to,
      gitDir: movedGit,
      name: name,
      approvedAs: place == null ? project.approvedAs : place.mark,
    );
    folderMoved?.call(project.id!);
    undos.add('project ${project.id}\'s folder', () async {
      await projects.moved(
        project.id!,
        folder: from,
        gitDir: gitDir,
        name: project.name,
        approvedAs: project.approvedAs,
      );
      folderMoved?.call(project.id!);
    });
    final chats = await agents.moveFolder(from, to);
    undos.add('the chats\' folders', () async {
      await agents.moveFolder(to, from, only: chats.toSet());
    });
    final notes = await threads?.moveFolder(from, to) ?? const <int>[];
    undos.add('the notes\' folders', () async {
      await threads?.moveFolder(to, from, only: notes.toSet());
    });
    final opened = await pages?.moveFolder(from, to) ?? const <int>[];
    undos.add('the pages\' folders', () async {
      await pages?.moveFolder(to, from, only: opened.toSet());
    });
    await _carryLand(project.name, name, undos);
    if (gitDir != null && movedGit != null) {
      await _repair(from, to, gitDir, movedGit, undos);
    }
  }

  /// The team's settings' land for project [from], which they name by
  /// the project's name, renamed [to] as text ([withProjectRenamed]), the
  /// rest byte for byte, and kept in [undos]; nothing when they name none,
  /// or name [to] already.
  Future<void> _carryLand(String from, String to, Undos undos) async {
    final path = teamSettings;
    if (path == null) return;
    final file = File(path);
    if (!await file.exists()) return;
    final renamed = withProjectRenamed(await file.readAsString(), from, to);
    if (renamed == null) return;
    await replaceFile(file, renamed);
    _log('the team\'s settings land $to as they landed $from');
    undos.add('the team\'s settings\' land for $to', () async {
      final back = withProjectRenamed(await file.readAsString(), to, from);
      if (back != null) await replaceFile(file, back);
    });
  }

  /// The linked worktrees of [folder]'s repository, as git lists them.
  Future<List<String>> _worktreesOf(String folder) async {
    final listed = await WorktreeTurns.here.list(
      folder,
      () => _git(folder, ['worktree', 'list', '--porcelain']),
    );
    if (listed.exitCode != 0) return const [];
    final paths = [
      for (final line in '${listed.stdout}'.split('\n'))
        if (line.startsWith('worktree ')) line.substring('worktree '.length),
    ];
    // The first is the main worktree.
    return paths.skip(1).toList();
  }

  /// Repairs the links between the repository moved from [from] to [to],
  /// its git directory from [gitDir] to [movedGit], and its linked
  /// worktrees: `git worktree repair` with the new path of each that
  /// moved with it, then the `.git` file of each outside it pointed at
  /// [movedGit]. Each file it changes is kept as it was in [undos].
  Future<void> _repair(
    String from,
    String to,
    String gitDir,
    String movedGit,
    Undos undos,
  ) async {
    final admin = Directory('$movedGit/worktrees');
    if (!await admin.exists()) return;
    final inside = <String>[];
    final outside = <String>[];
    final before = <String, String>{};
    await for (final entry in admin.list(followLinks: false)) {
      if (entry is! Directory) continue;
      final backlink = File('${entry.path}/gitdir');
      if (!await backlink.exists()) continue;
      final text = await backlink.readAsString();
      final dotGit = text.trim();
      if (!dotGit.endsWith('/.git')) continue;
      final worktree = dotGit.substring(0, dotGit.length - '/.git'.length);
      before[backlink.path] = text;
      if (holds(from, worktree)) {
        final moved = movedTo(worktree, from, to);
        inside.add(moved);
        final file = File('$moved/.git');
        if (await file.exists()) before[file.path] = await file.readAsString();
      } else {
        outside.add(worktree);
      }
    }
    undos.add('the worktrees\' links', () async {
      for (final MapEntry(:key, :value) in before.entries) {
        await File(key).writeAsString(value, flush: true);
      }
    });
    if (inside.isNotEmpty) {
      // In no turn of its repository's worktrees ([WorktreeTurns]): a repair
      // reads no record another git has half made, as a list does.
      final repaired = await _git(to, ['worktree', 'repair', ...inside]);
      if (repaired.exitCode != 0) {
        throw refusal(
          AgentErrorKind.failed,
          'git worktree repair failed: '
          '${'${repaired.stderr}'.trim()}',
          says: 'Git couldn\'t repair the project\'s worktrees.',
        );
      }
    }
    for (final worktree in outside) {
      final file = File('$worktree/.git');
      if (!await file.exists()) continue;
      final text = await file.readAsString();
      final points = RegExp(
        r'^gitdir: (.*)$',
        multiLine: true,
      ).firstMatch(text);
      final named = points?.group(1)?.trim();
      if (named == null || !holds(gitDir, named)) continue;
      before.putIfAbsent(file.path, () => text);
      await file.writeAsString(
        text.replaceFirst(named, movedTo(named, gitDir, movedGit)),
        flush: true,
      );
    }
  }

  /// Its git (S895).
  late final _runs = GitRuns(
    git: git,
    environment: environment,
    starts: _starts,
  );

  Future<ProcessResult> _git(String folder, List<String> args) =>
      _runs.run(folder, args);
}
