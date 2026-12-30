import 'dart:async';

/// The line of the sessions that come in with an agent, as each ran where it
/// was (S944; agents.md, *Bring in*). An agent that loads a session takes
/// its half a gigabyte and a core, so [atOnce] of them load at a time,
/// whatever was brought in together.
///
/// Each chat asks for its turn once nothing else holds its session back
/// ([turn]), and leaves as its agent is in, or doesn't come in ([leave]),
/// which gives its turn to the next: the chat a device shows, the one shown
/// latest first ([showsAt]), then those brought in first, whose chats were
/// made first.
final class LoadLine {
  LoadLine({required this.showsAt});

  /// How many load at once.
  static const atOnce = 4;

  /// Where chat `chatId` stands among those a device shows: the later it was
  /// shown, the higher; 0 for one that doesn't show.
  final int Function(int chatId) showsAt;

  final _loading = <int>{};
  final _waiting = <int, Completer<void>>{};

  /// Whether chat [chatId] has its turn.
  bool loads(int chatId) => _loading.contains(chatId);

  /// Gives chat [chatId] its turn where there's room, and says whether it has
  /// it.
  bool takes(int chatId) {
    if (_loading.contains(chatId)) return true;
    // Nobody waits while there's room: each that leaves lets the next in.
    if (_loading.length >= atOnce) return false;
    return _loading.add(chatId);
  }

  /// Counts chat [chatId] among those that load, whatever room there is: its
  /// agent loads already, as one the server before this one started.
  void counts(int chatId) => _loading.add(chatId);

  /// Completes once chat [chatId] has its turn; never, once it left first.
  Future<void> turn(int chatId) => takes(chatId)
      ? Future<void>.value()
      : (_waiting[chatId] ??= Completer<void>()).future;

  /// Chat [chatId] loads no more, or waits no more: the next has its turn,
  /// where that leaves room for it ([counts]).
  void leave(int chatId) {
    _waiting.remove(chatId);
    if (!_loading.remove(chatId) ||
        _waiting.isEmpty ||
        _loading.length >= atOnce) {
      return;
    }
    final next = _waiting.keys.reduce(_first);
    _loading.add(next);
    _waiting.remove(next)!.complete();
  }

  /// Which of [one] and [other] goes first.
  int _first(int one, int other) => switch (showsAt(one) - showsAt(other)) {
    0 => one < other ? one : other,
    final later => later > 0 ? one : other,
  };
}
