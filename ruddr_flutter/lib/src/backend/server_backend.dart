import 'dart:async';
import 'dart:convert' show base64Url;
import 'dart:math' show Random;
import 'dart:ui' show Color;

import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';
import 'package:ruddr_client/page_files.dart' show ByteRange, PagePart;
import 'package:ruddr_client/push_note.dart' show NoteKeyPair;
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_client/server_lacks.dart';

import '../model/star.dart';
import '../model/account.dart';
import '../model/agents.dart';
import '../model/awake.dart';
import '../model/asleep.dart';
import '../model/background_opened.dart';
import '../model/box_draft.dart';
import '../model/call.dart';
import '../model/change.dart';
import '../model/check_log.dart';
import '../model/chat.dart';
import '../model/chat_find.dart';
import '../model/chat_map.dart';
import '../model/chat_model.dart';
import '../model/chat_on.dart';
import '../model/chat_thread.dart';
import '../model/decision.dart';
import '../model/feedback.dart';
import '../model/files.dart';
import '../model/found.dart';
import '../model/issues.dart';
import '../model/links.dart';
import '../model/live_terminal.dart';
import '../model/routine.dart';
import '../model/machine.dart';
import '../model/named_file.dart';
import '../model/markdown_edits.dart';
import '../model/page.dart';
import '../model/pairing.dart';
import '../model/pause_all.dart';
import '../model/phone_pairing.dart';
import '../model/picture.dart';
import '../model/project.dart';
import '../model/project_kept.dart';
import '../model/project_numbers.dart';
import '../model/pull_request.dart';
import '../model/pull_standing.dart';
import '../model/quoted_words.dart';
import '../model/review.dart';
import '../model/review_arrival.dart';
import '../model/review_tests.dart';
import '../model/role.dart';
import '../model/scroll_stretch.dart';
import '../model/shortcuts.dart';
import '../model/state.dart';
import '../model/thread.dart';
import '../model/unposted.dart';
import '../model/work.dart';
import 'as_told.dart';
import 'backend.dart';
import 'device_pictures.dart';
import 'keyed_reads.dart';
import 'phone_copy.dart';
import 'phone_ways.dart';
import 'picture_ways.dart';
import 'reach.dart';
import 'reconnecting.dart';
import 'server_api.dart';
import 'token_keep.dart';
import 'wire.dart';

/// The backend over the app's server (SPEC §12.3): the rail's rows, each in
/// its project, each chat's thread, what you do in a chat, and the projects
/// and their notes, through [ServerApi]. Its streams open again after the
/// WebSocket drops, waiting longer after each try that brings nothing, and
/// start over from the server's snapshot and `resync`, after which a chat
/// reads its newest page again (SPEC §12.4).
final class ServerBackend implements Backend {
  ServerBackend(
    this._api, {
    this.wait = backoff,
    Clock? clock,
    DevicePictures? pictures,
    this._copy,
    KeptCopy? kept,
  }) : _clock = clock ?? const Clock() {
    _pictures = PictureWays(_api, reach, pictures ?? DevicePictures());
    if (_copy != null) {
      _asTold = AsTold(lists: kept?.lists ?? const ListsAsTold());
    }
    if (kept != null) _startsFrom(kept);
  }

  /// The backend over the server at [uri].
  ServerBackend.at(Uri uri) : this(ClientApi.at(uri));

  /// The backend of a phone that launched holding no token (A387), which
  /// runs no paired runtime: it reaches nothing outside the phone. Its
  /// calls and streams are held for good, at an address no network names
  /// ([PhoneWays.nowhere]); it stands unpaired, and names the PC [kept],
  /// read on the phone alone, on Pair with your PC.
  factory ServerBackend.unpaired({PairedPc? kept}) {
    final backend = ServerBackend(ClientApi.at(PhoneWays.nowhere));
    backend._api.paired = false;
    backend._phone = true;
    backend._kept = ValueNotifier(kept);
    backend.pairing.value = AppPairing.unpaired;
    return backend;
  }

  final ServerApi _api;

  /// Where the phone keeps your chats as you last saw them (A619): none on
  /// a computer.
  final PhoneCopy? _copy;

  /// What the server last told, as the phone keeps it: none where it keeps
  /// none.
  AsTold? _asTold;

  /// The chats kept, for the first stream of their models to tell again
  /// before the server's own.
  Stream<ChatAsTold> Function({int? Function()? opens})? _keptChats;

  /// The decisions kept that aren't open, for the first watch of them to
  /// tell with the others.
  Future<List<wire.Decision>> Function()? _keptPast;

  /// The chat Ruddr opens on, as its notification started it, which is read
  /// ahead of the others kept until you have one open.
  ChatId? opensOn;

  @override
  final ValueNotifier<Set<KeptList>> asKept = ValueNotifier(const {});

  @override
  Machine? machineKept;

  @override
  Map<DecisionId, DecisionView> decisionsKept = const {};

  /// Whether [_agents] are as the phone kept them, the server not read yet.
  var _agentsKept = false;

  /// Starts from [kept], what this phone kept as Ruddr was last behind:
  /// each list is told as it was, until the server tells it.
  void _startsFrom(KeptCopy kept) {
    final lists = kept.lists;
    _keptChats = kept.chats;
    _keptPast = kept.past;
    if (lists.projects case final projects?) {
      _projects = _listed = List.unmodifiable([
        for (final view in projects.values) projectOfView(view),
      ]);
      _projectsRead = true;
    }
    if (lists.agents case final agents?) {
      _agents = agentsOf(agents);
      _agentsKept = true;
    }
    if (lists.machine case final machine?) machineKept = machineOf(machine);
    decisionsKept = {
      for (final MapEntry(key: id, value: events) in lists.opened.entries)
        DecisionId(id): ?events.fold<DecisionView?>(null, _viewAfter),
    };
    asKept.value = {
      if (lists.rows != null) KeptList.chats,
      if (lists.projects != null) KeptList.projects,
      if (lists.decisions != null) KeptList.decisions,
      if (lists.pages != null) KeptList.pages,
      if (lists.machine != null) KeptList.machine,
    };
  }

  /// The server told [list] anew, as [now] has it: what the phone keeps from
  /// here on, and no more as it was kept.
  void _tells(KeptList? list, ListsAsTold Function(ListsAsTold lists) now) {
    if (_asTold case final told?) told.tells(now(told.lists));
    if (asKept.value.contains(list)) {
      asKept.value = asKept.value.difference({list});
    }
  }

  /// Keeps on this phone what the server told since it last did, as Ruddr
  /// goes behind (A619): what comes after it, the server tells again.
  void keepCopy() {
    final (told, copy, token) = (_asTold, _copy, _token);
    if (told == null || copy == null || token == null || _ended) return;
    final decisions = told.lists.decisions;
    final settled = {
      for (final id in told.lists.opened.keys)
        if (decisions?[id] case final row when row == null || !isOpen(row)) id,
    };
    if (settled.isNotEmpty) {
      told.tells(
        told.lists.copyWith(
          opened: {
            for (final MapEntry(:key, :value) in told.lists.opened.entries)
              if (!settled.contains(key)) key: value,
          },
        ),
      );
    }
    copy.keep(
      told,
      token: token,
      // As you saw them here, which the server may not have said yet.
      rows: {
        for (final MapEntry(:key, :value) in {...?told.lists.rows}.entries)
          key: _seenIn(value),
      },
    );
  }

  /// How long it waits before it opens a dropped stream again.
  final Duration Function(int attempt) wait;

  /// This device's clock, which tells when you saw a chat here ([seeChat]).
  final Clock _clock;

  /// When this device last told the server you saw each chat, by id, or the
  /// latest news it said you saw there ([seeChat]; L223, S830): a chat's row
  /// takes it as the call goes, so that leaving a
  /// chat never reads the seenAt from when you opened it until the
  /// server's echo comes. The later of it and the seenAt the server's row
  /// says stands, as one from another device, or the echo itself.
  final _seenHere = <int, DateTime>{};

  /// Tells the rail's rows which chat you just saw here.
  final _seenChanged = StreamController<int>.broadcast(sync: true);

  @override
  late final reach = reachOf(_api);

  /// The reach of [api]'s server, as its streams will tell it.
  static Reach reachOf(ServerApi api) {
    final reach = Reach(
      asks: api.answers,
      cuts: api.cutStreams,
      leaves: api.leaveConnections,
      returns: api.endCallsLeft,
    );
    api.opening.addListener(reach.opens);
    return reach;
  }

  /// Your pictures' way up and down: this device keeps none past this run
  /// but where it's given where to.
  late final PictureWays _pictures;

  /// The rows as the server last listed them, by chat: what each chat's
  /// agent is, for what you do in it.
  final _rows = <int, wire.ChatListRow>{};

  /// The agents launched here whose chats the rows don't list yet, by chat:
  /// a message that waited for a launch goes to its agent before the rail's
  /// event comes.
  final _launched = <int, String>{};

  /// What each chat's agent's screen showed when its chat's stream last sent
  /// it: Claude's own dialog, or a block no Allow? answers (SPEC §10).
  final _screens = <int, String>{};

  /// Tells the rail's rows that a screen changed.
  final _screensChanged = StreamController<int>.broadcast(sync: true);

  /// The projects as the app shows them, in the order they were made: as
  /// the server last listed them ([_listed]), each as its stream last told
  /// it when it did ([_told]), with the newer count of its notes, the
  /// listing's or the stream's ([_listedAt]).
  var _projects = const <Project>[];

  /// The projects as the server last listed them, each with its notes'
  /// count.
  var _listed = const <Project>[];

  /// How many times the stream had told as the last listing was asked: a
  /// project it told after that has its notes' count newer than the
  /// listing's, as a move's is (S501).
  var _listedAt = 0;

  /// How many times the projects' stream had told as its last snapshot came;
  /// 0 before the first.
  var _snapshotAt = 0;

  /// The projects as `projects.watch` last told them, by id, in the order
  /// they were made: its snapshot, then each one made and each colour
  /// picked, here or on another device (S106). What it tells of a project
  /// wins over a listing, which may have been asked for before it.
  var _told = <int, Project>{};

  /// How many times the projects' stream has told of them, and the last
  /// time it told of each, by id: a call's answer that the stream has told
  /// news of its project since the call was asked leaves it as the stream
  /// told it, newer than the answer.
  var _tellings = 0;
  final _toldAt = <int, int>{};

  /// The last time the stream told of each project as not renaming, by id:
  /// a rename's answer is newer than what the stream told while it moved,
  /// and older than what it told once the project no longer renames (S129).
  final _settledAt = <int, int>{};

  /// How many of the rail's rows' and the projects' watches follow the
  /// projects' stream, which runs while one does.
  var _following = 0;
  StreamSubscription<wire.ProjectEvent>? _projectEvents;

  /// Whether the projects were listed once, or failed to be: the rail's
  /// rows wait for that, so that no avatar shows in colours it then loses.
  var _projectsRead = false;

  /// Each agent as the server's registry describes it, once read (A147):
  /// the chat list waits for it too, as a chat's stop reads what its agent
  /// can do, and no agent shows by a name it then loses. Null until then.
  /// It stands until a read after the server was back ([_agentsHeard])
  /// replaces it.
  Agents? _agents;

  /// How many times the server was heard again ([Reach.heardAgain]) when
  /// [_agents] was read: a server back since may describe them anew, as
  /// from its update's restart (S383).
  var _agentsHeard = 0;

  /// [_agents] while they're of the server as last heard again; null where
  /// they're to read, or to read again, or are as the phone kept them.
  Agents? get _agentsNow =>
      !_agentsKept && _agentsHeard == reach.heardAgain.value ? _agents : null;

  /// Whether the server tells its agents ahead of the chat list's rows
  /// (A621), as the list's stream says each time it opens by what it tells
  /// first: not done until it does, and null while no list follows it.
  Completer<bool>? _agentsWithList;

  /// What the list's stream said of that the last time it said it; null
  /// until it first did in this run.
  bool? _listTellsAgents;

  /// The registry's read under way: asked again after one that failed.
  Future<List<wire.AgentDescriptor>>? _readingAgents;

  /// Tells the chat list that the agents were read.
  final _agentsRead = StreamController<void>.broadcast(sync: true);

  /// The listing of the projects under way, and whether another follows it,
  /// as one asked for while it ran.
  Future<void>? _listing;
  var _listAgain = false;

  /// The projects rows named that a listing since didn't have: each is
  /// asked for once, until the server lists every chat again.
  final _unlisted = <int>{};

  /// Tells whoever follows the projects, the rail's rows too, that they
  /// changed.
  final _projectsChanged = StreamController<void>.broadcast(sync: true);

  @override
  Stream<List<Chat>> watchChats() => Stream.multi((listener) {
    // Each as the server told it, which the phone keeps, and as you saw it
    // here ([_seenIn]).
    final told = <int, wire.ChatListRow>{};
    final rows = <int, wire.ChatListRow>{};
    // Whether the agents come ahead of the rows, since its stream last
    // opened ([_agentsWithList]).
    var agentsFirst = _agentsWithList = Completer<bool>();
    void hears({required bool agents}) {
      if (agentsFirst.isCompleted) return;
      _listTellsAgents = agents;
      agentsFirst.complete(agents);
    }

    // It ended, having said nothing of them.
    void ends() {
      if (!agentsFirst.isCompleted) agentsFirst.complete(false);
    }

    var listed = false;
    // A snapshot waiting for the projects, which its listing tells.
    var relisted = false;
    // Each chat as it was made comes again while it is made from the same
    // row, screen and project, so that what draws a chat whose row didn't
    // change builds none of it anew (A131). A row told again as it was, as
    // the server's echo of what you saw, keeps it too, and one whose seenAt
    // alone moved makes it again with that alone ([Chat.withSeen]), drawn
    // as it was (A181).
    final made = <int, (wire.ChatListRow, String?, Project?, Chat)>{};
    Chat chatFor(wire.ChatListRow row) {
      final screen = _screens[row.chatId];
      final project = _projectOf(row.projectId);
      if (made[row.chatId] case (
        final from,
        final on,
        final into,
        final chat,
      ) when on == screen && identical(into, project)) {
        if (identical(from, row)) return chat;
        // One that lost its seenAt alone is made again.
        final seen = !_sameBesidesSeen(from, row)
            ? null
            : switch (row.seenAt) {
                final at? => chat.withSeen(at),
                null when chat.seenAt == null => chat,
                null => null,
              };
        if (seen != null) {
          made[row.chatId] = (row, screen, project, seen);
          return seen;
        }
      }
      final chat = chatOf(
        row,
        screen: screen,
        project: project,
        agents: _agents ?? Agents.none,
      );
      made[row.chatId] = (row, screen, project, chat);
      return chat;
    }

    void list({bool resync = false}) {
      if (!listed) return;
      if (_agents == null) {
        // Asked again with each change until it's read.
        unawaited(agents().then<void>((_) {}, onError: (Object _) {}));
      }
      if (!_projectsRead || _agents == null) {
        relisted |= resync;
        return;
      }
      final again = resync || relisted;
      relisted = false;
      listener.add(
        ChatListing([
          for (final row in rows.values) chatFor(row),
        ], resync: again),
      );
    }

    if (asKept.value.contains(KeptList.chats)) {
      for (final row in _asTold!.lists.rows!.values) {
        told[row.chatId] = row;
        rows[row.chatId] = _seenIn(row);
      }
      _rows
        ..clear()
        ..addAll(rows);
      listed = true;
      list();
    }
    final changes =
        _watched(() {
          if (agentsFirst.isCompleted) {
            agentsFirst = _agentsWithList = Completer();
          }
          return _api.watchList();
        }).listen(
          (event) {
            switch (event.kind) {
              case wire.ChatListEventKind.snapshot:
                hears(agents: false);
                if (_agentsKept) unawaited(agents());
                told
                  ..clear()
                  ..addAll({
                    for (final row in event.rows ?? const <wire.ChatListRow>[])
                      row.chatId: row,
                  });
                rows
                  ..clear()
                  ..addAll({
                    for (final row in told.values) row.chatId: _seenIn(row),
                  });
                made.removeWhere((chat, _) => !rows.containsKey(chat));
              case wire.ChatListEventKind.added ||
                  wire.ChatListEventKind.changed:
                final row = event.row;
                if (row == null) return;
                told[row.chatId] = row;
                rows[row.chatId] = _seenIn(row);
              case wire.ChatListEventKind.removed:
                told.remove(event.chatId);
                rows.remove(event.chatId);
                made.remove(event.chatId);
              // What each agent can do, as the stream opens (A621), or told anew
              // (S534): no chat's row moved.
              case wire.ChatListEventKind.agents:
                final described = event.agents;
                if (described == null) return;
                _describe(described, opens: !agentsFirst.isCompleted);
                hears(agents: true);
                return;
              case wire.ChatListEventKind.unknown:
                return;
            }
            _tells(KeptList.chats, (lists) => lists.copyWith(rows: {...told}));
            // One that draws as it did moves none of the list (A653).
            if (rows[event.row?.chatId] case final row?
                when listed && !relisted) {
              final had = made[row.chatId]?.$4;
              if (had != null && identical(chatFor(row), had)) {
                _rows[row.chatId] = row;
                return;
              }
            }
            _rows
              ..clear()
              ..addAll(rows);
            _launched.removeWhere((chat, _) => rows.containsKey(chat));
            // The server lists the projects again with every chat, as after a
            // dropped connection; a row in a project it hasn't listed, as a chat
            // started in a new folder, asks for them too.
            if (event.kind == wire.ChatListEventKind.snapshot) {
              _unlisted.clear();
              _listProjects();
            } else if (_unknownIn(rows.values)) {
              _listProjects();
            }
            listed = true;
            list(resync: event.kind == wire.ChatListEventKind.snapshot);
          },
          onError: listener.addError,
          onDone: ends,
        );
    // Its row reads what its agent's screen shows where that waits on you
    // alone, an agent's dialog or a stop: else none of the list moves (A653).
    final screens = _screensChanged.stream.listen((chat) {
      final (row, _, project, had) = made[chat] ?? (null, null, null, null);
      if (row == null || had == null) return;
      if (_showsScreen(had)) return list();
      made[chat] = (row, _screens[chat], project, had);
    });
    final projects = _projectsChanged.stream.listen((_) => list());
    final described = _agentsRead.stream.listen((_) => list());
    final seens = _seenChanged.stream.listen((chat) {
      final row = rows[chat];
      if (row == null) return;
      final seen = _seenIn(row);
      if (identical(seen, row)) return;
      rows[chat] = _rows[chat] = seen;
      list();
    });
    _follow();
    listener.onCancel = () async {
      if (identical(_agentsWithList, agentsFirst)) _agentsWithList = null;
      ends();
      await seens.cancel();
      await described.cancel();
      await projects.cancel();
      await screens.cancel();
      await changes.cancel();
      await _unfollow();
    };
  });

  @override
  Stream<List<Project>> watchProjects() => Stream.multi((listener) {
    List<Project>? told;
    void tell() {
      if (!_projectsRead || identical(told, _projects)) return;
      told = _projects;
      listener.add(_projects);
    }

    tell();
    final changes = _projectsChanged.stream.listen((_) => tell());
    if (!_projectsRead) _listProjects();
    _follow();
    listener.onCancel = () async {
      await changes.cancel();
      await _unfollow();
    };
  });

  /// Follows the projects' stream for one more watch, opening it for the
  /// first, and again after it drops. A server from before S106, which
  /// has none, leaves the projects to their listings.
  void _follow() {
    if (_following++ > 0) return;
    _projectEvents = _watched(
      _api.watchProjects,
    ).listen(_heard, onError: (Object _) {});
  }

  /// Stops following it for a watch, closing it after the last.
  Future<void> _unfollow() async {
    if (--_following > 0) return;
    final events = _projectEvents;
    _projectEvents = null;
    await events?.cancel();
  }

  /// Takes what the projects' stream tells: every project, or one as it is
  /// now.
  void _heard(wire.ProjectEvent event) {
    switch (event.kind) {
      case wire.ProjectEventKind.snapshot:
        // Every project there is: one it leaves out was deleted (S837).
        _tells(
          KeptList.projects,
          (lists) => lists.copyWith(
            projects: {
              for (final view in event.projects ?? const <wire.ProjectView>[])
                view.id: view,
            },
          ),
        );
        final telling = _snapshotAt = ++_tellings;
        _told = {
          for (final view in event.projects ?? const <wire.ProjectView>[])
            view.id: projectOfView(view),
        };
        for (final view in event.projects ?? const <wire.ProjectView>[]) {
          _toldAt[view.id] = telling;
          if (view.renaming == null) _settledAt[view.id] = telling;
        }
      case wire.ProjectEventKind.changed:
        final view = event.project;
        if (view == null) return;
        _tells(
          KeptList.projects,
          (lists) =>
              lists.copyWith(projects: {...?lists.projects, view.id: view}),
        );
        _told[view.id] = projectOfView(view);
        final telling = _toldAt[view.id] = ++_tellings;
        if (view.renaming == null) _settledAt[view.id] = telling;
      case wire.ProjectEventKind.unknown:
        return;
    }
    _show();
  }

  /// Shows the projects as the listing and the stream have them, and tells
  /// of them when they changed, or when they are first known.
  void _show() {
    final listed = {for (final project in _listed) project.id};
    // Its stream's snapshot is every project there is: one an older listing
    // has beside it was deleted since (S837).
    bool deleted(Project project) =>
        _snapshotAt > _listedAt && !_told.containsKey(project.id.value);
    final projects = List<Project>.unmodifiable([
      for (final project in _listed)
        if (!deleted(project))
          switch (_told[project.id.value]) {
            // Its notes' count, and when one last moved, as the newer of the
            // two tells them: a server from before A608 tells its stream
            // nothing of a save, a delete or a post, and they're listed again.
            final told? when (_toldAt[project.id.value] ?? 0) > _listedAt =>
              told,
            final told? => told.withNotesOf(project),
            null => project,
          },
      for (final project in _told.values)
        if (!listed.contains(project.id)) project,
    ]);
    if (_projectsRead && listEquals(projects, _projects)) return;
    _projects = projects;
    _projectsRead = true;
    _projectsChanged.add(null);
  }

  /// [view], as the server answered a call asked when the stream had told
  /// [asked] times, shown at once as its stream would tell it; unless the
  /// stream has told of its project since, which is newer. A rename's
  /// answer, [moved], gives way only to what it told once the project no
  /// longer renamed: its renaming, told while it moved, is older.
  Project _answered(
    wire.ProjectView view, {
    required int asked,
    bool moved = false,
  }) {
    final project = projectOfView(view);
    final since = moved ? _settledAt[view.id] : _toldAt[view.id];
    if ((since ?? 0) > asked) return project;
    _told[view.id] = project;
    _show();
    return project;
  }

  /// A folder the server refuses comes as [Refused], in its words, and
  /// one with no folder there, without [makeFolder], as [NoFolder]. Only a
  /// make of the folder names it on the wire, so a server from before
  /// takes every other New project as it did.
  @override
  Future<Project> makeProject(
    String folder, {
    required String name,
    required Color colour,
    bool makeFolder = false,
  }) async {
    final asked = _tellings;
    try {
      return _answered(
        await _api.makeProject(
          folder,
          name,
          color: hexOfColour(colour),
          makeFolder: makeFolder ? true : null,
        ),
        asked: asked,
      );
    } on RefusedByServer catch (refused) {
      if (makeFolder || refused.kind != wire.AgentErrorKind.notFound) rethrow;
      throw NoFolder(refused.reason);
    }
  }

  @override
  Future<Project> setProjectColour(ProjectId project, Color colour) async {
    final asked = _tellings;
    return _answered(
      await _api.setProjectColor(project.value, hexOfColour(colour)),
      asked: asked,
    );
  }

  /// A rename the server refuses, or one that fails, comes as [Refused], in
  /// its words. Its answer is the project once it moved, newer than its
  /// renaming as the stream told it meanwhile, and older than what the
  /// stream told once it no longer renamed ([_answered]).
  @override
  Future<Project> renameProject(ProjectId project, String name) async {
    final asked = _tellings;
    final moved = await _api.renameProject(project.value, name);
    return _answered(moved, asked: asked, moved: true);
  }

  /// Each of these the server refuses, as while a chat of the project is on
  /// its way, comes as [Refused], in its words. The projects' stream tells the
  /// project, and the chats' its chats.
  @override
  Future<void> archiveProject(ProjectId project) =>
      _api.archiveProject(project.value);

  @override
  Future<void> reopenProject(ProjectId project) =>
      _api.reopenProject(project.value);

  @override
  Future<ProjectDeletion> projectDeletion(ProjectId project) async {
    final counted = await _api.projectDeletion(project.value);
    return ProjectDeletion(
      chats: counted.chats,
      decisions: counted.decisions,
      pages: counted.pages,
      notes: counted.notes,
    );
  }

  @override
  Future<void> deleteProject(ProjectId project) =>
      _api.deleteProject(project.value);

  @override
  Future<FolderFit> folderFits(ProjectId project, String folder) async {
    final fit = await _api.folderFits(project.value, folder);
    return FolderFit(
      there: fit.there,
      asks: fit.asks,
      holds: fit.holds,
      refusal: fit.refusal,
    );
  }

  /// Its answer is the project as it ends, there.
  @override
  Future<Project> pointProjectAt(
    ProjectId project,
    String folder, {
    String? yes,
  }) async {
    final asked = _tellings;
    return _answered(
      await _api.pointProjectAt(project.value, folder, yes: yes),
      asked: asked,
    );
  }

  @override
  Future<List<ProjectFolder>> projectFolders() async => [
    for (final folder in await _api.projectFolders()) projectFolderOf(folder),
  ];

  @override
  Future<String> folderHere(String typed) => _api.folderHere(typed);

  @override
  Future<List<String>> completeFolder(String typed) =>
      _api.completeFolder(typed);

  /// The project [id] names, as the server last listed it, if it did.
  Project? _projectOf(int? id) =>
      id == null ? null : _projects.where((p) => p.id.value == id).firstOrNull;

  /// Whether any of [rows] names a project the server hasn't listed, and
  /// wasn't asked about yet; each such one is asked about from now on.
  bool _unknownIn(Iterable<wire.ChatListRow> rows) {
    var unknown = false;
    for (final row in rows) {
      final id = row.projectId;
      if (id == null || _projectOf(id) != null) continue;
      unknown |= _unlisted.add(id);
    }
    return unknown;
  }

  /// Lists the projects again, after the listing under way if there is one.
  void _listProjects() {
    if (_listing != null) {
      _listAgain = true;
      return;
    }
    _listing = _readProjects().whenComplete(() {
      _listing = null;
      if (_listAgain) {
        _listAgain = false;
        _listProjects();
      }
    });
  }

  /// Reads the projects, and tells of them when they changed, or when they
  /// are read for the first time. One that can't be read, as while the
  /// server can't be reached, leaves them as they were until the next
  /// listing.
  Future<void> _readProjects() async {
    final asked = _tellings;
    try {
      final views = await _api.projects();
      _tells(
        KeptList.projects,
        (lists) =>
            lists.copyWith(projects: {for (final view in views) view.id: view}),
      );
      _listed = List.unmodifiable([
        for (final view in views) projectOfView(view),
      ]);
      _listedAt = asked;
    } catch (_) {
      // Listed again with the next snapshot, or the next unknown project.
    }
    _show();
  }

  @override
  Future<List<Note>> notes(ProjectId project) async => [
    for (final view in await _api.notes(project.value)) noteOfView(view),
  ];

  @override
  Future<Note> setNoteTitle(
    String id,
    ProjectId project,
    String title, {
    DraftPlace? box,
    DraftTyped? typed,
  }) => _noteChanged(
    () => _api.setNoteTitle(
      id,
      project.value,
      title,
      box: _boxOf(box),
      typedAgo: typed?.ago,
      typedOver: typed?.over,
      write: wireDraftWriteOf(typed?.write),
    ),
  );

  @override
  Future<Note> setNoteWords(
    String id,
    ProjectId project,
    BoxDraft words, {
    DraftPlace? box,
    DraftTyped? typed,
  }) => _noteChanged(
    () => _api.setNoteWords(
      id,
      project.value,
      words.text,
      places: [
        for (final DraftImage(id: placement, :at) in words.images)
          wire.NotePlace(placement: placement, at: at ?? words.text.length),
      ],
      chips: wireChipsOf(words.chips) ?? const [],
      box: _boxOf(box),
      typedAgo: typed?.ago,
      typedOver: typed?.over,
      write: wireDraftWriteOf(typed?.write),
    ),
  );

  @override
  Future<Note> addNotePicture(
    String id,
    ProjectId project,
    String placement,
    YourImage image, {
    required String after,
    DraftPlace? box,
  }) => _noteChanged(
    () => _pictures.sent(
      [image],
      (images) => _api.addNotePicture(
        id,
        project.value,
        placement,
        images.single,
        after: after,
        box: _boxOf(box),
      ),
    ),
  );

  @override
  Future<Note> takeNotePicture(String id, String placement) =>
      _noteChanged(() => _api.takeNotePicture(id, placement));

  /// A note as [change] leaves it, which the projects' stream tells the counts
  /// of; the server's refusal as a note's ([_noteRefusal]).
  static Future<Note> _noteChanged(
    Future<wire.NoteView> Function() change,
  ) async {
    try {
      return noteOfView(await change());
    } on RefusedByServer catch (refused) {
      throw _noteRefusal(refused);
    }
  }

  /// [refused], a note's: that it's gone, or one that goes again but where
  /// what it holds is what the server doesn't take.
  static Refused _noteRefusal(RefusedByServer refused) =>
      switch (refused.kind) {
        wire.AgentErrorKind.gone => NoteGone(
          refused.reason,
          issue: refused.answer.issue != null,
        ),
        final kind => Refused(
          refused.reason,
          passes: kind != wire.AgentErrorKind.invalid,
        ),
      };

  /// Its images go with it, those the server keeps by their ids and the new
  /// ones' bytes, and come back each by the id it's kept as (L114). Only a
  /// server from before A608 is given a note whole, and its projects' stream
  /// tells no count after it: they're listed again.
  @override
  Future<Note> saveNote(Note note, {DraftPlace? box}) async {
    final Note saved;
    try {
      saved = noteOfView(
        await _pictures.sent(
          addedImagesOf(note),
          (images) =>
              _api.saveNote(viewOfNote(note), images: images, box: _boxOf(box)),
        ),
      );
    } on RefusedByServer catch (refused) {
      throw _noteRefusal(refused);
    }
    _listProjects();
    return saved.copyWith(images: keptImagesOf(note, saved.images));
  }

  /// The projects are listed again after it, as after a post ([postIssue]): the
  /// server tells its project's count, but one from before A608 doesn't, and
  /// neither's answer says which it is.
  @override
  Future<void> deleteNote(String id) async {
    await _api.deleteNote(id);
    _listProjects();
  }

  /// The projects follow from the server's stream, which tells both with
  /// their counts (S501); the server's refusal, as [Refused], in its words.
  @override
  Future<Note> moveNote(String id, ProjectId project) async {
    return noteOfView(await _api.moveNote(id, project.value));
  }

  @override
  Future<String> gitHubWords(ProjectId project, String words) =>
      _api.gitHubWords(project.value, words);

  @override
  Future<List<String>> homeFolders() => _api.homeFolders();

  /// The projects are listed again after it, the note gone from their counts, as
  /// after a delete ([deleteNote]); the server's refusal, as [Refused], in its
  /// words (S150).
  @override
  Future<PostedIssue> postIssue(
    String note, {
    required String title,
    required String body,
    String? sendId,
    bool holdsPictures = false,
  }) async {
    final posted = await _api.postIssue(
      note,
      title,
      body,
      sendId: sendId,
      holdsPictures: holdsPictures,
    );
    _listProjects();
    return PostedIssue(
      number: posted.number,
      url: Uri.parse(posted.url),
      noteStays: posted.noteStays ?? false,
    );
  }

  @override
  Future<ThreadPage> page(ChatId chat, {String? before}) async =>
      pageOf(await _api.page(chat.value, before: before));

  /// After a drop, the stream opens again with the list and every model
  /// whole, which take the place of those held (S154), but what the server
  /// says stands as held, by the marks [holds] gives (A460); a server from
  /// before S643 takes none, and tells every model whole. A kind the server
  /// adds later changes nothing. As it lists again, the server is told
  /// again the chat that shows ([seeChat]; S520), which a restarted server
  /// reads first.
  @override
  Stream<ChatModelChange> watchModels({
    LargestChatView? view,
    Map<ChatId, String> Function()? holds,
    ChatId? Function()? opens,
    ValueListenable<bool>? rests,
  }) {
    // Each chat's state as it last stood, which its changes fold into, and
    // what each chat's results answered their calls with, which a team
    // line the stream brings after them reads: kept through a drop, for a
    // chat the server says stands (A460).
    final states = <int, StateView>{};
    final answers = <int, Map<String, CliAnswer>>{};
    var opened = 0;
    final told = _asTold;
    List<ChatModelChange> changesOf(wire.ChatModelEvent event) =>
        _modelChangesOf(event, states: states, answers: answers);
    final live = _watched<ChatModelChange>(
      () {
        final again = opened++ > 0;
        return _api
            // It takes each record as its card reads it, and what moves of it
            // (S527; chat-open/p2 A): a record's own read brings the rest as
            // it opens.
            .watchModels(
              view == null ? null : wireChatViewOf(view),
              cards: true,
              holds: switch (holds?.call()) {
                final marks? => [
                  for (final MapEntry(key: chat, value: mark) in marks.entries)
                    wire.HeldChat(chatId: chat.value, mark: mark),
                ],
                null => null,
              },
              shows: (opens?.call() ?? opensOn)?.value,
            )
            .expand((event) {
              if (again && event.kind == wire.ChatModelEventKind.listed) {
                _tellShows();
              }
              told?.heard(event);
              final changes = changesOf(event);
              return switch ((event.chatId, event.mark)) {
                (final chat?, final mark?) => [
                  ChatMarked(
                    ChatId(chat),
                    mark.isEmpty ? null : mark,
                    changes: changes,
                  ),
                ],
                _ => changes,
              };
            });
      },
      dropped: () => const ChatModelsDropped(),
      rests: rests,
    );
    final kept = _keptChats;
    _keptChats = null;
    return kept == null
        ? live
        : _keptThenLive(
            kept,
            live,
            changesOf: changesOf,
            opens: () => (opens?.call() ?? opensOn)?.value,
          );
  }

  /// The chats [kept] on this phone, told as a stream that told them and
  /// then dropped, as while it was locked (S643), then [live], which names
  /// them by their marks as it opens, once all of them are in.
  Stream<ChatModelChange> _keptThenLive(
    Stream<ChatAsTold> Function({int? Function()? opens}) kept,
    Stream<ChatModelChange> live, {
    required List<ChatModelChange> Function(wire.ChatModelEvent event)
    changesOf,
    required int? Function() opens,
  }) async* {
    final told = _asTold!;
    yield ChatsListed(
      List.unmodifiable([for (final chat in told.lists.order) ChatId(chat)]),
      asKept: true,
    );
    try {
      await for (final chat in kept(opens: opens)) {
        told.chats[chat.chat] = chat;
        yield ChatMarked(
          ChatId(chat.chat),
          chat.mark,
          changes: [for (final event in chat.events) ...changesOf(event)],
        );
      }
    } on Object catch (error) {
      // What can't be read, the server brings.
      debugPrint("the chats this phone kept: $error");
    }
    yield const ChatModelsDropped();
    yield* live;
  }

  /// Tells the server again the chat that shows, if one does ([_shows]); a
  /// call that doesn't go is let go, as the window's.
  void _tellShows() {
    final shows = _shows;
    if (shows == null) return;
    unawaited(
      _api
          .seenChat(shows.chat, shows: true, upTo: shows.upTo?.toUtc())
          .then<void>(
            (_) {},
            onError: (Object error) =>
                debugPrint('chats.seen for ${shows.chat}: $error'),
          ),
    );
  }

  /// What [event] of the chats' models' stream changes, with each chat's
  /// [states] as they last stood and what its results [answers]ed.
  List<ChatModelChange> _modelChangesOf(
    wire.ChatModelEvent event, {
    required Map<int, StateView> states,
    required Map<int, Map<String, CliAnswer>> answers,
  }) {
    final chat = event.chatId;
    switch (event.kind) {
      case wire.ChatModelEventKind.listed:
        final listed = event.chatIds ?? const <int>[];
        states.removeWhere((chat, _) => !listed.contains(chat));
        answers.removeWhere((chat, _) => !listed.contains(chat));
        return [
          ChatsListed(List.unmodifiable([for (final id in listed) ChatId(id)])),
        ];
      case wire.ChatModelEventKind.model:
        final model = event.model;
        if (model == null) return const <ChatModelChange>[];
        final mapped = chatModelOf(model);
        final asHeld = modelPartsOf(event.asHeld);
        _screen(model.chatId, model.screenText, follows: mapped.follows);
        // Its state, unless it's the one held or on its way: the one held is
        // what later changes fold into, until a snapshot takes its place.
        if (mapped.state case final state?
            when !asHeld.contains(ModelPart.state) &&
                !mapped.follows.contains(ModelPart.state)) {
          states[model.chatId] = state;
        }
        answers[model.chatId] = {...mapped.turn.answers};
        return [
          ChatModelWhole(mapped, asHeld: asHeld),
          // What its turn holds of its threads (S94), which the chat leaves
          // out, goes to them.
          ?_threadsInTurn(model.chatId, model.turn, answers),
        ];
      // One that stands as the window holds it (A460), in its model's
      // place: what always comes of it, as it stands now.
      case wire.ChatModelEventKind.held when chat != null:
        final follows = modelPartsOf(event.follows);
        _screen(chat, event.screenText, follows: follows);
        return [
          ChatModelHeld(
            ChatId(chat),
            draft: switch (event.draft) {
              final draft? => draftOf(draft),
              null => null,
            },
            answered: answeredThreadsOf(event.answeredThreads),
            goal: chatGoalOf(event.goal),
            loop: chatLoopOf(event.loop),
            expiry: follows.contains(ModelPart.historyExpiry)
                ? null
                : HistoryExpiry(event.historyExpiresAt),
            caughtUp: event.caughtUp ?? true,
            follows: follows,
          ),
        ];
      case wire.ChatModelEventKind.gone when chat != null:
        states.remove(chat);
        answers.remove(chat);
        return [ChatModelGone(ChatId(chat))];
      case wire.ChatModelEventKind.items when chat != null:
        // The chat's threads' apart (S94), which the chat leaves out.
        final heard = answers.putIfAbsent(chat, () => {});
        final split = byThreadOf(event.items);
        final drawn = _heardOf(split.chat, heard);
        final threaded = _threadedOf(split.threads, heard);
        return [
          ChatThreadChanged(
            ChatId(chat),
            ThreadChange(
              items: drawn.items,
              threaded: threaded.items,
              answers: {...drawn.answers, ...threaded.answers},
              gone: event.removedIds ?? const [],
              pulled: event.pulledIds ?? const [],
            ),
            follows: modelPartsOf(event.follows),
          ),
        ];
      case wire.ChatModelEventKind.turn when chat != null:
        final turn = event.turn;
        if (turn == null) return const <ChatModelChange>[];
        final moved = chatTurnOf(turn);
        answers[chat] = {...moved.answers};
        return [
          ChatTurnMoved(
            ChatId(chat),
            moved,
            fillKey: turn.fillKey,
            follows: modelPartsOf(event.follows),
          ),
          ?_threadsInTurn(chat, turn, answers),
        ];
      case wire.ChatModelEventKind.decision when chat != null:
        return [
          if (event.decision case final decision?)
            if (chatDecisionOf(decision) case final held?)
              ChatDecisionChanged(ChatId(chat), held),
        ];
      case wire.ChatModelEventKind.page when chat != null:
        return [
          if (event.page case final page?)
            if (chatPageStateOf(page) case final held?)
              ChatPageChanged(
                ChatId(chat),
                held,
                follows: modelPartsOf(event.follows),
              ),
        ];
      // What moved of a record it holds as its card (S527).
      case wire.ChatModelEventKind.decisionMoved when chat != null:
        return [
          if (event.decisionMove case final move?)
            ChatDecisionMoved(ChatId(chat), decisionMoveOf(move)),
        ];
      case wire.ChatModelEventKind.pageMoved when chat != null:
        return [
          if (event.pageMove case final move?)
            ChatPageMoved(
              ChatId(chat),
              pageMoveOf(move),
              follows: modelPartsOf(event.follows),
            ),
        ];
      case wire.ChatModelEventKind.draft when chat != null:
        return [
          if (event.draft case final draft?)
            ChatThreadChanged(
              ChatId(chat),
              ThreadChange(draft: draftOf(draft)),
            ),
        ];
      case wire.ChatModelEventKind.map when chat != null:
        return [
          if (event.map case final map?)
            ChatThreadChanged(
              ChatId(chat),
              ThreadChange(
                map: ChatMapChange(first: map.first, map: chatMapOf(map)),
              ),
            ),
        ];
      case wire.ChatModelEventKind.historyExpiry when chat != null:
        return [
          ChatThreadChanged(
            ChatId(chat),
            ThreadChange(expiry: HistoryExpiry(event.historyExpiresAt)),
          ),
        ];
      case wire.ChatModelEventKind.state when chat != null:
        final change = event.stateChange;
        if (change == null) return const <ChatModelChange>[];
        final next = stateAfter(states[chat] ?? const StateView(), change);
        if (next == null) return const <ChatModelChange>[];
        states[chat] = next;
        return [ChatStateChanged(ChatId(chat), next)];
      case wire.ChatModelEventKind.threads when chat != null:
        return [
          ChatThreadsChanged(
            ChatId(chat),
            List.unmodifiable([
              for (final thread in event.threads ?? const <wire.ChatThread>[])
                chatThreadOf(thread),
            ]),
          ),
        ];
      // The threads where its agent answered you (S356), whole.
      case wire.ChatModelEventKind.answered when chat != null:
        return [
          ChatAnsweredChanged(
            ChatId(chat),
            answeredThreadsOf(event.answeredThreads),
          ),
        ];
      case wire.ChatModelEventKind.caughtUp when chat != null:
        return [
          if (event.caughtUp case final caughtUp?)
            ChatCaughtUp(ChatId(chat), caughtUp: caughtUp),
        ];
      // Its goal and its loop, as each stands now (S531).
      case wire.ChatModelEventKind.goal when chat != null:
        return [
          ChatGoalChanged(
            ChatId(chat),
            goal: chatGoalOf(event.goal),
            loop: chatLoopOf(event.loop),
          ),
        ];
      // Its screen's words go to the rail's rows, as the chat's stream's
      // did.
      case wire.ChatModelEventKind.screen when chat != null:
        _screen(chat, event.screenText);
        return const <ChatModelChange>[];
      // What of its model, or of a page of its history the app read, is
      // still on its way, as it shrinks (S511).
      case wire.ChatModelEventKind.follows when chat != null:
        return [
          ChatFollows(
            ChatId(chat),
            modelPartsOf(event.follows),
            before: event.before,
            fillKey: event.fillKey,
            answerKey: event.answerKey,
          ),
        ];
      default:
        return const <ChatModelChange>[];
    }
  }

  /// One the server refuses comes as [Refused], in its words.
  @override
  Future<ChatModel> model(ChatId chat) async {
    final model = await _api.model(chat.value);
    final mapped = chatModelOf(model);
    _screen(model.chatId, model.screenText, follows: mapped.follows);
    return mapped;
  }

  /// It passes on to the server what each read asks, by [pieces] or not
  /// (A433): a server before S598 sends 50 items whatever it's asked.
  @override
  Future<ChatHistory> history(
    ChatId chat,
    String before, {
    bool pieces = false,
  }) async =>
      chatHistoryOf(await _api.history(chat.value, before, pieces: pieces));

  /// One the server refuses comes as [Refused], in its words.
  @override
  Future<ChatHistory> fill(ChatId chat, String key) async {
    return chatHistoryOf(await _api.fill(chat.value, key));
  }

  /// One the server refuses comes as [Refused], in its words; one it can't
  /// draw, as of a kind the app doesn't know yet, fails it.
  @override
  Future<ThreadItem> item(ChatId chat, String wholeAt) =>
      _itemBy(() => _api.item(chat.value, wholeAt), 'item at $wholeAt');

  /// As [item] is.
  @override
  Future<ThreadItem> message(ChatId chat, String id) =>
      _itemBy(() => _api.message(chat.value, id), 'message $id');

  /// The item [ask] brings, [named] in what fails it.
  Future<ThreadItem> _itemBy(
    Future<wire.ChatItem> Function() ask,
    String named,
  ) async {
    final whole = await ask();
    return itemOf(whole) ?? (throw StateError('$named draws nothing'));
  }

  /// What [turn], [chat]'s turn as its model tells it whole, holds of the
  /// chat's threads, for them; null when it holds none.
  ChatThreadChanged? _threadsInTurn(
    int chat,
    wire.ChatTurn turn,
    Map<int, Map<String, CliAnswer>> answers,
  ) {
    final split = byThreadOf(turn.items);
    if (split.threads.isEmpty) return null;
    final threaded = _threadedOf(split.threads, answers[chat] ??= {});
    return ChatThreadChanged(
      ChatId(chat),
      ThreadChange(threaded: threaded.items, answers: threaded.answers),
    );
  }

  /// Each of the chat's threads' [items] as [_heardOf] draws them (S94),
  /// and what their results answered their calls with, which a call its
  /// thread holds takes as the chat's do.
  static ({
    Map<ChatThreadId, List<ThreadItem>> items,
    Map<String, CliAnswer> answers,
  })
  _threadedOf(
    Map<ChatThreadId, List<wire.ChatItem>> items,
    Map<String, CliAnswer> answers,
  ) {
    final threaded = <ChatThreadId, List<ThreadItem>>{};
    final answered = <String, CliAnswer>{};
    for (final MapEntry(key: thread, value: brought) in items.entries) {
      final drawn = _heardOf(brought, answers);
      threaded[thread] = drawn.items;
      answered.addAll(drawn.answers);
    }
    return (items: threaded, answers: answered);
  }

  /// [items] as the stream brings them, drawn as [drawnOf] draws them, each
  /// team line answered by [answers] too, the stream's earlier results,
  /// which those among [items] join.
  static ({List<ThreadItem> items, Map<String, CliAnswer> answers}) _heardOf(
    List<wire.ChatItem>? items,
    Map<String, CliAnswer> answers,
  ) {
    final drawn = drawnOf(items);
    answers.addAll(drawn.answers);
    return (
      items: [for (final item in drawn.items) answeredBy(item, answers)],
      answers: drawn.answers,
    );
  }

  /// Whether [chat], as its row reads, shows what its agent's screen does
  /// ([chatOf]).
  static bool _showsScreen(Chat chat) =>
      chat.stop != null ||
      chat.approvals.any((approval) => approval.kind == ApprovalKind.dialog);

  /// Keeps [text] as what [chat]'s agent's screen shows, or forgets it,
  /// unless it's on its way, as [follows] says (S511): the one held stands
  /// until its own change comes.
  void _screen(int chat, String? text, {Set<ModelPart> follows = const {}}) {
    if (follows.contains(ModelPart.screen) || _screens[chat] == text) return;
    if (text == null) {
      _screens.remove(chat);
    } else {
      _screens[chat] = text;
    }
    _screensChanged.add(chat);
  }

  /// [chat]'s agent's terminal, as the rows last named it, or as its launch
  /// answered until they list it.
  String _agentOf(ChatId chat) =>
      _rows[chat.value]?.agentId ??
      _launched[chat.value] ??
      (throw StateError('chat ${chat.value} has no agent'));

  /// To the chat, which the server gives its agent straight, or keeps for it
  /// while it is paused, starting or behind what waits (SPEC §21). The
  /// server's refusal comes as [Refused], in its words, told apart from an
  /// answer lost on the way ([_sent]; S301).
  @override
  Future<void> send(
    ChatId chat,
    String text, {
    List<YourImage> images = const [],
    bool keepsDraft = false,
    List<MessageChip> chips = const [],
    String? sendId,
    bool stopsLoop = false,
  }) => _sentUnder(
    sendId,
    () => _pictures.sent(
      images,
      (images) => _api.sendToChat(
        chat.value,
        text,
        images: images,
        keepsDraft: keepsDraft,
        chips: wireChipsOf(chips),
        sendId: sendId,
        stopsLoop: stopsLoop,
      ),
    ),
  );

  /// What [call], a send of yours, gives: hc's answer lost on its way, typed
  /// or not (`unavailable`, which the server answers as it keeps the send's
  /// id), is no refusal, as an answer the connection lost isn't (S301).
  static Future<T> _sent<T>(Future<T> Function() call) async {
    try {
      return await call();
    } on RefusedByServer catch (refused, stack) {
      if (refused.kind != wire.AgentErrorKind.unavailable) rethrow;
      Error.throwWithStackTrace(refused.answer, stack);
    }
  }

  /// What [call], words of yours for an agent under [sendId], gives, as
  /// [_sent], but hc out of reach as [Unconfirmed]: no refusal yet, as they
  /// may be in, and a send again of the id says. With no id, which can't go
  /// again, as [_sent].
  static Future<T> _sentUnder<T>(
    String? sendId,
    Future<T> Function() call,
  ) async {
    if (sendId == null) return _sent(call);
    try {
      return await call();
    } on RefusedByServer catch (refused) {
      if (refused.kind != wire.AgentErrorKind.unavailable) rethrow;
      throw Unconfirmed(refused);
    }
  }

  /// What became of [chat]'s send [sendId], as the server says (S307):
  /// typed, as the chat's item its line became; saved, on its way; refused,
  /// with why; or no record of it. A kind this app doesn't know, from a
  /// later server, is no answer: the send stays on its way, asked again as
  /// its chat next catches up, as an ask that fails is.
  @override
  Future<SendFate> sendFate(ChatId chat, String sendId) async {
    final fate = await _api.sendFate(sendId);
    return switch (fate.kind) {
      wire.SendFateKind.typed => switch (fate.chatItemId) {
        final item? => SendTyped(item),
        null => const SendSaved(),
      },
      wire.SendFateKind.saved => const SendSaved(),
      wire.SendFateKind.refused => SendRefused(fate.reason ?? ''),
      wire.SendFateKind.canceled => const SendCanceled(),
      wire.SendFateKind.none => const SendUnknown(),
      wire.SendFateKind.unknown => const SendSaved(),
    };
  }

  @override
  FutureOr<Picture> readPicture(String id, PictureAt at, {PictureRoom? room}) =>
      _pictures.read(id, at, room: room);

  @override
  DevicePictures get pictures => _pictures.device;

  /// The server's refusal comes as [Refused], in its words.
  @override
  Future<void> interrupt(ChatId chat) async => _api.interrupt(_agentOf(chat));

  /// The server's refusal comes as [Refused], in its words: for a Codex
  /// chat, with no live agent, while a dialog is open, or when Claude's box
  /// holds text typed in its terminal (S57).
  @override
  Future<PulledMessages?> pullQueue(ChatId chat) async {
    return switch (await _api.pullQueue(chat.value)) {
      final pulled? => pulledMessagesOf(pulled),
      null => null,
    };
  }

  @override
  Future<List<PulledMessage>> pullQueueOf(
    ChatId chat, {
    ChatThreadId? thread,
  }) async => [
    for (final each in await _api.pullQueueOf(
      chat.value,
      threadId: thread?.value,
    ))
      pulledMessageOf(each),
  ];

  /// The first answer counts, from any device: one that comes too late, or
  /// after another, leaves the Allow? as the server settled it, which it
  /// answers. The server's refusal, as while hc is out of reach, comes as
  /// [Refused], in its words.
  @override
  Future<ApprovalEnd?> answer(
    ChatId chat,
    Approval approval, {
    required bool allow,
  }) async => switch (await _api.answer(approval.id, allow: allow)) {
    wire.ApprovalAnswer(
      outcome: wire.ApprovalOutcome.alreadyAnswered,
      allow: final first?,
    ) =>
      first ? ApprovalEnd.allowed : ApprovalEnd.denied,
    wire.ApprovalAnswer(
      outcome: wire.ApprovalOutcome.alreadyAnswered ||
          wire.ApprovalOutcome.expired,
    ) =>
      ApprovalEnd.noAnswer,
    _ => null,
  };

  /// The server's `agents.sizedTerminal`, opened again after each drop as
  /// the app's other streams are ([reconnecting]), and after hc's
  /// connection went, while its program runs on (SPEC §7.5), a
  /// [TerminalDropped] telling each, until its program's end: an event of a
  /// kind the app doesn't know, or one missing what its kind tells, is left
  /// out (SPEC §12.1). What [view] tells goes to the watch open: each opens
  /// with the view's last size, and its drawn count starts from 0. The
  /// server's refusal ends it, as [Refused], in its words.
  @override
  Stream<TerminalEvent> terminal(ChatId chat, Stream<TerminalViewEvent> view) =>
      _terminal(view, (view) => _api.terminal(chat.value, view));

  /// The server's view of a terminal of yours, as [terminal] watches an
  /// agent's.
  @override
  Stream<TerminalEvent> chatTerminal(
    String address,
    Stream<TerminalViewEvent> view,
  ) => _terminal(view, (view) => _api.yourTerminal(address, view));

  /// A terminal's watch, [open] opening it with a view's stream, as
  /// [terminal] tells it; opened [once], a drop ends it, as a sign-in's
  /// does ([signInSubscription]).
  Stream<TerminalEvent> _terminal(
    Stream<TerminalViewEvent> view,
    Stream<wire.TerminalEvent> Function(Stream<wire.TerminalView> view) open, {
    bool once = false,
  }) => Stream.multi((listener) {
    StreamController<wire.TerminalView>? telling;
    TerminalViewSized? sized;
    final told = view.listen((event) {
      if (event is TerminalViewSized) sized = event;
      telling?.add(terminalViewOf(event));
    });
    Stream<TerminalEvent> opened() {
      unawaited(telling?.close());
      final opening = telling = StreamController<wire.TerminalView>();
      if (sized case final sized?) opening.add(terminalViewOf(sized));
      return open(opening.stream).expand((event) => [?terminalEventOf(event)]);
    }

    final events =
        (once
                ? opened()
                : reconnecting(
                    opened,
                    wait: wait,
                    reach: reach,
                    repaired: _repaired,
                    dropped: TerminalDropped.new,
                    last: (event) => event is TerminalEnded,
                    // hc can't be reached now.
                    transient: (refused) => refused.passes,
                  ))
            .listen(
              listener.add,
              onError: listener.addError,
              onDone: listener.close,
            );
    listener.onCancel = () async {
      await told.cancel();
      await events.cancel();
      // A watch the server refused never read it, and its close would
      // wait for a reader.
      unawaited(telling?.close());
    };
  });

  /// The server's `terminals.watch`, again from its snapshot after each
  /// drop, as [watchWork] is: an event of a kind the app doesn't know, or
  /// one with no list, changes nothing (SPEC §12.1).
  @override
  Stream<List<ChatTerminal>> watchChatTerminals(ChatId chat) =>
      _terminalsOf(() => _api.watchTerminals(chat.value));

  @override
  Stream<List<ChatTerminal>> watchProjectTerminals(ProjectId project) =>
      _terminalsOf(() => _api.watchProjectTerminals(project.value));

  /// The terminals of yours [watch] lists, each list as it comes, watched
  /// again after a drop; a refusal ends it as [Refused].
  Stream<List<ChatTerminal>> _terminalsOf(
    Stream<wire.TerminalsEvent> Function() watch,
  ) => Stream.multi((listener) {
    final changes = _watched(watch).listen((event) {
      switch (event) {
        case wire.TerminalsEvent(
          kind: wire.TerminalsEventKind.snapshot ||
              wire.TerminalsEventKind.changed,
          :final terminals?,
        ):
          listener.add(List.unmodifiable(terminals.map(chatTerminalOf)));
        default:
          return;
      }
    }, onError: listener.addError);
    listener.onCancel = changes.cancel;
  });

  @override
  Future<ChatTerminal> startChatTerminal(ChatId chat) async =>
      chatTerminalOf(await _api.openTerminal(chat.value));

  @override
  Future<void> endChatTerminal(String address) => _api.endTerminal(address);

  @override
  Future<ChatId> launch({
    required AgentKind kind,
    required String folder,
    required String task,
    required String seed,
    String? role,
    String? model,
    String? effort,
    List<YourImage> images = const [],
    String? name,
    List<MessageChip> chips = const [],
    String? sendId,
  }) async {
    // Refused as the server refuses it, as a folder that isn't there; a
    // server out of reach of hc fails as it does (A425).
    final agent = await _sent(
      () => _pictures.sent(
        images,
        (images) => _api.launch(
          sendId: sendId,
          wire.LaunchRequest(
            kind: wireKindOf(kind),
            cwd: folder,
            task: task,
            // Those you picked in it, in its agent's own form (S230).
            chips: wireChipsOf(chips),
            // A first message without images goes as one did before them.
            images: _noneOf(images),
            avatarSeed: seed,
            role: role,
            // A model by its name in its agent's list, which the server
            // launches as its id (S85).
            model: model,
            effort: effort,
            // Yours, which its agent's titles never replace (L178).
            name: name,
          ),
        ),
      ),
    );
    return _started(agent);
  }

  /// Each list the server sends, after a drop its kept one first; a kind
  /// of event the app doesn't know yet changes nothing.
  @override
  Stream<ChatShortcuts> watchShortcuts(ChatId chat) =>
      _shortcutsOf(() => _api.watchShortcuts(chat.value));

  @override
  Stream<ChatShortcuts> watchShortcutsFor(
    AgentKind kind,
    String folder, {
    String? role,
    ProjectId? project,
  }) => _shortcutsOf(
    () => _api.watchShortcutsFor(
      wireKindOf(kind),
      folder,
      role: role,
      projectId: project?.value,
    ),
  );

  Stream<ChatShortcuts> _shortcutsOf(
    Stream<wire.ShortcutsEvent> Function() watch,
  ) => _watched(watch).expand(
    (event) => switch (event) {
      wire.ShortcutsEvent(
        kind: wire.ShortcutsEventKind.lists,
        :final shortcuts?,
      ) =>
        [chatShortcutsOf(shortcuts)],
      _ => const <ChatShortcuts>[],
    },
  );

  /// The server's refusal comes as [Refused], in its words.
  @override
  Future<List<FilesEntry>> machineFolder(String path) async {
    return [
      for (final entry in await _api.machineFolder(path)) filesEntryOf(entry),
    ];
  }

  /// The server's refusal comes as [Refused], in its words.
  @override
  Future<void> rename(ChatId chat, String? name) =>
      _api.rename(chat.value, name);

  /// Answered once the role waits on its row; the rows name it once its
  /// agent took it.
  @override
  Future<void> setRole(ChatId chat, String? role) async {
    await _api.setRole(chat.value, role);
  }

  @override
  Future<void> compact(ChatId chat) => _api.compact(chat.value);

  /// The server's refusal comes as [Refused], in its words.
  @override
  Future<void> setAutoCompact(ChatId chat, {required bool on}) =>
      _api.setAutoCompact(chat.value, on);

  /// Answered once the pause is under way: the rows say the rest (SPEC §21).
  /// The server's refusal comes as [Refused], in its words.
  @override
  Future<void> pause(ChatId chat) => _api.pause(chat.value);

  /// Its agent comes with the rows, which name its terminal once it joins.
  /// The server's refusal comes as [Refused], in its words.
  @override
  Future<void> resume(ChatId chat) => _api.resume(chat.value);

  /// Answered once the new agent is in, its line coming with the thread;
  /// at once for one that starts fresh at its next rest, its agent's own
  /// work running on, as the agent it returns says (L445). The server's
  /// refusal comes as [Refused], in its words.
  @override
  Future<bool> startFresh(ChatId chat) async =>
      (await _api.startFresh(chat.value)).freshAtRest ?? false;

  /// The server's refusal comes as [Refused], in its words.
  @override
  Future<void> undoFresh(ChatId chat) => _api.undoFresh(chat.value);

  /// Answered once its pauses are under way: the rows say the rest. The
  /// server's refusal comes as [Refused], in its words.
  @override
  Future<void> archive(ChatId chat) => _api.archive(chat.value);

  /// The server's refusal comes as [Refused], in its words.
  @override
  Future<void> reopen(ChatId chat) => _api.reopen(chat.value);

  /// Answered once it's forgotten: its row goes from the list. The server's
  /// refusal comes as [Refused], in its words.
  @override
  Future<void> deleteChat(ChatId chat) => _api.deleteChat(chat.value);

  /// Each list the server tells, its snapshot's and each change's alike,
  /// all of it each time, and the last again once the read the watch
  /// started ended, read; a snapshot, as the watch opens again, is unread
  /// again. An event of a kind this app doesn't know tells nothing.
  @override
  Stream<FoundList> watchFound() => Stream.multi((listener) {
    var told = const <FoundRepository>[];
    var read = false;
    final changes = _watched(_api.watchFound).listen(
      (event) {
        switch (event) {
          case wire.FoundEvent(
            kind: wire.FoundEventKind.snapshot,
            :final repositories?,
          ):
            read = false;
            told = List.unmodifiable(repositories.map(foundRepositoryOf));
          case wire.FoundEvent(
            kind: wire.FoundEventKind.changed,
            :final repositories?,
          ):
            told = List.unmodifiable(repositories.map(foundRepositoryOf));
          case wire.FoundEvent(kind: wire.FoundEventKind.read):
            read = true;
          default:
            return;
        }
        listener.add(FoundList(told, read: read));
      },
      onError: listener.addError,
      onDone: listener.close,
    );
    listener.onCancel = changes.cancel;
  });

  /// Answered once its chat stands: its row tells the rest. The server's
  /// refusal is [Refused], in its words.
  @override
  Future<BringInStart> bringIn(
    FoundAgent agent, {
    String? name,
    ChatId? coordinator,
  }) async {
    final start = await _api.bringInFound(
      bringInRequestOf(agent, name: name, coordinator: coordinator),
    );
    return BringInStart(
      chat: ChatId(start.chatId),
      coming: comingInOf(start.coming),
    );
  }

  /// Answered once the pauses are under way: the rows say the rest, each
  /// held by it (S95); the server's refusal while an agent is blocked, as
  /// [Refused], in its words.
  @override
  Future<void> pauseAll({bool now = false, bool compactFirst = false}) async {
    try {
      await _api.pauseAll(now: now, compactFirst: compactFirst);
    } on RefusedByServer catch (refused) {
      if (refused.kind != wire.AgentErrorKind.blocked) rethrow;
      throw PauseBlocked(refused.reason);
    }
  }

  @override
  Future<List<ChatId>> resumeAll() async => [
    for (final chat in await _api.resumeAll()) ChatId(chat),
  ];

  /// After a drop, the server's first event tells it again, and the last one
  /// stands until it comes, so a pause cut in the middle counts on. A server
  /// from before S699 has none to tell, and its sheet waits for each turn's
  /// end.
  @override
  Stream<PauseAllTold?> watchPauseAll() => _watched(
    _api.watchPauseAll,
    last: (told) => told == null,
  ).map((told) => told == null ? null : pauseAllToldOf(told));

  @override
  Future<void> setResumesAfterRestart(bool on) =>
      _api.setResumesAfterRestart(on);

  /// Answered once its row says when: the rows say the rest (S146).
  @override
  Future<void> resumeInterrupted(ChatId chat) =>
      _api.resumeInterrupted(chat.value);

  @override
  Future<List<ChatId>> resumeAllInterrupted() async => [
    for (final chat in await _api.resumeAllInterrupted()) ChatId(chat),
  ];

  /// Answered once each moves: the rows say the rest (S147).
  @override
  Future<List<ChatId>> updateAll() async => [
    for (final chat in await _api.updateAll()) ChatId(chat),
  ];

  @override
  Future<void> cancel(ChatId chat, String message) async {
    try {
      await _api.cancel(chat.value, message);
    } on RefusedByServer catch (refused) {
      if (refused.kind != wire.AgentErrorKind.notFound) rethrow;
      throw NoMessage(refused.reason);
    }
  }

  /// Every refusal stands as why it's still Not sent, hc out of reach among
  /// them, as the server says on its item too (S766).
  @override
  Future<void> sendAgain(ChatId chat, String message) =>
      _api.sendAgain(chat.value, message);

  @override
  Future<ChatDraft> setDraft(
    ChatId chat,
    String text, {
    List<DraftImage> images = const [],
    List<MessageChip> chips = const [],
    String? extra,
    DraftTyped? typed,
  }) async => draftOf(
    await _pictures.naming(
      () => _api.setDraft(
        chat.value,
        text,
        images: wireDraftImagesOf(images),
        chips: wireChipsOf(chips) ?? const [],
        extra: extra,
        typedAgo: typed?.ago,
        typedOver: typed?.over,
        write: wireDraftWriteOf(typed?.write),
      ),
    ),
  );

  @override
  Stream<DraftsTold> watchDrafts() =>
      _watched(_api.watchDrafts).expand((event) => [?draftsToldOf(event)]);

  @override
  Future<ChatDraft> setBoxDraft(
    DraftPlace place,
    BoxDraft draft, {
    DraftTyped? typed,
  }) async => draftOf(
    await _pictures.naming(
      () => _api.setBoxDraft(
        wireDraftPlaceOf(place),
        draft.text,
        images: wireDraftImagesOf(draft.images),
        chips: wireChipsOf(draft.chips) ?? const [],
        title: draft.title.isEmpty ? null : draft.title,
        newChat: switch (draft.newChat) {
          final newChat? => wireNewChatDraftOf(newChat),
          null => null,
        },
        extra: draft.extra,
        typedAgo: typed?.ago,
        typedOver: typed?.over,
        write: wireDraftWriteOf(typed?.write),
      ),
    ),
  );

  @override
  Future<String?> putUpImage(YourImage image) async {
    try {
      return await _pictures.putUp(image);
    } on RefusedByServer catch (refused) {
      throw Refused(
        refused.reason,
        passes: refused.kind != wire.AgentErrorKind.invalid,
      );
    }
  }

  @override
  Future<void> putUpImages(List<YourImage> images) => _sent(() async {
    for (final image in images) {
      if (image.id == null) await _pictures.putUp(image);
    }
  });

  /// [box], the place a message of yours was written in, as the server takes
  /// it, which it empties as it takes the message (S748); null for an issue's,
  /// whose own call empties it ([_keepsDraft]).
  static wire.DraftPlace? _boxOf(DraftPlace? box) => switch (box) {
    DraftPlace(isIssue: true) || null => null,
    final box => wireDraftPlaceOf(box),
  };

  /// Whether a note on [path], given with [box], leaves its issue's box as it
  /// is, as a chat's message does its draft: one on the whole issue that names
  /// none waited for the server, and you may have written there since (A622).
  static bool? _keepsDraft(String path, DraftPlace? box) =>
      path == issueNotePath && box == null ? true : null;

  /// Which draft of its issue's box, [box], a note takes (S832); null for any
  /// other box, which names its own.
  static int? _takes(DraftPlace? box) =>
      box != null && box.isIssue ? box.draft : null;

  /// One search, never opened again after a drop, which would find it all
  /// twice: it ends without its last word then, and whoever asked asks again.
  @override
  Stream<ChatFound> findInChat(ChatId chat, String words) =>
      _api.findInChat(chat.value, words).map(chatFoundOf);

  @override
  Stream<ChatFound> findInSubagentRun(ChatId chat, String id, String words) =>
      _api.findSubagent(chat.value, id, words).map(chatFoundOf);

  /// A server from before S836, as a phone newer than its PC meets, looks in
  /// none: Find goes on by the chats' rows alone.
  @override
  Stream<MessagesFound> findInMessages(String words) => _api
      .findInMessages(words)
      .map(messagesFoundOf)
      .transform(
        StreamTransformer.fromHandlers(
          handleError: (error, stack, sink) => error is ServerLacks
              ? sink.add(const MessagesFound(done: true))
              : sink.addError(error, stack),
        ),
      );

  @override
  Future<ChatDraft> stage(
    ChatId chat,
    String text, {
    List<DraftImage> images = const [],
    List<MessageChip> chips = const [],
    String? extra,
    String? sendId,
  }) async => draftOf(
    await _pictures.naming(
      () => _api.stage(
        chat.value,
        text,
        images: wireDraftImagesOf(images),
        chips: wireChipsOf(chips) ?? const [],
        extra: extra,
        sendId: sendId,
      ),
    ),
  );

  @override
  Future<ChatDraft> bringBack(ChatId chat, int staged) async =>
      draftOf(await _api.bringBack(chat.value, staged));

  @override
  Future<ChatDraft> discardStaged(ChatId chat, int staged) async =>
      draftOf(await _api.discardStaged(chat.value, staged));

  /// An artifact whose address isn't on the web is left out.
  @override
  Future<ChatLinks> links(ChatId chat) async {
    final links = await _api.chatLinks(chat.value);
    return ChatLinks(
      artifacts: [
        for (final artifact in links.artifacts) ?_artifactOf(artifact),
      ],
      links: [
        for (final link in links.links)
          ChatLink(
            url: link.url,
            at: link.at,
            title: link.title,
            from: link.from,
            local: link.local,
          ),
      ],
    );
  }

  /// [artifact] as the app lists it, with its chat when the server names
  /// one; null for one whose address isn't on the web.
  ArtifactLink? _artifactOf(wire.ArtifactLink artifact) =>
      switch (webAddressOf(artifact.url)) {
        final url? => ArtifactLink(
          url: url,
          at: artifact.at,
          title: artifact.title,
          path: artifact.path,
          version: artifact.version,
          chat: switch (artifact.chatId) {
            final chat? => ChatId(chat),
            null => null,
          },
        ),
        null => null,
      };

  @override
  Future<void> removeLink(ChatId chat, String url) =>
      _api.removeChatLink(chat.value, url);

  @override
  Future<Uint8List?> artifactPicture(
    ChatId chat,
    Uri url, {
    required bool dark,
  }) async {
    final bytes = await _api.artifactPicture(chat.value, '$url', dark);
    return bytes == null ? null : _listOf(bytes);
  }

  /// A snapshot gives it all anew. A change gives one chat's artifacts,
  /// whole, none once it has none in the project (S171); a page, as it
  /// stands, one its row says was dropped leaving with the questions asked
  /// on it, as the server's list leaves them; a question, as it stands
  /// (S173). Each event changes only what it tells: the artifacts, the
  /// pages and the questions it leaves are the ones told before, so a
  /// reader of one page or question is told only when that one moved. An
  /// artifact whose address isn't on the web is left out, as from a
  /// chat's, and so are a page and a question the app can't draw; an event
  /// of a kind the server adds later changes nothing. After a drop, the
  /// server's snapshot gives it again, whole, opened again as every watch
  /// is ([_watched]), Try now too.
  @override
  Stream<ProjectKept> watchProjectKept(ProjectId project) => Stream.multi((
    listener,
  ) {
    final byChat = <int?, List<ArtifactLink>>{};
    final pages = <PageId, ChatPageState>{};
    final questions = <DecisionId, ChatDecision>{};
    var told = const ProjectKept();
    // Keeps [page], or lets it go with its questions once its row says its
    // agent dropped it; whether its questions went.
    bool keepPage(ChatPageState? page) {
      if (page == null) return false;
      if (!page.page.dropped) {
        pages[page.page.id] = page;
        return false;
      }
      final was = pages.remove(page.page.id);
      var gone = false;
      for (final question in {...?was?.questions, ...page.questions}) {
        gone = questions.remove(question) != null || gone;
      }
      return gone;
    }

    void keepQuestion(wire.ChatDecision held) {
      if (chatDecisionOf(held) case final question?) {
        questions[question.decision.id] = question;
      }
    }

    final changes =
        _watched(
          // As the chats' models' stream, it takes cards (S527).
          () => _api.watchProjectArtifacts(project.value, cards: true),
        ).listen((event) {
          var artifactsMoved = false;
          var pagesMoved = false;
          var questionsMoved = false;
          switch (event) {
            case wire.ArtifactsEvent(
              kind: wire.ArtifactsEventKind.snapshot,
              :final artifacts,
            ):
              byChat.clear();
              pages.clear();
              questions.clear();
              for (final artifact in artifacts ?? const <wire.ArtifactLink>[]) {
                if (_artifactOf(artifact) case final shown?) {
                  (byChat[artifact.chatId] ??= []).add(shown);
                }
              }
              event.questions?.forEach(keepQuestion);
              for (final page in event.pages ?? const <wire.ChatPageState>[]) {
                keepPage(chatPageStateOf(page));
              }
              artifactsMoved = pagesMoved = questionsMoved = true;
            case wire.ArtifactsEvent(
              kind: wire.ArtifactsEventKind.changed,
              :final chatId?,
              :final artifacts,
            ):
              byChat[chatId] = [
                for (final artifact in artifacts ?? const <wire.ArtifactLink>[])
                  ?_artifactOf(artifact),
              ];
              artifactsMoved = true;
            case wire.ArtifactsEvent(
              kind: wire.ArtifactsEventKind.page,
              :final page?,
            ):
              questionsMoved = keepPage(chatPageStateOf(page));
              pagesMoved = true;
            // What moved of a page or a question it holds as its card
            // (S527); one it doesn't hold moves nothing.
            case wire.ArtifactsEvent(
              kind: wire.ArtifactsEventKind.pageMoved,
              :final pageMove?,
            ):
              final move = pageMoveOf(pageMove);
              final was = pages[move.id];
              if (was == null) return;
              questionsMoved = keepPage(was.moved(move));
              pagesMoved = true;
            case wire.ArtifactsEvent(
              kind: wire.ArtifactsEventKind.questionMoved,
              :final questionMove?,
            ):
              final move = decisionMoveOf(questionMove);
              final was = questions[move.id];
              if (was == null) return;
              questions[move.id] = was.moved(move);
              questionsMoved = true;
            case wire.ArtifactsEvent(
              kind: wire.ArtifactsEventKind.question,
              :final question?,
            ):
              keepQuestion(question);
              questionsMoved = true;
            default:
              return;
          }
          told = ProjectKept(
            artifacts: artifactsMoved
                ? List.unmodifiable(
                    <ArtifactLink>[for (final each in byChat.values) ...each]
                      ..sort(newestArtifactFirst),
                  )
                : told.artifacts,
            pages: pagesMoved ? Map.unmodifiable(pages) : told.pages,
            questions: questionsMoved
                ? Map.unmodifiable(questions)
                : told.questions,
          );
          listener.add(told);
        }, onError: listener.addError);
    listener.onCancel = changes.cancel;
  });

  /// The server's `projects.watchNumbers` (S621), opened again as it
  /// drops; null once from a server from before it.
  @override
  Stream<ProjectNumbers?> watchProjectNumbers(ProjectId project) =>
      _watched(
        () => _api.watchProjectNumbers(project.value),
        last: (event) => event == null,
      ).expand(
        (event) => switch (event) {
          null => const [null],
          wire.ProjectNumbersEvent(
            kind: wire.ProjectNumbersEventKind.snapshot ||
                wire.ProjectNumbersEventKind.changed,
            :final numbers?,
          ) =>
            [
              ProjectNumbers(
                pages: numbers.pages,
                decisions: numbers.decisions,
                work: numbers.work,
                printed: numbers.printed,
              ),
            ],
          _ => const [],
        },
      );

  /// Read once, and once again after the server is back from a drop: a
  /// first read that fails is asked again, by the chat list as it changes
  /// and as Riverpod retries [agentsProvider]; a read again that fails
  /// leaves the last one standing, until the server is back again. While the
  /// chat list is followed, they come with it (A621), and none is asked of a
  /// server known to tell them so. Until its list has said whether it does,
  /// they're asked for beside it, and the first to answer is kept: the rows
  /// that say a server is from before that wait for its hc, which First
  /// minutes shows the agents without.
  @override
  Future<Agents> agents() async {
    if (_agentsNow case final now?) return now;
    final withList = _agentsWithList;
    if (_agentsKept) {
      // As the phone kept them till the server describes them, which tells
      // whoever reads them ([agentsMoved]).
      if (withList == null || _listTellsAgents != true) {
        _readAgents().ignore();
      }
      return _agents!;
    }
    if (withList == null || _listTellsAgents == false) return _readAgents();
    final asked = _listTellsAgents == null ? _readAgents() : null;
    Future<Agents> told() async => await withList.future
        ? _agents!
        // Another who waited may have read them meanwhile.
        : _agentsNow ?? await (asked ?? _readAgents());
    // A read that fails first is asked again, as any other is.
    return asked == null ? told() : Future.any([told(), asked]);
  }

  /// Asks the server for its agents ([agents]).
  Future<Agents> _readAgents() async {
    final heard = reach.heardAgain.value;
    final had = _agents;
    final List<wire.AgentDescriptor> read;
    try {
      read = await (_readingAgents ??= _api.descriptors().whenComplete(
        () => _readingAgents = null,
      ));
    } on Object {
      if (had == null) rethrow;
      return had;
    }
    if (_agentsKept) {
      _describe(read, opens: true);
      return _agents!;
    }
    if (_agents case final agents? when _agentsHeard == heard) return agents;
    _tells(null, (lists) => lists.copyWith(agents: read));
    final agents = _agents = agentsOf(read);
    _agentsHeard = heard;
    _agentsRead.add(null);
    return agents;
  }

  /// Takes [described], the server's agents as it told them anew (S534), in
  /// place of those read; or as the list's stream [opens] with them (A621), or
  /// a start first reads them, which moves nothing where they're those held
  /// already, as the phone kept them (A619).
  void _describe(List<wire.AgentDescriptor> described, {required bool opens}) {
    _tells(null, (lists) => lists.copyWith(agents: described));
    final agents = agentsOf(described);
    final was = _agents;
    _agentsKept = false;
    _agentsHeard = reach.heardAgain.value;
    if (opens && agents == was) return;
    _agents = agents;
    _agentsRead.add(null);
    if (!opens || was != null) agentsMoved.value++;
  }

  @override
  final ValueNotifier<int> agentsMoved = ValueNotifier(0);

  @override
  Future<List<AgentModels>> agentModels() async => [
    for (final models in await _api.models()) agentModelsOf(models),
  ];

  /// Answered once the chat's row says it: what its session runs on, or the
  /// pick that waits (S85). It names the model by the id its tab showed
  /// where the lists tell one (L428), so a list read meanwhile never points
  /// it at another model; else by its name. The server's refusal comes as
  /// [Refused], in its words.
  @override
  Future<void> pick(ChatId chat, RunsOn runsOn) =>
      _api.pick(chat.value, runsOn.id ?? runsOn.model, runsOn.effort);

  /// Asked only of a server whose agents take a chat over
  /// ([AgentCan.takesOver]; S656): agents.pickAgent. What [next] leaves
  /// out is the server's choice, which the chat's row names
  /// ([Chat.nextAgent]). The server's refusal comes as [Refused], in its
  /// words.
  @override
  Future<void> pickAgent(ChatId chat, NextAgent next) =>
      _api.pickAgent(chat.value, wireNextAgentOf(next));

  /// By its id in the server's store, Main's none (S221); answered once
  /// the chat's row carries the pick. A refusal, as for a subscription with
  /// no week left, is in the server's words.
  @override
  Future<void> pickSubscription(ChatId chat, Subscription subscription) async {
    await _api.pickSubscription(chat.value, subscription.id);
  }

  /// The server's refusal comes as [Refused], in its words.
  @override
  Future<void> pinSubscription(ChatId chat, {required bool pinned}) =>
      _api.pinSubscription(chat.value, pinned);

  @override
  Future<List<Role>> roles({ProjectId? project}) async => [
    for (final role in await _api.roles(projectId: project?.value))
      roleOf(role),
  ];

  /// After a drop, the server's first event has them read again, for what
  /// changed meanwhile. A kind the server adds later changes nothing.
  @override
  Stream<void> watchRoles({ProjectId? project}) => _watched(
    () => _api.watchRoles(projectId: project?.value),
    last: (event) => event == null,
  ).where((event) => event?.kind == wire.RolesEventKind.changed);

  /// What [save] does, and gives, the server's refusal of one that changed
  /// since it was read as [FileChanged].
  static Future<T> _overWhatWasRead<T>(Future<T> Function() save) async {
    try {
      return await save();
    } on RefusedByServer catch (refused) {
      if (refused.kind != wire.AgentErrorKind.changed) rethrow;
      throw FileChanged(refused.reason);
    }
  }

  @override
  Future<RoleFile> roleFile(
    String name,
    TemplatePlace place, {
    ProjectId? project,
  }) async => roleFileOf(
    await _api.role(name, wirePlaceOf(place), projectId: project?.value),
  );

  @override
  Future<RoleFile> saveRole(RoleFile file, {ProjectId? project}) async =>
      roleFileOf(
        await _overWhatWasRead(
          () => _api.saveRole(wireRoleFileOf(file), projectId: project?.value),
        ),
      );

  @override
  Future<RoleFile> moveRole(
    String name, {
    required TemplatePlace from,
    required TemplatePlace to,
    required ProjectId project,
  }) async => roleFileOf(
    await _api.moveRole(
      name,
      wirePlaceOf(from),
      wirePlaceOf(to),
      project.value,
    ),
  );

  @override
  Future<List<TeamTemplate>> teams({ProjectId? project}) async => [
    for (final team in await _api.teams(projectId: project?.value))
      teamTemplateOf(team),
  ];

  @override
  Future<TeamTemplate> saveTeam(
    TeamTemplate team, {
    ProjectId? project,
  }) async => teamTemplateOf(
    await _overWhatWasRead(
      () => _api.saveTeam(wireTeamOf(team), projectId: project?.value),
    ),
  );

  @override
  Future<TeamTemplate> moveTeam(
    String name, {
    required TemplatePlace from,
    required TemplatePlace to,
    required ProjectId project,
  }) async => teamTemplateOf(
    await _api.moveTeam(
      name,
      wirePlaceOf(from),
      wirePlaceOf(to),
      project.value,
    ),
  );

  /// The server's refusal comes as [Refused], in its words.
  @override
  Future<TeamTemplate> saveTeamFrom(
    ChatId coordinator,
    String name,
    TemplatePlace place,
  ) async => teamTemplateOf(
    await _api.saveTeamFrom(coordinator.value, name, wirePlaceOf(place)),
  );

  /// The chat of [agent], just started, which it's noted by until the rows
  /// list it ([_launched]).
  ChatId _started(wire.AgentView agent) {
    if (!_rows.containsKey(agent.chatId)) _launched[agent.chatId] = agent.id;
    return ChatId(agent.chatId);
  }

  @override
  Future<ChatId> startTeam(String folder, TeamTemplate team) async {
    // Its coordinator's chat named as the sheet named it (S108).
    final coordinator = await _api.startTeam(
      folder,
      wireTeamOf(team),
      name: team.coordinator.name,
    );
    return _started(coordinator);
  }

  /// By their row's id, in the order they were opened, as [_keyedRows] holds
  /// them: after a drop, the server's snapshot lists every one again. The ones
  /// the phone kept stand until it does, the open ones first and then, once
  /// read, the others among them (A619).
  @override
  Stream<List<Decision>> watchDecisions() => _keyedRows(
    _watched(_api.watchDecisions),
    keyOf: (_Told<wire.Decision, Decision> told) => told.id,
    moveOf: (event) => switch (event) {
      wire.DecisionEvent(kind: wire.DecisionEventKind.snapshot) =>
        _RowsSnapshot(_toldDecisions(event.decisions ?? const [])),
      wire.DecisionEvent(
        kind: wire.DecisionEventKind.changed,
        decision: final row? && wire.Decision(:final id?),
      ) =>
        _RowChanged((id: id, row: row, shown: decisionOf(row))),
      _ => null,
    },
    told: _shownOf,
    kept: (stand) {
      if (!asKept.value.contains(KeptList.decisions)) return;
      void stands() => stand(_toldDecisions(_asTold!.lists.decisions!.values));
      stands();
      final past = _keptPast;
      _keptPast = null;
      if (past == null) return;
      unawaited(
        past().then((past) {
          if (_takesPast(past)) stands();
        }),
      );
    },
    keep: (rows) => _tells(
      KeptList.decisions,
      (lists) => lists.copyWith(decisions: _rowsOf(rows), openAlone: false),
    ),
  );

  static List<_Told<wire.Decision, Decision>> _toldDecisions(
    Iterable<wire.Decision> rows,
  ) => [
    for (final row in rows)
      if (row.id case final id?) (id: id, row: row, shown: decisionOf(row)),
  ];

  /// What the window shows of [rows], each a row the server told.
  static List<S> _shownOf<W, S>(
    List<_Told<W, S>> rows, {
    required bool read,
    String? repository,
  }) => List.unmodifiable([for (final told in rows) ?told.shown]);

  /// [rows] as the server told them, for the phone to keep.
  static Map<int, W> _rowsOf<W, S>(Map<int, _Told<W, S>> rows) => {
    for (final MapEntry(key: id, value: told) in rows.entries) id: told.row,
  };

  /// Takes [past], the decisions this phone kept that aren't open, among
  /// those that are, in the order they were opened, unless the server told
  /// them all meanwhile: whether it took them.
  bool _takesPast(List<wire.Decision> past) {
    if (!asKept.value.contains(KeptList.decisions)) return false;
    final told = _asTold!;
    final all = [...past, ...?told.lists.decisions?.values]
      ..sort((a, b) => (a.id ?? 0).compareTo(b.id ?? 0));
    told.lists = told.lists.copyWith(
      decisions: {for (final decision in all) ?decision.id: decision},
      openAlone: false,
    );
    return true;
  }

  /// After a drop, the server's snapshot gives the view again, and its
  /// captures are read again, since one may have been replaced meanwhile.
  /// The server's answer that ends it, such as that it has no such
  /// decision, comes as its error.
  @override
  Stream<DecisionView> watchDecision(DecisionId id, {int? version}) {
    DecisionView? view;
    return _watched(
      () => _api.watchDecision(id.value, version: version),
    ).expand((event) {
      if (version == null) _tellsView(id.value, event);
      final now = _viewAfter(view, event);
      if (now == null || identical(now, view)) return const <DecisionView>[];
      return [view = now];
    });
  }

  /// Decision [id]'s own view, opened on this phone, for it to keep while
  /// the decision is open (A619).
  void _tellsView(int id, wire.DecisionViewEvent event) {
    if (_asTold == null) return;
    _tells(null, (lists) {
      final told = event.kind == wire.DecisionViewEventKind.snapshot
          ? null
          : lists.opened[id];
      return lists.copyWith(
        opened: {
          ...lists.opened,
          id: [...?told, event],
        },
      );
    });
  }

  /// [shown], a decision's view, after [event] of its stream, the same one
  /// where nothing of it changes, as a kind the server adds later, which the
  /// app doesn't know yet.
  static DecisionView? _viewAfter(
    DecisionView? shown,
    wire.DecisionViewEvent event,
  ) {
    switch (event.kind) {
      case wire.DecisionViewEventKind.snapshot:
        final version = event.version;
        if (version == null) return shown;
        final view = decisionViewOf(version, event.thread ?? const []);
        return shown == null
            ? view.copyWith(capturesRead: 0)
            : view.copyWith(capturesRead: shown.capturesRead + 1);
      case wire.DecisionViewEventKind.entry:
        final entry = switch (event.entry) {
          final entry? => decisionEntryOf(entry),
          null => null,
        };
        return entry == null ? shown : shown?.gained(entry);
      case wire.DecisionViewEventKind.captures:
        return shown?.copyWith(
          captures: List.unmodifiable(event.captures ?? const <String>[]),
          captureSizes: captureSizesOf(event.captureSizes),
          capturesRead: shown.capturesRead + 1,
        );
      case wire.DecisionViewEventKind.commits:
        return shown?.copyWith(commits: decisionCommitsOf(event.commits));
      default:
        return shown;
    }
  }

  @override
  Future<List<DecisionMatch>> findDecisions(
    String text, {
    required ProjectId? project,
    ChatId? chat,
  }) async => List.unmodifiable([
    for (final match in await _api.searchDecisions(
      text,
      projectId: project?.value,
      chatId: chat?.value,
    ))
      decisionMatchOf(match),
  ]);

  @override
  Future<Uint8List> capture(DecisionId id, String name) async {
    final bytes = await _api.capture(id.value, name);
    return _listOf(bytes);
  }

  /// The server's refusal comes as [Refused], in its words.
  @override
  Future<DecisionEntry> noteDecision(
    DecisionId id, {
    required int version,
    required String pin,
    required String text,
    String? path,
    String? element,
    String? address,
    int? pageVersion,
    List<YourImage> images = const [],
    List<MessageChip> chips = const [],
    String? sendId,
    DraftPlace? box,
  }) async => _madeInDecision(
    await _pictures.sent(
      images,
      (images) => _api.note(
        id.value,
        version,
        pin,
        text,
        path: path,
        element: element,
        address: address,
        pageVersion: pageVersion,
        images: _noneOf(images),
        chips: wireChipsOf(chips),
        sendId: sendId,
        box: _boxOf(box),
      ),
    ),
  );

  /// The server's refusal comes as [Refused], in its words. Without
  /// [withNotes], it goes as an app before S136 sent it, naming none.
  @override
  Future<DecisionEntry> answerDecision(
    DecisionId id, {
    required int version,
    required List<String> options,
    String? note,
    List<YourImage> images = const [],
    List<MessageChip> chips = const [],
    bool withNotes = false,
    String? sendId,
    DraftPlace? box,
  }) async => _madeInDecision(
    await _pictures.sent(
      images,
      (images) => _api.answerDecision(
        id.value,
        version,
        options,
        note,
        images: _noneOf(images),
        chips: wireChipsOf(chips),
        withNotes: withNotes ? true : null,
        sendId: sendId,
        box: _boxOf(box),
      ),
    ),
  );

  /// The server's refusal comes as [Refused], in its words.
  @override
  Future<void> deleteDecisionNote(DecisionId id, String note) =>
      _api.deleteDecisionNote(id.value, note);

  /// The server's refusal comes as [Refused], in its words.
  @override
  Future<DecisionEntry> editDecisionNote(
    DecisionId id,
    String note,
    String text, {
    List<YourImage> images = const [],
    List<MessageChip> chips = const [],
    String? sendId,
    DraftPlace? box,
  }) async => _madeInDecision(
    await _pictures.sent(
      images,
      (images) => _api.editDecisionNote(
        id.value,
        note,
        text,
        images: _noneOf(images),
        chips: wireChipsOf(chips),
        sendId: sendId,
        box: _boxOf(box),
      ),
    ),
  );

  @override
  Future<void> seeDecision(DecisionId id, {int? version, int? upTo}) =>
      _api.seen(id.value, version: version, upTo: upTo);

  /// Its row takes the time at once, on this device ([_seenHere]), and the
  /// server's echo agrees with it: [upTo], the server's own time of the
  /// latest news drawn, never this device's clock, by which news on its way
  /// here would read as seen (S830). The chat that shows is kept ([_shows]),
  /// for the models' stream to tell again as it opens again.
  @override
  Future<void> seeChat(ChatId id, {bool? shows, DateTime? upTo}) {
    final at = upTo ?? _clock.now();
    if (_seenHere[id.value]?.isBefore(at) ?? true) _seenHere[id.value] = at;
    _seenChanged.add(id.value);
    switch (shows) {
      case true:
        _shows = (chat: id.value, upTo: upTo);
      case false when _shows?.chat == id.value:
        _shows = null;
      case null when _shows?.chat == id.value:
        _shows = (chat: id.value, upTo: upTo);
      case _:
    }
    return _api.seenChat(id.value, shows: shows, upTo: upTo?.toUtc());
  }

  /// The chat the window said shows last ([seeChat]), until it said it
  /// stopped showing, and the latest news of it it said it had drawn; null
  /// for none.
  ({int chat, DateTime? upTo})? _shows;

  /// [row] with the later of its seenAt and when you last saw its chat
  /// here, the same row when its own is the later.
  /// Whether [row] tells what [from] did, but for when you last saw its
  /// chat.
  static bool _sameBesidesSeen(wire.ChatListRow from, wire.ChatListRow row) =>
      from.copyWith(seenAt: row.seenAt) == row;

  wire.ChatListRow _seenIn(wire.ChatListRow row) {
    final here = _seenHere[row.chatId];
    if (here == null) return row;
    if (row.seenAt case final there? when !there.isBefore(here)) return row;
    return row.copyWith(seenAt: here);
  }

  /// The server's one watch of the pages' rows, which tells the issues' too
  /// (S591): [watchAgentPages] and [watchIssuePages] each take theirs.
  /// By their row's id, in the order they were opened, as [_keyedRows] holds
  /// them, those the phone kept until the server tells them.
  late final _pages = _PagesHeard(
    () => _keyedRows(
      _watched(_api.watchPages),
      keyOf: (_Told<wire.Page, AgentPage> told) => told.id,
      moveOf: (event) => switch (event) {
        wire.PageEvent(kind: wire.PageEventKind.snapshot) => _RowsSnapshot(
          _toldPages(event.pages ?? const []),
        ),
        wire.PageEvent(
          kind: wire.PageEventKind.changed,
          page: final row? && wire.Page(:final id?),
        ) =>
          _RowChanged((id: id, row: row, shown: agentPageOf(row))),
        _ => null,
      },
      told: _shownOf,
      kept: (stand) {
        if (!asKept.value.contains(KeptList.pages)) return;
        stand(_toldPages(_asTold!.lists.pages!.values));
      },
      keep: (rows) => _tells(
        KeptList.pages,
        (lists) => lists.copyWith(pages: _rowsOf(rows)),
      ),
    ),
    asKept: () => asKept.value.contains(KeptList.pages),
  );

  static List<_Told<wire.Page, AgentPage>> _toldPages(
    Iterable<wire.Page> rows,
  ) => [
    for (final row in rows)
      if (row.id case final id?) (id: id, row: row, shown: agentPageOf(row)),
  ];

  @override
  Stream<List<AgentPage>> watchAgentPages() => _pages.listed(issues: false);

  @override
  Stream<List<AgentPage>> watchIssuePages() => _pages.listed(issues: true);

  @override
  Future<void> readPagesAgain() => _pages.again();

  /// After a drop, the server's snapshot gives the view again, whole. A
  /// version published comes on a later watch, which the page's row tells
  /// of, so the stream's own word of it changes nothing. The server's answer
  /// that ends it, such as that it has no such page, comes as its error.
  @override
  Stream<AgentPageView> watchAgentPage(PageId id) {
    AgentPageView? view;
    return _watched(() => _api.watchPage(id.value)).expand((event) {
      final shown = view;
      switch (event.kind) {
        case wire.PageViewEventKind.snapshot:
          view = switch (event.version) {
            final version? => agentPageViewOf(
              version,
              event.thread ?? const [],
              unread: event.unread ?? const [],
            ),
            // A review's has no version (S115), its code reviews.get's.
            null => reviewPageViewOf(
              id,
              event.thread ?? const [],
              unread: event.unread ?? const [],
            ),
          };
        case wire.PageViewEventKind.entry:
          final entry = switch (event.entry) {
            final entry? => pageEntryOf(entry),
            null => null,
          };
          if (shown == null || entry == null) return const <AgentPageView>[];
          view = shown.gained(entry);
        // A version, and a kind the server adds later, which the app
        // doesn't know yet.
        default:
          return const <AgentPageView>[];
      }
      return [view!];
    });
  }

  /// A file the version doesn't keep comes as [Refused], in the server's
  /// words.
  @override
  Future<Uint8List> agentPageFile(PageId id, int version, String path) async {
    final bytes = await _api.pageFile(id.value, version, path);
    return _listOf(bytes);
  }

  @override
  Future<PagePart?> agentPageFilePart(
    PageId id,
    int version,
    String path,
    ByteRange range,
  ) => _partIn(
    () => _api.pageFilePart(id.value, version, path, range.first, range.last),
  );

  /// The part [call] gives, the server's refusal as [Refused], in its
  /// words; null for none, as from a server before L557, which has no parts
  /// to give.
  static Future<PagePart?> _partIn(
    Future<wire.PageFilePart?> Function() call,
  ) async {
    final wire.PageFilePart? part;
    try {
      part = await call();
    } on ServerLacks {
      return null;
    }
    if (part == null) return null;
    final wire.PageFilePart(:bytes, :size, :mark) = part;
    return (bytes: _listOf(bytes), size: size, mark: mark);
  }

  /// The server's refusal comes as [Refused], in its words.
  @override
  Future<MarkdownSaved> saveMarkdownPage(
    PageId id, {
    required int version,
    required List<MarkdownEdit> changes,
  }) async => _markdownSavedOf(
    await _api.savePage(id.value, version, _wireChangesOf(changes)),
  );

  /// [changes] as the server takes them.
  static List<wire.MarkdownChange> _wireChangesOf(List<MarkdownEdit> changes) =>
      [
        for (final MarkdownEdit(:from, :to, :lines) in changes)
          wire.MarkdownChange(from: from, to: to, lines: lines),
      ];

  /// What a save did, as the server tells it: the version it wrote, and
  /// the changes that saved and those that didn't, by their lines.
  static MarkdownSaved _markdownSavedOf(wire.MarkdownSaved saved) {
    List<({int from, int to})> linesOf(List<wire.MarkdownChange> changes) => [
      for (final wire.MarkdownChange(:from, :to) in changes)
        (from: from, to: to),
    ];
    return (
      version: saved.version,
      saved: linesOf(saved.saved),
      refused: linesOf(saved.refused),
    );
  }

  @override
  Future<String> pageKit() => _api.pagesKit();

  @override
  Future<Uint8List?> agentPagePicture(
    PageId id,
    int version, {
    required bool dark,
  }) async {
    final bytes = await _api.pagePicture(id.value, version, dark);
    return bytes == null ? null : _listOf(bytes);
  }

  @override
  Future<PagesStyle> pagesStyle({required bool phone}) async =>
      switch (await _api.pagesStyle(phone)) {
        wire.PagesStyle.list => PagesStyle.list,
        wire.PagesStyle.pictures => PagesStyle.pictures,
        wire.PagesStyle.gallery => PagesStyle.gallery,
      };

  @override
  Future<void> keepPagesStyle(PagesStyle style, {required bool phone}) =>
      _api.setPagesStyle(phone, switch (style) {
        PagesStyle.list => wire.PagesStyle.list,
        PagesStyle.pictures => wire.PagesStyle.pictures,
        PagesStyle.gallery => wire.PagesStyle.gallery,
      });

  /// The server's refusal comes as [Refused], in its words. An [address]
  /// that is empty is none.
  @override
  Future<PageEntry> noteOnPage(
    PageId id, {
    required int version,
    required String path,
    required String text,
    required String address,
    required String words,
    List<YourImage> images = const [],
    List<MessageChip> chips = const [],
    QuotedWords? quoted,
    String? sendId,
    DraftPlace? box,
  }) async => _madeOnPage(
    await _pictures.sent(
      images,
      (images) => _api.notePage(
        id.value,
        version,
        path,
        text,
        address.isEmpty ? null : address,
        words,
        images: _noneOf(images),
        chips: wireChipsOf(chips),
        words: wireQuotedOf(quoted),
        sendId: sendId,
        box: _boxOf(box),
        keepsDraft: _keepsDraft(path, box),
        takes: _takes(box),
      ),
    ),
  );

  /// The server's refusal comes as [Refused], in its words.
  @override
  Future<PageEntry> writeInPageNote(
    PageId id,
    String note,
    String words, {
    List<YourImage> images = const [],
    List<MessageChip> chips = const [],
    String? sendId,
    DraftPlace? box,
  }) async => _madeOnPage(
    await _pictures.sent(
      images,
      (images) => _api.writePage(
        id.value,
        note,
        words,
        images: _noneOf(images),
        chips: wireChipsOf(chips),
        sendId: sendId,
        box: _boxOf(box),
      ),
    ),
  );

  /// [images], your note's on a page or a decision, as the server takes
  /// them: none for words alone, which go as they did before them (S84).
  static List<wire.ChatImage>? _noneOf(List<wire.ChatImage> images) =>
      images.isEmpty ? null : images;

  /// The server's refusal comes as [Refused], in its words.
  @override
  Future<PageEntry> resolvePageNote(
    PageId id,
    String note, {
    String? sendId,
  }) async =>
      _madeOnPage(await _api.resolvePageNote(id.value, note, sendId: sendId));

  @override
  Future<void> setPageNotes(PageId id, PageNotes notes) =>
      _api.setPageNotes(id.value, switch (notes) {
        PageNotes.together => wire.PageNotes.together,
        PageNotes.atOnce => wire.PageNotes.atOnce,
      });

  @override
  Future<void> setNotesLine(PageId id, String line) =>
      _api.setNotesLine(id.value, line);

  @override
  Future<void> sendPageNotes(PageId id) => _api.sendPageNotes(id.value);

  /// The server's refusal comes as [Refused], in its words.
  @override
  Future<void> deletePageNote(PageId id, String note) =>
      _api.deletePageNote(id.value, note);

  /// The server's refusal comes as [Refused], in its words.
  @override
  Future<PageEntry> editPageNote(
    PageId id,
    String note,
    String words, {
    List<YourImage> images = const [],
    List<MessageChip> chips = const [],
    String? sendId,
    DraftPlace? box,
  }) async => _madeOnPage(
    await _pictures.sent(
      images,
      (images) => _api.editPageNote(
        id.value,
        note,
        words,
        images: _noneOf(images),
        chips: wireChipsOf(chips),
        sendId: sendId,
        box: _boxOf(box),
      ),
    ),
  );

  @override
  Future<void> seeAgentPage(PageId id, {int? version, int? upTo}) =>
      _api.seenPage(id.value, version: version, upTo: upTo);

  @override
  Future<void> readPageNote(PageId id, String note, {int? upTo}) =>
      _api.readPage(id.value, note, upTo: upTo);

  /// The server's refusal comes as [Refused], in its words.
  @override
  Future<PageId> openReview(ChatId chat) async {
    final row = await _api.openReview(chat.value);
    return PageId(
      row.id ?? (throw StateError('the server opened a review with no id')),
    );
  }

  /// After a drop, the server's snapshot gives the review again, whole,
  /// with the code its files had while its base and head are the same; a
  /// move of its state before it, or a kind the server adds later, changes
  /// nothing. A file's code (S116) comes as its language's server reads it,
  /// one read at another base or head than its own ([Review.endsOf]) left
  /// out. The server's answer that
  /// ends it, such as that it has no such review, comes as its error.
  @override
  Stream<Review> watchReview(PageId page) {
    Review? review;
    // What came of it before its files, and how far its code is (S875).
    late final _ReviewArrivals arrivals;
    // Whether the stream just opened has told nothing yet.
    var opens = true;
    // The review as the server told it at its last head, its files and its
    // commits with nothing the app read since: what the next head's move
    // goes onto (S665).
    Review? toldAt;
    // The blobs whose texts were asked and haven't come yet (S172).
    final textsAsked = <String>{};
    // Each file's code held, with its evidence: the base it was read
    // against and whether that base was exported as its read began (S161,
    // rule A).
    final evidence = <String, ({String base, bool resolved})>{};
    late final StreamController<Review> out;
    StreamSubscription<wire.ReviewEvent>? events;

    // Whether the server last announced the base of [path]'s file in [at]
    // exported ([ReviewState.resolvedBases]).
    bool announced(Review at, String path) {
      final file = at.files
          .where((file) => file.path == path || file.from == path)
          .firstOrNull;
      return file != null &&
          at.state.resolvedBases.contains(file.commitKey(at.endsOf(path).base));
    }

    // Each file's reads of its code (SPEC §12.5), by its path, at its ends
    // and the state of its base announced as each began: only the newest
    // lands, while they stand. One answered for them, kept or not, stands
    // until they move, so that it's asked again only then.
    final codeReads = KeyedReads<String>((path) {
      final shown = review;
      return shown == null
          ? null
          : (ends: shown.endsOf(path), resolved: announced(shown, path));
    });

    // Each file's reads of its changes' lines (S224), by its path, at its
    // ends: only the newest lands, while they stand; and of their commits
    // (S517), the same.
    final linesReads = KeyedReads<String>((path) => review?.endsOf(path));
    final commitsReads = KeyedReads<String>((path) => review?.endsOf(path));

    // Each commit's reads of its lens (S224), by its key, at its folder's
    // ends, as the review's commits name them: only the newest lands, while
    // they stand.
    final lensReads = KeyedReads<String>((key) {
      final commit = review?.commitOf(key);
      return commit == null
          ? null
          : (
              commit.folderKey,
              review?.folders
                  .where((folder) => folder.key == commit.folderKey)
                  .map((folder) => (folder.base, folder.at))
                  .firstOrNull,
              review?.base,
              review?.head,
            );
    });

    // Whether the server has no code of it yet, as its packages wait for your
    // word: none is asked for from then until they're prepared, when what
    // shows a file shows it again (S961).
    var codeWaits = false;

    // The one way a read of a file's code enters the store (S161,
    // review-speed/p3 A), whichever path brought it: kept only while its
    // ends are its file's and its evidence, the base it was read against
    // and whether that base was exported then, is what the server last
    // announced for that base. Any other read is kept nowhere and shown
    // nowhere. Whether it was kept.
    bool keep(wire.ReviewCode code) {
      final shown = review;
      if (shown == null ||
          shown.endsOf(code.path) != (base: code.base, head: code.head) ||
          code.baseResolved != announced(shown, code.path)) {
        return false;
      }
      review = shown.withCode(code.path, reviewCodeOf(code));
      evidence[code.path] = (base: code.base, resolved: code.baseResolved);
      return true;
    }

    void given(Review read) {
      if (identical(read, review)) return;
      review = read;
      if (!out.isClosed) out.add(read);
    }

    // The commits of the lines of the file at [path], read at its ends once
    // those lines stand, [lines], whichever came first (S517): the blame they
    // wait for never holds the lines. Those that fail leave the lines as they
    // are, and say nothing.
    void readCommits(String path, {Future<void>? lines}) {
      final read = commitsReads.begin(path);
      unawaited(
        _api.reviewChangeCommits(page.value, path).then((commits) async {
          await lines;
          final lands = read.lands;
          read.end();
          final shown = review;
          if (!lands || commits == null || shown == null) return;
          given(shown.withCommitsOf(reviewCommitsReadOf(commits)));
        }, onError: (Object _) => read.end()),
      );
    }

    void told(wire.ReviewEvent event) {
      final shown = review;
      // A server that tells steps tells one first, but of a review it brings
      // nothing in for: a chat's work, or a closed one, which holds no file.
      if (event.kind == wire.ReviewEventKind.coming) {
        _tellsReviewSteps = true;
      } else if (opens) {
        if (event.view case wire.ReviewView(
          source: wire.ReviewSource.pr,
          :final files,
        ) when files.isNotEmpty) {
          _tellsReviewSteps ??= false;
        }
      }
      opens = false;
      switch (event) {
        case wire.ReviewEvent(
          kind: wire.ReviewEventKind.coming,
          :final coming?,
        ):
          final came = reviewComingOf(coming);
          if (came == null) return;
          // A new commit of one that waits is brought in with it waiting still:
          // your word is given only as its packages are prepared, or as it's
          // ready and waits no more.
          final bringsIn = switch (coming.step) {
            wire.ReviewComingStep.fetch ||
            wire.ReviewComingStep.files ||
            wire.ReviewComingStep.folder => true,
            _ => false,
          };
          if (bringsIn && arrivals.last.coming?.waitsFor != null) return;
          final waited = codeWaits;
          codeWaits =
              came.waitsFor != null ||
              waited && came.step != ReviewComingStep.ready;
          // One on its way was asked before: none it answers lands.
          if (codeWaits && !waited) codeReads.dropAll();
          return arrivals.comes(coming: came);
        // What GitHub says of a PR before its files are in (S875).
        case wire.ReviewEvent(kind: wire.ReviewEventKind.github, :final github?)
            when shown == null:
          return arrivals.comes(github: reviewGitHubOf(github));
        case wire.ReviewEvent(kind: wire.ReviewEventKind.checks, :final checks?)
            when shown == null:
          return arrivals.comes(checks: reviewChecksOf(checks));
        // How it stands on GitHub, before them too (S1006).
        case wire.ReviewEvent(
              kind: wire.ReviewEventKind.standing,
              :final standing,
            )
            when shown == null:
          return arrivals.comes(pullStanding: pullStandingOf(standing));
        case wire.ReviewEvent(kind: wire.ReviewEventKind.closes, :final closes?)
            when shown == null:
          return arrivals.comes(
            closes: pullClosesOf(closes, elsewhere: event.closesElsewhere),
          );
        case wire.ReviewEvent(
          kind: wire.ReviewEventKind.snapshot || wire.ReviewEventKind.head,
          :final view?,
          :final state?,
        ):
          // A PR's own parts (S258) and its checks (S698) as a snapshot
          // last read them; a new head's event carries none, and they stay.
          final head = toldAt = reviewOf(view, state);
          review = head
              .keepingCodeOf(shown)
              .withGitHub(switch (event.github) {
                final github? => reviewGitHubOf(github),
                null => shown?.github,
              })
              .withChecks(switch (event.checks) {
                final checks? => reviewChecksOf(checks),
                null => shown?.checks,
              })
              .withPullStanding(
                pullStandingOf(event.standing) ?? shown?.pullStanding,
              )
              .withCloses(switch (event.closes) {
                final closes? => pullClosesOf(
                  closes,
                  elsewhere: event.closesElsewhere,
                ),
                null => shown?.closes ?? arrivals.last.closes,
              });
        // A new head, told by what moved of the view and of its state since
        // those told before it (S665).
        case wire.ReviewEvent(
              kind: wire.ReviewEventKind.headMoved,
              :final viewMove?,
              :final move?,
            )
            when shown != null:
          final before = toldAt!.standing(shown.state);
          final head = toldAt = reviewHeadMoved(before, viewMove, move);
          review = head
              .keepingCodeOf(shown, told: before)
              .withGitHub(shown.github)
              .withChecks(shown.checks)
              .withPullStanding(shown.pullStanding)
              .withCloses(shown.closes);
          // The commits of lines that stay were on their way at the ends
          // before: read again at these.
          for (final path in review!.written.coming) {
            if (!commitsReads.reading(path)) readCommits(path);
          }
        case wire.ReviewEvent(kind: wire.ReviewEventKind.state, :final state?)
            when shown != null:
          review = shown.standing(reviewStateOf(state));
        // What moved of its state since the one told before it (S626).
        case wire.ReviewEvent(kind: wire.ReviewEventKind.moved, :final move?)
            when shown != null:
          review = shown.standing(reviewStateMoved(shown.state, move));
        // A file's code at its own folder's ends, in a chat's work (S130),
        // through the one check.
        case wire.ReviewEvent(kind: wire.ReviewEventKind.code, :final code?):
          if (!keep(code)) return;
        // A PR's Conversation, GitHub's threads and your review begun on
        // GitHub, read again (S258).
        case wire.ReviewEvent(kind: wire.ReviewEventKind.github, :final github?)
            when shown != null:
          final given = shown.withGitHub(reviewGitHubOf(github));
          if (identical(given, shown)) return;
          review = given;
        // A PR's checks once they're read, a new commit's too, then what
        // moves of them (S698).
        case wire.ReviewEvent(kind: wire.ReviewEventKind.checks, :final checks?)
            when shown != null:
          final given = shown.withChecks(reviewChecksOf(checks));
          if (identical(given, shown)) return;
          review = given;
        case wire.ReviewEvent(
              kind: wire.ReviewEventKind.checksMoved,
              :final checksMove?,
            )
            when shown != null:
          final given = shown.withChecksMoved(reviewChecksMoveOf(checksMove));
          if (identical(given, shown)) return;
          review = given;
        // How its PR stands on GitHub, whole, as it moves (S1006).
        case wire.ReviewEvent(
              kind: wire.ReviewEventKind.standing,
              :final standing,
            )
            when shown != null:
          final given = shown.withPullStanding(pullStandingOf(standing));
          if (identical(given, shown)) return;
          review = given;
        // The issues a PR closes, as they move (S980).
        case wire.ReviewEvent(kind: wire.ReviewEventKind.closes, :final closes?)
            when shown != null:
          final given = shown.withCloses(
            pullClosesOf(closes, elsewhere: event.closesElsewhere),
          );
          if (identical(given, shown)) return;
          review = given;
        default:
          return;
      }
      if (!out.isClosed) out.add(review!);
    }

    // A file shown: its code asked at its ends until it comes, the
    // review's own stream taking it as a code event. A binary or generated
    // file has none (S160). A folded file's lines come only as its fold
    // opens (S202): its texts are never asked, and a change too long to
    // show whole has its code asked only as it's shown [opened], its fold's
    // lines read, never for its closed divider. Code held is current only while its base is the
    // file's and the state announces that base as its evidence says: one
    // read before its base was exported goes stale once the state names it,
    // and the next show asks again (S161, rule A).
    // A file shown: its texts at its ends, by their blobs, asked once each
    // until they come (S172), so that its folds and definitions open from
    // them, before their colours; a blob the server doesn't give is asked
    // again the next time it's shown.
    void showTexts(ReviewFile file) {
      final now = review!;
      final blobs = [
        for (final blob in [?file.oldBlob, ?file.newBlob])
          if (!now.texts.containsKey(blob) && textsAsked.add(blob)) blob,
      ];
      if (blobs.isEmpty) return;
      void came(Map<String, String> read) {
        textsAsked.removeAll(blobs);
        final shown = review;
        if (shown == null) return;
        final given = shown
            .withTexts(read)
            .withTextsFailed(blobs.where((blob) => !read.containsKey(blob)));
        if (identical(given, shown)) return;
        review = given;
        if (!out.isClosed) out.add(given);
      }

      unawaited(
        _api
            .reviewTexts(page.value, blobs)
            .then(
              (texts) => came({for (final text in texts) text.blob: text.text}),
              onError: (Object _) => came(const {}),
            ),
      );
    }

    // A file shown: its changes' lines, read for it alone at its ends until
    // they come (S224; review.md, *Code first*), bare, and their commits
    // read beside them, which go in once the lines stand (S517): the blame
    // they wait for never holds the lines. A folded file's are its fold's,
    // read as it opens. Lines that failed say why, and are asked again the
    // next time it's shown; those that came for other ends, as its folder
    // moved, are asked again then too. Commits that fail leave the lines
    // as they are, and say nothing.
    void showLines(ReviewFile file, {required bool again}) {
      if (file.folded || file.linesIn || linesReads.reading(file.path)) return;
      if (!again && review!.linesFailed.containsKey(file.path)) return;
      final read = linesReads.begin(file.path);
      given(review!.withLinesFailed(file.path, null));
      final lines = _api.reviewChanges(page.value, file.path);
      unawaited(
        lines.then(
          (changes) {
            final lands = read.lands;
            read.end();
            final shown = review;
            if (!lands || changes == null || shown == null) return;
            given(
              shown.withChangesOf(reviewChangesReadOf(changes), bare: true),
            );
          },
          onError: (Object error) {
            final lands = read.lands;
            read.end();
            final shown = review;
            if (!lands || shown == null) return;
            given(shown.withLinesFailed(file.path, error));
          },
        ),
      );
      readCommits(file.path, lines: lines.then((_) {}, onError: (Object _) {}));
    }

    // The commits asked for (S224), whose lenses are read together once
    // the frame that asked them is done, as many rows show at once, those
    // whose reading failed asked again among them; and those the server
    // answered none for, by what their folders were at then, asked again
    // only once their folders move.
    final lensesAsked = <String>{};
    final lensesAgain = <String>{};
    var lensesFlush = false;
    final lensesNone = <String, Object?>{};

    void readLenses() {
      lensesFlush = false;
      final now = review;
      if (now == null) return lensesAsked.clear();
      final keys = [
        for (final key in lensesAsked)
          if (now.commitOf(key) case final commit?
              when commit.changes == null &&
                  (!now.lensesFailed.containsKey(commit.key) ||
                      lensesAgain.contains(commit.key)) &&
                  !lensReads.reading(commit.key) &&
                  !(lensesNone.containsKey(commit.key) &&
                      lensesNone[commit.key] == lensReads.atOf(commit.key)))
            commit.key,
      ];
      lensesAsked.clear();
      lensesAgain.clear();
      if (keys.isEmpty) return;
      final reads = [for (final key in keys) lensReads.begin(key)];
      given(now.withLensesFailed(keys, null));
      // The keys whose reads land, each read ended.
      List<String> ended() {
        final landed = [
          for (final read in reads)
            if (read.lands) read.key,
        ];
        for (final read in reads) {
          read.end();
        }
        return landed;
      }

      unawaited(
        _api
            .reviewCommitChanges(page.value, keys)
            .then(
              (lenses) {
                final landed = ended().toSet();
                final shown = review;
                if (shown == null) return;
                final told = {for (final lens in lenses) lens.commit};
                for (final key in landed) {
                  if (!told.contains(key)) {
                    lensesNone[key] = lensReads.atOf(key);
                  }
                }
                given(
                  shown.withLenses([
                    for (final lens in lenses)
                      if (landed.contains(lens.commit)) reviewLensOf(lens),
                  ]),
                );
              },
              onError: (Object error) {
                final landed = ended();
                final shown = review;
                if (shown == null) return;
                given(shown.withLensesFailed(landed, error));
              },
            ),
      );
    }

    void showCommits(Iterable<String> keys, bool again) {
      if (review == null) return;
      lensesAsked.addAll(keys);
      if (again) lensesAgain.addAll(keys);
      if (lensesFlush) return;
      lensesFlush = true;
      scheduleMicrotask(readLenses);
    }

    void show(String path, bool opened, bool again) {
      final now = review;
      if (now == null) return;
      final file = now.files.where((file) => file.path == path).firstOrNull;
      if (file == null || file.binary) return;
      showLines(file, again: again);
      if (file.generated) return;
      if (!file.folded) {
        showTexts(file);
      } else if (!opened) {
        return;
      }
      if (codeWaits) return;
      final base = now.endsOf(path).base;
      final resolved = announced(now, path);
      if (now.code.containsKey(path) &&
          evidence[path] == (base: base, resolved: resolved)) {
        return;
      }
      // Asked once for these ends and this announcement: a response that
      // came for them, current or not, is asked again only once they move.
      if (codeReads.reading(path)) return;
      final read = codeReads.begin(path);
      unawaited(
        _api.reviewCode(page.value, path).then((code) {
          // None yet, or none: asked again the next time it's shown. One
          // the check refuses waits for the announcement to move.
          if (code == null) return read.end();
          if (!read.lands) return;
          told(wire.ReviewEvent(kind: wire.ReviewEventKind.code, code: code));
        }, onError: (Object _) => read.end()),
      );
    }

    out = StreamController<Review>(
      onListen: () {
        (_reviewShows[page] ??= {}).add(show);
        (_reviewCommitShows[page] ??= {}).add(showCommits);
        arrivals = _arrivalsOf(page)..begins();
        events = _watched(() {
          opens = true;
          return _api.watchReview(page.value);
        }).listen(told, onError: out.addError, onDone: out.close);
      },
      onCancel: () {
        _reviewShows[page]?.remove(show);
        if (_reviewShows[page]?.isEmpty ?? false) _reviewShows.remove(page);
        _reviewCommitShows[page]?.remove(showCommits);
        if (_reviewCommitShows[page]?.isEmpty ?? false) {
          _reviewCommitShows.remove(page);
        }
        _letGo(page, arrivals);

        return events?.cancel();
      },
    );
    return out.stream;
  }

  @override
  bool? get tellsReviewSteps => _tellsReviewSteps;
  bool? _tellsReviewSteps;

  /// What came of each review that something reads, or hears the coming of,
  /// by its page.
  final _reviewArrivals = <PageId, _ReviewArrivals>{};

  /// Review [page]'s, held until it's let go ([_letGo]).
  _ReviewArrivals _arrivalsOf(PageId page) =>
      (_reviewArrivals[page] ??= _ReviewArrivals())..holds += 1;

  void _letGo(PageId page, _ReviewArrivals arrivals) {
    if (--arrivals.holds > 0) return;
    _reviewArrivals.remove(page);
    unawaited(arrivals.told.close());
  }

  @override
  Stream<ReviewArrival> watchReviewArrival(PageId page) =>
      Stream.multi((listener) {
        final arrivals = _arrivalsOf(page);
        listener.add(arrivals.last);
        final heard = arrivals.told.stream.listen(listener.add);
        listener.onCancel = () {
          _letGo(page, arrivals);
          return heard.cancel();
        };
      });

  /// Each review's streams' shows of a file ([showReviewFile]), by its
  /// page.
  final _reviewShows =
      <PageId, Set<void Function(String path, bool opened, bool again)>>{};

  @override
  void showReviewFile(
    PageId page,
    String path, {
    bool opened = false,
    bool again = false,
  }) {
    for (final show in [...?_reviewShows[page]]) {
      show(path, opened, again);
    }
  }

  /// Each review's streams' asks of its commits' lenses
  /// ([showReviewCommits]), by its page.
  final _reviewCommitShows =
      <PageId, Set<void Function(Iterable<String> commits, bool again)>>{};

  @override
  void showReviewCommits(
    PageId page,
    Iterable<String> commits, {
    bool again = false,
  }) {
    for (final show in [...?_reviewCommitShows[page]]) {
      show(commits, again);
    }
  }

  /// By their numbers, as [_keyedRows] holds them (S556); a row of a lane
  /// the app doesn't know changes nothing. The copy's reach of GitHub
  /// ([_CopyReach]) comes beside them, as the snapshot and each reach tell
  /// it (S672). Each snapshot, the first and one after a drop, says it lists
  /// them all ([PullRequests.relisted]). The server's refusal, as with no gh
  /// login, comes as the stream's error.
  @override
  Stream<PullRequests> watchPullRequests(ProjectId project) => Stream.multi((
    listener,
  ) {
    final reach = _CopyReach();
    var relisted = false;
    final pulls = _keyedRows(
      _watched(() => _api.watchPullRequests(project.value)),
      keyOf: (PullRequest row) => row.number,
      moveOf: (event) {
        relisted = event.kind == wire.PullRequestEventKind.snapshot;
        switch (event) {
          case wire.PullRequestEvent(kind: wire.PullRequestEventKind.snapshot):
            reach.told(readAt: event.readAt, reached: event.reached);
            return _RowsSnapshot(
              [
                for (final row in event.rows ?? const <wire.PullRequestRow>[])
                  ?pullRequestOf(row),
              ],
              repository: event.repository,
              read: reach.stands,
            );
          case wire.PullRequestEvent(
            kind: wire.PullRequestEventKind.changed,
            :final row?,
          ):
            return switch (pullRequestOf(row)) {
              final shown? => _RowChanged(shown),
              null => null,
            };
          case wire.PullRequestEvent(
            kind: wire.PullRequestEventKind.removed,
            :final number?,
          ):
            return _RowRemoved(number);
          case wire.PullRequestEvent(kind: wire.PullRequestEventKind.read):
            return const _RowsRead();
          case wire.PullRequestEvent(kind: wire.PullRequestEventKind.reach):
            reach.told(readAt: event.readAt, reached: event.reached);
            return const _RowsBeside(read: true);
          default:
            return null;
        }
      },
      told: (rows, {required read, repository}) => PullRequests(
        rows,
        read: read,
        repository: repository,
        readAt: reach.readAt,
        reached: reach.reached,
        relisted: relisted,
      ),
    ).listen(listener.add, onError: listener.addError, onDone: listener.close);
    listener.onCancel = pulls.cancel;
  });

  @override
  Future<List<RepositoryPulls>> openPulls(ProjectId project) async => [
    for (final each in await _api.openPulls(project.value))
      RepositoryPulls(each.repository, open: each.open),
  ];

  @override
  Future<Project> pickGitHub(ProjectId project, String repository) async =>
      projectOfView(await _api.pickGitHub(project.value, repository));

  @override
  Future<void> pinPullRequest(
    ProjectId project,
    int number, {
    required bool pinned,
  }) => _api.pinPullRequest(project.value, number, pinned);

  @override
  Future<void> ignorePullRequest(
    ProjectId project,
    int number, {
    required bool ignored,
  }) => _api.ignorePullRequest(project.value, number, ignored);

  @override
  Future<void> movePull(PullPlace on, PullAct act, {String? word}) =>
      _api.movePull(wirePullPlace(on), wirePullAct(act), word: word);

  @override
  Future<void> askForReview(
    PullPlace on, {
    List<String> people = const [],
    List<String> teams = const [],
  }) => _api.askForReview(wirePullPlace(on), people, teams);

  @override
  Future<void> takeAskBack(PullPlace on, String name, {required bool team}) =>
      _api.takeAskBack(
        wirePullPlace(on),
        team ? const [] : [name],
        team ? [name] : const [],
      );

  @override
  Future<List<PullPerson>> pullPeople(PullPlace on, String find) async =>
      List.unmodifiable(
        (await _api.pullPeople(wirePullPlace(on), find)).map(pullPersonOf),
      );

  @override
  Future<AgentPage> openPull(ProjectId project, int number) async =>
      _givenPageOf(await _api.openPull(project.value, number));

  @override
  Future<void> setReviewAsk(PageId page, String ask) =>
      _api.setReviewAsk(page.value, ask);

  @override
  Future<AgentPage> giveReview(
    PageId page,
    ChatId chat,
    String ask, {
    List<MessageChip> chips = const [],
    bool keepAsk = true,
    String? check,
    String? sendId,
    DraftPlace? box,
  }) async => _givenPageOf(
    await _api.giveReview(
      page.value,
      chat.value,
      ask,
      chips: wireChipsOf(chips),
      keepAsk: keepAsk,
      check: check,
      sendId: sendId,
      box: _boxOf(box),
    ),
  );

  @override
  Future<ChatId> startReviewer(
    PageId page, {
    required AgentKind kind,
    required String ask,
    required String seed,
    String? role,
    String? model,
    String? effort,
    List<MessageChip> chips = const [],
    bool keepAsk = true,
    String? check,
    String? sendId,
    DraftPlace? box,
  }) async {
    // The server sets its folder, its name and its message, from the ask
    // as the box has it (S567).
    final agent = await _api.startReviewer(
      page.value,
      wire.LaunchRequest(
        kind: wireKindOf(kind),
        cwd: '',
        task: ask,
        chips: wireChipsOf(chips),
        avatarSeed: seed,
        role: role,
        model: model,
        effort: effort,
      ),
      keepAsk: keepAsk,
      check: check,
      sendId: sendId,
      box: _boxOf(box),
    );
    return _started(agent);
  }

  @override
  Future<AgentPage> takeReviewBack(PageId page) async =>
      _givenPageOf(await _api.takeReviewBack(page.value));

  /// The page a review's call answers with, as the app lists it.
  static AgentPage _givenPageOf(wire.Page row) =>
      agentPageOf(row) ?? (throw StateError('a page with no id'));

  /// The list as the server tells it, whole, each time it moves (S556); a
  /// login of a place the app doesn't know is passed by. The server's
  /// refusal comes as the stream's error.
  @override
  Stream<List<Collaborator>> watchCollaborators(ProjectId project) =>
      _watched(() => _api.watchCollaborators(project.value)).expand(
        (event) => switch (event) {
          wire.CollaboratorsEvent(
            kind: wire.CollaboratorsEventKind.list,
            :final collaborators?,
          ) =>
            [
              List<Collaborator>.unmodifiable([
                for (final collaborator in collaborators)
                  ?collaboratorOf(collaborator),
              ]),
            ],
          _ => const <List<Collaborator>>[],
        },
      );

  @override
  Future<void> addCollaborator(ProjectId project, String login) =>
      _api.addCollaborator(project.value, login);

  @override
  Future<void> removeCollaborator(ProjectId project, String login) =>
      _api.removeCollaborator(project.value, login);

  /// Nothing from a server before S976, which reads none.
  @override
  Stream<SubagentsNow> watchSubagents(ChatId chat) =>
      _watched(() => _api.watchSubagents(chat.value))
          .handleError((Object _) {}, test: (error) => error is ServerLacks)
          .map(subagentsNowOf);

  @override
  Stream<ChatOn> watchOn(ChatId chat) =>
      _watched(() => _api.watchOn(chat.value))
          .map(chatOnOf)
          .transform(
            StreamTransformer.fromHandlers(
              handleError: (error, stack, sink) => error is ServerLacks
                  ? sink.add(ChatOn.nothing)
                  : sink.addError(error, stack),
            ),
          );

  @override
  Future<void> unlink(ChatId chat, String repository, int number) =>
      _api.unlink(chat.value, repository, number);

  @override
  Stream<SubagentRunChange> watchSubagentRun(ChatId chat, String id) =>
      _watched(
        () => _api.watchSubagent(chat.value, id),
      ).expand(subagentRunChangesOf);

  @override
  Future<ThreadPage> subagentRunPage(
    ChatId chat,
    String id,
    String before,
  ) async => pageOf(await _api.subagentPage(chat.value, id, before: before));

  /// The server ends it once the command has.
  @override
  Stream<CommandRun> watchCommandRun(ChatId chat, String id) => _watched(
    () => _api.watchCommand(chat.value, id),
    last: (told) => told.end != null,
  ).map(commandRunOf);

  @override
  Stream<List<Routine>> watchRoutines(ProjectId? project) => _keyedRows(
    _watched(() => _api.watchRoutines(project?.value)),
    keyOf: (Routine routine) => routine.id,
    moveOf: _routineMoveOf,
    told: (rows, {required read, repository}) => rows,
  );

  /// The server's `routines.watchWith` (S745), opened again as it drops;
  /// null once from a server from before it.
  @override
  Stream<List<Routine>?> watchRoutinesWith(ChatId chat) => _keyedRows(
    _watched(
      () => _api.watchRoutinesWith(chat.value),
      last: (event) => event == null,
    ),
    keyOf: (Routine routine) => routine.id,
    moveOf: (event) =>
        event == null ? const _RowsUntold() : _routineMoveOf(event),
    told: (rows, {required read, repository}) => rows,
    untold: () => null,
  );

  /// What [event] moved of the routines it tells of, by their ids; null for
  /// one with no id, or of a kind the app doesn't know.
  static _RowsMove<RoutineId, Routine>? _routineMoveOf(
    wire.RoutinesEvent event,
  ) => switch (event) {
    wire.RoutinesEvent(
      kind: wire.RoutinesEventKind.snapshot,
      :final routines?,
    ) =>
      _RowsSnapshot([for (final routine in routines) ?routineOf(routine)]),
    wire.RoutinesEvent(kind: wire.RoutinesEventKind.changed, :final routine?) =>
      switch (routineOf(routine)) {
        final changed? => _RowChanged(changed),
        null => null,
      },
    wire.RoutinesEvent(
      kind: wire.RoutinesEventKind.removed,
      :final routineId?,
    ) =>
      _RowRemoved(RoutineId(routineId)),
    _ => null,
  };

  @override
  Future<void> setRoutineActive(RoutineId routine, {required bool active}) =>
      _api.setRoutineActive(routine.value, active);

  @override
  Future<void> deleteRoutine(RoutineId routine) =>
      _api.deleteRoutine(routine.value);

  @override
  Future<void> undeleteRoutine(RoutineId routine) =>
      _api.undeleteRoutine(routine.value);

  /// By their numbers, as [_keyedRows] holds them (S579), with each tab's
  /// look and the copy's reach of GitHub ([_CopyReach]) beside them, as the
  /// snapshot, a look and each reach tell them, and the repository the
  /// snapshot names;
  /// a row of a group the app doesn't know changes nothing. Read once a
  /// reach comes after the snapshot. The server's refusal, as with no
  /// repository on GitHub, comes as the stream's error.
  @override
  Stream<ProjectIssues> watchIssues(ProjectId project) => Stream.multi((
    listener,
  ) {
    var looks = const IssueLooks();
    final reach = _CopyReach();
    final issues = _keyedRows(
      _watched(() => _api.watchIssues(project.value)),
      keyOf: (ProjectIssue row) => row.number,
      moveOf: (event) {
        switch (event) {
          case wire.IssuesEvent(kind: wire.IssuesEventKind.snapshot):
            if (event.looks case final told?) looks = issueLooksOf(told);
            reach.told(readAt: event.readAt, reached: event.reached);
            return _RowsSnapshot(
              [
                for (final row in event.rows ?? const <wire.IssueRow>[])
                  ?projectIssueOf(row),
              ],
              repository: event.repository,
              read: reach.stands,
            );
          case wire.IssuesEvent(
            kind: wire.IssuesEventKind.changed,
            :final row?,
          ):
            return switch (projectIssueOf(row)) {
              final shown? => _RowChanged(shown),
              null => null,
            };
          case wire.IssuesEvent(
            kind: wire.IssuesEventKind.removed,
            :final number?,
          ):
            return _RowRemoved(number);
          case wire.IssuesEvent(
            kind: wire.IssuesEventKind.looked,
            looks: final told?,
          ):
            looks = issueLooksOf(told);
            return const _RowsBeside();
          case wire.IssuesEvent(kind: wire.IssuesEventKind.reach):
            reach.told(readAt: event.readAt, reached: event.reached);
            return const _RowsBeside(read: true);
          default:
            return null;
        }
      },
      told: (rows, {required read, repository}) => ProjectIssues(
        rows,
        repository: repository,
        looks: looks,
        read: read,
        readAt: reach.readAt,
        reached: reach.reached,
      ),
    ).listen(listener.add, onError: listener.addError, onDone: listener.close);
    listener.onCancel = issues.cancel;
  });

  @override
  Future<void> lookedAtIssues(ProjectId project, IssueTab tab, DateTime upTo) =>
      _api.lookedAtIssues(project.value, wireIssueTabOf(tab), upTo);

  /// Each where the server told, the latest first; one of a place the app
  /// doesn't know is passed by. A server from before S1020 looks in the one tab,
  /// and says nothing of the others.
  @override
  Future<IssuesFound> findIssues(
    ProjectId project,
    IssueTab tab,
    String words,
  ) async {
    final within = wireIssueTabOf(tab);
    try {
      return issuesFoundOf(
        await _api.findAllIssues(project.value, within, words),
      );
    } on ServerLacks {
      final found = await _api.findIssues(project.value, within, words);
      return IssuesFound(
        List.unmodifiable([for (final one in found) ?issueFoundOf(one)]),
      );
    }
  }

  @override
  Future<void> giveIssue(
    ProjectId project,
    int number,
    ChatId chat,
    String ask, {
    List<MessageChip> chips = const [],
    String? sendId,
    DraftPlace? box,
  }) => _api.giveIssue(
    project.value,
    number,
    chat.value,
    ask,
    chips: wireChipsOf(chips),
    sendId: sendId,
    box: _boxOf(box),
  );

  /// The new chat comes on the chats' watch, and the issue's link to it on
  /// [watchIssues].
  @override
  Future<void> startIssueCoordinator(
    ProjectId project,
    int number, {
    required AgentKind kind,
    required String ask,
    required String seed,
    String? role,
    String? model,
    String? effort,
    List<MessageChip> chips = const [],
    IssueFirstNote? note,
    String? sendId,
    DraftPlace? box,
  }) => _pictures.sent(
    note?.images ?? const [],
    (images) => _api.startIssueCoordinator(
      project.value,
      number,
      // The server sets its folder, its name and its message, from the ask as
      // the box has it (S579).
      wire.LaunchRequest(
        kind: wireKindOf(kind),
        cwd: '',
        task: ask,
        chips: wireChipsOf(chips),
        avatarSeed: seed,
        role: role,
        model: model,
        effort: effort,
      ),
      element: note?.path,
      text: note?.words,
      words: wireQuotedOf(note?.quoted),
      images: _noneOf(images),
      chips: wireChipsOf(note?.chips ?? const []),
      draft: note?.drafts,
      sendId: sendId,
      box: _boxOf(box),
      takes: _takes(box),
    ),
  );

  @override
  Future<void> takeIssueBack(ProjectId project, int number) =>
      _api.takeIssueBack(project.value, number);

  /// The issue's glance as the server reads it from GitHub, then again as
  /// it or your reply moves (S569), or as GitHub goes out of reach and comes
  /// back (S986; [_CopyReach]). After a drop, the server's watch gives it
  /// again whole.
  @override
  Stream<IssueGlance> watchIssue(
    ProjectId project,
    int number, {
    String? repository,
  }) {
    final reach = _CopyReach();
    return _watched(
      () => _api.watchIssue(project.value, number, repository: repository),
    ).map((issue) {
      reach.told(readAt: issue.readAt, reached: issue.reached);
      return issueGlanceOf(issue, outOfReachSince: reach.since);
    });
  }

  @override
  Future<String?> replyToIssue(
    ProjectId project,
    int number,
    String words, {
    bool joins = false,
    String? repository,
    DraftPlace? box,
  }) => _api.replyToIssue(
    project.value,
    number,
    words,
    joins: joins,
    repository: repository,
    box: _boxOf(box),
    takes: _takes(box),
  );

  @override
  Future<IssuePostSheet> issuePostSheet(
    ProjectId project,
    int number, {
    String? repository,
  }) async => issuePostSheetOf(
    await _api.issuePostSheet(project.value, number, repository: repository),
  );

  /// Answered once GitHub took it, or refused it in GitHub's words or the
  /// server's (S569).
  @override
  Future<void> postIssueReply(
    ProjectId project,
    int number, {
    required String words,
    String? repository,
  }) =>
      _api.postIssueReply(project.value, number, words, repository: repository);

  /// A server from before S591 keeps no place in an issue.
  @override
  Future<void> seenIssue(ProjectId project, int number, int upTo) async {
    try {
      await _api.seenIssue(project.value, number, upTo);
    } on ServerLacks {
      return;
    }
  }

  @override
  Future<AgentPage> openIssue(ProjectId project, int number) async =>
      agentPageOf(await _api.openIssue(project.value, number)) ??
      (throw StateError("the server gave an issue's page with no id"));

  @override
  Future<PageEntry> noteToIssue(
    ProjectId project,
    int number,
    ChatId chat, {
    required String path,
    required String words,
    QuotedWords? quoted,
    List<YourImage> images = const [],
    List<MessageChip> chips = const [],
    bool drafts = false,
    String? sendId,
    DraftPlace? box,
  }) async => _madeOnPage(
    await _pictures.sent(
      images,
      (images) => _api.noteToIssue(
        project.value,
        number,
        chat.value,
        path,
        words,
        words: wireQuotedOf(quoted),
        images: _noneOf(images),
        chips: wireChipsOf(chips),
        draft: drafts,
        sendId: sendId,
        box: _boxOf(box),
        takes: _takes(box),
      ),
    ),
  );

  @override
  Future<ChatDraft> setIssueDraft(
    ProjectId project,
    int number,
    String text, {
    bool note = false,
    String? repository,
    List<DraftImage> images = const [],
    List<MessageChip> chips = const [],
    String? extra,
    DraftTyped? typed,
  }) async => draftOf(
    await _api.setIssueDraft(
      project.value,
      number,
      text,
      note: note,
      repository: repository,
      images: wireDraftImagesOf(images),
      chips: wireChipsOf(chips) ?? const [],
      extra: extra,
      typedAgo: typed?.ago,
      typedOver: typed?.over,
      write: wireDraftWriteOf(typed?.write),
    ),
  );

  @override
  Future<PageEntry> askIssueDraft(
    ProjectId project,
    int number,
    String? note,
    String words, {
    List<MessageChip> chips = const [],
    String? sendId,
    DraftPlace? box,
  }) async => _madeOnPage(
    await _api.askIssueDraft(
      project.value,
      number,
      note,
      words,
      chips: wireChipsOf(chips),
      sendId: sendId,
      box: _boxOf(box),
      keepsDraft: note == null ? _keepsDraft(issueNotePath, box) : null,
      takes: _takes(box),
    ),
  );

  /// By their keys, as [_keyedRows] holds them (S709); a row of a kind the
  /// server adds later changes nothing.
  @override
  Stream<List<Unposted>> watchUnposted(ProjectId project) => _keyedRows(
    _watched(() => _api.watchUnposted(project.value)),
    keyOf: (Unposted row) => row.key,
    moveOf: (event) => switch (event) {
      wire.UnpostedEvent(kind: wire.UnpostedEventKind.snapshot) =>
        _RowsSnapshot([
          for (final row in event.rows ?? const <wire.UnpostedRow>[])
            ?unpostedOf(row),
        ]),
      wire.UnpostedEvent(kind: wire.UnpostedEventKind.changed, :final row?) =>
        switch (unpostedOf(row)) {
          final shown? => _RowChanged(shown),
          null => null,
        },
      wire.UnpostedEvent(kind: wire.UnpostedEventKind.removed, :final key?) =>
        _RowRemoved(key),
      _ => null,
    },
    told: (rows, {required read, repository}) => rows,
  );

  @override
  Future<String> dropUnposted(String key) => _api.dropUnposted(key);

  /// A server from before A670 discards it, with nothing to bring it back by.
  @override
  Future<String?> dropDraft(PageId page, String note) async {
    try {
      return await _api.dropDraft(page.value, note);
    } on ServerLacks {
      await _api.discardDraft(page.value, note);
      return null;
    }
  }

  /// As [dropDraft] with a server from before A670.
  @override
  Future<String?> dropIssueReply(
    ProjectId project,
    int number, {
    String? repository,
  }) async {
    try {
      return await _api.dropIssueReply(
        project.value,
        number,
        repository: repository,
      );
    } on ServerLacks {
      await _api.discardIssueReply(
        project.value,
        number,
        repository: repository,
      );
      return null;
    }
  }

  @override
  Future<void> restoreUnposted(String dropped) => _api.restoreUnposted(dropped);

  @override
  Future<void> keepIssueBox(
    ProjectId project,
    int number, {
    String? repository,
  }) => _api.replyFromBox(project.value, number, repository: repository);

  /// By their keys, as [_keyedRows] holds them (S159); a row of a kind the
  /// server adds later changes nothing.
  @override
  Stream<WorkRows> watchWork(ProjectId project) => _keyedRows(
    _watched(() => _api.watchWork(project.value)),
    keyOf: (WorkRow row) => row.key,
    moveOf: (event) => switch (event) {
      wire.WorkEvent(kind: wire.WorkEventKind.snapshot) => _RowsSnapshot([
        for (final row in event.rows ?? const <wire.WorkRow>[]) ?workRowOf(row),
      ]),
      wire.WorkEvent(kind: wire.WorkEventKind.changed, :final row?) =>
        switch (workRowOf(row)) {
          final shown? => _RowChanged(shown),
          null => null,
        },
      wire.WorkEvent(kind: wire.WorkEventKind.removed, :final key?) =>
        _RowRemoved(key),
      wire.WorkEvent(kind: wire.WorkEventKind.read) => const _RowsRead(),
      _ => null,
    },
    told: (rows, {required read, repository}) => WorkRows(rows, read: read),
  );

  /// A list's rows as a keyed stream of the server's tells them (S159,
  /// S556), by their keys ([keyOf]): a changed row keeps its place, and a
  /// new one comes last. A snapshot gives them again, whole, as after a
  /// drop, not read until its `read` comes, unless it says so itself, and
  /// of the repository it names, where it names one (S673); an event
  /// [moveOf] reads as
  /// none, of a kind or a row the app doesn't know, changes nothing. A
  /// move beside them ([_RowsBeside]) tells them again as they stand, and
  /// a server that can't tell them ([_RowsUntold]) gives [untold]. Each
  /// move that changed them is told whole ([told]), its list unmodifiable;
  /// the server's error is the stream's, and so is its end.
  ///
  /// Those a phone keeps (A619) stand first, as [kept] gives them, until the
  /// server tells its own; and each move of the server's goes to [keep] ahead
  /// of the window, the rows as it left them: the phone keeps what the window
  /// has, whatever told it.
  static Stream<T> _keyedRows<E, K, R, T>(
    Stream<E> events, {
    required K Function(R row) keyOf,
    required _RowsMove<K, R>? Function(E event) moveOf,
    required T Function(List<R> rows, {required bool read, String? repository})
    told,
    T Function()? untold,
    void Function(void Function(List<R> rows) stand)? kept,
    void Function(Map<K, R> rows)? keep,
  }) => Stream.multi((listener) {
    final rows = <K, R>{};
    var read = false;
    String? of;
    void hold(List<R> all) => rows
      ..clear()
      ..addAll({for (final row in all) keyOf(row): row});
    void tell() => listener.add(
      told(List.unmodifiable(rows.values), read: read, repository: of),
    );
    kept?.call((kept) {
      if (listener.isClosed) return;
      hold(kept);
      tell();
    });
    final changes = events.listen(
      (event) {
        switch (moveOf(event)) {
          case _RowsSnapshot(
            rows: final snapshot,
            :final repository,
            read: final stands,
          ):
            read = stands;
            of = repository;
            hold(snapshot);
          case _RowChanged(:final row):
            rows[keyOf(row)] = row;
          case _RowRemoved(:final key):
            if (rows.remove(key) == null) return;
          case _RowsRead():
            if (read) return;
            read = true;
          case _RowsBeside(read: final ends):
            if (ends) read = true;
          case _RowsUntold():
            if (untold != null) listener.add(untold());
            return;
          case null:
            return;
        }
        keep?.call(rows);
        tell();
      },
      onError: listener.addError,
      onDone: listener.close,
    );
    listener.onCancel = changes.cancel;
  });

  @override
  Future<void> markReview(PageId page, List<String> changes, bool marked) =>
      _api.markReview(page.value, changes, marked);

  @override
  Future<void> markReviewFile(PageId page, String path, bool marked) =>
      _api.markReviewFile(page.value, path, marked);

  @override
  Future<void> markReviewCommit(PageId page, String sha, bool marked) =>
      _api.markReviewCommit(page.value, sha, marked);

  @override
  Future<ReviewTests> reviewTests(PageId page) async =>
      reviewTestsOf(await _api.reviewTests(page.value));

  @override
  Future<void> markReviewTests(
    PageId page,
    String path,
    List<String> calls,
    bool marked,
  ) => _api.markReviewTests(page.value, path, calls, marked);

  @override
  Future<void> seeReview(
    PageId page, {
    String? folder,
    Map<String, String>? heads,
  }) => _api.seenReview(page.value, folder: folder, heads: heads);

  @override
  Future<void> reopenReview(PageId page) => _api.reopenReview(page.value);

  @override
  Future<void> openedReview(PageId page) => _api.openedReview(page.value);

  @override
  Future<void> seenReviewGitHub(PageId page, DateTime upTo) =>
      _api.seenReviewGitHub(page.value, upTo);

  @override
  Future<ReviewChangesRead?> reviewChanges(PageId page, String path) async =>
      switch (await _api.reviewChanges(page.value, path)) {
        final read? => reviewChangesReadOf(read),
        null => null,
      };

  @override
  Future<ReviewCommitsRead?> reviewChangeCommits(
    PageId page,
    String path,
  ) async => switch (await _api.reviewChangeCommits(page.value, path)) {
    final read? => reviewCommitsReadOf(read),
    null => null,
  };

  @override
  Future<ReviewLinesRead> reviewLines(
    PageId page,
    String path,
    CodeSide side,
    int from,
    int to,
  ) async {
    final read = await _api.reviewLines(
      page.value,
      path,
      wireSideOf(side),
      from,
      to,
    );
    return (
      first: read.first,
      lines: read.lines,
      head: read.head,
      tokens: codeTokensOf(read.tokens),
    );
  }

  @override
  Future<List<ReviewDefinition>> reviewDefinition(
    PageId page,
    String path,
    CodeSide side,
    int line,
    int start,
  ) async => [
    for (final place in await _prepared(
      _api.reviewDefinition(page.value, path, wireSideOf(side), line, start),
    ))
      reviewPlaceOf(place),
  ];

  /// What [asked] of a review's code answers, or [PackagesNotPrepared] where
  /// its packages wait for your word.
  static Future<T> _prepared<T>(Future<T> asked) async {
    try {
      return await asked;
    } on RefusedByServer catch (refused) {
      if (refused.kind != wire.AgentErrorKind.unprepared) rethrow;
      throw PackagesNotPrepared(refused.reason);
    }
  }

  @override
  Future<List<CodeUse>> reviewUses(
    CodeUses uses,
    PageId page,
    String path,
    CodeSide side,
    int line,
    int start,
  ) async => [
    for (final place in await _prepared(
      switch (uses) {
        CodeUses.usages => _api.reviewUsages,
        CodeUses.implementations => _api.reviewImplementations,
      }(page.value, path, wireSideOf(side), line, start),
    ))
      codeUseOf(place),
  ];

  /// Nothing while its packages wait for your word: the pointer that rests on
  /// a name asks for nothing to be said.
  @override
  Future<String?> reviewHover(
    PageId page,
    String path,
    CodeSide side,
    int line,
    int start, {
    String? commit,
  }) async {
    try {
      return await _prepared(
        _api.reviewHover(
          page.value,
          path,
          wireSideOf(side),
          line,
          start,
          commit: commit,
        ),
      );
    } on PackagesNotPrepared {
      return null;
    }
  }

  /// Read ahead under this device's key, as the cursor moves: the server
  /// gives up the one before it (S198; SPEC §12.5).
  @override
  Future<List<CodePlace>> reviewPlaces(
    PageId page,
    String path,
    CodeSide side,
    int line,
    int start,
  ) async => [
    for (final place in await _api.reviewPlaces(
      page.value,
      path,
      wireSideOf(side),
      line,
      start,
      ahead: _aheadKey,
    ))
      codePlaceOf(place),
  ];

  @override
  Future<List<CodeFound>> reviewSymbolsNamed(
    PageId page,
    String words, {
    String? folder,
  }) async => [
    for (final found in await _api.reviewSymbolsNamed(
      page.value,
      words,
      ahead: _aheadKey,
      folder: folder,
    ))
      (
        name: found.name,
        kind: found.kind,
        container: found.container,
        place: codeUseOf(found.place),
      ),
  ];

  /// The server's refusal comes as [Refused], in its words.
  @override
  Future<PageEntry> askReviewSummary(
    PageId page,
    String words, {
    String? sendId,
    DraftPlace? box,
  }) async => _madeOnPage(
    await _api.askReviewSummary(
      page.value,
      words,
      sendId: sendId,
      box: _boxOf(box),
    ),
  );

  /// The server's refusal comes as [Refused], in its words.
  @override
  Future<PageEntry> noteOnGitHub(
    PageId page,
    int thread,
    String words, {
    required bool draft,
    List<YourImage> images = const [],
    List<MessageChip> chips = const [],
    String? sendId,
    DraftPlace? box,
  }) async => _madeOnPage(
    await _pictures.sent(
      images,
      (images) => _api.noteOnGitHub(
        page.value,
        thread,
        words,
        draft,
        images: _noneOf(images),
        chips: wireChipsOf(chips),
        sendId: sendId,
        box: _boxOf(box),
      ),
    ),
  );

  /// The server's refusal comes as [Refused], in its words.
  @override
  Future<PageEntry> askDraft(
    PageId page,
    String note,
    String words, {
    List<MessageChip> chips = const [],
    String? sendId,
    DraftPlace? box,
  }) async => _madeOnPage(
    await _api.askDraft(
      page.value,
      note,
      words,
      chips: wireChipsOf(chips),
      sendId: sendId,
      box: _boxOf(box),
    ),
  );

  /// The server's refusal comes as [Refused], in its words.
  @override
  Future<PageEntry> editDraft(
    PageId page,
    String note,
    String words, {
    String? adds,
    String? sendId,
    DraftPlace? box,
  }) async => _madeOnPage(
    await _api.editDraft(
      page.value,
      note,
      words,
      adds: adds,
      sendId: sendId,
      box: _boxOf(box),
    ),
  );

  /// The server's refusal comes as [Refused], in its words.
  @override
  Future<PageEntry> makeItTheDraft(PageId page, String answer) async =>
      _madeOnPage(await _api.makeDraft(page.value, answer));

  /// The server's refusal comes as [Refused], in its words.
  @override
  Future<PageEntry> resolveHere(
    PageId page,
    int thread, {
    String? sendId,
  }) async =>
      _madeOnPage(await _api.resolveHere(page.value, thread, sendId: sendId));

  /// The server's refusal comes as [Refused], in GitHub's words.
  @override
  Future<void> resolveOnGitHub(
    PageId page,
    int thread, {
    required bool resolved,
    bool onGitHubAlone = false,
  }) => _api.resolveOnGitHub(
    page.value,
    thread,
    resolved,
    onGitHubAlone: onGitHubAlone,
  );

  /// The server's refusal comes as [Refused], in its words.
  @override
  Future<PageEntry> commentOnGitHub(
    PageId page,
    int thread,
    String words, {
    String? sendId,
    DraftPlace? box,
  }) async => _madeOnPage(
    await _api.commentOnGitHub(
      page.value,
      thread,
      words,
      sendId: sendId,
      box: _boxOf(box),
    ),
  );

  /// The server's refusal comes as [Refused], in its words.
  @override
  Future<PageEntry> commentOnLines(
    PageId page,
    String path,
    String address,
    String words, {
    String? sendId,
    DraftPlace? box,
  }) async => _madeOnPage(
    await _api.commentOnLines(
      page.value,
      path,
      address,
      words,
      sendId: sendId,
      box: _boxOf(box),
    ),
  );

  /// The server's refusal comes as [Refused], in its words: GitHub's, for
  /// a comment it refused.
  @override
  Future<PageEntry> commentOnLinesNow(
    PageId page,
    String path,
    String address,
    String words, {
    String? sendId,
    DraftPlace? box,
  }) async => _madeOnPage(
    await _api.commentOnLinesNow(
      page.value,
      path,
      address,
      words,
      sendId: sendId,
      box: _boxOf(box),
    ),
  );

  /// The server's refusal comes as [Refused], in its words.
  @override
  Future<PageEntry> draftOnLines(
    PageId page,
    String path,
    String address,
    String words, {
    List<YourImage> images = const [],
    List<MessageChip> chips = const [],
    String? sendId,
    DraftPlace? box,
  }) async => _madeOnPage(
    await _pictures.sent(
      images,
      (images) => _api.draftOnLines(
        page.value,
        path,
        address.isEmpty ? null : address,
        words,
        images: _noneOf(images),
        chips: wireChipsOf(chips),
        sendId: sendId,
        box: _boxOf(box),
        takes: _takes(box),
      ),
    ),
  );

  /// The server's refusal comes as [Refused], in its words.
  @override
  Future<void> setReviewBox(PageId page, ReviewBox box) =>
      _api.setReviewBox(page.value, switch (box) {
        ReviewBox.note => wire.ReviewBox.note,
        ReviewBox.comment => wire.ReviewBox.comment,
      });

  @override
  Future<void> preparePackagesAgain(PageId page) =>
      _api.prepareAgain(page.value);

  @override
  Future<void> preparePackages(PageId page) => _api.prepare(page.value);

  /// The server's refusal, as GitHub off or unread, comes as [Refused], in
  /// its words.
  @override
  Future<ReviewPostSheet> reviewPostSheet(PageId page) async =>
      reviewPostSheetOf(await _api.reviewPostSheet(page.value));

  /// The server's refusal, as a sheet that moved since [stamp] or a part
  /// GitHub didn't take, comes as [Refused], in its words.
  @override
  Future<ReviewPosted> postReview(
    PageId page, {
    required ReviewVerdict verdict,
    required String summary,
    required String stamp,
    DraftPlace? box,
  }) async => reviewPostedOf(
    await _api.postReview(
      page.value,
      wireVerdictOf(verdict),
      summary,
      stamp,
      box: _boxOf(box),
    ),
  );

  @override
  Future<CodeBlame?> reviewBlame(
    PageId page,
    String path, {
    String? commit,
  }) async =>
      switch (await _api.reviewBlame(page.value, path, commit: commit)) {
        final blame? => codeBlameOf(blame),
        null => null,
      };

  @override
  Future<Map<String, String>> reviewCommitTexts(
    PageId page,
    String? commit,
    List<String> blobs,
  ) async => {
    for (final text in await _api.reviewTexts(
      page.value,
      blobs,
      commit: commit,
    ))
      text.blob: text.text,
  };

  @override
  Future<ReviewLinked?> reviewLinked(
    PageId page,
    String from,
    String at,
    String address,
  ) async => switch (await _api.reviewLinked(page.value, from, at, address)) {
    wire.ReviewLinked(:final path, :final heading, :final text) => (
      path: path,
      heading: heading,
      text: text,
    ),
    null => null,
  };

  /// The server's `reviews.watchCheck` (S970), opened again as it drops.
  @override
  Stream<CheckTold> watchReviewCheck(PageId page, String check) => _watched(
    () => _api.watchReviewCheck(page.value, check),
  ).expand((event) => [?checkToldOf(event)]);

  @override
  Future<CheckLogLines> reviewCheckLines(
    PageId page,
    String check,
    int from,
    int to,
  ) async =>
      checkLogLinesOf(await _api.reviewCheckLines(page.value, check, from, to));

  @override
  Future<CheckFound> findInReviewCheck(
    PageId page,
    String check,
    String words,
  ) async {
    final found = await _api.findInReviewCheck(page.value, check, words);
    return (lines: found.lines, all: found.all);
  }

  @override
  Future<List<String?>> reviewCheckFiles(
    PageId page,
    String check,
    List<String> paths,
  ) => _api.reviewCheckFiles(page.value, check, paths);

  @override
  Future<ReviewPicture?> reviewPicture(
    PageId page,
    String from,
    String at,
    String address, {
    String? has,
  }) async => switch (await _api.reviewPicture(
    page.value,
    from,
    at,
    address,
    has: has,
  )) {
    wire.ReviewPicture(
      :final path,
      :final blob,
      :final type,
      :final size,
      :final bytes,
    ) =>
      (
        path: path,
        blob: blob,
        type: type,
        size: size,
        bytes: switch (bytes) {
          final bytes? => Uint8List.sublistView(bytes),
          null => null,
        },
      ),
    null => null,
  };

  @override
  Future<ReviewFileCode?> reviewCommitCode(
    PageId page,
    String commit,
    String path,
  ) async => switch (await _api.reviewCode(page.value, path, commit: commit)) {
    final code? => reviewCodeOf(code),
    null => null,
  };

  @override
  Future<ReviewCommitDiff> reviewCommitDiff(
    PageId page,
    String commit, {
    String? path,
  }) async => reviewCommitDiffOf(
    await _api.reviewCommitDiff(page.value, commit, path: path),
  );

  /// The key this device gives its read-aheads, its own while it runs.
  late final _aheadKey =
      'app-${DateTime.now().microsecondsSinceEpoch}-${identityHashCode(this)}';

  @override
  Future<StateBlock> stateBlock(ChatId chat, String id) async =>
      stateBlockOf(await _api.stateBlock(chat.value, id));

  @override
  Future<List<StateUnit>> earlierUnits(ChatId chat) async => List.unmodifiable([
    for (final unit in await _api.earlierUnits(chat.value)) stateUnitOf(unit),
  ]);

  @override
  Future<void> seeState(ChatId chat, DateTime at, {required bool opened}) =>
      _api.seenState(chat.value, at, opened: opened);

  @override
  Future<void> openState(ChatId chat) => _api.openedState(chat.value);

  @override
  Future<void> readState(ChatId chat, String block, int version) =>
      _api.readState(chat.value, block, version);

  @override
  Future<void> closeState(ChatId chat, DateTime at) =>
      _api.closedState(chat.value, at);

  /// The server's refusal comes as [Refused], in its words.
  @override
  Future<StateEntry> askState(
    ChatId chat,
    String block,
    String text, {
    List<YourImage> images = const [],
    List<MessageChip> chips = const [],
    String? sendId,
    DraftPlace? box,
  }) async {
    final entry = await _pictures.sent(
      images,
      (images) => _api.askState(
        chat.value,
        block,
        text,
        images: _noneOf(images),
        chips: wireChipsOf(chips),
        sendId: sendId,
        box: _boxOf(box),
      ),
    );
    return _known(stateEntryOf(entry));
  }

  @override
  Future<ThreadPage> threadPage(ChatThreadId thread, {String? before}) async =>
      pageOf(await _api.threadPage(thread.value, before));

  /// The server's refusal comes as [Refused], in its words.
  @override
  Future<ChatThread> startThread(
    ChatId chat,
    String text, {
    String? topic,
    String? fromItem,
    List<YourImage> images = const [],
    List<MessageChip> chips = const [],
    QuotedWords? quoted,
    String? sendId,
    DraftPlace? box,
  }) async {
    Future<wire.ChatThread> start() => _pictures.sent(
      images,
      (images) => _api.startThread(
        chat.value,
        text,
        topic: topic,
        fromItem: fromItem,
        images: images,
        chips: wireChipsOf(chips),
        words: wireQuotedOf(quoted),
        sendId: sendId,
        box: _boxOf(box),
      ),
    );
    // Under an id, one that can go again ([_sentUnder]); an answer the
    // connection lost goes again as it is.
    if (sendId == null) return chatThreadOf(await start());
    return chatThreadOf(await _sentUnder(sendId, start));
  }

  /// The server's refusal comes as [Refused], in its words, told apart
  /// from an answer lost on the way, as [send]'s is ([_sent]).
  @override
  Future<ChatThread> writeInThread(
    ChatThreadId thread,
    String text, {
    List<YourImage> images = const [],
    List<MessageChip> chips = const [],
    String? sendId,
    DraftPlace? box,
  }) async => chatThreadOf(
    await _sentUnder(
      sendId,
      () => _pictures.sent(
        images,
        (images) => _api.writeInThread(
          thread.value,
          text,
          images: images,
          chips: wireChipsOf(chips),
          sendId: sendId,
          box: _boxOf(box),
        ),
      ),
    ),
  );

  @override
  Future<ChatThread> resolveThread(
    ChatThreadId thread, {
    String? sendId,
  }) async => chatThreadOf(
    sendId == null
        ? await _api.resolveThread(thread.value)
        : await _sent(() => _api.resolveThread(thread.value, sendId: sendId)),
  );

  @override
  Future<ChatThread> readThread(ChatThreadId thread, {DateTime? upTo}) async =>
      chatThreadOf(await _api.readThread(thread.value, upTo: upTo?.toUtc()));

  /// The server's refusal comes as [Refused], in its words.
  @override
  Future<ChatThread> retitleThread(ChatThreadId thread, String? title) async =>
      chatThreadOf(await _api.retitleThread(thread.value, title ?? ''));

  @override
  Future<List<FilesWorktree>> filesWorktrees(ProjectId project) async => [
    for (final worktree in await _api.filesWorktrees(project.value))
      filesWorktreeOf(worktree),
  ];

  /// Null from a server before S792, which can't tell.
  @override
  Future<({ChatId? chat})?> filesWriter(
    ProjectId project,
    String worktree,
    String path,
  ) async {
    try {
      return switch (await _api.filesWriter(project.value, worktree, path)) {
        final chat? => (chat: ChatId(chat)),
        null => (chat: null),
      };
    } on ServerLacks {
      return null;
    }
  }

  /// Each whole tree the server sends, after a drop its next first; a kind
  /// of event the app doesn't know yet changes nothing.
  @override
  Stream<List<FilesEntry>> watchFilesTree(ProjectId project, String worktree) =>
      _watched(() => _api.watchFilesTree(project.value, worktree)).expand(
        (event) => switch (event) {
          wire.FilesTreeEvent(
            kind: wire.FilesTreeEventKind.tree,
            :final entries?,
          ) =>
            [
              List<FilesEntry>.unmodifiable([
                for (final entry in entries) filesEntryOf(entry),
              ]),
            ],
          _ => const <List<FilesEntry>>[],
        },
      );

  /// What the server tells of the file, after a drop its text of then first.
  /// One from before A625, which has no such stream, tells nothing.
  @override
  Stream<String?> watchFile(ProjectId project, String worktree, String path) =>
      _watched(() => _api.watchFile(project.value, worktree, path))
          .handleError((Object _) {}, test: (error) => error is ServerLacks)
          .expand(
            (event) => switch (event) {
              wire.FilesFileEvent(
                kind: wire.FilesFileEventKind.text,
                :final hash,
              ) =>
                [hash],
              _ => const [],
            },
          );

  /// Null from a server before S741, which can't tell.
  @override
  Future<List<Map<String, NamedFile>>?> filesNamed(
    ChatId chat,
    List<TextNaming> texts,
  ) async {
    final List<wire.NamedFile> told;
    try {
      told = await _api.filesNamed(chat.value, [
        for (final (:at, :words) in texts) wire.NamedText(words: words, at: at),
      ]);
    } on ServerLacks {
      return null;
    }
    final named = [for (final _ in texts) <String, NamedFile>{}];
    for (final each in told) {
      named[each.text][each.words] = namedFileOf(each);
    }
    return named;
  }

  @override
  Future<FilesFile> filesFile(
    ProjectId project,
    String worktree,
    String path,
  ) async => filesFileOf(await _api.filesFile(project.value, worktree, path));

  @override
  Future<FilesCodeRead> filesCode(
    ProjectId project,
    String worktree,
    String path,
    String hash,
  ) async {
    final code = await _api.filesCode(project.value, worktree, path, hash);
    if (code == null) return noFilesCode;
    return (
      tokens: codeTokensOf(code.tokens),
      symbols: codeSymbolsOf(code.symbols),
      lacks: codePartsOf(code.lacks),
    );
  }

  @override
  Future<List<CodePlace>> filesPlaces(
    ProjectId project,
    String worktree,
    String path,
    int line,
    int start,
  ) async => [
    for (final place in await _api.filesPlaces(
      project.value,
      worktree,
      path,
      line,
      start,
    ))
      codePlaceOf(place),
  ];

  @override
  Future<CodeBlame?> filesBlame(
    ProjectId project,
    String worktree,
    String path,
    String hash,
  ) async =>
      switch (await _api.filesBlame(project.value, worktree, path, hash)) {
        final blame? => codeBlameOf(blame),
        null => null,
      };

  @override
  Future<String?> filesHover(
    ProjectId project,
    String worktree,
    String path,
    int line,
    int start,
  ) => _api.filesHover(project.value, worktree, path, line, start);

  @override
  Future<List<ReviewDefinition>> filesDefinition(
    ProjectId project,
    String worktree,
    String path,
    int line,
    int start,
  ) async => [
    for (final place in await _api.filesDefinition(
      project.value,
      worktree,
      path,
      line,
      start,
    ))
      reviewPlaceOf(place),
  ];

  @override
  Future<List<CodeUse>> filesUses(
    CodeUses uses,
    ProjectId project,
    String worktree,
    String path,
    int line,
    int start,
  ) async => [
    for (final place in await switch (uses) {
      CodeUses.usages => _api.filesUsages,
      CodeUses.implementations => _api.filesImplementations,
    }(project.value, worktree, path, line, start))
      codeUseOf(place),
  ];

  /// By name and by words at once.
  @override
  Future<FilesFound> filesFind(
    ProjectId project,
    String worktree,
    String words,
  ) async {
    final (names, lines) = await (
      _api.filesFindByName(project.value, worktree, words),
      _api.filesFindWords(project.value, worktree, words),
    ).wait;
    final (names: named, more: moreNames) = _namesOf(names);
    final (lines: found, more: moreLines) = _linesOf(lines);
    return (
      names: named,
      moreNames: moreNames,
      lines: found,
      moreLines: moreLines,
    );
  }

  @override
  Future<FilesNamesFound> reviewFindNames(
    PageId page,
    String folder,
    String words,
  ) async =>
      _namesOf(await _api.filesFindByNameInReview(page.value, folder, words));

  @override
  Future<FilesLinesFound> reviewFindLines(
    PageId page,
    String folder,
    String words,
  ) async =>
      _linesOf(await _api.filesFindWordsInReview(page.value, folder, words));

  /// The files Find found by name, as the app reads them.
  static FilesNamesFound _namesOf(wire.FilesNames names) =>
      (names: List<String>.unmodifiable(names.paths), more: names.more);

  /// The lines Find found by words, as the app reads them.
  static FilesLinesFound _linesOf(wire.FilesMatches lines) => (
    lines: List<FilesMatch>.unmodifiable([
      for (final match in lines.matches)
        (path: match.path, line: match.line, text: match.text),
    ]),
    more: lines.more,
  );

  @override
  Future<ChatThread> filesNote(
    ProjectId project,
    String worktree,
    String path,
    int first,
    int last,
    String text, {
    String? topic,
    ChatId? chat,
    List<YourImage> images = const [],
    List<MessageChip> chips = const [],
    String? sendId,
    DraftPlace? box,
    FilesNoted? noted,
  }) async => chatThreadOf(
    await _pictures.sent(
      images,
      (images) => _api.filesNote(
        project.value,
        worktree,
        path,
        first,
        last,
        text,
        topic: topic,
        chatId: chat?.value,
        images: images,
        chips: wireChipsOf(chips),
        sendId: sendId,
        box: _boxOf(box),
        noted: noted == null
            ? null
            : wire.FilesNoted(lines: noted.lines, marks: noted.marks),
      ),
    ),
  );

  /// The server's refusal comes as [Refused], in its words.
  @override
  Future<String> filesPage(ProjectId project, String worktree, String path) =>
      _api.filesPage(project.value, worktree, path);

  /// The server's refusal comes as [Refused], in its words.
  @override
  Future<Uint8List> filesPageFile(
    ProjectId project,
    String worktree,
    String path,
  ) async {
    final bytes = await _api.filesPageFile(project.value, worktree, path);
    return _listOf(bytes);
  }

  @override
  Future<PagePart?> filesPageFilePart(
    ProjectId project,
    String worktree,
    String path,
    ByteRange range,
  ) => _partIn(
    () => _api.filesPageFilePart(
      project.value,
      worktree,
      path,
      range.first,
      range.last,
    ),
  );

  /// The server's refusal comes as [Refused], in its words.
  @override
  Future<FilesLinked?> filesLinked(
    ProjectId project,
    String worktree,
    String from,
    String address,
  ) async =>
      switch (await _api.filesLinked(project.value, worktree, from, address)) {
        wire.FilesLinked(:final path, :final heading) => (
          path: path,
          heading: heading,
        ),
        null => null,
      };

  @override
  Future<MarkdownSaved> filesSave(
    ProjectId project,
    String worktree,
    String path, {
    required String opened,
    required List<MarkdownEdit> changes,
  }) async => _markdownSavedOf(
    await _api.filesSave(
      project.value,
      worktree,
      path,
      opened,
      _wireChangesOf(changes),
    ),
  );

  /// In the order they were started, as [_keyedRows] holds them: after a
  /// drop, the server's first snapshot gives them again, whole, and the last
  /// list stands until it comes.
  @override
  Stream<List<ChatThread>> watchFilesNotes(
    ProjectId project,
    String worktree,
  ) => _keyedRows(
    _watched(() => _api.watchFilesNotes(project.value, worktree)),
    keyOf: (ChatThread thread) => thread.id,
    moveOf: (event) => switch (event) {
      wire.ThreadEvent(kind: wire.ThreadEventKind.snapshot) => _RowsSnapshot([
        for (final thread in event.threads ?? const <wire.ChatThread>[])
          chatThreadOf(thread),
      ]),
      wire.ThreadEvent(kind: wire.ThreadEventKind.changed, :final thread?) =>
        _RowChanged(chatThreadOf(thread)),
      _ => null,
    },
    told: (rows, {required read, repository}) => rows,
  );

  /// After a drop, the server's first event gives where the machine stands
  /// again, and the last one stands until it comes.
  @override
  Stream<Account> watchAccount() => _watched(_api.watchAccount).map(accountOf);

  /// After a drop, the server's first event tells the ask again, and the
  /// last one stands until it comes. A server from before S642 has none to
  /// tell, so neither the card nor the R's row shows.
  @override
  Stream<StarAsk?> watchStarAsk() => _watched(
    _api.watchStarAsk,
    last: (ask) => ask == null,
  ).map((ask) => ask == null ? null : starAskOf(ask));

  @override
  Future<StarOutcome> star() async => starOutcomeOf(await _api.star());

  @override
  Future<void> closeStar() => _api.closeStar();

  @override
  Future<void> cancelSignIn() => _api.cancelSignIn();

  @override
  Future<void> signOut() => _api.signOut();

  @override
  Future<void> readPlan({bool atFront = false}) =>
      _api.readPlan(atFront: atFront);

  @override
  Future<String> planPageLink() => _api.siteLink(wire.SiteLinkPage.account);

  /// After a drop, the server's first reading gives the machine again,
  /// whole, and the last one stands until it comes. The server's word that
  /// it's restarting, as it stops, goes to the reach (S301; [Reach.restarting]),
  /// and so does that its computer goes to sleep ([Reach.sleeps]), which any
  /// reading ends: a phone keeps that word, as its system may end Ruddr before
  /// the computer wakes. A kind the server adds later changes nothing.
  @override
  Stream<Machine> watchMachine() => _watched(_api.watchMachine).expand((event) {
    switch (event) {
      case wire.MachineEvent(
        kind: wire.MachineEventKind.reading,
        :final machine?,
      ):
        _tells(KeptList.machine, (lists) => lists.copyWith(machine: machine));
        final reading = machineOf(machine);
        reach.awake(machine.awake?.awakeSince);
        // The name the phone keeps for its PC follows the machine's
        // (A309).
        unawaited(_ways?.named(reading.name));
        return [reading];
      case wire.MachineEvent(kind: wire.MachineEventKind.restarting):
        reach.restarting();
      case wire.MachineEvent(
        kind: wire.MachineEventKind.sleeping,
        :final sleepsAt?,
      ):
        final word = ComputerAsleep(
          since: sleepsAt,
          pc: pairedPc.value?.endpointId,
        );
        reach.sleeps(word);
        if (_phone) _keepsAsleep(_keep?.keepAsleepWord(word));
    }
    return const <Machine>[];
  });

  /// After a drop, the server's first event gives its last reading again.
  /// Each event carries the last reading with whether a measure runs
  /// (S363); one from a server before S363 tells none runs. A kind the
  /// server adds later changes nothing.
  @override
  Stream<DiskWatch> watchDisk() => _watched(_api.watchDisk).expand(
    (event) => switch (event) {
      wire.DiskEvent(
        kind: wire.DiskEventKind.reading,
        :final disk,
        :final measuring,
      ) =>
        [
          DiskWatch(
            reading: disk == null ? null : diskReadingOf(disk),
            measuring: measuring ?? false,
          ),
        ],
      _ => const <DiskWatch>[],
    },
  );

  @override
  Future<void> measureDisk() => _api.measureDisk();

  @override
  Future<void> startCore() => _api.startCore();

  @override
  Future<void> setAwakePick(AwakePick pick) =>
      _api.setAwakePick(wireAwakePickOf(pick));

  /// Each opening of `machine.awakeHeld` says the newest of [says] at once,
  /// then each after it, as [watchCalls] does the app's place.
  @override
  Stream<void> awakeHeld(Stream<AwakeHeld> says) => Stream.multi((listener) {
    AwakeHeld? newest;
    StreamController<wire.AwakeHeld>? sending;
    final said = says.listen((held) {
      newest = held;
      sending?.add(wireAwakeHeldOf(held));
    });
    final heard = _watched(() {
      unawaited(sending?.close());
      final opening = sending = StreamController<wire.AwakeHeld>();
      if (newest case final held?) opening.add(wireAwakeHeldOf(held));
      return _api.awakeHeld(opening.stream);
    }).listen((_) {}, onError: listener.addError, onDone: listener.close);
    listener.onCancel = () async {
      await said.cancel();
      await heard.cancel();
      await sending?.close();
    };
  });

  @override
  Future<void> goesToSleep() => _api.goesToSleep();

  @override
  Future<void> wokeUp() => _api.wokeUp();

  @override
  Future<bool> restartServer() => _api.restart();

  @override
  Future<void> addToMachine(String what) => _api.addToMachine(what);

  @override
  Future<String?> signInAgent(AgentKind agent, {String? way}) =>
      _api.signInAgent(wireKindOf(agent), way: way);

  @override
  Future<void> cancelAgentSignIn() => _api.cancelAgentSignIn();

  @override
  Future<void> lookForAgents() => _api.lookForAgents();

  @override
  Future<void> readAgentSignIn(AgentKind agent) =>
      _api.readAgentSignIn(wireKindOf(agent));

  @override
  Future<void> startLoop() => _api.startLoop();

  @override
  Future<void> readProviders() => _api.readProviders();

  @override
  Future<void> resetUsage(AgentKind agent) =>
      _api.resetUsage(wireKindOf(agent));

  /// A server from before S779, as a phone newer than its PC meets, keeps
  /// one without telling what it kept.
  @override
  Future<Subscription?> addSubscription({
    required String name,
    required String token,
    required SubscriptionPlan plan,
  }) async {
    final on = wirePlanOf(plan);
    try {
      return subscriptionOf(
        await _api.keepSubscription(name, token, on),
        vendor: AgentKind.claude,
      );
    } on ServerLacks {
      await _api.addSubscription(name, token, on);
      return null;
    }
  }

  @override
  Future<void> setSubscriptionPlan(int id, SubscriptionPlan plan) =>
      _api.setSubscriptionPlan(id, wirePlanOf(plan));

  /// The server's `machine.signInSubscription`, as [terminal] watches an agent's, but
  /// opened once: a drop ends it, as the server ends the sign-in its
  /// stream's close leaves, and the server's refusal ends it as [Refused],
  /// in its words.
  @override
  Stream<TerminalEvent> signInSubscription(
    AgentKind agent,
    Stream<TerminalViewEvent> view,
  ) => _terminal(
    view,
    (view) => _api.signInSubscription(wireKindOf(agent), view),
    once: true,
  );

  @override
  Future<void> removeSubscription(int id) => _api.removeSubscription(id);

  /// Each opening of `calls.watch` sends the newest of [places] at once,
  /// since the server routes each call by where the app is, then each place
  /// after it, with the calls it showed you from when the server says it
  /// hears them (S834), as one from before never does; and with those the app
  /// asks about from when it says it tells which have gone (A643). A call of a
  /// kind the app doesn't know, or an event of one, shows nothing.
  @override
  Stream<CallNews> watchCalls(Stream<AppPlace> places) =>
      Stream.multi((listener) {
        AppPlace? newest;
        StreamController<wire.AppPlace>? sending;
        var hearsShown = false;
        var tellsGone = false;
        void send(AppPlace place) => sending?.add(
          appPlaceOf(place, hearsShown: hearsShown, tellsGone: tellsGone),
        );
        final placed = places.listen((place) {
          newest = place;
          send(place);
        });
        final calls =
            _watched(() {
              unawaited(sending?.close());
              final opening = sending = StreamController<wire.AppPlace>();
              hearsShown = false;
              tellsGone = false;
              if (newest case final place?) opening.add(appPlaceOf(place));
              return _api.watchCalls(opening.stream);
            }).listen(
              (event) {
                switch (event) {
                  case wire.CallEvent(
                    kind: wire.CallEventKind.call,
                    call: final view?,
                  ):
                    if (callOf(view) case final call?) listener.add(call);
                  case wire.CallEvent(
                    kind: wire.CallEventKind.hearsShown,
                    tellsGone: final tells,
                  ):
                    hearsShown = true;
                    tellsGone = tells ?? false;
                    listener.add(GonesTold(tellsGone));
                    if (newest case final place?) send(place);
                  case wire.CallEvent(
                    kind: wire.CallEventKind.gone,
                    gone: final ids?,
                  ):
                    listener.add(CallsGone(ids));
                  case _:
                }
              },
              onError: listener.addError,
              onDone: listener.close,
            );
        listener.onCancel = () async {
          await placed.cancel();
          await calls.cancel();
          await sending?.close();
        };
      });

  @override
  Future<void> registerDevice(String token) async => _api.registerDevice(
    devicePlatformOf(defaultTargetPlatform),
    token,
    noteKey: (await _notePair())?.publicKey,
  );

  @override
  Future<void> tellScrolled(List<ScrollStretch> stretches, {String? version}) =>
      _api.tellScrolled([
        for (final stretch in stretches) scrollStretchFrom(stretch),
      ], version: version);

  /// The note key pair this app registers (SPEC §24), read from its
  /// keychain or made and kept there once a run, so that the register as it
  /// starts and one as FCM refreshes its token give the same.
  Future<NoteKeyPair?>? _noteKey;

  /// The note key pair [_keep] holds, or makes: a phone's [startPairing]
  /// asks first. None before it, or while the keychain can't be read, which
  /// the next register reads again.
  Future<NoteKeyPair?> _notePair() {
    final keep = _keep;
    if (keep == null) return Future.value();
    return _noteKey ??= keep.noteKey().then<NoteKeyPair?>(
      (pair) => pair,
      onError: (Object _) {
        _noteKey = null;
        return null;
      },
    );
  }

  @override
  final ValueNotifier<AppPairing> pairing = ValueNotifier(AppPairing.unknown);

  /// Where this app keeps its token; none before [startPairing].
  TokenKeep? _keep;

  /// The token its calls and streams carry now; none while it holds none.
  String? _token;

  @override
  String? get pairedToken => _token;

  /// What this app runs on, as it claims.
  var _platform = wire.DevicePlatform.unknown;

  /// Whether it's a phone's, which pairs by its push, never by the open
  /// claim.
  var _phone = false;

  /// The phone's push target, its FCM token, which it names as it
  /// watches while it holds no token, asked at each opening; none for a
  /// desktop.
  Future<String?> Function()? _pushTarget;

  /// The watch of where this app stands, opened again with each new
  /// token, as a stream carries the token it opened with.
  StreamSubscription<wire.PairingState?>? _pairingWatch;

  /// The phone's model, as `Pixel 9`, which it tells as it claims and each
  /// time it watches (S574); none for a desktop, or a phone that can't say.
  String? _model;

  /// How many times the watch was opened anew: what an older one says, or
  /// what was read for it, is dropped once a newer one opens.
  var _watches = 0;

  /// The push target the watch named as it last opened; none on a desktop,
  /// on a phone that held its pairing's token, or on one FCM gave none
  /// yet.
  String? _named;

  /// Whether it's claiming now.
  var _claiming = false;

  /// The secret each claim was asked with, by its code, or none for this
  /// computer's own, until its token came (A537): asked again, it goes with
  /// the same one, by which its server knows the app that lost its answer.
  /// Held in memory alone, and sent to that server alone.
  final _secrets = <String?, String>{};

  /// Done once Pair this app's press has come to its end: the watch says
  /// that the app is paired, or where it stands with nothing more to ask
  /// (A537). None while none is pressed.
  Completer<void>? _pressed;

  void _pressEnds() {
    _pressed?.complete();
    _pressed = null;
  }

  /// How long the pairing waits for its keychain, as one that hangs, before
  /// it goes on without it (A537), the time you take to answer a question of
  /// the keychain's own aside (A542).
  static const _keepWithin = Duration(seconds: 10);

  /// Whether the keychain took longer than that for what it was last asked,
  /// and hasn't answered it since: it's asked nothing more till it does.
  var _keepHangs = false;

  /// How many claims on the Wi-Fi started ([pairOnWiFi]): one that ends
  /// after a newer one started keeps nothing, so that the newest wins.
  var _claimsOnWiFi = 0;

  /// What opens the watch again once the server is heard after a drop,
  /// while the watch is over, as one a server from before pairing ended.
  VoidCallback? _watchWhenBack;

  /// What tells it of a token kept behind it, as the phone's push handler
  /// keeps one.
  StreamSubscription<void>? _keptBehind;

  /// What tells it of each push target FCM gives the phone after the
  /// first.
  StreamSubscription<String>? _newTargets;

  /// Done the next time its watch says it's paired (S446), and made anew
  /// then: a stream the server refused for its token opens again once the
  /// one it asked for as it opened is done ([reconnecting]'s `repaired`).
  var _pairedNext = Completer<void>();

  Future<void> _repaired() => _pairedNext.future;

  /// Its calls and streams go, as its watch says it's paired, or that the
  /// server is from before pairing (S446).
  void _goesPaired() {
    _api.paired = true;
    final done = _pairedNext;
    _pairedNext = Completer<void>();
    done.complete();
    _pressEnds();
  }

  /// The phone's ways to its PC, which a pairing on the Wi-Fi changes
  /// (A309); none for a desktop.
  PhoneWays? _ways;

  /// The PC an unpaired phone's backend names, with no ways
  /// ([ServerBackend.unpaired]).
  ValueNotifier<PairedPc?>? _kept;

  /// Whether it stands unpaired before its pairing starts ([standBy]).
  var _stoodBy = false;

  /// Whether it [end]ed.
  var _ended = false;

  /// Stands as the backend of a phone that holds no token, before the
  /// pairing its paired runtime was made for starts (A387): unpaired, the
  /// PC [ways] keep named, its calls and streams held, reaching nothing
  /// outside the phone until [startPairing].
  void standBy(PhoneWays ways) {
    _ways = ways;
    _phone = true;
    _stoodBy = true;
    _api.paired = false;
    pairing.value = AppPairing.unpaired;
  }

  /// Ends what it reaches outside the phone, whole, as its paired runtime
  /// ends (A387): its watch, the token kept behind it and FCM's new
  /// targets heard no more, and its clients closed, its calls and streams
  /// held from now on. What comes back late, a claim's answer, a watch's
  /// word or a token kept behind it, keeps nothing.
  Future<void> end() async {
    _ended = true;
    _pressEnds();
    _claimsOnWiFi++;
    _watches++;
    _stopWatchingWhenBack();
    _unhearAsleep();
    _ways?.refused.removeListener(_refusedThere);
    _stopGoingOnceFound();
    _api.paired = false;
    final ending = [_pairingWatch, _keptBehind, _newTargets];
    _pairingWatch = null;
    _keptBehind = null;
    _newTargets = null;
    for (final heard in ending) {
      await heard?.cancel();
    }
    if (_api case final ClientApi client) client.close();
  }

  /// Told as it forgets a token the server no longer takes, as once its
  /// PC's pairing was reset (A387).
  ValueListenable<bool> get tokenForgotten => _forgotten;

  final _forgotten = ValueNotifier(false);

  /// Starts this app's pairing (S269; platform.md, *Answering as you*):
  /// every call and stream carries the token [keep] holds, and it watches
  /// where this app stands. A desktop app on [platform] takes the open
  /// claim while it's free, as after the update, with nothing to ask; a
  /// phone, which names its [pushTarget], waits for the code the server
  /// pushes it, and watches again with each target FCM gives it later,
  /// [pushTargets]. A token the server no longer takes, as after a reset,
  /// is forgotten. Each event of [keptBehind] says a token was kept behind
  /// the app, as the phone's push handler keeps one, which it takes up. A
  /// phone pairs on the Wi-Fi through its [ways] ([pairOnWiFi]; A309), hears
  /// through them that its server doesn't admit it any more
  /// ([PhoneWays.refused]), and is listed there by its [model] (S574), which
  /// its watch, opened again, tells once the phone's runner said it. Each event
  /// of [asleepBehind] says that a push had the phone keep the word that its
  /// computer sleeps ([Reach.sleeps]). A desktop's claims of its own
  /// computer's pairing carry the key [hereKeys] reads (S956).
  Future<void> startPairing({
    required TokenKeep keep,
    required TargetPlatform platform,
    required bool phone,
    Future<String?> Function()? pushTarget,
    Stream<String>? pushTargets,
    Stream<void>? keptBehind,
    Stream<void>? asleepBehind,
    PhoneWays? ways,
    Future<String?> Function()? model,
    Future<List<Future<String?> Function()>> Function()? hereKeys,
  }) async {
    _keep = keep;
    _hereKeys = hereKeys;
    _ways?.refused.removeListener(_refusedThere);
    _ways = ways;
    ways?.refused.addListener(_refusedThere);
    _noteKey = null;
    // A phone's first start makes its note key, kept beside its token
    // before any register gives it, as one waiting to pair registers none
    // yet; later starts read it again (SPEC §24).
    final noting = phone ? _notePair() : null;
    // As the server names it, as a device registers (S272).
    _platform = devicePlatformOf(platform);
    _phone = phone;
    _pushTarget = pushTarget;
    // Asked before the keychain is read, and answered before it, by the
    // phone's runner; nothing waits for it.
    unawaited(model?.call().then(_tellModel));
    // A phone that pairs on the Wi-Fi shows neither Home nor Pair with
    // your PC until its keychain says which (A315), unless it stood
    // unpaired already, as a pairing's runtime does (A387).
    if (phone && ways != null && !_stoodBy) {
      pairing.value = AppPairing.reading;
    }
    if (phone) _hearsAsleep(keep, asleepBehind);
    final listened = [_keptBehind, _newTargets];
    // Listened to before the keychain is read: a token kept behind the app
    // after that read is told.
    _keptBehind = keptBehind?.listen((_) => unawaited(_takeUpKept()));
    _newTargets = null;
    // Every call and stream waits for the keychain's read, before anything
    // here waits: none goes out without the key this app has.
    final kept = phone
        ? keep.read().then<String?>(
            (token) => token,
            onError: (Object _) => null,
          )
        : _opens(keep);
    _api.pairedTokenLoading = kept;
    // And none goes till its watch says it's paired (S446): the server
    // takes none without a paired app's token. The pairing's own go.
    _api.paired = false;
    for (final before in listened) {
      await before?.cancel();
    }
    final token = await kept;
    await noting;
    // Ended while it read: it hears nothing more, nor watches (A387).
    if (_ended) return;
    // Read: it stands as nothing has told it yet, unless a token taken up
    // meanwhile already told it.
    if (pairing.value == AppPairing.reading) pairing.value = AppPairing.unknown;
    // Each target FCM gives from now on opens the watch again while the
    // phone holds no token, as its target is what it waits by; one given
    // during the read is the one the watch's first opening asks FCM for.
    _newTargets = pushTargets?.listen((_) {
      if (_token == null) unawaited(_watchPairing());
    });
    // A token taken up meanwhile, kept behind the app, opened the watch
    // already, and is newer than this read: nothing else opens it before.
    if (_watches > 0) return;
    _useToken(token);
    // A phone that holds no token opens on Pair with your PC at once,
    // whether or not its server answers: a new one, or one whose PC reset
    // its pairing, which still names that PC there (A315).
    if (_pairsByQr) pairing.value = AppPairing.unpaired;
    await _watchPairing();
    _goesOnceFound();
    // One refused while the keychain was read.
    _refusedThere();
  }

  /// The phone's word that its computer sleeps (S892; loading.md, *Your
  /// computer asleep*), as [keep] keeps it past the app's own end: read now, and
  /// again at each of [told], as a push has it kept. How far such words are over
  /// is kept as the server is heard ([Reach.wordsOver]).
  void _hearsAsleep(TokenKeep keep, Stream<void>? told) {
    _unhearAsleep();
    void over() {
      if (reach.wordsOver.value case final until?) {
        _keepsAsleep(keep.keepAsleepWordsOver(until));
      }
    }

    reach.wordsOver.addListener(over);
    final heard = told?.listen((_) => unawaited(_readAsleep(keep)));
    _stopsHearingAsleep = () {
      reach.wordsOver.removeListener(over);
      unawaited(heard?.cancel());
    };
    unawaited(_readAsleep(keep));
  }

  /// Takes up the word [keep] holds, unless it's over by then, or another
  /// computer's than the one the phone is paired with.
  Future<void> _readAsleep(TokenKeep keep) async {
    try {
      final until = await keep.asleepWordsOver();
      final word = await keep.asleepWord();
      if (_ended) return;
      if (until != null) reach.wordsOverBy(until);
      if (word != null && word.isOf(pairedPc.value?.endpointId)) {
        reach.sleeps(word);
      }
    } catch (_) {
      // A keychain it can't read leaves the phone as with no word.
    }
  }

  /// [keeping], a write of the keychain's, whose failure leaves the phone as
  /// with no word.
  void _keepsAsleep(Future<void>? keeping) =>
      unawaited(keeping?.catchError((Object _) {}));

  void _unhearAsleep() {
    _stopsHearingAsleep?.call();
    _stopsHearingAsleep = null;
  }

  VoidCallback? _stopsHearingAsleep;

  /// With a token in hand, the phone's calls and streams go as a look finds
  /// its PC, beside the watch that says it's paired, never after it (A616):
  /// where the PC takes that token no more, it refuses each, the streams wait
  /// to be paired again ([reconnecting]'s `repaired`), and the watch's word
  /// is taken as it comes ([_heardPairing]).
  void _goesOnceFound() {
    final finds = _ways?.server.finds;
    if (_ended || finds == null || _token == null) return;
    void found() {
      if (!finds.value) return;
      _stopGoingOnceFound();
      _api.paired = true;
    }

    _goesAsFound = () => finds.removeListener(found);
    finds.addListener(found);
    found();
  }

  void _stopGoingOnceFound() {
    _goesAsFound?.call();
    _goesAsFound = null;
  }

  /// Hears no more whether its PC was found ([_goesOnceFound]); none once it
  /// was, or its watch said where the phone stands.
  VoidCallback? _goesAsFound;

  /// Takes in the phone's [model], as its runner said it: told as its watch
  /// next opens, which is now where one opened without it.
  void _tellModel(String? model) {
    if (_ended || model == null || model == _model) return;
    _model = model;
    if (_watches > 0) unawaited(_watchPairing());
  }

  /// The PC's server said, through Anywhere, that this phone isn't paired
  /// with it any more (S574): it stands as its watch says of one unpaired,
  /// which none opens to say there. One heard before its first watch opens,
  /// while its keychain is still read, waits for that: until then it knows no
  /// token of its own, and would take the refused one for one kept since
  /// ([_takeUpKept]).
  void _refusedThere() {
    if (_ended || _watches == 0 || (_ways?.refused.value ?? 0) == 0) return;
    unawaited(
      _heardPairing(wire.PairingState(stand: wire.PairingStand.held), _watches),
    );
  }

  /// Whether it's a phone that pairs on the Wi-Fi, holding no token: one
  /// its server took the token of pairs again on Pair with your PC, the PC
  /// it keeps still named there, as no code is pushed to it (S449; the
  /// coordinator's answer on A315).
  bool get _pairsByQr => _phone && _token == null && _ways != null;

  void _useToken(String? token) {
    _token = token;
    _api.pairedToken = token;
  }

  Future<void> _watchPairing() async {
    if (_ended) return;
    final watch = ++_watches;
    _stopWatchingWhenBack();
    await _pairingWatch?.cancel();
    if (watch != _watches) return;
    _pairingWatch =
        reconnecting<wire.PairingState?>(
          // A phone that holds no token asks FCM for its target at each
          // opening, as it waits for a code pushed there: one it had none
          // for as it started names the one FCM has since. One that holds
          // its pairing's token opens at once and names none (L497): with
          // a paired app's token the server says it's paired whatever the
          // target, which waits behind a forgetting under way, and the
          // phone registers it once FCM gives it. Either tells its model
          // (S574).
          () => _phone && _token == null
              ? Stream.fromFuture(
                  _pushTarget?.call() ?? Future<String?>.value(),
                ).asyncExpand((target) {
                  _named = target;
                  return _api.watchPairing(target, model: _model);
                })
              : () {
                  _named = null;
                  return _api.watchPairing(null, model: _model);
                }(),
          wait: wait,
          last: (state) => state == null,
          reach: reach,
        ).listen(
          (state) => unawaited(_heardPairing(state, watch)),
          onError: (Object _) {},
          // Ended by a server from before pairing, or by its refusal: the
          // watch opens again once the server is back after a drop, as from
          // its update's restart, which claims the open claim then.
          onDone: _watchWhenServerBack,
        );
  }

  void _watchWhenServerBack() {
    _stopWatchingWhenBack();
    _pressEnds();
    void back() {
      _stopWatchingWhenBack();
      unawaited(_watchPairing());
    }

    _watchWhenBack = back;
    reach.heardAgain.addListener(back);
  }

  void _stopWatchingWhenBack() {
    if (_watchWhenBack case final back?) {
      reach.heardAgain.removeListener(back);
    }
    _watchWhenBack = null;
  }

  /// The token this desktop's keychain keeps, as the app starts: while the
  /// keychain asks you something first, the app stands [AppPairing.locked]
  /// (A542).
  Future<String?> _opens(TokenKeep keep) async {
    void asks() {
      if (_ended) return;
      pairing.value = keep.asks.value ? AppPairing.locked : AppPairing.unknown;
    }

    keep.asks.addListener(asks);
    try {
      return await _ofKeep<String?>((keep) => keep.read(), late: _takeUpLate);
    } finally {
      keep.asks.removeListener(asks);
      if (pairing.value == AppPairing.locked) {
        pairing.value = AppPairing.unknown;
      }
    }
  }

  /// What the keychain answers [ask], or null where it doesn't: it failed,
  /// as one that isn't there or stays locked does, or it takes longer than
  /// [_keepWithin], when what it answers in the end is told to [late]. The
  /// pairing goes on either way (A537): the token is its server's and this
  /// app's, and the keychain only spares the next start its claim.
  Future<T?> _ofKeep<T>(
    Future<T> Function(TokenKeep keep) ask, {
    void Function(T answer)? late,
  }) async {
    final keep = _keep;
    if (keep == null || _keepHangs) return null;
    final asked = ask(keep);
    try {
      return await _within(asked, keep.asks);
    } on TimeoutException {
      _keepHangs = true;
      unawaited(
        asked.then<void>((answer) {
          _keepHangs = false;
          late?.call(answer);
        }, onError: (Object _) => _keepHangs = false),
      );
      return null;
    } catch (_) {
      return null;
    }
  }

  /// [asked]'s answer within [_keepWithin], which starts over once [asks]
  /// says that a question of the keychain's was answered, however long it
  /// stood.
  ///
  /// Throws [TimeoutException] with none by then.
  static Future<T> _within<T>(
    Future<T> asked,
    ValueListenable<bool> asks,
  ) async {
    final late = Completer<Never>();
    late.future.ignore();
    Timer? limit;
    void look() {
      limit?.cancel();
      limit = asks.value
          ? null
          : Timer(_keepWithin, () {
              late.completeError(TimeoutException('No answer', _keepWithin));
            });
    }

    asks.addListener(look);
    look();
    try {
      return await Future.any([asked, late.future]);
    } finally {
      asks.removeListener(look);
      limit?.cancel();
    }
  }

  /// The token this app's first read of its keychain gave after the pairing
  /// went on without it: taken up, unless the app was paired meanwhile.
  void _takeUpLate(String? token) {
    if (_ended || token == null || _token != null || _claiming) return;
    _useToken(token);
    unawaited(_watchPairing());
  }

  /// Takes up a token kept since it last read its keychain, as the phone's
  /// push handler keeps one behind the app: the watch opens again with it.
  /// Whether there was one.
  Future<bool> _takeUpKept() async {
    if (_ended) return false;
    final kept = await _ofKeep((keep) => keep.read());
    if (_ended || kept == null || kept == _token) return false;
    _useToken(kept);
    await _watchPairing();
    return true;
  }

  /// Takes in what the server says of where this app stands, on the
  /// [watch]th opening of its watch: nothing once a newer one opened.
  Future<void> _heardPairing(wire.PairingState? state, int watch) async {
    bool newer() => watch != _watches;
    if (newer()) return;
    _stopGoingOnceFound();
    switch (state?.stand) {
      case null || wire.PairingStand.unknown:
        // A server from before pairing takes what you send as it did.
        pairing.value = _pairsByQr ? AppPairing.unpaired : AppPairing.unknown;
        _goesPaired();
      case wire.PairingStand.paired:
        _justRefused = false;
        pairing.value = AppPairing.paired;
        _goesPaired();
      case final stand:
        // Its calls and streams wait till it's paired again (S446).
        _api.paired = false;
        // Its own claim, under way, opens the watch again once it's done.
        if (_claiming) return;
        // A token kept since this watch opened, as the phone's push handler
        // keeps one behind the app, pairs it.
        if (await _takeUpKept() || newer()) return;
        await _forgetToken();
        final refused = _justRefused;
        _justRefused = false;
        final free = stand == wire.PairingStand.open;
        // The open claim is free, or it's held since this app asked for it
        // and lost the answer, which is asked for again.
        if (!_phone && (free && !refused || _secrets.containsKey(null))) {
          await _claimOpen();
        } else if (!_phone && (free || (state?.pairsHere ?? false))) {
          pairing.value = AppPairing.heldHere;
          _pressEnds();
        } else {
          // A phone that named no target, FCM having none yet, is told
          // only of the open claim, which isn't its own: it waits; one
          // that pairs on the Wi-Fi pairs on Pair with your PC (A315).
          pairing.value = _pairsByQr
              ? AppPairing.unpaired
              : stand == wire.PairingStand.held && (!_phone || _named != null)
              ? AppPairing.held
              : AppPairing.waiting;
          _pressEnds();
        }
    }
  }

  /// Takes the open claim, as the desktop app after the update or a reset,
  /// or asks again for the one it lost the answer of. One it's refused, as
  /// another took it first, or as the key of its computer's server wasn't read
  /// (S956), isn't asked for again as its watch opens after it: Pair this app
  /// asks, and so does what the watch says next, as once a server that started
  /// again has another key.
  Future<void> _claimOpen() async {
    try {
      await _claimHere(
        (secret, key) =>
            _api.claimPairing(_platform, null, secret: secret, hereKey: key),
      );
    } on RefusedByServer {
      // Its watch says where the app stands.
    }
  }

  /// Whether a claim of this computer's pairing was just refused this app,
  /// until its watch, opened again after it, says where the app stands.
  var _justRefused = false;

  @override
  Future<void> pairThisApp() async {
    final pressed = _pressed ??= Completer<void>();
    try {
      await _claimHere(
        (secret, key) =>
            _api.claimPairingInstead(_platform, secret: secret, hereKey: key),
      );
    } on RefusedByServer {
      _pressEnds();
      rethrow;
    }
    // With its token in hand, or its answer lost and asked for again, it's
    // the watch that says how it ends.
    await pressed.future;
  }

  /// Where the key of this computer's server may be read, the likeliest first
  /// (S956); none for a phone, and for a build that names its server.
  Future<List<Future<String?> Function()>> Function()? _hereKeys;

  /// What [claim] gives with the key its computer's server wrote, wherever it
  /// may be read, one place after another. One that's refused is read there
  /// again, since a server that started meanwhile wrote another. With none
  /// read, it's asked with none, as a server from before the key takes it.
  ///
  /// Throws the server's [RefusedByServer] once every key read is refused.
  Future<wire.PairingToken> _withHereKey(
    Future<wire.PairingToken> Function(String? key) claim,
  ) async {
    RefusedByServer? refused;
    final tried = <String>{};
    for (final read in await _hereKeys?.call() ?? const []) {
      for (
        var key = await read();
        key != null && tried.add(key);
        key = await read()
      ) {
        try {
          return await claim(key);
        } on RefusedByServer catch (refusal) {
          refused = refusal;
        }
      }
    }
    if (refused != null) throw refused;
    return claim(null);
  }

  /// Claims this computer's pairing by [claim]: its token is used at once,
  /// kept or not, and the watch opened again with it (A537). With no answer,
  /// as from a server that went or that's slow, the watch says where the app
  /// stands, and the claim is asked again with its secret from there.
  ///
  /// Throws the server's [RefusedByServer] when it refuses it.
  Future<void> _claimHere(
    Future<wire.PairingToken> Function(String secret, String? key) claim,
  ) async {
    if (_claiming) return;
    _claiming = true;
    try {
      final secret = _secrets[null] ??= _newSecret();
      final token = (await _withHereKey((key) => claim(secret, key))).token;
      _secrets.remove(null);
      if (_ended) return;
      _useToken(token);
      unawaited(_keeps(token));
    } on RefusedByServer catch (refused) {
      _secrets.remove(null);
      _justRefused = !refused.passes;
      rethrow;
    } catch (_) {
      // Its secret stays, for the next ask.
    } finally {
      _claiming = false;
      unawaited(_watchPairing());
    }
  }

  /// Keeps [token], this desktop's, however long its keychain takes, as one
  /// that still asks you something: nothing waits for it. One that can't be
  /// kept pairs this run (A537).
  Future<void> _keeps(String token) async {
    try {
      await _keep?.write(token);
      // The desktop says nothing of it (the pairing page, 9).
      await _keep?.tell();
    } on Object {
      // The next start asks for its pairing again.
    }
  }

  /// Claims with [code] by [claim], and once more where its answer is lost
  /// on its way: the code may be spent by then, and the claim's secret, the
  /// same for the code each time it's asked, has the server answer it again
  /// (A537).
  Future<wire.PairingToken> _claimWith(
    String code,
    Future<wire.PairingToken> Function(String secret) claim,
  ) async {
    final secret = _secrets[code] ??= _newSecret();
    wire.PairingToken claimed;
    try {
      claimed = await claim(secret);
    } on RefusedByServer {
      rethrow;
    } catch (_) {
      if (_ended) rethrow;
      claimed = await claim(secret);
    }
    _secrets.remove(code);
    return claimed;
  }

  /// A claim's secret: 32 bytes of the system's own randomness.
  static String _newSecret() {
    final random = Random.secure();
    return base64Url.encode([
      for (var at = 0; at < 32; at++) random.nextInt(256),
    ]);
  }

  /// Forgets a token the server no longer takes: the PC kept stays, named
  /// on Pair with your PC until a new QR replaces it (A315).
  Future<void> _forgetToken() async {
    if (_token == null) return;
    // A phone owes Google its forgetting from before its token goes, so
    // that one that stops between the two still owes it (L497).
    if (_phone) {
      try {
        await _keep?.oweForgetting(true);
      } catch (_) {
        // Its token goes all the same: the server no longer takes it.
      }
    }
    await _ofKeep((keep) => keep.clear());
    _useToken(null);
    // The pictures of its chats go with it.
    _pictures.forget();
    _forgotten.value = true;
  }

  /// The EndpointId this app's claim names (anywhere.md, *How the two
  /// meet*; A331): a phone's own, its key made on the first claim that
  /// needs it and kept from then on; none for a desktop.
  Future<String?> _claimedAs() async =>
      _phone ? (await _keep?.phoneKey())?.endpointId : null;

  /// Claims with [code], the one its server pushed to the phone, where
  /// the app's calls go, naming the phone's EndpointId: its token is used
  /// at once, and kept after.
  @override
  Future<void> pairWith(String code) async {
    // While it claims, what the watch says is its own claim's doing: it
    // shows no reset line.
    _claiming = true;
    final String token;
    try {
      final endpointId = await _claimedAs();
      token = (await _claimWith(
        code,
        (secret) => _api.claimPairing(
          _platform,
          code,
          endpointId: endpointId,
          model: _model,
          secret: secret,
        ),
      )).token;
      // One that ended meanwhile keeps nothing (A387).
      if (_ended) return;
      // Its calls carry the token at once; the keychain keeps it after.
      _useToken(token);
    } finally {
      _claiming = false;
      // Opened again, with the token it got, or, refused, to say where it
      // stands: what the watch said while it claimed is dropped.
      await _watchPairing();
    }
    await _keep?.write(token);
  }

  /// Finds the first of the PC's ways in that answers, and claims there,
  /// over an https of their own that takes its key alone, and a client of
  /// its own with no token ([PhoneWays.pairingWith],
  /// [ServerApi.claimPairingAt]), naming the phone's EndpointId: the PC
  /// before it, where the calls and streams still go, over an https that
  /// takes its key alone, gives none of its token to it, nor takes the new
  /// PC's key. The answer names the server's EndpointId, which must be the
  /// QR's; a QR that names none, as Type it's, takes the answer's, which
  /// came over the https its typed key pinned (anywhere.md, *How the two
  /// meet*; A331). Where none of its ways in answers, a QR's pairing
  /// ticket takes it through Anywhere (A332). Paired, the PC, with that
  /// EndpointId, and its token are
  /// kept as one, then the calls and streams go to that way in with that
  /// token, and where the answer says Anywhere's endpoint stands is kept
  /// as where the phone's first dial through Anywhere goes (S610); else
  /// nothing changed. Of two claims, as Scan's reopened while
  /// its first still claims, the newest wins: one that ends after a newer
  /// one started keeps nothing (A315).
  @override
  Future<void> pairOnWiFi(PairingQr qr) async {
    final ways = _ways;
    if (ways == null) {
      throw UnsupportedError('Only a phone pairs with its PC on the Wi-Fi');
    }
    final pc = PairedPc.of(qr);
    final claim = ++_claimsOnWiFi;
    bool newer() => claim != _claimsOnWiFi;
    final ({Uri address, wire.PairingToken claimed}) paired;
    final PairedPc kept;
    // What the watch says meanwhile, of the PC before, isn't a reset.
    _claiming = true;
    try {
      final endpointId = await _keeping(pc, _claimedAs);
      paired = await ways.pairingWith(
        pc,
        // None goes once it ended, its ways in found meanwhile (A387).
        (address) => _ended
            ? throw StateError('Its paired runtime ended')
            : _claimingFrom(
                pc,
                () => _claimWith(
                  qr.code,
                  (secret) => _api.claimPairingAt(
                    address,
                    _platform,
                    qr.code,
                    endpointId: endpointId,
                    model: _model,
                    secret: secret,
                  ),
                ),
              ),
        ticket: qr.ticket,
      );
      if (newer()) return;
      // The claim's answer names the server's EndpointId, which a QR naming
      // one must match (A331). A typed code, or an older QR that names none,
      // keeps the answer's: that answer comes over the https the QR's
      // certificate key pins, so it's as trusted as the QR.
      final answered = paired.claimed.endpointId;
      if (qr.endpointId != null && answered != qr.endpointId) {
        throw NotFromThisPc(pc);
      }
      kept = pc.reaching(answered);
      await _keeping(
        pc,
        () async => _keep?.writePaired(paired.claimed.token, kept),
      );
      // Ended, or a newer claim started, while the keychain kept it: its
      // token goes again, unless the newer kept its own since (A387).
      if (newer()) {
        await _forgetClaimed(paired.claimed.token);
        return;
      }
    } finally {
      if (!newer()) _claiming = false;
    }
    // Nothing waits between these: no call goes out to either PC with the
    // other's token.
    ways.paired(kept, address: paired.address);
    reach.pairedAnew();
    _useToken(paired.claimed.token);
    // Where Anywhere's endpoint stood as the PC answered (S610;
    // anywhere.md, What ruddr.sh does): the phone's first dial from another
    // network goes there before it asks ruddr.sh. It only spares that dial
    // its lookup, so a keychain that can't keep it leaves the pairing as it
    // stands, as writePaired's tidying does.
    final server = kept.endpointId;
    final at = _anywhereAtIn(paired.claimed);
    if (server != null && at != null) {
      try {
        await _keep?.keepAnywhereAt(server, at);
      } on Object {
        // The first dial from another network asks ruddr.sh then.
      }
    }
    await _watchPairing();
  }

  /// [claim], sent to [pc] at the way in that answered (A571): what it
  /// fails with is why the phone isn't paired, by the kind its server gives
  /// it, an answer that never came among them.
  static Future<wire.PairingToken> _claimingFrom(
    PairedPc pc,
    Future<wire.PairingToken> Function() claim,
  ) async {
    try {
      return await claim();
    } on RefusedByServer catch (refused) {
      throw switch (refused.kind) {
        wire.AgentErrorKind.unauthorized => CodeRefused(pc),
        wire.AgentErrorKind.heldOff => HeldOff(pc),
        _ => ClaimBroke(pc),
      };
    } on Object {
      throw ClaimBroke(pc);
    }
  }

  /// [work] on the phone's keychain as it pairs with [pc]: one it can't do
  /// is [PairingNotKept].
  static Future<T> _keeping<T>(PairedPc pc, Future<T> Function() work) async {
    try {
      return await work();
    } on Object {
      throw PairingNotKept(pc);
    }
  }

  /// Where Anywhere's endpoint stood as [claimed], a claim's answer, names
  /// it (S610): its home relay and its direct addresses; none where it
  /// names neither, as a server from before it does, or one whose endpoint
  /// isn't bound.
  static AnywhereAt? _anywhereAtIn(wire.PairingToken claimed) {
    final relays = [?claimed.homeRelay];
    final directs = claimed.directs ?? const <String>[];
    if (relays.isEmpty && directs.isEmpty) return null;
    return (relays: relays, directs: directs);
  }

  /// Forgets [token], a claim's that came back once it ended or a newer one
  /// started, while the keychain still holds it.
  Future<void> _forgetClaimed(String token) async {
    final keep = _keep;
    if (keep != null && await keep.read() == token) await keep.clear();
  }

  @override
  ValueListenable<PairedPc?> get pairedPc => _ways?.kept ?? _kept ?? _noPc;

  /// What a desktop, or a phone with no ways, keeps of a PC: none.
  static final _noPc = ValueNotifier<PairedPc?>(null);

  @override
  ValueListenable<bool> get pcAnswers => _ways?.answers ?? _answers;

  /// What a desktop, or a phone with no ways, says of its PC's ways in:
  /// that they answer, as it has none to look at.
  static final _answers = ValueNotifier(true);

  @override
  Future<String?> keyAt(String host, int port) =>
      _ways?.keyAt(host, port) ??
      (throw UnsupportedError('Only a phone reads a PC\'s key'));

  @override
  Future<bool> pairedUntold() async {
    final keep = _keep;
    if (keep == null || await keep.read() == null) return false;
    return !await keep.told();
  }

  @override
  Future<void> pairedTold() async => _keep?.tell();

  /// The server's `pairing.pairPhone` (S448), as [phonePairingOf] reads
  /// it, opened again as it drops, for a fresh code, until a phone paired.
  /// A server from before it, or one whose code comes without its Wi-Fi
  /// listener's port and key, refuses: never a QR without the key, which a
  /// phone pins (the coordinator on A308, 1).
  @override
  Stream<PhonePairing> pairPhone() => Stream.multi((listener) {
    late final StreamSubscription<wire.PhonePairingEvent?> events;
    events =
        _watched(
          _api.pairPhone,
          last: (event) =>
              event == null || event.kind == wire.PhonePairingEventKind.paired,
        ).listen(
          (event) {
            switch (event) {
              case null:
                unawaited(events.cancel());
                listener
                  ..addError(const ServerTooOld('pair on your Wi-Fi'))
                  ..close();
              case wire.PhonePairingEvent(
                kind: wire.PhonePairingEventKind.code,
                code: wire.PairingQr(port: null) || wire.PairingQr(key: null),
              ):
                unawaited(events.cancel());
                listener
                  ..addError(const NoWiFiPairing())
                  ..close();
              case final event:
                if (phonePairingOf(event) case final pairing?) {
                  listener.add(pairing);
                }
            }
          },
          onError: listener.addError,
          onDone: listener.close,
        );
    listener.onCancel = events.cancel;
  });

  /// The server's `pairing.phones` (S574), as [pairedPhonesOf] reads it,
  /// opened again as it drops; none from a server from before it.
  @override
  Stream<List<PairedPhone>> pairedPhones() => _watched(
    _api.pairedPhones,
    last: (event) => event == null,
  ).expand((event) => [if (event != null) ?pairedPhonesOf(event)]);

  @override
  Future<void> unpairPhone(int phone) => _api.unpairPhone(phone);

  /// The server's `pairing.leave` (S574). Its answer stands this phone
  /// unpaired: its watch says so too, but for one whose stream ended first,
  /// as the last phone's to leave a Mac or a Linux PC, which shuts your
  /// network out then (S573).
  @override
  Future<void> leave() async {
    final lost = Completer<Never>();
    void heard() {
      if (reach.value.lost && !lost.isCompleted) {
        lost.completeError(const OutOfReach());
      }
    }

    reach.addListener(heard);
    try {
      // One out of reach already, or as it asks, isn't waited for.
      heard();
      await Future.any([
        lost.future,
        if (!lost.isCompleted) _api.leavePairing(),
      ]);
    } on RefusedByServer {
      // It's unpaired already, as from the desktop a moment ago.
    } on wire.ServerpodClientUnauthorized {
      // As such.
    } on ServerLacks {
      throw const ServerTooOld('unpair one phone');
    } on Exception {
      throw const OutOfReach();
    } finally {
      reach.removeListener(heard);
    }
    _api.paired = false;
    await _forgetToken();
    if (_pairsByQr) pairing.value = AppPairing.unpaired;
  }

  @override
  Future<String> signIn({PlanCycle? checkout}) => switch (checkout) {
    final cycle? => _api.signIn(
      plan: wire.MachinePlanName.anywhere,
      cycle: _wireCycleOf(cycle),
    ),
    null => _api.signIn(),
  };

  @override
  Future<String> checkoutLink(PlanCycle cycle) => _api.siteLink(
    wire.SiteLinkPage.checkout,
    plan: wire.MachinePlanName.anywhere,
    cycle: _wireCycleOf(cycle),
  );

  @override
  Future<AnywherePrice?> anywherePrice() async => switch (await _api.price()) {
    final price? => (amount: price.amount, currency: price.currency),
    null => null,
  };

  /// [cycle] as the server's account takes it.
  static wire.MachinePlanCycle _wireCycleOf(PlanCycle cycle) => switch (cycle) {
    PlanCycle.monthly => wire.MachinePlanCycle.monthly,
    PlanCycle.yearly => wire.MachinePlanCycle.yearly,
  };

  /// The server's `machine.rename` (S448): the machine's stream tells the
  /// name it gave.
  @override
  Future<void> renameMachine(String name) async {
    await _api.renameMachine(name);
  }

  @override
  Future<ServerChanges> serverChanges() async {
    final held = _runs;
    final said = await _api.changes(held: held?.mark);
    if (held != null && said.asHeld) return held.runs;
    final runs = serverChangesOf(said);
    _runs = switch (said.mark) {
      final mark? => (mark: mark, runs: runs),
      null => null,
    };
    return runs;
  }

  /// What the server last said it runs, by the mark it came with, which the
  /// app gives back as it asks again (A461): the server alone says whether
  /// it still stands. None from a server that gives no mark.
  ({String mark, ServerChanges runs})? _runs;

  @override
  Future<AnswerReported> reportAnswer(
    AnswerReport report, {
    String? sendId,
  }) async {
    final outcome = await _api.reportAnswer(
      wire.AnsweredWrong(
        quote: report.quote,
        words: report.words,
        agent: wireKindOf(report.agent),
        model: report.model,
      ),
      sendId: sendId,
    );
    return switch (outcome) {
      wire.AnswerReportOutcome.sent => AnswerReported.sent,
      wire.AnswerReportOutcome.tooMany => AnswerReported.tooMany,
      // A word this app doesn't know reads as out of reach (S581).
      wire.AnswerReportOutcome.unreachable ||
      wire.AnswerReportOutcome.unknown => AnswerReported.unreachable,
    };
  }

  /// [entry], one of yours the server made, as the decision's thread keeps it.
  static DecisionEntry _madeInDecision(wire.DecisionEntry entry) =>
      _known(decisionEntryOf(entry));

  /// [entry], one of yours the server made, as the page's threads keep it.
  static PageEntry _madeOnPage(wire.PageEntry entry) =>
      _known(pageEntryOf(entry));

  /// [entry], one the server made, as the app has it: one of a kind it doesn't
  /// know, as a later server's, fails the call.
  static T _known<T extends Object>(T? entry) =>
      entry ??
      (throw StateError('the server made an entry the app has no kind for'));

  /// [bytes] as a list, over the same memory.
  static Uint8List _listOf(ByteData bytes) =>
      bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes);

  /// What [open] opens, opened again as it drops ([reconnecting]), with
  /// this backend's waits and reach, and none while [rests] is true. The
  /// server's refusal ends it, so that a view that waits on it says why, and
  /// offers to read again only where that can help (A132).
  Stream<T> _watched<T>(
    Stream<T> Function() open, {
    T Function()? dropped,
    bool Function(T event)? last,
    ValueListenable<bool>? rests,
  }) => reconnecting(
    open,
    wait: wait,
    reach: reach,
    repaired: _repaired,
    dropped: dropped,
    last: last,
    rests: rests,
  );
}

/// The pages as the server's one watch of them tells them, for the window's
/// lists of them, the agents' pages and the issues' (S591), each told its own:
/// the watch opens for the first list that hears it and ends with the last,
/// and a list that comes meanwhile starts on them as they stand.
class _PagesHeard {
  _PagesHeard(this._watch, {required this._asKept});

  final Stream<List<AgentPage>> Function() _watch;

  /// Whether they're as the phone kept them, the server yet to tell its own.
  final bool Function() _asKept;

  /// As last told; none before they are.
  List<AgentPage>? _pages;
  StreamSubscription<List<AgentPage>>? _changes;

  /// Each list that hears it: whether it's the issues', and its own as it last
  /// heard them, none before it did, or since it heard an error.
  final _lists =
      <
        MultiStreamController<List<AgentPage>>,
        ({bool issues, List<AgentPage>? heard})
      >{};

  /// The issues' pages, or every other.
  Stream<List<AgentPage>> listed({required bool issues}) =>
      Stream.multi((list) {
        _lists[list] = (issues: issues, heard: null);
        _tell(list);
        if (_changes == null) _open();
        list.onCancel = () {
          _lists.remove(list);
          if (_lists.isNotEmpty) return null;
          final changes = _changes;
          _changes = null;
          _pages = null;
          return changes?.cancel();
        };
      });

  /// Opens the watch, which tells each list its own.
  void _open() => _changes = _watch().listen(
    (pages) {
      _pages = pages;
      _lists.keys.toList().forEach(_tell);
      if (_asKept()) return;
      for (final asked in _takeAsked()) {
        asked.complete();
      }
    },
    onError: (Object error, StackTrace stack) {
      for (final MapEntry(key: list, value: (:issues, heard: _))
          in _lists.entries.toList()) {
        _lists[list] = (issues: issues, heard: null);
        list.addError(error, stack);
      }
      for (final asked in _takeAsked()) {
        asked.completeError(error, stack);
      }
    },
    // Refused, it's opened again for the next list that asks.
    onDone: () => _changes = null,
  );

  /// Each read asked for again ([again]), until the server told it.
  var _asked = <Completer<void>>[];

  List<Completer<void>> _takeAsked() {
    final asked = _asked;
    _asked = [];
    return asked;
  }

  /// Opens the watch again, for the server to tell them as they are now, and
  /// is done once the lists heard them; at once with no list to hear them.
  Future<void> again() {
    if (_lists.isEmpty) return Future.value();
    final read = Completer<void>();
    _asked.add(read);
    unawaited(_changes?.cancel());
    _open();
    return read.future;
  }

  /// Tells [list] its own among the pages, unless they stand as it heard them.
  void _tell(MultiStreamController<List<AgentPage>> list) {
    final (pages, at) = (_pages, _lists[list]);
    if (pages == null || at == null) return;
    final (:issues, :heard) = at;
    final its = List<AgentPage>.unmodifiable([
      for (final page in pages)
        if ((page.issue != null) == issues) page,
    ]);
    if (heard != null && _same(its, heard)) return;
    _lists[list] = (issues: issues, heard: its);
    list.add(its);
  }

  /// Whether [now] holds the very pages [before] did, in their order: one told
  /// again is another.
  static bool _same(List<AgentPage> now, List<AgentPage> before) =>
      now.length == before.length &&
      now.indexed.every((each) => identical(each.$2, before[each.$1]));
}

/// A row the server told, by its [id]: the server's own, which the phone
/// keeps, and what the window shows of it, null for one of a kind or a state
/// the app doesn't know.
typedef _Told<W, S> = ({int id, W row, S? shown});

/// A move of a list's keyed rows, as [ServerBackend._keyedRows] holds
/// them: all of them again, one changed or come, one gone, or read.
sealed class _RowsMove<K, R> {
  const _RowsMove();
}

final class _RowsSnapshot<K, R> extends _RowsMove<K, R> {
  const _RowsSnapshot(this.rows, {this.repository, this.read = false});

  final List<R> rows;

  /// Whether they are read as they come, as a copy that stands while
  /// GitHub is out of reach ([_CopyReach.stands]).
  final bool read;

  /// The repository they're of, where the server names it (S673).
  final String? repository;
}

final class _RowChanged<K, R> extends _RowsMove<K, R> {
  const _RowChanged(this.row);

  final R row;
}

final class _RowRemoved<K, R> extends _RowsMove<K, R> {
  const _RowRemoved(this.key);

  final K key;
}

final class _RowsRead<K, R> extends _RowsMove<K, R> {
  const _RowsRead();
}

/// How the server's copy of what a repository holds on GitHub, its pull
/// requests, its issues or one of them, stands to it, as their snapshots and their
/// reaches tell it: when it last matched GitHub, null before it ever did,
/// and whether GitHub was reached the last time it was read, which stands
/// through a snapshot that doesn't know, as one of a server just started,
/// and is so from a server that tells neither.
final class _CopyReach {
  DateTime? readAt;
  var reached = true;

  void told({required DateTime? readAt, required bool? reached}) {
    this.readAt = readAt;
    this.reached = reached ?? this.reached;
  }

  /// Whether a snapshot is read as it comes: with GitHub out of reach, the
  /// copy as it last matched it is what there is to show. One that never
  /// matched it says nothing of what GitHub holds.
  bool get stands => since != null;

  /// Since when the copy stands so; null for one that doesn't.
  DateTime? get since => reached ? null : readAt;
}

/// What the server tells beside the rows moved, as an issue list's looks
/// or its reach of GitHub (S579): told again, the rows as they stand; with
/// [read], as a reach, read from then on, as a `read` would.
final class _RowsBeside<K, R> extends _RowsMove<K, R> {
  const _RowsBeside({this.read = false});

  final bool read;
}

/// The server can't tell them, as one from before their stream (S745).
final class _RowsUntold<K, R> extends _RowsMove<K, R> {
  const _RowsUntold();
}

/// What came of a review so far ([ServerBackend.watchReviewArrival]), told
/// as its stream tells it.
final class _ReviewArrivals {
  var last = const ReviewArrival();
  final told = StreamController<ReviewArrival>.broadcast();

  /// How many read it, or hear it.
  var holds = 0;

  /// Its review is read, or read again: how far its code is comes anew, what
  /// GitHub said of it kept.
  void begins() {
    if (last.coming == null) return;
    _tells(
      ReviewArrival(
        github: last.github,
        checks: last.checks,
        pullStanding: last.pullStanding,
        closes: last.closes,
      ),
    );
  }

  void comes({
    ReviewComing? coming,
    ReviewGitHub? github,
    ReviewChecks? checks,
    PullStanding? pullStanding,
    List<PullRequestIssue>? closes,
  }) => _tells(
    ReviewArrival(
      coming: coming ?? last.coming,
      github: github ?? last.github,
      checks: checks ?? last.checks,
      pullStanding: pullStanding ?? last.pullStanding,
      closes: closes ?? last.closes,
    ),
  );

  void _tells(ReviewArrival arrival) {
    if (arrival == last) return;
    last = arrival;
    told.add(arrival);
  }
}
