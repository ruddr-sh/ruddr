import 'package:ruddr_server/src/generated/endpoints.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/loopback.dart';
import 'package:serverpod/serverpod.dart';

/// Exercises the same startup and loopback wrapper as bin/main.dart, with an
/// actual web route: configuration alone does not activate Serverpod's web app.
Future<void> main(List<String> args) async {
  final pod = Serverpod(
    args,
    Protocol(),
    Endpoints(),
    configOverride: onDartIo,
  );
  pod.webServer.addRoute(_ProbeRoute());

  await onLoopbackOnly(pod.start);
}

class _ProbeRoute extends Route {
  @override
  Future<Response> handleCall(Session session, Request request) async {
    return Response.ok(body: Body.fromString('ruddr test'));
  }
}
