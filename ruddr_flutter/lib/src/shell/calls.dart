import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../model/call.dart';
import '../model/chat.dart';
import '../phone/push.dart';
import 'call_toast.dart';
import 'chat_menu.dart';
import 'new_chat.dart';
import 'note_toast.dart';
import 'open_chat.dart';
import 'open_item.dart';
import 'pages_state.dart';
import 'pc_presence.dart';
import 'rail_state.dart';
import 'system_notifications.dart';
import 'time.dart';
import 'window_frame.dart';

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
    final latest = useRef(place);
    latest.value = place;
    final latestShows = useRef(shows);
    latestShows.value = shows;
    final notifications = _useNotifications(ref, place, latestShows);
    _useCalls(ref, place, latest, (call) {
      final now = latest.value;
      if (now.front && now.chat == call.chat) return;
      switch (call.showAs) {
        case CallShow.toast:
          ref.read(callToastProvider.notifier).show(call);
        case CallShow.notification:
          notifications(call);
        case null:
      }
    });
    _usePush(ref, place, latestShows);
    return Stack(
      fit: StackFit.passthrough,
      children: [
        child,
        const CallToastLayer(),
        const FreshToastLayer(),
        const NoteToastLayer(),
      ],
    );
  }
}

/// Watches the calls with the app's places, [place] at once, then at each
/// change and every [placeAgain] as [latest] has it, and gives each call to
/// [route].
void _useCalls(
  WidgetRef ref,
  AppPlace place,
  ObjectRef<AppPlace> latest,
  void Function(Call) route,
) {
  final backend = ref.watch(backendProvider);
  final sending = useRef<StreamController<AppPlace>?>(null);
  final sent = useRef<AppPlace?>(null);
  final routing = useRef(route);
  routing.value = route;
  useEffect(() {
    final places = StreamController<AppPlace>();
    sending.value = places;
    places.add(sent.value = latest.value);
    final again = Timer.periodic(
      placeAgain,
      (_) => places.add(sent.value = latest.value),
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
  }, [backend]);
  useEffect(() {
    if (place != sent.value) sending.value?.add(sent.value = place);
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
    unawaited(notifications.show(call));
  };
}

/// The phone's push (calls.md, *A42's answers* and its precision 2): its
/// token registered at each start and refresh, the permission to notify
/// asked for, each notification you tap opening its item, and, in front,
/// each notification taken down whose item no longer waits, once the list
/// that would hold it was read after it was posted. A finished turn's goes
/// as the phone comes to the front. Decisions show as [shows] says now.
void _usePush(WidgetRef ref, AppPlace place, ObjectRef<DecisionShows> shows) {
  final push = ref.watch(pushProvider);
  final backend = ref.watch(backendProvider);
  useEffect(() {
    if (push == null) return null;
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
    unawaited(push.askPermission());
    final tokens = push.tokens.listen((token) => unawaited(register(token)));
    final taps = push.tapped.listen(
      (item) =>
          openItem(ref, item.chat, decision: item.decision, shows: shows.value),
    );
    return () {
      unawaited(tokens.cancel());
      unawaited(taps.cancel());
    };
  }, [push, backend]);
  // When each list was last read, as what's waiting changed.
  final clock = ref.watch(clockProvider);
  final chatsRead = useRef<DateTime?>(null);
  final decisionsRead = useRef<DateTime?>(null);
  ref
    ..listen(chatsProvider, (_, next) {
      if (next.hasValue) chatsRead.value = clock.now();
    })
    ..listen(decisionsProvider, (_, next) {
      if (next.hasValue) decisionsRead.value = clock.now();
    });
  final waiting = ref.watch(waitingItemsProvider);
  useEffect(() {
    if (push == null || !place.front) return null;
    unawaited(() async {
      for (final shown in await push.showing()) {
        final item = shown.item;
        final read = switch (item.type) {
          CallType.decision || CallType.reply => decisionsRead.value,
          _ => chatsRead.value,
        };
        final answered =
            waiting != null &&
            !waiting.contains(item) &&
            (read?.isAfter(shown.posted) ?? false);
        if (!_listed(item) || answered) await push.remove(shown);
      }
    }());
    return null;
  }, [push, waiting, place.front]);
}

/// Where the app is now, for the server's routing (calls.md, *A42's
/// answers*), with the chat its window shows, where decisions show as
/// [shows] says. On Windows, in front while its window has the focus and
/// the PC is in use: input in the last [awayAfter], and unlocked, read
/// every [presenceRead] while it has the focus. On the phone, in front
/// while the app shows.
AppPlace usePlace(WidgetRef ref, DecisionShows shows) {
  final frame = ref.watch(windowFrameProvider);
  final focused = useValueListenable(frame?.focused ?? _noWindow);
  final lifecycle = useAppLifecycleState();
  final present = usePresent(
    ref.watch(pcPresenceProvider),
    reading: frame != null && focused,
  );
  final chat = ref.watch(shownChatProvider(shows));
  if (frame != null) {
    return AppPlace(
      platform: AppPlatform.windows,
      front: focused && present,
      chat: chat,
    );
  }
  return AppPlace(
    platform: AppPlatform.android,
    front: lifecycle == null || lifecycle == AppLifecycleState.resumed,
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
