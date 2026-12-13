import 'package:serverpod/serverpod.dart';

import '../generated/protocol.dart';
import '../services.dart';

/// Pairing the apps that answer as you (S269; platform.md, *Answering as
/// you*): each gets its own token here, which every call in your voice
/// carries. Errors are [AgentException]s.
class PairingEndpoint extends Endpoint {
  /// Pairs the app on [platform] that calls: with [code], one a paired app
  /// made or the server pushed to it; with none, the first to claim while no
  /// app holds the open claim. Returns its token, this once, for it to keep
  /// in its own keychain and send with each call. One through the Wi-Fi
  /// listener is limited (S448; Pairing.claim), and is never the open
  /// claim, which the listener refuses.
  Future<String> claim(
    Session session,
    DevicePlatform platform,
    String? code,
  ) => RuddrServices.pairing.claim(
    platform,
    code: code,
    source: RuddrServices.wifi?.sourceOf(session),
  );

  /// A code that pairs another device once within 5 minutes, as `8Q3-M7T`,
  /// for a paired app to show, with what its QR carries besides the
  /// addresses (S448): when the code ends, the Wi-Fi listener's port and
  /// key, and the machine's name. Yours alone: only a paired app's call
  /// makes one.
  Future<PairingQr> code(Session session) => RuddrServices.ownerVoice.speak(
    session,
    RuddrServices.pairing.makeCode,
  );

  /// A paired app's Pair a phone panel, while it's open (S448; phone.md,
  /// On your own Wi-Fi): a code for its QR, as [code] gives one, then one
  /// in place of each that ends; once a phone claims the one shown,
  /// `paired` with what it runs on, and the stream ends. Cancelling it
  /// ends the code shown at once. Yours alone.
  ///
  /// Throws [AgentException] `unauthorized` for a call that carries no
  /// paired app's token.
  Stream<PhonePairingEvent> pairPhone(Session session) async* {
    await RuddrServices.ownerVoice.check(session);
    yield* RuddrServices.pairing.pairPhone();
  }

  /// Clears every pairing (`ruddr pairing reset`, in your own terminal):
  /// each app paired is refused in your voice, its streams closed, until it
  /// pairs again; the open claim is free, so your app claims it at once,
  /// and your phone is pushed a fresh code. Prints the line the command
  /// prints.
  Future<String> reset(Session session) async {
    final unpaired = await RuddrServices.pairing.reset(
      revoke: (app) async {
        await session.messages.authenticationRevoked(
          '$app',
          RevokedAuthenticationUser(),
        );
      },
    );
    return 'reset · $unpaired paired '
        '${unpaired == 1 ? 'app' : 'apps'} unpaired: your app pairs again '
        'as it connects, and your phone by a push';
  }

  /// Where the calling app stands with the pairing, then again each time
  /// that changes: a phone names [pushTarget], its FCM token.
  Stream<PairingState> watch(Session session, String? pushTarget) =>
      RuddrServices.pairing.watch(session, pushTarget: pushTarget);
}
