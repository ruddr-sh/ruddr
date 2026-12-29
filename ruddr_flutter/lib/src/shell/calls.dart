import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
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
import 'on_show.dart' show OnShow;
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
  void hide(Call call) => hideCall(call.id);

  /// Takes the call [id] down, as [hide] does, once it's gone.
  void hideCall(int id) {
    if (state?.id == id) state = null;
  }
}

/// The calls the app showed you while you were in front, by their ids, the
/// newest last (S834): each as its toast, or in the chat you read there. Its
/// place tells the server of them ([AppPlace.shown]), and one that comes
/// again, by its stream or its push, shows once.
final callsShownProvider = NotifierProvider<CallsShown, List<int>>(
  CallsShown.new,
);

class CallsShown extends Notifier<List<int>> {
  /// How many it keeps: a call may come again within seconds, its push held
  /// while the phone had no line.
  static const _keeps = 20;

  @override
  List<int> build() => const [];

  /// Keeps that call [id] showed. Whether it hadn't.
  bool add(int id) {
    if (state.contains(id)) return false;
    final from = state.length < _keeps ? 0 : state.length - _keeps + 1;
    state = [...state.skip(from), id];
    return true;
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

/// Whether what [call] is about still waits for you in [chats] and
/// [decisions], by the rule the server takes the phone's down by (SPEC §24,
/// *Gone*): its decision or check open and on you, and its reply unseen;
/// its Allow? or its stop reaching you, a member's once its coordinator
/// forwarded it; its finished turn's chat not seen since, on any device.
/// Null until both are first read, so that nothing reads as answered before
/// then, and for a review's and the inbox's, which go only once opened.
bool? stillWaits(
  NotifiedCall call,
  List<Chat>? chats,
  List<Decision>? decisions,
) {
  if (chats == null || decisions == null) return null;
  final item = call.item;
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
    CallType.finished => switch ((chat, call.at)) {
      (null, _) => false,
      (final chat?, final at?) => chat.seenAt?.isBefore(at) ?? true,
      (_, null) => null,
    },
    CallType.review || CallType.github || CallType.disk => null,
  };
}

/// The calls (SPEC §24; calls.md), over [child]: the app's place, sent to
/// the server at once, at each change and every [placeAgain], with those it
/// showed you ([callsShownProvider]); each call it routes here, as the quiet
/// toast in front or a system notification behind, once, but none for the
/// chat you're reading; each notification taken
/// down once its item no longer waits or you open it; and on the phone, its
/// push.
class Calls extends HookConsumerWidget {
  const Calls({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final shows = DecisionShows.of(context, ref);
    final latestShows = useRef(shows);
    latestShows.value = shows;
    final now = usePlace(ref, shows);
    final notifications = _useNotifications(ref, now, latestShows);
    _useCalls(ref, now, (call) {
      final place = now.value;
      final reading = place.front && place.chat == call.chat;
      if (reading || (place.front && call.showAs == CallShow.toast)) {
        // Before you now, in its chat or as its toast, which comes once.
        final first = ref.read(callsShownProvider.notifier).add(call.id);
        if (reading || !first) return;
      }
      switch (call.showAs) {
        case CallShow.toast:
          ref.read(callToastProvider.notifier).show(call);
        case CallShow.notification:
          notifications(call);
        case null:
      }
    });
    // Whether this device shows them at all, read from its start (A599).
    ref.listen(notificationsOffProvider, (_, _) {});
    final pairedTold = _usePairedToast(ref);
    _usePush(ref, now, latestShows, pairedTold: pairedTold);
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

/// Watches the calls with the app's places, [now] at once, then as it
/// changes and every [placeAgain], and gives each call to [route].
void _useCalls(
  WidgetRef ref,
  ValueListenable<AppPlace> now,
  void Function(Call) route,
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
        .listen((call) => routing.value(call));
    return () {
      now.removeListener(send);
      again.cancel();
      unawaited(calls.cancel());
      unawaited(places.close());
    };
  }, [backend, now]);
}

/// The desktop's notifications (calls.md, *A42's answers* and its
/// precision 2): what shows a call behind the window; each one opened
/// bringing the window forward on its item; and each one taken down once
/// its item no longer waits, after it was seen waiting, or as you open its
/// chat in front, as [now] says. Each is its call's, so two replies on one
/// decision are two, and both go as it settles. On the phone, there are
/// none. Decisions show as [shows] says now.
void Function(Call) _useNotifications(
  WidgetRef ref,
  ValueListenable<AppPlace> now,
  ObjectRef<DecisionShows> shows,
) {
  final notifications = ref.watch(systemNotificationsProvider);
  final frame = ref.watch(windowFrameProvider);
  // Each notification out, and whether its item was seen waiting. New calls
  // can arrive before the list that shows them waiting.
  final out = useMemoized(() => <int, ({NotifiedCall call, bool seen})>{}, [
    notifications,
  ]);
  useEffect(() {
    final opened = notifications?.opened.listen((opened) {
      out.remove(opened.call);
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
      for (final MapEntry(key: id, value: kept) in [...out.entries]) {
        final waits = waitsNow(kept.call);
        final seen = kept.seen || waits == true;
        if (seen != kept.seen) out[id] = (call: kept.call, seen: seen);
        final opened = place.front && place.chat == kept.call.item.chat;
        final answered = seen && waits == false;
        if (opened || answered) {
          out.remove(id);
          unawaited(notifications.remove(id));
        }
      }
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
  return (call) {
    if (notifications == null) return;
    final notified = notifiedCallOf(call);
    out[call.id] = (call: notified, seen: waitsNow(notified) ?? false);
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
/// the permission to notify asked for, once, until you answered it: as the
/// app starts, or, as the phone pairs in it, once Home stands there alone and
/// has said so ([pairedTold]), never while you type its PC's address (A415),
/// then read again (A599); each
/// notification you tap opening its item, but the one that started the app,
/// which its root opens (A614), and, in front, each notification
/// of a call FCM says stopped waiting on you taken down (S112; L139), and its
/// toast. Coming to the front takes none down: only a call's gone, your own
/// swipe or your tap does (the owner, 2026-11-15). A call its push brings in
/// front, as [now] says, is its toast unless the app showed it (S834), but
/// for the chat you're reading and your PC's disk's, which Home says; under
/// what the phone put over the app, its notification. One that comes after the
/// app showed it, or heard it's gone, shows nothing. Decisions show as [shows]
/// says now.
void _usePush(
  WidgetRef ref,
  ValueListenable<AppPlace> now,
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
    AppPairing.locked ||
    AppPairing.waiting ||
    AppPairing.held ||
    AppPairing.heldHere ||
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
      if (ref.read(callsShownProvider).contains(id)) return;
      if (!place.front) return unawaited(push.notify(pushed));
      if (id == null || item.type == CallType.disk) return;
      if (!ref.read(callsShownProvider.notifier).add(id)) return;
      if (place.chat == item.chat) return;
      final chat = ref
          .read(chatsProvider)
          .value
          ?.where((each) => each.id == item.chat)
          .firstOrNull;
      ref
          .read(callToastProvider.notifier)
          .show(
            Call.pushed(
              id,
              item,
              at: ref.read(clockProvider).now(),
              heading: words.title,
              title: words.body,
              avatarSeed: chat?.avatarSeed ?? 'chat',
              project: chat?.project,
            ),
          );
    });
    final gone = push.gone.listen((item) {
      if (item.call case final id?) {
        // Its own push may come after it.
        ref.read(callsShownProvider.notifier).add(id);
        ref.read(callToastProvider.notifier).hideCall(id);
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
      unawaited(gone.cancel());
    };
  }, [push, backend, now]);
}

/// Where the app is, as it changes, for the server's routing (calls.md,
/// *A42's answers*), on the platform it runs on, in front or not
/// ([appInSightProvider]), with the chat its window shows, where decisions
/// show as [shows] says, and the calls it showed you ([callsShownProvider]).
ValueListenable<AppPlace> usePlace(WidgetRef ref, DecisionShows shows) {
  final front = useInSight(ref);
  final chat = ref.watch(shownChatProvider(shows));
  final latestChat = useRef(chat);
  final shown = useRef(ref.read(callsShownProvider));
  final place = useMemoized(() {
    AppPlace read() => AppPlace(
      platform: defaultTargetPlatform,
      front: front.value,
      chat: latestChat.value,
      shown: shown.value,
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
    return () {
      front.removeListener(tell);
      showing.close();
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

/// Whether you're in front (SPEC §24, *Where it goes*): the one answer the
/// calls' place tells the server, and the one what's marked read asks
/// ([shownChatProvider] in news.dart, [OnShow.seenOf]), so that nothing is
/// read while a call about it goes to your phone (A450). On a desktop, as
/// [inFront] says, read as the window takes the focus or loses it, and
/// every [presenceRead] while it has it. On the phone, while the app shows.
/// Read from the window, the desktop and the binding as they change, never
/// from a build: a window that's closed or minimized, or behind a Mac's
/// locked screen, draws none, and a phone in the background builds nothing.
final appInSightProvider = NotifierProvider<AppInSight, bool>(AppInSight.new);

/// Whether you're in front, and, from the same focus and the same readings of
/// the PC, whether somebody has [touched] the window lately, which its working
/// faces move only with.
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

  void _touch() {
    _leaving?.cancel();
    _leaving = Timer(awayAfter, () => _touched.value = false);
    _touched.value = true;
  }

  bool _keyed(KeyEvent _) {
    _touch();
    return false;
  }

  void _pointed(PointerEvent event) {
    // A pointer that only came or went with what's under it touched nothing.
    if (event is PointerAddedEvent ||
        event is PointerRemovedEvent ||
        event is PointerCancelEvent) {
      return;
    }
    _touch();
  }

  void _hearTouches() {
    final pointers = GestureBinding.instance.pointerRouter;
    HardwareKeyboard.instance.addHandler(_keyed);
    pointers.addGlobalRoute(_pointed);
    _touch();
    ref.onDispose(() {
      HardwareKeyboard.instance.removeHandler(_keyed);
      pointers.removeGlobalRoute(_pointed);
      _leaving?.cancel();
    });
  }

  @override
  bool build() {
    _hearTouches();
    final frame = ref.watch(windowFrameProvider);
    if (frame == null) {
      final binding = WidgetsBinding.instance..addObserver(this);
      ref.onDispose(() => binding.removeObserver(this));
      return switch (binding.lifecycleState) {
        null || AppLifecycleState.resumed => true,
        _ => false,
      };
    }
    final presence = ref.watch(pcPresenceProvider);
    void tell() => state = inFront(frame, presence);
    Timer? reading;
    Future<void> readAgain() async {
      await presence!.refresh();
      if (reading == null) return;
      // An input since the last reading, while the window has the focus.
      if (presence.idle case final idle? when idle < presenceRead) _touch();
      tell();
    }

    void follow() {
      reading?.cancel();
      reading = null;
      if (presence == null || !frame.focused.value) return;
      reading = Timer.periodic(presenceRead, (_) => readAgain());
      unawaited(readAgain());
    }

    void focus() {
      if (frame.focused.value) _touch();
      tell();
      follow();
    }

    follow();
    frame.focused.addListener(focus);
    ref.onDispose(() {
      frame.focused.removeListener(focus);
      reading?.cancel();
      reading = null;
    });
    return inFront(frame, presence);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _touch();
    this.state = state == AppLifecycleState.resumed;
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
