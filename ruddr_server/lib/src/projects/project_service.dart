import 'dart:async';
import 'dart:io';

import 'package:serverpod/serverpod.dart' show ColumnOrderingOperations;

import '../agents/agent_service.dart';
import '../generated/protocol.dart';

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
/// A note is yours: a title and text, its id a UUID v4 the app made. A save
/// creates it or overwrites it, the last one winning; a deleted note's id is
/// kept, so a later save of it is refused as gone.
final class ProjectService {
  ProjectService({
    required this.withSession,
    this.git = 'git',
    this.environment,
    DateTime Function()? now,
    void Function(String message)? log,
  }) : _now = now ?? DateTime.now,
       _log = log ?? ((_) {});

  final WithSession withSession;

  /// The git executable, and the environment it runs in.
  final String git;
  final Map<String, String>? environment;

  final DateTime Function() _now;
  final void Function(String message) _log;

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

  /// The finding or making of projects, one at a time: two chats in one new
  /// folder make one project.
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
  Future<int> projectFor(String cwd) {
    final found = _finding.then((_) async => (await _projectFor(cwd))!);
    _finding = found.then<void>((_) {}, onError: (Object _) {});
    return found;
  }

  /// The project a chat in [cwd] would be in, as [projectFor] finds it,
  /// but never made: null when no project holds it yet (S67: a member
  /// comes from its coordinator's project only).
  Future<int?> projectHolding(String cwd) {
    final found = _finding.then((_) => _projectFor(cwd, make: false));
    _finding = found.then<void>((_) {}, onError: (Object _) {});
    return found;
  }

  Future<int?> _projectFor(String cwd, {bool make = true}) async {
    await _read.future;
    final folder = await _realPath(cwd);
    final repository = await _repositoryOf(folder);
    if (repository case (:final gitDir, :final top)) {
      for (final project in _projects) {
        if (project.gitDir == gitDir || project.folder == top) {
          return project.id!;
        }
      }
      return make ? _make(top, gitDir: gitDir) : null;
    }
    Project? holder;
    for (final project in _projects) {
      if (_holds(project.folder, folder) &&
          (holder == null || project.folder.length > holder.folder.length)) {
        holder = project;
      }
    }
    return holder?.id ?? (make ? await _make(folder) : null);
  }

  /// [folder] as its real path: `..` and symbolic links read, so a folder
  /// holds another as it does on disk; as written, trimmed, when it can't
  /// be read.
  Future<String> _realPath(String folder) async {
    try {
      return _trimmed(await Directory(folder).resolveSymbolicLinks());
    } on FileSystemException {
      return _trimmed(folder);
    }
  }

  /// The git repository [folder] is in, or null for a folder in none: its
  /// common git directory, and the top of its main worktree. In the main
  /// worktree, that is its own top, wherever its git directory is kept; in
  /// another, its `.git`'s parent, else, as with a git directory kept apart
  /// (`git init --separate-git-dir`), which git can't place, its own top:
  /// the git directory still finds a project its main worktree made.
  Future<({String gitDir, String top})?> _repositoryOf(String folder) async {
    final ProcessResult read;
    try {
      read = await Process.run(git, [
        '-C',
        folder,
        'rev-parse',
        '--path-format=absolute',
        '--git-common-dir',
        '--git-dir',
        '--show-toplevel',
      ], environment: environment);
    } on ProcessException catch (error) {
      _log('could not run git in $folder: ${error.message}');
      return null;
    }
    if (read.exitCode != 0) return null;
    final lines = [
      for (final line in (read.stdout as String).split('\n'))
        if (line.trim().isNotEmpty) line.trim(),
    ];
    // A bare repository has no worktree top.
    if (lines.length != 3) return null;
    final gitDir = await _realPath(lines[0]);
    final top = await _realPath(lines[2]);
    if (await _realPath(lines[1]) == gitDir) return (gitDir: gitDir, top: top);
    return (
      gitDir: gitDir,
      top: gitDir.endsWith('/.git') ? Directory(gitDir).parent.path : top,
    );
  }

  Future<int> _make(String folder, {String? gitDir}) async {
    final name = folder == '/'
        ? '/'
        : folder.substring(folder.lastIndexOf('/') + 1);
    final project = await withSession(
      (session) => Project.db.insertRow(
        session,
        Project(
          name: name,
          folder: folder,
          gitDir: gitDir,
          palette: paletteFor(name, [
            for (final project in _projects) project.palette,
          ]),
          createdAt: _now().toUtc(),
        ),
      ),
    );
    _projects.add(project);
    _log('made project ${project.id}, $name, of $folder');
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
        ProjectView(
          id: project.id!,
          name: project.name,
          folder: project.folder,
          palette: project.palette,
          notes: counts[project.id] ?? 0,
        ),
    ];
  }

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
  ///
  /// Throws [AgentException]: `invalid` for an id that isn't a UUID v4, or
  /// a note moved to another project; `notFound` for no such project;
  /// `gone` for a note deleted since.
  Future<NoteView> save(NoteView note) =>
      _write(() => _save(note.copyWith(id: note.id.toLowerCase())));

  Future<NoteView> _save(NoteView note) async {
    await _read.future;
    if (!_uuid.hasMatch(note.id)) {
      throw AgentException(
        kind: AgentErrorKind.invalid,
        message: 'a note\'s id is a UUID v4, not ${note.id}',
      );
    }
    _project(note.projectId);
    final at = _now().toUtc();
    final saved = await withSession((session) async {
      final kept = await Note.db.findFirstRow(
        session,
        where: (t) => t.uuid.equals(note.id),
      );
      if (kept == null) {
        return Note.db.insertRow(
          session,
          Note(
            uuid: note.id,
            projectId: note.projectId,
            title: note.title,
            text: note.text,
            updatedAt: at,
          ),
        );
      }
      if (kept.deletedAt != null) {
        throw AgentException(
          kind: AgentErrorKind.gone,
          message: 'note ${note.id} was deleted',
        );
      }
      if (kept.projectId != note.projectId) {
        throw AgentException(
          kind: AgentErrorKind.invalid,
          message: 'note ${note.id} is project ${kept.projectId}\'s',
        );
      }
      return Note.db.updateRow(
        session,
        kept.copyWith(title: note.title, text: note.text, updatedAt: at),
      );
    });
    return _viewOf(saved);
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
      // Its words go: only the id stays.
      await Note.db.updateRow(
        session,
        kept.copyWith(title: '', text: '', deletedAt: _now().toUtc()),
      );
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
    updatedAt: note.updatedAt,
  );

  /// A UUID v4, in lower case.
  static final _uuid = RegExp(
    r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
  );

  /// [folder] without a trailing slash.
  static String _trimmed(String folder) =>
      folder.length > 1 && folder.endsWith('/')
      ? folder.substring(0, folder.length - 1)
      : folder;

  /// Whether [outer] is [inner] or holds it.
  static bool _holds(String outer, String inner) =>
      inner == outer || inner.startsWith(outer == '/' ? '/' : '$outer/');
}
