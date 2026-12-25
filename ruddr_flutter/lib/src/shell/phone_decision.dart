import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../model/decision.dart';
import 'trail.dart';

/// The decision on its own screen as a window opens, which `main` sets from
/// what started the app: as Reopen handed it over from the window it
/// replaced, in the phone's frame a narrow window takes (A255), or none.
final startPhoneDecisionProvider = Provider<DecisionId?>((ref) => null);

/// The decision the phone shows on its own screen (decisions-app.md, A39's
/// answers): from a row of Needs you or Not blocking on Home, over Home, or
/// from its card's Open decision, over its chat. Null while none shows, but
/// the one Reopen handed over ([startPhoneDecisionProvider]); Back closes
/// it.
final phoneDecisionProvider =
    NotifierProvider<PhoneDecisionNotifier, DecisionId?>(
      PhoneDecisionNotifier.new,
    );

class PhoneDecisionNotifier extends Notifier<DecisionId?> {
  @override
  DecisionId? build() => ref.read(startPhoneDecisionProvider);

  /// Shows decision [id], with none's history over it.
  void open(DecisionId id) => _show(id);

  void close() => _show(null);

  /// Shows decision [id], or none, the one it showed off the trail
  /// ([trailProvider]).
  void _show(DecisionId? id) {
    ref.read(phoneHistoryProvider.notifier).close();
    if (state case final left? when left != id) {
      ref.read(trailProvider.notifier).left((holder: ownScreen, id: left));
    }
    state = id;
  }
}

/// What the phone shows of a decision's history over its screen (design
/// page 23, The phone; A114): its history, from History in its ⋮, and the
/// [version] Show opened over that, read-only; null while none shows. Back
/// goes up one level at a time ([PhoneHistoryNotifier.up]).
typedef PhoneHistory = ({DecisionId id, int? version});

/// What shows of the decision's history over its screen as a window opens,
/// which `main` sets from what started the app: as Reopen handed it over
/// with the decision on its own screen ([startPhoneDecisionProvider];
/// A255), or none.
final startPhoneHistoryProvider = Provider<PhoneHistory?>((ref) => null);

final phoneHistoryProvider =
    NotifierProvider<PhoneHistoryNotifier, PhoneHistory?>(
      PhoneHistoryNotifier.new,
    );

class PhoneHistoryNotifier extends Notifier<PhoneHistory?> {
  @override
  PhoneHistory? build() => ref.read(startPhoneHistoryProvider);

  /// Shows decision [id]'s history.
  void open(DecisionId id) => state = (id: id, version: null);

  /// Shows [version] of the decision whose history shows, over it.
  void show(int version) {
    final shown = state;
    if (shown != null) state = (id: shown.id, version: version);
  }

  /// From a version to the history, and from the history to the decision.
  void up() {
    final shown = state;
    state = shown?.version == null ? null : (id: shown!.id, version: null);
  }

  void close() => state = null;
}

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
