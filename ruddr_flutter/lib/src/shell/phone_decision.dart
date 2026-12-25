import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../model/decision.dart';

/// The options of decision [id], of several choices, ticked on the phone's
/// screens, in the order you ticked them: kept while the app runs, as the
/// desktop keeps its picks, until an answer of them goes (decisions.md,
/// *The phone answers on the option's screen*). Null until you tick, as
/// the desktop's field until you pick: your answer that waits for Send
/// notes then shows as the ticks ([Decision.waitingPicks], L218).
final phoneTicksProvider =
    NotifierProvider.family<PhoneTicksNotifier, List<String>?, DecisionId>(
      PhoneTicksNotifier.new,
    );

class PhoneTicksNotifier extends Notifier<List<String>?> {
  PhoneTicksNotifier(this.id);

  final DecisionId id;

  @override
  List<String>? build() => null;

  /// Ticks [decision]'s [option], or unticks it, from what shows ticked:
  /// yours, else your answer that waits for Send notes.
  void tick(Decision decision, String option) {
    final ticks = state ?? decision.waitingPicks ?? const [];
    state = ticks.contains(option)
        ? [
            for (final each in ticks)
              if (each != option) each,
          ]
        : [...ticks, option];
  }

  /// Unticks them all, as an answer of them goes.
  void clear() => state = null;
}
