import 'package:hc_client/hc_client.dart';

import 'hc_word.dart';

/// An Enter that went into an agent's terminal for a message, and what
/// shows whether it was lost (S653).
///
/// The server presses another only on proof that this one was lost, never
/// because nothing has shown yet: an agent that took it may ask for a
/// permission before its screen is drawn again, its words still in its box
/// there, and an Enter then answers that permission, as Yes.
///
/// - **An agent at rest as it went in** took it once a turn began after it,
///   whatever its screen still shows ([took]). It was lost when hc, which
///   watches for that turn (`started`), saw none, or when none began
///   [turnWithin] of it.
/// - **One already at work** tells hc nothing of it, nor does one that
///   never reported. Its screen tells, and only as drawn since
///   ([drawnSince]): words on a screen from before it prove nothing.
/// - **While it's blocked** none is lost: its dialog would take the next.
final class EnterPressed {
  EnterPressed({required this.turn, this.status, this.started});

  /// The Enter that went in after the words typed, or alone, as its [answer]
  /// says.
  EnterPressed.typed(HcSendResult answer)
    : this(turn: answer.turn, status: answer.status, started: answer.started);

  /// One that went in before the server came to watch for it, its agent's
  /// [terminal] as hc tells it now: at rest, no turn is on for it.
  EnterPressed.before(HcTerminal? terminal)
    : this(
        turn: terminal?.turn ?? 0,
        status: terminal?.status?.state,
        started: false,
      );

  /// How long a turn may take to begin after an Enter pressed alone: as
  /// long as hc watches for one after the words it types.
  static const turnWithin = Duration(seconds: 5);

  /// hc's count of the terminal's turns as it went in.
  final int turn;

  /// The agent's state as it went in; null for one that never reported.
  final String? status;

  /// Whether hc saw a turn begin after it; null when hc didn't watch.
  final bool? started;

  final _since = Stopwatch()..start();
  String? _screen;
  var _draws = 0;

  bool get _atRest => status != null && status != 'working';

  /// Takes [screen], its agent's as read once hc had pressed it.
  void read(String screen) {
    if (_screen != null && _screen != screen) _draws++;
    _screen = screen;
  }

  /// Whether its agent drew the last screen [read] with this Enter already
  /// taken or dropped: that screen is the second it drew since the first
  /// read. An agent takes its keys between two draws, but may draw once
  /// more before it takes one that just came.
  bool get drawnSince => _draws >= 2;

  /// Whether its agent, at rest as it went in, began a turn after it, as hc
  /// tells its terminal [now].
  bool took(HcTerminal? now) =>
      _atRest &&
      (started == true ||
          (now != null && (now.turn > turn || isBusy(now.status))));

  /// Whether it was lost, its agent's box holding its message on the last
  /// screen [read], and hc telling its terminal [now].
  bool lost(HcTerminal? now) {
    if (now == null || !now.live || isBlocked(now)) return false;
    if (!_atRest) return drawnSince;
    return !took(now) && (started == false || _since.elapsed >= turnWithin);
  }

  /// Whether [status] is that of an agent in a turn.
  static bool isBusy(HcStatus? status) =>
      status?.state == 'working' || status?.state == 'blocked';

  /// Whether hc reports [terminal]'s agent blocked, on a dialog that would
  /// take an Enter, one it starts with too. An agent that ended asks for
  /// nothing more, though hc keeps the last state it gave (S798).
  static bool isBlocked(HcTerminal? terminal) =>
      terminal != null && terminal.live && terminal.word?.state == 'blocked';
}

/// What became of a key the server pressed by itself, as its answer to a
/// question on an agent's screen (S660).
enum OwnKey {
  /// hc pressed it: that question takes no other (S653).
  pressed,

  /// hc refused it, or it never left the server: nothing was pressed, so
  /// it may go again, on the same looks as the first.
  refused,

  /// hc's answer was lost: it may have been pressed, so none follows it.
  unknown,
}
