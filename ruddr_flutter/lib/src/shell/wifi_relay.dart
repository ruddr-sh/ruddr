import 'dart:async';
import 'dart:io';

import 'package:ruddr_client/socket_pass.dart';

// Ruddr's Windows app forwards your Wi-Fi to the server (A310; phone.md, *On
// your own Wi-Fi*; SPEC §14).

/// The port a phone on your Wi-Fi reaches Ruddr on: the Windows app's on
/// this PC's addresses, and the server's Wi-Fi listener's on 127.0.0.1
/// (SPEC §14).
const wifiPort = 8744;

/// Where a phone's connections on this PC's addresses are passed on: the
/// Windows app's [WifiRelay]; a test's stand-in.
abstract interface class WifiListen {
  /// Listens on [addresses] alone, those it listened on and still does
  /// going on as they were.
  Future<void> listenOn(Iterable<InternetAddress> addresses);

  /// The addresses it listens on now: those it was told to, but any it
  /// couldn't, as one whose port another program holds.
  Set<InternetAddress> get listening;

  /// Stops listening, and ends what it passes.
  Future<void> close();
}

/// Ruddr's Windows app's forwarder (phone-net/p2 A): it listens on this
/// PC's addresses the pairing QR carries, at [port], and passes each
/// connection, unread, to [to] on 127.0.0.1, which WSL's localhost
/// forwarding carries to the server's Wi-Fi listener. The server serves
/// https there, which the phone pins, so nothing here reads a byte.
///
/// - **Both ways, unread:** the phone's bytes go to the server and the
///   server's to the phone as they come.
/// - **A closed side closes the other:** a side that ends ends what it
///   sends to; a connection goes once both have. One that breaks breaks the
///   other.
/// - **Nothing to reach:** a connection the server's listener doesn't take
///   ends at once.
final class WifiRelay implements WifiListen {
  WifiRelay({this.port = wifiPort, this.to = wifiPort});

  /// The port it listens on at each address.
  final int port;

  /// The port on 127.0.0.1 it passes each connection to.
  final int to;

  /// Its listeners, by the address each listens on.
  final _listeners = <InternetAddress, ServerSocket>{};

  /// The connections it holds, both sides of each.
  final _held = <Socket>{};

  /// Listens on [addresses] alone: on each it doesn't listen on yet, and on
  /// none it did that isn't among them any more, whose connections go on.
  /// One it can't listen on, as when another program holds its port there,
  /// stays out of [listening], and the rest listen.
  @override
  Future<void> listenOn(Iterable<InternetAddress> addresses) async {
    final wanted = {...addresses};
    for (final gone in [
      ..._listeners.keys.where((at) => !wanted.contains(at)),
    ]) {
      await _listeners.remove(gone)?.close();
    }
    for (final address in wanted.where((at) => !_listeners.containsKey(at))) {
      final ServerSocket listener;
      try {
        listener = await ServerSocket.bind(address, port);
      } on SocketException {
        continue;
      }
      _listeners[address] = listener;
      listener.listen((phone) => unawaited(_pass(phone)));
    }
  }

  @override
  Set<InternetAddress> get listening => {..._listeners.keys};

  /// Stops listening, and ends every connection it holds.
  @override
  Future<void> close() async {
    final listeners = [..._listeners.values];
    _listeners.clear();
    await Future.wait([for (final listener in listeners) listener.close()]);
    for (final socket in [..._held]) {
      socket.destroy();
    }
    _held.clear();
  }

  /// Passes [phone] to the server's listener, until both sides end.
  Future<void> _pass(Socket phone) async {
    _held.add(phone);
    final Socket server;
    try {
      server = await Socket.connect(InternetAddress.loopbackIPv4, to);
    } on SocketException {
      phone.destroy();
      _held.remove(phone);
      return;
    }
    if (!_held.contains(phone)) {
      // Closed while it connected.
      server.destroy();
      return;
    }
    _held.add(server);
    await passBothWays(phone, server);
    _held
      ..remove(phone)
      ..remove(server);
  }
}
