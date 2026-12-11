import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:ruddr_cloud_client/ruddr_cloud_client.dart' as cloud;
import 'package:ruddr_pass/ruddr_pass.dart';

import '../generated/protocol.dart';
import '../kept_then_told.dart';
import '../serial.dart';
import '../whole_file.dart';

/// This machine's Ruddr account (S418; payments.md, Signing in and the
/// pass): its sign-in through its owner's browser, and the pass it keeps.
///
/// - **Signing in** ([signIn]) asks Ruddr's cloud for a sign-in of this
///   machine ([machineId], [name]), whose link the app opens and shows to
///   copy. The server then collects it with its secret each
///   [collectEvery] until the browser finished it, or the app cancelled it
///   ([cancel]); it ends, signed out, as its link ends, whatever the cloud
///   answered. Nothing listens on a port.
/// - **What it keeps,** once collected: the credential it calls the cloud
///   with and the pass, in its file in [folder] ([fileName]), the folder
///   and the file readable by you alone. The credential reaches the
///   cloud's `machine` calls alone: it is never logged, nor in a command
///   line, nor in what the app reads ([watch]); nor is the secret. A
///   failure is logged by its kind alone, never by what the cloud answered.
/// - **The pass** is renewed through the cloud right after signing in,
///   then [renewEvery] after the last renewal that went through; one that
///   failed, as with the cloud unreachable, is tried again [retryAfter]
///   later. It is kept while [check] accepts it, signed by a key the server
///   knows, for this machine, and not ended, and while it names the
///   account the machine signed in to; it's dropped as it ends, whatever
///   the cloud is doing. A renewal that answers none, as while the account
///   holds nothing, leaves none; one refused is not kept, the one before it
///   staying.
/// - **Signing out** ([signOut]) tells the cloud, then forgets the
///   credential and the pass, even when the cloud can't be reached. A
///   renewal the cloud refuses the credential for forgets them too, as the
///   cloud says to sign in again.
///
/// Where the machine stands changes at once, and the app's [watch] tells
/// it then; nothing waits on the cloud to change it. What the cloud answers
/// is taken only while the machine stands where it asked from: an answer
/// to a sign-in cancelled or ended since, or to a credential forgotten
/// since, is dropped. The file is written one write after another, each
/// writing where the machine stands as it runs. Nothing is gated by the
/// pass yet.
final class CloudAccount {
  CloudAccount({
    required this.client,
    required this.folder,
    required this.machineId,
    required this.name,
    PassCheck? check,
    DateTime Function()? now,
    Timer Function(Duration after, void Function() then)? timer,
    this.collectEvery = const Duration(seconds: 3),
    this.renewEvery = const Duration(days: 1),
    this.retryAfter = const Duration(hours: 1),
    void Function(String message)? log,
  }) : check = check ?? const PassCheck(),
       _now = now ?? DateTime.now,
       _timer = timer ?? Timer.new,
       _log = log ?? ((_) {});

  /// Ruddr's cloud's client, at the address ThisMachine.cloud names.
  final cloud.Client client;

  /// The folder its file is kept in, in the server's data folder.
  final String folder;

  /// This machine's id for the cloud (MachineId.read); null when it
  /// couldn't be read, which no sign-in starts without.
  final Future<String?> Function() machineId;

  /// This machine's name, as the network knows it (ThisMachine.host),
  /// which the sign-in's page shows.
  final String name;

  /// The check each pass is kept by, against the cloud's public keys.
  final PassCheck check;

  /// How long the server waits between two collects of its sign-in.
  final Duration collectEvery;

  /// How long after a renewal that went through the next is due.
  final Duration renewEvery;

  /// How long after a renewal that failed it's tried again.
  final Duration retryAfter;

  final DateTime Function() _now;
  final Timer Function(Duration after, void Function() then) _timer;
  final void Function(String message) _log;

  /// The file the credential and the pass are kept in, in [folder].
  static const fileName = 'account.json';

  String get _file => '$folder/$fileName';

  /// The file's writes, one after another.
  final _writes = Serial();
  final _changes = StreamController<RuddrAccount>.broadcast();
  _Stage _stage = const _SignedOut();
  RuddrAccount _shown = const _SignedOut().wire;
  final _timers = <Timer>[];
  Future<String>? _starting;

  /// The credentials whose renewal is under way: one at a time for each.
  final _renewing = <String>{};
  var _closed = false;

  /// Reads what was kept, as the server starts: the account signed in, its
  /// pass kept while it's accepted, and its renewal due as it was, or now
  /// when that's past. With nothing kept, it's signed out.
  Future<void> start() async {
    final kept = await _readKept();
    if (kept == null) return;
    final pass = kept.pass == null
        ? null
        : await _accepted(kept.pass!, kept.account);
    _enter(
      _SignedIn(
        credential: kept.credential,
        account: kept.account,
        pass: pass,
        renewAt: kept.renewAt,
      ),
    );
    await written;
  }

  /// Done once its file holds where the machine stands now.
  Future<void> get written => _writes.idle;

  /// Where the machine stands now, then again at each change.
  Stream<RuddrAccount> watch() =>
      keptThenTold(snapshot: () => _shown, told: [_changes.stream]);

  /// Starts signing the machine in, as the app asks: the link its browser
  /// opens, which [watch] gives too, with when it ends. A sign-in under way
  /// gives its own link again.
  ///
  /// Throws [AgentException]: `invalid` while it's signed in, or when the
  /// cloud refused it, in its words; `unavailable` when the machine's id
  /// couldn't be read, or the cloud couldn't be reached.
  Future<String> signIn() async {
    switch (_stage) {
      case _SigningIn(:final link):
        return link;
      case _SignedIn():
        throw AgentException(
          kind: AgentErrorKind.invalid,
          message: 'this machine is signed in already: sign out first',
        );
      case _SignedOut():
        return _starting ??= _start().whenComplete(() => _starting = null);
    }
  }

  Future<String> _start() async {
    final id = await machineId();
    if (id == null) {
      throw AgentException(
        kind: AgentErrorKind.unavailable,
        message: 'this machine\'s id couldn\'t be read, so it can\'t sign in',
      );
    }
    final cloud.MachineSignInStarted started;
    try {
      started = await client.machineSignIn.start(machineId: id, name: name);
    } on cloud.MachineSignInRefused catch (refused) {
      throw AgentException(
        kind: AgentErrorKind.invalid,
        message: _wordsOf(refused.reason),
      );
    } on Object catch (error) {
      _log('a sign-in couldn\'t start: ${_why(error)}');
      throw AgentException(
        kind: AgentErrorKind.unavailable,
        message: 'Ruddr\'s cloud can\'t be reached: try again',
      );
    }
    _enter(
      _SigningIn(
        link: started.link,
        endsAt: started.endsAt,
        secret: started.secret,
      ),
    );
    return started.link;
  }

  /// Cancels the sign-in under way, as the app asks: the machine is signed
  /// out, and nothing is kept. Nothing happens while none is.
  Future<void> cancel() async {
    if (_stage is _SigningIn) {
      _log('the sign-in was cancelled');
      _enter(const _SignedOut());
    }
  }

  /// Signs the machine out, as the app asks: the cloud is told, then the
  /// credential and the pass are forgotten, even when it can't be reached.
  /// A sign-in under way is cancelled. Nothing happens while signed out.
  Future<void> signOut() async {
    switch (_stage) {
      case _SignedOut():
        return;
      case _SigningIn():
        await cancel();
      case _SignedIn(:final credential):
        try {
          await client.machine.signOut(credential: credential);
        } on cloud.MachineCredentialRefused {
          // The cloud knew it no more: signed out there already.
        } on Object catch (error) {
          _log(
            'Ruddr\'s cloud couldn\'t be told of the sign-out '
            '(${_why(error)}): the machine forgets its sign-in all the same',
          );
        }
        await _forget(credential, 'signed out');
    }
  }

  /// Stops its timers and its client, and ends every [watch].
  Future<void> close() async {
    _closed = true;
    _cancelTimers();
    await _writes.idle;
    client.close();
    await _changes.close();
  }

  /// Makes [stage] where the machine stands, at once: its timers set for
  /// it, its file written as it stands, and the app told when what it reads
  /// changed.
  void _enter(_Stage stage) {
    if (_closed) return;
    final before = _stage;
    _stage = stage;
    _cancelTimers();
    switch (stage) {
      case _SignedOut():
        break;
      case final _SigningIn signingIn:
        _at(_now().add(collectEvery), () => _collect(signingIn));
        _at(signingIn.endsAt, () => _ends(signingIn));
      case final _SignedIn signedIn:
        _at(signedIn.renewAt, _renew);
        if (signedIn.pass case final pass?) {
          _at(pass.endsAt, () => _passEnds(pass));
        }
    }
    if (!identical(stage, before)) unawaited(_write());
    final wire = stage.wire;
    if (wire.toString() != _shown.toString()) {
      _shown = wire;
      _changes.add(wire);
    }
  }

  /// Runs [work] at [at], or at once when that's past.
  void _at(DateTime at, FutureOr<void> Function() work) {
    final after = at.difference(_now());
    _timers.add(
      _timer(after.isNegative ? Duration.zero : after, () {
        unawaited(
          Future.sync(work).catchError((Object error) {
            _log('the account\'s work failed: ${_why(error)}');
          }),
        );
      }),
    );
  }

  void _cancelTimers() {
    for (final timer in _timers) {
      timer.cancel();
    }
    _timers.clear();
  }

  /// Ends [signingIn] as its link ends, unfinished, when it's still under
  /// way.
  void _ends(_SigningIn signingIn) {
    if (!identical(_stage, signingIn)) return;
    _log('the sign-in\'s link ended unfinished');
    _enter(const _SignedOut());
  }

  /// Collects [signingIn]: not yet, until its browser finished it; then
  /// keeps its credential and its pass, signed in, and renews the pass at
  /// once. One the cloud knows no more ends, signed out; one whose collect
  /// failed, whatever the cloud answered, is collected again
  /// [collectEvery] later, until its link ends.
  Future<void> _collect(_SigningIn signingIn) async {
    final cloud.MachineSignInCollected? collected;
    try {
      collected = await client.machineSignIn.collect(secret: signingIn.secret);
    } on Object catch (error) {
      if (!identical(_stage, signingIn)) return;
      _log('the sign-in couldn\'t be collected now: ${_why(error)}');
      _enter(signingIn);
      return;
    }
    if (!identical(_stage, signingIn)) return;
    switch (collected) {
      case null:
        _log('the sign-in ended unfinished');
        _enter(const _SignedOut());
      case cloud.MachineSignInCollected(
        finished: true,
        :final credential?,
        :final account?,
        :final pass,
      ):
        final accepted = pass == null ? null : await _accepted(pass, account);
        if (!identical(_stage, signingIn)) return;
        _log('signed in to Ruddr\'s account ${account.uuid}');
        _enter(
          _SignedIn(
            credential: credential,
            account: account,
            pass: accepted,
            renewAt: _now(),
          ),
        );
      case cloud.MachineSignInCollected():
        _enter(signingIn);
    }
  }

  /// Renews the pass of the machine signed in: the cloud's new one kept
  /// while it's accepted, none while its account holds nothing; the next
  /// due [renewEvery] from now. One that failed is tried again [retryAfter]
  /// later; one the cloud refused the credential for forgets the sign-in.
  /// What the cloud answers counts only while the same credential is held:
  /// the machine may have signed out, or its pass ended, meanwhile. A
  /// credential's renewal under way is its only one, which sets its next
  /// as it ends; another credential's, as after signing out and in again,
  /// goes on beside it.
  Future<void> _renew() async {
    final asked = _stage;
    if (asked is! _SignedIn || !_renewing.add(asked.credential)) return;
    try {
      final String? token;
      try {
        token = await client.machine.renewPass(credential: asked.credential);
      } on cloud.MachineCredentialRefused {
        await _forget(
          asked.credential,
          'Ruddr\'s cloud no longer knows this machine\'s sign-in: signed '
          'out, to sign in again',
        );
        return;
      } on Object catch (error) {
        if (_heldNow(asked.credential) case final now?) {
          _log(
            'the pass couldn\'t be renewed now: ${_why(error)}; tried again',
          );
          _enter(now.copy(renewAt: _now().add(retryAfter)));
        }
        return;
      }
      final renewed = token == null
          ? null
          : await _accepted(token, asked.account);
      final now = _heldNow(asked.credential);
      if (now == null) return;
      if (token == null) _log('the account holds nothing: no pass is kept');
      _enter(
        now.copy(
          pass: token == null ? null : renewed ?? now.pass,
          renewAt: _now().add(renewEvery),
        ),
      );
    } finally {
      _renewing.remove(asked.credential);
    }
  }

  /// Drops [pass], which ended, while it's the one held.
  void _passEnds(_KeptPass pass) {
    if (_stage case final _SignedIn signedIn
        when identical(signedIn.pass, pass)) {
      _log('the pass ended');
      _enter(signedIn.copy(pass: null));
    }
  }

  /// Where the machine stands while it holds [credential]; null once it
  /// doesn't.
  _SignedIn? _heldNow(String credential) => switch (_stage) {
    final _SignedIn signedIn when signedIn.credential == credential => signedIn,
    _ => null,
  };

  /// [token]'s pass, read, when [check] accepts it for this machine now and
  /// it names [account]; null, and why logged, when it's refused.
  Future<_KeptPass?> _accepted(String token, cloud.UuidValue account) async {
    final id = await machineId();
    if (id == null) return null;
    final Pass pass;
    try {
      pass = check.check(token, machine: id, at: _now());
    } on PassRefused catch (refused) {
      _log('a pass was refused, and isn\'t kept: ${refused.why.name}');
      return null;
    }
    if (pass.account != account.uuid) {
      _log('a pass was refused, and isn\'t kept: otherAccount');
      return null;
    }
    return _KeptPass(token, pass);
  }

  /// Forgets [credential] and its pass, while it's the one held: the
  /// machine signed out, as [why] says in the log, and its file gone.
  Future<void> _forget(String credential, String why) async {
    if (_heldNow(credential) == null) return;
    _log(why);
    _enter(const _SignedOut());
    await written;
  }

  /// Writes the file as the machine stands once its turn comes: its
  /// sign-in, readable by you alone; or none while signed out, nor while
  /// signing in, whose secret is never kept, so a restart then is signed
  /// out. One that couldn't be written or removed is logged.
  Future<void> _write() => _writes.run(() async {
    try {
      switch (_stage) {
        case _SignedIn(
          :final credential,
          :final account,
          :final pass,
          :final renewAt,
        ):
          await writeFileWhole(
            _file,
            jsonEncode({
              'credential': credential,
              'account': account.uuid,
              'pass': pass?.token,
              'renewAt': renewAt.toUtc().toIso8601String(),
            }),
            yoursAlone: true,
          );
        case _SignedOut() || _SigningIn():
          await File(_file).delete();
      }
    } on PathNotFoundException {
      // Nothing was kept.
    } on FileSystemException catch (error) {
      _log('the sign-in\'s file couldn\'t be written: ${error.message}');
    }
  });

  /// What its file keeps; null with none, and for one that can't be read,
  /// which is logged.
  Future<_Kept?> _readKept() async {
    final String text;
    try {
      text = await File(_file).readAsString();
    } on PathNotFoundException {
      return null;
    } on FileSystemException catch (error) {
      _log('the sign-in\'s file can\'t be read: ${error.message}');
      return null;
    }
    try {
      return switch (jsonDecode(text)) {
        {
          'credential': final String credential,
          'account': final String account,
          'pass': final String? pass,
          'renewAt': final String renewAt,
        } =>
          _Kept(
            credential: credential,
            account: cloud.UuidValue.fromString(account),
            pass: pass,
            renewAt: DateTime.parse(renewAt),
          ),
        _ => throw const FormatException('not a sign-in'),
      };
    } on FormatException {
      _log('the sign-in\'s file holds no sign-in: signed out');
      return null;
    }
  }

  /// What a failure of a call to the cloud was, by its kind alone: never
  /// its message, which can hold what the cloud answered.
  static String _why(Object error) => switch (error) {
    cloud.ServerpodClientNetworkException() => 'the cloud couldn\'t be reached',
    cloud.ServerpodClientHttpException(:final statusCode) =>
      'the cloud answered $statusCode',
    cloud.SerializableException() =>
      'the cloud refused it (${error.runtimeType})',
    _ => 'its answer couldn\'t be read (${error.runtimeType})',
  };

  static String _wordsOf(cloud.MachineSignInRefusal reason) => switch (reason) {
    cloud.MachineSignInRefusal.tooManyAttempts =>
      'Ruddr\'s cloud took too many sign-ins from this address: try '
          'again later',
    cloud.MachineSignInRefusal.invalidMachine =>
      'Ruddr\'s cloud doesn\'t take this machine\'s name',
    _ => 'Ruddr\'s cloud refused the sign-in (${reason.name})',
  };
}

/// What the file keeps.
final class _Kept {
  const _Kept({
    required this.credential,
    required this.account,
    required this.pass,
    required this.renewAt,
  });

  final String credential;
  final cloud.UuidValue account;
  final String? pass;
  final DateTime renewAt;
}

/// A pass kept: as the cloud signed it, and as the check read it.
final class _KeptPass {
  const _KeptPass(this.token, this.read);

  final String token;
  final Pass read;

  DateTime get endsAt => read.endsAt;
}

/// Where the machine stands.
sealed class _Stage {
  const _Stage();

  /// What the app reads of it.
  RuddrAccount get wire;
}

final class _SignedOut extends _Stage {
  const _SignedOut();

  @override
  RuddrAccount get wire => RuddrAccount(stage: RuddrAccountStage.signedOut);
}

final class _SigningIn extends _Stage {
  const _SigningIn({
    required this.link,
    required this.endsAt,
    required this.secret,
  });

  final String link;
  final DateTime endsAt;

  /// What it's collected with, which nothing else is given.
  final String secret;

  @override
  RuddrAccount get wire => RuddrAccount(
    stage: RuddrAccountStage.signingIn,
    link: link,
    linkEndsAt: endsAt,
  );
}

final class _SignedIn extends _Stage {
  const _SignedIn({
    required this.credential,
    required this.account,
    required this.pass,
    required this.renewAt,
  });

  /// What it calls the cloud's `machine` calls with, which nothing else
  /// is given.
  final String credential;

  /// The account it signed in to, which every pass it keeps names.
  final cloud.UuidValue account;
  final _KeptPass? pass;

  /// When its next renewal is due.
  final DateTime renewAt;

  _SignedIn copy({Object? pass = _same, DateTime? renewAt}) => _SignedIn(
    credential: credential,
    account: account,
    pass: identical(pass, _same) ? this.pass : pass as _KeptPass?,
    renewAt: renewAt ?? this.renewAt,
  );

  @override
  RuddrAccount get wire => RuddrAccount(
    stage: RuddrAccountStage.signedIn,
    account: account,
    plan: pass?.read.plan.name,
    email: pass?.read.email,
    until: pass?.endsAt,
  );
}

const _same = Object();
