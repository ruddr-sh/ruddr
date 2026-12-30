import 'dart:async';
import 'dart:math';

import 'package:serverpod/serverpod.dart'
    show
        AuthenticationInfo,
        Expression,
        Scope,
        Session,
        Transaction,
        WhereExpressionBuilder;

import '../agents/agent_service.dart' show WithSession;
import '../generated/protocol.dart';
import '../loopback.dart' show fromThisMachine;
import '../refusals.dart';
import '../serial.dart';
import '../server_clock.dart';
import '../sleeps.dart';
import '../team/tokens.dart' show newTokenSecret, tokenHashOf;
import '../tells_in_order.dart';

/// Answering as you takes the app's own token, given at pairing (S269;
/// platform.md, *Answering as you*; pairing/p1 A): the one key a call in
/// your voice carries, which no agent is ever given. The server keeps only
/// each token's SHA-256 ([PairedDevice]), and each code's ([PairingCode]).
///
/// - **The open claim:** the first app to claim with no code while none
///   holds the open claim is paired, with nothing to type: the desktop app
///   you run, at its first connection after the update, or after a
///   [reset]. Only an app of the account Ruddr runs in, on this machine,
///   takes it (S446, S956): its endpoint refuses one from elsewhere, the
///   tailnet's included, and one with no key of that account's (HereKey).
/// - **In another's place** (A537), an app on this machine is paired by your
///   click on Pair this app where another holds the open claim, as after
///   Ruddr is put in again there: the pairing from before ends, and every
///   other stays.
/// - **A claim asked again pairs once** (A537): the app names a secret with
///   it, whose hash its pairing keeps until the first call that carries its
///   token. Until then the same secret is given a token again, the one
///   before it taken no more, so an answer lost on its way strands no app.
///   From that call on, and for an app that names none, it's held.
/// - **Another device, a phone too,** claims with a code a paired app made
///   ([pairPhone]), good for [codeLife], with what its QR carries
///   ([PairingQr]): the Wi-Fi listener's port and key ([wifi]), the
///   machine's name ([machineName]) and the server's EndpointId
///   ([endpointId]; S477), and a pairing ticket ruddr.sh took ([ticket];
///   S480). No code is pushed (S449): a push is sealed to a paired phone's
///   key alone. One the server pushed before still pairs its phone.
/// - **Claims through the Wi-Fi listener are limited** (S448; SPEC §15):
///   each wrong one counts against every code a paired app made that
///   pairs still, which pairs no more at its [wrongTriesPerCode]th, and
///   against its source, the address the listener sees, which is held off
///   [heldOff] at its [wrongTriesPerSource]th.
/// - **Anywhere admits** (S479; [admitsOnAnywhere]) a phone whose claim
///   named its EndpointId, and any while a code a paired app made pairs.
/// - **Your network is let in** (S573; [network]), where the server
///   answers it itself, outside WSL, only while a phone is paired or a Pair
///   a phone panel is open.
/// - **A reset** (`ruddr pairing reset`, yours, in your own terminal)
///   clears every pairing and code, so the open claim is free again: your
///   app claims it at once.
/// - **Unpair ends one app** ([unpair]; S574; unpair/p1 B): a phone, from
///   the list of them ([phones]) your desktop's app alone reads, or the app
///   that asks, itself. What a reset does for every app, it does for that
///   one, by the same piece ([_endPairings]).
/// - **One phone, one pairing** (S574): a phone that pairs again, naming the
///   EndpointId it paired with before, ends its pairing from before; its
///   pushes go on with its new one.
/// - **An app hears it's unpaired first** (S667; [_tellUnpaired]), before
///   anything it holds is ended for it.
///
/// Claims, codes, unpairs and resets change it one at a time, and its
/// watchers ([watch]) are told after each claim, unpair and reset, as is
/// [pairingsMoved].
final class Pairing {
  Pairing({
    required this.withSession,
    Random? random,
    DateTime Function()? now,
    void Function(String message)? log,
  }) : _random = random ?? Random.secure(),
       _now = now ?? serverNow,
       _log = log ?? ((_) {});

  /// The scope a paired app's calls carry: what [OwnerVoice] takes.
  static const owner = Scope('owner');

  /// How long a code a paired app made pairs.
  static const codeLife = Duration(minutes: 5);

  /// The wrong claims through the Wi-Fi listener a code a paired app made
  /// takes, the last of which ends it (S448).
  static const wrongTriesPerCode = 5;

  /// The wrong claims through the Wi-Fi listener a source makes before
  /// it's held off (S448).
  static const wrongTriesPerSource = 10;

  /// How long a source is held off after its [wrongTriesPerSource]th wrong
  /// claim: each claim it makes is refused untried.
  static const heldOff = Duration(minutes: 1);

  /// The letters a code is drawn from: none that reads as another (0 and
  /// O, 1, I and L), as you type the one a paired app shows.
  static const codeLetters = '23456789ABCDEFGHJKMNPQRSTUVWXYZ';

  final WithSession withSession;

  /// The Wi-Fi listener's port and its certificate's key (S448;
  /// WifiListener), once it listens: what a code's QR carries. Null while
  /// none does.
  ({int port, String key})? wifi;

  /// Why no phone pairs with this server on your network, as Pair a phone tells
  /// you (A634), where a restart alone doesn't mend it: its Wi-Fi listener needs
  /// what your PC hasn't got (pairingNeedsOpenssl). Null for none.
  String? noWifi;

  /// The machine's name as a phone calls it (Machine.name), for a code's
  /// QR.
  String Function() machineName = () => 'Ruddr';

  /// This server's EndpointId (S477; EndpointKey.id), once its key is
  /// read: what a code's QR names, and a claim's answer. Null while it
  /// holds none.
  String? endpointId;

  /// Where Anywhere's endpoint stands now (S610;
  /// AnywhereEndpoint.standsAt), as a claim's answer names it: its home
  /// relay and its direct addresses, none while it isn't bound. None where
  /// Anywhere doesn't run.
  ({String? homeRelay, List<String> directs})? Function()? anywhereAt;

  /// Makes a pairing ticket for a code's QR and sends it to ruddr.sh
  /// (S480; CloudAccount.sendPairingTicket): the ticket once ruddr.sh took
  /// it, null when it didn't. Asked for each code, before it's made, in
  /// the order the codes are asked, so the ticket ruddr.sh keeps is the
  /// newest code's. None where Anywhere doesn't run, when a QR carries
  /// none.
  Future<String?> Function()? ticket;

  /// Lets your network in, or shuts it out (S573;
  /// WifiListener.answerNetwork), done once it does, and whether it could:
  /// asked, by [reachNetwork], as a Pair a phone panel opens, before its
  /// first code, and closes, and at each claim and reset. None where the
  /// server never answers your network itself, as behind Ruddr's Windows
  /// app.
  Future<bool> Function({required bool open})? network;

  /// The Pair a phone panels open now ([pairPhone]).
  var _panels = 0;

  final Random _random;
  final DateTime Function() _now;
  final void Function(String message) _log;
  final _serial = Serial('pairing');
  final _changes = TellsInOrder<void>();

  /// Each code a paired app made that ended: claimed, by the platform that
  /// claimed it, or past its wrong tries, by none.
  final _ended = TellsInOrder<({int code, DevicePlatform? by})>();

  /// Each [reset], as it unpaired every app and ended every code.
  final _resets = TellsInOrder<void>();

  /// Each change of what a paired app tells of itself, or of whether it's
  /// here, once it's kept (S574).
  final _apps = TellsInOrder<void>();

  /// The watches ([watch]) each paired app holds open, by its id, each to
  /// have it told where it stands now, done once it is: the app is here now
  /// while it holds one (S574).
  final _here = <int, Set<Future<void> Function()>>{};

  /// Whether it [close]d.
  var _closed = false;

  /// Each claim, unpair and [reset], once it changed which apps are paired:
  /// what changes the keys ruddr.sh admits (S480; [phoneEndpointIds]).
  Stream<void> get pairingsMoved => _changes.stream;

  /// Each [reset], once every app was unpaired.
  Stream<void> get unpaired => _resets.stream;

  /// The wrong claims through the Wi-Fi listener each code a paired app
  /// made took, by its id.
  final _wrongTries = <int, int>{};

  /// Each source's wrong claims through the Wi-Fi listener since it was
  /// last held off, and until when it's held off, by its address.
  final _sources = <String, ({int wrong, DateTime? until})>{};

  /// Each paired app's id by its token's hash, read once, by every call
  /// that asks while it's read; kept as claims change it, and read again
  /// once a pairing ended.
  Future<Map<String, int>>? _paired;

  /// The paired apps whose token no call carried yet, by their ids, as
  /// [_known] read them: each one's claim, asked again with its secret, is
  /// given a token again (A537).
  final _unspent = <int>{};

  /// Whether a paired app holds the open claim, read once; kept as claims
  /// change it, and read again once a pairing ended.
  Future<bool>? _openHeld;

  /// The paired app whose token is [token], its scope [owner]; none for a
  /// token no paired app holds. Serverpod's authentication handler.
  Future<AuthenticationInfo?> authenticate(
    Session session,
    String token,
  ) async {
    final hash = tokenHashOf(token);
    var id = (await _known())[hash];
    if (id != null && _unspent.contains(id)) id = await _spend(hash);
    return id == null
        ? null
        : AuthenticationInfo('$id', {owner}, authId: '$id');
  }

  /// The first call with the token of [hash] came: its claim is given no
  /// token again from now on (A537). Its app's id, in the claims' turn, so
  /// that of a claim asked again meanwhile the newer token alone is taken.
  Future<int?> _spend(String hash) => _serial.run(() async {
    final id = (await _known())[hash];
    if (id == null || !_unspent.contains(id)) return id;
    try {
      await withSession(
        (session) => PairedDevice.db.updateWhere(
          session,
          columnValues: (t) => [t.claimHash(null)],
          where: (t) => t.id.equals(id),
          noReturn: true,
        ),
      );
      _unspent.remove(id);
    } on Object catch (error) {
      // Its token is right all the same: its next call tries again.
      _log('could not keep that a paired app called: $error');
    }
    return id;
  });

  /// The id of the paired app whose token [session]'s call carries; none
  /// when it carries no paired app's.
  static int? appOf(Session session) => switch (session.authenticated) {
    final info? when info.scopes.contains(owner) => int.tryParse(
      info.userIdentifier,
    ),
    _ => null,
  };

  /// Pairs the app on [platform] that claims: with [code], the app the code
  /// pairs, which uses it up; with none, the first to claim while no app
  /// holds the open claim. Returns its token, this once: the server keeps
  /// only its hash, with the [deviceEndpointId] it names, a phone's own
  /// EndpointId (S477), and its [model] (S574). A phone paired already with
  /// that EndpointId pairs again: its pairing from before ends, its streams
  /// closed by [revoke], given its id, so that one phone stands once. One
  /// through the Wi-Fi listener names its [source],
  /// the address the listener sees, and is limited (S448): refused untried
  /// while its source is held off, and when wrong, counted against the
  /// source and every code a paired app made that pairs still.
  ///
  /// One that names the [secret] of a claim whose token no call carried yet
  /// is that claim asked again (A537): its pairing is given a new token, and
  /// nothing else changes. With [instead], the app is paired in the place of
  /// the one that holds the open claim, whose pairing ends, its streams
  /// closed by [revoke] too.
  ///
  /// Throws [AgentException] `unauthorized` when the open claim is held,
  /// or the code pairs nothing: wrong, used, replaced or past its time;
  /// and `heldOff` while [source] is held off.
  Future<String> claim(
    DevicePlatform platform, {
    String? code,
    String? source,
    String? deviceEndpointId,
    String? model,
    String? secret,
    bool instead = false,
    Future<void> Function(int app)? revoke,
  }) async {
    final (token, before) = await _serial.run(() async {
      final token = newTokenSecret(_random);
      final now = _now().toUtc();
      final claims = PairedDevice(
        tokenHash: tokenHashOf(token),
        way: PairingWay.open,
        platform: platform,
        pairedAt: now,
        endpointId: deviceEndpointId,
        model: _told(model),
        lastHereAt: now,
        claimHash: secret == null ? null : tokenHashOf(secret),
      );
      if (source != null) _holdOff(source, now);
      if (await _askedAgain(claims)) return (token, <int>[]);
      final ({PairedDevice paired, int? code, List<int> before}) claimed;
      try {
        claimed = code == null
            ? await _claimOpen(claims, instead: instead)
            : await _claimWith(code, claims);
      } on AgentException {
        if (source != null && code != null) await _wrongTry(source, now);
        rethrow;
      }
      final paired = claimed.paired;
      if (claimed.before.isNotEmpty) _readAgain();
      (await _known())[paired.tokenHash] = paired.id!;
      if (paired.claimHash != null) _unspent.add(paired.id!);
      if (paired.way == PairingWay.open) _openHeld = Future.value(true);
      _log(
        'paired a ${platform.name} app (${paired.way.name})'
        '${claimed.before.isEmpty
            ? ''
            : instead
            ? ', in the place of the one paired before it'
            : ', its pairing from before ended'}',
      );
      await _tellUnpaired(claimed.before);
      _tell(_changes, null);
      if (claimed.code case final code?) {
        _wrongTries.remove(code);
        _tell(_ended, (code: code, by: platform));
      }
      return (token, claimed.before);
    });
    await _closeStreams(before, revoke);
    unawaited(reachNetwork());
    return token;
  }

  /// Lets your network in while a phone is paired or a Pair a phone panel is
  /// open, and shuts it out while neither holds ([network]), as each stands
  /// once the claims and resets before it are done. Whether it could: always
  /// where the server never answers it itself.
  Future<bool> reachNetwork() async {
    final network = this.network;
    if (network == null) return true;
    try {
      // Asked in turn, and awaited out of it: shutting out waits for the
      // calls under way there, a claim among them, which waits its turn.
      final (reached,) = await _serial.run(
        () async => (network(open: _panels > 0 || await _phonePaired()),),
      );
      return await reached;
    } on Object catch (error) {
      _log('could not let your network in, or shut it out: $error');
      return false;
    }
  }

  Future<bool> _phonePaired() => withSession(
    (session) async =>
        await PairedDevice.db.count(session, where: _onPhone) > 0,
  );

  /// The paired apps that are phones'.
  static Expression _onPhone(PairedDeviceTable t) =>
      t.platform.inSet(DevicePlatform.values.where(onPhone).toSet());

  /// Whether Anywhere's endpoint admits a connection from [endpointId]
  /// (S479; anywhere.md, How the two meet): a paired phone's, the one its
  /// claim named, or any while a code a paired app made pairs still, for
  /// its [codeLife]. Asked as each connection opens, and again at each
  /// stream it opens, so a code that ended and a [reset] hold on one
  /// already open.
  Future<bool> admitsOnAnywhere(String endpointId) {
    final now = _now().toUtc();
    return withSession(
      (session) async =>
          await PairedDevice.db.count(
                session,
                where: (t) => t.endpointId.equals(endpointId),
              ) >
              0 ||
          await PairingCode.db.count(
                session,
                where: (t) => t.deviceId.equals(null) & (t.expiresAt > now),
              ) >
              0,
    );
  }

  /// Refuses [source]'s claim while it's held off (S448), and lets it go
  /// once its time is over, its count from nothing.
  void _holdOff(String source, DateTime now) {
    final until = _sources[source]?.until;
    if (until == null) return;
    if (now.isBefore(until)) {
      throw AgentException(
        kind: AgentErrorKind.heldOff,
        message:
            'too many wrong codes: try again in a minute, with the code '
            '$yourPc shows',
      );
    }
    _sources.remove(source);
  }

  /// Counts a wrong claim through the Wi-Fi listener from [source] (S448):
  /// against each code a paired app made that pairs still, which ends at
  /// its [wrongTriesPerCode]th, and against [source], held off [heldOff]
  /// at its [wrongTriesPerSource]th.
  Future<void> _wrongTry(String source, DateTime now) async {
    final wrong = (_sources[source]?.wrong ?? 0) + 1;
    _sources[source] = wrong >= wrongTriesPerSource
        ? (wrong: 0, until: now.add(heldOff))
        : (wrong: wrong, until: null);
    final ended = await withSession((session) async {
      final live = await PairingCode.db.find(
        session,
        where: (t) => t.deviceId.equals(null) & (t.expiresAt > now),
      );
      final ending = <int>[];
      for (final code in live) {
        final tries = (_wrongTries[code.id!] ?? 0) + 1;
        _wrongTries[code.id!] = tries;
        if (tries >= wrongTriesPerCode) ending.add(code.id!);
      }
      _wrongTries.removeWhere(
        (id, _) => !live.any((code) => code.id == id) || ending.contains(id),
      );
      if (ending.isNotEmpty) {
        await PairingCode.db.deleteWhere(
          session,
          where: (t) => t.id.inSet(ending.toSet()),
        );
      }
      return ending;
    });
    for (final code in ended) {
      _log('a code ended after $wrongTriesPerCode wrong tries');
      _tell(_ended, (code: code, by: null));
    }
  }

  /// Whether the app that [claims] asks again a claim whose token no call
  /// carried yet, by its secret (A537): that pairing's token is the one it
  /// claims with from now, and the one before it is taken no more.
  Future<bool> _askedAgain(PairedDevice claims) async {
    final claimHash = claims.claimHash;
    if (claimHash == null) return false;
    final row = await withSession((session) async {
      final row = await PairedDevice.db.findFirstRow(
        session,
        where: (t) => t.claimHash.equals(claimHash),
      );
      if (row == null) return null;
      await PairedDevice.db.updateRow(
        session,
        row.copyWith(tokenHash: claims.tokenHash),
        columns: (t) => [t.tokenHash],
      );
      return row;
    });
    if (row == null) return false;
    (await _known())
      ..remove(row.tokenHash)
      ..[claims.tokenHash] = row.id!;
    _unspent.add(row.id!);
    _log('paired the ${row.platform.name} app that asked again');
    return true;
  }

  /// Gives the open claim to the app that [claims], the first to ask while
  /// none holds it, or, [instead], in the place of the one that does, whose
  /// pairing ends in the same transaction (A537), its id with those
  /// [before].
  Future<({PairedDevice paired, int? code, List<int> before})> _claimOpen(
    PairedDevice claims, {
    required bool instead,
  }) => withSession((session) async {
    if (instead) {
      return session.db.transaction((transaction) async {
        final before = await _endPairings(
          session,
          transaction,
          (t) => t.way.equals(PairingWay.open),
        );
        final paired = await PairedDevice.db.insertRow(
          session,
          claims,
          transaction: transaction,
        );
        return (paired: paired, code: null, before: before);
      });
    }
    if (await _holdsOpen(session)) {
      throw AgentException(
        kind: AgentErrorKind.unauthorized,
        message:
            'another app is paired with $yourPc. To replace it, run '
            '`ruddr pairing reset` in a terminal',
      );
    }
    final paired = await PairedDevice.db.insertRow(session, claims);
    return (paired: paired, code: null, before: <int>[]);
  });

  /// Pairs the app that [claims] with [code], in one transaction with the
  /// end of the pairing its phone had [before], if any: the one that holds
  /// the EndpointId it names, the phone's own key, which it keeps over its
  /// pairings (S574).
  Future<({PairedDevice paired, int? code, List<int> before})> _claimWith(
    String code,
    PairedDevice claims,
  ) => withSession((session) async {
    final row = await PairingCode.db.findFirstRow(
      session,
      where: (t) => t.codeHash.equals(tokenHashOf(typedCode(code))),
    );
    if (row == null || (row.expiresAt?.isBefore(claims.pairedAt) ?? false)) {
      throw AgentException(
        kind: AgentErrorKind.unauthorized,
        message:
            'that code pairs nothing: it\'s wrong, used, or past its '
            '${codeLife.inMinutes} minutes',
      );
    }
    return session.db.transaction((transaction) async {
      await PairingCode.db.deleteRow(session, row, transaction: transaction);
      final paired = await PairedDevice.db.insertRow(
        session,
        claims.copyWith(
          way: row.deviceId == null ? PairingWay.code : PairingWay.pushed,
        ),
        transaction: transaction,
      );
      final before = claims.endpointId == null
          ? <int>[]
          : await _endPairings(
              session,
              transaction,
              (t) =>
                  _onPhone(t) &
                  t.endpointId.equals(claims.endpointId) &
                  t.id.notEquals(paired.id),
              goesOnAs: paired.id,
            );
      if (row.deviceId case final target?) {
        await Device.db.updateWhere(
          session,
          columnValues: (t) => [t.pairedDeviceId(paired.id)],
          where: (t) => t.id.equals(target),
          transaction: transaction,
          noReturn: true,
        );
      }
      return (
        paired: paired,
        code: row.deviceId == null ? row.id : null,
        before: before,
      );
    });
  });

  /// A code that pairs another device once within [codeLife], as `8Q3-M7T`,
  /// for a paired app to show ([pairPhone]), with the rest of what its QR
  /// carries, and its row's id. Codes past their time go. It's made once its
  /// [ticket] is answered, the tickets asked in the order the codes are: no
  /// code pairs, nor lets a phone through Anywhere, before its QR is whole, so
  /// a panel closed meanwhile leaves none (S480; phone.md, Esc or Cancel ends
  /// the code). Claims and resets never wait on ruddr.sh. None when [wanted]
  /// says, as its ticket is answered, that it's wanted no more.
  Future<({int id, PairingQr qr})?> _offer({
    required bool Function() wanted,
  }) async {
    final asked = await (ticket?.call() ?? Future<String?>.value());
    return _serial.run(() async {
      if (!wanted()) return null;
      final code = _letters(6);
      final now = _now().toUtc();
      final endsAt = now.add(codeLife);
      final row = await withSession((session) async {
        await PairingCode.db.deleteWhere(
          session,
          where: (t) => t.expiresAt < now,
        );
        return PairingCode.db.insertRow(
          session,
          PairingCode(codeHash: tokenHashOf(code), expiresAt: endsAt),
        );
      });
      return (
        id: row.id!,
        qr: PairingQr(
          code: '${code.substring(0, 3)}-${code.substring(3)}',
          endsAt: endsAt,
          port: wifi?.port,
          key: wifi?.key,
          name: machineName(),
          endpointId: endpointId,
          ticket: asked,
        ),
      );
    });
  }

  /// Ends the code a paired app made whose row is [id], so it pairs no
  /// more.
  Future<void> _end(int id) => _serial.run(() async {
    _wrongTries.remove(id);
    await withSession(
      (session) => PairingCode.db.deleteWhere(
        session,
        where: (t) => t.id.equals(id),
      ),
    );
  });

  /// A paired app's Pair a phone panel, while it's open (S448; phone.md,
  /// On your own Wi-Fi): a code for its QR ([_offer]), then one in place
  /// of each that ends, past its [codeLife] or its wrong tries, the one
  /// before ended; once a phone claims the code shown, `paired` with what
  /// the phone runs on, and the stream ends. A [reset], which unpairs the
  /// app it shows for and ends its code, ends it too; one that can't make
  /// a code ends with the error. Cancelled, it ends the code shown at once.
  /// Your network is let in before its first code, and until it ends or is
  /// cancelled, where the server answers it ([network]); where it can't be, or
  /// no phone pairs on it at all ([noWifi]), the stream ends with the error, and
  /// no code.
  Stream<PhonePairingEvent> pairPhone() {
    late final StreamController<PhonePairingEvent> out;
    StreamSubscription<({int code, DevicePlatform? by})>? ended;
    StreamSubscription<void>? reset;
    Timer? ends;
    int? shown;
    // Whether it still gives codes: not once it ended, or was cancelled.
    var giving = true;
    var made = Future<void>.value();
    void stop() {
      giving = false;
      ends?.cancel();
    }

    // Not awaited: its done waits for onCancel, which waits for [made].
    void finish() {
      stop();
      unawaited(out.close());
    }

    Future<void> letNetworkIn() async {
      final why =
          noWifi ??
          (await reachNetwork()
              ? null
              : 'a phone can\'t reach this server on your network: port '
                    '${wifi?.port} couldn\'t be opened there');
      if (why == null || !giving) return;
      out.addError(
        AgentException(kind: AgentErrorKind.unavailable, message: why),
      );
      finish();
    }

    void next() {
      made = made.then((_) async {
        if (!giving) return;
        final ({int id, PairingQr qr})? offer;
        try {
          offer = await _offer(wanted: () => giving);
        } on Object catch (error) {
          _log('could not make a phone\'s pairing code: $error');
          if (giving) {
            out.addError(error);
            finish();
          }
          return;
        }
        if (offer == null) return;
        final (:id, :qr) = offer;
        if (!giving) return _end(id);
        shown = id;
        out.add(PhonePairingEvent(kind: PhonePairingEventKind.code, code: qr));
        ends?.cancel();
        ends = serverTimer(qr.endsAt.difference(_now().toUtc()), () {
          if (shown != id) return;
          made = made.then((_) => _end(id));
          next();
        });
      });
    }

    out = StreamController<PhonePairingEvent>(
      onListen: () {
        ended = _ended.stream.listen((ending) {
          if (!giving || ending.code != shown) return;
          if (ending.by case final platform?) {
            shown = null;
            out.add(
              PhonePairingEvent(
                kind: PhonePairingEventKind.paired,
                platform: platform,
              ),
            );
            finish();
          } else {
            next();
          }
        });
        reset = _resets.stream.listen((_) {
          // Its code went with the rest.
          shown = null;
          finish();
        });
        _panels++;
        made = letNetworkIn();
        next();
      },
      onCancel: () async {
        stop();
        // Before [made], which may wait on ruddr.sh for a code's ticket: no
        // panel is open from now on, whatever it answers.
        _panels--;
        unawaited(reachNetwork());
        await ended?.cancel();
        await reset?.cancel();
        await made;
        if (shown case final id?) {
          shown = null;
          await _end(id);
        }
      },
    );
    return out.stream;
  }

  /// A code as you type it: its letters alone, in capitals, with no dash
  /// or space.
  static String typedCode(String code) =>
      code.toUpperCase().replaceAll(RegExp(r'[\s-]'), '');

  String _letters(int count) => [
    for (var i = 0; i < count; i++)
      codeLetters[_random.nextInt(codeLetters.length)],
  ].join();

  /// Clears every pairing and code: each app that was paired is refused in
  /// your voice from now, its streams closed by [revoke], given its id;
  /// each phone's note key is forgotten (S449), so nothing is sealed to a
  /// phone no longer yours; and the open claim is free again. Returns how
  /// many apps it unpaired.
  Future<int> reset({Future<void> Function(int app)? revoke}) async {
    final unpaired = await _unpairApps(
      (t) => t.id.notEquals(null),
      codes: true,
      revoke: revoke,
    );
    return unpaired.length;
  }

  /// Unpairs the phone whose paired app is [phone], one [phones] lists
  /// (S574; unpair/p1 B), as [reset] does every app: its token is refused
  /// from now, its streams closed by [revoke], given its id, its note key
  /// forgotten, and its EndpointId out of [phoneEndpointIds]. Every other app
  /// stays paired, and every code pairs still. One that's no phone's, or
  /// ended already, changes nothing.
  Future<void> unpair(int phone, {Future<void> Function(int app)? revoke}) =>
      _unpairApps(
        (t) => t.id.equals(phone) & _onPhone(t),
        revoke: revoke,
      );

  /// Unpairs [app] as it asks to leave, itself alone (S574), as [unpair]
  /// does a phone.
  Future<void> leave(int app, {Future<void> Function(int app)? revoke}) =>
      _unpairApps((t) => t.id.equals(app), revoke: revoke);

  /// Ends the pairings of the apps [which] names, and every code with them
  /// when [codes] says so, as a reset does. Returns the apps it unpaired.
  Future<List<int>> _unpairApps(
    WhereExpressionBuilder<PairedDeviceTable> which, {
    bool codes = false,
    Future<void> Function(int app)? revoke,
  }) async {
    final unpaired = await _serial.run(() async {
      final apps = await withSession(
        (session) => session.db.transaction((transaction) async {
          final apps = await _endPairings(session, transaction, which);
          if (codes) {
            await PairingCode.db.deleteWhere(
              session,
              where: (t) => t.id.notEquals(null),
              transaction: transaction,
            );
            // Those registered by no paired app with them.
            await _cutPushes(
              session,
              transaction,
              (t) => t.noteKey.notEquals(null),
            );
          }
          return apps;
        }),
      );
      if (apps.isEmpty && !codes) return apps;
      _readAgain();
      _log(
        '${codes ? 'reset: ' : ''}${apps.length} paired '
        '${apps.length == 1 ? 'app' : 'apps'} unpaired',
      );
      await _tellUnpaired(apps);
      _tell(_changes, null);
      if (codes) _tell(_resets, null);
      return apps;
    });
    await _closeStreams(unpaired, revoke);
    unawaited(reachNetwork());
    return unpaired;
  }

  /// Ends, in [transaction], the pairings of the apps [which] names, their
  /// ids returned, and cuts their push registrations. The one piece of a
  /// reset, an unpair and a phone that pairs again, whose registration goes
  /// on as its new pairing's, [goesOnAs], instead: it registers again only
  /// as its app next starts.
  static Future<List<int>> _endPairings(
    Session session,
    Transaction transaction,
    WhereExpressionBuilder<PairedDeviceTable> which, {
    int? goesOnAs,
  }) async {
    final ended = await PairedDevice.db.deleteWhere(
      session,
      where: which,
      transaction: transaction,
    );
    final apps = [for (final app in ended) app.id!];
    if (goesOnAs == null) {
      await _cutPushes(
        session,
        transaction,
        (t) => t.pairedDeviceId.inSet(apps.toSet()),
      );
    } else {
      await Device.db.updateWhere(
        session,
        columnValues: (t) => [t.pairedDeviceId(goesOnAs)],
        where: (t) => t.pairedDeviceId.inSet(apps.toSet()),
        transaction: transaction,
        noReturn: true,
      );
    }
    return apps;
  }

  /// Cuts the push registrations [which] names, in [transaction], from their
  /// pairings, their note keys forgotten (S449): nothing is sealed to such a
  /// phone any more, and so nothing pushed to it.
  static Future<void> _cutPushes(
    Session session,
    Transaction transaction,
    WhereExpressionBuilder<DeviceTable> which,
  ) => Device.db.updateWhere(
    session,
    columnValues: (t) => [t.pairedDeviceId(null), t.noteKey(null)],
    where: which,
    transaction: transaction,
    noReturn: true,
  );

  /// Has the paired apps' tokens, and whether one holds the open claim, read
  /// again as they're next asked: a pairing ended.
  void _readAgain() {
    _paired = null;
    _openHeld = null;
  }

  /// Has each of [apps], just unpaired, told so on every watch it holds
  /// open ([watch]), done once each word has left (S667). It goes before all
  /// that ends what the app holds: [_changes], which ends what [whilePaired]
  /// opened and has ruddr.sh let its key in no more, its streams' closing
  /// ([_closeStreams]) and your network's ([reachNetwork]). A phone whose
  /// connection ends with no word looks for its PC, which refuses it.
  Future<void> _tellUnpaired(List<int> apps) async {
    final told = [
      for (final app in apps)
        for (final tell in [...?_here[app]]) tell(),
    ];
    if (told.isEmpty) return;
    await Future.wait(told);
    // A word goes through its stream to the app's websocket within the turn
    // of the event loop it's told in.
    await Future<void>.delayed(Duration.zero);
  }

  /// Closes the streams of each of [apps], unpaired, by [revoke].
  Future<void> _closeStreams(
    List<int> apps,
    Future<void> Function(int app)? revoke,
  ) async {
    for (final app in apps) {
      try {
        await revoke?.call(app);
      } on Object catch (error) {
        _log('could not close an unpaired app\'s streams: $error');
      }
    }
  }

  /// Whether [session]'s call comes from a paired phone's app (S580), as
  /// its pairing names its platform ([onPhone]): false for a desktop's,
  /// and for a call that carries no paired app's token.
  Future<bool> fromPhone(Session session) async {
    final app = appOf(session);
    if (app == null) return false;
    final paired = await withSession(
      (session) => PairedDevice.db.findById(session, app),
    );
    return paired != null && onPhone(paired.platform);
  }

  /// Whether an app on [platform] is a phone's.
  static bool onPhone(DevicePlatform platform) => switch (platform) {
    DevicePlatform.android || DevicePlatform.iOS => true,
    DevicePlatform.windows ||
    DevicePlatform.macOS ||
    DevicePlatform.linux ||
    DevicePlatform.unknown => false,
  };

  /// Whether an app on [platform] is a desktop's: one it doesn't know is
  /// neither a desktop's nor a phone's.
  static bool onDesktop(DevicePlatform platform) =>
      platform != DevicePlatform.unknown && !onPhone(platform);

  /// Refuses [session]'s call unless your desktop's app makes it (S574;
  /// phone.md, On your own Wi-Fi): the list of your phones and the end of
  /// one are its alone, so a phone in someone else's hands never unpairs
  /// yours.
  ///
  /// Throws [AgentException] `unauthorized`.
  Future<void> checkDesktop(Session session) async {
    final app = appOf(session);
    final row = app == null
        ? null
        : await withSession(
            (session) => PairedDevice.db.findById(session, app),
          );
    if (row != null && onDesktop(row.platform)) return;
    _log('refused a call that\'s your desktop\'s alone');
    throw AgentException(
      kind: AgentErrorKind.unauthorized,
      message: 'your phones are listed and unpaired on your desktop alone',
    );
  }

  /// Every phone paired now (S574), the first to pair first, with its model
  /// and whether it's here, or when it last was; then again at each claim,
  /// unpair and reset, and as one comes, tells its model or goes.
  Stream<PairedPhonesEvent> phones() {
    late final StreamController<PairedPhonesEvent> out;
    final changes = <StreamSubscription<void>>[];
    var reading = Future<void>.value();
    void read() {
      reading = reading.then((_) async {
        if (out.isClosed) return;
        try {
          final phones = await _phonesNow();
          if (!out.isClosed) {
            out.add(
              PairedPhonesEvent(
                kind: PairedPhonesEventKind.phones,
                phones: phones,
              ),
            );
          }
        } on Object catch (error) {
          _log('could not read the paired phones: $error');
        }
      });
    }

    out = StreamController<PairedPhonesEvent>(
      onListen: () {
        for (final moved in [_changes, _apps]) {
          changes.add(moved.stream.listen((_) => read()));
        }
        read();
      },
      onCancel: () async {
        for (final change in changes) {
          await change.cancel();
        }
      },
    );
    return out.stream;
  }

  Future<List<PairedPhone>> _phonesNow() => withSession(
    (session) async => [
      for (final row in await PairedDevice.db.find(
        session,
        where: _onPhone,
        orderBy: (t) => t.id,
      ))
        PairedPhone(
          id: row.id!,
          platform: row.platform,
          model: row.model,
          here: _here.containsKey(row.id),
          lastHereAt: row.lastHereAt,
        ),
    ],
  );

  /// [model] as an app told it, trimmed; none for an empty one.
  static String? _told(String? model) => switch (model?.trim()) {
    null || '' => null,
    final model => model,
  };

  /// [app], paired, opened a watch (S574), which [tell] has it told on: it's
  /// here from now, telling its [model], if it does.
  void _comes(int app, Future<void> Function() tell, String? model) {
    (_here[app] ??= {}).add(tell);
    _keepHere({app}, model: _told(model));
  }

  /// [app]'s watch, which [tell] has it told on, closed: with its last, it
  /// was last here now.
  void _goes(int app, Future<void> Function() tell) {
    final open = _here[app]?..remove(tell);
    if (open != null && open.isNotEmpty) return;
    _here.remove(app);
    _keepHere({app});
  }

  /// Keeps now as when [apps] were last here, and the [model] one tells, in
  /// the claims' and the unpairs' turn, then tells [phones]. Nothing for one
  /// unpaired since.
  Future<void> _keepHere(Set<int> apps, {String? model}) {
    if (_closed || apps.isEmpty) return Future.value();
    final at = _now().toUtc();
    return _serial.run(() async {
      try {
        await withSession(
          (session) => PairedDevice.db.updateWhere(
            session,
            columnValues: (t) => [
              t.lastHereAt(at),
              if (model != null) t.model(model),
            ],
            where: (t) => t.id.inSet(apps),
            noReturn: true,
          ),
        );
      } on Object catch (error) {
        _log('could not keep when a paired app was here: $error');
      }
      _tell(_apps, null);
    });
  }

  /// Where the app whose call [session] is stands: paired, or how it can
  /// pair. One that names [pushTarget], its FCM token, is a phone, which
  /// waits for a code unless a paired app holds that target; one that
  /// names none is a desktop, which takes the open claim unless it's held.
  /// The open claim is this machine's alone (S446; [fromThisMachine]): to
  /// a desktop calling from elsewhere it reads as held, and it pairs with
  /// a code a paired app made. One on this machine is told that it can be
  /// paired in the holder's place (A537; [claim]), and so is one there that
  /// can't claim it as it is ([claims]; S956), held or not.
  Future<PairingState> stateOf(
    Session session, {
    String? pushTarget,
    bool claims = true,
  }) async {
    final app = appOf(session);
    if (app != null && (await _known()).containsValue(app)) {
      return PairingState(stand: PairingStand.paired);
    }
    if (pushTarget == null) {
      final here = fromThisMachine(session);
      return here && claims && !await _openHeldNow()
          ? PairingState(stand: PairingStand.open)
          : PairingState(stand: PairingStand.held, pairsHere: here);
    }
    final target = await withSession(
      (session) => Device.db.findFirstRow(
        session,
        where: (t) => t.fcmToken.equals(pushTarget),
      ),
    );
    return PairingState(
      stand: target?.pairedDeviceId == null
          ? PairingStand.waiting
          : PairingStand.held,
    );
  }

  /// [stateOf] the app whose call [session] is, then again each time it
  /// changes with a claim, an unpair or a reset. A paired app is here while
  /// it holds one open, and tells its [model] as it opens it (S574). Whether
  /// it [claims] the open claim as it is, its endpoint says.
  Stream<PairingState> watch(
    Session session, {
    String? pushTarget,
    String? model,
    bool claims = true,
  }) {
    final app = appOf(session);
    late final StreamController<PairingState> out;
    StreamSubscription<void>? changes;
    PairingStand? told;
    var reading = Future<void>.value();
    Future<void> read() => reading = reading.then((_) async {
      try {
        final now = await stateOf(
          session,
          pushTarget: pushTarget,
          claims: claims,
        );
        if (now.stand != told && !out.isClosed) {
          told = now.stand;
          out.add(now);
        }
      } on Object catch (error) {
        _log('could not read an app\'s pairing: $error');
      }
    });

    out = StreamController<PairingState>(
      onListen: () {
        if (app != null) _comes(app, read, model);
        changes = _changes.stream.listen((_) => read());
        read();
      },
      onCancel: () {
        if (app != null) _goes(app, read);
        return changes?.cancel();
      },
    );
    return out.stream;
  }

  /// Each paired app's id by its token's hash, and [_unspent] with it; read
  /// again after a read that failed.
  Future<Map<String, int>> _known() {
    if (_paired case final known?) return known;
    final known = _paired = withSession(
      (session) async {
        final rows = await PairedDevice.db.find(session);
        _unspent
          ..clear()
          ..addAll([
            for (final row in rows)
              if (row.claimHash != null) row.id!,
          ]);
        return {for (final row in rows) row.tokenHash: row.id!};
      },
    );
    known.then<void>(
      (_) {},
      onError: (Object _) {
        if (identical(_paired, known)) _paired = null;
      },
    );
    return known;
  }

  /// Whether a paired app holds the open claim; read again after a read
  /// that failed.
  Future<bool> _openHeldNow() {
    if (_openHeld case final held?) return held;
    final held = _openHeld = withSession(_holdsOpen);
    held.then<void>(
      (_) {},
      onError: (Object _) {
        if (identical(_openHeld, held)) _openHeld = null;
      },
    );
    return held;
  }

  static Future<bool> _holdsOpen(Session session) async =>
      await PairedDevice.db.count(
        session,
        where: (t) => t.way.equals(PairingWay.open),
      ) >
      0;

  /// What [open] opens, for as long as the app whose call [session] is stays
  /// paired (S574): it ends as that app is unpaired, by a reset too. Serverpod
  /// closes so each stream of an endpoint that requires a login
  /// ([RevokedAuthenticationUser]); the pairing's requires none, as an app
  /// claims there, nor the account's, which refuses an app with no token in
  /// words of its own (S418), so their streams go through this.
  Stream<T> whilePaired<T>(Session session, Stream<T> Function() open) {
    final app = appOf(session);
    // The server's own call, which no pairing ends.
    if (app == null) return open();
    late final StreamController<T> out;
    StreamSubscription<T>? opened;
    StreamSubscription<void>? changes;
    // Not awaited: its done waits for onCancel, which ends [open]'s.
    void end() => unawaited(out.close());
    Future<void> look() async {
      try {
        if ((await _known()).containsValue(app)) return;
      } on Object catch (error) {
        _log('could not read whether an app is paired: $error');
        return;
      }
      end();
    }

    out = StreamController<T>(
      onListen: () {
        changes = _changes.stream.listen((_) => look());
        opened = open().listen(out.add, onError: out.addError, onDone: end);
        // One unpaired since its call was taken.
        unawaited(look());
      },
      onPause: () => opened?.pause(),
      onResume: () => opened?.resume(),
      onCancel: () async {
        await changes?.cancel();
        await opened?.cancel();
      },
    );
    return out.stream;
  }

  /// The EndpointIds the paired phones' claims named (S477), as this
  /// server writes them (endpointIdOf): the keys ruddr.sh admits
  /// beside the server's own (S480).
  Future<List<String>> phoneEndpointIds() => withSession(
    (session) async => [
      for (final row in await PairedDevice.db.find(
        session,
        where: (t) => t.endpointId.notEquals(null),
        orderBy: (t) => t.id,
      ))
        row.endpointId!,
    ],
  );

  /// Tells [event] to what listens on [to], unless it [close]d.
  static void _tell<T>(TellsInOrder<T> to, T event) {
    if (!to.isClosed) to.add(event);
  }

  /// Stops telling its watchers, as the server stops: each app here still was
  /// last here now, and what's being kept of one is, before it's done.
  Future<void> close() async {
    unawaited(_keepHere({..._here.keys}));
    _closed = true;
    await _serial.idle;
    await _apps.close();
    await _changes.close();
    await _ended.close();
    await _resets.close();
  }
}
