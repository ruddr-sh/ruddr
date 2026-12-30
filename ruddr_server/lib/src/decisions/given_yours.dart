/// How far an agent was given yours (S909).
library;

import 'dart:math' as math;

import 'package:ruddr_client/standing.dart';

/// How far a chat's agent was given yours on one thing that keeps a thread:
/// your notes, answers and writes on a decision or a page, or your questions
/// on a block of its state (S909). Each is known by the number of its entry,
/// as 3 for n3 or q3, and they go in by that order.
///
/// Its row keeps the mark, `watchedUpTo` on a decision and a page and
/// `typedUpTo` on a block; this says what the mark means, and when it moves:
/// forward as yours go in ([movedBy]), and back only for an Undo ([backTo]).
final class GivenYours {
  GivenYours({required this.latest, required this.given, this._sent});

  /// The latest of yours, 0 for none.
  final int latest;

  /// The latest its agent was given, 0 for none.
  final int given;

  /// The latest you sent, where yours go together and each after it waits
  /// for your Send (S81); null where each goes at once. Asked for only once
  /// one of yours is new, as a question's page is looked up for it.
  late final int? sent = _sent?.call();

  final int? Function()? _sent;

  /// Whether the one of yours numbered [number] waits to be sent
  /// ([waitsToBeSent], the rule the app has too).
  bool waits(int number) => waitsToBeSent(
    number,
    together: sent != null,
    sentUpTo: sent ?? 0,
    watchedUpTo: given,
  );

  /// Whether its agent wasn't given the one of yours numbered [number],
  /// whether or not that waits to be sent.
  bool isNew(int number) => number > given;

  /// Whether its agent is owed the one of yours numbered [number] now: it
  /// wasn't given it, and it doesn't wait to be sent.
  bool owes(int number) => isNew(number) && !waits(number);

  /// Whether its agent is owed any of yours now.
  bool get owesAny => isNew(latest) && owes(math.min(latest, sent ?? latest));

  /// The mark once yours numbered [wentIn] went in: the latest of them; null
  /// where that moves it no further, as it never goes back by this.
  int? movedBy(Iterable<int> wentIn) {
    final last = wentIn.fold(given, math.max);
    return last > given ? last : null;
  }

  /// The mark as an Undo puts it back to where it stood [before] yours went
  /// in, so that they're owed again; null where it stands no further, or
  /// nothing says where it stood.
  int? backTo(int? before) => before != null && before < given ? before : null;
}
