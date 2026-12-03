import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../model/pairing.dart';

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

/// What the feet say while another holds this app's claim (the pairing
/// page, 12): its words, and what to do.
const unpairedWords = "This app isn't paired";

/// [unpairedWords]' detail: the one thing it asks of you.
const unpairedDetail = 'in your own terminal, run ruddr pairing reset';
