import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:serverpod/serverpod.dart' show ColumnOrderingOperations;

import '../agents/agent_service.dart';
import '../chats/chat_images.dart';
import '../generated/protocol.dart';
import 'repositories.dart';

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
/// fewest projects have, earliest in the list.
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
final class ProjectService {
  ProjectService({
    required this.withSession,
    this.images,
    this.home,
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
  Future<void> _writing = Future.value();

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

  /// The project of a chat in [cwd], made when no project holds it.
  Future<int> projectFor(String cwd) =>
      _find(() async => (await _projectFor(cwd))!);

  /// The project a chat in [cwd] would be in, as [projectFor] finds it,
  /// but never made: null when no project holds it yet (S67: a member
  /// comes from its coordinator's project only).
  Future<int?> projectHolding(String cwd) =>
      _find(() => _projectFor(cwd, make: false));

  /// New project (S106; agents.md, A project of your own): the project of
  /// [folder], absolute or under `~`, before any agent runs there. One
  /// that holds it already, as [projectFor] finds it, its repository's, a
  /// worktree's or a clone's, answers as it is, [name] and [color] aside.
  /// Else a new one: at its repository's main worktree's top, or at
  /// [folder] itself outside git; named [name], or its folder's when
  /// that's blank; in [color], `#rrggbb` in any case, or none. Its palette
  /// is the one a chat's start would give it, which an app from before
  /// draws.
  ///
  /// Throws [AgentException]: `invalid` for a relative folder or a colour
  /// that isn't `#rrggbb`; `notFound` for no folder there.
  Future<ProjectView> make(
    String folder, {
    required String name,
    String? color,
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
    if (!await FileSystemEntity.isDirectory(path)) {
      throw AgentException(
        kind: AgentErrorKind.notFound,
        message: 'no folder at $folder',
      );
    }
    final id = await _projectFor(path, name: name, color: colour);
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
    final kept = await withSession(
      (session) =>
          Project.db.updateRow(session, project.copyWith(color: colour)),
    );
    _projects[_projects.indexOf(project)] = kept;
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

  /// Project [projectId] as it's kept now (S129).
  ///
  /// Throws [AgentException] `notFound` for no such project.
  Future<Project> project(int projectId) async {
    await _read.future;
    return _project(projectId);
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
    final project = _project(projectId);
    final kept = await withSession(
      (session) => Project.db.updateRow(
        session,
        project.copyWith(folder: folder, gitDir: gitDir, name: name),
      ),
    );
    _projects[_projects.indexOf(project)] = kept;
    _remotes.remove(projectId);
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
  /// [name] or after its folder, in [color] or none.
  Future<int?> _projectFor(
    String cwd, {
    bool make = true,
    String? name,
    String? color,
  }) async {
    await _read.future;
    final folder = await Repositories.realPath(cwd);
    final repository = await repositories.of(folder);
    if (repository case (:final gitDir, :final top, worktree: _)) {
      for (final project in _projects) {
        if (project.gitDir == gitDir || project.folder == top) {
          return project.id!;
        }
      }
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
    Project? holder;
    for (final project in _projects) {
      if (_holds(project.folder, folder) &&
          (holder == null || project.folder.length > holder.folder.length)) {
        holder = project;
      }
    }
    return holder?.id ??
        (make ? await _make(folder, name: name, color: color) : null);
  }

  /// The project whose repository a repository of [remotes] was cloned
  /// from, or from whose remote both were (S100): one of [remotes] names
  /// the project's folder, or one of its remotes. The earliest project
  /// first; none for a repository with no remote. A project made of a
  /// folder in no repository counts once its folder is a repository's top
  /// (S106), which it then keeps as its own.
  Future<Project?> _cloneOf(Set<String> remotes) async {
    if (remotes.isEmpty) return null;
    for (var project in [..._projects]) {
      if (project.gitDir == null) {
        project = await _nowARepository(project) ?? project;
        if (project.gitDir == null) continue;
      }
      if ((await _keysOf(project)).any(remotes.contains)) return project;
    }
    return null;
  }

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
  /// too. Returns it as kept.
  Future<Project> _adopt(Project project, String gitDir) async {
    final kept = await withSession(
      (session) =>
          Project.db.updateRow(session, project.copyWith(gitDir: gitDir)),
    );
    final at = _projects.indexWhere((each) => each.id == kept.id);
    if (at >= 0) _projects[at] = kept;
    _log('project ${kept.id} is the repository at ${kept.folder} now');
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
        project: _view(project, 0),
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
      for (final project in _projects) _view(project, counts[project.id] ?? 0),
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

  /// [project] as the app shows it, with [notes] notes, and its rename
  /// while it runs.
  ProjectView _view(Project project, int notes) => ProjectView(
    id: project.id!,
    name: project.name,
    folder: project.folder,
    palette: project.palette,
    color: project.color,
    notes: notes,
    renaming: _renaming[project.id],
  );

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
  /// for one deleted already.
  ///
  /// Throws [AgentException] `notFound` for no note with that id.
  Future<void> delete(String id) => _write(() async {
    await _read.future;
    await withSession((session) async {
      final kept = await Note.db.findFirstRow(
        session,
        where: (t) => t.uuid.equals(id.toLowerCase()),
      );
      if (kept == null) {
        throw AgentException(
          kind: AgentErrorKind.notFound,
          message: 'no note $id',
        );
      }
      if (kept.deletedAt != null) return;
      // Its words go, and its images: only the id stays.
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
  });

  Future<T> _write<T>(Future<T> Function() write) {
    final done = _writing.then((_) => write());
    _writing = done.then<void>((_) {}, onError: (Object _) {});
    return done;
  }

  Project _project(int projectId) =>
      _projects.where((p) => p.id == projectId).firstOrNull ??
      (throw AgentException(
        kind: AgentErrorKind.notFound,
        message: 'no project $projectId',
      ));

  static NoteView _viewOf(Note note) => NoteView(
    id: note.uuid,
    projectId: note.projectId,
    title: note.title,
    text: note.text,
    images: note.images,
    updatedAt: note.updatedAt,
  );

  /// A UUID v4, in lower case.
  static final _uuid = RegExp(
    r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
  );

  /// Whether [outer] is [inner] or holds it.
  static bool _holds(String outer, String inner) =>
      inner == outer || inner.startsWith(outer == '/' ? '/' : '$outer/');
}
