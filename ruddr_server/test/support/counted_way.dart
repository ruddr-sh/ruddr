import 'dart:async';
import 'dart:io';

import 'package:ruddr_client/socket_pass.dart';
import 'package:test/test.dart';

/// A way to a server on this machine that counts the bytes that cross it,
/// as a phone's connection carries them: each connection to [port] goes on
/// to the server's, unread. Closed as the test or group that opened it
/// ends.
final class CountedWay {
  CountedWay._(this._listener);

  final ServerSocket _listener;

  /// The bytes that went to the server so far, and those that came back.
  int up = 0;
  int down = 0;

  int get port => _listener.port;

  /// The address a client calls the server at, through it.
  String get host => 'http://127.0.0.1:$port/';

  static Future<CountedWay> to(int server) async {
    final way = CountedWay._(
      await ServerSocket.bind(InternetAddress.loopbackIPv4, 0),
    );
    addTearDown(way._listener.close);
    way._listener.listen((caller) async {
      final on = await Socket.connect(InternetAddress.loopbackIPv4, server);
      final (:sends, :take, :end, :destroy) = socketSide(on);
      await passBetween(
        socketSide(
          caller,
          sends: caller.map((bytes) {
            way.up += bytes.length;
            return bytes;
          }),
        ),
        (
          sends: sends.map((bytes) {
            way.down += bytes.length;
            return bytes;
          }),
          take: take,
          end: end,
          destroy: destroy,
        ),
      );
    });
    return way;
  }

  /// What crossed it while [call] ran, up and down, beside its answer.
  Future<({T answer, int up, int down})> count<T>(
    Future<T> Function() call,
  ) async {
    final (upBefore, downBefore) = (up, down);
    final answer = await call();
    return (answer: answer, up: up - upBefore, down: down - downBefore);
  }
}
