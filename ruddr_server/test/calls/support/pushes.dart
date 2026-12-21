import 'dart:io';

import 'package:ruddr_cloud_client/ruddr_cloud_client.dart' as cloud;
import 'package:ruddr_server/src/agents/agent_service.dart' show WithSession;
import 'package:ruddr_server/src/calls/devices.dart';
import 'package:ruddr_server/src/calls/fcm_sender.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/team/tokens.dart' show tokenHashOf;
import 'package:serverpod/serverpod.dart' show Session;
import 'package:test/test.dart';

/// The devices kept in the test's database.
Devices devicesOn(Session Function() session) =>
    Devices(withSession: _withSession(session));

WithSession _withSession(Session Function() session) =>
    <T>(action) => action(session());

/// Keeps the paired app [id], a phone's, as its pairing keeps it (S269):
/// the app a register in your voice names, which is taken while it stands
/// (S449).
Future<void> pairedPhone(Session session, {required int id}) async {
  await PairedDevice.db.insertRow(
    session,
    PairedDevice(
      id: id,
      tokenHash: tokenHashOf('the-token-of-app-$id'),
      way: PairingWay.code,
      platform: DevicePlatform.android,
      pairedAt: DateTime.utc(2026, 12, 1),
    ),
  );
}

/// A sender pushing to [devices] through [relay] (S449), adding what it
/// logs to [log]; closed after the test or group. It tries again at once
/// unless [backoff] says otherwise.
FcmSender senderThrough(
  Future<cloud.PushAnswer> Function(
    String token,
    String note,
    cloud.PushKind kind,
  )
  relay, {
  required Devices devices,
  required List<String> log,
  Duration Function(int retry)? backoff,
}) {
  final sender = FcmSender(
    devices: devices,
    relay: relay,
    backoff: backoff ?? (_) => Duration.zero,
    log: log.add,
  );
  addTearDown(sender.close);
  return sender;
}

/// What [run] gave, with the path of every file it made a [File] of, and
/// every address it opened a request to through dart:io, in order.
Future<({T result, List<String> files, List<Uri> addresses})> watched<T>(
  Future<T> Function() run,
) async {
  final files = <String>[];
  final addresses = <Uri>[];
  final result = await IOOverrides.runWithIOOverrides(
    () => HttpOverrides.runWithHttpOverrides(run, _Addresses(addresses)),
    _Files(files),
  );
  return (result: result, files: files, addresses: addresses);
}

final class _Files extends IOOverrides {
  _Files(this._made);

  final List<String> _made;

  @override
  File createFile(String path) {
    _made.add(path);
    return super.createFile(path);
  }
}

/// Each request dart:io's HttpClient opens asks where its proxy is.
final class _Addresses extends HttpOverrides {
  _Addresses(this._opened);

  final List<Uri> _opened;

  @override
  String findProxyFromEnvironment(Uri url, Map<String, String>? environment) {
    _opened.add(url);
    return super.findProxyFromEnvironment(url, environment);
  }
}
