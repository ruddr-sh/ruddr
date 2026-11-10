import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../model/decision.dart';

/// The decision the phone shows on its own screen (decisions-app.md, A39's
/// answers): from a row of Needs you or Not blocking on Home, over Home, or
/// from its card's Open decision, over its chat. Null while none shows;
/// Back closes it.
final phoneDecisionProvider =
    NotifierProvider<PhoneDecisionNotifier, DecisionId?>(
      PhoneDecisionNotifier.new,
    );

class PhoneDecisionNotifier extends Notifier<DecisionId?> {
  @override
  DecisionId? build() => null;

  void open(DecisionId id) => state = id;

  void close() => state = null;
}

/// The options of decision [id], of several choices, ticked on the phone's
/// screens, in the order you ticked them: kept while the app runs, as the
/// desktop keeps its picks, until an answer of them goes (decisions.md,
/// *The phone chooses on the option's screen*).
final phoneTicksProvider =
    NotifierProvider.family<PhoneTicksNotifier, List<String>, DecisionId>(
      PhoneTicksNotifier.new,
    );

class PhoneTicksNotifier extends Notifier<List<String>> {
  PhoneTicksNotifier(this.id);

  final DecisionId id;

  @override
  List<String> build() => const [];

  /// Ticks [option], or unticks it.
  void tick(String option) => state = state.contains(option)
      ? [
          for (final each in state)
            if (each != option) each,
        ]
      : [...state, option];

  /// Unticks them all, as an answer of them goes.
  void clear() => state = const [];
}
