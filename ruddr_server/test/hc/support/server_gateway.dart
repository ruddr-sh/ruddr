import 'package:hc_client/hc_client.dart';
import 'package:ruddr_server/src/agents/server_hc.dart';
import 'package:test/test.dart';

/// The server's gateway to the core at [socketPath], a scratch core's or a
/// proxy's in front of one, as the server follows hc ([ServerGateway]),
/// retrying within half a second; the test's teardown stops following it.
HcGateway serverGateway(String socketPath) {
  final following = ServerGateway.follow(
    socketPath,
    backoff: (
      min: const Duration(milliseconds: 50),
      max: const Duration(milliseconds: 500),
    ),
  );
  addTearDown(following.close);
  return following.gateway;
}
