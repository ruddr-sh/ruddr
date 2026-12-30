import 'package:serverpod/serverpod.dart';

import '../generated/protocol.dart';
import '../refusals.dart';
import '../services.dart';
import 'here_key.dart';
import 'pairing.dart' show Pairing;

/// Pairing the apps that answer as you (S269; platform.md, *Answering as
/// you*): each gets its own token here, which every call to the server
/// carries (S446). Its watch and a claim with a code take none, and from your
/// own account on this machine alone ([HereKey]) the open claim, a claim in
/// another's place and a reset take none either. Errors are [AgentException]s.
class PairingEndpoint extends Endpoint {
  /// Pairs the app on [platform] that calls: with [code], one a paired app
  /// made, as Pair a phone's QR carries; with none, the first on this
  /// machine to claim while no app holds the open claim. Returns its token,
  /// this once, for it to keep in its own keychain and send with each call.
  /// One through the Wi-Fi listener is limited (S448; Pairing.claim), and
  /// is never the open claim, which the listener refuses.
  ///
  /// Anywhere's keys go both ways with it (S477; anywhere.md, How the two
  /// meet): a phone names [endpointId], its own EndpointId, which its
  /// pairing keeps, and its [model] (S574), as it's listed by on your
  /// desktop; a desktop names neither. The answer names the server's
  /// EndpointId, which a phone checks against its QR's; none where the
  /// server holds no key. With them, where Anywhere's endpoint stands as
  /// the claim is made (S610; Pairing.anywhereAt): its home relay and its
  /// direct addresses, which a phone dials first from another network; none
  /// while it isn't bound.
  ///
  /// The app names a [secret] of its own, one for each claim, which it sends
  /// again each time it asks that claim again (A537): asked again before any
  /// call came with the token, its answer lost on the way, it's given a token
  /// again, the code it named spent or not.
  ///
  /// Throws [AgentException] `unauthorized` for a claim with no code from
  /// elsewhere, the tailnet's included, or from another account of this
  /// computer.
  Future<PairingToken> claimWithKeys(
    Session session,
    DevicePlatform platform,
    String? code, {
    String? endpointId,
    String? model,
    String? secret,
  }) async {
    if (code == null) {
      RuddrServices.hereKey.check(
        session,
        elsewhere: 'enter the code $yourPc shows',
      );
    }
    return _answer(
      await RuddrServices.pairing.claim(
        platform,
        code: code,
        source: RuddrServices.wifi?.sourceOf(session),
        deviceEndpointId: endpointId,
        model: model,
        secret: secret,
        revoke: (app) => _revoke(session, app),
      ),
    );
  }

  /// Pairs the desktop app on [platform] that calls in the place of the one
  /// that holds the open claim (A537; platform.md, *Answering as you*), as
  /// your click on Pair this app asks: the pairing from before ends, its app
  /// told so first, and every other app stays paired, your phones among
  /// them. Its [secret] is a claim's, as [claimWithKeys] takes one, by which
  /// an answer that's lost is asked for again. Returns its token, as
  /// [claimWithKeys] does.
  ///
  /// Throws [AgentException] `unauthorized` for one from elsewhere, the
  /// tailnet's included, or from another account of this computer, and for an
  /// app that isn't a desktop's.
  Future<PairingToken> claimInstead(
    Session session,
    DevicePlatform platform, {
    String? secret,
  }) async {
    const elsewhere =
        'an app is paired in another\'s place on its server\'s own '
        'computer alone';
    if (!Pairing.onDesktop(platform)) {
      throw AgentException(
        kind: AgentErrorKind.unauthorized,
        message: elsewhere,
      );
    }
    RuddrServices.hereKey.check(session, elsewhere: elsewhere);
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

  /// A paired app's Pair a phone panel, while it's open (S448; phone.md,
  /// On your own Wi-Fi): a code that pairs one device within 5 minutes, as
  /// `8Q3-M7T`, with what its QR carries besides the addresses: when the
  /// code ends, the Wi-Fi listener's port and key, the machine's name, and
  /// the server's EndpointId (S477); then one in place of each that ends;
  /// once a phone claims the one shown,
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
  /// tailnet's included, or from another account of this computer, that
  /// carries no paired app's token.
  Future<String> reset(Session session) async {
    if (Pairing.appOf(session) == null) {
      RuddrServices.hereKey.check(
        session,
        elsewhere:
            'only a terminal on $yourPc or a paired app can reset pairing',
      );
    }
    final unpaired = await RuddrServices.pairing.reset(
      revoke: (app) => _revoke(session, app),
    );
    return '$unpaired ${unpaired == 1 ? 'app' : 'apps'} unpaired. Your desktop '
        'app pairs again automatically. Pair your phone again with its QR '
        'code.';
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
  ///
  /// With [byKey], it claims by the key of its server's account (S956). One
  /// that doesn't, as from before the key, is never told that the open claim
  /// is free where the claim asks for the key: it would ask for it again and
  /// again. It's told that it can be paired by your click instead, whose
  /// refusal tells you to update it.
  Stream<PairingState> watch(
    Session session,
    String? pushTarget, {
    String? model,
    bool? byKey,
  }) => RuddrServices.pairing.watch(
    session,
    pushTarget: pushTarget,
    model: model,
    claims: (byKey ?? false) || RuddrServices.hereKey.isYours(session),
  );
}
