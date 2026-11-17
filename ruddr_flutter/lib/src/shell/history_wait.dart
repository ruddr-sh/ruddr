import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../model/chat.dart';
import 'chat_avatar.dart';
import 'info_run.dart';
import 'thread_state.dart';
import 'time.dart';

/// Why a chat's history is still on its way, as the app tells it cheaply
/// (L100).
enum HistoryWait {
  /// The newest page is on its way, or the part of the chat the thread
  /// opens at (A106).
  reading,

  /// The newest page failed, and is asked for again at the thread's
  /// [Thread.retryAt].
  server,

  /// The chat's stream dropped, and opens again.
  reconnecting,

  /// The thread reads back through pages that add nothing it draws, as a
  /// long turn's calls folded into its run, toward where the turn began.
  readingBack,
}

/// How long a cause of a chat's history being on its way holds before the
/// line where it will stand says it: a history that comes sooner, as most
/// do, opens no line in to fold it away again (L100).
const onItsWayAfter = Duration(milliseconds: 500);

/// What, if anything, keeps [thread]'s history on its way, the first that
/// holds of: its stream reconnecting, a failed read waiting to be asked
/// again, the thread reading back while [readsBack], and its newest page on
/// its way, the part of the chat it opens at far from what it holds (A106),
/// or the page before what it holds while [readsOlder], as you scrolled up
/// to its top for it (L104); none once it ended.
HistoryWait? historyWaitOf(
  Thread thread, {
  required bool readsBack,
  required bool readsOlder,
}) => switch (thread) {
  Thread(ended: _?) => null,
  Thread(reconnecting: true) => HistoryWait.reconnecting,
  Thread(retryAt: _?) => HistoryWait.server,
  _ when readsBack => HistoryWait.readingBack,
  Thread(loaded: false) || Thread(opening: true) => HistoryWait.reading,
  _ when readsOlder => HistoryWait.reading,
  _ => null,
};

/// [wait] once some cause has held for [onItsWayAfter], and for as long as
/// one holds since, its cause changing or not; null until then, and from
/// when none holds.
HistoryWait? useOnItsWay(HistoryWait? wait) {
  final shown = useRef(false);
  final rebuild = useState(0);
  useEffect(() {
    if (wait == null) {
      shown.value = false;
      return null;
    }
    if (shown.value) return null;
    final timer = Timer(onItsWayAfter, () {
      shown.value = true;
      rebuild.value++;
    });
    return timer.cancel;
  }, [wait == null]);
  return shown.value ? wait : null;
}

/// The line where a chat's history will stand while it is on its way
/// (L100): its agent's avatar moving, as the working line's does, and the
/// cause in words, [wait]; a wait for the server says in how many seconds
/// it asks again, [retryAt], counting down.
class HistoryOnItsWay extends HookConsumerWidget {
  const HistoryOnItsWay({
    super.key,
    required this.chat,
    required this.wait,
    this.retryAt,
  });

  final Chat chat;
  final HistoryWait wait;
  final DateTime? retryAt;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final retryAt = this.retryAt;
    final now = useTime(
      ref.watch(clockProvider),
      (now) => switch (retryAt) {
        final at? when wait == HistoryWait.server && at.isAfter(now) =>
          // When the seconds left next drop by one.
          now.add(
            Duration(
              milliseconds: switch (at.difference(now).inMilliseconds % 1000) {
                0 => 1000,
                final rest => rest,
              },
            ),
          ),
        _ => null,
      },
    );
    final (what, detail) = switch (wait) {
      HistoryWait.reading => ('Reading the history', null),
      HistoryWait.server => (
        'Waiting for the server',
        'trying again in ${secondsLeft(retryAt, now)} s',
      ),
      HistoryWait.reconnecting => ('Reconnecting', null),
      HistoryWait.readingBack => ("Reading back to this turn's start", null),
    };
    return InfoLineRow(
      face: ChatAvatar(chat: chat, size: 14, dot: false, moving: true),
      what: what,
      detail: switch (detail) {
        final words? => InfoDetail.plain(words),
        null => null,
      },
    );
  }
}

/// The whole seconds from [now] to [at], at least 1 while it is ahead.
int secondsLeft(DateTime? at, DateTime now) {
  if (at == null || !at.isAfter(now)) return 0;
  return (at.difference(now).inMilliseconds / 1000).ceil();
}
