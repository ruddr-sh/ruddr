import 'package:serverpod/serverpod.dart';

import '../generated/protocol.dart';
import '../loopback.dart' show fromThisMachine;
import '../services.dart';
import 'pairing.dart' show Pairing;

/// Pairing the apps that answer as you (S269; platform.md, *Answering as
/// you*): each gets its own token here, which every call to the server
/// carries (S446). Its watch and a claim with a code take none, and from
/// this machine alone ([fromThisMachine]) the open claim, a claim in
/// another's place and a reset take none either. Errors are [AgentException]s.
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
  /// keeps, and its [model] (S574), as it's listed by on your desktop; a
  /// desktop names neither. Returns its token, as [claim] does, and
  /// the server's EndpointId, which a phone checks against its QR's; none
  /// where the server holds no key. With them, where Anywhere's endpoint
  /// stands as the claim is made (S610; Pairing.anywhereAt): its home relay
  /// and its direct addresses, which a phone dials first from another
  /// network; none while it isn't bound. [claim] stays as it was, for an
  /// app from before, which reads its answer as the token alone.
  ///
  /// The app names a [secret] of its own, one for each claim, which it sends
  /// again each time it asks that claim again (A537): asked again before any
  /// call came with the token, its answer lost on the way, it's given a token
  /// again, the code it named spent or not.
  ///
  /// Throws [AgentException] `unauthorized` for a claim with no code from
  /// elsewhere, the tailnet's included.
  Future<PairingToken> claimWithKeys(
    Session session,
    DevicePlatform platform,
    String? code, {
    String? endpointId,
    String? model,
    String? secret,
  }) async => _answer(
    await _claim(
      session,
      platform,
      code,
      endpointId: endpointId,
      model: model,
      secret: secret,
    ),
  );

  /// Pairs the desktop app on [platform] that calls in the place of the one
  /// that holds the open claim (A537; platform.md, *Answering as you*), as
  /// your click on Pair this app asks: the pairing from before ends, its app
  /// told so first, and every other app stays paired, your phones among
  /// them. Its [secret] is a claim's, as [claimWithKeys] takes one, by which
  /// an answer that's lost is asked for again. Returns its token, as
  /// [claimWithKeys] does.
  ///
  /// Throws [AgentException] `unauthorized` for one from elsewhere, the
  /// tailnet's included, and for an app that isn't a desktop's.
  Future<PairingToken> claimInstead(
    Session session,
    DevicePlatform platform, {
    String? secret,
  }) async {
    if (!fromThisMachine(session) || !Pairing.onDesktop(platform)) {
      throw AgentException(
        kind: AgentErrorKind.unauthorized,
        message:
            'an app is paired in another\'s place on its server\'s own '
            'computer alone',
      );
    }
    return _answer(
      await RuddrServices.pairing.claim(
        platform,
        secret: secret,
        instead: true,
        revoke: (app) => _revoke(session, app),
      ),
    );
  }

  /// What a claim that pairs the app with [token] answers.
  static PairingToken _answer(String token) {
    final pairing = RuddrServices.pairing;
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
  /// [endpointId], the phone's, its [model], and its claim's [secret].
  Future<String> _claim(
    Session session,
    DevicePlatform platform,
    String? code, {
    String? endpointId,
    String? model,
    String? secret,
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
      model: model,
      secret: secret,
      revoke: (app) => _revoke(session, app),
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
  /// ends the code shown at once, and so does the end of the app's own
  /// pairing. Yours alone.
  ///
  /// Throws [AgentException] `unauthorized` for a call that carries no
  /// paired app's token.
  Stream<PhonePairingEvent> pairPhone(Session session) async* {
    await RuddrServices.ownerVoice.check(session);
    final pairing = RuddrServices.pairing;
    yield* pairing.whilePaired(session, pairing.pairPhone);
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
      revoke: (app) => _revoke(session, app),
    );
    return 'reset · $unpaired paired '
        '${unpaired == 1 ? 'app' : 'apps'} unpaired: your app pairs again '
        'as it connects, and your phone by Pair a phone\'s QR';
  }

  /// Every phone paired (S574; phone.md, On your own Wi-Fi), for Pair a
  /// phone's panel on your desktop: with its model and whether it's here
  /// now, or when it last was, then again as that changes, until the app
  /// itself is unpaired, as by a reset.
  ///
  /// Throws [AgentException] `unauthorized` for any but your desktop's app,
  /// a paired phone's among them.
  Stream<PairedPhonesEvent> phones(Session session) async* {
    await _checkDesktop(session);
    final pairing = RuddrServices.pairing;
    yield* pairing.whilePaired(session, pairing.phones);
  }

  /// Unpairs the phone [phones] lists as [phone] (S574; unpair/p1 B): it's
  /// refused in your voice, its streams closed, until it pairs again; every
  /// other app stays paired. One gone already changes nothing.
  ///
  /// Throws [AgentException] `unauthorized` for any but your desktop's app,
  /// a paired phone's among them.
  Future<void> unpair(Session session, int phone) async {
    await _checkDesktop(session);
    await RuddrServices.pairing.unpair(
      phone,
      revoke: (app) => _revoke(session, app),
    );
  }

  /// Unpairs the app that calls, itself alone (S574), as a phone's Unpair…
  /// does: as [unpair] does a phone.
  ///
  /// Throws [AgentException] `unauthorized` for a call that carries no
  /// paired app's token.
  Future<void> leave(Session session) async {
    await RuddrServices.ownerVoice.check(session);
    if (Pairing.appOf(session) case final app?) {
      await RuddrServices.pairing.leave(
        app,
        revoke: (app) => _revoke(session, app),
      );
    }
  }

  Future<void> _checkDesktop(Session session) async {
    await RuddrServices.ownerVoice.check(session);
    await RuddrServices.pairing.checkDesktop(session);
  }

  /// Closes the streams [app], unpaired, holds open.
  static Future<void> _revoke(Session session, int app) => session.messages
      .authenticationRevoked('$app', RevokedAuthenticationUser());

  /// Where the calling app stands with the pairing, then again each time
  /// that changes: a phone names [pushTarget], its FCM token, and its
  /// [model] (S574). A paired app is here now while it holds this open.
  Stream<PairingState> watch(
    Session session,
    String? pushTarget, {
    String? model,
  }) => RuddrServices.pairing.watch(
    session,
    pushTarget: pushTarget,
    model: model,
  );
}
