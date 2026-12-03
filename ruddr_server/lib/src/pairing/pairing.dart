import 'dart:async';
import 'dart:math';

import 'package:serverpod/serverpod.dart'
    show AuthenticationInfo, Scope, Session;

import '../agents/agent_service.dart' show WithSession;
import '../generated/protocol.dart';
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
///   [reset].
/// - **A phone** claims with a code pushed to its push target alone
///   ([pushCodes]): at each start, and at a reset, each phone target no
///   paired app registered is pushed a fresh code, in place of the one
///   before; and so is a phone's that waits as it watches ([watch]).
/// - **Another device** claims with a code a paired app made
///   ([makeCode]), good for [codeLife].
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

  /// The letters a code is drawn from: none that reads as another (0 and
  /// O, 1, I and L), as you type the one a paired app shows.
  static const codeLetters = '23456789ABCDEFGHJKMNPQRSTUVWXYZ';

  final WithSession withSession;

  /// Pushes [code] to the phone of [device] (FcmSender.pushPairing);
  /// whether FCM took it. None where the server pushes nothing.
  final Future<bool> Function(Device device, String code)? pushCode;

  final Random _random;
  final DateTime Function() _now;
  final void Function(String message) _log;
  final _serial = Serial();
  final _changes = StreamController<void>.broadcast(sync: true);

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
  /// only its hash.
  ///
  /// Throws [AgentException] `unauthorized` when the open claim is held,
  /// or the code pairs nothing: wrong, used, replaced or past its time.
  Future<String> claim(DevicePlatform platform, {String? code}) =>
      _serial.run(() async {
        final token = newTokenSecret(_random);
        final hash = tokenHashOf(token);
        final now = _now().toUtc();
        final paired = code == null
            ? await _claimOpen(platform, hash, now)
            : await _claimWith(code, platform, hash, now);
        (await _known())[hash] = paired.id!;
        if (paired.way == PairingWay.open) _openHeld = Future.value(true);
        _log('paired a ${platform.name} app (${paired.way.name})');
        _changes.add(null);
        return token;
      });

  Future<PairedDevice> _claimOpen(
    DevicePlatform platform,
    String hash,
    DateTime now,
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
      ),
    );
  });

  Future<PairedDevice> _claimWith(
    String code,
    DevicePlatform platform,
    String hash,
    DateTime now,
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
      return paired;
    });
  });

  /// A code that pairs another device once within [codeLife], as
  /// `8Q3-M7T`, for a paired app to show. Codes past their time go.
  Future<String> makeCode() => _serial.run(() async {
    final code = _letters(6);
    final now = _now().toUtc();
    await withSession((session) async {
      await PairingCode.db.deleteWhere(
        session,
        where: (t) => t.expiresAt < now,
      );
      await PairingCode.db.insertRow(
        session,
        PairingCode(codeHash: tokenHashOf(code), expiresAt: now.add(codeLife)),
      );
    });
    return '${code.substring(0, 3)}-${code.substring(3)}';
  });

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
  Future<PairingState> stateOf(Session session, {String? pushTarget}) async {
    final app = appOf(session);
    if (app != null && (await _known()).containsValue(app)) {
      return PairingState(stand: PairingStand.paired);
    }
    if (pushTarget == null) {
      return PairingState(
        stand: await _openHeldNow() ? PairingStand.held : PairingStand.open,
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
  Future<void> close() => _changes.close();
}
