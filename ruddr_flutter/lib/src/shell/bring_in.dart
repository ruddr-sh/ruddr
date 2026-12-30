import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../backend/backend.dart';
import '../model/chat.dart';
import '../model/found.dart';
import 'chat_name.dart';
import 'mac_install.dart' show installOfferProvider;
import 'new_chat.dart';
import 'open_chat.dart';
import 'rail_state.dart';
import 'roles_view.dart';
import 'sent_once.dart' show sendOnce;

// Bring in (agents.md, *A first start shows your running agents*; design
// page 17, A first start and Bringing in): your running agents by
// repository, each brought in with its own Bring in or all at once, one
// dropped onto another as its member, each saying how it's coming.

/// What Bring in shows while it is open: the sessions it found, the names
/// you gave them, which one each dropped one is a member of, and those you
/// brought in, with how each started.
@immutable
class BringInState {
  const BringInState({
    this.found,
    this.read = false,
    this.failure,
    this.names = const {},
    this.drops = const {},
    this.bringing = const {},
    this.brought = const {},
    this.refusals = const {},
    this.unfolded = const {},
  });

  /// What it found, by repository, as the server's newest list has it, in
  /// the order of the one it opened with, with each session you asked to
  /// come in that a newer one leaves kept in place; null until the server's
  /// first list comes.
  final List<FoundRepository>? found;

  /// Whether the server's read of what runs, the one its newest list's
  /// watch started, has ended, so that [found] is known: until then it may
  /// be the list the server last told, from before (S174), and nothing
  /// says it found none (loading.md, *No empty state before the view
  /// knows*).
  final bool read;

  /// Why the server couldn't be asked what it finds, until it is: Bring in
  /// says so, and asks again on a click, rather than finding none
  /// (loading.md).
  final Object? failure;

  /// The names you gave, by session.
  final Map<String, String> names;

  /// Each session dropped onto another, by its session: the one it is a
  /// member of.
  final Map<String, String> drops;

  /// The sessions asked to come in that the server hasn't answered yet.
  final Set<String> bringing;

  /// The sessions brought in, each with its chat and how it started coming.
  final Map<String, BringInStart> brought;

  /// Why the server refused to bring each session in, in its words, until
  /// it's asked again, which its row says under it (L697).
  final Map<String, String> refusals;

  /// The repositories, by folder, whose sessions that aren't running show.
  final Set<String> unfolded;

  /// Whether it found no session at all, running or not.
  bool get foundNone =>
      found?.every((repository) => repository.agents.isEmpty) ?? false;

  /// Whether you brought one in, or asked to: the screen reads Coming in,
  /// and its Not now reads Done.
  bool get began => bringing.isNotEmpty || brought.isNotEmpty;

  /// The session [session] found, and its repository.
  ({FoundAgent agent, FoundRepository repository})? agentOf(String session) {
    for (final repository in found ?? const <FoundRepository>[]) {
      for (final agent in repository.agents) {
        if (agent.session == session) {
          return (agent: agent, repository: repository);
        }
      }
    }
    return null;
  }

  /// The sessions dropped onto [session], in the order found.
  List<String> membersOf(String session) => [
    for (final MapEntry(:key, :value) in drops.entries)
      if (value == session) key,
  ];

  /// The name [agent] shows: yours, else its title or its folder's.
  String nameOf(FoundAgent agent) => names[agent.session] ?? agent.shownName;

  BringInState copyWith({
    List<FoundRepository>? found,
    bool? read,
    Object? failure = _asItWas,
    Map<String, String>? names,
    Map<String, String>? drops,
    Set<String>? bringing,
    Map<String, BringInStart>? brought,
    Map<String, String>? refusals,
    Set<String>? unfolded,
  }) => BringInState(
    found: found ?? this.found,
    read: read ?? this.read,
    failure: identical(failure, _asItWas) ? this.failure : failure,
    names: names ?? this.names,
    drops: drops ?? this.drops,
    bringing: bringing ?? this.bringing,
    brought: brought ?? this.brought,
    refusals: refusals ?? this.refusals,
    unfolded: unfolded ?? this.unfolded,
  );
}

/// What [BringInState.copyWith] leaves as it was.
const _asItWas = Object();

/// Bring in, while it is open; null while it isn't. It opens by itself at
/// launch while the server holds no chat and finds one of yours running,
/// once, and from its button beside Chats' + (agents.md, p1 A;
/// navigation.md, *One + per page*); Not now and Done leave it, as opening
/// a chat, a new one or a project's view does.
final bringInProvider = NotifierProvider<BringIn, BringInState?>(BringIn.new);

/// Whether a look at what runs is under way, launch's or a first start's
/// ([BringIn.look]), which may open Bring in by itself.
final bringInLooksProvider = Provider<bool>((ref) {
  final looking = ref.watch(bringInProvider.notifier)._looking;
  void moved() => ref.invalidateSelf();
  looking.addListener(moved);
  ref.onDispose(() => looking.removeListener(moved));
  return looking.value != null;
});

class BringIn extends Notifier<BringInState?> {
  /// Whether launch's list of chats was read, which opens it by itself
  /// once, with none.
  var _launched = false;

  /// Its follow of what the server finds (S174), launch's too: one at a
  /// time, ended as it leaves, so that nothing lands once it's gone.
  StreamSubscription<FoundList>? _following;

  /// The sessions asked to come in since it opened, whose rows stay in
  /// place, coming or in, when a newer list leaves them.
  final _asked = <String>{};

  /// The look at what runs under way, launch's or one asked since
  /// ([look]), which ends with whether it opened it by itself; null while
  /// none is.
  final _looking = ValueNotifier<Completer<bool>?>(null);

  /// Looks at what runs as launch's look does (agents.md, *A first start
  /// shows your running agents*), opening it by itself when an agent runs
  /// and nothing else opened, and gives back whether it opened: launch's
  /// own look while it's under way, else one afresh, as a first start's
  /// minutes end, which go on to a new chat only when it didn't (A401).
  Future<bool> look() {
    if (_looking.value case final looking?) return looking.future;
    if (state != null) return Future.value(true);
    final looking = _looking.value = Completer();
    _follow(atLaunch: true);
    return looking.future;
  }

  @override
  BringInState? build() {
    ref.onDispose(_unfollow);
    // A Ruddr that offers to install itself looks for your agents from
    // Applications, once it's there (A408).
    if (ref.watch(installOfferProvider) != null) return null;
    ref.listen(chatsProvider, (_, chats) {
      if (_launched) return;
      final listed = chats.value;
      if (listed == null || !ref.read(serverToldProvider(KeptList.chats))) {
        return;
      }
      _launched = true;
      if (listed.isEmpty) _follow(atLaunch: true);
    }, fireImmediately: true);
    return null;
  }

  /// The look under way ended, having [opened] it by itself or not.
  void _lookEnded({required bool opened}) {
    final looking = _looking.value;
    _looking.value = null;
    looking?.complete(opened);
  }

  /// Opens it as its button beside Chats' + does, in the chat area's
  /// place, leaving a new chat, the open chat and a project's view, and
  /// follows what it finds afresh.
  void open() {
    ref.read(newChatProvider.notifier).leave();
    ref.read(openChatIdProvider.notifier).close();
    ref.read(railProvider.notifier).leavePage();
    ref.read(rolesViewProvider.notifier).leave();
    _asked.clear();
    state = const BringInState();
    _follow();
  }

  /// Leaves it, as Not now, Done or Back do. What is coming in goes on;
  /// what it was following lands nowhere.
  void leave() {
    _unfollow();
    state = null;
  }

  /// Follows what the server finds (S174): its first list, then each newer
  /// one, which the view shows in place, keeping the rows of the sessions
  /// you asked to come in. An error stands only while no list came; what
  /// came stays meanwhile. [atLaunch], it opens by itself with the list the
  /// read its watch started finds, once that read ended, when one of them
  /// runs and nothing else opened meanwhile, and else follows no more: the
  /// server's last list may hold a session that stopped since (agents.md,
  /// *A first start shows your running agents*, not an empty list).
  void _follow({bool atLaunch = false}) {
    if (atLaunch) _looking.value ??= Completer();
    _unfollow(endsLook: !atLaunch);
    var waiting = atLaunch;
    _following = ref
        .read(backendProvider)
        .watchFound()
        .listen(
          (told) {
            if (!ref.mounted) return;
            final found = told.repositories;
            if (waiting) {
              if (state != null || _elseOpen()) {
                _unfollow();
                _lookEnded(opened: false);
              } else if (told.read) {
                waiting = false;
                final running = found.any(
                  (each) => each.agents.any((agent) => agent.running),
                );
                if (running) {
                  _asked.clear();
                  state = BringInState(found: found, read: true);
                } else {
                  _unfollow();
                }
                _lookEnded(opened: running);
              }
              return;
            }
            final shown = state;
            if (shown == null) return;
            final kept = _inPlace(found, shown.found ?? const [], _asked);
            final listed = {
              for (final repository in kept)
                for (final agent in repository.agents) agent.session,
            };
            state = shown.copyWith(
              found: kept,
              read: told.read,
              failure: null,
              drops: {
                for (final MapEntry(:key, :value) in shown.drops.entries)
                  if (listed.contains(key) && listed.contains(value))
                    key: value,
              },
            );
          },
          onError: (Object error, StackTrace stack) {
            _report(error, stack, 'reading what Bring in finds');
            final shown = state;
            if (waiting) _lookEnded(opened: false);
            if (!ref.mounted || waiting || shown == null) return;
            if (shown.found == null) state = shown.copyWith(failure: error);
          },
        );
  }

  /// Whether a new chat, a chat, a page or Roles and teams opened, which a
  /// look's Bring in gives way to.
  bool _elseOpen() =>
      ref.read(newChatProvider) != null ||
      ref.read(openChatIdProvider) != null ||
      ref.read(openPageProvider) != null ||
      ref.read(rolesViewProvider) != null;

  /// Follows what the server finds no more. The look under way, unless it
  /// opened it, ends opening nothing, but where it doesn't [endsLook], as a
  /// look's own follow starts.
  void _unfollow({bool endsLook = true}) {
    unawaited(_following?.cancel());
    _following = null;
    if (endsLook) _lookEnded(opened: false);
  }

  /// Follows what the server finds again, after it couldn't be asked.
  void reread() {
    final shown = state;
    if (shown == null) return;
    state = shown.copyWith(failure: null);
    _follow();
  }

  /// Names [session] [name], folded, or gives it back its title when blank.
  void rename(String session, String name) {
    final shown = state;
    if (shown == null) return;
    final folded = foldedName(name);
    state = shown.copyWith(
      names: {
        for (final MapEntry(:key, :value) in shown.names.entries)
          if (key != session) key: value,
        if (folded.isNotEmpty) session: folded,
      },
    );
  }

  /// Unfolds [repository]'s sessions that aren't running, or folds them.
  void toggle(String repository) {
    final shown = state;
    if (shown == null) return;
    state = shown.copyWith(
      unfolded: shown.unfolded.contains(repository)
          ? {...shown.unfolded}.difference({repository})
          : {...shown.unfolded, repository},
    );
  }

  /// Whether [member] can be dropped onto [onto] (p6 A): another of its
  /// repository's, which is no one's member, while [member] has no members
  /// and hasn't been asked to come in.
  bool canDrop(String member, String onto) {
    final shown = state;
    if (shown == null || member == onto) return false;
    final from = shown.agentOf(member);
    final to = shown.agentOf(onto);
    return from != null &&
        to != null &&
        identical(from.repository, to.repository) &&
        !shown.drops.containsKey(onto) &&
        shown.membersOf(member).isEmpty &&
        !shown.brought.containsKey(member) &&
        !shown.bringing.contains(member);
  }

  /// Makes [member] [onto]'s member, under it; onto one brought in or
  /// coming, it comes in as its member at once.
  void drop(String member, String onto) {
    final shown = state;
    if (shown == null || !canDrop(member, onto)) return;
    state = shown.copyWith(drops: {...shown.drops, member: onto});
    if (shown.brought[onto]?.chat case final coordinator?) {
      unawaited(_bring(member, coordinator: coordinator));
    }
  }

  /// Takes [member], dragged back out, from its coordinator: it comes in
  /// alone, until it was asked to come in.
  void undrop(String member) {
    final shown = state;
    if (shown == null ||
        !shown.drops.containsKey(member) ||
        shown.brought.containsKey(member) ||
        shown.bringing.contains(member)) {
      return;
    }
    state = shown.copyWith(
      drops: {
        for (final MapEntry(:key, :value) in shown.drops.entries)
          if (key != member) key: value,
      },
    );
  }

  /// Brings [session] in at once, as its Bring in does, then the ones
  /// dropped onto it as its members; a member comes with its coordinator.
  Future<void> bringIn(String session) async {
    final shown = state;
    if (shown == null) return;
    if (shown.drops[session] case final coordinator?) {
      final chat = shown.brought[coordinator]?.chat;
      if (chat != null) {
        await _bring(session, coordinator: chat);
      } else {
        await bringIn(coordinator);
      }
      return;
    }
    final members = shown.membersOf(session);
    // One brought before still brings those of its members left out, as a
    // refused one, again.
    final start = shown.brought[session] ?? await _bring(session);
    if (start == null) return;
    // Those dropped onto it as it was coming too.
    await Future.wait([
      for (final member in {...members, ...?state?.membersOf(session)})
        _bring(member, coordinator: start.chat),
    ]);
  }

  /// Brings every running session in at once, as Bring in all does, each
  /// member with its coordinator.
  Future<void> bringInAll() async {
    final shown = state;
    if (shown == null) return;
    final leading = <String>{};
    for (final repository in shown.found ?? const <FoundRepository>[]) {
      for (final agent in repository.agents) {
        final session = agent.session;
        if (!agent.running ||
            shown.brought.containsKey(session) ||
            shown.bringing.contains(session)) {
          continue;
        }
        leading.add(shown.drops[session] ?? session);
      }
    }
    await Future.wait([for (final session in leading) bringIn(session)]);
  }

  /// Asks the server to bring [session] in, named as you named it in its
  /// row, if you did; else with no name of yours, so its chat follows its
  /// agent's title as the agent changes it, or takes its first message
  /// when it has none (S197; SPEC §8.5). As [coordinator]'s member when
  /// given. An answer lost on the way, as to a dropped connection, goes
  /// again, its row still coming in, until the server answers (A338; L697):
  /// it answers the chat of a session it's bringing in already. Answers how
  /// it started, or null when the server refused, its words kept for its row
  /// ([BringInState.refusals]), which has its Bring in back.
  Future<BringInStart?> _bring(String session, {ChatId? coordinator}) async {
    final shown = state;
    final found = shown?.agentOf(session);
    if (shown == null ||
        found == null ||
        shown.brought.containsKey(session) ||
        shown.bringing.contains(session)) {
      return null;
    }
    final agent = found.agent;
    _asked.add(session);
    state = shown.copyWith(
      bringing: {...shown.bringing, session},
      refusals: {...shown.refusals}..remove(session),
    );
    final backend = ref.read(backendProvider);
    try {
      final start = await sendOnce(
        backend.reach,
        () => backend.bringIn(
          agent,
          name: shown.names[agent.session],
          coordinator: coordinator,
        ),
      );
      if (!ref.mounted) return start;
      ref.read(broughtFromProvider.notifier)._keep(start.chat, agent);
      final now = state;
      if (now != null) {
        state = now.copyWith(
          bringing: {...now.bringing}..remove(session),
          brought: {...now.brought, session: start},
        );
      }
      return start;
    } on Refused catch (refused) {
      final now = state;
      if (ref.mounted && now != null) {
        state = now.copyWith(
          bringing: {...now.bringing}..remove(session),
          refusals: {...now.refusals, session: refused.reason},
        );
      }
      return null;
    }
  }

  void _report(Object error, StackTrace stack, String doing) {
    FlutterError.reportError(
      FlutterErrorDetails(
        exception: error,
        stack: stack,
        library: 'ruddr',
        context: ErrorDescription(doing),
      ),
    );
  }
}

/// [fresh], a newer list of what the server finds, in the order of [shown],
/// the list as it opened (agents.md, *A first start shows your running
/// agents*): each repository and each session stays at its place, whichever
/// runs or came in since, a session that's new comes at its repository's
/// end, and a new repository at the list's. A session you asked to come in,
/// [asked], that [fresh] leaves stays too, so that its row goes on saying
/// how it's coming, and turns to In in place (agents.md, *No form*;
/// motion.md).
List<FoundRepository> _inPlace(
  List<FoundRepository> fresh,
  List<FoundRepository> shown,
  Set<String> asked,
) {
  final listed = {
    for (final repository in fresh)
      for (final agent in repository.agents) agent.session,
  };
  final byFolder = {for (final each in fresh) each.folder: each};
  final merged = <FoundRepository>[];
  for (final repository in shown) {
    final now = byFolder.remove(repository.folder);
    final sessions = {
      for (final agent in now?.agents ?? const <FoundAgent>[])
        agent.session: agent,
    };
    final agents = [
      for (final agent in repository.agents)
        if (sessions.remove(agent.session) case final still?)
          still
        else if (asked.contains(agent.session) &&
            !listed.contains(agent.session))
          agent,
      ...sessions.values,
    ];
    if (agents.isEmpty) continue;
    final base = now ?? repository;
    merged.add(
      FoundRepository(
        name: base.name,
        folder: base.folder,
        projectId: base.projectId,
        agents: List.unmodifiable(agents),
      ),
    );
  }
  return List.unmodifiable([...merged, ...byFolder.values]);
}

/// The sessions brought in while the window lasts, by their chats, so that
/// a chat's row coming in names where it comes from (design page 17,
/// Bringing in); a chat brought in before, as the window started, names
/// none.
final broughtFromProvider =
    NotifierProvider<BroughtFrom, Map<ChatId, FoundAgent>>(BroughtFrom.new);

class BroughtFrom extends Notifier<Map<ChatId, FoundAgent>> {
  @override
  Map<ChatId, FoundAgent> build() => const {};

  void _keep(ChatId chat, FoundAgent agent) => state = {...state, chat: agent};
}

/// How a session brought in is coming, in its row's words (design page 17,
/// Bringing in): from [place], the name of where it runs when it's known,
/// as [FoundPlace.labelFor] gives it, and as [coordinator]'s member, when
/// it waits for that one.
String comingLabel(
  ComingIn coming, {
  String? place,
  String? coordinator,
}) => switch (coming) {
  ComingIn.loading => 'Bringing in…',
  ComingIn.stopping => 'Stopping in ${place ?? 'its place'}, then coming in',
  ComingIn.afterTurn =>
    'Busy in ${place ?? 'its place'}: comes in after its turn',
  ComingIn.onceClosed => 'Close it in ${place ?? 'its place'} and it comes in',
  ComingIn.afterCoordinator =>
    'Comes in with ${coordinator ?? 'its coordinator'}',
};
