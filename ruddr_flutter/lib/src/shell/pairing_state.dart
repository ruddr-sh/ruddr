import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../model/pairing.dart';
import '../model/phone_pairing.dart';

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
/// PC moved; true on the desktop.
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

/// What the feet say while another holds this app's claim (the pairing
/// page, 12): its words, and what to do.
const unpairedWords = "This app isn't paired";

/// [unpairedWords]' detail: the one thing it asks of you.
const unpairedDetail = 'in your own terminal, run ruddr pairing reset';
