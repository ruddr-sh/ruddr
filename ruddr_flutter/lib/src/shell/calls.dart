import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderListenable;
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../backend/clock.dart';
import '../model/call.dart';
import '../model/chat.dart';
import '../model/decision.dart' show Decision;
import '../model/pairing.dart';
import '../phone/pair_with_pc.dart' show pairScreenProvider;
import '../phone/push.dart';
import 'call_toast.dart';
import 'chat_menu.dart';
import 'in_turn.dart' show turnsProvider;
import 'new_chat.dart';
import 'note_toast.dart';
import 'mentions.dart' show chatNamesProvider;
import 'machine_state.dart';
import 'notifications_off.dart' show notificationsOffProvider;
import 'menu_toast.dart';
import 'open_chat.dart';
import 'open_item.dart';
import 'out_of_reach.dart' show serverReachProvider;
import 'pages_state.dart';
import 'pairing_state.dart';
import 'pc_presence.dart';
import 'rail_state.dart';
import 'system_notifications.dart';
import 'threads_open.dart' show threadsOpenProvider;
import 'window_frame.dart';
import '../widgets/glyph.dart' show Glyphs;
import '../widgets/once_moved.dart';
import '../widgets/toast.dart' show ToastsRoom;

/// How long without input, keyboard or mouse, before the PC counts as left
/// (calls.md, *A42's answers*): the window's focus alone keeps no call from
/// the phone of someone who walked away.
const awayAfter = Duration(minutes: 5);

/// How often a focused window reads the PC's input and lock, so that the
/// 5 minutes' mark and your return reach the server within it.
const presenceRead = Duration(seconds: 5);

/// How long a call of the chat that shows waits for its live thread, while what
/// shows is as the phone kept it or from before a drop (A674): past it, its
/// toast says it, well before the server sends it on to your phone.
const threadWithin = Duration(seconds: 5);

/// How often the app sends its place again, changed or not: the server
/// counts a place older than 90 s as behind (calls.md, *Rule*).
const placeAgain = Duration(seconds: 60);

/// The call the quiet toast shows (shell.md, *A quiet toast*), or none. A
/// newer call takes its place.
final callToastProvider = NotifierProvider<CallToast, Call?>(CallToast.new);

class CallToast extends Notifier<Call?> {
  @override
  Call? build() => null;

  void show(Call call) => state = call;

  /// Takes [call] down, once its time is up or its Open opened it; a newer
  /// call that took its place stays.
  void hide(Call call) => hideCall(call.id);

  /// Takes the call [id] down, as [hide] does, once it's gone.
  void hideCall(int id) {
    if (state?.id == id) state = null;
  }
}

/// The calls the app showed you: those it [shown], by their ids, the newest
/// last; and, once you've left, those of them nobody was there for, which
/// still waited for you as you left ([unseen]; S838), none of them shown. Of
/// those shown, the ones that may wait for you with nobody there since are
/// asked about ([asks]; A643).
typedef ShownCalls = ({List<int> shown, List<Call> unseen, List<int> asks});

/// Whether the server says which calls have gone (A643): a notification then
/// goes by its word alone, and so does what stands as you leave. With one
/// from before, the app works it out itself ([stillWaits]), which goes once
/// no server it takes is that old.
final gonesToldProvider = NotifierProvider<GonesHeard, bool>(GonesHeard.new);

class GonesHeard extends Notifier<bool> {
  /// Another server's is its own.
  @override
  bool build() {
    ref.watch(backendProvider);
    return false;
  }

  void hear(GonesTold news) => state = news.told;
}

/// The calls whose notifications stand on this device, by their ids, which
/// the app asks about ([AppPlace.asks]; A643). No provider, as one may go
/// while a build shows its chat.
class StandingCalls extends ValueNotifier<List<int>> {
  StandingCalls() : super(const []);

  void stand(Iterable<int> ids) {
    final now = [...ids];
    if (!listEquals(now, value)) value = now;
  }
}

/// The calls the app showed you while you were in front (S834): each as its
/// toast, or in the chat you read there. Its place tells the server of them
/// ([AppPlace.shown]), and one that comes again, by its stream or its push,
/// shows once. One with no key, click, wheel or touch after it by when you've
/// left ([AppInSight.left]) was shown to nobody (S838), however many showed
/// after it: while it still waits for you, it's one of those unseen, and none
/// of those shown, until you're back.
final callsShownProvider = NotifierProvider<CallsShown, ShownCalls>(
  CallsShown.new,
);

class CallsShown extends Notifier<ShownCalls> {
  /// How many it tells of as shown: a call may come again within seconds, its
  /// push held while the phone had no line.
  static const _keeps = 20;

  /// Each that may wait for you with nobody there since it showed, the oldest
  /// first, and when that was: all of them, till you're there.
  final _showed = <int, ({Call call, DateTime at})>{};

  @override
  ShownCalls build() {
    final left = ref.watch(appInSightProvider.notifier).left;
    void heard() => switch (left.value) {
      final since? => _leave(since),
      null => _return(),
    };
    left.addListener(heard);
    ref.onDispose(() => left.removeListener(heard));
    return (shown: const [], unseen: const [], asks: const []);
  }

  /// Keeps that call [id] showed: [call], but for one that's gone before it
  /// did. Whether it hadn't.
  bool add(int id, {Call? call}) {
    final (:shown, :unseen, asks: _) = state;
    if (shown.contains(id)) return false;
    final from = shown.length < _keeps ? 0 : shown.length - _keeps + 1;
    final there = ref.read(appInSightProvider.notifier).there;
    _showed.removeWhere((_, showed) => !showed.at.isAfter(there));
    if (call != null && _mayWait(call)) {
      _showed[id] = (call: call, at: clock.now());
    }
    state = (
      shown: [...shown.skip(from), id],
      unseen: _without(id, unseen),
      asks: [..._showed.keys],
    );
    return true;
  }

  /// Call [id] came back to this device, as its notification: it stands
  /// somewhere again.
  void cameBack(int id) {
    final (:shown, :unseen, :asks) = state;
    if (unseen.any((call) => call.id == id)) {
      state = (shown: shown, unseen: _without(id, unseen), asks: asks);
    }
  }

  /// The server says calls [ids] have gone (A643): none of them is unseen as
  /// you leave.
  void gone(List<int> ids) {
    if (!ids.any(_showed.containsKey)) return;
    ids.forEach(_showed.remove);
    final (:shown, :unseen, asks: _) = state;
    state = (shown: shown, unseen: unseen, asks: [..._showed.keys]);
  }

  static List<Call> _without(int id, List<Call> calls) => [
    for (final call in calls)
      if (call.id != id) call,
  ];

  /// You left, your last key, click, wheel or touch at [since].
  void _leave(DateTime since) {
    final unseen = [
      for (final (:call, :at) in _showed.values)
        if (at.isAfter(since) && _waits(call)) call,
    ];
    _showed.clear();
    if (unseen.isEmpty && state.asks.isEmpty) return;
    final ids = {for (final call in unseen) call.id};
    state = (
      shown: [
        for (final id in state.shown)
          if (!ids.contains(id)) id,
      ],
      unseen: unseen,
      asks: const [],
    );
  }

  void _return() {
    if (state.unseen.isEmpty) return;
    state = (shown: state.shown, unseen: const [], asks: state.asks);
  }

  /// Whether [call] is of a kind that waits for you; a turn that finished only
  /// told you, and waits for nothing.
  static bool _mayWait(Call call) => switch (call.item.type) {
    CallType.decision ||
    CallType.reply ||
    CallType.approval ||
    CallType.stopped => true,
    CallType.finished ||
    CallType.review ||
    CallType.github ||
    CallType.disk => false,
  };

  /// Whether [call] waits for you still: by the server's word, one it didn't
  /// say has gone ([gone]); by one's that doesn't, as far as the app has read.
  bool _waits(Call call) =>
      ref.read(gonesToldProvider) || _waitsAsTold(ref.read, call) != false;
}

/// Whether [call] waits for you still, as far as the server told ([stillWaits]):
/// null while the phone shows its chats or its decisions as it kept them, which
/// say nothing of a call made since (A674).
bool? _waitsAsTold(
  T Function<T>(ProviderListenable<T> provider) reads,
  Call call,
) => stillWaits(
  notifiedCallOf(call),
  reads(serverToldProvider(KeptList.chats)) ? reads(chatsProvider).value : null,
  reads(serverToldProvider(KeptList.decisions))
      ? reads(decisionsProvider).value
      : null,
);

/// The chat shown on top in a window that shows decisions as [shows] says,
/// as the calls' place tells the server (calls.md, A42's corrections): the
/// chat of the decision over the chat ([decisionOverChatProvider]), or of
/// the page ([pageOverChatProvider]); else the open chat, but for a new chat
/// or a project's view.
final shownChatProvider = Provider.family<ChatId?, DecisionShows>((ref, shows) {
  if (ref.watch(pageOverChatProvider(shows)) case final over?) {
    return ref.watch(agentPageProvider(over))?.chat;
  }
  if (ref.watch(decisionOverChatProvider(shows)) case final over?) {
    return ref
        .watch(decisionsProvider)
        .value
        ?.where((each) => each.id == over)
        .firstOrNull
        ?.chat;
  }
  if (ref.watch(newChatProvider) != null) return null;
  if (ref.watch(openPageProvider) != null) return null;
  return ref.watch(openChatProvider)?.id;
});

/// Whether anything [call] stands for still waits for you in [chats] and
/// [decisions], as the app works it out for a server that doesn't say
/// ([gonesToldProvider]), near the rule such a one takes the phone's down by
/// (SPEC §24, *Gone*), one of its page's other questions that went out with it
/// (S874; [CallItem.also]) included: a decision or check open and on you, and
/// a reply on one unseen; an Allow? or a stop reaching you, a member's once
/// its coordinator forwarded it; a finished turn's chat not seen since, on any
/// device.
/// Null until both are first read, so that nothing reads as answered before
/// then, and for a review's and the inbox's, which go only once opened.
bool? stillWaits(
  NotifiedCall call,
  List<Chat>? chats,
  List<Decision>? decisions,
) {
  if (chats == null || decisions == null) return null;
  final waits = {
    for (final item in [call.item, ...call.item.also])
      _itemWaits(item, call.at, chats, decisions),
  };
  return waits.contains(true)
      ? true
      : waits.contains(null)
      ? null
      : false;
}

/// Whether [item] itself still waits for you, a call of it made [at]
/// ([stillWaits]).
bool? _itemWaits(
  CallItem item,
  DateTime? at,
  List<Chat> chats,
  List<Decision> decisions,
) {
  final chat = chats.where((each) => each.id == item.chat).firstOrNull;
  final decision = decisions
      .where((each) => each.id == item.decision)
      .firstOrNull;
  return switch (item.type) {
    CallType.decision => decision != null && decision.onYou,
    CallType.reply =>
      decision != null && decision.onYou && decision.replyUnseen,
    CallType.approval =>
      chat != null &&
          chat.approvalsReachingYou.any((each) => each.id == item.approval),
    CallType.stopped => chat != null && chat.stopReachesYou,
    CallType.finished => switch ((chat, at)) {
      (null, _) => false,
      (final chat?, final at?) => chat.seenAt?.isBefore(at) ?? true,
      (_, null) => null,
    },
    CallType.review || CallType.github || CallType.disk => null,
  };
}

/// The calls (SPEC §24; calls.md), over [child]: the app's place, sent to
/// the server at once, at each change and every [placeAgain], with those it
/// showed you, or nobody ([callsShownProvider]); each call it routes here, as
/// the quiet toast in front or a system notification behind, once, but none
/// for what you're reading, as the server has it ([_Before]); each notification
/// taken down once its item no longer waits or you open it; and on the phone,
/// its push.
class Calls extends HookConsumerWidget {
  const Calls({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final shows = DecisionShows.of(context, ref);
    final latestShows = useRef(shows);
    latestShows.value = shows;
    final standing = useMemoized(StandingCalls.new);
    final now = usePlace(ref, shows, standing);
    final before = _useBefore(ref, now);
    final notifications = _useNotifications(ref, now, latestShows, standing);
    final onPhone = _usePhoneNotifications(ref, now, standing);
    _useCalls(ref, now, (news) {
      final Call call;
      switch (news) {
        case final Call made:
          call = made;
        case GonesTold():
          ref.read(gonesToldProvider.notifier).hear(news);
          return onPhone.ask();
        case CallsGone(:final ids):
          ref.read(callsShownProvider.notifier).gone(ids);
          before.gone(ids);
          notifications.gone(ids);
          return onPhone.gone(ids);
      }
      if (now.value.front &&
          (call.showAs == CallShow.toast || now.value.shows(call.item))) {
        // One that waits as you leave goes on to your phone by the server,
        // which hears of none shown.
        return before.bring(call);
      }
      switch (call.showAs) {
        case CallShow.toast:
          ref.read(callToastProvider.notifier).show(call);
        case CallShow.notification:
          ref.read(callsShownProvider.notifier).cameBack(call.id);
          notifications.show(call);
        case null:
      }
    });
    // Whether this device shows them at all, read from its start (A599).
    ref.listen(notificationsOffProvider, (_, _) {});
    final pairedTold = _usePairedToast(ref);
    _usePush(ref, now, latestShows, before, pairedTold: pairedTold);
    return ToastsRoom(
      child: Stack(
        fit: StackFit.passthrough,
        children: [
          child,
          const CallToastLayer(),
          const FreshToastLayer(),
          const NoteToastLayer(),
          const MenuToastLayer(),
        ],
      ),
    );
  }
}

/// Brings each call before you, with the app in front, once
/// ([callsShownProvider]): in a thread of its own that stands open
/// ([threadsOpenProvider]; [CallItem.threads]), else as its toast. One that
/// stands as the phone kept it, or from before a drop, has the call wait for
/// its words, and the toast comes once it goes or is covered, or after
/// [threadWithin] (A674). A call that waits as you leave has shown nowhere, so
/// the server hears nothing of it.
class _Before {
  _Before(this._ref, this._now) {
    _now.addListener(_moved);
  }

  final WidgetRef _ref;
  final ValueListenable<AppPlace> _now;

  /// Those that wait, by their ids, the oldest first: until when, and what
  /// each does as you leave.
  final _waiting = <int, ({Call call, Timer until, VoidCallback? left})>{};

  void dispose() {
    _now.removeListener(_moved);
    gone([..._waiting.keys]);
  }

  /// Whether [call]'s words stand in a thread of its own that's open: false
  /// while they're still to come to it, null for none open.
  bool? _standsIn(Call call) {
    final threads = call.item.threads;
    final open = [
      for (final thread in _ref.read(threadsOpenProvider).values)
        if (threads.contains(thread.name)) thread.current,
    ];
    return open.isEmpty ? null : open.contains(true);
  }

  /// Brings [call] before you. [left] is what it does where it waits still as
  /// you leave: nothing for one the server sends on by itself.
  void bring(Call call, {VoidCallback? left}) {
    final id = call.id;
    if (_ref.read(callsShownProvider).shown.contains(id)) return;
    if (_waiting[id] case final waiting?) {
      // Pushed since: the server sends it on no more.
      _waiting[id] = (
        call: call,
        until: waiting.until,
        left: left ?? waiting.left,
      );
      return;
    }
    switch (_standsIn(call)) {
      case true:
        _ref.read(callsShownProvider.notifier).add(id, call: call);
      case false:
        _waiting[id] = (
          call: call,
          until: Timer(threadWithin, () => _toast(call)),
          left: left,
        );
      case null:
        _toast(call);
    }
  }

  /// Looks at those that wait again, as a thread opens, goes or gets its words.
  void look() {
    for (final (:call, until: _, left: _) in [..._waiting.values]) {
      if (_standsIn(call) == false) continue;
      gone([call.id]);
      bring(call);
    }
  }

  /// As you leave, those that wait do what they do then.
  void _moved() {
    if (_now.value.front) return;
    for (final (:call, until: _, :left) in [..._waiting.values]) {
      gone([call.id]);
      left?.call();
    }
  }

  /// Calls [ids] wait here no more.
  void gone(List<int> ids) {
    for (final id in ids) {
      _waiting.remove(id)?.until.cancel();
    }
  }

  void _toast(Call call) {
    gone([call.id]);
    _ref.read(callsShownProvider.notifier).add(call.id, call: call);
    _ref.read(callToastProvider.notifier).show(call);
  }
}

/// The calls' [_Before].
_Before _useBefore(WidgetRef ref, ValueListenable<AppPlace> now) {
  final before = useMemoized(() => _Before(ref, now), [now]);
  useEffect(() => before.dispose, [before]);
  ref.listen(threadsOpenProvider, (_, _) => before.look());
  return before;
}

/// Watches the calls with the app's places, [now] at once, then as it
/// changes and every [placeAgain], and gives what each says to [route].
void _useCalls(
  WidgetRef ref,
  ValueListenable<AppPlace> now,
  void Function(CallNews) route,
) {
  final backend = ref.watch(backendProvider);
  final routing = useRef(route);
  routing.value = route;
  useEffect(() {
    final places = StreamController<AppPlace>();
    void send() => places.add(now.value);
    send();
    now.addListener(send);
    final again = Timer.periodic(placeAgain, (_) => send());
    final calls = backend
        .watchCalls(places.stream)
        .listen((news) => routing.value(news));
    return () {
      now.removeListener(send);
      again.cancel();
      unawaited(calls.cancel());
      unawaited(places.close());
    };
  }, [backend, now]);
}

/// The desktop's notifications (calls.md, *A42's answers* and its precision 2):
/// what shows a call behind the window, and what takes down those the server
/// says have gone (A643); each one opened bringing the window forward on its
/// item; and each one taken down as you come to where it shows, in front, as
/// [now] says ([AppPlace.shows]), or, with a server that doesn't say which have
/// gone ([gonesToldProvider]), once its item no longer waits, after it was seen
/// waiting. The app asks about each that stands ([standing]), those a start
/// finds among them, but for those the server never tells of ([_mayGo]). Each
/// is its call's, so two replies on one decision are two, and both go as it
/// settles. On the phone, there are none. Decisions show as [shows] says now.
({void Function(Call) show, void Function(List<int>) gone}) _useNotifications(
  WidgetRef ref,
  ValueListenable<AppPlace> now,
  ObjectRef<DecisionShows> shows,
  StandingCalls standing,
) {
  final notifications = ref.watch(systemNotificationsProvider);
  final frame = ref.watch(windowFrameProvider);
  // Each notification out, and whether its item was seen waiting. New calls
  // can arrive before the list that shows them waiting.
  final out = useMemoized(() => <int, ({NotifiedCall call, bool seen})>{}, [
    notifications,
  ]);
  void asks() => standing.stand([
    for (final MapEntry(key: id, value: kept) in out.entries)
      if (_mayGo(kept.call.item.type)) id,
  ]);
  useEffect(() {
    final opened = notifications?.opened.listen((opened) {
      out.remove(opened.call);
      asks();
      unawaited(frame?.bringForward());
      openCall(ref, opened.item, shows: shows.value);
    });
    return opened?.cancel;
  }, [notifications, frame]);
  bool? waitsNow(NotifiedCall call) => stillWaits(
    call,
    ref.read(chatsProvider).value,
    ref.read(decisionsProvider).value,
  );
  // As each comes, not by the next frame: you answer or read elsewhere with
  // this window closed or minimized, which draws none.
  useEffect(() {
    if (notifications == null) return null;
    var listening = true;
    void takeDown() {
      final place = now.value;
      final told = ref.read(gonesToldProvider);
      for (final MapEntry(key: id, value: kept) in [...out.entries]) {
        final waits = told ? null : waitsNow(kept.call);
        final seen = kept.seen || waits == true;
        if (seen != kept.seen) out[id] = (call: kept.call, seen: seen);
        final opened = place.front && place.shows(kept.call.item);
        final answered = seen && waits == false;
        if (opened || answered) {
          out.remove(id);
          unawaited(notifications.remove(id));
        }
      }
      asks();
    }

    final chats = ref.listenManual(chatsProvider, (_, _) => takeDown());
    final decisions = ref.listenManual(decisionsProvider, (_, _) => takeDown());
    now.addListener(takeDown);
    unawaited(() async {
      final delivered = await notifications.showing();
      if (!listening) return;
      for (final call in delivered) {
        out.putIfAbsent(call.id, () => (call: call, seen: true));
      }
      takeDown();
    }());
    return () {
      listening = false;
      now.removeListener(takeDown);
      chats.close();
      decisions.close();
    };
  }, [notifications, now]);
  return (
    show: (call) {
      if (notifications == null) return;
      final notified = notifiedCallOf(call);
      out[call.id] = (call: notified, seen: waitsNow(notified) ?? false);
      asks();
      unawaited(notifications.show(call, chats: ref.read(chatNamesProvider)));
    },
    gone: (ids) {
      if (notifications == null) return;
      for (final id in ids) {
        if (out.remove(id) == null) continue;
        unawaited(notifications.remove(id));
      }
      asks();
    },
  );
}

/// Once the phone pairs, by its pushed code here or behind the app, or on
/// the Wi-Fi (A315), it says so once, in the desktop's own toast (the
/// pairing page, 10), naming the machine as the phone calls it, once it's
/// read and reached: a pairing again, as Scan again's, brings it back from
/// out of reach, and waits for the reading of the PC it paired with. The
/// desktop, which tells itself as it claims, never does. Whether it has said
/// so, now or before.
bool _usePairedToast(WidgetRef ref) {
  final backend = ref.watch(backendProvider);
  final paired =
      ref.watch(appPairingProvider) == AppPairing.paired &&
      !ref.watch(serverReachProvider.select((reach) => reach.lost));
  final machineRead = ref.watch(
    machineProvider.select((machine) => machine.hasValue && !machine.isLoading),
  );
  final told = useState(false);
  useEffect(() {
    if (!paired || !machineRead) return null;
    var gone = false;
    unawaited(() async {
      final untold = await backend.pairedUntold();
      if (gone) return;
      told.value = true;
      if (!untold) return;
      // Shown while it's paired and the window is up, then noted: nothing
      // waits between the two.
      ref
          .read(menuToastProvider.notifier)
          .show(
            'Paired with ${ref.read(machineCalledProvider)}',
            glyph: Glyphs.check,
          );
      await backend.pairedTold();
    }());
    return () => gone = true;
  }, [backend, paired, machineRead]);
  return told.value;
}

/// The phone's push (calls.md, *A42's answers* and its precision 2): once
/// the phone is paired, its token registered at each start and refresh, and
/// the permission to notify asked for, once, until you answered it: as the
/// app starts, or, as the phone pairs in it, once Home stands there alone and
/// has said so ([pairedTold]), never while you type its PC's address (A415),
/// then read again (A599); each
/// notification you tap opening its item, but the one that started the app,
/// which its root opens (A614), and, in front, each notification
/// of a call FCM says stopped waiting on you taken down (S112; L139), and its
/// toast. Only the server's word that a call is over, your own swipe or your
/// tap takes one down (the owner, 2026-11-15), and the app asks for that word
/// too ([_usePhoneNotifications]). A call its push brings in front, as [now]
/// says, comes [before] you unless the app showed it (S834), but for your PC's
/// disk's, which Home says; under what the phone put over the app, or as you
/// leave before it showed, it's its notification. One that comes after the app
/// showed it, or heard it's gone, shows nothing. As the app leaves the screen,
/// each it showed with no touch since, waiting for you still, stands
/// as its notification, silent (S838): whoever read it is right there.
/// Decisions show as [shows] says now.
void _usePush(
  WidgetRef ref,
  ValueListenable<AppPlace> now,
  ObjectRef<DecisionShows> shows,
  _Before before, {
  required bool pairedTold,
}) {
  final push = ref.watch(pushProvider);
  final backend = ref.watch(backendProvider);
  // Registering a push target is yours alone (S269): it goes once the phone
  // is paired, and again as it pairs, which links its target to it.
  final pairing = ref.watch(appPairingProvider);
  final registers = _isPaired(pairing);
  useEffect(() {
    if (push == null || !registers) return null;
    Future<void> register(String token) async {
      try {
        await backend.registerDevice(token);
      } catch (_) {
        // The next start or refresh registers it.
      }
    }

    unawaited(() async {
      if (await push.token() case final token?) await register(token);
    }());
    final tokens = push.tokens.listen((token) => unawaited(register(token)));
    return () => unawaited(tokens.cancel());
  }, [push, backend, registers]);
  // Whether it wasn't paired as the app started, so that it pairs in it.
  final pairs = useRef(false);
  if (!registers && pairing != AppPairing.reading) pairs.value = true;
  final pairsHere = pairs.value && pairing == AppPairing.paired;
  // Whether Home stands there alone, what paired it gone, Pair with your PC
  // or Scan or Type it over it, and says it paired.
  final homeSays =
      pairedTold &&
      pairing != AppPairing.unpaired &&
      ref.watch(pairScreenProvider) == null;
  final asks = registers && (!pairsHere || homeSays);
  final asked = useRef<Push?>(null);
  useEffect(() {
    if (push == null || !asks || push == asked.value) return null;
    void ask() {
      asked.value = push;
      final off = ref.read(notificationsOffProvider.notifier);
      unawaited(push.askPermission().whenComplete(off.readAgain));
    }

    if (pairsHere) return onceMoved(ref.context, ask);
    ask();
    return null;
  }, [push, asks]);
  useEffect(() {
    if (push == null) return null;
    // A pairing code pushed while the app is in front pairs it (S269).
    final codes = push.codes.listen(
      (code) => unawaited(backend.pairWith(code).catchError((Object _) {})),
    );
    final taps = push.tapped.listen(
      (item) => openCall(ref, item, shows: shows.value),
    );
    final called = push.called.listen((pushed) {
      final (:item, :words) = pushed;
      final id = item.call;
      final place = now.value;
      // Late, after the app showed it or heard it's gone (S834).
      if (ref.read(callsShownProvider).shown.contains(id)) return;
      if (!place.front) return unawaited(push.notify(pushed));
      if (id == null || item.type == CallType.disk) return;
      final chat = ref
          .read(chatsProvider)
          .value
          ?.where((each) => each.id == item.chat)
          .firstOrNull;
      final call = Call.pushed(
        id,
        item,
        at: ref.read(clockProvider).now(),
        heading: words.title,
        title: words.body,
        avatarSeed: chat?.avatarSeed ?? 'chat',
        project: chat?.project,
      );
      before.bring(call, left: () => unawaited(push.notify(pushed)));
    });
    // One that stands already, as it rang before the app showed it, isn't
    // shown again.
    Future<void> stand(Call call) async {
      final item = call.item.numbered(call.id);
      final showing = await push.showing();
      if (showing.any((shown) => shown.item.isCallOf(item))) return;
      await push.notify((
        item: item,
        words: (
          title: call.heading,
          body: notifiedTitle(call, chats: ref.read(chatNamesProvider)),
        ),
      ), silent: true);
    }

    final unseen = ref.listenManual(callsShownProvider, (before, now) {
      for (final call in now.unseen) {
        if (before?.unseen.contains(call) ?? false) continue;
        unawaited(stand(call));
      }
    });
    final gone = push.gone.listen((item) {
      if (item.call case final id?) {
        // Its own push may come after it.
        ref.read(callsShownProvider.notifier).add(id);
        ref.read(callToastProvider.notifier).hideCall(id);
        before.gone([id]);
      }
      unawaited(() async {
        for (final shown in await push.showing()) {
          if (shown.item.isCallOf(item)) await push.remove(shown);
        }
      }());
    });
    return () {
      unawaited(codes.cancel());
      unawaited(taps.cancel());
      unawaited(called.cancel());
      unseen.close();
      unawaited(gone.cancel());
    };
  }, [push, backend, now, before]);
}

/// Whether a call of [type] goes by itself, as what it's about waits for you
/// no more, which the server then tells: a review's, the inbox's and the
/// disk's stand until you open them.
bool _mayGo(CallType type) => switch (type) {
  CallType.decision ||
  CallType.reply ||
  CallType.approval ||
  CallType.stopped ||
  CallType.finished => true,
  CallType.review || CallType.github || CallType.disk => false,
};

/// Whether an app [pairing] so is taken by its server: paired, or on one from
/// before pairing, which takes it as it always did.
bool _isPaired(AppPairing pairing) => switch (pairing) {
  AppPairing.paired || AppPairing.unknown => true,
  AppPairing.locked ||
  AppPairing.waiting ||
  AppPairing.held ||
  AppPairing.heldHere ||
  AppPairing.unpaired ||
  AppPairing.reading => false,
};

/// A paired phone's notifications (A650), which the app asks the server about
/// ([standing]), as a desktop does about its own: those the phone shows as
/// the app starts, as it comes in front, and at each [ask], as it connects;
/// and those [gone] by the server's word are taken down. FCM's gone may not
/// have come, as iOS holds one back, and starts no app you swiped away with
/// it. The app's own lists don't say: they're as you left them until the
/// server's changes come, and Android gives back no time a finished turn
/// called at. One of no number stays, and one the server doesn't know; with
/// the server out of reach, or from before it told this, all do. What's asked
/// goes with the app's place, on the stream its answer comes by, so a line
/// that drops asks again as it's back.
({void Function() ask, void Function(List<int>) gone}) _usePhoneNotifications(
  WidgetRef ref,
  ValueListenable<AppPlace> now,
  StandingCalls standing,
) {
  final paired = _isPaired(ref.watch(appPairingProvider));
  final push = paired ? ref.watch(pushProvider) : null;
  // Asks about those it shows now, once those of [gone] are taken down. A
  // phone that can't list them this time does as it next asks.
  Future<void> stand([List<int> gone = const []]) async {
    if (push == null) return;
    final stands = <int>{};
    for (final shown in await push.showing()) {
      final id = shown.item.call;
      if (id == null) continue;
      if (gone.contains(id)) {
        await push.remove(shown);
      } else if (_mayGo(shown.item.type)) {
        stands.add(id);
      }
    }
    standing.stand(stands);
  }

  useEffect(() {
    if (push == null) return null;
    var front = now.value.front;
    void moved() {
      if (now.value.front == front) return;
      front = now.value.front;
      if (front) stand().ignore();
    }

    now.addListener(moved);
    stand().ignore();
    return () => now.removeListener(moved);
  }, [push, now]);
  return (ask: () => stand().ignore(), gone: (ids) => stand(ids).ignore());
}

/// Where the app is, as it changes, for the server's routing (calls.md, *A42's
/// answers*), on the platform it runs on, in front or not
/// ([appInSightProvider]), with the chat its window shows, where decisions show
/// as [shows] says, the threads that stand open with their newest words
/// ([threadsOpenProvider]; A674), the calls it showed you, or nobody
/// ([callsShownProvider]), and those it asks about: the ones of them that may
/// wait for you, and its notifications that stand ([standing]).
ValueListenable<AppPlace> usePlace(
  WidgetRef ref,
  DecisionShows shows,
  StandingCalls standing,
) {
  final front = useInSight(ref);
  final chat = ref.watch(shownChatProvider(shows));
  final latestChat = useRef(chat);
  final shown = useRef(ref.read(callsShownProvider));
  final place = useMemoized(() {
    AppPlace read() => AppPlace(
      platform: defaultTargetPlatform,
      front: front.value,
      chat: latestChat.value,
      reads: {
        for (final thread in ref.read(threadsOpenProvider).values)
          if (thread.current) thread.name,
      }.toList()..sort(),
      shown: shown.value.shown,
      unseen: [for (final call in shown.value.unseen) call.id],
      asks: {...standing.value, ...shown.value.asks}.toList(),
    );
    return (now: ValueNotifier(read()), read: read);
  }, [front]);
  void tell() => place.now.value = place.read();
  useEffect(() {
    front.addListener(tell);
    // As each shows, never at a frame: the server waits to hear of it.
    final showing = ref.listenManual(callsShownProvider, (_, now) {
      shown.value = now;
      tell();
    });
    final open = ref.listenManual(threadsOpenProvider, (_, _) => tell());
    standing.addListener(tell);
    return () {
      front.removeListener(tell);
      showing.close();
      open.close();
      standing.removeListener(tell);
      place.now.dispose();
    };
  }, [place]);
  // One that opens is the one you read once it shows: until then it's the one
  // that stands, and another you press meanwhile takes its place (A687).
  final turns = ref.watch(turnsProvider);
  useEffect(() {
    var latest = true;
    void reads() {
      if (!latest) return;
      latestChat.value = chat;
      tell();
    }

    turns == null ? reads() : turns.onceShown(reads);
    return () => latest = false;
  }, [chat]);
  return place.now;
}

/// Whether a desktop's app is in front now: its window, [frame], has the
/// focus, and its PC is in use, with input in the last [awayAfter] and
/// unlocked, as far as the desktop tells them ([presence]).
bool inFront(WindowFrame frame, PcPresence? presence) =>
    frame.focused.value &&
    (presence == null ||
        (!presence.locked && (presence.idle ?? Duration.zero) < awayAfter));

/// How long after your last key, click, wheel or touch what comes in is read
/// as it shows (S838): past it nobody may be there, and it's read at the next
/// one. A bare move of the pointer is none.
const atHandFor = Duration(seconds: 2);

/// How long after the app starts, or a phone's comes before you, what comes
/// in is read as it shows, with no touch yet (S838): its line to your PC may
/// have to come back first.
const comesInFor = Duration(seconds: 10);

/// How long the PC may take to say it's locked, from the keys that lock it
/// (S838), which aren't you there: what may be one of those counts once a
/// reading that long after finds the PC unlocked.
const _locksWithin = Duration(seconds: 2);

/// How much later than an input the app heard the PC may date that same one.
const _alike = Duration(milliseconds: 250);

/// Whether you're in front (SPEC §24, *Where it goes*): the one answer the
/// calls' place tells the server, and which chat shows asks
/// ([shownChatProvider] in news.dart). On a desktop, as [inFront] says, read
/// as the window takes the focus or loses it, and every [presenceRead] while
/// it has it. On the phone, while the app shows. Read from the window, the
/// desktop and the binding as they change, never from a build: a window
/// that's closed or minimized, or behind a Mac's locked screen, draws none,
/// and a phone in the background builds nothing.
///
/// In front isn't there yet: the PC counts you so for 5 minutes after your
/// last key or click, and a phone put down until its screen goes off. So what
/// shows is read only while it's [AppInSight.attended], in front with your
/// hand on it lately (A450; S838); and as you've [AppInSight.left], what the
/// app showed with no key, click, wheel or touch after was shown to nobody.
final appInSightProvider = NotifierProvider<AppInSight, bool>(AppInSight.new);

/// Whether you're in front, and, from the same focus, the same readings of the
/// PC and the same touches, whether you [attended] it lately, since when
/// nobody was there once you've [left], and whether somebody has [touched] the
/// window in the last while, which its working faces move only with.
class AppInSight extends Notifier<bool> with WidgetsBindingObserver {
  /// Whether somebody has touched the window in the last [awayAfter]
  /// (avatars.md, *Light on the GPU*): the pointer moved over it, a click, a
  /// scroll, a key, or its coming in front. The app hears those itself, as
  /// they come, but what a page's own view keeps to itself: a key typed in
  /// it on Windows, and a click and a scroll too on a Mac. Those it knows
  /// from the PC's last input, within [presenceRead].
  ValueListenable<bool> get touched => _touched;
  final _touched = ValueNotifier(true);

  /// Until the window counts as left.
  Timer? _leaving;

  /// Whether you're in front with your hand on it (S838): in the
  /// [atHandFor] after a key, a click, the wheel or a touch, or one of them
  /// that the PC alone told of, and the [comesInFor] after it starts, or comes
  /// in front on a phone. A bare move of the pointer is none. In front
  /// alone where the desktop doesn't tell of inputs. It turns before the
  /// provider does, so that nothing is read as you leave.
  ValueListenable<bool> get attended => _attended;
  final _attended = ValueNotifier(true);

  /// When you were last [there], once you've left (S838): a desktop's PC has
  /// had no input for [awayAfter], or is locked, whichever window was in front
  /// last; or the app has left a phone's screen. Null until then, and once
  /// you're back. It turns after the provider does.
  ValueListenable<DateTime?> get left => _left;
  final _left = ValueNotifier<DateTime?>(null);

  /// When you were last there (S838): your last key, click, wheel or touch, as
  /// the app heard it, or the PC told of it.
  DateTime get there => _there;
  var _there = DateTime.fromMillisecondsSinceEpoch(0);

  /// What may be a key that locks the PC, till a reading [_locksWithin] after
  /// finds it unlocked: a modifier alone, or what the PC alone told of.
  DateTime? _unsure;

  /// When the app last heard the pointer move, and whether it's over the window
  /// since: till it's heard there, it may be anywhere else, where the PC alone
  /// tells of its moves.
  var _moved = DateTime.fromMillisecondsSinceEpoch(0);
  var _isOver = false;

  /// Whether the system tells of your inputs: a phone's touches the app
  /// hears itself.
  var _tells = false;

  /// Whether your hand is on it, until [_handUntil], which [_handing] ends.
  var _hand = true;
  var _handUntil = DateTime.fromMillisecondsSinceEpoch(0);
  Timer? _handing;

  var _front = false;

  /// A key, a click, the wheel or a touch now: your hand is on it [handFor].
  void _touch([Duration handFor = atHandFor]) {
    _there = clock.now();
    _handFor(handFor);
    _move();
  }

  /// Has the faces move, for [awayAfter].
  void _move() {
    _leaving?.cancel();
    _leaving = Timer(awayAfter, _leave);
    _touched.value = true;
  }

  void _leave() {
    _leaving?.cancel();
    _leaving = null;
    _touched.value = false;
  }

  void _handFor(Duration time) {
    final until = clock.now().add(time);
    if (until.isAfter(_handUntil)) _handUntil = until;
    // It runs on past each move of the pointer, and looks as it ends.
    _handing ??= Timer(time, _handOff);
    _hand = true;
    _attend();
  }

  void _handOff() {
    final more = _handUntil.difference(clock.now());
    _handing = more > Duration.zero ? Timer(more, _handOff) : null;
    _hand = _handing != null;
    _attend();
  }

  void _attend() => _attended.value = _front && (_hand || !_tells);

  /// You were there [at], as a reading of the PC tells: your hand is on it till
  /// after the next one, where that was since the last ones.
  void _wasThere(DateTime at) {
    if (at.isAfter(_there)) _there = at;
    if (clock.now().difference(at) < presenceRead + _locksWithin) {
      _handFor(presenceRead + atHandFor);
    }
  }

  void _tell(bool front) {
    _front = front;
    _attend();
    state = front;
  }

  bool _keyed(KeyEvent event) {
    if (_modifiers.contains(event.logicalKey)) {
      _unsure = clock.now();
      _move();
    } else {
      _touch();
    }
    return false;
  }

  static final _modifiers = {
    LogicalKeyboardKey.metaLeft,
    LogicalKeyboardKey.metaRight,
    LogicalKeyboardKey.controlLeft,
    LogicalKeyboardKey.controlRight,
    LogicalKeyboardKey.altLeft,
    LogicalKeyboardKey.altRight,
    LogicalKeyboardKey.shiftLeft,
    LogicalKeyboardKey.shiftRight,
  };

  void _pointed(PointerEvent event) {
    switch (event) {
      // A pointer that only came or went with what's under it touched nothing.
      case PointerAddedEvent(:final kind) || PointerRemovedEvent(:final kind):
        if (kind != PointerDeviceKind.mouse) return;
        _isOver = event is PointerAddedEvent;
      case PointerCancelEvent():
        break;
      // The desk's bump moves it too: only the faces go by it.
      case PointerHoverEvent():
        _isOver = true;
        _moved = clock.now();
        _move();
      default:
        _touch();
    }
  }

  void _hearTouches() {
    final pointers = GestureBinding.instance.pointerRouter;
    HardwareKeyboard.instance.addHandler(_keyed);
    pointers.addGlobalRoute(_pointed);
    _touch(comesInFor);
    ref.onDispose(() {
      HardwareKeyboard.instance.removeHandler(_keyed);
      pointers.removeGlobalRoute(_pointed);
      _leaving?.cancel();
      _handing?.cancel();
      _handing = null;
    });
  }

  @override
  bool build() {
    final frame = ref.watch(windowFrameProvider);
    if (frame == null) {
      final binding = WidgetsBinding.instance..addObserver(this);
      ref.onDispose(() => binding.removeObserver(this));
      _tells = true;
      _front = switch (binding.lifecycleState) {
        null || AppLifecycleState.resumed => true,
        _ => false,
      };
      _hearTouches();
      return _front;
    }
    final presence = ref.watch(pcPresenceProvider);
    _tells = presence?.idle != null;
    _front = inFront(frame, presence);
    _hearTouches();
    Timer? reading;
    var unfocused = clock.now();
    var wasLocked = false;

    // Whether [input], the PC's last, is a key or a click the app didn't hear:
    // one a page keeps to itself, never a move, which the window hears with the
    // pointer over it; or the one that gave another window the focus.
    bool isYours(DateTime input) {
      if (!frame.focused.value) {
        return input.isAfter(unfocused.subtract(_locksWithin)) &&
            input.isBefore(unfocused.add(_alike));
      }
      return _isOver &&
          [
            _there,
            _moved,
            ?_unsure,
          ].every((heard) => input.isAfter(heard.add(_alike)));
    }

    // Counts what may have been a key that locks the PC, found unlocked after.
    void makeSure(DateTime now) {
      final unsure = _unsure;
      if (unsure == null || now.difference(unsure) < _locksWithin) return;
      _unsure = null;
      _wasThere(unsure);
    }

    // Whether you're there, by the PC's last input and its lock.
    void read(PcPresence presence) {
      final (idle, locked) = (presence.idle, presence.locked);
      final now = clock.now();
      _tells = idle != null;
      if (locked || (idle != null && idle >= awayAfter)) {
        wasLocked = locked;
        _unsure = null;
        // Behind a locked screen the window is left at once, though it keeps
        // the focus, and whatever you type there (A623).
        if (locked) _leave();
        _tell(inFront(frame, presence));
        _left.value ??= _there;
        return;
      }
      if (wasLocked) {
        wasLocked = false;
        _wasThere(now);
      }
      makeSure(now);
      if (idle != null) {
        if (idle < presenceRead && frame.focused.value) _move();
        final input = now.subtract(idle);
        if (isYours(input)) _unsure = input;
        makeSure(now);
      }
      // What brought you back, as the app heard it, which only a reading tells.
      if (!_front) _wasThere(_there);
      _tell(inFront(frame, presence));
      _left.value = null;
    }

    Future<void> readAgain() async {
      await presence!.refresh();
      if (reading == null) return;
      read(presence);
      // Behind another window, it reads on until it knows whether you left
      // the PC with it: by a key or a click of yours, or its lock or its 5
      // minutes.
      if (frame.focused.value) return;
      if (_left.value == null &&
          presence.idle != null &&
          (clock.now().difference(unfocused) < _locksWithin ||
              _there.isBefore(unfocused.subtract(_locksWithin)))) {
        return;
      }
      reading?.cancel();
      reading = null;
    }

    void follow() {
      reading?.cancel();
      reading = null;
      if (presence == null) return;
      reading = Timer.periodic(presenceRead, (_) => readAgain());
      unawaited(readAgain());
    }

    void focus() {
      if (frame.focused.value) {
        _touch();
      } else {
        unfocused = clock.now();
      }
      _tell(inFront(frame, presence));
      follow();
    }

    if (frame.focused.value) follow();
    frame.focused.addListener(focus);
    ref.onDispose(() {
      frame.focused.removeListener(focus);
      reading?.cancel();
      reading = null;
    });
    return _front;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // One in front already, as it starts, comes in no more.
    if (state == AppLifecycleState.resumed && !_front) _touch(comesInFor);
    _tell(state == AppLifecycleState.resumed);
    _left.value = switch (state) {
      AppLifecycleState.resumed => null,
      // What the phone put over it, as its own sheet, isn't you gone.
      AppLifecycleState.inactive => _left.value,
      AppLifecycleState.hidden ||
      AppLifecycleState.paused ||
      AppLifecycleState.detached => _left.value ?? _there,
    };
  }
}

/// Whether you're in front ([appInSightProvider]), as a listenable that
/// turns as it does, with or without a frame.
ValueListenable<bool> useInSight(WidgetRef ref) {
  final front = useMemoized(() => ValueNotifier(ref.read(appInSightProvider)));
  useEffect(() {
    final heard = ref.listenManual(
      appInSightProvider,
      (_, now) => front.value = now,
      fireImmediately: true,
    );
    return () {
      heard.close();
      front.dispose();
    };
  }, const []);
  return front;
}
