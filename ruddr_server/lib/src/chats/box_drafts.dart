import '../generated/protocol.dart';
import '../serial.dart' show KeyedSerial;

/// The words left in a box, as the server keeps them from any device
/// ([ChatDraft]): a chat's (SPEC §6), and an issue's (S591; github.md, *An
/// issue, opened*). The last write wins, whichever device it came from. A
/// box's writes are stored one at a time, in the order they came, each
/// numbered one more than the last and dated by the server's clock, so a
/// device that hears an older one late drops it by its number; empty text
/// clears it, numbered as any write is.
final class BoxDrafts<K> {
  /// Its writes' waits count for the lock [name] ([KeyedSerial.name]).
  BoxDrafts(this._now, {required String name}) : _writes = KeyedSerial(name);

  final DateTime Function() _now;

  final KeyedSerial<K> _writes;

  /// [at] to the millisecond, in UTC, as the database keeps it: the same
  /// before a restart and after.
  static DateTime toMillis(DateTime at) => DateTime.fromMillisecondsSinceEpoch(
    at.millisecondsSinceEpoch,
    isUtc: true,
  );

  /// Writes box [key] once its writes before are stored: [last] reads the
  /// number of its last as it stands then, and [change] gives its text and
  /// what's staged beside it, from its time and its number; [store] keeps
  /// the draft, then tells of it. A write [last], [change] or [store]
  /// refuses changes nothing, and fails. Returns the draft stored.
  Future<ChatDraft> write(
    K key, {
    required int Function() last,
    required ({String text, List<StagedMessage>? staged}) Function(
      DateTime at,
      int version,
    )
    change,
    required Future<void> Function(ChatDraft draft) store,
  }) => _writes.run(key, () async {
    // The answer is what the database stores.
    final version = last() + 1;
    final at = toMillis(_now());
    final (:text, :staged) = change(at, version);
    final draft = ChatDraft(
      text: text,
      at: at,
      version: version,
      staged: [...?staged],
    );
    await store(draft);
    return draft;
  });

  /// Done once every write under way ended.
  Future<void> get idle => _writes.idle;
}
