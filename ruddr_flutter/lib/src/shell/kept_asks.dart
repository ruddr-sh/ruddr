import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart' show Refused;
import '../backend/keyed_reads.dart';

/// What you asked of each thing, by its key [K], kept from your ask until
/// the server answers, so that what you asked shows at once (motion.md:
/// motion never delays an action): of a chat's agent, a pause or a resume
/// (KeptPauses), a model or an effort (KeptPicks); of a subscription, its
/// plan (KeptPlans), until the reading after the answer ([answered]). From
/// then on, what the server tells says the rest. An earlier ask's answer
/// leaves a later one, and a refusal is reported, and said where [refused]
/// says it.
abstract class KeptAsks<K, T> extends Notifier<Map<K, T>> {
  /// The latest ask of each key's on its way (SPEC §12.5): only its answer
  /// takes back what it keeps.
  final _asks = KeyedReads<K>();

  /// The last ask of each key's sent in turn, which the next one waits for.
  final _turns = <K, Future<void>>{};

  @override
  Map<K, T> build() {
    _asks.dropAll();
    _turns.clear();
    return {};
  }

  /// Keeps [value] for [key] while [call], the ask, is on its way;
  /// [doing] says in a refusal's report what it was asking.
  ///
  /// [inTurn] sends [key]'s asks one at a time, in the order you made them,
  /// as a setting that the last one sent wins on the server needs: an ask
  /// waits until the one before it is answered, and one a newer ask took
  /// the place of while it waited is never sent.
  @protected
  void ask(
    K key,
    T value,
    Future<void> Function() call, {
    required String doing,
    bool inTurn = false,
  }) {
    final ask = _asks.begin(key);
    state = {...state, key: value};
    // Whether this ask's answer is the one that says what [key] keeps.
    bool lands() {
      if (!ref.mounted || !ask.lands) return false;
      ask.end();
      return true;
    }

    Future<void> asked() => call().then(
      (_) {
        if (lands()) answered(key);
      },
      // A refusal changed nothing on the server, which tells nothing new.
      onError: (Object error, StackTrace stack) {
        if (lands()) drop(key);
        if (error is Refused) refused(key, error);
        FlutterError.reportError(
          FlutterErrorDetails(
            exception: error,
            stack: stack,
            library: 'ruddr',
            context: ErrorDescription(doing),
          ),
        );
      },
    );
    if (!inTurn) {
      unawaited(asked());
      return;
    }
    final before = _turns[key] ?? Future<void>.value();
    late final Future<void> turn;
    turn = _turns[key] = before.then((_) async {
      if (ref.mounted && ask.lands) await asked();
      if (identical(_turns[key], turn)) _turns.remove(key);
    });
  }

  /// What the server's answer to [key]'s latest ask does with what it
  /// keeps: lets it go, as what the server tells, which came with the
  /// answer, says the rest. One whose server tells later than it answers
  /// keeps it until that comes, and then [drop]s it, as [KeptPlans] does.
  @protected
  void answered(K key) => drop(key);

  /// What the server's [refusal] of [key]'s ask shows, besides its report:
  /// nothing, unless a kind of ask says it on screen, as [KeptPauses] does.
  @protected
  void refused(K key, Refused refusal) {}

  /// Lets go of what [key] keeps, so that what the server tells shows.
  @protected
  void drop(K key) {
    if (!state.containsKey(key)) return;
    state = {
      for (final MapEntry(key: each, :value) in state.entries)
        if (each != key) each: value,
    };
  }
}
