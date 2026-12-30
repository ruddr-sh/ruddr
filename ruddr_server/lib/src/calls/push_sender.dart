import 'dart:async';
import 'dart:collection';

import '../generated/protocol.dart' show SaidDay;
import '../serial.dart';
import 'fcm_sender.dart' show PushData, PushWords, Pushed;

/// How long after [tries] in a row that couldn't leave a push goes again
/// (S834): 15 s, doubling to a minute, where it stays.
Duration pushesAgainAfter(int tries) =>
    Duration(seconds: tries >= 2 ? 60 : 15 << tries);

/// The one way every push leaves, a call's and the disk's (S894), over
/// [FcmSender]: it keeps each that couldn't leave (S834), and sends it again.
///
/// ```text
/// push ─▶ left
///  ▲  └─▶ couldn't leave ─▶ kept ─┬─ [after] so many tries ────┐
///  │                              └─ another push left ────────┤
///  └────────── its asker sends it again, or lets go of it ◀────┘
/// ```
///
/// They go again one at a time, each as the one before it left, so that a way
/// that's still gone is tried once for all of them: the disk's first, whose
/// numbers are below zero, then the calls', the oldest first. Whether one still
/// goes, and with which words, its asker says as its turn comes. What's owed as
/// the server stops, its asker keeps for the next start.
final class PushSender {
  PushSender({
    required this._push,
    this._gone,
    this.after = pushesAgainAfter,
    Timer Function(Duration after, void Function() then)? timer,
  }) : _timer = timer ?? Timer.new;

  final Future<Pushed> Function(
    int call,
    PushData data,
    PushWords? words, {
    SaidDay? day,
    Set<int> but,
  })
  _push;
  final Future<void> Function(int call, PushData data, List<int> reached)?
  _gone;

  /// How long after so many tries in a row that couldn't leave the first of
  /// those kept goes again.
  final Duration Function(int tries) after;
  final Timer Function(Duration after, void Function() then) _timer;

  /// Those that couldn't leave, by the number their push names its call by:
  /// how each goes again.
  final _kept = SplayTreeMap<int, Future<bool> Function()>();

  /// Runs out as the first of [_kept] goes again, after [_tries] in a row that
  /// couldn't leave.
  Timer? _later;
  var _tries = 0;

  /// Those asked whether they go again, one at a time.
  final _asking = Serial('pushes again');
  var _closed = false;

  /// Pushes [call], as [FcmSender.push] does; what came of it. Where it
  /// couldn't leave, it's kept: [again], asked as its turn comes, sends it by
  /// this once more, with what holds by then, and says whether it does: false
  /// lets go of it, as of one that waits for you no more.
  Future<Pushed> push(
    int call,
    PushData data,
    PushWords? words, {
    required Future<bool> Function() again,
    SaidDay? day,
    Set<int> but = const {},
  }) async {
    final pushed = await _push(call, data, words, day: day, but: but);
    if (_closed) return pushed;
    if (pushed.owed) {
      _kept[call] = again;
      _later ??= _timer(after(_tries++), () {
        _later = null;
        _sendNext();
      });
    } else {
      // The way is back: those that couldn't leave go now.
      _tries = 0;
      _sendNext();
    }
    return pushed;
  }

  /// Tells the devices [reached], those [call]'s push reached, that it's gone,
  /// as [FcmSender.gone] does.
  Future<void> gone(int call, PushData data, List<int> reached) async =>
      _gone?.call(call, data, reached);

  /// Has the first of those kept that still goes sent: the rest follow as it
  /// leaves ([push]).
  void _sendNext() {
    if (_kept.isEmpty) return;
    unawaited(
      _asking.run(() async {
        while (_kept.isNotEmpty && !_closed) {
          final again = _kept.remove(_kept.firstKey())!;
          if (await again()) return;
        }
      }),
    );
  }

  /// Once each whose turn came was asked, what waits for its time aside.
  Future<void> get settled async {
    while (true) {
      final asked = _asking.idle;
      await asked;
      if (identical(asked, _asking.idle)) return;
    }
  }

  /// Sends none again from here.
  void close() {
    _closed = true;
    _later?.cancel();
    _kept.clear();
  }
}
