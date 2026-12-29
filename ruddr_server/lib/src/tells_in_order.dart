import 'dart:async';
import 'dart:collection';

/// What tells its listeners at once, one event after another (S860): each
/// event [add] takes goes to every listener before [add] returns, as a
/// broadcast [StreamController] of `sync: true` does. One added while another
/// is told, by a listener or by anything it calls, waits for that one, then
/// goes to every listener right after it, in the order they were added,
/// before the first [add] returns.
///
/// Such a controller alone throws there, in the listener that added, which
/// nothing catches: it took the server down. So it's this one's alone, and a
/// service that tells others at once tells them by this.
final class TellsInOrder<T> {
  TellsInOrder({
    void Function()? onListen,
    FutureOr<void> Function()? onCancel,
  }) : _told = StreamController<T>.broadcast(
         sync: true,
         onListen: onListen,
         onCancel: onCancel,
       );

  final StreamController<T> _told;

  /// What was added while another is told, the first one added first.
  final _waiting = Queue<T>();
  var _isTelling = false;
  var _isClosed = false;

  /// What it tells, from when each listens: one that begins to as an event is
  /// told hears those that wait behind it.
  Stream<T> get stream => _told.stream;

  /// Whether anything listens.
  bool get hasListener => _told.hasListener;

  /// Whether it takes no more, [close]d.
  bool get isClosed => _isClosed;

  /// Tells [event], after those that wait. Throws once it's [close]d.
  void add(T event) {
    if (_isClosed) {
      throw StateError('Cannot add new events after calling close');
    }
    if (_isTelling) {
      _waiting.add(event);
      return;
    }
    _isTelling = true;
    try {
      _told.add(event);
      while (_waiting.isNotEmpty) {
        _told.add(_waiting.removeFirst());
      }
    } finally {
      _isTelling = false;
    }
    if (_isClosed) unawaited(_told.close());
  }

  /// Takes no more, and ends its listeners' streams once what waits is told.
  /// Done as each listener has heard that.
  Future<void> close() {
    _isClosed = true;
    return _isTelling ? _told.done : _told.close();
  }
}
