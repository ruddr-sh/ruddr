import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../model/pairing.dart';
import '../model/phone_pairing.dart';
import 'on_its_way.dart' show failureWords;

/// Where this app stands with its server's pairing (S269; platform.md,
/// *Answering as you*), as its backend tells it: the feet say when another
/// holds its claim, and the phone's when its code is on its way.
final appPairingProvider = NotifierProvider<AppPairingState, AppPairing>(
  AppPairingState.new,
);

class AppPairingState extends Notifier<AppPairing> {
  @override
  AppPairing build() {
    final pairing = ref.watch(backendProvider).pairing;
    void heard() => state = pairing.value;
    pairing.addListener(heard);
    ref.onDispose(() => pairing.removeListener(heard));
    return pairing.value;
  }
}

/// Whether another app holds this one's pairing, or its keyring's question
/// stands before it (A542), so that nothing is read here: a list then
/// stands blank, saying neither that it's on its way nor that there's
/// nothing in it, until this app is paired (A537).
final readsNothingProvider = Provider<bool>(
  (ref) => switch (ref.watch(appPairingProvider)) {
    AppPairing.locked || AppPairing.held || AppPairing.heldHere => true,
    _ => false,
  },
);

/// The PC the phone pairs with on the Wi-Fi, as its backend keeps it
/// (A315): its ways in, its key and the name it calls it; none on the
/// desktop, or on a phone that keeps none.
final pairedPcProvider = NotifierProvider<PairedPcState, PairedPc?>(
  PairedPcState.new,
);

class PairedPcState extends Notifier<PairedPc?> {
  @override
  PairedPc? build() {
    final kept = ref.watch(backendProvider).pairedPc;
    void heard() => state = kept.value;
    kept.addListener(heard);
    ref.onDispose(() => kept.removeListener(heard));
    return kept.value;
  }
}

/// Whether one of the phone's ways in to its PC answered at its last look,
/// as its backend says (A315): false once a look found none, as when the
/// PC moved; true on the desktop, and while the phone has no network to
/// look on (L673).
final pcAnswersProvider = NotifierProvider<PcAnswers, bool>(PcAnswers.new);

class PcAnswers extends Notifier<bool> {
  @override
  bool build() {
    final answers = ref.watch(backendProvider).pcAnswers;
    void heard() => state = answers.value;
    answers.addListener(heard);
    ref.onDispose(() => answers.removeListener(heard));
    return answers.value;
  }
}

/// What a window says in the chat's place while its keyring's question stands
/// ([AppPairing.locked]; A542): what it waits for, and who asks.
const lockedWords = 'Your keyring is locked';

/// [lockedWords]' line under them.
const lockedDetail = 'Your PC asks for its password.';

/// What the feet say while another holds this app's claim (the pairing
/// page, 12): its words, and what to do.
const unpairedWords = "This app isn't paired";

/// [unpairedWords]' detail, where a click can't pair this app: the one thing
/// it asks of you.
const unpairedDetail = 'in your own terminal, run ruddr pairing reset';

/// Pairing this app in the place of the one that holds its computer's
/// pairing ([AppPairing.heldHere]; A537), by Pair this app on a first
/// start's stop or at the window's foot: null until you press it, then where
/// that press stands.
final pairHereProvider = NotifierProvider<PairHere, PairingHere?>(PairHere.new);

/// Where a press of Pair this app stands: under way, or [refused], in the
/// server's words.
typedef PairingHere = ({String? refused});

class PairHere extends Notifier<PairingHere?> {
  /// The button's words.
  static const label = 'Pair this app';

  @override
  PairingHere? build() {
    // Paired, or held by another again since: that press is over.
    ref.watch(appPairingProvider);
    return null;
  }

  /// Pairs this app, once at a time.
  Future<void> pair() async {
    if (state case (refused: null)) return;
    const PairingHere asked = (refused: null);
    state = asked;
    PairingHere? ended;
    try {
      await ref.read(backendProvider).pairThisApp();
    } on Object catch (error, stack) {
      ended = (refused: failureWords(error, stack, 'while pairing this app'));
    }
    if (ref.mounted && state == asked) state = ended;
  }
}
