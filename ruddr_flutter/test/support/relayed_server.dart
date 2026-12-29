import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart' show addTearDown;
import 'package:ruddr_client/socket_pass.dart';

import 'iroh.dart';

/// A server's endpoint that phones here reach through a relay alone, as
/// where neither network lets a direct path open (mechanics only): in a
/// process of its own, in a network of its own
/// (`test/fixtures/relayed_server.dart`), as iroh opens a direct path at
/// once between two endpoints on one machine. It's at each relay it was told
/// to go to ([goesTo]), and passes each stream to the PC behind it. It ends
/// as the test ends.
final class RelayedServer {
  RelayedServer._(this._process, this._folder);

  final Process _process;
  final String _folder;
  final _at = StreamController<String>.broadcast();

  /// Its EndpointId, as its QR names it.
  late final String id;

  /// How many connections it took until now.
  var taken = 0;

  /// How many of the connections it took stand now, as it knows.
  var standing = 0;

  /// How many of iroh's pings it heard until now, or their answers, each
  /// after a second of silence at least: one every 5 s on a connection at
  /// rest.
  var pings = 0;

  /// One at [relay], passing on to 127.0.0.1's [behind], once it's there.
  static Future<RelayedServer> start({
    required int behind,
    required LocalRelay relay,
  }) async {
    final folder = await Directory.systemTemp.createTemp('relayed.');
    addTearDown(() => folder.delete(recursive: true));
    final process = await Process.start('unshare', [
      ...['--map-root-user', '--net', 'sh', '-c'],
      r'ip link set lo up && exec "$@"',
      ...['sh', Platform.environment['DART_BIN'] ?? 'dart'],
      'test/fixtures/relayed_server.dart',
      ...[irohLibrary(), '$behind', folder.path],
    ]);
    addTearDown(() async {
      await process.stdin.close();
      await process.exitCode;
    });
    final server = RelayedServer._(process, folder.path).._hears();
    await server._opens(behind);
    server.id = await server._goesTo(relay);
    return server;
  }

  /// Goes to [relay] too, as its home relay moves there, staying at those
  /// before: once it's there.
  Future<void> goesTo(LocalRelay relay) => _goesTo(relay);

  Future<String> _goesTo(LocalRelay relay) async {
    final port = Uri.parse(relay.url).port;
    await _opens(port);
    final there = _at.stream.first;
    _process.stdin.writeln(port);
    return there;
  }

  void _hears() {
    final failed = StringBuffer();
    _process.stderr.transform(utf8.decoder).listen(failed.write);
    _process.stdout
        .transform(utf8.decoder)
        .transform(const LineSplitter())
        // iroh's library writes lines of its own there as it ends.
        .where((line) => line.startsWith('{'))
        .listen((line) {
          switch (jsonDecode(line)) {
            case {'id': final String id}:
              _at.add(id);
            case {'taken': final int taken, 'standing': final int standing}:
              this.taken = taken;
              this.standing = standing;
            case {'pings': final int pings}:
              this.pings = pings;
          }
        }, onDone: () => _at.addError(StateError('It ended: $failed')));
  }

  /// Opens its way out to [port] of 127.0.0.1 here.
  Future<void> _opens(int port) async {
    final out = await ServerSocket.bind(
      InternetAddress('$_folder/$port', type: InternetAddressType.unix),
      0,
    );
    addTearDown(out.close);
    out.listen((socket) async {
      try {
        await passBothWays(
          socket,
          await Socket.connect(InternetAddress.loopbackIPv4, port),
        );
      } on SocketException {
        // A relay that went.
        socket.destroy();
      }
    });
  }
}
