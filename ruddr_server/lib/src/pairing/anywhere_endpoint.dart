import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:iroh_quic/iroh_quic.dart';
import 'package:ruddr_client/endpoint_id.dart';
import 'package:ruddr_client/socket_pass.dart';
import 'package:ruddr_pass/ruddr_pass.dart' show Plan;

import '../generated/protocol.dart';
import '../serial.dart';
import 'endpoint_key.dart';

/// Anywhere's endpoint on this server (S479; anywhere.md, How the two meet,
/// The binding; anywhere/p1 A): iroh's QUIC on the server's own key
/// ([key]), which a phone dials by the server's EndpointId, directly where
/// the networks allow, else through one of [relays]. The server calls out
/// alone: no port opens for it but the UDP sockets iroh binds, and
/// nothing reaches n0's servers, as it binds with an address lookup of its
/// own that finds no one, never iroh's plain `bind`.
///
/// - **It runs while the machine's pass holds Anywhere** ([follow]):
///   while it's signed in and keeps a pass, the plan Ruddr sells. It binds
///   as a pass comes, and closes, its connections with it, as the machine
///   keeps none: signed out, a renewal that answered none, or a pass that
///   ended. A relay checks a key only as it connects, so a connection
///   open when the plan ends would go on relaying (anywhere.md, The
///   relays). The desk is never gated (go-to-market/p1 A).
/// - **It dials its relays once ruddr.sh holds its keys** ([keysTaken];
///   S480): a relay admits only the keys ruddr.sh holds, and a sign-in
///   replaces the machine's record there, its keys with it. Until then,
///   and after each sign-out, it runs direct alone.
/// - **A relay's denial** stops its dialing: it binds again with no
///   relays, direct alone, until the next pass, one with another end, or
///   until ruddr.sh takes its keys again, as each retry would be a call to
///   ruddr.sh.
/// - **Whom it admits** ([admits]; Pairing.admitsOnAnywhere): asked as a
///   connection opens, and again at each stream it opens. One it doesn't
///   admit is closed there, before any of its bytes reach the Wi-Fi
///   listener.
/// - **Each stream** is passed on unread, both ways, to a socket of its
///   own to the Wi-Fi listener on 127.0.0.1's [wifiPort] (S448), where the
///   phone's TLS ends, pinned by its QR, and the listener's gate checks it
///   as it checks a call on your Wi-Fi. Never to the API's port, whose
///   loopback calls read as this machine (S446).
/// - **One connection per phone:** every call and every stream of a phone
///   is a stream on it.
/// - **Its home relay,** the one of [relays] it keeps its connection to,
///   is told as it takes another ([homeRelays]; S480), for ruddr.sh's
///   lookup.
final class AnywhereEndpoint {
  AnywhereEndpoint({
    required this.key,
    required this.wifiPort,
    required this.admits,
    required this.library,
    this.relays = deployedRelays,
    void Function(String message)? log,
  }) : _log = log ?? ((_) {});

  /// The protocol a phone dials it with.
  static const alpn = 'ruddr/1';

  /// The relays a phone reaches it through where no direct path opens,
  /// iroh-relay's at Linode (anywhere/p2 A), which chat 26 deploys: none
  /// yet, so it runs direct alone.
  static const deployedRelays = <String>[];

  /// The variable that names the file of iroh's library to load, in place
  /// of the one beside the server's program ([libraryBeside]).
  static const libraryVariable = 'RUDDR_IROH_LIBRARY';

  /// iroh's library beside [executable], the server's program, as the
  /// bundle carries it (build_bundle.sh).
  static String libraryBeside(String executable) =>
      '${File(executable).parent.path}/'
      '${Platform.isMacOS ? 'libirohdart_ffi.dylib' : 'libirohdart_ffi.so'}';

  /// The server's endpoint key, made once in its data folder (S477).
  final EndpointKey key;

  /// The Wi-Fi listener's port, on 127.0.0.1, which each stream goes to.
  final int wifiPort;

  /// Whether a connection from an EndpointId is admitted now.
  final Future<bool> Function(String endpointId) admits;

  /// The file of iroh's library it loads as it first binds.
  final String library;

  /// The relays it dials: [deployedRelays], unless a test names its own.
  final List<String> relays;

  final void Function(String message) _log;

  /// Its binds and closes, one after another.
  final _turns = Serial();
  Endpoint? _endpoint;
  StreamSubscription<RuddrAccount>? _following;
  StreamSubscription<List<RelayStatus>>? _relayStatus;
  StreamSubscription<EndpointAddr>? _addresses;
  final _homeRelays = StreamController<String>.broadcast();

  /// The home relay it told last ([homeRelays]).
  String? _homeRelay;
  var _closed = false;

  /// The end of the pass the machine keeps, as [follow] read it last;
  /// none while it keeps none.
  DateTime? _pass;

  /// The end of the pass a relay denied this server under, until the next
  /// pass comes: while set, it dials no relay.
  DateTime? _deniedUnder;

  /// Whether ruddr.sh took the server's keys under the machine's sign-in
  /// now ([keysTaken]): until then, it dials no relay.
  var _keysTaken = false;

  /// The QUIC error code a connection it doesn't admit is closed with.
  static const _notAdmitted = 1;

  /// The QUIC error code a stream whose socket broke is ended with.
  static const _broken = 2;

  /// How many bytes it reads of a stream at once.
  static const _chunk = 64 * 1024;

  /// Each home relay it takes, its URL as iroh writes it, once it's another
  /// than the one it told before (S480; anywhere.md, What ruddr.sh does):
  /// what ruddr.sh's lookup gives a phone. None while it dials no relay.
  Stream<String> get homeRelays => _homeRelays.stream;

  /// Binds as [account], the machine's account as the server watches it,
  /// says the machine keeps a pass, and closes as it says it keeps none.
  void follow(Stream<RuddrAccount> account) {
    _following = account.listen((read) {
      final signedIn = read.stage == RuddrAccountStage.signedIn;
      final pass = signedIn && read.plan == Plan.anywhere.name
          ? read.until
          : null;
      unawaited(_turns.run(() => _passIs(pass, signedIn: signedIn)));
    });
  }

  /// ruddr.sh took the server's keys under the machine's sign-in now, as
  /// Anywhere's record told them (AnywhereRecord): its relays are dialed
  /// from then on, bound again with them where it ran direct alone for want
  /// of them. Done once that's done. A take after the first under a
  /// sign-in, as at a claim or a reset, changes nothing: a relay's denial
  /// holds until the next pass (anywhere.md), and what's connected direct
  /// stays.
  Future<void> keysTaken() => _turns.run(() async {
    if (_keysTaken) return;
    _keysTaken = true;
    if (_closed || _deniedUnder != null || relays.isEmpty || _pass == null) {
      return;
    }
    await _shut(null);
    await _bind();
  });

  /// Binds while [pass], the end of the one the machine keeps, is there,
  /// or closes while none is; and dials the relays again once a pass comes
  /// that isn't the one a relay denied. Signed out, [signedIn] false, the
  /// keys ruddr.sh held for it are gone with its record there.
  Future<void> _passIs(DateTime? pass, {required bool signedIn}) async {
    _pass = pass;
    if (!signedIn) _keysTaken = false;
    if (pass == null) {
      return _shut('this machine keeps no pass with Anywhere');
    }
    if (_deniedUnder case final denied? when denied != pass) {
      _deniedUnder = null;
      _log('a new pass came: its relays are dialed again');
      await _shut(null);
    }
    await _bind();
  }

  /// A relay's denial of [endpoint], for [reason]: it binds again with no
  /// relay until the next pass.
  Future<void> _denied(Endpoint endpoint, String reason) async {
    if (!identical(_endpoint, endpoint) || _deniedUnder != null) return;
    _deniedUnder = _pass;
    _log(
      'a relay refused this server ($reason): it runs direct, its relays '
      'dialed again at the next pass',
    );
    await _shut(null);
    await _bind();
  }

  /// Closes it, its connections with it, for good.
  Future<void> close() async {
    _closed = true;
    await _following?.cancel();
    await _turns.run(() => _shut(null));
    await _homeRelays.close();
  }

  /// Binds it, unless it's bound or closed for good, with its relays once
  /// ruddr.sh took its keys, unless one denied it since: logged, and once
  /// bound, with the sockets a phone reaches it on directly and the relays
  /// it dials.
  Future<void> _bind() async {
    if (_closed || _endpoint != null) return;
    final dialed = _keysTaken && _deniedUnder == null
        ? relays
        : const <String>[];
    final Endpoint endpoint;
    try {
      await Iroh.init(libraryPath: library);
      endpoint = await Endpoint.bindWithAddressLookup(
        resolve: (_) => null,
        secretKey: SecretKey.fromBytes(key.secret),
        alpns: [utf8.encode(alpn)],
        relayMode: RelayMode.custom(RelayMap.fromUrls(dialed)),
      );
    } on Object catch (error) {
      _log('your phones can\'t reach this server through Anywhere: $error');
      return;
    }
    _endpoint = endpoint;
    _log(
      'your phones reach this server through Anywhere as ${key.id}, '
      'directly at ${endpoint.boundSockets.join(' and ')}'
      '${dialed.isEmpty ? '' : ', and through ${dialed.join(' and ')}'}',
    );
    if (dialed.isNotEmpty) {
      _relayStatus = endpoint.homeRelayStatus().listen((statuses) {
        for (final status in statuses) {
          if (status.authDeniedReason case final reason?) {
            unawaited(_turns.run(() => _denied(endpoint, reason)));
            return;
          }
        }
      });
      // Its address names its home relay once it took one (S480).
      _addresses = endpoint.watchAddr().listen((address) {
        final relay = address.relayUrls.firstOrNull?.value;
        if (relay == null || relay == _homeRelay || _homeRelays.isClosed) {
          return;
        }
        _homeRelay = relay;
        _homeRelays.add(relay);
      });
    }
    unawaited(_accept(endpoint));
  }

  /// Closes it while it's bound, logged with [why] when there's one.
  Future<void> _shut(String? why) async {
    final endpoint = _endpoint;
    if (endpoint == null) return;
    _endpoint = null;
    await _relayStatus?.cancel();
    _relayStatus = null;
    await _addresses?.cancel();
    _addresses = null;
    await endpoint.close();
    if (why != null) _log('Anywhere\'s endpoint closed: $why');
  }

  /// Takes each connection [endpoint] is offered until it closes, each
  /// through its own handshake.
  Future<void> _accept(Endpoint endpoint) async {
    while (true) {
      final Incoming? incoming;
      try {
        incoming = await endpoint.acceptIncoming();
      } on IrohException {
        if (endpoint.isClosed) return;
        continue;
      }
      if (incoming == null) return;
      unawaited(_take(incoming));
    }
  }

  /// [incoming]'s connection, once its handshake is done, while it's
  /// admitted: each stream it opens passed on to the Wi-Fi listener. A
  /// handshake that fails, as with another protocol, ends it.
  Future<void> _take(Incoming incoming) async {
    final Connection connection;
    try {
      connection = await incoming.accept();
    } on IrohException {
      return;
    }
    final id = endpointIdOf(connection.remoteId.asBytes());
    if (!await _admitted(id, connection)) return;
    while (true) {
      final SendStream send;
      final RecvStream received;
      try {
        (send, received) = await connection.acceptBi();
      } on IrohException {
        return;
      }
      if (!await _admitted(id, connection)) return;
      unawaited(_passOn(send, received));
    }
  }

  /// Whether [connection], from [id], is admitted now; one that isn't is
  /// closed, as is one whose admission can't be read.
  Future<bool> _admitted(String id, Connection connection) async {
    var admitted = false;
    try {
      admitted = await admits(id);
    } on Object catch (error) {
      _log('a connection\'s admission couldn\'t be read: $error');
    }
    if (!admitted) {
      connection.close(
        errorCode: _notAdmitted,
        reason: utf8.encode('not admitted'),
      );
    }
    return admitted;
  }

  /// A stream's halves, [send] and [received], passed on unread to a
  /// socket of their own to the Wi-Fi listener; ended at once where the
  /// listener can't be reached.
  Future<void> _passOn(SendStream send, RecvStream received) async {
    final stream = streamSide(send, received);
    final Socket socket;
    try {
      socket = await Socket.connect(InternetAddress.loopbackIPv4, wifiPort);
    } on SocketException {
      stream.destroy();
      return;
    }
    await passBetween(stream, socketSide(socket));
  }

  /// A QUIC stream as a side of a pass (passBetween): the bytes [received]
  /// gives until its end, and [send], which takes the other side's, each
  /// written once the one before it is, then finished. Broken, each half
  /// not ended yet is ended at once, so the other end knows.
  static PassSide streamSide(SendStream send, RecvStream received) {
    var finished = false;
    var readAll = false;
    Stream<List<int>> bytes() async* {
      while (true) {
        final read = await received.read(_chunk);
        if (read == null) {
          readAll = true;
          return;
        }
        yield read;
      }
    }

    return (
      sends: bytes(),
      take: (socketBytes) async {
        await for (final chunk in socketBytes) {
          await send.writeAll(chunk);
        }
      },
      end: () async {
        await send.finish();
        finished = true;
      },
      destroy: () {
        if (!finished) unawaited(send.reset(_broken).catchError((_) {}));
        if (!readAll) unawaited(received.stop(_broken).catchError((_) {}));
      },
    );
  }
}
