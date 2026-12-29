import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:iroh_flutter/iroh_flutter.dart';
import 'package:ruddr_client/anywhere.dart';
import 'package:ruddr_client/endpoint_id.dart';
import 'package:ruddr_client/socket_pass.dart';

/// Anywhere's endpoint in the server's place (S479's, mechanics only): on
/// [_endpoint]'s key, taking every phone that dials it, each stream passed
/// on, unread, to 127.0.0.1's [behind], as the server passes it to its Wi-Fi
/// listener ([quicStreamSide]). Each connection it took is counted
/// ([taken]), and each that stands still ([standing]). One that admits no
/// phone closes each as [closes] says. It takes them until its endpoint
/// closes.
///
/// Apart from `iroh.dart`, as it reads nothing of Flutter's: a process that
/// is Dart's alone runs it too (`relayed_server.dart`).
base class ServedEndpoint {
  ServedEndpoint(this._endpoint, {required this.behind, this.closes}) {
    unawaited(_accept());
  }

  /// An endpoint for one, on [key], one of its own unless given, dialing
  /// [relays].
  static Future<Endpoint> binds({
    required List<String> relays,
    SecretKey? key,
  }) => Endpoint.bindWithAddressLookup(
    resolve: (_) => null,
    secretKey: key,
    alpns: [utf8.encode(anywhereAlpn)],
    relayMode: RelayMode.custom(RelayMap.fromUrls(relays)),
  );

  final Endpoint _endpoint;

  /// How it closes each connection at once, as a server closes one it
  /// doesn't admit; none for one that takes them all.
  final ({int errorCode, String reason})? closes;

  /// The port on 127.0.0.1 its streams go to.
  final int behind;

  final _connections = <Connection>[];

  /// How many connections it took until now.
  int get taken => _connections.length;

  var _ended = 0;

  /// Each connection it takes, and each end of one.
  Stream<void> get changes => _changes.stream;
  final _changes = StreamController<void>.broadcast();

  /// How many of the connections it took stand now, not closed.
  int get standing => taken - _ended;

  /// How many datagrams it heard through its connections until now, iroh's
  /// pings and their answers among them.
  int get heard => _connections.fold(
    0,
    (sum, connection) => sum + connection.stats.udpRxDatagrams,
  );

  /// Until [count] of its connections at most stand.
  Future<void> untilStanding(int count) async {
    if (standing <= count) return;
    await changes.firstWhere((_) => standing <= count);
  }

  /// The direct addresses iroh gives it, as a phone's paths to it name
  /// them.
  List<String> get directs => _endpoint.addr.ipAddrs;

  /// Its EndpointId, as its QR names it.
  String get id => endpointIdOf(_endpoint.id.asBytes());

  /// Where a phone reaches it directly: 127.0.0.1, at its IPv4 socket's
  /// port.
  ({List<String> relays, List<String> directs}) get direct => (
    relays: const [],
    directs: [
      for (final socket in _endpoint.boundSockets)
        if (socket.startsWith('0.0.0.0:'))
          '127.0.0.1:${socket.split(':').last}',
    ],
  );

  /// Its home relay, once it connected to one of its relays.
  Future<void> untilAtItsRelay() async {
    await for (final address in _endpoint.watchAddr()) {
      if (address.relayUrls.isNotEmpty) return;
    }
  }

  /// Closes each connection it took, as a server that goes away a moment
  /// does: a phone dials again.
  void closeConnections() {
    for (final connection in _connections) {
      connection.close(reason: utf8.encode('gone a moment'));
    }
  }

  Future<void> _accept() async {
    while (true) {
      final Connection? connection;
      try {
        connection = await _endpoint.accept();
      } on IrohException {
        if (_endpoint.isClosed) return;
        continue;
      }
      if (connection == null) return;
      _connections.add(connection);
      _changes.add(null);
      unawaited(
        connection
            .closed()
            .then<void>((_) {}, onError: (Object _) {})
            .whenComplete(() {
              _ended++;
              _changes.add(null);
            }),
      );
      if (closes case (:final errorCode, :final reason)) {
        connection.close(errorCode: errorCode, reason: utf8.encode(reason));
        continue;
      }
      unawaited(_passOn(connection));
    }
  }

  Future<void> _passOn(Connection connection) async {
    while (true) {
      final SendStream send;
      final RecvStream received;
      try {
        (send, received) = await connection.acceptBi();
      } on IrohException {
        return;
      }
      unawaited(() async {
        final socket = await Socket.connect(
          InternetAddress.loopbackIPv4,
          behind,
        );
        await passBetween(quicStreamSide(send, received), socketSide(socket));
      }());
    }
  }
}
