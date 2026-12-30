import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:ruddr_client/note_words.dart' show placementsFor;
import 'package:serverpod/serverpod.dart' show Column, ColumnOrderingOperations;

import '../agents/agent_service.dart';
import '../agents/send_once.dart';
import '../chats/box_drafts.dart'
    show BoxDrafts, BoxSend, DeviceWrites, DraftTyped, typedWhen;
import '../chats/chat_images.dart';
import '../decisions/ref_follow.dart';
import '../file_watch.dart';
import '../generated/protocol.dart';
import '../github/github_client.dart';
import '../github/github_words.dart';
import '../github/unanswered.dart';
import '../held_read.dart';
import '../machine/wsl_distro.dart';
import '../refusals.dart';
import '../server_clock.dart';
import '../tells_in_order.dart';
import 'note_parts.dart';
import 'repositories.dart';
import 'repository_marks.dart';
import 'ruddr_folder.dart';
import '../serial.dart';

/// A project as it's made (S126; [ProjectService.made]), and what a
/// clone's remotes name when it's a clone of the project's repository
/// (S100): the project's folder and its repository's remotes, none outside
/// git.
typedef MadeProject = ({Project project, Set<String> clonesName});

/// A git project's folder's repositories on GitHub, as its config's
/// [stamp] has them (S673): the one gh would read, and every remote's on
/// github.com, as `owner/name`, by name. Whether git [read] them: with
/// false they're none, which says nothing of what the folder holds.
typedef _Local = ({
  String? stamp,
  String? ghDefault,
  List<String> remotes,
  bool read,

  /// Whether GitHub alone has yet to tell if it's the project's: none is [read]
  /// then (S964).
  bool awaits,
});

/// The projects and their notes (SPEC §6, §19).
///
/// A project is a folder its chats run in. A chat in a git repository
/// belongs to its main repository's project, that repository's main
/// worktree's top, so each worktree of it does too; a chat outside git, to
/// the project whose folder holds its own. Your home folder holds itself
/// alone, as a project's folder and as a repository of your dotfiles (S831):
/// a folder in it stands apart. The first chat in a folder
/// outside every project makes one, named after the folder, its palette by
/// shell.md's Avatars: the one the fewest projects have, earliest in the
/// list, whatever its name (L408), which it keeps. A chat in no project, in its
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
/// A flag was a note an agent left (S150), filed as `ruddr state flag`
/// wrote it, naming the chat, the flag's id in its state and the unit it
/// came from. Flags are retired since round 3 (S367; state-r3/p4 A;
/// flags.md): the state's start deletes the agents' notes once
/// ([retireFlags]), yours staying. Any note can go to the project's
/// repository on GitHub as an issue ([postIssue]).
final class ProjectService {
  ProjectService({
    required this.withSession,
    this.images,
    this.home,
    this.windowsHome,
    this.fromWindows = WslDistro.pathOf,
    this.gitHub,
    this.every = const Duration(seconds: 5),
    this.hearsWrites = tellsWrites,
    String git = 'git',
    Map<String, String>? environment,
    DateTime Function()? now,
    void Function(String message)? log,
  }) : _now = now ?? serverNow,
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

  /// Your folder on the Windows beside the server, in each way it's written
  /// (`WslDistro.userFolder`); none where no Windows is.
  final Future<List<String>> Function()? windowsHome;

  /// A folder as Windows names it, as the server reaches it; null where it
  /// can't, as on a Mac ([WslDistro.pathOf]).
  final Future<String?> Function(String windows) fromWindows;

  /// GitHub, as your gh login, which Post as an issue writes to (S150);
  /// none, and it's refused.
  final GitHubClient? gitHub;

  /// How often a project's folder no watch can start on is read instead.
  final Duration every;

  /// Whether a watch of a folder hears every write there ([tellsWrites]):
  /// a project's whose doesn't is read at each ask.
  final Future<bool> Function(String folder) hearsWrites;

  /// Chat [chatId]'s name as the rail shows it, for a flag's author
  /// (S150): the rail's, set as the server starts; none, and none is
  /// named.
  String? Function(int chatId)? chatName;

  /// The ids the app gave its Posts as an issue (S714): the agents', set as
  /// the server starts; none, and a Post's id says nothing.
  SendOnce? sendOnce;

  final DateTime Function() _now;
  final void Function(String message) _log;

  /// Each project made, each colour picked and each rename's step, told to
  /// [watch]'s listeners as it's kept.
  final _changes = TellsInOrder<ProjectEvent>();

  /// Each project made, by New project or a chat's start, told at once as
  /// it's kept, before the call that made it answers (S126): New project's
  /// folders leave it out from then on (`FoundAgents.folders`), its
  /// clones' too.
  Stream<MadeProject> get made => _made.stream;
  final _made = TellsInOrder<MadeProject>();

  /// Each project whose repository on GitHub moved (S673), by your pick,
  /// by GitHub's answer or by its folder's remotes, as a read of it found
  /// it: its id, and the one it reads now, null for none. The PRs' watches
  /// follow it (`_PullLanes`).
  Stream<({int projectId, String? gitHub})> get gitHubMoves =>
      _gitHubMoves.stream;
  final _gitHubMoves = TellsInOrder<({int projectId, String? gitHub})>();

  /// The folder each project leaves, once it's moved to its new one
  /// ([moved]): what's held of its files there is let go of (S808).
  Stream<String> get leftFolders => _left.stream;
  final _left = TellsInOrder<String>();

  /// How many folders [complete] answers at most.
  static const completions = 30;

  /// The palettes a new project takes, in this order.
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

  /// Those of [_renaming] pointed at the folder you moved them to, which are
  /// told to no one as renaming (S837).
  final _pointing = <int>{};

  /// The finding, making and colouring of projects, one at a time: two
  /// chats in one new folder make one project, and [watch]'s snapshot falls
  /// between two of them.
  final _finding = Serial('projects');

  /// The writes of notes, one at a time, in the order they came.
  final _writes = Serial('project notes');

  /// Whether the projects kept were read: every call waits for it, so one
  /// that comes as the server starts never finds a project missing.
  final _read = Completer<void>();

  /// Reads the projects kept, with how many notes each has, and removes the
  /// images of the notes that no row names, which a stop or the disk left
  /// (S802).
  Future<void> start() async {
    try {
      final rows = await withSession(
        (session) => Project.db.find(session, orderBy: (t) => t.id),
      );
      final notes = await withSession(
        (session) async => {
          for (final row in rows)
            row.id!: await Note.db.count(
              session,
              where: (t) =>
                  t.projectId.equals(row.id) & t.deletedAt.equals(null),
            ),
        },
      );
      _projects
        ..clear()
        ..addAll([
          for (final row in rows)
            if (row.deletedAt == null) row,
        ]);
      await _sweepImages();
      // A project from before is known by its source on GitHub, before a read of
      // GitHub names that anew (S837).
      for (final Project(:id, :knownBy, :sourceRepository) in [..._projects]) {
        if (knownBy != null || sourceRepository == null) continue;
        await _change(
          id!,
          (project) => project.copyWith(
            knownBy: '${RepositoryMarks.onGitHub}$sourceRepository',
          ),
          (t) => [t.knownBy],
        );
      }
      _notes
        ..clear()
        ..addAll(notes);
      if (!_read.isCompleted) _read.complete();
    } on Object catch (error, stack) {
      if (!_read.isCompleted) _read.completeError(error, stack);
      rethrow;
    }
  }

  /// Removes each note's folder of images that no note kept names, before any
  /// is saved. What can't be read or removed is logged, for the next start.
  Future<void> _sweepImages() async {
    try {
      final folders = await images?.noteFolders() ?? const [];
      if (folders.isEmpty) return;
      final kept = await withSession(
        (session) => Note.db.find(
          session,
          where: (t) => t.uuid.inSet({...folders}) & t.deletedAt.equals(null),
        ),
      );
      for (final id in folders.toSet().difference({
        for (final note in kept) note.uuid,
      })) {
        await images!.forgetIn(ImageFolder.note(id));
      }
    } on Object catch (error) {
      _log('could not remove the images of notes that are gone: $error');
    }
  }

  /// The project of a chat in [cwd], made when no project holds it; none
  /// for a folder of the chats in no project (S353).
  Future<int?> projectFor(String cwd) => _find(() => _projectFor(cwd));

  /// The project a chat in [cwd] would be in, as [projectFor] finds it,
  /// but never made: null when no project holds it yet (S67: a member
  /// comes from its coordinator's project only). A folder in your home that
  /// has none of its own yet is still your home's, where a project stands on
  /// it: its chats run there, and name files there (S831).
  Future<int?> projectHolding(String cwd) =>
      _find(() => _projectFor(cwd, make: false));

  /// The project each folder of [repositories] would be in, as
  /// [projectHolding] finds it, from what git said of it (S174: Bring in's
  /// read asks git once of each folder and each repository): its
  /// repository, null for a folder in none ([repositoryFor]), and [remotes],
  /// each repository's by its git folder, none for one not given, a
  /// project's own too. Null for a folder no project holds yet, one in your
  /// home that would have its own among them (S831).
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
        final holder = await _holderOf(await Repositories.realPath(folder));
        holding[folder] = holder?.id;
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

  /// [typed], a folder as you type or paste it, as this machine names it
  /// (L697): one Windows' Explorer names, `C:\Users\you\shop` or
  /// `\\wsl.localhost\<distro>\home\you\shop`, in quotes or not, as the
  /// server reaches it in WSL ([fromWindows]). Any other, and one it can't
  /// turn, as on a Mac, stays as typed.
  Future<String> folderHere(String typed) async {
    if (!_windowsNamed.hasMatch(typed)) return typed;
    final named = typed.trim().replaceAll('"', '');
    return await fromWindows(named) ?? typed;
  }

  /// A folder as Windows names it: from its drive, or from a computer's
  /// name, as WSL's own is.
  static final _windowsNamed = RegExp(r'^\s*"?(?:[A-Za-z]:[\\/]|\\\\)');

  /// New project (S106; agents.md, A project of your own): the project of
  /// [typed], a folder absolute, under `~`, or as Windows names it
  /// ([folderHere]), before any agent runs there. One
  /// that holds it already, as [projectFor] finds it, its repository's, a
  /// worktree's or a clone's, answers as it is, [name] and [color] aside;
  /// your home's holds your home alone (S831).
  /// Else a new one: at its repository's main worktree's top, or at
  /// [typed] itself outside git; named [name], or its folder's when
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
    String typed, {
    required String name,
    String? color,
    bool makeFolder = false,
    void Function()? made,
  }) => _find(() async {
    await _read.future;
    final colour = color == null ? null : _colorOf(color);
    final folder = await folderHere(typed);
    final path = Repositories.withHome(folder, home);
    if (!path.startsWith('/')) {
      final shaped =
          '~/shop or ${Repositories.withHome('~/shop', home ?? '/srv')}';
      throw refusal(
        AgentErrorKind.invalid,
        'a folder on this machine looks like $shaped, not $folder',
        says: 'A folder on $yourPc looks like $shaped, not $folder.',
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
        throw refusal(
          AgentErrorKind.notFound,
          'no folder at $folder',
          says: 'There is no folder at $folder.',
        );
      }
      try {
        await Directory(path).create(recursive: true);
      } on FileSystemException catch (error) {
        throw refusal(
          AgentErrorKind.invalid,
          'couldn\'t make a folder at $folder: '
          '${error.osError?.message ?? error.message}',
          says:
              'Ruddr couldn\'t make a folder at $folder. Check that you can write there.',
        );
      }
      _log('made the folder $path for a new project');
    }
    final before = {for (final project in _projects) project.id};
    final id = (await _projectFor(path, name: name, color: colour))!;
    if (!before.contains(id)) made?.call();
    // One you had archived is back, its chats each with its own Reopen
    // (S837).
    if (_project(id) case Project(archivedAt: _?, step: null)) {
      final back = await _change(
        id,
        (project) => project.copyWith(archivedAt: null),
        (t) => [t.archivedAt],
      );
      await _tell(back);
    }
    return _view(_project(id));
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
    final view = await _view(kept);
    _changes.add(ProjectEvent(kind: ProjectEventKind.changed, project: view));
    return view;
  });

  /// Every project, in the order they were made, then each one made and
  /// each colour picked (S106), as `projects.watch` streams them: the
  /// snapshot is taken between two of those, so it and the changes after
  /// it miss nothing and repeat nothing. A change of a project's notes tells
  /// it again too, with when it was ([_tellNotes]).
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

  /// Another folder…'s completion (S106): the folders in [asked]'s own
  /// folder whose names start with its last part, by name, at most
  /// [completions]; one whose name starts with `.` only once that part
  /// does. [asked] is absolute or under `~`, the server's [home], and each
  /// answer is written as it was, `~/Co` answering `~/Codes`; `~` alone
  /// reads as `~/`. One as Windows names it is read, and answered, as this
  /// machine names it ([folderHere]). A relative one, or one whose folder
  /// can't be read, answers none.
  Future<List<String>> complete(String asked) async {
    final typed = await folderHere(asked);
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
  Future<T> _find<T>(Future<T> Function() find) => _finding.run(find);

  /// Project [projectId] as it's kept now (S129), its repository as its
  /// folder holds it now ([_repositoryOf]; S212): Files' and Work's reads
  /// take it so.
  ///
  /// Throws [AgentException] `notFound` for no such project.
  Future<Project> project(int projectId) async {
    await _read.future;
    return _repositoryOf(_project(projectId));
  }

  /// Project [projectId]'s repository on GitHub, as `owner/name`, as its
  /// view names it ([ProjectView.gitHub]); none for one outside git, or
  /// whose remotes name none (S556). Its PRs, its issues and a new issue
  /// go by it: once GitHub answers what it was asked of the project's
  /// remotes, when it was ([_answeredReadOf]; S673).
  ///
  /// Throws [AgentException] `notFound` for no such project.
  Future<String?> gitHubOf(int projectId) async {
    await _read.future;
    return (await _answeredReadOf(projectId)).gitHub;
  }

  /// The repository gh reads in project [projectId]'s folder, as
  /// `owner/name` ([Repositories.gitHubOf]), whatever the project reads
  /// (S673); null for none.
  ///
  /// Throws [AgentException] `notFound` for no such project.
  Future<String?> ghDefaultOf(int projectId) async {
    final project = await this.project(projectId);
    return project.gitDir == null ? null : (await _localOf(project)).ghDefault;
  }

  /// Project [projectId]'s two repositories as its door opens (S673;
  /// github.md, Which repository a project reads): its [GitHubFork]'s
  /// source, then its fork, each with how many PRs it has open, read from
  /// GitHub now in one GraphQL read. None for a project with no
  /// [GitHubFork]. A count GitHub can't give now is null, and the door
  /// still opens.
  ///
  /// Throws [AgentException] `notFound` for no such project.
  Future<List<RepositoryPulls>> openPulls(int projectId) async {
    await _read.future;
    final fork = (await _answeredReadOf(projectId)).fork;
    if (fork == null) return const [];
    final counts = await _openPullsOf(fork);
    return [
      RepositoryPulls(repository: fork.source, open: counts.source),
      RepositoryPulls(repository: fork.fork, open: counts.fork),
    ];
  }

  /// How many PRs [fork]'s two have open, as GitHub's GraphQL counts them;
  /// null for one it can't give now, or with no GitHub.
  Future<({int? source, int? fork})> _openPullsOf(GitHubFork fork) async {
    final client = gitHub;
    if (client == null) return (source: null, fork: null);
    final [sourceOwner, sourceName] = fork.source.split('/');
    final [forkOwner, forkName] = fork.fork.split('/');
    final Map<String, Object?> data;
    try {
      data = await client.graphql(
        _openPullsQuery,
        variables: {
          'sourceOwner': sourceOwner,
          'sourceName': sourceName,
          'forkOwner': forkOwner,
          'forkName': forkName,
        },
        nullsRefused: true,
      );
    } on GitHubException catch (error) {
      _log('open PRs of ${fork.source} and ${fork.fork}: not read now: $error');
      return (source: null, fork: null);
    }
    int? countOf(String alias) => switch (data[alias]) {
      {'pullRequests': {'totalCount': final int count}} => count,
      _ => null,
    };
    return (source: countOf('source'), fork: countOf('fork'));
  }

  /// The open PRs' counts of a fork's two, as [_openPullsOf] asks them.
  static const _openPullsQuery = r'''
query($sourceOwner: String!, $sourceName: String!, $forkOwner: String!, $forkName: String!) {
  source: repository(owner: $sourceOwner, name: $sourceName) {
    pullRequests(states: OPEN) { totalCount }
  }
  fork: repository(owner: $forkOwner, name: $forkName) {
    pullRequests(states: OPEN) { totalCount }
  }
}''';

  /// Reads [repository], `owner/name` in any case, for project [projectId]
  /// from now on, one of its [GitHubFork]'s two (S673: a click on the other
  /// one): kept with the project, over the rule, until you pick again or
  /// its folder loses that remote, and told to [watch]'s listeners, its
  /// PRs' watches following it ([gitHubMoves]). Returns it as it is now.
  ///
  /// Throws [AgentException]: `invalid` for a project with no
  /// [GitHubFork], or a repository that isn't one of its two; `notFound`
  /// for no such project.
  Future<ProjectView> pickGitHub(int projectId, String repository) =>
      _find(() async {
        await _read.future;
        final project = _project(projectId);
        final fork = (await _readOf(project, locked: true)).fork;
        final picked = fork == null
            ? null
            : _named([fork.source, fork.fork], repository);
        if (picked == null) {
          throw AgentException(
            kind: AgentErrorKind.invalid,
            message: fork == null
                ? '${project.name} has no fork beside its source on GitHub'
                : '$repository is neither ${fork.source} nor ${fork.fork}',
          );
        }
        final kept = await _change(
          projectId,
          (project) => project.copyWith(pickedRepository: picked),
          (t) => [t.pickedRepository],
        );
        _log('project $projectId reads $picked on GitHub, as you picked');
        final view = await _view(kept);
        _changes.add(
          ProjectEvent(kind: ProjectEventKind.changed, project: view),
        );
        return view;
      });

  /// Project [projectId] as the app shows it now (S129).
  ///
  /// Throws [AgentException] `notFound` for no such project.
  Future<ProjectView> view(int projectId) async {
    await _read.future;
    return _view(_project(projectId));
  }

  /// Whether a project's folder is [folder] (S129).
  Future<bool> holdsFolder(String folder) async {
    await _read.future;
    return _projects.any((project) => project.folder == folder);
  }

  /// The project whose folder is [folder] (S837); null for none.
  Future<Project?> projectAt(String folder) async {
    await _read.future;
    return _projects.where((project) => project.folder == folder).firstOrNull;
  }

  /// Whether project [projectId] renames now, or waits to (S129): its
  /// rename holds it (S156, ruling 4).
  bool isRenaming(int projectId) => _renaming.containsKey(projectId);

  /// Whether project [projectId] is archived, with nothing of that under way
  /// (S837).
  bool isArchived(int projectId) => _projects.any(
    (each) =>
        each.id == projectId && each.archivedAt != null && each.step == null,
  );

  /// Where project `projectId`'s repository stands now, its folder gone from
  /// where it was (S837; ProjectPlaces.find): set as the server starts; none,
  /// and none is found.
  Future<String?> Function(int projectId)? placeOf;

  /// The projects whose folder is gone, as last looked at, by their ids, each
  /// with where it stands now once found (S837).
  final _gone = <int, ProjectGone>{};

  /// When each of them was last looked for.
  final _soughtAt = <int, DateTime>{};

  /// How often a gone folder is looked for where New project looks.
  static const _seekEvery = Duration(minutes: 1);

  Timer? _looks;

  /// Whether project [projectId]'s folder is gone (S837): none there, none of
  /// its repository's, or another repository's in its place ([_isReplaced]).
  Future<bool> isGone(int projectId) async {
    await _read.future;
    return _isGone(_project(projectId));
  }

  Future<bool> _isGone(Project project) async {
    if (!await Directory(project.folder).exists()) return true;
    final gitDir = project.gitDir;
    if (gitDir == null) return false;
    return await Directory(gitDir).exists()
        ? await _isReplaced(project)
        : project.approvedAs != RepositoryMarks.noRepository;
  }

  /// Whether something else has [project]'s place ([_placeOf]): while nothing
  /// tells, it's as it was last told.
  Future<bool> _isReplaced(Project project) async =>
      (await _placeOf(project)).replaced;

  /// Whether what stands in [project]'s folder is its own ([_standsThere]), null
  /// where nothing tells, with whether GitHub alone has yet to, and whether
  /// something else has its place as far as was last told: read once for each
  /// state of the config there, and again after [_seekEvery] while nothing tells.
  ///
  /// Under the projects' lock it's read with no [asks]: GitHub isn't waited for
  /// there. What only GitHub can tell is asked by the next look then
  /// ([lookAtFolders]), which tells the project anew ([_unasked]).
  Future<({bool? own, bool awaits, bool replaced})> _placeOf(
    Project project, {
    bool asks = true,
  }) async {
    final id = project.id!;
    final stamp = await _stampOf(File('${project.gitDir}/config'));
    final now = _now();
    final last = _placeReads[id];
    if (last != null &&
        last.stamp == stamp &&
        (last.place.own != null ||
            now.difference(last.at).abs() < _seekEvery)) {
      return last.place;
    }
    final (:own, :awaits) = await _standsThere(project, asks: asks);
    final place = (
      own: own,
      awaits: awaits,
      replaced: own == null ? last?.place.replaced ?? false : !own,
    );
    if (own == null && !asks) {
      _unasked.add(id);
    } else {
      _placeReads[id] = (stamp: stamp, at: now, place: place);
    }
    return place;
  }

  /// The projects whose place was read with nothing to tell it, GitHub not asked
  /// ([_placeOf]), by their ids, until a look tells that it's their own.
  final _unasked = <int>{};

  /// What [_placeOf] last read of each project's place, with its config's stamp
  /// then, and when.
  final _placeReads =
      <
        int,
        ({
          String? stamp,
          DateTime at,
          ({bool? own, bool awaits, bool replaced}) place,
        })
      >{};

  /// What tells one repository from another.
  late final marks = RepositoryMarks(
    repositories: repositories,
    nameNow: switch (gitHub) {
      final client? => (repository) async => (await _repositoryAt(
        client,
        repository,
      ))?.name,
      null => null,
    },
    now: _now,
    log: _log,
  );

  /// Whether the repository in [project]'s folder is the project's ([holds]), or
  /// what you said yes to there ([Project.approvedAs]); null where nothing tells
  /// now, with whether GitHub alone has yet to ([RepositoryMarks.at]).
  ///
  /// What the project isn't known by yet is taken from there, once. Else nothing
  /// here changes it, but the name GitHub gave the same repository since. A yes to
  /// an empty repository is to its first commit too, as long as it's that one
  /// ([RepositoryMarks.emptyAt]).
  Future<({bool? own, bool awaits})> _standsThere(
    Project project, {
    required bool asks,
  }) async {
    const its = (own: true, awaits: false);
    const untold = (own: null, awaits: false);
    const another = (own: false, awaits: false);
    final Project(:folder, :gitDir, :knownBy, :approvedAs) = project;
    if (knownBy == null && approvedAs == null) {
      final mark = await marks.of(folder);
      if (mark == null) return untold;
      _keepMarks(project, knownBy: mark, approvedAs: null);
      return its;
    }
    // As far as what it's known by tells.
    ({bool? own, bool awaits}) known = another;
    if (knownBy != null) {
      final own = await marks.at(folder, knownBy, asks: asks);
      if (own.mark case final mark?) {
        _keepMarks(project, knownBy: mark, approvedAs: approvedAs);
        return its;
      }
      if (!own.told) known = (own: null, awaits: own.awaits);
    }
    if (approvedAs == null) return known;
    if (RepositoryMarks.isEmpty(approvedAs)) {
      final mark = await marks.of(folder);
      final empty = await marks.emptyAt(gitDir!);
      // One made there since, in a folder with none, is that folder's still until
      // it has a commit; one in another's place never is.
      final replaced = mark == null
          ? approvedAs != RepositoryMarks.noRepository && approvedAs != empty
          : approvedAs != empty || empty == RepositoryMarks.noCommit;
      if (replaced) return known;
      _keepMarks(
        project,
        knownBy: knownBy ?? mark,
        approvedAs: mark ?? empty,
      );
      // Looked at again until it has a commit.
      return mark == null ? untold : its;
    }
    final approved = await marks.at(folder, approvedAs, asks: asks);
    if (approved.mark case final mark?) {
      _keepMarks(project, knownBy: knownBy ?? mark, approvedAs: mark);
      return its;
    }
    // One git couldn't read tells nothing, whatever GitHub would.
    return approved.told
        ? known
        : (
            own: null,
            awaits: approved.awaits && (known.own != null || known.awaits),
          );
  }

  /// Whether the repository at [folder] is [project]'s (S837), by what the
  /// project is known by, wherever it stands ([RepositoryMarks.at]), or your own
  /// fork of it ([isYourFork]). Another's fork isn't, whatever it pulls from
  /// ([RepositoryMarks.isFromAnother]), but where the project stands on one
  /// already. Null for a project known by nothing yet, and where nothing tells
  /// now.
  Future<bool?> holds(Project project, String folder) async {
    final knownBy = project.knownBy;
    if (knownBy == null) return null;
    if (await isYourFork(project, folder)) return true;
    final (:mark, :told, awaits: _) = await marks.at(folder, knownBy);
    if (mark == null) return told ? false : null;
    return folder == project.folder || !await marks.isFromAnother(folder, mark);
  }

  /// Whether the repository at [folder] was cloned from your own fork of
  /// [project]'s, as its row has it ([Project.forkRepository]), for one known by
  /// its source on GitHub: one known by its first commit is known by that alone.
  Future<bool> isYourFork(Project project, String folder) async =>
      switch (project) {
        Project(:final knownBy?, :final forkRepository?)
            when knownBy.startsWith(_onGitHub) =>
          await marks.isFrom(folder, forkRepository),
        _ => false,
      };

  /// Keeps what tells [project], and what tells the folder you said yes to for
  /// it, unless it was pointed elsewhere, or told anew, since it was read: in its
  /// turn under the projects' lock, which nobody waits for, as whoever read it
  /// may hold that lock. One that fails is read again.
  void _keepMarks(
    Project project, {
    required String? knownBy,
    required String? approvedAs,
  }) {
    bool isAsRead(Project each) =>
        each.id == project.id &&
        each.folder == project.folder &&
        each.knownBy == project.knownBy &&
        each.approvedAs == project.approvedAs;
    if (knownBy == project.knownBy && approvedAs == project.approvedAs) return;
    unawaited(
      _find(() async {
        if (!_projects.any(isAsRead)) return;
        await _change(
          project.id!,
          (project) =>
              project.copyWith(knownBy: knownBy, approvedAs: approvedAs),
          (t) => [t.knownBy, t.approvedAs],
        );
        _log('project ${project.id} is known by $knownBy');
      }).catchError((Object error) {
        _placeReads.remove(project.id);
        _log('what project ${project.id} is known by wasn\'t kept: $error');
      }),
    );
  }

  /// Keeps your yes to what project [projectId]'s own folder holds, [seen]
  /// (S837; ProjectPlaces): its approval alone changes, and it stands there
  /// again, as [watch]'s listeners are told.
  ///
  /// Throws [AgentException] `notFound` for no such project.
  Future<ProjectView> approve(int projectId, String seen) => _find(() async {
    await _read.future;
    final kept = await _change(
      projectId,
      (project) => project.copyWith(approvedAs: seen),
      (t) => [t.approvedAs],
    );
    _gone.remove(projectId);
    _placeReads.remove(projectId);
    _log('project $projectId stands at ${kept.folder}, as you said, by $seen');
    final view = await _view(kept);
    _changes.add(ProjectEvent(kind: ProjectEventKind.changed, project: view));
    return view;
  });

  /// Whether nothing stands at [folder], a project's old place, so that a link
  /// to its new one can.
  static Future<bool> _isFree(String folder) async =>
      await FileSystemEntity.type(folder, followLinks: false) ==
      FileSystemEntityType.notFound;

  /// Looks at the projects' folders now and every [every], for one that goes or
  /// comes back ([lookAtFolders]; S837).
  Future<void> followFolders() async {
    await _read.future;
    await lookAtFolders();
    // The server stopped meanwhile: it looks no more (S930).
    if (_closed) return;
    _looks ??= Timer.periodic(every, (_) => unawaited(lookAtFolders()));
  }

  /// Looks at each project's folder: one that went from where it was, or came
  /// back, is told to [watch]'s listeners, and one that's gone is looked for
  /// ([placeOf]). Done once what it learned is kept.
  Future<void> lookAtFolders() async {
    for (final project in [..._projects]) {
      final id = project.id!;
      try {
        // A rename moves it itself.
        if (isRenaming(id)) continue;
        final gone = await _isGone(project);
        if (gone != _gone.containsKey(id)) {
          await _find(() async {
            final now = _projects.where((each) => each.id == id).firstOrNull;
            if (now == null || now.folder != project.folder) return;
            gone
                ? _gone[id] = ProjectGone(leavesLink: await _isFree(now.folder))
                : _gone.remove(id);
            _soughtAt.remove(id);
            _log(
              'project $id\'s folder ${gone ? 'is gone from' : 'is back at'} '
              '${now.folder}',
            );
            await _tell(now);
          });
        }
        if (gone) await _seek(id);
        // Shown with nothing read of its repository, until GitHub answered.
        if ((_placeReads[id]?.place.own ?? false) && _unasked.remove(id)) {
          await _find(() async {
            final now = _projects.where((each) => each.id == id).firstOrNull;
            if (now != null) await _tell(now);
          });
        }
      } on Object catch (error) {
        _log('could not look at project $id\'s folder: $error');
      }
    }
    await _finding.idle;
  }

  /// Looks for where project [projectId]'s repository stands now, once every
  /// [_seekEvery], and tells what it finds.
  Future<void> _seek(int projectId) async {
    final placeOf = this.placeOf;
    final last = _soughtAt[projectId];
    final now = _now();
    if (placeOf == null ||
        last != null && now.difference(last).abs() < _seekEvery) {
      return;
    }
    _soughtAt[projectId] = now;
    final found = await placeOf(projectId);
    await _find(() async {
      final held = _gone[projectId];
      if (held == null) return;
      final project = _project(projectId);
      final free = await _isFree(project.folder);
      if (held.foundAt == found && held.leavesLink == free) return;
      _gone[projectId] = ProjectGone(foundAt: found, leavesLink: free);
      await _tell(project);
    });
  }

  /// The projects something is under way with, as a stop of the server left
  /// them (S837; [Project.step]), one being deleted among them, which no
  /// other read lists.
  Future<List<Project>> underWay() async {
    await _read.future;
    return withSession(
      (session) => Project.db.find(
        session,
        where: (t) => t.step.notEquals(null),
        orderBy: (t) => t.id,
      ),
    );
  }

  /// Keeps how project [projectId]'s archive stands (S837; ProjectArchives):
  /// when it was archived, [at], null for one in your list, and the [step]
  /// under way, null at rest: one reopening keeps its time until its chats are
  /// back, though it stands in your list. [watch]'s listeners are told as it
  /// moves between the two lists.
  ///
  /// Throws [AgentException] `notFound` for no such project.
  Future<void> keepArchive(
    int projectId, {
    DateTime? at,
    ProjectStep? step,
  }) => _find(() async {
    await _read.future;
    final was = _awaySince(_project(projectId));
    final kept = await _change(
      projectId,
      (project) => project.copyWith(archivedAt: at, step: step),
      (t) => [t.archivedAt, t.step],
    );
    if (was != _awaySince(kept)) await _tell(kept);
  });

  /// When [project] was archived, as the app has it: null for one in your list,
  /// and for one whose chats are coming back.
  static DateTime? _awaySince(Project project) =>
      project.step == ProjectStep.reopening ? null : project.archivedAt;

  /// Takes project [projectId] out of the projects for good (S837;
  /// ProjectDeletes): its row is marked deleted, a delete under way, and gives
  /// its folder up, so that a new chat there makes a project anew. [watch]'s
  /// listeners are told those left. What's kept of it goes next, by
  /// [forgetKept].
  ///
  /// Throws [AgentException] `notFound` for no such project.
  Future<void> leaves(int projectId) => _find(() async {
    await _read.future;
    final was = await _change(
      projectId,
      (project) => project.copyWith(
        folder: 'deleted/$projectId',
        gitDir: null,
        step: ProjectStep.deleting,
        deletedAt: _now().toUtc(),
      ),
      (t) => [t.folder, t.gitDir, t.step, t.deletedAt],
    );
    _projects.removeWhere((each) => each.id == projectId);
    _gone.remove(projectId);
    _placeReads.remove(projectId);
    _remotes.remove(projectId);
    _locals.remove(projectId);
    _letGoFolder(projectId);
    _log('project $projectId, ${was.name}, is deleted');
    _changes.add(
      ProjectEvent(
        kind: ProjectEventKind.snapshot,
        projects: await Future.wait([
          for (final project in [..._projects]) _view(project),
        ]),
      ),
    );
  });

  /// Forgets what's kept of project [projectId], which [leaves] took out: its
  /// notes with their images, each one's id staying as a deleted note's does,
  /// and its name and its colour. Its row stays as its id's alone, so that no
  /// later project takes the id.
  Future<void> forgetKept(int projectId) async {
    await _write(() async {
      final notes = await withSession(
        (session) => Note.db.find(
          session,
          where: (t) =>
              t.projectId.equals(projectId) & t.deletedAt.equals(null),
        ),
      );
      for (final note in notes) {
        await _deleted(note.uuid);
      }
      await withSession((session) async {
        final row = await Project.db.findById(session, projectId);
        if (row == null) return;
        await Project.db.updateRow(
          session,
          Project(
            id: projectId,
            name: '',
            folder: row.folder,
            palette: row.palette,
            createdAt: row.createdAt,
            deletedAt: row.deletedAt,
          ),
        );
      });
    });
    _notes.remove(projectId);
    _notesMovedAt.remove(projectId);
  }

  /// How many notes project [projectId] has.
  int notesIn(int projectId) => _notes[projectId] ?? 0;

  /// Tells [watch]'s listeners [project] as it is now.
  Future<void> _tell(Project project) async => _changes.add(
    ProjectEvent(kind: ProjectEventKind.changed, project: await _view(project)),
  );

  /// Throws [AgentException] `running` while [project] is being renamed, or
  /// pointed at another folder: its agents are paused for that, and come back
  /// as it ends (S837).
  void refuseRenaming(Project project) {
    if (isRenaming(project.id!)) {
      throw AgentException(
        kind: AgentErrorKind.running,
        message: _pointing.contains(project.id)
            ? '${project.name} is on its way to its new folder: wait until '
                  'it\'s there'
            : '${project.name} is being renamed: wait until that ends',
      );
    }
  }

  /// Project [projectId]'s rename while it runs, as [watch]'s listeners
  /// see it, or with null, no longer (S129). With [told] false, as one pointed
  /// at the folder you moved it to, whose name nothing changes (S837), it's
  /// held as a rename holds it and no listener sees it.
  Future<void> renaming(
    int projectId,
    ProjectRenaming? renaming, {
    bool told = true,
  }) => _find(() async {
    await _read.future;
    final project = _project(projectId);
    final wasTold = !_pointing.contains(projectId);
    if (renaming == null) {
      _pointing.remove(projectId);
      if (_renaming.remove(projectId) == null || !wasTold) return;
    } else {
      _renaming[projectId] = renaming;
      if (!told) {
        _pointing.add(projectId);
        return;
      }
    }
    await _tell(project);
  });

  /// Points project [projectId] at [folder], its repository's git
  /// directory at [gitDir], named [name] (S129: its rename moved its
  /// folder), what it holds [approvedAs] you said yes to it, null for one that
  /// needed no yes (S837): kept, and told to [watch]'s listeners. Its remotes
  /// are read again from its new folder. Returns it as kept.
  ///
  /// Throws [AgentException] `notFound` for no such project.
  Future<Project> moved(
    int projectId, {
    required String folder,
    required String? gitDir,
    required String name,
    required String? approvedAs,
  }) => _find(() async {
    await _read.future;
    final was = _project(projectId).folder;
    final kept = await _change(
      projectId,
      (project) => project.copyWith(
        folder: folder,
        gitDir: gitDir,
        name: name,
        approvedAs: approvedAs,
      ),
      (t) => [t.folder, t.gitDir, t.name, t.approvedAs],
    );
    if (was != folder) _left.add(was);
    _gone.remove(projectId);
    _placeReads.remove(projectId);
    _remotes.remove(projectId);
    _locals.remove(projectId);
    _letGoFolder(projectId);
    _log('project $projectId is $name, at $folder');
    _changes.add(
      ProjectEvent(
        kind: ProjectEventKind.changed,
        project: await _view(kept),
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
    final repository = await repositoryFor(folder);
    if (repository case (:final gitDir, :final top, worktree: _)) {
      if (_ownerOf(repository) case final project?) return project.id!;
      // A clone, where its remote's repository is (S100; agents.md, By
      // repository): the project whose repository it was cloned from.
      final remotes = await repositories.remotesOf(top) ?? const <String>{};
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
    final holder = await _holderOf(folder);
    if (holder != null) return holder.id;
    return make
        ? _make(folder, name: name, color: color)
        : (await _holderOf(folder, homes: true))?.id;
  }

  /// The repository a project of [folder] is made of, or found by: the one
  /// git says it's in, by [read] ([Repositories.of]), but none where that's
  /// your home's, as one for your dotfiles is, and [folder] is another in it
  /// (S831). Your home holds itself alone, as an agent's trust has it
  /// (AgentKeeps.trust; S604). A worktree of that repository elsewhere is its
  /// own still.
  Future<Repository?> repositoryFor(
    String folder, {
    Future<Repository?> Function(String folder)? read,
  }) async {
    final repository = await (read ?? repositories.of)(folder);
    if (repository == null) return null;
    final top = repository.worktree;
    return await _holdsHome(top) && await Repositories.realPath(folder) != top
        ? null
        : repository;
  }

  /// The repository a chat in [folder] works in (S845), the one place that
  /// says it: its review's, its page's root, the one its worktrees and its
  /// team's units are made in. It's [repositoryFor]'s; and your home's still
  /// for a folder in it with no project of its own, while your home's
  /// project stands on it, as [projectHolding] has its chats there. None in
  /// a folder of the chats in no project. [read] is what git says, by
  /// [Repositories.of] unless given.
  Future<Repository?> repositoryIn(
    String folder, {
    Future<Repository?> Function(String folder)? read,
  }) async {
    final said = await (read ?? repositories.of)(folder);
    if (said == null) return null;
    final own = await repositoryFor(folder, read: (_) async => said);
    if (own != null) return own;
    await _read.future;
    final real = await Repositories.realPath(folder);
    if (_inNoProject(real)) return null;
    final holder = await _holderOf(real) ?? await _holderOf(real, homes: true);
    return holder?.folder == said.top ? said : null;
  }

  /// Whether [folder] is your home, or holds it: none without a [home].
  Future<bool> _holdsHome(String folder) async => switch (home) {
    final home? => _holds(folder, await Repositories.realPath(home)),
    null => false,
  };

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
  /// deepest; null for none. One that stands on your home, or on a folder
  /// it's in, holds that folder alone (S831), but with [homes].
  Future<Project?> _holderOf(String folder, {bool homes = false}) async {
    Project? holder;
    for (final project in [..._projects]) {
      if (!_holds(project.folder, folder) ||
          (holder != null && project.folder.length <= holder.folder.length)) {
        continue;
      }
      if (homes ||
          project.folder == folder ||
          !await _holdsHome(project.folder)) {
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
  /// ([_adopt]), and is told as changed, once however many reads find it so
  /// at once; else it's as given.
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

  /// Follows the file at [path] of a project's, as it, or a folder it's in,
  /// comes and goes too.
  Future<RefFollow> _followOf(String path, void Function() moved) =>
      RefFollow.file(
        path: path,
        comes: true,
        hears: hearsWrites,
        every: every,
        moved: moved,
        failed: (error) => _log(
          'could not watch what $path is in (${error.runtimeType}): it is '
          'read every ${every.inSeconds} s',
        ),
      );

  /// Holds what project [projectId]'s folder said no more, as it's another
  /// folder now.
  void _letGoFolder(int projectId) {
    if (_configs.remove(projectId) case final held?) unawaited(held.close());
  }

  /// Follows the projects' folders no more: what's asked from then on is read
  /// ([_heldLocalOf]).
  Future<void> close() async {
    _closed = true;
    _looks?.cancel();
    final held = [..._configs.values];
    _configs.clear();
    await Future.wait([for (final each in held) each.close()]);
  }

  /// Keeps [gitDir] as [project]'s, made of its folder before git was
  /// (S106): its worktrees and its clones find it by it, after a restart
  /// too, and the app is told it as changed, a repository now (S212), once
  /// however many reads find it so at once. Returns it as kept.
  Future<Project> _adopt(Project project, String gitDir) async {
    final id = project.id!;
    if (_project(id) case final now when now.gitDir != null) return now;
    return _adopting[id] ??= _adopted(project, gitDir).whenComplete(() {
      // Not returned: it's the very future that would then wait for it.
      unawaited(_adopting.remove(id));
    });
  }

  /// The adoptions under way, by their projects' ids.
  final _adopting = <int, Future<Project>>{};

  Future<Project> _adopted(Project project, String gitDir) async {
    final kept = await _change(
      project.id!,
      (project) => project.copyWith(gitDir: gitDir),
      (t) => [t.gitDir],
    );
    _log('project ${kept.id} is the repository at ${kept.folder} now');
    _changes.add(
      ProjectEvent(
        kind: ProjectEventKind.changed,
        project: await _view(kept),
      ),
    );
    return kept;
  }

  /// Keeps [change] of project [projectId], writing its [columns] alone:
  /// the project kept here takes [change] over what it holds then, so
  /// another change made meanwhile stays, as a repository's adoption on a
  /// read ([_readOf], S150) beside a write of the flags' fold. Returns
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
  /// reads them, under the projects' lock: its folder alone where git can't read
  /// them now.
  Future<Set<String>> _keysOf(Project project) async =>
      (await _keysRead(project, asks: false)).keys ?? {project.folder};

  /// [_keysOf] [project], read again once its git directory's config
  /// changed, as a remote added since changes it (S106); null, with nothing
  /// kept, where git can't read them now, as with its folder away, and where what
  /// stands there isn't known to be the project's ([_placeOf]; S837): another
  /// repository in its place tells nothing of it, and changes nothing it kept.
  /// GitHub [asks], where only it can tell, but under the projects' lock:
  /// `awaits` while it alone has yet to tell whose the one there is, in no place
  /// told as another's.
  Future<({Set<String>? keys, bool awaits})> _keysRead(
    Project project, {
    required bool asks,
  }) async {
    final stamp = await _stampOf(File('${project.gitDir}/config'));
    if (_remotes[project.id!] case (
      stamp: final kept,
      :final keys,
    ) when kept == stamp) {
      return (keys: keys, awaits: false);
    }
    final place = stamp == null ? null : await _placeOf(project, asks: asks);
    // One known by nothing yet, as with no commit, is as it stands.
    final reads = place?.own ?? stamp != null && project.knownBy == null;
    final remotes = reads ? await repositories.remotesOf(project.folder) : null;
    if (remotes == null) {
      final awaits = !reads && place != null && place.awaits && !place.replaced;
      return (keys: null, awaits: awaits);
    }
    final keys = {project.folder, ...remotes};
    _remotes[project.id!] = (stamp: stamp, keys: keys);
    return (keys: keys, awaits: false);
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
    final knownBy = gitDir == null ? null : await marks.of(folder);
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
          palette: paletteFor([
            for (final project in _projects) project.palette,
          ]),
          color: color,
          createdAt: _now().toUtc(),
          knownBy: knownBy,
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
        project: await _view(project),
      ),
    );
    return project.id!;
  }

  /// The palette a new project takes, the projects there are holding
  /// [held] (shell.md, Avatars): the one the fewest hold, earliest in
  /// [palettes], whatever its name (L408).
  static ProjectPalette paletteFor(Iterable<ProjectPalette> held) {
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
  /// count, from what's held of each (S808).
  Future<List<ProjectView>> list() async {
    await _read.future;
    return Future.wait([for (final project in _projects) _view(project)]);
  }

  /// [project] as the app shows it, with how many notes it has, its rename
  /// while it runs, whether it's a repository, and its repository on
  /// GitHub, as its git config was last read, which is read again as it
  /// changes ([_heldLocalOf]; S808). One in no repository is looked at now.
  Future<ProjectView> _view(Project project) async {
    final now = await _repositoryOf(project);
    final read = now.gitDir == null
        ? (gitHub: null, fork: null)
        : await _readOf(now, held: true);
    return ProjectView(
      id: now.id!,
      name: now.name,
      folder: now.folder,
      palette: now.palette,
      color: now.color,
      notes: _notes[now.id] ?? 0,
      renaming: _pointing.contains(now.id) ? null : _renaming[now.id],
      gitHub: read.gitHub,
      gitHubFork: read.fork,
      repository: now.gitDir != null,
      notesMovedAt: _notesMovedAt[now.id],
      archivedAt: _awaySince(now),
      gone: _gone[now.id],
    );
  }

  /// How many notes each project has, by its id: read as the server starts,
  /// then moved by each note made, moved and deleted (S808).
  final _notes = <int, int>{};

  /// Counts [more] notes in project [projectId], or as many fewer.
  void _noted(int projectId, int more) =>
      _notes[projectId] = (_notes[projectId] ?? 0) + more;

  /// When a note of each project last changed, or moved into it or out of it
  /// (S501, A608), by its id: kept while the server runs, each later than the
  /// one before.
  final _notesMovedAt = <int, DateTime>{};

  /// What [given] reads on GitHub (S150, S673; github.md, Which repository
  /// a project reads), from its folder's git config ([_localOf]) and what
  /// GitHub said of its remotes, kept with the project: [gitHub] is the one
  /// it reads, and [fork] the door's two, once its folder holds your fork
  /// and its source. None for a project outside git; one made of a folder
  /// in no repository counts once its folder is a repository's top
  /// ([_repositoryOf]), as [_cloneOf] has it (S106).
  ///
  /// It reads the one gh would ([Repositories.gitHubOf]), but the source of
  /// your fork once GitHub named the two ([_ask]), as long as both are
  /// still among the folder's remotes and gh reads one of them. Your pick of
  /// the two ([pickGitHub]) is read over that until the folder loses its
  /// remote, which drops it; a folder git can't read now lost none, and
  /// reads nothing until it's back. A project GitHub was never asked about reads
  /// as gh would until GitHub answers; with [ask], it's asked then, in the
  /// background, once for each state of its config, when its folder has
  /// more than one remote on GitHub. With [held], what shows the project,
  /// its config as it was last read ([_heldLocalOf]), and while GitHub has yet to
  /// tell whether the one there is the project's, as under a new name, the one it
  /// read before (S964): what acts on it, as a post, has none until it's told.
  /// With [locked], read under the projects' lock, it waits for no answer of
  /// GitHub's ([_placeOf]).
  Future<({String? gitHub, GitHubFork? fork})> _readOf(
    Project given, {
    bool ask = true,
    bool held = false,
    bool locked = false,
  }) async {
    var project = await _repositoryOf(given);
    if (project.gitDir == null) return (gitHub: null, fork: null);
    final local = await (held
        ? _heldLocalOf(project)
        : _localOf(project, asks: !locked));
    if (_locals[project.id!] case final last? when held && local.awaits) {
      return _repositoriesOf(project, last);
    }
    if (project.pickedRepository case final picked?
        when local.read && _named(local.remotes, picked) == null) {
      project = await _change(
        project.id!,
        (project) => project.copyWith(pickedRepository: null),
        (t) => [t.pickedRepository],
      );
      _log('project ${project.id} drops your pick of $picked: no remote is it');
    }
    final (:gitHub, :fork) = _repositoriesOf(project, local);
    // A folder with one repository on GitHub holds no door: nothing to ask.
    if (ask &&
        fork == null &&
        local.remotes.length > 1 &&
        !(_answered.containsKey(project.id) &&
            _answered[project.id] == local.stamp)) {
      _ask(project.id!, local);
    }
    _movedTo(project.id!, gitHub);
    return (gitHub: gitHub, fork: fork);
  }

  /// What [project] reads on GitHub, and its door's two, by its folder's
  /// repositories, [local], and what GitHub and your pick said of them
  /// ([_readOf]).
  static ({String? gitHub, GitHubFork? fork}) _repositoriesOf(
    Project project,
    _Local local,
  ) {
    final fork = _forkOf(project, local);
    return (
      gitHub: fork == null
          ? local.ghDefault
          : _named([fork.source, fork.fork], project.pickedRepository) ??
                fork.source,
      fork: fork,
    );
  }

  static bool _sameRepositories(
    ({String? gitHub, GitHubFork? fork}) a,
    ({String? gitHub, GitHubFork? fork}) b,
  ) =>
      a.gitHub == b.gitHub &&
      a.fork?.source == b.fork?.source &&
      a.fork?.fork == b.fork?.fork;

  /// [_readOf] project [projectId], once GitHub answered what that read
  /// asked of it, when it asked: what a new issue, the PRs and the door go
  /// by, so that a project's first read never goes to the repository it's
  /// about to leave. GitHub out of reach leaves it as gh reads it.
  Future<({String? gitHub, GitHubFork? fork})> _answeredReadOf(
    int projectId,
  ) async {
    final read = await _readOf(_project(projectId));
    final asking = _asking[projectId];
    if (asking == null) return read;
    await asking;
    return _readOf(_project(projectId), ask: false);
  }

  /// [project]'s folder's repositories on GitHub, from its git config, read
  /// again once that config changed (S150, S673): the one gh would read
  /// ([Repositories.gitHubOf]), and each remote's on github.com, as
  /// `owner/name` as the remote writes it, by name. None of them, and
  /// nothing kept, where git can't read it now ([_keysRead]), GitHub [asks] or
  /// not.
  Future<_Local> _localOf(Project project, {bool asks = true}) async {
    final stamp = await _stampOf(File('${project.gitDir}/config'));
    if (_locals[project.id!] case final kept? when kept.stamp == stamp) {
      return kept;
    }
    final (:keys, :awaits) = await _keysRead(project, asks: asks);
    if (keys == null) {
      return (
        stamp: stamp,
        ghDefault: null,
        remotes: const <String>[],
        read: false,
        awaits: awaits,
      );
    }
    final ghDefault = await repositories.gitHubOf(project.folder);
    final remotes = [
      for (final key in keys)
        if (key.startsWith(_onGitHub) &&
            _ownerName.hasMatch(key.substring(_onGitHub.length)))
          key.substring(_onGitHub.length),
    ]..sort();
    return _locals[project.id!] = (
      stamp: stamp,
      ghDefault: ghDefault,
      remotes: remotes,
      read: true,
      awaits: false,
    );
  }

  /// [_localOf] [project] as last read, which is read again once its git
  /// config changes (S808): what shows the project goes by it, and what acts
  /// on its repository, as a post, by [_localOf]. One that isn't there, as
  /// with its folder away, or that git couldn't read, is read at each ask.
  Future<_Local> _heldLocalOf(Project project) {
    final held = _configs[project.id!] ??= HeldRead(
      follow: (moved) => _followOf('${project.gitDir}/config', moved),
      read: () => _localOf(project, asks: false),
      holds: (local) => local.read,
      changed: (was, now) =>
          unawaited(_folderMoved(project.id!, was: was, now: now)),
    );
    // Asked as the server stops, it follows nothing (S930).
    if (_closed) unawaited(held.close());
    return held.now;
  }

  /// Each git project's config, held ([_heldLocalOf]).
  final _configs = <int, HeldRead<_Local>>{};
  var _closed = false;

  /// Tells [watch]'s listeners project [projectId] once its config, which
  /// said [was], has it read another repository or hold another door.
  Future<void> _folderMoved(
    int projectId, {
    required _Local was,
    required _Local now,
  }) async {
    // It shows as it did until GitHub tells (S964).
    if (now.awaits) return;
    try {
      await _find(() async {
        final project = _projects
            .where((each) => each.id == projectId)
            .firstOrNull;
        if (project == null ||
            _sameRepositories(
              _repositoriesOf(project, was),
              _repositoriesOf(project, now),
            )) {
          return;
        }
        _changes.add(
          ProjectEvent(
            kind: ProjectEventKind.changed,
            project: await _view(project),
          ),
        );
      });
    } on Object catch (error) {
      _log('could not tell project $projectId\'s repository moved: $error');
    }
  }

  /// Each git project's repositories on GitHub, as [_localOf] last read
  /// them, with its config's stamp then.
  final _locals = <int, _Local>{};

  static const _onGitHub = RepositoryMarks.onGitHub;
  static final _ownerName = RegExp(r'^[^/\s]+/[^/\s]+$');

  /// [project]'s fork and its source, as GitHub last named them (S673),
  /// once both are among [local]'s remotes and gh reads one of them; null
  /// otherwise. Each is named as its remote writes it.
  static GitHubFork? _forkOf(Project project, _Local local) {
    final source = _named(local.remotes, project.sourceRepository);
    final fork = _named(local.remotes, project.forkRepository);
    if (source == null || fork == null) return null;
    final ghDefault = _named([source, fork], local.ghDefault);
    if (ghDefault == null) return null;
    return GitHubFork(source: source, fork: fork, ghDefault: ghDefault);
  }

  /// The one of [among] that is [repository], as GitHub compares their
  /// names, in any case; null for none, or no [repository].
  static String? _named(Iterable<String> among, String? repository) {
    if (repository == null) return null;
    final name = repository.toLowerCase();
    return among.where((each) => each.toLowerCase() == name).firstOrNull;
  }

  /// Notes that project [projectId] reads [gitHub] now, and tells
  /// [gitHubMoves] when an earlier read found another.
  void _movedTo(int projectId, String? gitHub) {
    final read = _reads.containsKey(projectId);
    final before = _reads[projectId];
    _reads[projectId] = gitHub;
    if (read && before != gitHub && !_gitHubMoves.isClosed) {
      _gitHubMoves.add((projectId: projectId, gitHub: gitHub));
    }
  }

  /// What each project read on GitHub when last read ([_readOf]).
  final _reads = <int, String?>{};

  /// Asks GitHub, in the background, what [local]'s repositories are to
  /// one another (S673; [_sourceAndFork]), one ask at a time for each
  /// project. Its answer is kept with project [projectId], and told to
  /// [watch]'s listeners once the project reads another repository or holds
  /// the door's two. One GitHub fails to give now leaves the project as it
  /// is, and its next read asks again. With no GitHub, nothing is asked.
  void _ask(int projectId, _Local local) {
    final client = gitHub;
    final ghDefault = local.ghDefault;
    if (client == null || ghDefault == null) return;
    if (_asking.containsKey(projectId)) return;
    final asking = _asks(client, projectId, ghDefault, local);
    _asking[projectId] = asking;
    unawaited(
      asking.whenComplete(() {
        if (identical(_asking[projectId], asking)) _asking.remove(projectId);
      }),
    );
  }

  /// The asks of GitHub under way ([_ask]), by their projects' ids.
  final _asking = <int, Future<void>>{};

  /// The config's stamp of each project GitHub answered for ([_ask]).
  final _answered = <int, String?>{};

  Future<void> _asks(
    GitHubClient client,
    int projectId,
    String ghDefault,
    _Local local,
  ) async {
    final ({String source, String fork})? found;
    try {
      found = await _sourceAndFork(client, ghDefault, local.remotes);
    } on GitHubException catch (error) {
      _log('project $projectId\'s fork on GitHub: not read now: $error');
      return;
    }
    try {
      await _kept(projectId, found, local);
    } on Object catch (error) {
      // Nothing was kept: the next read asks again.
      _log('project $projectId\'s fork on GitHub: not kept: $error');
    }
  }

  /// Keeps [found], what GitHub answered of [local]'s repositories, with
  /// project [projectId], and tells [watch]'s listeners the project once it
  /// reads another repository or holds another door ([_ask]).
  Future<void> _kept(
    int projectId,
    ({String source, String fork})? found,
    _Local local,
  ) async {
    await _find(() async {
      if (!_projects.any((project) => project.id == projectId)) return;
      final project = _project(projectId);
      // Something else has its folder since GitHub was asked (S837).
      if (project.gitDir != null &&
          !(await _localOf(project, asks: false)).read) {
        return;
      }
      final before = await _readOf(project, ask: false, locked: true);
      final kept =
          project.sourceRepository == found?.source &&
              project.forkRepository == found?.fork
          ? project
          : await _change(
              projectId,
              (project) => project.copyWith(
                sourceRepository: found?.source,
                forkRepository: found?.fork,
              ),
              (t) => [t.sourceRepository, t.forkRepository],
            );
      _answered[projectId] = local.stamp;
      final after = await _readOf(kept, ask: false, locked: true);
      if (_sameRepositories(before, after)) return;
      _log(
        'project $projectId reads ${after.gitHub} on GitHub'
        '${after.fork == null ? '' : ', the source of ${after.fork!.fork}'}',
      );
      _changes.add(
        ProjectEvent(
          kind: ProjectEventKind.changed,
          project: await _view(kept),
        ),
      );
    });
  }

  /// Your fork and its source among [remotes] (S673), as GitHub names
  /// them: [ghDefault], gh's, beside its parent when GitHub names it a fork
  /// whose parent is one of [remotes]; else [ghDefault] itself as the
  /// source, beside the first remote under your login, by name, that GitHub
  /// names a fork of it. Only those are asked about: the forks of other
  /// people's stay out. None for neither, nor for one GitHub doesn't let you
  /// read.
  ///
  /// Throws [GitHubException] for an answer GitHub fails to give now: out
  /// of reach, its rate limit, a 5xx, or no gh login.
  static Future<({String source, String fork})?> _sourceAndFork(
    GitHubClient client,
    String ghDefault,
    List<String> remotes,
  ) async {
    final read = await _repositoryAt(client, ghDefault);
    if (read == null) return null;
    if (read.fork) {
      final source = _named(remotes, read.parent);
      return source == null ? null : (source: source, fork: ghDefault);
    }
    final login = (await client.login()).toLowerCase();
    for (final remote in remotes) {
      if (remote.toLowerCase() == ghDefault.toLowerCase()) continue;
      if (remote.split('/').first.toLowerCase() != login) continue;
      final yours = await _repositoryAt(client, remote);
      if (yours != null &&
          yours.fork &&
          yours.parent?.toLowerCase() == read.name.toLowerCase()) {
        return (source: ghDefault, fork: remote);
      }
    }
    return null;
  }

  /// What GitHub says of [repository]: its `owner/name` as GitHub writes it,
  /// whether it's a fork, and its parent's `owner/name` for one. Null for
  /// one GitHub doesn't let you read, its 403 or 404.
  ///
  /// Throws [GitHubException] for an answer GitHub fails to give now.
  static Future<({String name, bool fork, String? parent})?> _repositoryAt(
    GitHubClient client,
    String repository,
  ) async {
    final Object? json;
    try {
      json = (await client.read('/repos/$repository')).json;
    } on GitHubException catch (error) {
      if (error.failure == GitHubFailure.refused &&
          (error.status == 403 || error.status == 404)) {
        return null;
      }
      rethrow;
    }
    if (json case {'full_name': final String name}) {
      return (
        name: name,
        fork: json['fork'] == true,
        parent: switch (json['parent']) {
          {'full_name': final String parent} => parent,
          _ => null,
        },
      );
    }
    return null;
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

  /// Saves [note] whole: a new one in its project, as an agent's `ruddr project
  /// note` writes one, or over the one with its id, as an app before A608 saves
  /// each change, the last save winning; its time is the server's. Returns it
  /// as saved. Its images (L114) are the ids it names, each empty one the next
  /// of [images], saved in the note's folder, and its id in that place; an
  /// image the note kept that it no longer names leaves the disk. What you
  /// picked in its text, its chips, is kept as you picked it, for the
  /// message it's sent to an agent in (S757): a save that names none, an
  /// older app's, keeps the note's while its text is the same. A title or words
  /// that differ from the note's count as typed now ([setTitle]).
  ///
  /// Throws [AgentException]: `invalid` for an id that isn't a UUID v4, a
  /// note moved to another project, an image's id that isn't one, new
  /// images that aren't as many as its empty ids, or one refused as a
  /// message's is; `notFound` for no such project; `gone` for a note
  /// deleted since.
  Future<NoteView> save(
    NoteView note, {
    List<ChatImage> images = const [],
  }) async {
    final named = note.images ?? const <String>[];
    _checkImages(note.id, named, images);
    return _changeNote(note.id, startsIn: note.projectId, (kept, now) {
      if (kept.projectId != note.projectId) {
        throw refusal(
          AgentErrorKind.invalid,
          'note ${note.id} is project ${kept.projectId}\'s',
          says: 'This note is in another project now.',
        );
      }
      final added = _addImages(kept.uuid, images);
      var next = 0;
      final ids = [for (final id in named) id.isEmpty ? added[next++] : id];
      final held = NoteParts.of(kept);
      final picked = note.chips ?? (kept.text == note.text ? kept.chips : null);
      final saved = kept.copyWith(
        title: note.title,
        text: note.text,
        images: ids.isEmpty ? null : ids,
        placements: ids.isEmpty ? null : placementsFor(ids, held.pictures),
        chips: picked == null || picked.isEmpty ? null : picked,
      );
      final parts = NoteParts.of(saved);
      return _written(
        kept,
        saved,
        title: note.title == kept.title ? null : now,
        words: held.reads(parts.words, parts.chips) ? null : now,
      );
    });
  }

  /// Writes note [id]'s [title], and nothing else of it (A608), as it was
  /// [typed]: over one typed after it on another device, or one its own made
  /// later ([DeviceWrites]), the note stays as it is. A note that isn't there
  /// yet starts in project [projectId], which is read for that alone, so that
  /// a change made before a move finds its note. Returns the note as it stands.
  ///
  /// Throws [AgentException]: `invalid` for an id that isn't a UUID v4;
  /// `notFound` for a new note's project that isn't there; `gone` for a note
  /// deleted since.
  Future<NoteView> setTitle(
    String id,
    int projectId,
    String title, {
    DraftTyped? typed,
  }) => _changeNote(id, startsIn: projectId, (note, now) {
    final (write, stands) = (typed?.write, note.titleWrite);
    if (_titles.isOld(note.uuid, write, stands: stands)) return null;
    final at = typedWhen(
      typed,
      version: note.titleRev!,
      at: note.titleAt!,
      now: now,
      stands: stands,
    );
    if (at == null || title == note.title) return null;
    return _written(
      note,
      note.copyWith(title: title),
      title: at,
      by: write,
    );
  });

  /// Writes note [id]'s [words], with none of its pictures' tokens in them, and
  /// the [chips] picked there, as [setTitle] does its title. [places] says
  /// where the app that wrote them shows each picture; words neither take one
  /// away nor bring one back ([NoteParts.withWords]).
  ///
  /// Throws [AgentException] as [setTitle].
  Future<NoteView> setWords(
    String id,
    int projectId,
    String words, {
    List<NotePlace> places = const [],
    List<MessageChip> chips = const [],
    DraftTyped? typed,
  }) => _changeNote(id, startsIn: projectId, (note, now) {
    final (write, stands) = (typed?.write, note.wordsWrite);
    if (_words.isOld(note.uuid, write, stands: stands)) return null;
    final at = typedWhen(
      typed,
      version: note.wordsRev!,
      at: note.wordsAt!,
      now: now,
      stands: stands,
    );
    if (at == null) return null;
    final held = NoteParts.of(note);
    final then = held.withWords(words, chips: chips, places: places);
    // Words erased where there are none say when that was, over any typed before.
    if (words.isNotEmpty && held.reads(words, chips) && held.placesAs(then)) {
      return null;
    }
    return _written(note, then.onto(note), words: at, by: write);
  });

  /// Puts [image] in note [id] as its picture [placement], the app's id for it,
  /// [after] the words that stood before it there, or after them all once they
  /// changed (A608). It touches no word. One that's there already, as one that
  /// goes again after its answer was lost, changes nothing.
  ///
  /// Throws [AgentException] as [setTitle], and `invalid` for an image
  /// refused as a message's is.
  Future<NoteView> addPicture(
    String id,
    int projectId,
    String placement,
    ChatImage image, {
    required String after,
  }) async {
    ChatImages.checkIn(images, [image]);
    return _changeNote(id, startsIn: projectId, (note, now) {
      if (NoteParts.placementsOf(note).contains(placement)) return null;
      final [added] = _addImages(note.uuid, [image]);
      final parts = NoteParts.of(note);
      return _written(
        note,
        parts.withPicture(placement, added, after: after).onto(note),
      );
    });
  }

  /// Takes the picture [placement] out of note [id], its file too where no
  /// other of the note's is the same (A608). One that isn't there changes
  /// nothing.
  ///
  /// Throws [AgentException]: `notFound` for no such note; `gone` for one
  /// deleted since.
  Future<NoteView> takePicture(String id, String placement) =>
      _changeNote(id, (note, now) {
        if (!NoteParts.placementsOf(note).contains(placement)) return null;
        return _written(note, NoteParts.of(note).without(placement).onto(note));
      });

  /// The last title and the last words each device wrote in each note, by its
  /// id.
  final _titles = DeviceWrites<String>(), _words = DeviceWrites<String>();

  /// [now], a change of [note], one revision on, its [title] or its [words]
  /// typed at the time given, null for one it leaves as it was, [by] the
  /// device's write that says which it is, if one does.
  static Note _written(
    Note note,
    Note now, {
    DateTime? title,
    DateTime? words,
    DraftWrite? by,
  }) {
    final rev = note.rev! + 1;
    return now.copyWith(
      rev: rev,
      titleRev: title == null ? note.titleRev : rev,
      titleAt: title ?? note.titleAt,
      titleWrite: title == null ? note.titleWrite : by,
      wordsRev: words == null ? note.wordsRev : rev,
      wordsAt: words ?? note.wordsAt,
      wordsWrite: words == null ? note.wordsWrite : by,
    );
  }

  /// Keeps [added] with note [note]'s images; their ids, in order.
  List<String> _addImages(String note, List<ChatImage> added) {
    final store = images;
    if (store == null || added.isEmpty) return const [];
    final folder = ImageFolder.note(note);
    return [
      for (final path in store.saveIn(folder, added)) store.idIn(folder, path)!,
    ];
  }

  /// Changes note [id] as it stands, after the changes before it: [change]
  /// gives it changed at the time it's told, or null to leave it as it is. One
  /// that isn't there starts empty in project [startsIn], if given one. Its row
  /// names its new images once it's written, and they go again if it isn't;
  /// one it no longer names leaves the disk. Every device is told that its
  /// project's notes changed ([_tellNotes]). Returns the note as it stands.
  Future<NoteView> _changeNote(
    String id,
    Note? Function(Note note, DateTime now) change, {
    int? startsIn,
  }) async {
    final (note, :changed) = await _write(
      () => _changed(id, change, startsIn: startsIn),
    );
    if (changed) await _tellNotes([note.projectId]);
    return note;
  }

  /// The note [id] as [change] leaves it, for [_changeNote], and whether it
  /// changed.
  Future<(NoteView, {bool changed})> _changed(
    String id,
    Note? Function(Note note, DateTime now) change, {
    int? startsIn,
  }) async {
    await _read.future;
    final uuid = id.toLowerCase();
    if (!_uuid.hasMatch(uuid)) {
      throw AgentException(
        kind: AgentErrorKind.invalid,
        message: 'a note\'s id is a UUID v4, not $id',
      );
    }
    final at = _now().toUtc();
    final now = BoxDrafts.toMillis(at);
    final folder = ImageFolder.note(uuid);
    final (saved, left, :changed) = await withSession((session) async {
      final kept = await Note.db.findFirstRow(
        session,
        where: (t) => t.uuid.equals(uuid),
      );
      if (kept case Note(deletedAt: _?, :final text)) {
        throw refusal(
          AgentErrorKind.gone,
          'note $uuid was deleted',
          says: text.isEmpty
              ? 'This note was deleted.'
              : 'This note is an issue now.',
        )..issue = text.isEmpty ? null : text;
      }
      if (kept == null) {
        if (startsIn == null) {
          throw AgentException(
            kind: AgentErrorKind.notFound,
            message: 'no note $id',
          );
        }
        _project(startsIn);
      }
      final note =
          kept?.clocked ??
          Note(
            uuid: uuid,
            projectId: startsIn!,
            title: '',
            text: '',
            updatedAt: at,
            rev: now.millisecondsSinceEpoch,
            titleRev: 0,
            titleAt: _never,
            wordsRev: 0,
            wordsAt: _never,
          );
      final then = change(note, now);
      if (then == null && kept != null) {
        return (kept, const <String>[], changed: false);
      }
      final row = (then ?? note).copyWith(updatedAt: at);
      final had = {...?kept?.images};
      final has = {...?row.images};
      try {
        if (BoxSend.keeping(null, note: uuid, at: at) case final marked?) {
          await marked;
        }
        final written = kept == null
            ? await Note.db.insertRow(session, row)
            : await Note.db.updateRow(session, row);
        if (kept == null) _noted(written.projectId, 1);
        return (written, [...had.difference(has)], changed: true);
      } catch (_) {
        _dropImages(folder, has.difference(had));
        rethrow;
      }
    });
    _dropImages(folder, left);
    return (_viewOf(saved), changed: changed);
  }

  /// Tells [watch]'s listeners that notes of the projects [ids] changed, came
  /// or went, each with its notes' count and when that was, by which every
  /// device with their Notes open reads them again. In the projects' own turn,
  /// as a colour is, so a watch's snapshot comes before or after it, its counts
  /// and the change missing nothing; each as it is then, a colour picked
  /// meanwhile included.
  Future<void> _tellNotes(List<int> ids) => _find(() async {
    final at = _now().toUtc();
    for (final id in ids) {
      final last = _notesMovedAt[id];
      _notesMovedAt[id] = last == null || at.isAfter(last)
          ? at
          : last.add(const Duration(microseconds: 1));
    }
    for (final project in [
      for (final id in ids) ..._projects.where((each) => each.id == id),
    ]) {
      _changes.add(
        ProjectEvent(
          kind: ProjectEventKind.changed,
          project: await _view(project),
        ),
      );
    }
  });

  /// When a new note's title or words were typed, before they are.
  static final _never = DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);

  /// Removes the images [ids] of [folder] from the disk.
  void _dropImages(ImageFolder folder, Iterable<String> ids) {
    final store = images;
    if (store == null || ids.isEmpty) return;
    store.dropIn(folder, [for (final id in ids) store.pathIn(folder, id)]);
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
    ChatImages.checkIn(images, added);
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
    await _write(() => _deleted(kept.uuid));
    await _tellNotes([kept.projectId]);
  }

  /// Moves note [id] to project [projectId] (S501): the note as it stands,
  /// its id, title, words, images, author and time kept, is the other
  /// project's from now on. Its images stay where they are, in the note's
  /// own folder, which its id names (L114). [watch] tells both projects,
  /// each with its notes' count and when a note last moved in or out of
  /// it, so every device's lists follow, whatever their counts. A move to
  /// the project it's in already, as a move sent again after its answer
  /// was lost, changes nothing and answers with the note. A save still
  /// never moves a note ([save]).
  ///
  /// Throws [AgentException]: `notFound` for no such note or project;
  /// `gone` for a note deleted.
  Future<NoteView> move(String id, int projectId) async {
    final (moved, from) = await _write(() async {
      await _read.future;
      // A project that isn't there takes no note.
      _project(projectId);
      return withSession((session) async {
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
        if (kept.deletedAt != null) {
          throw refusal(
            AgentErrorKind.gone,
            'note ${kept.uuid} was deleted',
            says: 'This note was deleted.',
          );
        }
        if (kept.projectId == projectId) return (kept, null);
        // A change of it, so that no device takes what it read before for
        // what came after ([NoteView.rev]).
        final moved = await Note.db.updateRow(
          session,
          _written(kept.clocked, kept.clocked.copyWith(projectId: projectId)),
        );
        _noted(kept.projectId, -1);
        _noted(projectId, 1);
        return (moved, kept.projectId);
      });
    });
    if (from != null) {
      _log('note ${moved.uuid} moves from project $from to $projectId');
      await _tellNotes([from, projectId]);
    }
    return _viewOf(moved);
  }

  /// Deletes the note whose id is [uuid], unless it's deleted already: its
  /// words go, and its images, and only the id stays, with the page of the
  /// issue it went to GitHub [as], if it did, in its words' place (A635).
  Future<void> _deleted(
    String uuid, {
    PostedIssue? as,
  }) => withSession((session) async {
    final kept = await Note.db.findFirstRow(
      session,
      where: (t) => t.uuid.equals(uuid),
    );
    if (kept == null || kept.deletedAt != null) return;
    await Note.db.updateRow(
      session,
      kept.copyWith(
        title: '',
        text: as?.url ?? '',
        images: null,
        deletedAt: _now().toUtc(),
      ),
    );
    _noted(kept.projectId, -1);
    await images?.forgetIn(ImageFolder.note(kept.uuid));
  });

  /// Deletes every note an agent left, the flags filed as notes before
  /// round 3 (S367; state-r3/p4 A; flags.md), as a delete of each does
  /// ([delete]), your own notes staying, and tells [watch]'s listeners each
  /// project whose notes it deleted, as it stands then.
  Future<void> retireFlags() => _write(() async {
    await _read.future;
    final flags = await withSession(
      (session) => Note.db.find(
        session,
        where: (t) => t.byChatId.notEquals(null) & t.deletedAt.equals(null),
      ),
    );
    for (final note in flags) {
      await _deleted(note.uuid);
    }
    for (final projectId in {for (final note in flags) note.projectId}) {
      final project = _projects.where((each) => each.id == projectId);
      if (project.isEmpty) continue;
      _changes.add(
        ProjectEvent(
          kind: ProjectEventKind.changed,
          project: await _view(project.first),
        ),
      );
    }
    if (flags.isNotEmpty) {
      _log('deleted the ${flags.length} notes the agents left, as flags');
    }
  });

  /// [words], as GitHub gets them in a post for project [projectId] (L645),
  /// as each post does (`GitHubClient.post`) and as each place that shows
  /// them before it ([wordsOnGitHub]): every file picked in them by its
  /// path from the top of its worktree there, so that nobody reads where
  /// it is on this computer, and every chat mentioned by its name alone,
  /// so that its @ calls nobody there. A file of another project has that
  /// project's name before it, and one in no project is its own name
  /// alone. A path and a login you typed yourself stay.
  Future<String> gitHubWords(int projectId, String words) async {
    await _read.future;
    return wordsOnGitHub(words, (path) => _nameOnGitHub(projectId, path));
  }

  /// Your home folder on this computer, in each way its paths are written
  /// (L649): `/home/you`, and under WSL Windows' `C:\Users\you` and
  /// `/mnt/c/Users/you` too, by which the app says that words for GitHub
  /// name a folder of yours. Windows is asked once, as this is first, and
  /// again only while it doesn't answer.
  Future<List<String>> homeFolders() async {
    if (_windowsHome.isEmpty) _windowsHome = await windowsHome?.call() ?? [];
    return [?home, ..._windowsHome];
  }

  var _windowsHome = const <String>[];

  /// The file or folder at [path] as [gitHubWords] names it for project
  /// [projectId]; null for a path of nothing on this computer: in no
  /// project, not in your home folder, and not there. One that's gone, with
  /// its worktree too, is named from the nearest folder that stands.
  Future<String?> _nameOnGitHub(int projectId, String path) async {
    final whole = Repositories.trimmed(path);
    var folder = whole;
    while (!await Directory(folder).exists()) {
      folder = Directory(folder).parent.path;
    }
    final holder = await projectHolding(folder);
    if (holder == null) {
      final here =
          (home != null && _holds(home!, whole)) ||
          await FileSystemEntity.type(whole) != FileSystemEntityType.notFound;
      return here ? whole.split('/').last : null;
    }
    final project = _project(holder);
    final top =
        (await repositoryFor(folder))?.worktree ??
        await Repositories.realPath(project.folder);
    // Where it is as the disk reads it, as [top] is.
    final real =
        '${await Repositories.realPath(folder)}'
        '${whole.substring(folder.length)}';
    final isTop = real == top;
    return [
      if (holder != projectId || isTop) project.name,
      if (!isTop) real.substring(top.length + 1),
    ].join('/');
  }

  /// Post as an issue (S150; flags.md; github.md, What Post sends): a new
  /// issue of note [noteId]'s project's repository on GitHub, [title] and
  /// [body] as you wrote them in Post, the files in them named as
  /// [gitHubWords] does, by your gh login. Once GitHub has
  /// it, the note goes as [delete] takes it, a flag's out of its chat's
  /// state too; but one with a picture stays, as GitHub takes none, with the
  /// issue's page after its words ([_linked]; A618), and so does one the app
  /// says [holdsPictures] that aren't here, as on their way. Returns the
  /// issue's number and page, and whether its note stays. A Post of a note
  /// while one of it is under way answers as that one does, so it makes
  /// one issue. So does one with the [sendId] of one that made its issue,
  /// the app's id for it, across a restart too (S714; [SendOnce.call]).
  ///
  /// Throws [AgentException]: `notFound` for no such note, or one deleted;
  /// `invalid` for a blank [title], or a project with no repository on
  /// GitHub; `unavailable` with GitHub off on this server; `failed` while GitHub
  /// can't tell whether the repository there is the project's (S964), with
  /// GitHub's reason when it didn't take the issue, or when its answer was
  /// lost, as it may have taken it, which the note's next Post looks for
  /// first ([_unanswered]); the note kept.
  Future<PostedIssue> postIssue(
    String noteId,
    String title,
    String body, {
    String? sendId,
    bool holdsPictures = false,
  }) {
    final id = noteId.toLowerCase();
    if (_posting[id] case final under?) return under;
    Future<PostedIssue> post(KeepsCall taken) async {
      final issue = await _post(id, title, body, holdsPictures: holdsPictures);
      await taken(answer: jsonEncode(issue.toJson()));
      return issue;
    }

    final posting = _posting[id] =
        sendOnce?.call(
          sendId,
          post,
          again: (answer) => PostedIssue.fromJson(
            jsonDecode(answer!) as Map<String, Object?>,
          ),
        ) ??
        _post(id, title, body, holdsPictures: holdsPictures);
    return posting.whenComplete(() {
      if (identical(_posting[id], posting)) _posting.remove(id);
    });
  }

  /// The Posts as an issue under way, by their note's id.
  final _posting = <String, Future<PostedIssue>>{};

  /// Each Post as an issue whose answer GitHub lost, by its note's id (S714):
  /// its repository, its words, and when it went. GitHub may have taken it,
  /// so the note's next Post looks for it first ([_tookBefore]), as an
  /// issue's reply does (S569).
  final _unanswered =
      UnansweredWrites<
        String,
        ({String repository, String title, String body, DateTime at}),
        int
      >();

  /// How much later than GitHub's clock this one may run and still know an
  /// issue made by a Post from one made before it.
  static const _clocksApart = Duration(minutes: 10);

  /// The issue GitHub made of note [noteId] by a Post whose answer was lost,
  /// if [title] and [body] are its words still: the one of yours with them,
  /// made since that Post went. Null for none found, or none lost; one found
  /// with other words than these went before you wrote these, which go as an
  /// issue of their own.
  ///
  /// Throws [GitHubException] for issues that can't be read now.
  Future<PostedIssue?> _tookBefore(
    String noteId,
    GitHubClient client, {
    required String title,
    required String body,
  }) async {
    PostedIssue? made;
    await _unanswered.settle<PostedIssue>(
      noteId,
      find: (lost, wrote) async {
        final login = await client.login();
        final read = await client.read(
          '/repos/${lost.repository}/issues?state=all'
          '&creator=${Uri.encodeQueryComponent(login)}'
          '&sort=created&direction=desc&per_page=100',
        );
        final since = lost.at.subtract(_clocksApart);
        for (final issue in read.json! as List<Object?>) {
          if (issue
              case {
                'number': final int number,
                'html_url': final String url,
                'title': final Object? named,
                'body': final Object? said,
                'created_at': final String at,
                'user': {'login': final String by},
              }
              when !issue.containsKey('pull_request') &&
                  !wrote.contains(number) &&
                  by.toLowerCase() == login.toLowerCase() &&
                  named == lost.title &&
                  (said ?? '') == lost.body &&
                  !DateTime.parse(at).isBefore(since)) {
            return PostedIssue(number: number, url: url);
          }
        }
        return null;
      },
      wroteOf: (_, found) => found.number,
      confirmed: (lost, found) async {
        if (lost.title == title && lost.body == body) made = found;
      },
    );
    return made;
  }

  Future<PostedIssue> _post(
    String noteId,
    String title,
    String body, {
    required bool holdsPictures,
  }) async {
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
    // As GitHub gets them, so that an answer it lost is looked for by them.
    Future<String> words(String words) => gitHubWords(note.projectId, words);
    final named = await words(title.trim());
    final said = await words(body);
    if (named.isEmpty) {
      throw AgentException(
        kind: AgentErrorKind.invalid,
        message: 'an issue needs its title',
      );
    }
    final project = _project(note.projectId);
    final repository = (await _answeredReadOf(note.projectId)).gitHub;
    if (repository == null) {
      throw (await _localOf(project, asks: false)).awaits
          ? AgentException(
              kind: AgentErrorKind.failed,
              message:
                  'Ruddr is still asking GitHub which repository '
                  '${project.name}\'s folder holds. Try again in a minute.',
            )
          : AgentException(
              kind: AgentErrorKind.invalid,
              message: '${project.name} has no repository on GitHub',
            );
    }
    final client =
        gitHub ??
        (throw AgentException(
          kind: AgentErrorKind.unavailable,
          message: 'GitHub is off on this server',
        ));
    final PostedIssue? took;
    try {
      took = await _tookBefore(note.uuid, client, title: named, body: said);
    } on GitHubException catch (error) {
      throw refusal(
        AgentErrorKind.failed,
        'GitHub can\'t say now whether it took the issue before: '
        '${error.message}',
        says:
            '${error.says} Until it answers, Ruddr can\'t tell whether it took the issue before.',
        at: error.until,
      );
    }
    final issue =
        took ??
        await _postNow(
          note.uuid,
          client,
          repository: repository,
          title: named,
          body: said,
          words: words,
        );
    _log('note ${note.uuid} is $repository#${issue.number}');
    try {
      if (await _posted(note.uuid, issue, holdsPictures: holdsPictures)) {
        return issue.copyWith(noteStays: true);
      }
    } on Object catch (error) {
      // The issue is GitHub's now: its note stays, said here.
      _log('could not let go of note ${note.uuid}, posted: $error');
    }
    return issue;
  }

  /// Has note [noteId], posted as [issue], say where, after its text, once,
  /// when it holds a picture by then, or its app says it [holdsPictures]
  /// (A618); with none, all of it is GitHub's, and it goes. Says whether it
  /// stays. Both in one turn of the notes' writes, so that a picture its phone
  /// adds meanwhile is in the note before it, or finds it gone (S844).
  Future<bool> _posted(
    String noteId,
    PostedIssue issue, {
    required bool holdsPictures,
  }) async {
    var stays = holdsPictures;
    final (note, :changed) = await _write(() async {
      final linked = await _changed(noteId, (note, now) {
        stays = stays || (note.images?.isNotEmpty ?? false);
        if (!stays || note.text.contains(issue.url)) return null;
        return _written(
          note,
          note.copyWith(text: '${note.text.trimRight()}\n\n${issue.url}'),
          words: now,
        );
      });
      if (!stays) await _deleted(noteId, as: issue);
      return linked;
    });
    if (changed || !stays) await _tellNotes([note.projectId]);
    return stays;
  }

  /// Posts note [noteId]'s issue in [repository], in place of any whose
  /// answer was lost ([_unanswered]).
  Future<PostedIssue> _postNow(
    String noteId,
    GitHubClient client, {
    required String repository,
    required String title,
    required String body,
    required GitHubWords words,
  }) async {
    _unanswered.resent(noteId, (_) => true);
    final at = _now();
    final Object? answer;
    try {
      answer = await client.post('/repos/$repository/issues', {
        'title': title,
        'body': body,
      }, words: words);
    } on GitHubException catch (error) {
      if (error.failure == GitHubFailure.unreachable) {
        _unanswered.lost(noteId, (
          repository: repository,
          title: title,
          body: body,
          at: at,
        ));
        _log(
          'GitHub didn\'t answer whether it took note $noteId as an issue: '
          '${error.message}',
        );
        throw AgentException(
          kind: AgentErrorKind.failed,
          message:
              'GitHub didn\'t answer, so it may have taken the issue. Your '
              'next Post looks for it first',
        );
      }
      throw refusal(
        AgentErrorKind.failed,
        'GitHub didn\'t take the issue: ${error.message}',
        says: error.says,
        at: error.until,
      );
    }
    if (answer case {
      'number': final int number,
      'html_url': final String url,
    }) {
      return PostedIssue(number: number, url: url);
    }
    throw AgentException(
      kind: AgentErrorKind.failed,
      message: 'GitHub answered no issue for $repository',
    );
  }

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
    placements: note.images == null ? null : NoteParts.placementsOf(note),
    chips: note.chips,
    updatedAt: note.updatedAt,
    rev: note.revision,
    by: switch (note.byChatId) {
      final chatId? => NoteAuthor(
        chatId: chatId,
        name: chatName?.call(chatId),
        unit: note.byUnit,
      ),
      null => null,
    },
    titleWrite: note.titleWrite,
    wordsWrite: note.wordsWrite,
  );

  /// A UUID v4, in lower case.
  static final _uuid = RegExp(
    r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
  );

  /// Whether [outer] is [inner] or holds it.
  static bool _holds(String outer, String inner) =>
      inner == outer || inner.startsWith(outer == '/' ? '/' : '$outer/');
}
