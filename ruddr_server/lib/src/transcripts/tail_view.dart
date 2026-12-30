import 'dart:async';

import '../generated/protocol.dart';
import 'chat_tail.dart';

/// A device's view of a chat's one live tail, its rail's (S520; AGENTS.md,
/// Code: one thread, never a second; TranscriptService.tailOf): what that
/// tail tells from where it stood as the view was made, and its queue and
/// the calls it holds running as it holds them now. Closing it lets go of
/// the view alone: the tail goes on. Its events end as the tail closes.
final class TailView {
  TailView(this._tail, {required this.onClose});

  final ChatTail _tail;

  /// Runs as it's let go ([close]).
  final void Function(TailView view) onClose;
  final _events = StreamController<TailEvent>(sync: true);
  var _closed = false;

  /// What the tail tells from where it stood as the view was made, in
  /// order. Single-subscription: what it tells before its listener comes
  /// waits for it.
  Stream<TailEvent> get events => _events.stream;

  /// Your messages queued now, oldest first, as the tail holds them.
  List<ChatItem> get queued => _tail.queued;

  /// The agent's own queue now, oldest first, as the tail holds it: yours,
  /// another agent's and its notices alike.
  List<QueuedMessage> get queuedMessages => _tail.queuedMessages;

  /// Has each of your queued messages that [stays] tells stay shown as Up takes
  /// it out ([ChatTail.staysShown]).
  void staysShown(bool Function(QueuedMessage message) stays) =>
      _tail.staysShown(stays);

  /// Ends [staysShown] ([ChatTail.staysNoMore]).
  void staysNoMore({Set<String> held = const {}}) =>
      _tail.staysNoMore(held: held);

  /// The calls its transcript runs now, as the tail read them (S279).
  List<ChatItem> get running => _tail.running;

  /// Whether nobody asked anything of its agent in the turn it's in, or the
  /// one cut short last (S782; [ChatTail.unasked]).
  bool get unasked => _tail.unasked;

  /// Takes [event], which the tail told.
  void tell(TailEvent event) {
    if (!_closed) _events.add(event);
  }

  /// Ends its events, as the tail closed.
  void end() {
    if (_closed) return;
    _closed = true;
    unawaited(_ended());
  }

  /// Lets go of the view; the tail goes on.
  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    onClose(this);
    await _ended();
  }

  /// Ends the events: waited for only once heard, as a stream no one
  /// listened to never delivers its end.
  Future<void> _ended() async {
    final heard = _events.hasListener;
    final ended = _events.close();
    if (heard) await ended;
  }
}
