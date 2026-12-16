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
/// - **A phone** claims with a code pushed to its push target alone
///   ([pushCodes]): at each start, and at a reset, each phone target no
///   paired app registered is pushed a fresh code, in place of the one
///   before; and so is a phone's that waits as it watches ([watch]).
/// - **Another device** claims with a code a paired app made
///   ([makeCode], [pairPhone]), good for [codeLife], with what its QR
///   carries ([PairingQr]): the Wi-Fi listener's port and key ([wifi]),
///   the machine's name ([machineName]) and the server's EndpointId
///   ([endpointId]; S477).
/// - **Claims through the Wi-Fi listener are limited** (S448; SPEC §15):
///   each wrong one counts against every code a paired app made that
///   pairs still, which pairs no more at its [wrongTriesPerCode]th, and
///   against its source, the address the listener sees, which is held off
///   [heldOff] at its [wrongTriesPerSource]th.
/// - **A reset** (`ruddr pairing reset`, yours, in your own terminal)
///   clears every pairing and code, so the open claim is free again: your
///   app claims it at once, and your phone is pushed a fresh code.
///
/// Claims, codes and resets change it one at a time, and its watchers
/// ([watch]) are told after each.
final class Pairing {
  Pairing({
    required this.withSession,
    this.pushCode,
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

  /// Pushes [code] to the phone of [device] (FcmSender.pushPairing);
  /// whether FCM took it. None where the server pushes nothing.
  final Future<bool> Function(Device device, String code)? pushCode;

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
    return token;
  });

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
  Future<PairingQr> makeCode() async => (await _offer()).qr;

  /// A code [makeCode] gives, and its row's id.
  Future<({int id, PairingQr qr})> _offer() => _serial.run(() async {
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
      ),
    );
  });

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

    void next() {
      made = made.then((_) async {
        if (!giving) return;
        final ({int id, PairingQr qr}) offer;
        try {
          offer = await _offer();
        } on Object catch (error) {
          _log('could not make a phone\'s pairing code: $error');
          if (giving) {
            out.addError(error);
            finish();
          }
          return;
        }
        if (!giving) return _end(offer.id);
        shown = offer.id;
        out.add(
          PhonePairingEvent(kind: PhonePairingEventKind.code, code: offer.qr),
        );
        ends?.cancel();
        ends = Timer(offer.qr.endsAt.difference(_now().toUtc()), () {
          if (shown != offer.id) return;
          made = made.then((_) => _end(offer.id));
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
        next();
      },
      onCancel: () async {
        stop();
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
  /// the open claim is free again; and each phone target is pushed a fresh
  /// code ([pushCodes]). Returns how many apps it unpaired.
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
            columnValues: (t) => [t.pairedDeviceId(null)],
            where: (t) => t.pairedDeviceId.notEquals(null),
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
    await pushCodes();
    return unpaired.length;
  }

  /// Pushes a fresh code to each phone target no paired app registered,
  /// in place of the one pushed to it before: at the server's start, and
  /// after a [reset]. One FCM didn't take still pairs, as its push may only
  /// be late; the next start's replaces it.
  Future<void> pushCodes() async => _send(await _codesFor());

  /// A fresh code for each phone target no paired app registered, or for
  /// [only] that target, each in place of the one made for it before.
  Future<List<(Device, String)>> _codesFor({String? only}) async {
    if (pushCode == null) return const [];
    try {
      return await _serial.run(
        () => withSession((session) async {
          final targets = [
            for (final target in await Device.db.find(
              session,
              where: (t) => only == null
                  ? t.pairedDeviceId.equals(null)
                  : t.pairedDeviceId.equals(null) & t.fcmToken.equals(only),
            ))
              if (onPhone(target.platform)) target,
          ];
          if (targets.isEmpty) return const <(Device, String)>[];
          return session.db.transaction((transaction) async {
            final codes = <(Device, String)>[];
            for (final target in targets) {
              // Never typed: as long as a token.
              final code = _letters(43);
              await PairingCode.db.deleteWhere(
                session,
                where: (t) => t.deviceId.equals(target.id),
                transaction: transaction,
              );
              await PairingCode.db.insertRow(
                session,
                PairingCode(codeHash: tokenHashOf(code), deviceId: target.id),
                transaction: transaction,
              );
              codes.add((target, code));
            }
            return codes;
          });
        }),
      );
    } on Object catch (error) {
      _log('could not make the phones\' pairing codes: $error');
      return const [];
    }
  }

  /// Pushes each of [codes] to its phone.
  Future<void> _send(List<(Device, String)> codes) async {
    final push = pushCode;
    if (push == null) return;
    for (final (target, code) in codes) {
      final bool took;
      try {
        took = await push(target, code);
      } on Object catch (error) {
        _log('could not push a phone\'s pairing code: $error');
        continue;
      }
      if (!took) {
        _log('a phone\'s pairing code wasn\'t pushed: the next start tries');
      }
    }
  }

  /// Whether an app on [platform] is a phone's, which pairs by a push.
  static bool onPhone(DevicePlatform platform) => switch (platform) {
    DevicePlatform.android || DevicePlatform.iOS => true,
    DevicePlatform.windows ||
    DevicePlatform.macOS ||
    DevicePlatform.linux ||
    DevicePlatform.unknown => false,
  };

  /// Where the app whose call [session] is stands: paired, or how it can
  /// pair. One that names [pushTarget], its FCM token, is a phone, which
  /// waits for its code unless a paired app holds that target; one that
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
  /// changes with a claim or a reset. A phone that waits, naming its
  /// [pushTarget], is pushed a fresh code as it opens the watch, ahead of
  /// its first state: an older build of its app drops the one its server
  /// pushed at its start, and the phone, updated since, waits for this one.
  Stream<PairingState> watch(Session session, {String? pushTarget}) {
    late final StreamController<PairingState> out;
    StreamSubscription<void>? changes;
    PairingStand? told;
    var reading = Future<void>.value();
    void read() {
      reading = reading.then((_) async {
        try {
          final now = await stateOf(session, pushTarget: pushTarget);
          if (told == null &&
              pushTarget != null &&
              now.stand == PairingStand.waiting) {
            unawaited(_send(await _codesFor(only: pushTarget)));
          }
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

  /// Stops telling its watchers.
  Future<void> close() async {
    await _changes.close();
    await _ended.close();
    await _resets.close();
  }
}
