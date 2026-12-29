import 'dart:async';
import 'dart:io';

import 'package:ruddr_client/socket_pass.dart';
import 'package:ruddr_flutter/src/backend/anywhere_way.dart';
import 'package:ruddr_flutter/src/model/phone_pairing.dart';

/// A stand-in of Anywhere's way (A332), mechanics only, in iroh's place: it
/// reaches the PC's server while [reaches] holds, each reach told in
/// [reached]; opens each connection to 127.0.0.1's [behind], as a stream
/// of its connection reaches the server's Wi-Fi listener, through the
/// phone's own loopback pair ([pairedOver]), or fails each, its connection
/// closed ([opens]); and admits a pairing's ticket
/// while [admits] holds, each ticket told in [admitted]. Each reach
/// answers once [answering] has, as a dial that takes its time; it says a
/// server doesn't admit the phone ([refusedBy]); and it tells whether it was
/// [closed], how many times the phone [left] it, and how many times it was
/// told to dial at its next reach, a change of the phone's network included
/// ([triedNow]).
final class StandInAnywhere implements AnywhereWay {
  StandInAnywhere({
    required this.behind,
    this.reaches = true,
    this.opens = true,
    this.admits = true,
    this.answering,
  });

  /// What each reach waits for before it answers; none, at once.
  final Future<void>? answering;

  /// Whether it was closed.
  var closed = false;

  /// How many times the phone left it.
  var left = 0;

  /// How many times it was told to dial at its next reach.
  var triedNow = 0;

  /// The port on 127.0.0.1 its streams reach, the Wi-Fi listener's.
  final int behind;

  /// Whether it reaches the server, as a relay that admits the phone.
  bool reaches;

  /// Whether a connection stands to open a stream on once it was reached.
  final bool opens;

  /// Whether ruddr.sh admits the phone by a ticket.
  bool admits;

  /// Each PC it was asked to reach, in order.
  final reached = <PairedPc>[];

  /// Each ticket it was asked to admit the phone by, in order.
  final admitted = <String>[];

  @override
  Future<bool> reach(PairedPc pc) async {
    reached.add(pc);
    await answering;
    return reaches;
  }

  @override
  Future<Socket> open(PairedPc pc) async => opens
      ? pairedOver(
          socketSide(
            await Socket.connect(InternetAddress.loopbackIPv4, behind),
          ),
        )
      : throw const SocketException('Its connection closed');

  @override
  Future<bool> admit(PairedPc pc, String ticket) async {
    admitted.add(ticket);
    return admits;
  }

  final _notAdmitted = StreamController<String>.broadcast();

  @override
  Stream<String> get notAdmitted => _notAdmitted.stream;

  /// The server whose EndpointId is [server] closes the phone's connection
  /// as it doesn't admit it: it's reached no more.
  void refusedBy(String server) {
    reaches = false;
    _notAdmitted.add(server);
  }

  @override
  void tryNow() => triedNow++;

  @override
  void networkChanged() => tryNow();

  @override
  void leave() => left++;

  @override
  Future<void> close() async => closed = true;
}

/// The EndpointId of the test PC's server, as its QR names it (A331).
const testServerId = '11qYAYKxCrfVS_7TyWQHOg7hcvPapiMlrwIaaPcHURo';
