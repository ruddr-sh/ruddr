import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart' show GestureBinding, PointerEvent;
import 'package:flutter/scheduler.dart' show SchedulerBinding;
import 'package:flutter/services.dart' show HardwareKeyboard, KeyEvent;
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart'
    show agentPagesProvider, backendProvider, chatsProvider, decisionsProvider;
import '../model/chat.dart';
import '../model/chat_model.dart' show ChatModel;
import '../widgets/out_of_sight.dart' show Airing;
import 'chat_models.dart' show chatModelsProvider;
import 'decisions_state.dart'
    show PanelKind, SidePanel, panelOwnerProvider, sidePanelsProvider;
import 'in_turn.dart';
import 'last_acted.dart' show ActedIn;
import 'panel_reads.dart' show panelReadsProvider;

/// How many chats' places stay whole once you leave them (motion.md, *Opening a
/// chat*; A811): the ones you left last. Each takes some 8 MB.
const keptPlaces = 6;

/// How often the window looks for a place out of sight to bring up to date, and
/// how many looks go by before the same one is again: once a second at most.
const _look = Duration(milliseconds: 250);
const _looksApart = 4;

/// The window's one keeper of what it left ([ChatPlaces]).
final chatPlacesProvider = Provider<ChatPlaces>((ref) {
  // Another computer's chats are others.
  ref.watch(backendProvider);
  final places = ChatPlaces._(ref);
  ref
    ..listen(chatModelsProvider, (_, _) => places._waits())
    ..listen(chatsProvider, (_, _) => places._letsGo())
    ..listen(decisionsProvider, (_, _) => places._lists(PanelKind.decisions))
    ..listen(agentPagesProvider, (_, _) => places._lists(PanelKind.pages))
    ..listen(sidePanelsProvider, (_, _) => places._waits())
    ..onDispose(places._dispose);
  return places;
});

/// Does [what] once no chat is on its way in over another
/// ([ChatPlaces.onceStill]): at once where the window keeps no places, as on the
/// phone.
void onceChatsAreStill(Ref ref, VoidCallback what) =>
    ref.read(chatPlacesProvider.exists)
    ? ref.read(chatPlacesProvider).onceStill(what)
    : what();

/// A chat's place in the window: its view in the chat area, and its panel and its
/// Threads' lane beside it.
class ChatPlace {
  ChatPlace._(this.chat);

  final ChatId chat;

  /// How it's brought up to date while it's out of sight.
  final airing = Airing();

  /// Whether the chat was archived already as you opened it: its place stays as any
  /// does, where that of one you archive goes. Null until the chats are listed.
  bool? _cameArchived;

  /// Whether the chat area has its view.
  bool isBuilt = false;

  /// What the panel's place and the lane's have built of it, by what each last
  /// showed; none where it had nothing open.
  final built = <ActedIn, SidePanel?>{};

  /// The chat's model as it was last laid out, and the chat as it was listed then,
  /// which its name, its foot and its panel read; whether what stands beside it
  /// moved since, and how many looks ago that was.
  ChatModel? _laid;
  Chat? _listed;
  var _besideMoved = false;
  var _looks = _looksApart;

  /// Follows what its panel and its lane read by watches of their own, while it's out
  /// of sight ([panelReadsProvider]).
  var _follows = const <ProviderSubscription<Object>>[];

  void _followsNone() {
    for (final each in _follows) {
      each.close();
    }
    _follows = const [];
  }

  /// It's laid out as [model] has it now, and the chat [listed], with what stands
  /// beside it.
  void _lays(ChatModel? model, Chat? listed) {
    _laid = model;
    _listed = listed;
    _besideMoved = false;
    _looks = 0;
  }

  /// Whether it's laid out as [model] and the chat [listed] have it now.
  bool _isLaid(ChatModel? model, Chat? listed) =>
      identical(model, _laid) &&
      switch ((listed, _listed)) {
        (final now?, final then?) => now.drawsAs(then),
        (final now, final then) => now == then,
      };

  /// Whether the panel holds [kind].
  bool _holds(PanelKind kind) =>
      built[ActedIn.panel]?.held.contains(kind) ?? false;

  /// What [side] shows of [now], its chat's side panel; null for nothing.
  static SidePanel? _on(ActedIn side, SidePanel now) =>
      switch (side == ActedIn.lane ? now.laneShown : now.besideLane) {
        final shown? when shown.open => shown,
        _ => null,
      };

  /// Whether all of it is there for its chat to show, whose side panel is [now].
  bool _isWhole(SidePanel now) =>
      isBuilt &&
      [ActedIn.panel, ActedIn.lane].every(
        (side) => switch ((built[side], _on(side, now))) {
          (_, null) => true,
          (null, _) => false,
          // Another review than the one it has is a pane of its own.
          (final built?, final now?) =>
            built.held.contains(now.shows) &&
                (now.shows != PanelKind.code ||
                    built.code.review == now.code.review),
        },
      );

  /// What [side] is to show by now of [now], its chat's side panel, where that's
  /// other than what it has built; null while it's the same.
  SidePanel? _moved(ActedIn side, SidePanel now) =>
      switch ((built[side], _on(side, now))) {
        (final built?, final now?) when !built.showsAs(now) => now,
        _ => null,
      };
}

/// Which chats' places the window keeps whole as you go from one to another, how
/// the next one comes, and when those out of sight are brought up to date (A811).
/// The chat area, the panel and the lane beside it each draw by it, so a chat and
/// what stands beside it stay, come and go as one.
///
/// A place you go back to shows in the press's own frame, as it was last laid out,
/// with what it still owes laid out in that frame. One it doesn't keep comes a part
/// at a time ([Turns]), over the one you leave, which stands until then.
class ChatPlaces {
  ChatPlaces._(this._ref) {
    GestureBinding.instance.pointerRouter.addGlobalRoute(_pointed);
    HardwareKeyboard.instance.addHandler(_keyed);
  }

  final Ref _ref;

  /// The places it has: the one on show, and those left, the last left first.
  final _places = <ChatId, ChatPlace>{};
  final _left = <ChatId>[];

  /// What the window shows, or is on its way to.
  Object? _viewed;
  var _views = false;

  /// What the one on its way opens by, a part a frame; null once that's whole, and for
  /// one that was there at once.
  Opening? get opening => _opening?.whole ?? true ? null : _opening;
  Opening? _opening;

  /// Tells as a place it kept goes, for those who draw it to let it go, and as one
  /// is brought up to date whose panel shows something else by now ([movedTo]).
  final went = _Went();

  /// The place of [owner], a chat's; null for what isn't a chat.
  ChatPlace? of(Object? owner) => owner is ChatId
      ? _places.putIfAbsent(owner, () => ChatPlace._(owner))
      : null;

  /// Whether [owner]'s place stays while it's out of sight: that of the chat you're
  /// in too, under what takes the chat area over it, as Roles does.
  bool keeps(Object? owner) =>
      owner == _viewed && owner is ChatId ||
      owner is ChatId && _left.contains(owner);

  /// The window shows [owner] from this frame on, whose side panel is [panel]:
  /// [atOnce] where its preview showed it already. Asked again for the same one, it
  /// changes nothing.
  void turns(Object? owner, SidePanel panel, {bool atOnce = false}) {
    if (_views && owner == _viewed) return;
    final was = _viewed;
    final isFirst = !_views;
    _viewed = owner;
    _views = true;
    // One you leave before it was whole was never seen, and isn't kept.
    final seen = _opening?.whole ?? true;
    final kept =
        owner is ChatId && _left.remove(owner) && of(owner)!._isWhole(panel);
    // What it still owes is laid out as it shows, where it ends up.
    if (kept) _places[owner]!.airing.stills();
    _opens();
    if (was is ChatId) {
      if (seen && _mayStay(was)) {
        _left.insert(0, was);
        _lays(of(was)!);
      } else {
        _goes(was);
      }
    }
    while (_left.length > keptPlaces) {
      _goes(_left.removeLast());
    }
    _moving = !isFirst;
    _opening = owner is! ChatId || kept || atOnce || isFirst
        ? null
        : _ref.read(turnsProvider)?.open();
    _waits();
  }

  /// Whether what came in the place of the one before it is still fading in.
  var _moving = false;

  /// What waits for the chats to be still ([onceStill]).
  final _onceStill = <VoidCallback>[];

  /// Does [what] once no chat is on its way in over another: now, or right after the
  /// last frame of the last one's fade, or of the only frame it takes with motion
  /// reduced. What holds the window's own thread, as a page's falling asleep does,
  /// so makes no frame of a fade late (A815).
  void onceStill(VoidCallback what) {
    final turns = _views && _ref.read(panelOwnerProvider) != _viewed;
    if (!turns && !_moving) return what();
    _onceStill.add(what);
    // The window may turn in its next frame, or go back before it does.
    _doesOnceStill();
  }

  void _doesOnceStill() {
    if (_onceStill.isEmpty) return;
    SchedulerBinding.instance
      ..addPostFrameCallback((_) {
        if (_moving) return;
        final due = [..._onceStill];
        _onceStill.clear();
        for (final each in due) {
          each();
        }
      })
      ..ensureVisualUpdate();
  }

  /// What came last stands whole in sight, its fade over: what moves in it moves
  /// again, from the next frame on, as what was built in it meanwhile hears so.
  void settles() {
    _moving = false;
    _doesOnceStill();
    _waits();
    final place = of(_viewed);
    place?._followsNone();
    if (place == null || !place.airing.still.value) return;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (of(_viewed) == place) place.airing.stands();
    });
  }

  Chat? _listed(ChatId chat) => _ref
      .read(chatsProvider)
      .value
      ?.where((each) => each.id == chat)
      .firstOrNull;

  /// Notes whether the chat the window shows came archived.
  void _opens() {
    if (_viewed case final ChatId chat) {
      of(chat)!._cameArchived ??= _listed(chat)?.archived;
    }
  }

  /// Whether [chat]'s place may stay once you leave it: not one deleted, nor archived
  /// since you opened it.
  bool _mayStay(ChatId chat) => switch (_listed(chat)) {
    null => false,
    final now => !now.archived || (_places[chat]?._cameArchived ?? false),
  };

  void _lays(ChatPlace place) => place._lays(
    _ref.read(chatModelsProvider)[place.chat],
    _listed(place.chat),
  );

  void _goes(ChatId chat) {
    _left.remove(chat);
    _places.remove(chat)?._followsNone();
  }

  /// [side] of [owner]'s place stands built with [panel] as it's left: from here on what
  /// that reads is followed, while it's out of sight. The panel's place says so in the
  /// frame that leaves the chat, once its [turns] has.
  void leaves(Object? owner, ActedIn side, SidePanel panel) {
    final place = of(owner);
    if (place == null) return;
    place.built[side] = panel;
    if (_left.contains(place.chat)) _follow(place);
  }

  /// Keeps what stands beside [place] as its watches tell it, while it's out of sight.
  void _follow(ChatPlace place) {
    place
      .._followsNone()
      .._follows = [
        for (final panel in {...place.built.values.nonNulls})
          _ref.listen(panelReadsProvider(panel), (_, _) {
            place._besideMoved = true;
            _waits();
          }),
      ];
  }

  /// The chats are listed anew: a place goes with its chat, as one you archive or
  /// delete does, and the others may owe what their chats' rows moved.
  void _letsGo() {
    _opens();
    final gone = [
      for (final chat in _left)
        if (!_mayStay(chat)) chat,
    ];
    if (gone.isNotEmpty) {
      gone.forEach(_goes);
      went.tells();
    }
    _waits();
  }

  // What's brought up to date, and when.

  Timer? _next;

  /// How many keys and moves of the pointer the window has had, and how many it had
  /// at the last look: a look finds it at rest where they're the same.
  var _acts = 0;
  var _actsThen = 0;

  void _pointed(PointerEvent _) => _acts++;

  bool _keyed(KeyEvent _) {
    _acts++;
    return false;
  }

  bool _owes(ChatId chat) =>
      _places[chat]!._besideMoved ||
      !_places[chat]!._isLaid(
        _ref.read(chatModelsProvider)[chat],
        _listed(chat),
      ) ||
      _panelMoved(chat);

  SidePanel _panelOf(Object? chat) =>
      _ref.read(sidePanelsProvider)[chat] ?? const SidePanel();

  bool _panelMoved(ChatId chat) => [
    ActedIn.panel,
    ActedIn.lane,
  ].any((side) => _places[chat]!._moved(side, _panelOf(chat)) != null);

  /// What [side] is to show of [owner]'s place by now, which it takes as it's brought
  /// up to date out of sight; null while that's what it has, and until then.
  SidePanel? movedTo(Object? owner, ActedIn side) {
    final place = owner is ChatId ? _places[owner] : null;
    if (place == null || !place.airing.airs.value) return null;
    final now = place._moved(side, _panelOf(owner));
    if (now != null) place.built[side] = now;
    return now;
  }

  /// A list the panel shows as [kind] moved.
  void _lists(PanelKind kind) {
    for (final chat in _left) {
      if (_places[chat]!._holds(kind)) _places[chat]!._besideMoved = true;
    }
    _waits();
  }

  void _waits() {
    if (_next != null) return;
    if (!_left.any(_owes)) return;
    _next = Timer(_look, _looks);
  }

  /// Brings the one that owes the longest up to date, while the window has nothing
  /// else to do.
  void _looks() {
    _next = null;
    for (final chat in _left) {
      _places[chat]!._looks++;
    }
    final isAtRest = _acts == _actsThen;
    _actsThen = _acts;
    if (isAtRest &&
        !_moving &&
        SchedulerBinding.instance.framesEnabled &&
        _ref.read(turnsProvider)?.coming == null) {
      if (_left
              .where(
                (chat) => _owes(chat) && _places[chat]!._looks >= _looksApart,
              )
              .fold<ChatPlace?>(null, (first, chat) {
                final place = _places[chat]!;
                return first == null || place._looks > first._looks
                    ? place
                    : first;
              })
          case final place?) {
        _airs(place);
      }
    }
    _waits();
  }

  void _airs(ChatPlace place) {
    final panelMoved = _panelMoved(place.chat);
    _lays(place);
    place.airing.begins();
    if (panelMoved) went.tells();
    // Two frames: the second takes what the first asks for as it ends.
    SchedulerBinding.instance
      ..addPostFrameCallback((_) {
        SchedulerBinding.instance
          ..addPostFrameCallback((_) {
            if (_places[place.chat] != place) return;
            place.airing.rests();
            if (!panelMoved) return;
            // What nobody drew anew isn't there any more.
            final now = _panelOf(place.chat);
            place.built.removeWhere(
              (side, _) => place._moved(side, now) != null,
            );
            _follow(place);
          })
          ..scheduleFrame();
      })
      ..scheduleFrame();
  }

  void _dispose() {
    _next?.cancel();
    GestureBinding.instance.pointerRouter.removeGlobalRoute(_pointed);
    HardwareKeyboard.instance.removeHandler(_keyed);
    went.dispose();
    // No fade of its own is to come.
    _moving = false;
    _doesOnceStill();
  }
}

class _Went extends ChangeNotifier {
  void tells() => notifyListeners();
}
