import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:ruddr_client/socket_pass.dart';
import 'package:serverpod/serverpod.dart' show Request, WebSocketUpgrade;

/// The streams open to a server, each with the connection it's on, so that a
/// stop can end those whose device doesn't answer its goodbye (S968).
///
/// dart:io gives such a device 5 s with no limit to set, and keeps the
/// connection to itself: so each is kept here on its way to the server
/// ([keep]), and is a stream's once its request opened one ([opens]).
final class OpenStreams {
  /// The connections that opened no stream, and those that did, each by where
  /// it comes from.
  final _calls = <_From, Socket>{};
  final _streams = <_From, Socket>{};

  /// Whether [end] ended them.
  var _ended = false;

  /// [connection] as its server is to read it, kept until it ended or its server
  /// reads no more of it, as one that sent no request it could read.
  Socket keep(Socket connection) {
    final _From from;
    try {
      from = (connection.remoteAddress, connection.remotePort);
    } on SocketException {
      // Gone already: its server hears so.
      return connection;
    }
    _calls[from] = connection;
    return SocketBringing(
      connection,
      _until(connection, () {
        _calls.remove(from);
        _streams.remove(from);
      }),
    );
  }

  /// [bytes], with [over] called once they end or nobody reads them any more.
  static Stream<Uint8List> _until(
    Stream<Uint8List> bytes,
    void Function() over,
  ) {
    final read = StreamController<Uint8List>(sync: true);
    read.onListen = () {
      final reading = bytes.listen(
        read.add,
        onError: read.addError,
        onDone: () {
          over();
          read.close();
        },
      );
      read
        ..onPause = reading.pause
        ..onResume = reading.resume
        ..onCancel = () {
          over();
          return reading.cancel();
        };
    };
    return read.stream;
  }

  /// [upgrade], [request]'s answer, its connection a stream's from there on: one
  /// that opens after [end] is ended there and then.
  WebSocketUpgrade opens(Request request, WebSocketUpgrade upgrade) {
    final remote = request.connectionInfo.remote;
    final from = (
      InternetAddress.fromRawAddress(remote.address.bytes),
      remote.port,
    );
    return WebSocketUpgrade(
      (stream) {
        if (_calls.remove(from) case final connection?) {
          _streams[from] = connection;
          // One that dart:io gave up tells its connection's end to nobody.
          stream.done.whenComplete(() => _streams.remove(from));
          if (_ended) connection.destroy();
        }
        return upgrade.callback(stream);
      },
      allowAnyOrigin: upgrade.allowAnyOrigin,
      compression: upgrade.compression,
    );
  }

  /// Ends every stream's connection now, and each that opens from here on,
  /// whatever its device answers. A call's goes on.
  void end() {
    _ended = true;
    for (final connection in [..._streams.values]) {
      connection.destroy();
    }
  }
}

/// Where a connection comes from: its device's address and port, which no other
/// one open to the same server has.
typedef _From = (InternetAddress, int);
