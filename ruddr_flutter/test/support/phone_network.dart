import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart' show addTearDown;
import 'package:ruddr_client/socket_pass.dart';

/// A phone's own network (mechanics only): all it reaches away from home goes
/// through it, each at a port of the network's own ([to]), so that the
/// network can go, change and come back while the relays, ruddr.sh and the
/// phone's PC stand. It ends as the test ends.
final class PhoneNetwork {
  final _ways = <int, ServerSocket>{};
  final _open = <Socket>{};

  /// Whether the phone has it.
  var _has = true;

  /// Done once its signal is back; none while it has one.
  Completer<void>? _signal;

  /// Which network it is, as the phone changes to another.
  var _which = 0;

  /// Where the phone finds 127.0.0.1's [port] over it.
  Future<int> to(int port) async {
    final way = _ways[port] ??= await _opens(port);
    return way.port;
  }

  /// [url], one of 127.0.0.1's, as the phone finds it over it.
  Future<String> urlOf(String url) async {
    final there = Uri.parse(url);
    return '${there.replace(port: await to(there.port))}';
  }

  /// The network goes, as in flight mode: each connection breaks at once, as
  /// does each the phone tries.
  void goes() {
    _has = false;
    _breaks();
  }

  /// Its signal goes, as in a lift: nothing passes, and nothing says so.
  void goesSilent() => _signal ??= Completer();

  /// It's back, as it was. What was sent without its signal passes as long
  /// again after, as TCP sends what's lost again at steps that double.
  void returns() {
    _has = true;
    _signal?.complete();
    _signal = null;
  }

  /// The phone changes to another: nothing passes on what it opened before,
  /// and nothing says so.
  void changes() => _which++;

  void _breaks() {
    for (final socket in [..._open]) {
      socket.destroy();
    }
  }

  /// Until what's sent now on a connection opened over network [which]
  /// passes: never, once the phone is on another.
  Future<void> _passes(int which) async {
    if (_signal case final signal?) {
      final waited = Stopwatch()..start();
      await signal.future;
      await Future<void>.delayed(waited.elapsed);
    }
    if (which != _which) await Completer<void>().future;
  }

  Future<ServerSocket> _opens(int port) async {
    if (_ways.isEmpty) addTearDown(_breaks);
    final way = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(way.close);
    way.listen((phones) async {
      if (!_has) return phones.destroy();
      final which = _which;
      _open.add(phones);
      try {
        await _passes(which);
        final there = await Socket.connect(InternetAddress.loopbackIPv4, port);
        await passBetween(_over(phones, which), _over(there, which));
      } on SocketException {
        // Nothing answers there now.
        phones.destroy();
      } finally {
        _open.remove(phones);
      }
    });
    return way;
  }

  /// [socket]'s side of what passes over network [which], each packet once it
  /// passes.
  PassSide _over(Socket socket, int which) {
    final side = socketSide(socket);
    return (
      sends: side.sends.asyncMap((bytes) async {
        await _passes(which);
        return bytes;
      }),
      take: side.take,
      end: side.end,
      destroy: side.destroy,
    );
  }
}
