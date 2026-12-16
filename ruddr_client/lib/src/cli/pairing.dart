import 'arguments.dart';
import 'command.dart';

/// `ruddr pairing reset` (S269; platform.md, *Answering as you*): yours, in
/// your own terminal, when another took this server's first pairing before
/// your app did. It clears every pairing, and your apps pair again: the
/// desktop's as it connects, your phone's by Pair a phone's QR. It calls
/// without RUDDR_TOKEN, which the server takes from this machine alone
/// (S446).
final class PairingCommand extends RuddrFamily {
  PairingCommand(super.context) {
    action(
      'reset',
      const ArgumentShape(),
      (client, token, args) => client.pairing.reset(),
      tokenless: true,
    );
  }

  @override
  String get name => 'pairing';
}
