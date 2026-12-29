import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:iroh_flutter/iroh_flutter.dart';
import 'package:ruddr_client/socket_pass.dart';

import '../support/served_endpoint.dart';

/// The server's endpoint of `RelayedServer` (test/support), run in a network
/// of its own, where nothing but 127.0.0.1 is: so no direct path opens
/// between it and a phone outside, and they meet through a relay alone.
/// [arguments] are iroh's library, the port of the PC behind it, and the
/// folder that holds a Unix socket for each port outside it reaches, named
/// by it.
///
/// Each line it reads is the port of a relay it goes to, by an endpoint of
/// its own there on the one key, staying at those before, as a server whose
/// home relay moved stays at the one its phones go through. It answers with
/// its EndpointId once it's there; and it tells how many connections it took
/// and how many of them stand, as each comes or ends, and how many pings it
/// heard at rest, at each. It ends as its input does.
Future<void> main(List<String> arguments) async {
  final [library, behind, folder] = arguments;
  await _opens(behind, folder);
  await Iroh.init(libraryPath: library);
  final key = SecretKey.generate();
  final endpoints = <ServedEndpoint>[];
  int all(int Function(ServedEndpoint endpoint) counts) =>
      endpoints.fold(0, (sum, endpoint) => sum + counts(endpoint));
  // At rest, iroh's ping comes every 5 s, its answer within the second: one
  // for each second it hears after one of silence.
  var (heard, quiet, pings) = (0, false, 0);
  Timer.periodic(const Duration(seconds: 1), (_) {
    final now = all((endpoint) => endpoint.heard);
    if (now > heard && quiet) stdout.writeln(jsonEncode({'pings': ++pings}));
    (heard, quiet) = (now, now == heard);
  });
  await for (final port
      in stdin.transform(utf8.decoder).transform(const LineSplitter())) {
    await _opens(port, folder);
    final endpoint = ServedEndpoint(
      await ServedEndpoint.binds(relays: ['http://127.0.0.1:$port/'], key: key),
      behind: int.parse(behind),
    );
    endpoints.add(endpoint);
    endpoint.changes.listen(
      (_) => stdout.writeln(
        jsonEncode({
          'taken': all((endpoint) => endpoint.taken),
          'standing': all((endpoint) => endpoint.standing),
        }),
      ),
    );
    await endpoint.untilAtItsRelay();
    stdout.writeln(jsonEncode({'id': endpoint.id}));
  }
  exit(0);
}

/// Opens [port] of 127.0.0.1 here, each connection passed on to the socket
/// in [folder] that leads to the same port outside.
Future<void> _opens(String port, String folder) async {
  final out = InternetAddress('$folder/$port', type: InternetAddressType.unix);
  final here = await ServerSocket.bind(
    InternetAddress.loopbackIPv4,
    int.parse(port),
  );
  here.listen((socket) async {
    try {
      await passBothWays(socket, await Socket.connect(out, 0));
    } on SocketException {
      socket.destroy();
    }
  });
}
