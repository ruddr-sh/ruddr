import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../model/call.dart';
import '../model/chat.dart';
import '../model/pairing.dart';
import '../phone/pair_with_pc.dart' show pairScreenProvider;
import '../phone/push.dart';
import 'call_toast.dart';
import 'chat_menu.dart';
import 'new_chat.dart';
import 'note_toast.dart';
import 'mentions.dart' show chatNamesProvider;
import 'machine_state.dart';
import 'menu_toast.dart';
import 'open_chat.dart';
import 'open_item.dart';
import 'out_of_reach.dart' show serverReachProvider;
import 'pages_state.dart';
import 'pairing_state.dart';
import 'pc_presence.dart';
import 'rail_state.dart';
import 'system_notifications.dart';
import 'window_frame.dart';
import '../widgets/glyph.dart' show Glyphs;
import '../widgets/once_moved.dart';

/// How long without input, keyboard or mouse, before the PC counts as left
/// (calls.md, *A42's answers*): the window's focus alone keeps no call from
/// the phone of someone who walked away.
const awayAfter = Duration(minutes: 5);

/// How often a focused window reads the PC's input and lock, so that the
/// 5 minutes' mark and your return reach the server within it.
const presenceRead = Duration(seconds: 5);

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
  void hide(Call call) {
    if (state?.id == call.id) state = null;
  }
}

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

/// The items that wait for you now, as Needs you and Not blocking list
/// them: each Allow? and each stop that reaches you, a member's once its
/// coordinator forwarded it, and each decision or check, with a reply on it,
/// waiting or not blocking. Null until the chats and the decisions are
/// first read, so that nothing reads as answered before then.
final waitingItemsProvider = Provider<Set<CallItem>?>((ref) {
  final chats = ref.watch(chatsProvider).value;
  final decisions = ref.watch(decisionsProvider).value;
  if (chats == null || decisions == null) return null;
  return {
    for (final chat in chats) ...[
      for (final approval in chat.approvalsReachingYou)
        CallItem(CallType.approval, chat.id, approval: approval.id),
      if (chat.stopReachesYou) CallItem(CallType.stopped, chat.id),
    ],
    for (final decision in decisions)
      if (decision.open) ...[
        CallItem(CallType.decision, decision.chat, decision: decision.id),
        CallItem(CallType.reply, decision.chat, decision: decision.id),
      ],
  };
});

/// Whether [item] is of a kind Needs you or Not blocking lists while it
/// waits; a finished turn, a review and the inbox go only once opened.
bool _listed(CallItem item) => switch (item.type) {
  CallType.decision ||
  CallType.reply ||
  CallType.approval ||
  CallType.stopped => true,
  CallType.finished || CallType.review || CallType.github => false,
};

/// The calls (SPEC §24; calls.md), over [child]: the app's place, sent to
/// the server at once, at each change and every [placeAgain]; each call it
/// routes here, as the quiet toast in front or a Windows notification
/// behind, but none for the chat you're reading; each notification taken
/// down once its item no longer waits or you open it; and on the phone, its
/// push.
class Calls extends HookConsumerWidget {
  const Calls({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final shows = DecisionShows.of(context, ref);
    final place = usePlace(ref, shows);
    final now = _usePlaceNow(ref, place);
    final latestShows = useRef(shows);
    latestShows.value = shows;
    final notifications = _useNotifications(ref, place, latestShows);
    _useCalls(ref, place, now, (call) {
      final place = now();
      if (place.front && place.chat == call.chat) return;
      switch (call.showAs) {
        case CallShow.toast:
          ref.read(callToastProvider.notifier).show(call);
        case CallShow.notification:
          notifications(call);
        case null:
      }
    });
    final pairedTold = _usePairedToast(ref);
    _usePush(ref, latestShows, pairedTold: pairedTold);
    return Stack(
      fit: StackFit.passthrough,
      children: [
        child,
        const CallToastLayer(),
        const FreshToastLayer(),
        const NoteToastLayer(),
        const MenuToastLayer(),
      ],
    );
  }
}

/// Where the app is at this moment, for what comes between two frames:
/// [place] as last built, but behind once its window lost the focus since.
/// A window that closes or is minimized draws no frame that would say so.
AppPlace Function() _usePlaceNow(WidgetRef ref, AppPlace place) {
  final frame = ref.watch(windowFrameProvider);
  final built = useRef(place);
  built.value = place;
  return useCallback(
    () =>
        frame == null || frame.focused.value ? built.value : built.value.behind,
    [frame],
  );
}

/// Watches the calls with the app's places, [place] at once, then at each
/// change, the window's loss of the focus before its next frame, and every
/// [placeAgain] as [now] has it, and gives each call to [route].
void _useCalls(
  WidgetRef ref,
  AppPlace place,
  AppPlace Function() now,
  void Function(Call) route,
) {
  final backend = ref.watch(backendProvider);
  final focused = ref.watch(windowFrameProvider)?.focused;
  final sending = useRef<StreamController<AppPlace>?>(null);
  final sent = useRef<AppPlace?>(null);
  final routing = useRef(route);
  routing.value = route;
  useEffect(() {
    final places = StreamController<AppPlace>();
    sending.value = places;
    places.add(sent.value = now());
    final again = Timer.periodic(
      placeAgain,
      (_) => places.add(sent.value = now()),
    );
    final calls = backend
        .watchCalls(places.stream)
        .listen((call) => routing.value(call));
    return () {
      again.cancel();
      unawaited(calls.cancel());
      unawaited(places.close());
      sending.value = null;
    };
  }, [backend, now]);
  void tell() {
    final place = now();
    if (place != sent.value) sending.value?.add(sent.value = place);
  }

  useEffect(() {
    focused?.addListener(tell);
    return () => focused?.removeListener(tell);
  }, [focused, now]);
  useEffect(() {
    tell();
    return null;
  }, [place]);
}

/// The desktop's notifications (calls.md, *A42's answers* and its
/// precision 2): what shows a call behind the window; each one opened
/// bringing the window forward on its item; and each one taken down once
/// its item no longer waits, after it was seen waiting, or as you open its
/// chat in front. Each is its call's, so two replies on one decision are
/// two, and both go as it settles. On the phone, there are none. Decisions
/// show as [shows] says now.
void Function(Call) _useNotifications(
  WidgetRef ref,
  AppPlace place,
  ObjectRef<DecisionShows> shows,
) {
  final notifications = ref.watch(systemNotificationsProvider);
  final frame = ref.watch(windowFrameProvider);
  // Each notification out, by its call's id: its call, and whether its item
  // was seen waiting.
  final out = useRef(<int, ({Call call, bool seen})>{});
  useEffect(() {
    final opened = notifications?.opened.listen((opened) {
      out.value.remove(opened.call);
      unawaited(frame?.bringForward());
      final item = opened.item;
      openItem(ref, item.chat, decision: item.decision, shows: shows.value);
    });
    return opened?.cancel;
  }, [notifications, frame]);
  final waiting = ref.watch(waitingItemsProvider);
  useEffect(() {
    if (notifications == null) return null;
    for (final MapEntry(key: id, value: kept) in [...out.value.entries]) {
      final item = kept.call.item;
      final waits = waiting?.contains(item);
      final seen = kept.seen || waits == true;
      if (seen != kept.seen) out.value[id] = (call: kept.call, seen: seen);
      final opened = place.front && place.chat == item.chat;
      final answered = _listed(item) && seen && waits == false;
      if (opened || answered) {
        out.value.remove(id);
        unawaited(notifications.remove(kept.call));
      }
    }
    return null;
  }, [notifications, waiting, place]);
  return (call) {
    if (notifications == null) return;
    final waits = ref.read(waitingItemsProvider)?.contains(call.item);
    out.value[call.id] = (call: call, seen: waits ?? false);
    unawaited(notifications.show(call, chats: ref.read(chatNamesProvider)));
  };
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
/// the permission to notify asked for, once: as the app starts, or, as the
/// phone pairs in it, once Home stands there alone and has said so
/// ([pairedTold]), never while you type its PC's address (A415); each
/// notification you tap opening its item, and, in front, each notification
/// of a call FCM says stopped waiting on you taken down (S112; L139). Coming
/// to the front takes none down: only a call's gone, your own swipe or your
/// tap does (the owner, 2026-11-15). Decisions show as [shows] says now.
void _usePush(
  WidgetRef ref,
  ObjectRef<DecisionShows> shows, {
  required bool pairedTold,
}) {
  final push = ref.watch(pushProvider);
  final backend = ref.watch(backendProvider);
  // Registering a push target is yours alone (S269): it goes once the phone
  // is paired, and again as it pairs, which links its target to it.
  final pairing = ref.watch(appPairingProvider);
  // A server from before pairing takes it as it always did.
  final registers = switch (pairing) {
    AppPairing.paired || AppPairing.unknown => true,
    AppPairing.waiting ||
    AppPairing.held ||
    AppPairing.unpaired ||
    AppPairing.reading => false,
  };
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
      unawaited(push.askPermission());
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
      (item) =>
          openItem(ref, item.chat, decision: item.decision, shows: shows.value),
    );
    final gone = push.gone.listen(
      (item) => unawaited(() async {
        for (final shown in await push.showing()) {
          if (shown.item == item) await push.remove(shown);
        }
      }()),
    );
    return () {
      unawaited(codes.cancel());
      unawaited(taps.cancel());
      unawaited(gone.cancel());
    };
  }, [push, backend]);
}

/// Where the app is now, for the server's routing (calls.md, *A42's
/// answers*), on the platform it runs on, with the chat its window shows,
/// where decisions show as [shows] says. On a desktop, in front while its
/// window has the focus and the PC is in use: input in the last
/// [awayAfter], and unlocked, read every [presenceRead] while it has the
/// focus, where the PC's presence is read, as on Windows. On the phone, in
/// front while the app shows.
AppPlace usePlace(WidgetRef ref, DecisionShows shows) {
  final frame = ref.watch(windowFrameProvider);
  final focused = useValueListenable(frame?.focused ?? _noWindow);
  final lifecycle = useAppLifecycleState();
  final present = usePresent(
    ref.watch(pcPresenceProvider),
    reading: frame != null && focused,
  );
  final chat = ref.watch(shownChatProvider(shows));
  return AppPlace(
    platform: defaultTargetPlatform,
    front: frame != null
        ? focused && present
        : lifecycle == null || lifecycle == AppLifecycleState.resumed,
    chat: chat,
  );
}

/// What a phone, with no window, reads for its window's focus.
final _noWindow = ValueNotifier(false);

/// Whether you're at the PC, by [presence]: true with none to read. While
/// [reading], each build reads it, and so does every [presenceRead], which
/// builds again when it changed; otherwise it stands as last read.
bool usePresent(PcPresence? presence, {required bool reading}) {
  bool read() =>
      presence == null || (!presence.locked && presence.idle < awayAfter);
  final last = useRef<bool?>(null);
  final changed = useState(0);
  final present = reading ? read() : last.value ?? read();
  last.value = present;
  useEffect(() {
    if (!reading || presence == null) return null;
    final timer = Timer.periodic(presenceRead, (_) {
      if (read() != last.value) changed.value++;
    });
    return timer.cancel;
  }, [presence, reading]);
  return present;
}
