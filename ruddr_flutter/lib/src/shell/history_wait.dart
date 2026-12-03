import 'package:flutter/widgets.dart';

import '../model/chat.dart';
import 'on_its_way.dart';
import 'thread_state.dart';

/// Why a chat's history is still on its way, as the app tells it cheaply
/// (L100). That the server can't be reached the window's foot says, for
/// the whole app (loading.md).
enum HistoryWait {
  /// The newest page is on its way, or the part of the chat the thread
  /// opens at (A106).
  reading,

  /// The newest page failed, and is asked for again at the thread's
  /// [Thread.retryAt].
  server,

  /// The read of what it opens with failed, its archived chat's model or a
  /// member's fill ([Thread.failed]), and is read again as you ask (A182).
  failed,
}

/// What, if anything, keeps [thread]'s history on its way, the first that
/// holds of: a failed read waiting to be asked again; the page before
/// what it holds while [readsOlder], as you scrolled up to its top for it
/// (L104); the read of what it opens with that failed and waits for you to
/// ask again (A182); and its newest page on its way, its archived chat's
/// model read again as you asked after its read failed (A182), or the part
/// of the chat it opens at far from what it holds (A106); none once it
/// ended.
HistoryWait? historyWaitOf(Thread thread, {required bool readsOlder}) =>
    switch (thread) {
      Thread(ended: _?) => null,
      Thread(retryAt: _?) => HistoryWait.server,
      _ when readsOlder => HistoryWait.reading,
      Thread(failed: _?) => HistoryWait.failed,
      Thread(loaded: false) ||
      Thread(opening: true) ||
      Thread(rereads: true) => HistoryWait.reading,
      _ => null,
    };

/// The line where a chat's history will stand while it is on its way
/// (L100): the piece's line ([OnItsWayLine]) with its agent's face,
/// "Reading the history"; a wait for the server says in how many seconds
/// it asks again, [retryAt], counting down.
class HistoryOnItsWay extends StatelessWidget {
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
  Widget build(BuildContext context) => OnItsWayLine(
    what: 'Reading the history',
    chat: chat,
    retryAt: wait == HistoryWait.server ? retryAt : null,
  );
}
