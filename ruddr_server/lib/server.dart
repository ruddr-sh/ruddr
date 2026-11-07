import 'package:serverpod/serverpod.dart';

import 'src/generated/endpoints.dart';
import 'src/generated/protocol.dart';
import 'src/loopback.dart';

/// Builds the server and starts it on the loopback only.
///
/// Returns the started [Serverpod], whose API port is `pod.server.port`.
Future<Serverpod> run(List<String> args) async {
  final pod = Serverpod(args, Protocol(), Endpoints());
  await onLoopbackOnly(pod.start);
  return pod;
}
