import 'dart:convert';
import 'dart:io';

import 'package:iroh_flutter/iroh_flutter.dart';

import '../support/served_endpoint.dart';

/// The server's endpoint of `DirectServer` (test/support), at no relay.
/// [arguments] is iroh's library. It tells its EndpointId and where a phone
/// here reaches it, and ends as its input does.
Future<void> main(List<String> arguments) async {
  await Iroh.init(libraryPath: arguments.single);
  final endpoint = ServedEndpoint(
    await ServedEndpoint.binds(relays: const []),
    // Nothing: no phone sends anything on a stream it opens there.
    behind: 0,
  );
  stdout.writeln(
    jsonEncode({'id': endpoint.id, 'at': endpoint.direct.directs.single}),
  );
  await stdin.drain<void>();
  exit(0);
}
