import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:serverpod/serverpod.dart'
    show Column, ColumnOrderingOperations, Session, Uuid;

import '../agents/agent_service.dart';
import '../chats/chat_images.dart';
import '../generated/protocol.dart';
import '../github/github_client.dart';
import 'repositories.dart';
import 'ruddr_folder.dart';
import '../serial.dart';

/// A project as it's made (S126; [ProjectService.made]), and what a
/// clone's remotes name when it's a clone of the project's repository
/// (S100): the project's folder and its repository's remotes, none outside
/// git.
typedef MadeProject = ({Project project, Set<String> clonesName});

/// The projects and their notes (SPEC §6, §19).
///
/// A project is a folder its chats run in. A chat in a git repository
/// belongs to its main repository's project, that repository's main
/// worktree's top, so each worktree of it does too; a chat outside git, to
/// the project whose folder holds its own. The first chat in a folder
/// outside every project makes one, named after the folder, its palette by
/// shell.md's Avatars: the owner's projects by name, any other the one the
/// fewest projects have, earliest in the list. A chat in no project, in its
/// own folder in the home's `.ruddr/agents/no_project/`
/// (RuddrFolder.noProjectIn; S353), is in none, and makes none.
///
/// New project (S106; agents.md, A project of your own) makes one before
/// any agent runs there, with your name and your colour, which a later
/// pick changes; [watch] tells every project, then each one made and each
/// colour picked. Its folders come from Bring in's (`FoundAgents.folders`);
/// Another folder… completes as you type ([complete]).
///
/// A project's rename (S129; `ProjectRenames`) shows in its view while it
/// runs ([renaming]), and points it at its new folder and name ([moved]).
///
/// A note is yours: a title and text, its id a UUID v4 the app made. A save
/// creates it or overwrites it, the last one winning; a deleted note's id is
/// kept, so a later save of it is refused as gone. The images its text
/// carries are kept as a message's are (L114, S72), in the note's own
/// folder of [images], since a note has no chat: one a save leaves out
/// leaves the disk then, and a deleted note's go with its words.
///
/// A flag is a note an agent left (S150; flags.md): `ruddr state flag`
/// files it on its chat's project ([fileFlag]), naming the chat, the flag's
/// id in its state and the unit it came from, and its chat's state keeps
/// the same flag. Taking it out of the state takes its note out
/// ([unfileFlag]), and deleting its note takes it out of the state first
/// ([takeOutFlag]). The fold of a project's flags counts as new those
/// filed after you last opened it ([openFlags]). Any note can go to the
/// project's repository on GitHub as an issue ([postIssue]).
final class ProjectService {
  ProjectService({
    required this.withSession,
    this.images,
    this.home,
    this.gitHub,
    String git = 'git',
    Map<String, String>? environment,
    DateTime Function()? now,
    void Function(String message)? log,
  }) : _now = now ?? DateTime.now,
       _log = log ?? ((_) {}),
       repositories = Repositories(
         git: git,
         environment: environment,
         log: log,
       );

  final WithSession withSession;

  /// Where the notes' images are kept, with the chats'; none, and a note
  /// with images is refused.
  final ChatImages? images;

  /// What git says of the folders' repositories.
  final Repositories repositories;

  /// The server's home folder, which a folder you type reads `~` as; none,
  /// and such a folder is none.
  final String? home;

  /// GitHub, as your gh login, which Post as an issue writes to (S150);
  /// none, and it's refused.
  final GitHubClient? gitHub;

  /// Takes chat [chatId]'s flag [block] out of its state (S150), as a
  /// delete of its note does first: the chats' state's, set as the server
  /// starts; none, and the note goes alone.
  Future<void> Function(int chatId, String block)? takeOutFlag;

  /// Chat [chatId]'s name as the rail shows it, for a flag's author
  /// (S150): the rail's, set as the server starts; none, and none is
  /// named.
  String? Function(int chatId)? chatName;

  final DateTime Function() _now;
  final void Function(String message) _log;

  /// Each project made, each colour picked and each rename's step, told to
  /// [watch]'s listeners as it's kept.
  final _changes = StreamController<ProjectEvent>.broadcast(sync: true);

  /// Each project made, by New project or a chat's start, told at once as
  /// it's kept, before the call that made it answers (S126): New project's
  /// folders leave it out from then on (`FoundAgents.folders`), its
  /// clones' too.
  Stream<MadeProject> get made => _made.stream;
  final _made = StreamController<MadeProject>.broadcast(sync: true);

  /// How many folders [complete] answers at most.
  static const completions = 30;

  /// The palettes the owner's projects take, by their folders' names in
  /// lower case (shell.md, Avatars).
  static const named = {
    'larch': ProjectPalette.warm,
    'field_notebook': ProjectPalette.green,
    'pebble_sync_server': ProjectPalette.purple,
    'pebble_sync': ProjectPalette.purple,
    'serverpod': ProjectPalette.blue,
    'herdr': ProjectPalette.teal,
  };

  /// The palettes any other project takes, in this order.
  static const palettes = [
    ProjectPalette.warm,
    ProjectPalette.green,
    ProjectPalette.purple,
    ProjectPalette.blue,
    ProjectPalette.teal,
  ];

  /// The projects, in the order they were made.
  final _projects = <Project>[];

  /// Each rename while it runs, by its project's id (S129).
  final _renaming = <int, ProjectRenaming>{};

  /// The finding, making and colouring of projects, one at a time: two
  /// chats in one new folder make one project, and [watch]'s snapshot falls
  /// between two of them.
  Future<void> _finding = Future.value();

  /// The writes of notes, one at a time, in the order they came.
  final _writes = Serial();

  /// Whether the projects kept were read: every call waits for it, so one
  /// that comes as the server starts never finds a project missing.
  final _read = Completer<void>();

  /// Reads the projects kept.
  Future<void> start() async {
    try {
      final rows = await withSession(
        (session) => Project.db.find(session, orderBy: (t) => t.id),
      );
      _projects
        ..clear()
        ..addAll(rows);
      if (!_read.isCompleted) _read.complete();
    } on Object catch (error, stack) {
      if (!_read.isCompleted) _read.completeError(error, stack);
      rethrow;
    }
  }

  /// The project of a chat in [cwd], made when no project holds it; none
  /// for a folder of the chats in no project (S353).
  Future<int?> projectFor(String cwd) => _find(() => _projectFor(cwd));

  /// The project a chat in [cwd] would be in, as [projectFor] finds it,
  /// but never made: null when no project holds it yet (S67: a member
  /// comes from its coordinator's project only).
  Future<int?> projectHolding(String cwd) =>
      _find(() => _projectFor(cwd, make: false));

  /// The project each folder of [repositories] would be in, as
  /// [projectHolding] finds it, from what git said of it (S174: Bring in's
  /// read asks git once of each folder and each repository): its
  /// repository, null for a folder in none, and [remotes], each
  /// repository's by its git folder, none for one not given, a project's
  /// own too. Null for a folder no project holds yet.
  Future<Map<String, int?>> projectsHolding(
    Map<String, Repository?> repositories,
    Map<String, Set<String>> remotes,
  ) => _find(() async {
    await _read.future;
    final byRepository = <String, int?>{};
    final holding = <String, int?>{};
    for (final MapEntry(key: folder, value: repository)
        in repositories.entries) {
      if (repository == null) {
        holding[folder] = _holderOf(await Repositories.realPath(folder))?.id;
        continue;
      }
      final gitDir = repository.gitDir;
      if (!byRepository.containsKey(gitDir)) {
        byRepository[gitDir] =
            _ownerOf(repository)?.id ??
            (await _cloneOf(remotes[gitDir] ?? const {}, read: remotes))?.id;
      }
      holding[folder] = byRepository[gitDir];
    }
    return holding;
  });

  /// New project (S106; agents.md, A project of your own): the project of
  /// [folder], absolute or under `~`, before any agent runs there. One
  /// that holds it already, as [projectFor] finds it, its repository's, a
  /// worktree's or a clone's, answers as it is, [name] and [color] aside.
  /// Else a new one: at its repository's main worktree's top, or at
  /// [folder] itself outside git; named [name], or its folder's when
  /// that's blank; in [color], `#rrggbb` in any case, or none. Its palette
  /// is the one a chat's start would give it, which an app from before
  /// draws. With [makeFolder], as you confirmed it (L243), a folder that
  /// isn't there is made first, with any folders it's in that aren't
  /// either.
  ///
  /// Throws [AgentException]: `invalid` for a relative folder or a colour
  /// that isn't `#rrggbb`, for a folder of the chats in no project (S353),
  /// and for a folder it couldn't make, in the system's words, as one in a
  /// folder you can't write in or a file in its way; `notFound` for no
  /// folder there without [makeFolder].
  ///
  /// [made] is told when it made a new one, which two calls on one new
  /// folder can't both be, as each finds the other's (S358's `project
  /// new`).
  Future<ProjectView> make(
    String folder, {
    required String name,
    String? color,
    bool makeFolder = false,
    void Function()? made,
  }) => _find(() async {
    await _read.future;
    final colour = color == null ? null : _colorOf(color);
    final path = Repositories.withHome(folder, home);
    if (!path.startsWith('/')) {
      throw AgentException(
        kind: AgentErrorKind.invalid,
        message: 'a project\'s folder is absolute or under ~, not $folder',
      );
    }
    if (_inNoProject(path)) {
      throw AgentException(
        kind: AgentErrorKind.invalid,
        message: '$folder is a folder of the chats in no project',
      );
    }
    if (!await FileSystemEntity.isDirectory(path)) {
      if (!makeFolder) {
        throw AgentException(
          kind: AgentErrorKind.notFound,
          message: 'no folder at $folder',
        );
      }
      try {
        await Directory(path).create(recursive: true);
      } on FileSystemException catch (error) {
        throw AgentException(
          kind: AgentErrorKind.invalid,
          message:
              'couldn\'t make a folder at $folder: '
              '${error.osError?.message ?? error.message}',
        );
      }
      _log('made the folder $path for a new project');
    }
    final before = {for (final project in _projects) project.id};
    final id = await _projectFor(path, name: name, color: colour);
    if (!before.contains(id)) made?.call();
    return _counted(_project(id!));
  });

  /// Gives project [projectId] [color], `#rrggbb` in any case (S106; its
  /// Overview's dot): kept, and told to [watch]'s listeners. Returns it as
  /// it is now.
  ///
  /// Throws [AgentException]: `invalid` for a colour that isn't one;
  /// `notFound` for no such project.
  Future<ProjectView> setColor(int projectId, String color) => _find(() async {
    await _read.future;
    final colour = _colorOf(color);
    final project = _project(projectId);
    final kept = await _change(
      project.id!,
      (project) => project.copyWith(color: colour),
      (t) => [t.color],
    );
    _log('project ${kept.id} takes $colour');
    final view = await _counted(kept);
    _changes.add(ProjectEvent(kind: ProjectEventKind.changed, project: view));
    return view;
  });

  /// Every project, in the order they were made, then each one made and
  /// each colour picked (S106), as `projects.watch` streams them: the
  /// snapshot is taken between two of those, so it and the changes after
  /// it miss nothing and repeat nothing. A change of notes leaves it.
  Stream<ProjectEvent> watch() {
    StreamSubscription<ProjectEvent>? changes;
    var cancelled = false;
    late final StreamController<ProjectEvent> controller;
    controller = StreamController<ProjectEvent>(
      onListen: () {
        _find(() async {
          await _read.future;
          final projects = await list();
          if (cancelled) return;
          controller.add(
            ProjectEvent(kind: ProjectEventKind.snapshot, projects: projects),
          );
          changes = _changes.stream.listen(controller.add);
        }).catchError((Object error, StackTrace stack) {
          if (cancelled) return;
          controller.addError(error, stack);
          unawaited(controller.close());
        });
      },
      onCancel: () {
        cancelled = true;
        return changes?.cancel();
      },
    );
    return controller.stream;
  }

  /// Another folder…'s completion (S106): the folders in [typed]'s own
  /// folder whose names start with its last part, by name, at most
  /// [completions]; one whose name starts with `.` only once that part
  /// does. [typed] is absolute or under `~`, the server's [home], and each
  /// answer is written as it was, `~/Co` answering `~/Codes`; `~` alone
  /// reads as `~/`. A relative one, or one whose folder can't be read,
  /// answers none.
  Future<List<String>> complete(String typed) async {
    final String written;
    final String part;
    if (typed == '~') {
      (written, part) = ('~/', '');
    } else {
      final cut = typed.lastIndexOf('/');
      if (cut < 0) return const [];
      (written, part) = (typed.substring(0, cut + 1), typed.substring(cut + 1));
    }
    final parent = Repositories.withHome(written, home);
    if (!parent.startsWith('/')) return const [];
    final names = <String>[];
    try {
      await for (final entry in Directory(parent).list(followLinks: true)) {
        if (entry is! Directory) continue;
        final name = entry.path.substring(entry.path.lastIndexOf('/') + 1);
        if (!name.startsWith(part)) continue;
        if (name.startsWith('.') && !part.startsWith('.')) continue;
        names.add(name);
      }
    } on FileSystemException {
      return const [];
    }
    names.sort((a, b) {
      final byName = a.toLowerCase().compareTo(b.toLowerCase());
      return byName != 0 ? byName : a.compareTo(b);
    });
    return [for (final name in names.take(completions)) '$written$name'];
  }

  /// [color] as a project keeps it, `#rrggbb` in lower case.
  ///
  /// Throws [AgentException] `invalid` for one that isn't `#rrggbb`.
  static String _colorOf(String color) {
    if (!RegExp(r'^#[0-9a-fA-F]{6}$').hasMatch(color)) {
      throw AgentException(
        kind: AgentErrorKind.invalid,
        message: 'a project\'s colour is #rrggbb, not $color',
      );
    }
    return color.toLowerCase();
  }

  /// [find] once the finding before it is done, the next waiting on it.
  Future<T> _find<T>(Future<T> Function() find) {
    final found = _finding.then((_) => find());
    _finding = found.then<void>((_) {}, onError: (Object _) {});
    return found;
  }

  /// Project [projectId] as it's kept now (S129), its repository as its
  /// folder holds it now ([_repositoryOf]; S212): Files' and Work's reads
  /// take it so.
  ///
  /// Throws [AgentException] `notFound` for no such project.
  Future<Project> project(int projectId) async {
    await _read.future;
    return _repositoryOf(_project(projectId));
  }

  /// Project [projectId] as the app shows it now (S129).
  ///
  /// Throws [AgentException] `notFound` for no such project.
  Future<ProjectView> view(int projectId) async {
    await _read.future;
    return _counted(_project(projectId));
  }

  /// Whether a project's folder is [folder] (S129).
  Future<bool> holdsFolder(String folder) async {
    await _read.future;
    return _projects.any((project) => project.folder == folder);
  }

  /// Whether project [projectId] renames now, or waits to (S129): its
  /// rename holds it (S156, ruling 4).
  bool isRenaming(int projectId) => _renaming.containsKey(projectId);

  /// Project [projectId]'s rename while it runs, as [watch]'s listeners
  /// see it, or with null, no longer (S129).
  Future<void> renaming(int projectId, ProjectRenaming? renaming) =>
      _find(() async {
        await _read.future;
        final project = _project(projectId);
        if (renaming == null) {
          if (_renaming.remove(projectId) == null) return;
        } else {
          _renaming[projectId] = renaming;
        }
        _changes.add(
          ProjectEvent(
            kind: ProjectEventKind.changed,
            project: await _counted(project),
          ),
        );
      });

  /// Points project [projectId] at [folder], its repository's git
  /// directory at [gitDir], named [name] (S129: its rename moved its
  /// folder): kept, and told to [watch]'s listeners. Its remotes are read
  /// again from its new folder. Returns it as kept.
  ///
  /// Throws [AgentException] `notFound` for no such project.
  Future<Project> moved(
    int projectId, {
    required String folder,
    required String? gitDir,
    required String name,
  }) => _find(() async {
    await _read.future;
    _project(projectId);
    final kept = await _change(
      projectId,
      (project) => project.copyWith(folder: folder, gitDir: gitDir, name: name),
      (t) => [t.folder, t.gitDir, t.name],
    );
    _remotes.remove(projectId);
    _gitHubs.remove(projectId);
    _log('project $projectId is $name, at $folder');
    _changes.add(
      ProjectEvent(
        kind: ProjectEventKind.changed,
        project: await _counted(kept),
      ),
    );
    return kept;
  });

  /// Project [projectId]'s folder, where its own roles and team templates
  /// are (S101; Roles); null for no such project.
  Future<String?> folderOf(int projectId) async {
    await _read.future;
    return _projects.where((p) => p.id == projectId).firstOrNull?.folder;
  }

  /// The project of [cwd], made when none holds it and [make], named
  /// [name] or after its folder, in [color] or none; none for a folder of
  /// the chats in no project, which makes none (S353).
  Future<int?> _projectFor(
    String cwd, {
    bool make = true,
    String? name,
    String? color,
  }) async {
    await _read.future;
    if (_inNoProject(cwd)) return null;
    final folder = await Repositories.realPath(cwd);
    final repository = await repositories.of(folder);
    if (repository case (:final gitDir, :final top, worktree: _)) {
      if (_ownerOf(repository) case final project?) return project.id!;
      // A clone, where its remote's repository is (S100; agents.md, By
      // repository): the project whose repository it was cloned from.
      final remotes = await repositories.remotesOf(top);
      if (await _cloneOf(remotes) case final project?) return project.id!;
      return make
          ? _make(
              top,
              gitDir: gitDir,
              remotes: remotes,
              name: name,
              color: color,
            )
          : null;
    }
    return _holderOf(folder)?.id ??
        (make ? await _make(folder, name: name, color: color) : null);
  }

  /// Whether [folder] is the home's folder of the chats in no project, or
  /// one in it (RuddrFolder.inNoProject; S353): none without a home.
  bool _inNoProject(String folder) => switch (home) {
    final home? => RuddrFolder.inNoProject(home, folder),
    null => false,
  };

  /// The project of [repository] itself: by its git folder, or its main
  /// worktree's top as the project's folder; null for none.
  Project? _ownerOf(Repository repository) {
    for (final project in _projects) {
      if (project.gitDir == repository.gitDir ||
          project.folder == repository.top) {
        return project;
      }
    }
    return null;
  }

  /// The project whose folder holds [folder], in no repository, the
  /// deepest; null for none.
  Project? _holderOf(String folder) {
    Project? holder;
    for (final project in _projects) {
      if (_holds(project.folder, folder) &&
          (holder == null || project.folder.length > holder.folder.length)) {
        holder = project;
      }
    }
    return holder;
  }

  /// The project whose repository a repository of [remotes] was cloned
  /// from, or from whose remote both were (S100): one of [remotes] names
  /// the project's folder, or one of its remotes. The earliest project
  /// first; none for a repository with no remote. A project made of a
  /// folder in no repository counts once its folder is a repository's top
  /// (S106), which it then keeps as its own. A project's own remotes are
  /// [read]'s, by its git folder, when a read just found them (S174).
  Future<Project?> _cloneOf(
    Set<String> remotes, {
    Map<String, Set<String>> read = const {},
  }) async {
    if (remotes.isEmpty) return null;
    for (final each in [..._projects]) {
      final project = await _repositoryOf(each);
      final gitDir = project.gitDir;
      if (gitDir == null) continue;
      final keys = switch (read[gitDir]) {
        final remotes? => {project.folder, ...remotes},
        null => await _keysOf(project),
      };
      if (keys.any(remotes.contains)) return project;
    }
    return null;
  }

  /// [project] with its repository as its folder holds it now: the one
  /// place that answers it (S106, S212), so no read misses an adoption.
  /// One made of a folder in no repository takes the git directory of the
  /// repository whose top its folder has become, kept as its own
  /// ([_adopt]), and is told as changed; else it's as given. Two reads at
  /// once both adopt it, the same git directory, as S106's reads did.
  Future<Project> _repositoryOf(Project project) async => project.gitDir != null
      ? project
      : await _nowARepository(project) ?? project;

  /// [project], made of a folder in no repository, with the git directory
  /// of the repository whose top its folder is now, kept ([_adopt]); null
  /// while its folder is no repository's top.
  Future<Project?> _nowARepository(Project project) async {
    final dotGit = await FileSystemEntity.type('${project.folder}/.git');
    if (dotGit == FileSystemEntityType.notFound) return null;
    final repository = await repositories.of(project.folder);
    if (repository == null || repository.top != project.folder) return null;
    return _adopt(project, repository.gitDir);
  }

  /// Keeps [gitDir] as [project]'s, made of its folder before git was
  /// (S106): its worktrees and its clones find it by it, after a restart
  /// too, and the app is told it as changed, a repository now (S212).
  /// Returns it as kept.
  Future<Project> _adopt(Project project, String gitDir) async {
    final kept = await _change(
      project.id!,
      (project) => project.copyWith(gitDir: gitDir),
      (t) => [t.gitDir],
    );
    _log('project ${kept.id} is the repository at ${kept.folder} now');
    _changes.add(
      ProjectEvent(
        kind: ProjectEventKind.changed,
        project: await _counted(kept),
      ),
    );
    return kept;
  }

  /// Keeps [change] of project [projectId], writing its [columns] alone:
  /// the project kept here takes [change] over what it holds then, so
  /// another change made meanwhile stays, as a repository's adoption on a
  /// read ([_gitHubOf], S150) beside a write of the flags' fold. Returns
  /// it as kept.
  Future<Project> _change(
    int projectId,
    Project Function(Project project) change,
    List<Column> Function(ProjectTable t) columns,
  ) async {
    await withSession(
      (session) => Project.db.updateRow(
        session,
        change(_project(projectId)),
        columns: columns,
      ),
    );
    final kept = change(_project(projectId));
    _projects[_projects.indexWhere((each) => each.id == projectId)] = kept;
    return kept;
  }

  /// [project]'s folder and its repository's remotes (S100), as [_cloneOf]
  /// reads them: read again once its git directory's config changed, as a
  /// remote added since changes it (S106).
  Future<Set<String>> _keysOf(Project project) async {
    final stamp = await _stampOf(File('${project.gitDir}/config'));
    if (_remotes[project.id!] case (
      stamp: final kept,
      :final keys,
    ) when kept == stamp) {
      return keys;
    }
    final keys = {
      project.folder,
      ...await repositories.remotesOf(project.folder),
    };
    _remotes[project.id!] = (stamp: stamp, keys: keys);
    return keys;
  }

  /// When [file] was last changed, and its size; null when it isn't there.
  static Future<String?> _stampOf(File file) async {
    final stat = await file.stat();
    if (stat.type == FileSystemEntityType.notFound) return null;
    return '${stat.modified.microsecondsSinceEpoch} ${stat.size}';
  }

  /// Each git project's folder and its remotes, as [_keysOf] last read
  /// them, with its config's stamp then.
  final _remotes = <int, ({String? stamp, Set<String> keys})>{};

  /// A new project of [folder], named [name], or after the folder when
  /// that's blank or none, in [color] or none, its repository's [remotes]
  /// for one in git; told to [made] and [watch]'s listeners once kept.
  Future<int> _make(
    String folder, {
    String? gitDir,
    Set<String> remotes = const {},
    String? name,
    String? color,
  }) async {
    final given = name?.trim() ?? '';
    final named = given.isNotEmpty
        ? given
        : folder == '/'
        ? '/'
        : folder.substring(folder.lastIndexOf('/') + 1);
    final project = await withSession(
      (session) => Project.db.insertRow(
        session,
        Project(
          name: named,
          folder: folder,
          gitDir: gitDir,
          palette: paletteFor(named, [
            for (final project in _projects) project.palette,
          ]),
          color: color,
          createdAt: _now().toUtc(),
        ),
      ),
    );
    _projects.add(project);
    _log('made project ${project.id}, $named, of $folder');
    _made.add((
      project: project,
      clonesName: gitDir == null ? const {} : {folder, ...remotes},
    ));
    _changes.add(
      ProjectEvent(
        kind: ProjectEventKind.changed,
        project: await _view(project, 0),
      ),
    );
    return project.id!;
  }

  /// The palette a new project named [name] takes, the projects there are
  /// holding [held] (shell.md, Avatars): one of the owner's by its name in
  /// any case, else the one the fewest hold, earliest in [palettes].
  static ProjectPalette paletteFor(
    String name,
    Iterable<ProjectPalette> held,
  ) {
    if (named[name.toLowerCase()] case final palette?) return palette;
    ProjectPalette? fewest;
    var least = 0;
    for (final palette in palettes) {
      final holding = held.where((each) => each == palette).length;
      if (fewest == null || holding < least) {
        fewest = palette;
        least = holding;
      }
    }
    return fewest!;
  }

  /// The projects, in the order they were made, each with its notes'
  /// count.
  Future<List<ProjectView>> list() async {
    await _read.future;
    final counts = <int, int>{};
    final notes = await withSession(
      (session) =>
          Note.db.find(session, where: (t) => t.deletedAt.equals(null)),
    );
    for (final note in notes) {
      counts[note.projectId] = (counts[note.projectId] ?? 0) + 1;
    }
    return [
      for (final project in _projects)
        await _view(project, counts[project.id] ?? 0),
    ];
  }

  /// [project] as the app shows it, with its notes' count.
  Future<ProjectView> _counted(Project project) async {
    final notes = await withSession(
      (session) => Note.db.count(
        session,
        where: (t) => t.projectId.equals(project.id) & t.deletedAt.equals(null),
      ),
    );
    return _view(project, notes);
  }

  /// [project] as the app shows it, with [notes] notes, its rename while
  /// it runs, whether it's a repository, as its folder holds one now
  /// ([_repositoryOf]), and its repository on GitHub.
  Future<ProjectView> _view(Project project, int notes) async {
    final now = await _repositoryOf(project);
    return ProjectView(
      id: now.id!,
      name: now.name,
      folder: now.folder,
      palette: now.palette,
      color: now.color,
      notes: notes,
      renaming: _renaming[now.id],
      gitHub: await _gitHubOf(now),
      repository: now.gitDir != null,
      flagsSeenAt: now.flagsSeenAt,
    );
  }

  /// [project]'s repository on GitHub, as `owner/name` (S150), as
  /// [Repositories.gitHubOf] reads it: kept until its git config changes;
  /// none for a project outside git. One made of a folder in no
  /// repository counts once its folder is a repository's top
  /// ([_repositoryOf]), as [_cloneOf] has it (S106).
  Future<String?> _gitHubOf(Project given) async {
    final project = await _repositoryOf(given);
    if (project.gitDir == null) return null;
    final stamp = await _stampOf(File('${project.gitDir}/config'));
    if (_gitHubs[project.id!] case (
      stamp: final kept,
      :final gitHub,
    ) when kept == stamp) {
      return gitHub;
    }
    final gitHub = await repositories.gitHubOf(project.folder);
    _gitHubs[project.id!] = (stamp: stamp, gitHub: gitHub);
    return gitHub;
  }

  /// Each git project's repository on GitHub, as [_gitHubOf] last read it,
  /// with its config's stamp then.
  final _gitHubs = <int, ({String? stamp, String? gitHub})>{};

  /// Project [projectId]'s notes, the last updated first.
  ///
  /// Throws [AgentException] `notFound` for no such project.
  Future<List<NoteView>> notes(int projectId) async {
    await _read.future;
    _project(projectId);
    final notes = await withSession(
      (session) => Note.db.find(
        session,
        where: (t) => t.projectId.equals(projectId) & t.deletedAt.equals(null),
        orderBy: (t) => t.updatedAt.desc(),
      ),
    );
    return [for (final note in notes) _viewOf(note)];
  }

  /// Saves [note]: a new one in its project, or over the one with its id,
  /// the last save winning; its time is the server's. Returns it as saved.
  /// Its images (L114) are the ids it names, each empty one the next of
  /// [images], saved in the note's folder, and its id in that place; an
  /// image the note kept that it no longer names leaves the disk.
  ///
  /// Throws [AgentException]: `invalid` for an id that isn't a UUID v4, a
  /// note moved to another project, an image's id that isn't one, new
  /// images that aren't as many as its empty ids, or one refused as a
  /// message's is; `notFound` for no such project; `gone` for a note
  /// deleted since.
  Future<NoteView> save(
    NoteView note, {
    List<ChatImage> images = const [],
  }) => _write(() => _save(note.copyWith(id: note.id.toLowerCase()), images));

  Future<NoteView> _save(NoteView note, List<ChatImage> added) async {
    await _read.future;
    if (!_uuid.hasMatch(note.id)) {
      throw AgentException(
        kind: AgentErrorKind.invalid,
        message: 'a note\'s id is a UUID v4, not ${note.id}',
      );
    }
    _project(note.projectId);
    final named = note.images ?? const <String>[];
    _checkImages(note.id, named, added);
    final at = _now().toUtc();
    final folder = ImageFolder.note(note.id);
    final (saved, left) = await withSession((session) async {
      final kept = await Note.db.findFirstRow(
        session,
        where: (t) => t.uuid.equals(note.id),
      );
      if (kept?.deletedAt != null) {
        throw AgentException(
          kind: AgentErrorKind.gone,
          message: 'note ${note.id} was deleted',
        );
      }
      if (kept != null && kept.projectId != note.projectId) {
        throw AgentException(
          kind: AgentErrorKind.invalid,
          message: 'note ${note.id} is project ${kept.projectId}\'s',
        );
      }
      // The new images are kept first, so the row names them once it is
      // written, and go again if it isn't.
      final store = images;
      final paths = store == null || added.isEmpty
          ? const <String>[]
          : store.saveIn(folder, added);
      final newIds = [for (final path in paths) store!.idIn(folder, path)!];
      var next = 0;
      final ids = [for (final id in named) id.isEmpty ? newIds[next++] : id];
      final Note row;
      try {
        row = kept == null
            ? await Note.db.insertRow(
                session,
                Note(
                  uuid: note.id,
                  projectId: note.projectId,
                  title: note.title,
                  text: note.text,
                  images: ids.isEmpty ? null : ids,
                  updatedAt: at,
                ),
              )
            : await Note.db.updateRow(
                session,
                kept.copyWith(
                  title: note.title,
                  text: note.text,
                  images: ids.isEmpty ? null : ids,
                  updatedAt: at,
                ),
              );
      } catch (_) {
        if (paths.isNotEmpty) store!.dropIn(folder, paths);
        rethrow;
      }
      final left = [
        for (final id in kept?.images ?? const <String>[])
          if (!ids.contains(id)) id,
      ];
      return (row, left);
    });
    // What it no longer names leaves the disk once it no longer names it.
    if (left.isNotEmpty) {
      final store = images;
      store?.dropIn(folder, [for (final id in left) store.pathIn(folder, id)]);
    }
    return _viewOf(saved);
  }

  /// Refuses a save of note [id] naming the images [named], with the new
  /// [added], before anything is kept: an id that isn't an image's, new
  /// ones that aren't as many as its empty ids, or one refused as a
  /// message's is (S72).
  ///
  /// Throws [AgentException] `invalid`.
  void _checkImages(String id, List<String> named, List<ChatImage> added) {
    for (final each in named) {
      if (each.isNotEmpty && !ChatImages.isId(each)) {
        throw AgentException(
          kind: AgentErrorKind.invalid,
          message: '$each is no image\'s id',
        );
      }
    }
    final empty = named.where((each) => each.isEmpty).length;
    if (empty != added.length) {
      throw AgentException(
        kind: AgentErrorKind.invalid,
        message: 'note $id names $empty new images and carries ${added.length}',
      );
    }
    if (added.isEmpty) return;
    if (images == null) {
      throw AgentException(
        kind: AgentErrorKind.invalid,
        message: 'this server keeps no images',
      );
    }
    ChatImages.check(added);
  }

  /// The bytes of note [noteId]'s image [imageId], from the note's own
  /// folder (L114).
  ///
  /// Throws [AgentException] `notFound` for one that isn't there, a note's
  /// id that isn't a UUID v4, or with no [images] store.
  Future<ByteData> image(String noteId, String imageId) async {
    final id = noteId.toLowerCase();
    final store = images;
    if (store == null || !_uuid.hasMatch(id)) {
      throw AgentException(
        kind: AgentErrorKind.notFound,
        message: 'no image $imageId in note $noteId',
      );
    }
    return store.readIn(ImageFolder.note(id), imageId);
  }

  /// Deletes note [id], keeping its id so it is never saved again; nothing
  /// for one deleted already. A flag's goes out of its chat's state first
  /// ([takeOutFlag], S150), so a stop between the two leaves the note,
  /// which the state's start takes out then.
  ///
  /// Throws [AgentException] `notFound` for no note with that id.
  Future<void> delete(String id) async {
    // Read after the saves before it, as they came.
    final kept = await _write(() async {
      await _read.future;
      return withSession(
        (session) => Note.db.findFirstRow(
          session,
          where: (t) => t.uuid.equals(id.toLowerCase()),
        ),
      );
    });
    if (kept == null) {
      throw AgentException(
        kind: AgentErrorKind.notFound,
        message: 'no note $id',
      );
    }
    if (kept.deletedAt != null) return;
    if ((kept.byChatId, kept.byBlock) case (final chatId?, final block?)) {
      await takeOutFlag?.call(chatId, block);
    }
    await _write(() => _deleted(kept.uuid));
  }

  /// Deletes the note whose id is [uuid], unless it's deleted already: its
  /// words go, and its images, and only the id stays.
  Future<void> _deleted(String uuid) => withSession((session) async {
    final kept = await Note.db.findFirstRow(
      session,
      where: (t) => t.uuid.equals(uuid),
    );
    if (kept == null || kept.deletedAt != null) return;
    await Note.db.updateRow(
      session,
      kept.copyWith(
        title: '',
        text: '',
        images: null,
        deletedAt: _now().toUtc(),
      ),
    );
    await images?.forgetIn(ImageFolder.note(kept.uuid));
  });

  /// Files chat [chatId]'s flag [block] as a note of project [projectId]
  /// (S150; flags.md, A flag is a note an agent left), as `ruddr state
  /// flag` writes it: its [title] and its [text], the chat as its author
  /// and the unit it came from read from [block] ([unitOf]). A flag filed
  /// already, standing, takes the new words, its time moving to now, or
  /// [at]; one taken out since is filed anew, under a new id.
  ///
  /// Throws [AgentException] `notFound` for no such project.
  Future<void> fileFlag({
    required int projectId,
    required int chatId,
    required String block,
    required String title,
    required String text,
    DateTime? at,
  }) => _write(() async {
    await _read.future;
    _project(projectId);
    final time = (at ?? _now()).toUtc();
    await withSession((session) async {
      final kept = await _flagIn(session, chatId, block);
      if (kept == null) {
        await Note.db.insertRow(
          session,
          Note(
            uuid: const Uuid().v4(),
            projectId: projectId,
            title: title,
            text: text,
            updatedAt: time,
            byChatId: chatId,
            byBlock: block,
            byUnit: unitOf(block),
          ),
        );
      } else {
        await Note.db.updateRow(
          session,
          kept.copyWith(title: title, text: text, updatedAt: time),
        );
      }
    });
  });

  /// Deletes the note of chat [chatId]'s flag [block], as its state takes
  /// the flag out (S150): nothing for none standing.
  Future<void> unfileFlag(int chatId, String block) => _write(() async {
    await _read.future;
    final kept = await withSession(
      (session) => _flagIn(session, chatId, block),
    );
    if (kept != null) await _deleted(kept.uuid);
  });

  /// The flags filed and standing, by their chat's id and their id in
  /// that chat's state, each with its note's time (S150).
  Future<Map<(int, String), DateTime>> flagsFiled() async {
    await _read.future;
    final notes = await withSession(
      (session) => Note.db.find(
        session,
        where: (t) => t.byChatId.notEquals(null) & t.deletedAt.equals(null),
      ),
    );
    return {
      for (final note in notes)
        if ((note.byChatId, note.byBlock) case (final chatId?, final block?))
          (chatId, block): note.updatedAt,
    };
  }

  /// The flags' fold of each of [projectIds] counted as seen now, where it
  /// was never opened (S150): the flags the state's start files from
  /// before S150 come as they stood, with no dot.
  Future<void> flagsSeenWhereNone(Set<int> projectIds) => _find(() async {
    await _read.future;
    final at = _now().toUtc();
    for (final project in [..._projects]) {
      if (!projectIds.contains(project.id) || project.flagsSeenAt != null) {
        continue;
      }
      await _seenFlags(project, at);
    }
  });

  /// Opens project [projectId]'s flags' fold (S150; flags.md): the flags
  /// filed until now count as seen, on every device, and [watch] tells the
  /// project as it is now. Never moved back.
  ///
  /// Throws [AgentException] `notFound` for no such project.
  Future<void> openFlags(int projectId) => _find(() async {
    await _read.future;
    final project = _project(projectId);
    final at = _now().toUtc();
    if (project.flagsSeenAt case final seen? when !at.isAfter(seen)) return;
    await _seenFlags(project, at);
  });

  /// Keeps [project]'s flags seen at [at], and tells [watch]'s listeners.
  Future<void> _seenFlags(Project project, DateTime at) async {
    final kept = await _change(
      project.id!,
      (project) => project.copyWith(flagsSeenAt: at),
      (t) => [t.flagsSeenAt],
    );
    _changes.add(
      ProjectEvent(
        kind: ProjectEventKind.changed,
        project: await _counted(kept),
      ),
    );
  }

  /// Post as an issue (S150; flags.md; github.md, What Post sends): a new
  /// issue of note [noteId]'s project's repository on GitHub, [title] and
  /// [body] as you wrote them in Post, by your gh login. Once GitHub has
  /// it, the note goes as [delete] takes it, a flag's out of its chat's
  /// state too. Returns the issue's number and page. A Post of a note
  /// while one of it is under way answers as that one does, so it makes
  /// one issue.
  ///
  /// Throws [AgentException]: `notFound` for no such note, or one deleted;
  /// `invalid` for a blank [title], or a project with no repository on
  /// GitHub; `unavailable` with GitHub off on this server; `failed` with
  /// GitHub's reason when it didn't take the issue, the note kept.
  Future<PostedIssue> postIssue(String noteId, String title, String body) {
    final id = noteId.toLowerCase();
    if (_posting[id] case final under?) return under;
    final posting = _posting[id] = _post(id, title, body);
    return posting.whenComplete(() {
      if (identical(_posting[id], posting)) _posting.remove(id);
    });
  }

  /// The Posts as an issue under way, by their note's id.
  final _posting = <String, Future<PostedIssue>>{};

  Future<PostedIssue> _post(String noteId, String title, String body) async {
    await _read.future;
    final note = await withSession(
      (session) =>
          Note.db.findFirstRow(session, where: (t) => t.uuid.equals(noteId)),
    );
    if (note == null || note.deletedAt != null) {
      throw AgentException(
        kind: AgentErrorKind.notFound,
        message: 'no note $noteId',
      );
    }
    final named = title.trim();
    if (named.isEmpty) {
      throw AgentException(
        kind: AgentErrorKind.invalid,
        message: 'an issue needs its title',
      );
    }
    final project = _project(note.projectId);
    final repository =
        await _gitHubOf(project) ??
        (throw AgentException(
          kind: AgentErrorKind.invalid,
          message: '${project.name} has no repository on GitHub',
        ));
    final client =
        gitHub ??
        (throw AgentException(
          kind: AgentErrorKind.unavailable,
          message: 'GitHub is off on this server',
        ));
    final Object? answer;
    try {
      answer = await client.post('/repos/$repository/issues', {
        'title': named,
        'body': body,
      });
    } on GitHubException catch (error) {
      throw AgentException(
        kind: AgentErrorKind.failed,
        message: 'GitHub didn\'t take the issue: ${error.message}',
      );
    }
    if (answer case {
      'number': final int number,
      'html_url': final String url,
    }) {
      _log('note ${note.uuid} is $repository#$number');
      try {
        await delete(note.uuid);
      } on Object catch (error) {
        // The issue is GitHub's now: its note stays, said here.
        _log('could not delete note ${note.uuid}, posted: $error');
      }
      return PostedIssue(number: number, url: url);
    }
    throw AgentException(
      kind: AgentErrorKind.failed,
      message: 'GitHub answered no issue for $repository',
    );
  }

  /// The unit a flag [block] came from (S150), as `L179`: the first of its
  /// `-` parts that is a letter and digits, as `l179`, `f-a101` or
  /// `fl-a57-l53-s67`'s `a57`, in upper case; null for none.
  static String? unitOf(String block) {
    for (final part in block.split('-')) {
      if (RegExp(r'^[a-z][0-9]+$').hasMatch(part)) return part.toUpperCase();
    }
    return null;
  }

  /// The note of chat [chatId]'s flag [block] standing, if any.
  static Future<Note?> _flagIn(Session session, int chatId, String block) =>
      Note.db.findFirstRow(
        session,
        where: (t) =>
            t.byChatId.equals(chatId) &
            t.byBlock.equals(block) &
            t.deletedAt.equals(null),
      );

  Future<T> _write<T>(Future<T> Function() write) => _writes.run(write);

  Project _project(int projectId) =>
      _projects.where((p) => p.id == projectId).firstOrNull ??
      (throw AgentException(
        kind: AgentErrorKind.notFound,
        message: 'no project $projectId',
      ));

  /// [note] as the app shows it, a flag's with its chat as the rail names
  /// it now.
  NoteView _viewOf(Note note) => NoteView(
    id: note.uuid,
    projectId: note.projectId,
    title: note.title,
    text: note.text,
    images: note.images,
    updatedAt: note.updatedAt,
    by: switch (note.byChatId) {
      final chatId? => NoteAuthor(
        chatId: chatId,
        name: chatName?.call(chatId),
        unit: note.byUnit,
      ),
      null => null,
    },
  );

  /// A UUID v4, in lower case.
  static final _uuid = RegExp(
    r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
  );

  /// Whether [outer] is [inner] or holds it.
  static bool _holds(String outer, String inner) =>
      inner == outer || inner.startsWith(outer == '/' ? '/' : '$outer/');
}
