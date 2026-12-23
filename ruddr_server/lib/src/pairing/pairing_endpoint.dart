import 'package:serverpod/serverpod.dart';

import '../generated/protocol.dart';
import '../loopback.dart' show fromThisMachine;
import '../services.dart';
import 'pairing.dart' show Pairing;

/// Pairing the apps that answer as you (S269; platform.md, *Answering as
/// you*): each gets its own token here, which every call to the server
/// carries (S446). Its watch and a claim with a code take none, and from
/// this machine alone ([fromThisMachine]) the open claim and a reset take
/// none either. Errors are [AgentException]s.
class PairingEndpoint extends Endpoint {
  /// Pairs the app on [platform] that calls: with [code], one a paired app
  /// made, as Pair a phone's QR carries; with none, the first on this
  /// machine to claim while no app holds the open claim. Returns its token,
  /// this once, for it to keep in its own keychain and send with each call.
  /// One through the Wi-Fi listener is limited (S448; Pairing.claim), and
  /// is never the open claim, which the listener refuses.
  ///
  /// Throws [AgentException] `unauthorized` for a claim with no code from
  /// elsewhere, the tailnet's included.
  Future<String> claim(
    Session session,
    DevicePlatform platform,
    String? code,
  ) => _claim(session, platform, code);

  /// Pairs the app on [platform] that calls as [claim] does, with
  /// Anywhere's keys both ways (S477; anywhere.md, How the two meet): a
  /// phone names [endpointId], its own EndpointId, which its pairing
  /// keeps; a desktop names none. Returns its token, as [claim] does, and
  /// the server's EndpointId, which a phone checks against its QR's; none
  /// where the server holds no key. With them, where Anywhere's endpoint
  /// stands as the claim is made (S610; Pairing.anywhereAt): its home relay
  /// and its direct addresses, which a phone dials first from another
  /// network; none while it isn't bound. [claim] stays as it was, for an
  /// app from before, which reads its answer as the token alone.
  ///
  /// Throws [AgentException] `unauthorized` for a claim with no code from
  /// elsewhere, the tailnet's included.
  Future<PairingToken> claimWithKeys(
    Session session,
    DevicePlatform platform,
    String? code, {
    String? endpointId,
  }) async {
    final pairing = RuddrServices.pairing;
    final token = await _claim(
      session,
      platform,
      code,
      endpointId: endpointId,
    );
    final at = pairing.anywhereAt?.call();
    return PairingToken(
      token: token,
      endpointId: pairing.endpointId,
      homeRelay: at?.homeRelay,
      directs: at?.directs,
    );
  }

  /// [claim]'s and [claimWithKeys]': the token of the app on [platform]
  /// that calls, paired with [code], or with the open claim, and keeping
  /// [endpointId], the phone's.
  Future<String> _claim(
    Session session,
    DevicePlatform platform,
    String? code, {
    String? endpointId,
  }) async {
    if (code == null && !fromThisMachine(session)) {
      throw AgentException(
        kind: AgentErrorKind.unauthorized,
        message:
            'an app pairs with no code on this machine alone: pair with the '
            'code a paired app shows',
      );
    }
    return RuddrServices.pairing.claim(
      platform,
      code: code,
      source: RuddrServices.wifi?.sourceOf(session),
      deviceEndpointId: endpointId,
    );
  }

  /// A code that pairs another device once within 5 minutes, as `8Q3-M7T`,
  /// for a paired app to show, with what its QR carries besides the
  /// addresses (S448): when the code ends, the Wi-Fi listener's port and
  /// key, the machine's name, and the server's EndpointId (S477). Yours
  /// alone: only a paired app's call makes one.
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
  /// and your phone pairs again by Pair a phone's QR. Prints the line the
  /// command prints.
  ///
  /// Throws [AgentException] `unauthorized` for one from elsewhere, the
  /// tailnet's included, that carries no paired app's token.
  Future<String> reset(Session session) async {
    if (!fromThisMachine(session) && Pairing.appOf(session) == null) {
      throw AgentException(
        kind: AgentErrorKind.unauthorized,
        message:
            'a reset is yours, from this machine\'s terminal or a paired app',
      );
    }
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
        'as it connects, and your phone by Pair a phone\'s QR';
  }

  /// Where the calling app stands with the pairing, then again each time
  /// that changes: a phone names [pushTarget], its FCM token.
  Stream<PairingState> watch(Session session, String? pushTarget) =>
      RuddrServices.pairing.watch(session, pushTarget: pushTarget);
}
