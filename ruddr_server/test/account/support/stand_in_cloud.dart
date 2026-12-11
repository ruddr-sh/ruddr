import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:ruddr_cloud_client/ruddr_cloud_client.dart' as cloud;
import 'package:ruddr_pass/ruddr_pass.dart';
import 'package:test/test.dart';

/// Ruddr's cloud, stood in for the account's tests (S418; mechanics only):
/// an HTTP server on a free port of 127.0.0.1 that answers the calls
/// ruddr_cloud_client makes of the cloud's machine endpoints, in the
/// client's own encoding, as ruddr_cloud_server's machines.dart answers
/// them, with no database. It holds one sign-in at a time, whose link lasts
/// 15 minutes on the test's clock ([now]), and signs each pass for 14 days
/// from then, for the account its browser finished it for, with [key]
/// unless [signer] names another. Its `machine` calls take the credential
/// its collect gave alone, as the cloud's do. What it was asked is in
/// [calls], [starts] and [credentials].
final class StandInCloud {
  StandInCloud._(this._server, {required this.now, required this.key});

  /// One on a free port, stopped after the test that made it.
  static Future<StandInCloud> start({
    required DateTime Function() now,
    required PassSigningKey key,
  }) async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    final cloud = StandInCloud._(server, now: now, key: key);
    server.listen(cloud._answer);
    addTearDown(cloud.stop);
    return cloud;
  }

  final HttpServer _server;

  /// The test's clock.
  final DateTime Function() now;

  /// The key it signs passes with.
  final PassSigningKey key;

  /// Its address, as ThisMachine.cloud gives one.
  String get address => 'http://127.0.0.1:${_server.port}/';

  /// The link a sign-in it starts answers with.
  static const link = 'https://ruddr.sh/sign-in#a-sign-in-token';

  /// The secret a sign-in it starts answers with.
  static const secret = 'a-sign-in-secret';

  /// How long a sign-in's link lasts, as the cloud's.
  static const signInLasts = Duration(minutes: 15);

  /// How long a pass lasts, as the cloud's.
  static const passLasts = Duration(days: 14);

  /// Each call it was asked, as `endpoint.method`, in order, those it
  /// didn't answer while [reachable] was false among them.
  final calls = <String>[];

  /// Each sign-in it started, by the machine's id and name.
  final starts = <({String machineId, String name})>[];

  /// The credential each of the `machine` calls carried, in order.
  final credentials = <String>[];

  /// The plan the account holds, which its passes name; none while it
  /// holds nothing, and its passes are none.
  Plan? holding;

  /// The email its passes name; none, as a pass the cloud signed before
  /// its passes named one.
  String? email;

  /// The key its passes are signed with: [key] unless it names another.
  PassSigningKey? signer;

  /// The machine its passes name: the one signed in unless it names
  /// another.
  String? passMachine;

  /// The account its passes name: the one signed in unless it names
  /// another.
  String? passAccount;

  /// What each call is answered with while set, whatever it asks: the
  /// status, and the body, as a cloud's server that fails answers.
  ({int status, String body})? failure;

  /// Whether each collect is answered with a credential that isn't a
  /// string, which the client can't read.
  var malformedCollects = false;

  /// While set, each renewal waits for it to complete before it's
  /// answered.
  Completer<void>? renewalsHeld;

  /// Whether it refuses every credential, as one no machine's.
  var refusesCredentials = false;

  /// Whether it answers: while false, each call's connection is cut, as
  /// with no network.
  var reachable = true;

  DateTime? _endsAt;
  String? _machine;
  ({String credential, cloud.UuidValue account})? _finished;
  ({String credential, cloud.UuidValue account})? _collected;

  /// Finishes the sign-in under way as its browser does, for [account]:
  /// its next collect gives [credential], and the pass its holding makes.
  void finish({required String credential, required cloud.UuidValue account}) {
    _finished = (credential: credential, account: account);
  }

  /// The pass it signs now for [machine] and [account], or none while it
  /// holds nothing.
  String? passFor(String machine, cloud.UuidValue account) => switch (holding) {
    null => null,
    final plan => (signer ?? key).sign(
      account: passAccount ?? account.uuid,
      email: email,
      machine: passMachine ?? machine,
      plan: plan,
      issuedAt: now(),
      endsAt: now().add(passLasts),
    ),
  };

  /// Stops it: each call after is refused.
  Future<void> stop() => _server.close(force: true);

  Future<void> _answer(HttpRequest request) async {
    final call = request.uri.path.substring(1).replaceAll('/', '.');
    final arguments =
        jsonDecode(await utf8.decodeStream(request)) as Map<String, dynamic>;
    calls.add(call);
    if (!reachable) {
      (await request.response.detachSocket()).destroy();
      return;
    }
    if (arguments['credential'] case final String credential) {
      credentials.add(credential);
    }
    if (failure case (:final status, :final body)) {
      request.response
        ..statusCode = status
        ..write(body);
      await request.response.close();
      return;
    }
    if (call == 'machine.renewPass') await renewalsHeld?.future;
    final Object? answer;
    try {
      answer = switch (call) {
        'machineSignIn.start' => _start(arguments),
        'machineSignIn.collect' when malformedCollects => {
          'finished': true,
          'credential': 42,
        },
        'machineSignIn.collect' => _collect(arguments),
        'machine.renewPass' => _holding(
          arguments,
          (collected) => passFor(_machine!, collected.account),
        ),
        'machine.signOut' => _holding(arguments, (_) {
          _collected = null;
          return null;
        }),
        _ => throw StateError('the stand-in has no $call'),
      };
    } on cloud.MachineCredentialRefused catch (refused) {
      request.response
        ..statusCode = HttpStatus.badRequest
        ..write(cloud.Protocol().encodeWithType(refused));
      await request.response.close();
      return;
    }
    request.response
      ..headers.contentType = ContentType.json
      ..write(cloud.SerializationManager.encode(answer));
    await request.response.close();
  }

  cloud.MachineSignInStarted _start(Map<String, dynamic> arguments) {
    starts.add((
      machineId: arguments['machineId'] as String,
      name: arguments['name'] as String,
    ));
    _machine = arguments['machineId'] as String;
    _endsAt = now().add(signInLasts);
    _finished = null;
    return cloud.MachineSignInStarted(
      link: link,
      secret: secret,
      endsAt: _endsAt!,
    );
  }

  cloud.MachineSignInCollected? _collect(Map<String, dynamic> arguments) {
    final endsAt = _endsAt;
    if (arguments['secret'] != secret ||
        endsAt == null ||
        !now().isBefore(endsAt)) {
      return null;
    }
    final finished = _finished;
    if (finished == null) return cloud.MachineSignInCollected(finished: false);
    _endsAt = null;
    _collected = finished;
    return cloud.MachineSignInCollected(
      finished: true,
      credential: finished.credential,
      account: finished.account,
      pass: passFor(_machine!, finished.account),
    );
  }

  /// [answer]'s for the sign-in collected, for a call that carries its
  /// credential; refused for any other, and for every one while it
  /// [refusesCredentials].
  Object? _holding(
    Map<String, dynamic> arguments,
    Object? Function(({String credential, cloud.UuidValue account})) answer,
  ) {
    final collected = _collected;
    if (refusesCredentials ||
        collected == null ||
        arguments['credential'] != collected.credential) {
      throw cloud.MachineCredentialRefused(
        message: 'This credential is no machine\'s: sign in again.',
      );
    }
    return answer(collected);
  }
}
