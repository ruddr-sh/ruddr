import 'dart:async';
import 'dart:io';

/// A Unix socket in front of an hc core, where a test's server connects
/// instead of the core: each connection goes on to the core's socket,
/// passed whole, or as [start]'s `pass` passes it, until either side closes
/// it, or [drop] closes it while the core runs on (S434), as hc's
/// connection drops when its core restarts.
final class CoreRelay {
  CoreRelay._(this._folder, this.socketPath, this._coreSocket, this._pass);

  /// Starts a relay for the core at [coreSocket], each connection's bytes
  /// passed by [pass], else whole ([passWhole]).
  static Future<CoreRelay> start(
    String coreSocket, {
    void Function(Socket client, Socket core) pass = passWhole,
  }) async {
    // A Unix socket path holds at most 107 bytes.
    final folder = await Directory('/dev/shm').createTemp('px.');
    final relay = CoreRelay._(
      folder,
      '${folder.path}/p.sock',
      coreSocket,
      pass,
    );
    relay._server = await ServerSocket.bind(
      InternetAddress(relay.socketPath, type: InternetAddressType.unix),
      0,
    );
    relay._server!.listen(relay._accept);
    return relay;
  }

  /// Passes [client]'s bytes to [core] and [core]'s to [client], whole,
  /// each closed as the other closes.
  static void passWhole(Socket client, Socket core) {
    client.listen(core.add, onDone: core.destroy, onError: (_) {});
    core.listen(client.add, onDone: client.destroy, onError: (_) {});
  }

  final Directory _folder;
  final String _coreSocket;
  final void Function(Socket client, Socket core) _pass;

  /// Where the server connects instead of the core.
  final String socketPath;

  ServerSocket? _server;

  /// Both ends of each connection open through it.
  final _open = <Socket>{};

  Future<void> _accept(Socket client) async {
    final Socket core;
    try {
      core = await Socket.connect(
        InternetAddress(_coreSocket, type: InternetAddressType.unix),
        0,
      );
    } on SocketException {
      client.destroy();
      return;
    }
    for (final socket in [client, core]) {
      _open.add(socket);
      // A write to a peer that reset fails through done: the relay closes
      // both ends anyway.
      unawaited(
        socket.done
            .then<void>((_) {}, onError: (Object _) {})
            .whenComplete(() => _open.remove(socket)),
      );
    }
    _pass(client, core);
  }

  /// Closes each connection open through it now, both its ends, while the
  /// core runs on: the server hears its connection closed, and the core
  /// its client gone, as when hc's core restarts. A connection made after
  /// passes as before.
  void drop() {
    for (final socket in [..._open]) {
      socket.destroy();
    }
  }

  Future<void> stop() async {
    await _server?.close();
    drop();
    await _folder.delete(recursive: true);
  }
}
