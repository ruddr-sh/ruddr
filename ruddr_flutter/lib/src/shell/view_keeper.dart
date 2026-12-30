import 'dart:async';
import 'dart:ui' show AppExitResponse;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/widgets.dart' show AppLifecycleListener;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderListenable;

import '../backend/backend.dart' show chatsProvider, projectsProvider;
import '../model/chat.dart';
import '../model/page.dart' show PageId;
import '../model/project.dart';
import 'chat_terminals.dart' show shownTerminalsProvider;
import 'code_left.dart' show codeMovesProvider;
import 'decisions_state.dart';
import 'files_state.dart'
    show
        filesFrontProvider,
        filesLeftProvider,
        filesOpensProvider,
        FilesOf,
        FilesPlace,
        filesPlaceProvider,
        FilesSpot;
import 'handed_view.dart';
import 'list_spots.dart' show chatsSpotProvider;
import 'new_chat.dart' show NewChat, NewChatPlace, newChatProvider;
import 'open_chat.dart';
import 'pages_state.dart';
import 'project_work.dart' show CodeShows, codeShowsProvider;
import 'rail_state.dart';
import 'reopen.dart' show reopenArgs;
import 'review_left.dart' show reviewLeftProvider;
import 'review_state.dart';
import 'trail.dart' show trailProvider;

/// The page the side panel that shows holds, as [read] reads it, whose place
/// [viewArgs] takes.
PageId? pageInPanel(T Function<T>(ProviderListenable<T> provider) read) =>
    read(sidePanelsProvider)[read(panelOwnerProvider)]?.agentPage;

/// The window's view as it stands, as [reopenArgs] says it, for a Reopen and
/// The window's view as it stands, as [reopenArgs] says it, for a Reopen and
/// for the next start alike: the open chat, the new one or the project's
/// view, the rail's own, and each side panel as it was left, as [read] reads
/// them, the page in the one that shows standing at [spot]; and, with
/// [code], where the code of each review and each Files stands (L630).
List<String> viewArgs(
  T Function<T>(ProviderListenable<T> provider) read, {
  PageSpot? spot,
  bool stands = false,
}) {
  final chat = read(openChatProvider);
  final chats = read(chatsProvider).value ?? const <Chat>[];
  final panels = read(sidePanelsProvider);
  final shows = read(panelOwnerProvider);
  // The rail's view (A255): the project open in Projects while the rail
  // shows it, and the view of it the chat area shows, whose panel goes with
  // the chats'.
  final project = read(railProvider).view == RailView.projects
      ? read(openProjectProvider)?.id
      : null;
  final view = switch (read(openPageProvider)) {
    (final project, final page) => (project.id, page),
    null => null,
  };
  // The panel that shows tells where its page stands now; each other, where
  // its page stood as the chat area left it.
  SidePanel handed(Object? owner) {
    final panel = panels[owner] ?? const SidePanel();
    return owner == shows ? panel.at(spot) : panel;
  }

  final panel = handed(chat?.id);
  final other = <Object?, SidePanel>{
    // A chat that's gone takes its panel with it.
    for (final owner in panels.keys)
      if (owner is ChatId &&
          owner != chat?.id &&
          chats.any((each) => each.id == owner))
        owner: handed(owner),
    ?view: handed(view),
  };
  final codeShows = project == null
      ? CodeShows.work
      : read(codeShowsProvider(project));
  // Where each Files that shows stands (A278): Code's, and each chat's Code
  // door's in a panel, by the chat and its project.
  ProjectId? projectOf(ChatId chat) =>
      chats.where((each) => each.id == chat).firstOrNull?.projectId;
  final reviews = [
    for (final held in [panel, ...other.values]) held.code.review,
  ].whereType<PageId>();
  final files = project == null || codeShows != CodeShows.files
      ? null
      : FilesOf(project);
  final doors = <ChatId, FilesOf>{
    for (final held in [panel, ...other.values])
      if (held.code case CodeHeld(shows: CodeShows.files, of: final chat?))
        if (projectOf(chat) case final project?)
          chat: FilesOf(project, chat: chat),
  };
  final named = [
    for (final held in [panel, ...other.values]) ?held.code.named.lastOrNull,
  ];
  // Where [files] stand, at the file a link opened there last, if one did, which
  // the next window opens to alone (A731).
  FilesPlace placeOf(FilesOf files) =>
      read(filesPlaceProvider(read(filesFrontProvider(files))));
  // Where the file open there stands, as its view tells it now.
  FilesSpot? standsIn(FilesOf files) {
    if (!stands) return null;
    final front = read(filesFrontProvider(files));
    return read(
      filesLeftProvider(front),
    ).at(placeOf(files).file, read(filesOpensProvider(front)));
  }

  return reopenArgs(
    chat: chat?.id,
    archived: chat?.archived ?? false,
    newChat: read(newChatProvider.select(_leftOpen)),
    panel: panel,
    other: other,
    project: project,
    page: view?.$2,
    code: codeShows,
    files: files == null ? null : placeOf(files),
    fileSpot: files == null ? null : standsIn(files),
    doors: {
      for (final MapEntry(key: chat, value: door) in doors.entries)
        chat: placeOf(door),
    },
    // And the file a name opened over a door (A529).
    named: {for (final files in named) files: placeOf(files)},
    namedSpots: {for (final files in named) files: ?standsIn(files)},
    doorSpots: {
      for (final MapEntry(key: chat, value: door) in doors.entries)
        chat: ?standsIn(door),
    },
    // Where you stand in each review a panel holds (A251), and its code.
    places: {
      for (final review in reviews) review: read(reviewPlaceProvider(review)),
    },
    spots: {
      if (stands)
        for (final review in reviews)
          review: ?read(
            reviewLeftProvider(review),
          ).handedAt(read(reviewPlaceProvider(review))),
    },
    // The tab each chat's terminals show (A257).
    terminals: read(shownTerminalsProvider),
    // Where each thing the panels hold was opened from (A520, A522).
    trail: read(trailProvider),
    list: stands ? read(chatsSpotProvider).stands : null,
  );
}

/// Where [draft], the new chat open now, starts, for the next start to open
/// it again (L633); null for none, and for one whose first message went,
/// which is a chat of the list's from then on.
NewChatPlace? _leftOpen(NewChat? draft) =>
    draft?.starting == null ? draft?.place : null;

/// What the window was started with, in `reopenArgs`' own words: the view a
/// Reopen passed, or the one the last window kept, which it opens to.
final startArgsProvider = Provider<List<String>>((ref) => const []);

/// Whether the window stands where it opens: the server listed its chats and
/// its projects, and the chat it opens with came in, or won't. Until then
/// its view names none of what was left.
final _cameInProvider = Provider<bool>(
  (ref) =>
      ref.watch(comingChatProvider) == null &&
      ref.watch(chatsProvider.select((chats) => chats.hasValue)) &&
      ref.watch(projectsProvider.select((projects) => projects.hasValue)),
);

/// The window's view as it changes, but for how far down a page, a file's
/// code or the chats' list stands, which each says of itself as it moves;
/// null until it came in.
final _viewProvider = Provider<List<String>?>(
  (ref) => ref.watch(_cameInProvider) ? viewArgs(ref.watch) : null,
);

/// Keeps the window's view for the next start ([handedViewProvider]) from
/// when the window reads it (A490).
final viewKeeperProvider = Provider<ViewKeeper>(ViewKeeper._);

/// Keeps where you are in the window as it changes, once it rests, and
/// before the app exits: never while the server hasn't said yet what there
/// is to open, so that a start that ends before it answers loses nothing of
/// the last one's.
class ViewKeeper {
  ViewKeeper._(this._ref) {
    if (_ref.watch(handedViewProvider) == null) return;
    _ref.listen(_viewProvider, (was, now) {
      if (!listEquals(was, now)) _moved();
    }, fireImmediately: true);
    final spots = _ref.read(pageSpotsProvider)..addListener(_moved);
    final code = _ref.read(codeMovesProvider)..addListener(_moved);
    final chats = _ref.read(chatsSpotProvider)..addListener(_moved);
    final closing = AppLifecycleListener(onExitRequested: _beforeExit);
    _ref.onDispose(() {
      spots.removeListener(_moved);
      code.removeListener(_moved);
      chats.removeListener(_moved);
      closing.dispose();
      _rest?.cancel();
    });
  }

  /// How long the view rests before it's kept, so that a scroll is kept as
  /// it ends, never on its way.
  static const rest = Duration(milliseconds: 500);

  /// How long the app's exit waits for the file at the most.
  static const exitWaits = Duration(seconds: 2);

  final Ref _ref;
  Timer? _rest;

  /// Whether a Reopen handed the view over, which stands from then on.
  var _handed = false;

  void _moved() {
    _rest?.cancel();
    _rest = Timer(rest, _keep);
  }

  /// Keeps the view as it stands, its page where its pane last heard it, its
  /// code and the chats' list where they stand, if it isn't the one kept.
  void _keep() {
    _rest?.cancel();
    if (_handed || !_ref.read(_cameInProvider)) return;
    final page = pageInPanel(_ref.read);
    final spot = page == null
        ? null
        : _ref.read(pageSpotsProvider).here(page) ??
              _ref
                  .read(sidePanelsProvider)[_ref.read(panelOwnerProvider)]
                  ?.spot;
    final args = viewArgs(_ref.read, spot: spot, stands: true);
    final file = _ref.read(handedViewProvider)!;
    if (!listEquals(args, file.held)) file.keep(args);
  }

  Future<AppExitResponse> _beforeExit() async {
    _keep();
    await _ref
        .read(handedViewProvider)
        ?.written
        .timeout(exitWaits, onTimeout: () {});
    return AppExitResponse.exit;
  }

  /// The view a Reopen hands the next window, its page standing at [spot],
  /// kept once it's in the file, and nothing after it, as this window goes.
  /// One that goes before the server answered hands on what it was started
  /// with, so that what was left open isn't lost with it.
  Future<List<String>> handOver({PageSpot? spot}) async {
    _handed = true;
    final args = _ref.read(_cameInProvider)
        ? viewArgs(_ref.read, spot: spot, stands: true)
        : _ref.read(startArgsProvider);
    final file = _ref.read(handedViewProvider)?..keep(args);
    await file?.written;
    return args;
  }

  /// Keeps the view again, the window staying, as no new version came.
  void stays() => _handed = false;
}
