import 'dart:async';
import 'dart:math';

import 'package:serverpod/serverpod.dart'
    show AuthenticationInfo, Scope, Session;

import '../agents/agent_service.dart' show WithSession;
import '../generated/protocol.dart';
import '../loopback.dart' show fromThisMachine;
import '../serial.dart';
import '../team/tokens.dart' show newTokenSecret, tokenHashOf;

/// Answering as you takes the app's own token, given at pairing (S269;
/// platform.md, *Answering as you*; pairing/p1 A): the one key a call in
/// your voice carries, which no agent is ever given. The server keeps only
/// each token's SHA-256 ([PairedDevice]), and each code's ([PairingCode]).
///
/// - **The open claim:** the first app to claim with no code while none
///   holds the open claim is paired, with nothing to type: the desktop app
///   you run, at its first connection after the update, or after a
///   [reset]. Only an app on this machine takes it (S446): its endpoint
///   refuses one from elsewhere, the tailnet's included.
/// - **Another device, a phone too,** claims with a code a paired app made
///   ([makeCode], [pairPhone]), good for [codeLife], with what its QR
///   carries ([PairingQr]): the Wi-Fi listener's port and key ([wifi]),
///   the machine's name ([machineName]) and the server's EndpointId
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
///
/// Claims, codes and resets change it one at a time, and its watchers
/// ([watch]) are told after each claim and reset, as is [pairingsMoved].
final class Pairing {
  Pairing({
    required this.withSession,
    Random? random,
    DateTime Function()? now,
    void Function(String message)? log,
  }) : _random = random ?? Random.secure(),
       _now = now ?? DateTime.now,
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
  final _serial = Serial();
  final _changes = StreamController<void>.broadcast(sync: true);

  /// Each code a paired app made that ended: claimed, by the platform that
  /// claimed it, or past its wrong tries, by none.
  final _ended = StreamController<({int code, DevicePlatform? by})>.broadcast(
    sync: true,
  );

  /// Each [reset], as it unpaired every app and ended every code.
  final _resets = StreamController<void>.broadcast(sync: true);

  /// Each claim and each [reset], once it changed which apps are paired:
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
  /// that asks while it's read; kept as claims and resets change it.
  Future<Map<String, int>>? _paired;

  /// Whether a paired app holds the open claim, read once; kept as claims
  /// and resets change it.
  Future<bool>? _openHeld;

  /// The paired app whose token is [token], its scope [owner]; none for a
  /// token no paired app holds. Serverpod's authentication handler.
  Future<AuthenticationInfo?> authenticate(
    Session session,
    String token,
  ) async {
    final id = (await _known())[tokenHashOf(token)];
    return id == null
        ? null
        : AuthenticationInfo('$id', {owner}, authId: '$id');
  }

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
  /// EndpointId (S477). One through the Wi-Fi listener names its [source],
  /// the address the listener sees, and is limited (S448): refused untried
  /// while its source is held off, and when wrong, counted against the
  /// source and every code a paired app made that pairs still.
  ///
  /// Throws [AgentException] `unauthorized` when the open claim is held,
  /// or the code pairs nothing: wrong, used, replaced or past its time;
  /// and while [source] is held off.
  Future<String> claim(
    DevicePlatform platform, {
    String? code,
    String? source,
    String? deviceEndpointId,
  }) => _serial.run(() async {
    final token = newTokenSecret(_random);
    final hash = tokenHashOf(token);
    final now = _now().toUtc();
    if (source != null) _holdOff(source, now);
    final ({PairedDevice paired, int? code}) claimed;
    try {
      claimed = code == null
          ? (
              paired: await _claimOpen(platform, hash, now, deviceEndpointId),
              code: null,
            )
          : await _claimWith(code, platform, hash, now, deviceEndpointId);
    } on AgentException {
      if (source != null && code != null) await _wrongTry(source, now);
      rethrow;
    }
    final paired = claimed.paired;
    (await _known())[hash] = paired.id!;
    if (paired.way == PairingWay.open) _openHeld = Future.value(true);
    _log('paired a ${platform.name} app (${paired.way.name})');
    _changes.add(null);
    if (claimed.code case final code?) {
      _wrongTries.remove(code);
      _ended.add((code: code, by: platform));
    }
    unawaited(reachNetwork());
    return token;
  });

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
        await PairedDevice.db.count(
          session,
          where: (t) =>
              t.platform.inSet(DevicePlatform.values.where(onPhone).toSet()),
        ) >
        0,
  );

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
        kind: AgentErrorKind.unauthorized,
        message:
            'too many wrong codes: try again in a minute, with the code '
            'this PC shows',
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
      _ended.add((code: code, by: null));
    }
  }

  Future<PairedDevice> _claimOpen(
    DevicePlatform platform,
    String hash,
    DateTime now,
    String? endpointId,
  ) => withSession((session) async {
    if (await _holdsOpen(session)) {
      throw AgentException(
        kind: AgentErrorKind.unauthorized,
        message:
            'another app holds this server\'s first pairing: in your own '
            'terminal, run `ruddr pairing reset`',
      );
    }
    return PairedDevice.db.insertRow(
      session,
      PairedDevice(
        tokenHash: hash,
        way: PairingWay.open,
        platform: platform,
        pairedAt: now,
        endpointId: endpointId,
      ),
    );
  });

  Future<({PairedDevice paired, int? code})> _claimWith(
    String code,
    DevicePlatform platform,
    String hash,
    DateTime now,
    String? endpointId,
  ) => withSession((session) async {
    final row = await PairingCode.db.findFirstRow(
      session,
      where: (t) => t.codeHash.equals(tokenHashOf(typedCode(code))),
    );
    if (row == null || (row.expiresAt?.isBefore(now) ?? false)) {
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
        PairedDevice(
          tokenHash: hash,
          way: row.deviceId == null ? PairingWay.code : PairingWay.pushed,
          platform: platform,
          pairedAt: now,
          endpointId: endpointId,
        ),
        transaction: transaction,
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
      return (paired: paired, code: row.deviceId == null ? row.id : null);
    });
  });

  /// A code that pairs another device once within [codeLife], as
  /// `8Q3-M7T`, for a paired app to show, with the rest of what its QR
  /// carries. Codes past their time go.
  Future<PairingQr> makeCode() async => (await _offer())!.qr;

  /// A code [makeCode] gives, and its row's id, made once its [ticket] is
  /// answered, the tickets asked in the order the codes are: no code pairs,
  /// nor lets a phone through Anywhere, before its QR is whole, so a panel
  /// closed meanwhile leaves none (S480; phone.md, Esc or Cancel ends the
  /// code). Claims and resets never wait on ruddr.sh. None when [wanted]
  /// says, as its ticket is answered, that it's wanted no more.
  Future<({int id, PairingQr qr})?> _offer({bool Function()? wanted}) async {
    final asked = await (ticket?.call() ?? Future<String?>.value());
    return _serial.run(() async {
      if (!(wanted?.call() ?? true)) return null;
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
  /// On your own Wi-Fi): a code for its QR ([makeCode]), then one in place
  /// of each that ends, past its [codeLife] or its wrong tries, the one
  /// before ended; once a phone claims the code shown, `paired` with what
  /// the phone runs on, and the stream ends. A [reset], which unpairs the
  /// app it shows for and ends its code, ends it too; one that can't make
  /// a code ends with the error. Cancelled, it ends the code shown at once.
  /// Your network is let in before its first code, and until it ends or is
  /// cancelled, where the server answers it ([network]); where it can't be,
  /// the stream ends with the error, and no code.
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
      if (await reachNetwork() || !giving) return;
      out.addError(
        AgentException(
          kind: AgentErrorKind.unavailable,
          message:
              'a phone can\'t reach this server on your network: port '
              '${wifi?.port} couldn\'t be opened there',
        ),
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
        ends = Timer(qr.endsAt.difference(_now().toUtc()), () {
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
    final unpaired = await _serial.run(() async {
      final apps = await withSession(
        (session) => session.db.transaction((transaction) async {
          final apps = await PairedDevice.db.deleteWhere(
            session,
            where: (t) => t.id.notEquals(null),
            transaction: transaction,
          );
          await PairingCode.db.deleteWhere(
            session,
            where: (t) => t.id.notEquals(null),
            transaction: transaction,
          );
          await Device.db.updateWhere(
            session,
            columnValues: (t) => [t.pairedDeviceId(null), t.noteKey(null)],
            where: (t) =>
                t.pairedDeviceId.notEquals(null) | t.noteKey.notEquals(null),
            transaction: transaction,
            noReturn: true,
          );
          return apps;
        }),
      );
      _paired = Future.value({});
      _openHeld = Future.value(false);
      _log('reset: ${apps.length} paired apps unpaired');
      _changes.add(null);
      _resets.add(null);
      return apps;
    });
    for (final app in unpaired) {
      try {
        await revoke?.call(app.id!);
      } on Object catch (error) {
        _log('could not close an unpaired app\'s streams: $error');
      }
    }
    // Only now, so that each phone's streams say it's unpaired before your
    // network is shut out.
    unawaited(reachNetwork());
    return unpaired.length;
  }

  /// Whether an app on [platform] is a phone's.
  static bool onPhone(DevicePlatform platform) => switch (platform) {
    DevicePlatform.android || DevicePlatform.iOS => true,
    DevicePlatform.windows ||
    DevicePlatform.macOS ||
    DevicePlatform.linux ||
    DevicePlatform.unknown => false,
  };

  /// Where the app whose call [session] is stands: paired, or how it can
  /// pair. One that names [pushTarget], its FCM token, is a phone, which
  /// waits for a code unless a paired app holds that target; one that
  /// names none is a desktop, which takes the open claim unless it's held.
  /// The open claim is this machine's alone (S446; [fromThisMachine]): to
  /// a desktop calling from elsewhere it reads as held, and it pairs with
  /// a code a paired app made.
  Future<PairingState> stateOf(Session session, {String? pushTarget}) async {
    final app = appOf(session);
    if (app != null && (await _known()).containsValue(app)) {
      return PairingState(stand: PairingStand.paired);
    }
    if (pushTarget == null) {
      return PairingState(
        stand: !fromThisMachine(session) || await _openHeldNow()
            ? PairingStand.held
            : PairingStand.open,
      );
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
  /// changes with a claim or a reset.
  Stream<PairingState> watch(Session session, {String? pushTarget}) {
    late final StreamController<PairingState> out;
    StreamSubscription<void>? changes;
    PairingStand? told;
    var reading = Future<void>.value();
    void read() {
      reading = reading.then((_) async {
        try {
          final now = await stateOf(session, pushTarget: pushTarget);
          if (now.stand != told && !out.isClosed) {
            told = now.stand;
            out.add(now);
          }
        } on Object catch (error) {
          _log('could not read an app\'s pairing: $error');
        }
      });
    }

    out = StreamController<PairingState>(
      onListen: () {
        changes = _changes.stream.listen((_) => read());
        read();
      },
      onCancel: () => changes?.cancel(),
    );
    return out.stream;
  }

  /// Each paired app's id by its token's hash; read again after a read
  /// that failed.
  Future<Map<String, int>> _known() {
    if (_paired case final known?) return known;
    final known = _paired = withSession(
      (session) async => {
        for (final row in await PairedDevice.db.find(session))
          row.tokenHash: row.id!,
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

  /// Stops telling its watchers.
  Future<void> close() async {
    await _changes.close();
    await _ended.close();
    await _resets.close();
  }
}
