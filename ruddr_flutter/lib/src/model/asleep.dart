import 'package:flutter/foundation.dart';

/// A computer's own word that it goes to sleep (S892; loading.md, *Your
/// computer asleep*), told in its machine's stream, or by a push that carries
/// no words, which the phone keeps.
@immutable
final class ComputerAsleep {
  const ComputerAsleep({required this.since, this.name, this.pc});

  /// When it said so, by its server's clock.
  final DateTime since;

  /// What a phone calls it; null in its stream, where the phone knows its name.
  final String? name;

  /// Its server's EndpointId, which tells it from another computer the phone
  /// was paired with; null in its stream, which is that computer's own.
  final String? pc;

  /// The word the push that carries [data] brings; null for any other push.
  static ComputerAsleep? ofPush(Map<String, Object?> data) =>
      data['type'] == 'asleep' ? _of(data) : null;

  /// What [json] gave, read back; null for anything else.
  static ComputerAsleep? fromJson(Object? json) => switch (json) {
    final Map<String, Object?> kept => _of(kept),
    _ => null,
  };

  static ComputerAsleep? _of(Map<String, Object?> data) =>
      switch (int.tryParse('${data['at']}')) {
        final at? => ComputerAsleep(
          since: DateTime.fromMillisecondsSinceEpoch(at),
          name: _named(data['name']),
          pc: _named(data['pc']),
        ),
        null => null,
      };

  static String? _named(Object? value) =>
      value is String && value.isNotEmpty ? value : null;

  /// It as the phone keeps it, as its push has it.
  Map<String, Object?> get json => {
    'at': '${since.millisecondsSinceEpoch}',
    'name': ?name,
    'pc': ?pc,
  };

  /// Whether it's the word of the computer whose server's EndpointId is
  /// [endpointId], as far as both say theirs.
  bool isOf(String? endpointId) =>
      pc == null || endpointId == null || pc == endpointId;

  /// Whether it takes the place of [kept], the word held till now: said after
  /// it, or by another computer, whose clock is its own.
  bool follows(ComputerAsleep kept) =>
      !isOf(kept.pc) || since.isAfter(kept.since);

  @override
  bool operator ==(Object other) =>
      other is ComputerAsleep &&
      other.since == since &&
      other.name == name &&
      other.pc == pc;

  @override
  int get hashCode => Object.hash(since, name, pc);
}
