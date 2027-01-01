import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' show AppExitResponse;

import 'package:flutter/services.dart' show PlatformException;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ruddr_client/baked_changes.dart' show newestVersion;

import '../model/change.dart';
import '../model/chat.dart';
import '../model/chat_thread.dart';
import '../model/decision.dart';
import '../model/page.dart';
import '../model/project.dart';
import '../model/thread.dart';
import '../widgets/buttons.dart';
import '../widgets/popover.dart';
import '../widgets/reported.dart';
import 'changes_state.dart';
import 'decisions_state.dart';
import 'draft_sync.dart' show draftSyncProvider;
import 'files_state.dart'
    show FilesHanded, FilesOf, FilesPlace, FilesSpot, FilesSpots;
import 'goes_on_closed.dart' show ClosedNote, closedNoteProvider;
import 'project_work.dart' show CodeShows;
import 'list_spots.dart' show ChatsStand;
import 'live_pages.dart';
import 'menu_toast.dart' show menuToastProvider;
import 'new_chat.dart' show NewChatPlace;
import 'pages_state.dart';
import 'rail_state.dart';
import 'review_left.dart' show ReviewSpot;
import 'review_state.dart';
import 'secret_word.dart';
import 'system_notifications.dart';
import 'trail.dart';
import 'view_keeper.dart';
import 'whats_new.dart';
import 'window_frame.dart';

/// The build the app was built from: the commit the build names with
/// `--dart-define=RUDDR_BUILD=<commit>`, as its install names it in
/// `ruddr.build`. Empty for a build of your own.
final ownBuildProvider = Provider<String>(
  (ref) => const String.fromEnvironment('RUDDR_BUILD'),
);

/// Where the app is installed: what was installed there last, or waits to
/// be, and the app to start there.
abstract interface class Install {
  /// The build Reopen opens there, by a name no other build has, as its
  /// `ruddr.build` gives, then each one after it; null while none is named.
  Stream<String?> get build;

  /// That build's version, as `1.1.0`, for Reopen's tip to name alone while
  /// it has none of its [changes] to list; null for one that can't be told.
  Future<String?> version();

  /// The changes that build carries; none when they can't be read.
  Future<List<Change>> changes();

  /// Starts the app installed there to the view [args] name: the one that
  /// starts in a window of its own, for this one to end once it's up (A665);
  /// none when this one stays, for Reopen to ask again, as when it's the
  /// platform that ends the app to put the new one in, and it didn't. One that
  /// takes the place of a [closed] window comes back so (A546), and asks you
  /// nothing: none where it would have to.
  Future<StartingApp?> start(List<String> args, {bool closed = false});
}

/// The installed app as it starts, which the one that started it waits for.
abstract interface class StartingApp {
  /// Once it says that it's up: its window drawn, and shown, or left closed.
  Future<void> get up;

  /// Once it has ended, by itself or by [end].
  Future<void> get ended;

  /// Ends it, however it stands.
  void end();
}

/// The install the app runs from, which `main` sets on a desktop. A phone
/// has none, and neither does a build of your own.
final installProvider = Provider<Install?>((ref) => null);

/// The build installed, as it changes; null while none is named.
final installedBuildProvider = StreamProvider<String?>(
  (ref) => ref.watch(installProvider)?.build ?? const Stream.empty(),
);

/// The build installed, where it's another than the app's own; null without
/// one, as without a `ruddr.build`.
final nextBuildProvider = Provider<String?>((ref) {
  final installed = ref.watch(installedBuildProvider).value;
  return installed == ref.watch(ownBuildProvider) ? null : installed;
});

/// Whether another build than the app's own is installed, for Reopen to
/// open.
final newBuildProvider = Provider<bool>(
  (ref) => ref.watch(nextBuildProvider) != null,
);

/// The app installed beside [executable], the one running, as the install
/// puts it there: it renames each file it replaces aside, puts the new one
/// in its place, and writes the build's commit in `ruddr.build` last.
class InstalledApp implements Install {
  InstalledApp(this.executable);

  /// The running app's executable, as it was when the app started: the
  /// install puts the new one in its place.
  final String executable;

  /// The file beside the executable that names the build installed.
  static const buildFile = 'ruddr.build';

  /// What the runner takes the running app's place by, on Linux and on Windows
  /// (my_application.cc and one_ruddr.cpp, kReplaces), as its first argument,
  /// and keeps from the app: started without it, the new one brings the
  /// running one forward and ends.
  static const replaces = '--replaces-running';

  /// What starts the app with its window closed, in the place of one that
  /// was, before its view. Linux's runner, which shows the window once it's
  /// drawn, reads it too (`my_application.cc`, kClosed).
  static const startsClosed = '--closed';

  /// What tells the new one where the running one hears that it's up, before
  /// its view: a port on this machine, and the word to say there ([tellUp]). A
  /// version from before A665 says nothing there, so Reopen goes back to none.
  static const saysUp = '--says-up=';

  @override
  Stream<String?> get build {
    final folder = File(executable).parent;
    final file = File('${folder.path}${Platform.pathSeparator}$buildFile');
    StreamSubscription<FileSystemEvent>? changes;
    // Each read waits for the last, so the builds come in the order the
    // install wrote them.
    var reading = Future<void>.value();
    late final StreamController<String?> builds;
    void read() => reading = reading.then((_) async {
      final build = await _buildIn(file);
      if (!builds.isClosed) builds.add(build);
    });
    builds = StreamController(
      onListen: () {
        try {
          changes = folder
              .watch()
              .where(_touchesBuildFile)
              .listen((_) => read(), onError: (Object _) {});
        } on FileSystemException {
          // A folder that can't be watched keeps the build first read.
        }
        read();
      },
      onCancel: () => changes?.cancel(),
    );
    return builds.stream.distinct();
  }

  static bool _touchesBuildFile(FileSystemEvent event) =>
      _isBuildFile(event.path) ||
      event is FileSystemMoveEvent &&
          event.destination != null &&
          _isBuildFile(event.destination!);

  static bool _isBuildFile(String path) =>
      path.split(RegExp(r'[/\\]')).last == buildFile;

  /// The build [file] names, or null without one.
  static Future<String?> _buildIn(File file) async {
    try {
      final build = (await file.readAsString()).trim();
      return build.isEmpty ? null : build;
    } on FileSystemException {
      return null;
    }
  }

  /// The asset of the build installed, where a Windows build puts its
  /// assets beside its executable.
  File get _changesFile {
    final slash = Platform.pathSeparator;
    return File(
      [
        File(executable).parent.path,
        'data',
        'flutter_assets',
        ...'assets/changes.json'.split('/'),
      ].join(slash),
    );
  }

  @override
  Future<List<Change>> changes() async {
    try {
      return changesIn(await _changesFile.readAsString());
    } on FileSystemException {
      return const [];
    }
  }

  /// Its changes alone say what it brings.
  @override
  Future<String?> version() async => null;

  @override
  Future<StartingApp?> start(List<String> args, {bool closed = false}) async {
    final hears = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    final word = newSecretWord();
    try {
      final app = await Process.start(
        executable,
        [
          replaces,
          if (closed) startsClosed,
          '$saysUp${hears.port}:$word',
          ...args,
        ],
        // Both tell when it ends, where a detached one doesn't, and neither
        // ends it with this one. On Linux it writes where this one does, since
        // a pipe that breaks as this one goes can end it. On Windows, one that
        // does holds all that this one has open, its connections and its ports
        // too, long after it; and a pipe that breaks there fails only what's
        // written to it, which Ruddr never does.
        mode: Platform.isWindows
            ? ProcessStartMode.normal
            : ProcessStartMode.inheritStdio,
      );
      if (Platform.isWindows) {
        unawaited(app.stdout.drain<void>());
        unawaited(app.stderr.drain<void>());
      }
      return _StartedApp(app, hears, word);
    } catch (_) {
      await hears.close();
      rethrow;
    }
  }

  /// Whether what this one was [given] has it take the place of a Ruddr that
  /// waits for it to be up.
  static bool takesPlace(List<String> given) =>
      given.any((arg) => arg.startsWith(saysUp));

  /// Tells the Ruddr whose place this one takes, by what it was [given]
  /// ([takesPlace]), that it's up: done once that one has gone.
  static Future<void> tellUp(List<String> given) async {
    final said = given.firstWhere((arg) => arg.startsWith(saysUp));
    final [port, word] = said.substring(saysUp.length).split(':');
    try {
      final before = await Socket.connect(
        InternetAddress.loopbackIPv4,
        int.parse(port),
      );
      // Where that one goes first, the drain says so.
      before.done.ignore();
      before.write(word);
      await before.drain<void>();
      before.destroy();
    } on SocketException {
      // It has gone already, or went as it was told.
    }
  }
}

/// The installed app, [_app], as this one started it, which says [_word] to
/// [_hears] once it's up ([InstalledApp.tellUp]).
class _StartedApp implements StartingApp {
  _StartedApp(this._app, this._hears, this._word) {
    _hears.listen((said) {
      // It stays open until this one ends, which the new one waits for.
      _said.add(said);
      final heard = StringBuffer();
      utf8.decoder
          .bind(said)
          .listen(
            (part) {
              heard.write(part);
              if (heard.toString() == _word && !_up.isCompleted) _up.complete();
            },
            onError: (Object _) {},
            cancelOnError: true,
          );
    });
    unawaited(ended.then((_) => _hearsNoMore()));
  }

  final Process _app;
  final ServerSocket _hears;
  final String _word;
  final _said = <Socket>[];

  final _up = Completer<void>();

  @override
  Future<void> get up => _up.future;

  @override
  Future<void> get ended => _app.exitCode;

  @override
  void end() => _app.kill(ProcessSignal.sigkill);

  void _hearsNoMore() {
    unawaited(_hears.close());
    for (final said in _said) {
      said.destroy();
    }
  }
}

/// What of [given], all that Ruddr was started with, is its view's
/// ([reopenArgs]): not that it starts closed, nor where it says that it's up,
/// nor the notifications the version before handed over.
List<String> viewIn(List<String> given) => [
  for (final arg in given)
    if (arg != InstalledApp.startsClosed &&
        !arg.startsWith(InstalledApp.saysUp) &&
        !arg.startsWith(HandsOverNotifications.flag))
      arg,
];

/// What Reopen starts the installed app with, and what every window keeps
/// for the next start (A490): the view as it stands, for its window to open
/// to (A54): the open [chat], and whether it was [archived] already, since
/// one archived meanwhile doesn't open; or, with none open, the [newChat]
/// that was, by where it starts (L633); its side [panel] as it
/// stands, with where its page stands, its spot, and the web page on screen
/// beside it, by its address (L52), and each [other] panel as it was left,
/// by what it belongs to: each other chat's (A60), its flags named for its
/// chat, as `--page@12=4`, and the panel of the project's view the chat
/// area shows, named for its project and the view, as `--review@3/code=31`
/// (A255); for a review a panel holds, where you stand in it, as [places]
/// has it by its page (A251), and where its code stands, as [spots] has it
/// by its page (L630); and the rail's view (A255): the [project]
/// open in Projects, while the rail shows it, the [page] of it the chat
/// area shows, and what its Code shows, as [code] names it; where each
/// Files that shows stands (A278): its Code's, [files], and each chat's
/// Code door's in a panel, as [doors] has it by its chat, and each file a
/// name opened in one, as [named] has it by whose it is (A529), and where the
/// file open in each stands, [fileSpot] and as [doorSpots] and [namedSpots]
/// have it (L630); and for a chat's terminals a panel holds, the tab that
/// shows, as [terminals] has it by its chat (A257); and where the chats' list
/// stands, [list], by the row at its view's top (L641). Each is a flag of its
/// own, so that a build that reads some of them opens to those.
List<String> reopenArgs({
  ChatId? chat,
  bool archived = false,
  NewChatPlace? newChat,
  SidePanel panel = const SidePanel(),
  Map<Object?, SidePanel> other = const {},
  ProjectId? project,
  ProjectPage? page,
  CodeShows code = CodeShows.work,
  FilesPlace? files,
  Map<ChatId, FilesPlace> doors = const {},
  Map<FilesOf, FilesPlace> named = const {},
  FilesSpot? fileSpot,
  Map<ChatId, FilesSpot> doorSpots = const {},
  Map<FilesOf, FilesSpot> namedSpots = const {},
  Map<PageId, ReviewPlace> places = const {},
  Map<PageId, ReviewSpot> spots = const {},
  Map<ChatId, String> terminals = const {},
  Map<Object?, PanelTrail> trail = const {},
  ChatsStand? list,
}) => [
  if (chat != null) ...[
    '--chat=${chat.value}',
    if (archived) '--chat-archived',
  ] else if (newChat != null) ...[
    '--new-chat',
    if (newChat.project case final project?)
      '--new-chat-project=${project.value}'
    else if (newChat.folder != noProjectFolder)
      '--new-chat-folder=${newChat.folder}',
    if (newChat.draft case final draft?) '--new-chat-draft=$draft',
  ],
  ..._panelArgs(
    panel,
    holder: chat,
    places: places,
    spots: spots,
    doors: doors,
    doorSpots: doorSpots,
    named: named,
    namedSpots: namedSpots,
    terminals: terminals,
    trail: trail,
  ),
  if (list != null) ...[
    '--list-row=${list.chat.value}',
    '--list-under=${list.under}',
  ],
  if (project != null) ...[
    '--project=${project.value}',
    if (page != null) '--project-page=${page.name}',
    if (code == CodeShows.files) ...[
      '--project-files',
      if (files != null)
        ..._filesArgs(
          files,
          spot: fileSpot,
          of: 'project',
          flag: (name, [value]) => value == null ? '--$name' : '--$name=$value',
        ),
    ],
  ],
  for (final MapEntry(key: of, value: panel) in other.entries)
    if (of is! ChatId || of != chat)
      ..._panelArgs(
        panel,
        holder: of,
        of: of,
        places: places,
        spots: spots,
        doors: doors,
        doorSpots: doorSpots,
        named: named,
        namedSpots: namedSpots,
        terminals: terminals,
        trail: trail,
      ),
];

/// [place]'s flags, as Reopen hands a Files over (A278), each named [of]
/// and what it holds, as [flag] writes it: the worktree picked, the chat
/// whose worktree it reads, the file open, the tree's folders open, and the
/// line in front of you, and where the file stands, as [spot] has it (L630);
/// none for what it doesn't hold.
List<String> _filesArgs(
  FilesPlace place, {
  required FilesSpot? spot,
  required String of,
  required String Function(String name, [Object? value]) flag,
}) => [
  if (place.worktree case final worktree?) flag('$of-worktree', worktree),
  if (place.worksIn case final chat?) flag('$of-works-in', chat.value),
  if (place.file case final file?) flag('$of-file', file),
  // A folder's path can hold any character, a comma too.
  if (place.open.isNotEmpty)
    flag('$of-folders', jsonEncode([...place.open]..sort())),
  if (place.line case final line?) flag('$of-line', line),
  if (spot != null) flag('$of-stands', jsonEncode(spot)),
];

/// Where a Files stands as [named] names it with the flags of [of]
/// ([_filesArgs]); null while they name nothing of it. What this build
/// can't read of them it opens without.
FilesPlace? _filesIn(Map<String, String> named, {required String of}) {
  String? text(String name) => switch (named['$of-$name']) {
    final text? when text.isNotEmpty => text,
    _ => null,
  };
  final worktree = text('worktree');
  final worksIn = int.tryParse(text('works-in') ?? '');
  final file = text('file');
  final folders = _foldersIn(text('folders'));
  if (worktree == null && worksIn == null && file == null && folders.isEmpty) {
    return null;
  }
  return FilesPlace(
    worktree: worktree,
    worksIn: worksIn == null ? null : ChatId(worksIn),
    file: file,
    open: folders,
    line: file == null ? null : int.tryParse(text('line') ?? ''),
  );
}

/// Where the file open in the Files [named] names with the flags of [of]
/// stands ([_filesArgs]; L630); null for none.
FilesSpot? _filesSpotIn(Map<String, String> named, {required String of}) =>
    FilesSpot.handed(
      _jsonIn(named['$of-stands']),
      path: _filesIn(named, of: of)?.file,
    );

/// What the JSON [text] holds; null for none, or for one this build can't
/// read.
Object? _jsonIn(String? text) {
  if (text == null) return null;
  try {
    return jsonDecode(text);
  } on FormatException {
    return null;
  }
}

/// The folders [named] lists ([_filesArgs]); none for a list this build
/// can't read.
Set<String> _foldersIn(String? named) => switch (_jsonIn(named)) {
  final List<Object?> folders => {...folders.whereType<String>()},
  _ => const {},
};

/// How a flag names [owner], what a panel belongs to: a chat by its id, as
/// `12`, and a project's view by its project's id and the view, as
/// `3/code`, which a build that reads chats' alone passes over.
String _ownerKey(Object? owner) => switch (owner) {
  (final ProjectId project, final ProjectPage page) =>
    '${project.value}/${page.name}',
  _ => '${(owner as ChatId).value}',
};

/// What a flag's [key] names as the owner of a panel ([_ownerKey]): a chat,
/// or a project's view; null for a key this build can't read.
Object? _ownerNamed(String key) {
  if (int.tryParse(key) case final chat?) return ChatId(chat);
  final slash = key.indexOf('/');
  if (slash < 0) return null;
  return switch ((
    int.tryParse(key.substring(0, slash)),
    ProjectPage.values.asNameMap()[key.substring(slash + 1)],
  )) {
    (final project?, final page?) => (ProjectId(project), page),
    _ => null,
  };
}

/// [panel]'s flags, as Reopen hands it over, each named for [of], its
/// [holder], when it is another's than the open chat's, where each thing it
/// holds was opened from as [trail] has it, where you stand in the review
/// it holds as [places] and [spots] have it, where its Code door's Files
/// stand as [doors] and [doorSpots] have it (A278), the file a name opened
/// over them as [named] and [namedSpots] have it (A529), and the tab its
/// terminals show as [terminals] has it: none for one that holds nothing.
List<String> _panelArgs(
  SidePanel shown, {
  required Object? holder,
  Object? of,
  required Map<PageId, ReviewPlace> places,
  required Map<PageId, ReviewSpot> spots,
  required Map<ChatId, FilesPlace> doors,
  required Map<ChatId, FilesSpot> doorSpots,
  required Map<FilesOf, FilesPlace> named,
  required Map<FilesOf, FilesSpot> namedSpots,
  required Map<ChatId, String> terminals,
  required Map<Object?, PanelTrail> trail,
}) {
  // What a chat's Find stands over, never what you looked for (A550).
  final panel = shown.underFind;
  if (!panel.stands) return const [];
  // Of the files names opened, the one that shows is handed over alone, one
  // opened from another going back to what the panel belongs to (A529).
  final file = panel.code.named.lastOrNull;
  // So is what you opened of what a chat's agent runs (A766).
  final run = panel.background?.shown;
  String? key(Place place) => switch (place) {
    (PlaceKind.file, final FilesOf files) => files == file ? _fileKey : null,
    (PlaceKind.subagent, _) => place == run ? _runKey : null,
    _ => _placeKey(place),
  };
  final opened = {
    for (final thing in panel.things)
      ?key(thing):
          ?key(trail[holder]?[thing]?.from ?? areaOf(holder)) ??
          key(areaOf(holder)),
  };
  final at = of == null ? '' : '@${_ownerKey(of)}';
  String flag(String name, [Object? value]) =>
      value == null ? '--$name$at' : '--$name$at=$value';
  return [
    flag('panel', panel.kind.name),
    if (panel.expanded) flag('expanded'),
    if (panel.thread) flag('thread'),
    if (panel.decision case final decision?) ...[
      flag('decision', decision.value),
      if (panel.page != PanelPage.decision)
        flag('decision-shows', panel.page.name),
      if (panel.version case final version?) flag('decision-version', version),
      if (panel.seenAtOpen case final seen?) flag('decision-seen', seen),
    ],
    if (panel.agentPage case final page?) ...[
      flag('page', page.value),
      ...switch (panel.pageShows) {
        PageNoteShows(:final note) => [flag('page-note', note)],
        PageQuestionShows(:final question) => [
          flag('page-question', question.value),
        ],
        PageList() => const <String>[],
      },
      if (panel.pageThreads) flag('page-threads'),
      if (panel.spot case final spot?) ...[
        flag('page-at', spot.address),
        flag('page-y', spot.y),
        if (spot.listOpen) flag('page-list'),
      ],
    ],
    if (panel.pagesOf case final chat?) flag('pages-of', chat.value),
    if (panel.decisionsOf case final chat?) flag('decisions-of', chat.value),
    if (panel.threadsOf case final chat?) ...[
      flag('threads-of', chat.value),
      if (panel.threadShows case ThreadFocus(:final thread, :final panel)) ...[
        flag('threads-thread', thread.value),
        if (panel) flag('threads-panel'),
      ],
      // Whether they stand in their lane, or share the panel until the window
      // has room for it, over what it held (A713).
      if (panel.lane case ThreadsLane(:final waits, :final expanded)) ...[
        flag('threads-lane', waits ? 'waits' : 'open'),
        if (expanded) flag('threads-lane-expanded'),
      ],
      if (panel.over case final kind?) flag('threads-over', kind.name),
    ],
    if (panel.webPage case final url?) ...[
      flag('web', url),
      if (panel.webFrom case final chat?) flag('web-from', chat.value),
    ],
    // A chat's terminals of yours (A257), and the tab that shows.
    if (panel.terminalsOf case final chat?) ...[
      flag('terminals-of', chat.value),
      if (terminals[chat] case final address?) flag('terminal', address),
    ],
    // What a chat's agent runs in the background (A765), and which of its
    // commands stand unfolded there (A810).
    if (panel.background case BackgroundHeld(
      :final of,
      :final opened,
      :final unfolded,
    )) ...[
      flag('background-of', of.value),
      if (opened.lastOrNull case final id?) flag('background-subagent', id),
      if (unfolded != null) flag('background-unfolded', jsonEncode(unfolded)),
    ],
    // A chat's routines, and the one opened, by its name (A477).
    if (panel.routines case (:final of, :final name)) ...[
      flag('routines-of', of.value),
      if (name != null) flag('routine', name),
    ],
    // The issue it holds, its repository, and which of its threads (A752).
    if (panel.issue case final issue?) ...[
      flag('issue', '${issue.project.value}/${issue.number}'),
      if (issue.repository case final repository?) flag('issue-of', repository),
      ...switch (issue.shows) {
        PageNoteShows(:final note) => [flag('issue-note', note)],
        _ => const <String>[],
      },
      if (issue.threads) flag('issue-threads'),
    ],
    // What Code holds (A156): the chat's code, its files, and its review,
    // with what shows beside it; not one on its way, which the window
    // that asked for it answers.
    if (panel.code.of case final chat?) flag('code-of', chat.value),
    if (panel.code.shows == CodeShows.files) flag('code-files'),
    // Where the chat's Files stand (A278).
    if (panel.code case CodeHeld(shows: CodeShows.files, of: final chat?))
      if (doors[chat] case final place?)
        ..._filesArgs(place, spot: doorSpots[chat], of: 'code', flag: flag),
    // The file a name opened over it (A529), and the chat it's beside.
    if (file case final files?)
      if (named[files] case final place?) ...[
        flag('named-of', files.chat!.value),
        flag('named-project', files.project.value),
        ..._filesArgs(place, spot: namedSpots[files], of: 'named', flag: flag),
      ],
    // The chat whose Code door gave its review the window in the project's
    // Code, where Collapse docks it again (A255).
    if (panel.code.from case final chat?) flag('code-from', chat.value),
    if (panel.code.review case final review?) ...[
      flag('review', review.value),
      // The PR whose row it opened from, which its list marks (A659).
      if (panel.code.pull case final pull?) flag('review-pull', pull),
      if (panel.code.pullOf case final of?) flag('review-pull-of', of.value),
      ...switch (panel.code.reviewShows) {
        PageNoteShows(:final note) => [flag('review-note', note)],
        _ => const <String>[],
      },
      if (panel.code.reviewThreads) flag('review-threads'),
      // Where you stand in it (A251): the list's key, what its code shows,
      // a file, a commit or a lens, what a lens on the bar took the place
      // of, and the unit a team's is narrowed to (A297).
      if (places[review] case final place?) ...[
        if (place.key case final key?) flag('review-key', key.name),
        if (place.shows ?? spots[review]?.shows ?? place.left
            case final shows?) ...[
          flag('review-shows', _named(shows)),
          if (place.shows == null) flag('review-unpicked'),
        ],
        if (place.before case final before?)
          flag('review-before', _named(before)),
        if (place.scope case final unit?) flag('review-scope', unit),
      ],
      // And where its code stands (L630), what it shows named above, whether
      // you picked it or it opened on it, as `review-unpicked` says (A636).
      if (spots[review] case final spot?)
        flag('review-stands', jsonEncode(spot)),
    ],
    if (opened.isNotEmpty) flag(_openedFrom, jsonEncode(opened)),
  ];
}

/// [shows] as its flag names it: its kind, then, for one of a file, a
/// commit or a unit, after a colon, which.
String _named(ReviewShows shows) => switch (shows) {
  ReviewFileShows(:final path) => 'file:$path',
  ReviewCommitShows(:final commit) => 'commit:$commit',
  ReviewUnitShows(:final unit) => 'unit:$unit',
  ReviewSinceShows() => 'since',
  ReviewLandedShows() => 'landed',
  ReviewAllShows() => 'all',
  ReviewHistoryShows(commit: null) => 'history',
  ReviewHistoryShows(:final commit?) => 'history:$commit',
  ReviewConversationShows() => 'conversation',
  ReviewChecksShows(check: null) => 'checks',
  ReviewChecksShows(:final check?) => 'checks:$check',
  ReviewTestsShows() => 'tests',
};

/// What a review's code shows as [named] names it ([_named]); null for
/// none, or a name this build can't read.
ReviewShows? _shownIn(String? named) {
  if (named == null) return null;
  final colon = named.indexOf(':');
  final kind = colon < 0 ? named : named.substring(0, colon);
  final which = colon < 0 ? null : named.substring(colon + 1);
  return switch ((kind, which)) {
    ('file', final path?) when path.isNotEmpty => ReviewFileShows(path),
    ('commit', final commit?) when commit.isNotEmpty => ReviewCommitShows(
      commit,
    ),
    ('unit', final unit?) when unit.isNotEmpty => ReviewUnitShows(unit),
    ('since', null) => const ReviewSinceShows(),
    ('landed', null) => const ReviewLandedShows(),
    ('all', null) => const ReviewAllShows(),
    ('history', null) => const ReviewHistoryShows(),
    ('history', final commit?) when commit.isNotEmpty => ReviewHistoryShows(
      commit: commit,
    ),
    ('conversation', null) => const ReviewConversationShows(),
    ('checks', null) => const ReviewChecksShows(),
    ('checks', final check?) when check.isNotEmpty => ReviewChecksShows(
      check: check,
    ),
    ('tests', null) => const ReviewTestsShows(),
    _ => null,
  };
}

/// The view a window started with [args] opens to, as Reopen handed it or
/// the last window kept it ([reopenArgs]): its chat, and whether it was
/// archived already, or the new chat it had open, by where it starts
/// (L633); the rail's view, with the project open in
/// Projects and the view of it the chat area shows, and what that
/// project's Code shows (A255); each side panel, open, by what it belongs
/// to: the open chat's, or none's while none is open, each other chat's,
/// and the project's view's; and where you stand in each review they hold,
/// by its page (A251), and where its code stands (L630); the tab each chat's terminals they hold show, by its
/// chat (A257); where each Files that shows stands, Code's by its project
/// and a Code door's by its chat (A278), and the file open there (L630);
/// where each thing they hold was opened from (A520, A522); and where the
/// chats' list stands (L641). What [args] don't
/// name, or name as this build can't read, it opens without.
({
  ChatId? chat,
  bool archived,
  NewChatPlace? newChat,
  RailState rail,
  Map<ProjectId, CodeShows> code,
  FilesHanded files,
  Map<Object?, SidePanel> panels,
  Map<PageId, ReviewPlace> places,
  Map<PageId, ReviewSpot> spots,
  FilesSpots fileSpots,
  Map<ChatId, String> terminals,
  Map<Object?, PanelTrail> trail,
  ChatsStand? list,
})
startViewOf(List<String> args) {
  final named = <String, String>{};
  final others = <Object?, Map<String, String>>{};
  for (final arg in args) {
    if (!arg.startsWith('--')) continue;
    final equals = arg.indexOf('=');
    final name = arg.substring(2, equals < 0 ? null : equals);
    final value = equals < 0 ? '' : arg.substring(equals + 1);
    final at = name.indexOf('@');
    if (at < 0) {
      named[name] = value;
    } else if (_ownerNamed(name.substring(at + 1)) case final owner?) {
      (others[owner] ??= {})[name.substring(0, at)] = value;
    }
  }
  final chat = switch (int.tryParse(named['chat'] ?? '')) {
    final id? => ChatId(id),
    null => null,
  };
  final project = switch (int.tryParse(named['project'] ?? '')) {
    final id? => ProjectId(id),
    null => null,
  };
  // A window before A521 held the decision on the phone's frame apart from
  // the panels, over what the chat area showed: it's that one's.
  if (int.tryParse(named['decision-screen'] ?? '') case final decision?) {
    final version = int.tryParse(named['decision-screen-version'] ?? '');
    final page = ProjectPage.values.asNameMap()[named['project-page']];
    final flags = project == null || page == null
        ? named
        : others[(project, page)] ??= {};
    flags
      ..['panel'] = PanelKind.decisions.name
      ..['decision'] = '$decision'
      ..['decision-shows'] =
          (version != null
                  ? PanelPage.version
                  : named.containsKey('decision-screen-history')
                  ? PanelPage.history
                  : PanelPage.decision)
              .name
      ..['decision-version'] = '${version ?? ''}';
  }
  final handed = [
    for (final MapEntry(key: other, value: flags) in others.entries)
      if (other is! ChatId || other != chat)
        (owner: other, flags: flags, panel: _panelIn(flags)),
    (owner: chat, flags: named, panel: _panelIn(named)),
  ];
  return (
    chat: chat,
    archived: named.containsKey('chat-archived'),
    list: switch ((
      int.tryParse(named['list-row'] ?? ''),
      double.tryParse(named['list-under'] ?? '0'),
    )) {
      (final row?, final under?) when under.isFinite => (
        chat: ChatId(row),
        under: under,
      ),
      _ => null,
    },
    newChat: chat == null && named.containsKey('new-chat')
        ? (
            project: switch (int.tryParse(named['new-chat-project'] ?? '')) {
              final id? => ProjectId(id),
              null => null,
            },
            folder: named['new-chat-folder'] ?? noProjectFolder,
            draft: named['new-chat-draft'],
          )
        : null,
    rail: project == null
        ? const RailState()
        : RailState(
            view: RailView.projects,
            project: project,
            page: ProjectPage.values.asNameMap()[named['project-page']],
          ),
    code: {
      if (project != null && named.containsKey('project-files'))
        project: CodeShows.files,
    },
    files: (
      code: {
        if (project != null && named.containsKey('project-files'))
          project: ?_filesIn(named, of: 'project'),
      },
      doors: {
        for (final (owner: _, :flags, :panel) in handed)
          if (panel?.code case CodeHeld(
            shows: CodeShows.files,
            of: final chat?,
          ))
            chat: ?_filesIn(flags, of: 'code'),
      },
      named: {
        for (final (owner: _, :flags, :panel) in handed)
          ?panel?.code.named.lastOrNull: ?_filesIn(flags, of: 'named'),
      },
    ),
    panels: <Object?, SidePanel>{
      for (final (:owner, flags: _, :panel) in handed) owner: ?panel,
    },
    places: {
      for (final (owner: _, :flags, :panel) in handed)
        ...?_placeIn(flags, panel?.code.review),
    },
    spots: {
      for (final (owner: _, :flags, :panel) in handed)
        ?panel?.code.review: ?ReviewSpot.handed(
          _jsonIn(flags['review-stands']),
          shows: _shownIn(flags['review-shows']),
        ),
    },
    fileSpots: (
      code: {
        if (project != null && named.containsKey('project-files'))
          project: ?_filesSpotIn(named, of: 'project'),
      },
      doors: {
        for (final (owner: _, :flags, :panel) in handed)
          if (panel?.code case CodeHeld(
            shows: CodeShows.files,
            of: final chat?,
          ))
            chat: ?_filesSpotIn(flags, of: 'code'),
      },
      named: {
        for (final (owner: _, :flags, :panel) in handed)
          ?panel?.code.named.lastOrNull: ?_filesSpotIn(flags, of: 'named'),
      },
    ),
    terminals: {
      for (final (owner: _, :flags, :panel) in handed)
        if ((panel?.terminalsOf, flags['terminal']) case (
          final chat?,
          final address?,
        ) when address.isNotEmpty)
          chat: address,
    },
    trail: {
      for (final (:owner, :flags, :panel) in handed)
        if (panel != null) owner: _trailIn(flags, panel),
    },
  );
}

/// Where each thing [panel] holds was opened from, as its flags [named] hand
/// it over ([_openedFrom]). A window before A522 handed the lists alone: a
/// decision and a page went back to theirs, a review to its chat's code, and
/// a routine to its chat's others.
PanelTrail _trailIn(Map<String, String> named, SidePanel panel) {
  if (_jsonIn(named[_openedFrom]) case final Map<String, Object?> handed) {
    Place? place(String key) => switch (key) {
      _fileKey => switch (panel.code.named.lastOrNull) {
        final file? => (PlaceKind.file, file),
        null => null,
      },
      _runKey => panel.background?.shown,
      _ => _placeNamed(key),
    };
    return {
      for (final MapEntry(:key, :value) in handed.entries)
        if ((place(key), place('$value')) case (
          final thing?,
          final from?,
        ) when panel.things.contains(thing))
          thing: Opened(from),
    };
  }
  final chats = {
    for (final list in [PlaceKind.pages, PlaceKind.decisions, PlaceKind.code])
      list: int.tryParse(named['${list.name}-of'] ?? ''),
    PlaceKind.routines: panel.routines?.of.value,
  };
  return {
    for (final thing in panel.things)
      if (switch (thing.$1) {
            PlaceKind.decision => PlaceKind.decisions,
            PlaceKind.routine => PlaceKind.routines,
            _ when thing == (PlaceKind.page, panel.code.review) =>
              PlaceKind.code,
            _ => PlaceKind.pages,
          }
          case final list)
        if (chats[list] case final chat?) thing: Opened((list, ChatId(chat))),
  };
}

/// The flag that hands over where each thing a panel holds was opened from
/// ([PanelTrail]), a place by a place, each as [_placeKey] names it.
const _openedFrom = 'opened-from';

/// How a flag names the file a name opened that a panel shows, the one it
/// hands over (A529).
const _fileKey = 'file/';

/// How a flag names the subagent's run that a panel shows opened, the one it
/// hands over (A766).
const _runKey = 'run/';

/// How a flag names [place]: its kind, then, after a slash, which one, as
/// `decisions/12`, `page/7` or `view/3/code`; null for one no window hands
/// over.
String? _placeKey(Place place) => switch (place) {
  (PlaceKind.view, final Object owner) => 'view/${_ownerKey(owner)}',
  (PlaceKind.issue, (final ProjectId project, final int number)) =>
    'issue/${project.value}/$number',
  (PlaceKind.routine, final String name) => 'routine/$name',
  (PlaceKind.site, null) => 'site/',
  (
    PlaceKind.chat ||
        PlaceKind.pages ||
        PlaceKind.decisions ||
        PlaceKind.threads ||
        PlaceKind.code ||
        PlaceKind.terminals ||
        PlaceKind.routines ||
        PlaceKind.background ||
        PlaceKind.page ||
        PlaceKind.site ||
        PlaceKind.decision,
    final int id,
  ) =>
    '${place.$1.name}/$id',
  _ => null,
};

/// The place [key] names ([_placeKey]); null for one this build can't read.
Place? _placeNamed(String key) {
  final slash = key.indexOf('/');
  if (slash < 0) return null;
  final kind = PlaceKind.values.asNameMap()[key.substring(0, slash)];
  final which = key.substring(slash + 1);
  final id = int.tryParse(which);
  return switch (kind) {
    PlaceKind.view => switch (_ownerNamed(which)) {
      final (ProjectId, ProjectPage) view => (PlaceKind.view, view),
      _ => null,
    },
    PlaceKind.issue => switch (_issueNamed(which)) {
      final issue? => (PlaceKind.issue, issue),
      null => null,
    },
    PlaceKind.routine => (PlaceKind.routine, which),
    PlaceKind.site when which.isEmpty => (PlaceKind.site, null),
    PlaceKind.page => id == null ? null : (PlaceKind.page, PageId(id)),
    PlaceKind.decision =>
      id == null ? null : (PlaceKind.decision, DecisionId(id)),
    PlaceKind.chat ||
    PlaceKind.pages ||
    PlaceKind.decisions ||
    PlaceKind.threads ||
    PlaceKind.code ||
    PlaceKind.terminals ||
    PlaceKind.routines ||
    PlaceKind.background ||
    PlaceKind.site => id == null ? null : (kind!, ChatId(id)),
    _ => null,
  };
}

/// The issue [named] names, by its project and its number, as `3/6021`;
/// null for none, or one this build can't read.
(ProjectId, int)? _issueNamed(String? named) =>
    switch ([for (final part in (named ?? '').split('/')) int.tryParse(part)]) {
      [final project?, final number?] => (ProjectId(project), number),
      _ => null,
    };

/// Where you stand in [review], the one a panel holds, as the flags
/// [named] hand it over, by its page; none without a review, or with
/// nothing picked in it.
Map<PageId, ReviewPlace>? _placeIn(Map<String, String> named, PageId? review) {
  final shows = _shownIn(named['review-shows']);
  final unpicked = named.containsKey('review-unpicked');
  final place = ReviewPlace(
    key: ReviewKey.values.asNameMap()[named['review-key']],
    shows: unpicked ? null : shows,
    left: unpicked ? shows : null,
    before: _shownIn(named['review-before']),
    scope: switch (named['review-scope']) {
      final unit? when unit.isNotEmpty => unit,
      _ => null,
    },
  );
  if (review == null || place == const ReviewPlace()) return null;
  return {review: place};
}

/// The side panel the flags [named] hand over; null for one that holds
/// nothing, or none.
SidePanel? _panelIn(Map<String, String> named) {
  int? number(String flag) => int.tryParse(named[flag] ?? '');
  // A build before the doors named Pages' kind by its tab, Artifacts.
  final kind = named['panel'] == 'artifacts'
      ? PanelKind.pages
      : PanelKind.values.asNameMap()[named['panel']];
  return switch (kind) {
    final kind? => _panelOf(named, kind, number),
    null => null,
  };
}

/// The side panel [named] hands over, its kind [kind] showing; null for
/// one that holds nothing.
SidePanel? _panelOf(
  Map<String, String> named,
  PanelKind kind,
  int? Function(String flag) number,
) {
  final decision = number('decision');
  final shows =
      PanelPage.values.asNameMap()[named['decision-shows']] ??
      PanelPage.decision;
  final version = number('decision-version');
  final page = number('page');
  final note = named['page-note'];
  final question = number('page-question');
  final pagesOf = number('pages-of');
  final decisionsOf = number('decisions-of');
  final threadsOf = number('threads-of');
  final thread = number('threads-thread');
  final web = webAddressOf(named['web']);
  final webFrom = number('web-from');
  final codeOf = number('code-of');
  final terminalsOf = number('terminals-of');
  final backgroundOf = number('background-of');
  final routinesOf = number('routines-of');
  final codeFrom = number('code-from');
  final namedOf = number('named-of');
  final namedIn = number('named-project');
  final review = number('review');
  final reviewNote = named['review-note'];
  final issueNote = named['issue-note'];
  final y = double.tryParse(named['page-y'] ?? '');
  final panel = SidePanel(
    decision: decision == null ? null : DecisionId(decision),
    expanded: named.containsKey('expanded'),
    thread: named.containsKey('thread'),
    seenAtOpen: number('decision-seen'),
    // A version shows only with its number.
    page: shows == PanelPage.version && version == null
        ? PanelPage.decision
        : shows,
    version: shows == PanelPage.version ? version : null,
    agentPage: page == null ? null : PageId(page),
    kind: kind,
    pageShows: switch ((note, question)) {
      (final note?, _) when note.isNotEmpty => PageNoteShows(note),
      (_, final question?) => PageQuestionShows(DecisionId(question)),
      _ => const PageList(),
    },
    pageThreads: page != null && named.containsKey('page-threads'),
    pagesOf: page != null || web != null || pagesOf == null
        ? null
        : ChatId(pagesOf),
    // The site on screen, beside the page of Ruddr's it holds, if one
    // (live.md, *Round 2: the head beside the page*).
    webPage: web,
    webFrom: web != null && webFrom != null ? ChatId(webFrom) : null,
    spot: page != null && named.containsKey('page-at')
        ? PageSpot(
            address: named['page-at']!,
            y: y != null && y.isFinite ? y : 0,
            listOpen: named.containsKey('page-list'),
          )
        : null,
    decisionsOf: decision != null || decisionsOf == null
        ? null
        : ChatId(decisionsOf),
    threadsOf: threadsOf == null ? null : ChatId(threadsOf),
    threadShows: threadsOf != null && thread != null
        ? ThreadFocus(
            ChatThreadId(thread),
            panel: named.containsKey('threads-panel'),
          )
        : const ThreadList(),
    lane: threadsOf == null
        ? null
        : switch (named['threads-lane']) {
            'open' || 'waits' => ThreadsLane(
              waits: named['threads-lane'] == 'waits',
              expanded: named.containsKey('threads-lane-expanded'),
            ),
            _ => null,
          },
    over: PanelKind.values.asNameMap()[named['threads-over']],
    code: CodeHeld(
      of: codeOf == null ? null : ChatId(codeOf),
      shows: named.containsKey('code-files') ? CodeShows.files : CodeShows.work,
      review: review == null ? null : PageId(review),
      pull: review == null ? null : number('review-pull'),
      pullOf: switch (number('review-pull-of')) {
        final of? when review != null => ProjectId(of),
        _ => null,
      },
      reviewShows: review != null && reviewNote != null && reviewNote.isNotEmpty
          ? PageNoteShows(reviewNote)
          : const PageList(),
      reviewThreads: review != null && named.containsKey('review-threads'),
      from: review == null || codeFrom == null ? null : ChatId(codeFrom),
      named: [
        if ((namedOf, namedIn, _filesIn(named, of: 'named')) case (
          final of?,
          final project?,
          FilesPlace(:final worktree?, file: final path?),
        ))
          FilesOf.named((
            project: ProjectId(project),
            worktree: worktree,
            path: path,
          ), chat: ChatId(of)),
      ],
    ),
    terminalsOf: terminalsOf == null ? null : ChatId(terminalsOf),
    background: backgroundOf == null
        ? null
        : switch ((
            BackgroundHeld(
              ChatId(backgroundOf),
              opened: [?named['background-subagent']],
              unfolded: switch (_jsonIn(named['background-unfolded'])) {
                final List<Object?> ids => [...ids.whereType<String>()],
                _ => null,
              },
            ),
            named['background-command'],
          )) {
            // An app from before A810 had a command on a page of its own.
            (final held, final id?) => held.bringing(id),
            (final held, null) when held.opened.isEmpty =>
              switch (held.unfolded?.lastOrNull) {
                final id? => held.bringing(id),
                null => held,
              },
            (final held, null) => held,
          },
    routines: routinesOf == null
        ? null
        : (of: ChatId(routinesOf), name: named['routine']),
    issue: switch (_issueNamed(named['issue'])) {
      (final project, final number) => IssueHeld.at(
        project,
        number,
        repository: named['issue-of'],
        shows: issueNote != null && issueNote.isNotEmpty
            ? PageNoteShows(issueNote)
            : const PageList(),
        threads: named.containsKey('issue-threads'),
      ),
      null => null,
    },
  );
  return panel.stands ? panel : null;
}

/// Reopen: it starts the installed app with the view as it stands
/// ([reopenArgs]), so that the new one opens to it, where this one is
/// (DesktopFrame), and ends this one once that one is up, or goes on where it
/// doesn't start (A665). It asks no more meanwhile. A closed Ruddr reopens
/// closed, by itself (goes_on_closed.dart).
final reopenProvider = NotifierProvider<Reopener, bool>(Reopener.new);

class Reopener extends Notifier<bool> {
  /// How long a new version has to say that it's up (A665).
  static const waits = Duration(seconds: 30);

  /// Whether it has started the installed app.
  @override
  bool build() => false;

  /// The build it doesn't take by itself: it didn't start, or was tried so,
  /// and waits for your Reopen, or for a newer one.
  String? _tried;

  /// Whether it takes [build] by itself, its window closed.
  bool takes(String build) => build != _tried;

  /// Starts the installed app in this one's place, and ends this one once that
  /// one says it's up. One that ends before, or says nothing for [waits], is
  /// ended, and this one stays as it was, and says so (A665). [closed], as
  /// Ruddr takes a new version by itself, it asks only while the window is
  /// closed still, as the system has it: one you opened meanwhile stays, for
  /// your Reopen (A664).
  Future<void> reopen({bool closed = false}) async {
    final install = ref.read(installProvider);
    final frame = ref.read(windowFrameProvider);
    if (state || install == null || frame == null) return;
    state = true;
    final build = ref.read(installedBuildProvider).value;
    final note = ref.read(closedNoteProvider);
    unawaited(note?.takeNotStartedDown());
    // Where the platform opens the new version itself, it finds the view in
    // the file every start reads (A490).
    final keeper = ref.read(viewKeeperProvider);
    final page = pageInPanel(ref.read);
    final args = await keeper.handOver(
      // A closed window's page is suspended, and answers nothing.
      spot: closed
          ? (page == null ? null : ref.read(pageSpotsProvider).here(page))
          : await _spotOf(page),
    );
    // Each chat's live pages are in their file for the next window, as they
    // stand (L105).
    await ref.read(livePagesProvider.notifier).kept();
    // What you've begun writing is the server's, or in this device's file,
    // for it to take up (A533). What you write or send from now on is there
    // too as this one ends, which the new one waits for ([KeptAtStart]).
    await ref.read(draftSyncProvider).putDown();
    // As its files have it now, whatever is installed over it meanwhile.
    final version = await _versionOf(install);
    if (closed && !await frame.closedNow()) return _stays(keeper);
    final before = _tried;
    if (closed) _tried = build;
    final _Went went;
    StartingApp? starting;
    try {
      starting = await install.start([
        if (ref.read(systemNotificationsProvider)
            case final HandsOverNotifications notifications)
          ...notifications.handedOver,
        ...args,
      ], closed: closed);
      went = starting == null
          ? _Went.notPutIn
          : await _wait(starting, frame, closed: closed);
    } catch (error, stack) {
      reportError(error, stack, 'while starting the installed app');
      starting?.end();
      _stays(keeper);
      // A platform that puts it in itself says why it didn't.
      if (error is PlatformException) return;
      _tried = build;
      return _sayNotStarted(version, frame, note);
    }
    switch (went) {
      case _Went.up:
        frame.quit();
      case _Went.notPutIn:
        _stays(keeper);
      case _Went.givenUp:
        starting!.end();
        _tried = before;
        _stays(keeper);
      case _Went.notUp:
        starting!.end();
        _tried = build;
        _stays(keeper);
        _sayNotStarted(version, frame, note);
    }
  }

  /// How [starting] goes, this one's window [closed] or open. It's given up
  /// once you open this one or close it meanwhile, which stays as you have it;
  /// and once you quit this one, it ends with it.
  Future<_Went> _wait(
    StartingApp starting,
    WindowFrame frame, {
    required bool closed,
  }) async {
    final went = Completer<_Went>();
    void goes(_Went how) {
      if (!went.isCompleted) went.complete(how);
    }

    void turned() {
      if (frame.closed.value != closed) goes(_Went.givenUp);
    }

    final late = Timer(waits, () => goes(_Went.notUp));
    final quitting = AppLifecycleListener(
      onExitRequested: () async {
        goes(_Went.givenUp);
        starting.end();
        return AppExitResponse.exit;
      },
    );
    frame.closed.addListener(turned);
    turned();
    unawaited(starting.ended.then((_) => goes(_Went.notUp)));
    unawaited(starting.up.then((_) => goes(_Went.up)));
    final how = await went.future;
    // The system has it, where the window's word of it is on its way.
    final opened = how == _Went.up && closed && !await frame.closedNow();
    late.cancel();
    frame.closed.removeListener(turned);
    quitting.dispose();
    return opened ? _Went.givenUp : how;
  }

  /// The version [install] has, by the changes it carries where only they say
  /// it; null where that's this one's too, or none.
  Future<String?> _versionOf(Install install) async {
    String? newest(List<Change> changes) =>
        newestVersion([for (final change in changes) ?change.version]);
    final own = newest(ref.read(changesAtStartProvider).own);
    final next = await install.version() ?? newest(await install.changes());
    return next == own ? null : next;
  }

  /// Says that [version] didn't start: in the window, or by the system's
  /// notification, [note], where it's closed.
  void _sayNotStarted(String? version, WindowFrame frame, ClosedNote? note) {
    if (frame.closed.value) {
      unawaited(note?.showNotStarted(version));
    } else if (ref.mounted) {
      ref
          .read(menuToastProvider.notifier)
          .show(NotStarted.title(version), line: NotStarted.line);
    }
  }

  /// This one goes on, for Reopen to try again.
  void _stays(ViewKeeper keeper) {
    keeper.stays();
    state = false;
  }

  /// Where [page] stands in the panel now, as its pane tells; none without
  /// a page, or when its pane can't tell, and the page opens at what the
  /// panel shows of it.
  Future<PageSpot?> _spotOf(PageId? page) async {
    if (page == null) return null;
    try {
      return await ref.read(pageSpotsProvider).of(page);
    } catch (error, stack) {
      reportError(error, stack, 'while reading where the page stands');
      return null;
    }
  }
}

/// How a new version went, once this one started it.
enum _Went {
  /// It says it's up.
  up,

  /// It ended before that, or said nothing in time.
  notUp,

  /// You opened this one's window, or closed it, as it started.
  givenUp,

  /// The platform that puts it in didn't.
  notPutIn,
}

/// What Ruddr says of a new version that didn't start (A665).
abstract final class NotStarted {
  /// Over its [line], with the [version] it tried, where that's known.
  static String title(String? version) => version == null
      ? "Ruddr's new version didn't start"
      : "Ruddr $version didn't start";

  static const line = 'This version goes on. Reopen tries again.';
}

/// Reopen in the window's bar, once another build is installed: golden, as
/// a primary button is (shell.md, Reopen is golden). Resting on it lists
/// what it brings, when the build installed carries changes the running one
/// doesn't (design page 13, 5), or names its version alone when those can't
/// be read: under it, its right edge on Reopen's.
class ReopenButton extends ConsumerWidget {
  const ReopenButton({super.key});

  static const label = 'Reopen';

  /// How wide it is drawn under [context].
  static double widthOf(BuildContext context) =>
      Button.widthOf(context, label, small: true);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final button = Button(
      label: label,
      look: ButtonLook.primary,
      small: true,
      onPressed: () => unawaited(ref.read(reopenProvider.notifier).reopen()),
    );
    final brings = ref.watch(reopenBringsProvider).value ?? const [];
    final version = ref.watch(reopenVersionProvider).value;
    if (brings.isEmpty && version == null) return button;
    return Popover(
      hover: true,
      toEnd: true,
      anchor: (context, toggle) => button,
      panel: (context, close) =>
          ReopenBrings(changes: brings, version: version),
    );
  }
}
