import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:iroh_quic/iroh_quic.dart';
import 'package:ruddr_client/anywhere.dart';
import 'package:ruddr_client/endpoint_id.dart';
import 'package:ruddr_client/socket_pass.dart';
import 'package:ruddr_cloud_client/ruddr_cloud_client.dart'
    show MachinePlanName;

import '../generated/protocol.dart';
import '../said_duration.dart';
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
/// - **It runs while the machine's account holds Anywhere** ([follow]), as
///   Ruddr's cloud last said and until the end it said. It binds as that
///   starts, and closes, its connections with it, as that ends: signed out,
///   holding nothing any more, or past that end. A relay checks a key only as it
///   connects, so a connection open when the plan ends would go on relaying
///   (anywhere.md, The relays). The desk is never gated (go-to-market/p1 A).
/// - **It dials its relays once ruddr.sh holds its keys** ([keysTaken];
///   S480): a relay admits only the keys ruddr.sh holds, and a sign-in
///   replaces the machine's record there, its keys with it. Until then,
///   and after each sign-out, it runs direct alone.
/// - **A relay's denial** stops its dialing, as each of iroh's redials
///   would be a call to ruddr.sh: it binds again with no relays, direct
///   alone, and dials them again by itself after a minute, then five, then
///   every fifteen ([tries]), and as ruddr.sh says Anywhere holds until
///   another end, as each day's renewal does, while Anywhere holds. A relay
///   refuses a key both when ruddr.sh doesn't hold it and when its question
///   to ruddr.sh fails, so a denial alone proves nothing.
/// - **A phone connected never notices it:** binding again ends every
///   connection, so a denial, or a try, that comes while a phone is
///   connected waits for its last connection to close, iroh's own redials
///   going on until then.
/// - **Its relay lost for longer than [lostFor]**, or out of reach that
///   long as it binds, is said once as it passes that, and once as it's
///   back, with how long it was away. iroh loses it often, for a few
///   seconds each time, and says nothing of those.
/// - **Whom it admits** ([admits]; Pairing.admitsOnAnywhere): asked as a
///   connection opens, and again at each stream it opens. One it doesn't
///   admit is closed there ([anywhereNotAdmitted]), before any of its bytes
///   reach the Wi-Fi listener: a phone takes that as its pairing's end
///   (S574). One whose admission can't be read closes otherwise, so that no
///   paired phone takes it so.
/// - **Each stream** is passed on unread, both ways, to a socket of its
///   own to the Wi-Fi listener on 127.0.0.1's [wifiPort] (S448), where the
///   phone's TLS ends, pinned by its QR, and the listener's gate checks it
///   as it checks a call on your Wi-Fi. Never to the API's port, whose
///   loopback calls read as this machine (S446).
/// - **One connection per phone:** every call and every stream of a phone
///   is a stream on it.
/// - **Its home relay,** the one of [relays] it keeps its connection to,
///   is told for ruddr.sh's lookup once that relay lets it in, as it takes
///   another, and again as one lets it in after a refusal ([homeRelays];
///   S480): iroh names a relay before the relay checks its key, and one
///   that refused it is no way to it.
final class AnywhereEndpoint {
  AnywhereEndpoint({
    required this.key,
    required this.wifiPort,
    required this.admits,
    required this.library,
    this.relays = deployedRelays,
    void Function(String message)? log,
    DateTime Function()? now,
    Timer Function(Duration after, void Function() then)? timer,
  }) : _log = log ?? ((_) {}),
       _now = now ?? DateTime.now,
       _timer = timer ?? Timer.new;

  /// The protocol a phone dials it with ([anywhereAlpn]).
  static const alpn = anywhereAlpn;

  /// The relays a phone reaches it through where no direct path opens:
  /// Ruddr's three, São Paulo's alone up until Ruddr opens to others
  /// ([anywhereRelays]).
  static const deployedRelays = anywhereRelays;

  /// How long after a relay's denial it dials its relays again by itself:
  /// after the first, the second and the third in a row, and the third's
  /// after each one more.
  static const tries = [
    Duration(minutes: 1),
    Duration(minutes: 5),
    Duration(minutes: 15),
  ];

  /// How long its relay goes lost before it says so.
  static const lostFor = Duration(seconds: 30);

  /// The variable that names the relays it dials in place of
  /// [deployedRelays] ([relaysIn]), as a server a test starts names its
  /// own, or none, so that no test reaches Ruddr's.
  static const relaysVariable = 'RUDDR_ANYWHERE_RELAYS';

  /// The relays [environment] names by [relaysVariable], their URLs with a
  /// comma between each, none where it's empty; [deployedRelays] where it
  /// names none.
  static List<String> relaysIn(Map<String, String> environment) =>
      switch (environment[relaysVariable]) {
        null => deployedRelays,
        final named => [
          for (final url in named.split(','))
            if (url.trim() case final relay when relay.isNotEmpty) relay,
        ],
      };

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

  /// The relays it dials: [deployedRelays], unless a test names its own
  /// ([relaysIn]).
  final List<String> relays;

  final void Function(String message) _log;

  /// The time, as the tries and a lost relay's time away read it.
  final DateTime Function() _now;

  /// Makes the timer of a try, and of a lost relay's [lostFor].
  final Timer Function(Duration after, void Function() then) _timer;

  /// Its binds and closes, one after another.
  final _turns = Serial();
  Endpoint? _endpoint;
  StreamSubscription<RuddrAccount>? _following;
  StreamSubscription<List<RelayStatus>>? _relayStatus;
  final _homeRelays = StreamController<String>.broadcast();

  /// The home relay it told last ([homeRelays]); none since a relay
  /// refused it.
  String? _homeRelay;
  var _closed = false;

  /// The end of the account's Anywhere, as [follow] read it last; none
  /// while it doesn't hold it.
  DateTime? _until;

  /// Where its relays stand since their last denial.
  var _relays = _Relays.dialed;

  /// How many denials came in a row, each after a try: none since it was
  /// let in, or Anywhere ended.
  var _denials = 0;

  /// The end of the Anywhere the last denial came under: a renewal that
  /// says another is a try.
  DateTime? _deniedUnder;

  /// The next try, while it runs direct.
  Timer? _nextTry;

  /// How many of its endpoint's connections are open, admitted.
  var _connections = 0;

  /// The relay it was connected to last; none until it's connected.
  String? _relayUp;

  /// The relays it dials, as a loss names them before it was connected.
  String _dialed = '';

  /// When its relay was lost, until it's back; none while it's connected.
  DateTime? _lostAt;

  /// The timer of [lostFor] from [_lostAt]; whether it fired, as [_lostSaid].
  Timer? _lostTimer;
  var _lostSaid = false;

  /// Whether ruddr.sh took the server's keys under the machine's sign-in
  /// now ([keysTaken]): until then, it dials no relay.
  var _keysTaken = false;

  /// How a connection whose admission can't be read is closed.
  static const _notRead = (errorCode: 2, reason: 'admission not read');

  /// Each home relay it takes, its URL as iroh writes it, once the relay
  /// lets it in (S480, S608; anywhere.md, What ruddr.sh does): what
  /// ruddr.sh's lookup gives a phone. Told again as it's another than the
  /// one it told before, and as a relay lets it in after a refusal. None
  /// while it dials no relay, nor while a relay refuses it.
  Stream<String> get homeRelays => _homeRelays.stream;

  /// Where a phone reaches it now (S610; anywhere.md, What ruddr.sh does),
  /// as a claim's answer names it: its home relay, the one it told
  /// ruddr.sh once the relay let it in ([homeRelays]), never one iroh names
  /// before the relay has checked its key; and the direct addresses iroh
  /// gives it, each `host:port`. None while it isn't bound.
  ({String? homeRelay, List<String> directs})? get standsAt {
    final address = _endpoint?.addr;
    if (address == null) return null;
    return (homeRelay: _homeRelay, directs: address.ipAddrs);
  }

  /// Binds as [account], the machine's account as the server watches it,
  /// says it holds Anywhere, and closes as it says it doesn't.
  void follow(Stream<RuddrAccount> account) {
    _following = account.listen((read) {
      final signedIn = read.stage == RuddrAccountStage.signedIn;
      final until = signedIn && read.plan == MachinePlanName.anywhere.name
          ? read.until
          : null;
      unawaited(_turns.run(() => _heldUntil(until, signedIn: signedIn)));
    });
  }

  /// ruddr.sh took the server's keys under the machine's sign-in now, as
  /// Anywhere's record told them (AnywhereRecord): its relays are dialed
  /// from then on, bound again with them where it ran direct alone for want
  /// of them. Done once that's done. A take after the first under a
  /// sign-in, as at a claim or a reset, changes nothing: a relay's denial
  /// holds until its next try, and what's connected direct stays.
  Future<void> keysTaken() => _turns.run(() async {
    if (_keysTaken) return;
    _keysTaken = true;
    if (_closed ||
        _relays != _Relays.dialed ||
        relays.isEmpty ||
        _until == null) {
      return;
    }
    await _shut(null);
    await _bind();
  });

  /// Binds while [until], the end of the account's Anywhere, is there, or
  /// closes while none is, its relays' denials forgotten; and tries its
  /// relays once it's another than the one a relay denied it under. Signed
  /// out, [signedIn] false, the keys ruddr.sh held for it are gone with its
  /// record there.
  Future<void> _heldUntil(DateTime? until, {required bool signedIn}) async {
    _until = until;
    if (!signedIn) _keysTaken = false;
    if (until == null) {
      _relays = _Relays.dialed;
      _denials = 0;
      _deniedUnder = null;
      _nextTry?.cancel();
      return _shut('this machine\'s account holds no Anywhere');
    }
    if (_deniedUnder case final denied?
        when denied != until && _relays == _Relays.direct) {
      return _try('ruddr.sh says Anywhere holds');
    }
    await _bind();
  }

  /// A relay's denial of [endpoint], for [reason]: it runs direct, and
  /// tries its relays again after the next of [tries]; once its last
  /// connection closes, where a phone is connected.
  Future<void> _denied(Endpoint endpoint, String reason) async {
    if (!identical(_endpoint, endpoint) || _relays != _Relays.dialed) return;
    _denials++;
    _deniedUnder = _until;
    // The relay it told refused it: the one that lets it in is told again.
    _homeRelay = null;
    _found();
    final after = saidDuration(_tryAfter);
    if (_connections > 0) {
      _relays = _Relays.refused;
      _log(
        'a relay refused this server ($reason): it runs direct once no phone '
        'is connected, and dials its relays again $after after',
      );
      return;
    }
    _log(
      'a relay refused this server ($reason): it runs direct, and dials its '
      'relays again in $after',
    );
    await _direct();
  }

  /// The wait before the next try, after [_denials] in a row.
  Duration get _tryAfter =>
      tries[(_denials < tries.length ? _denials : tries.length) - 1];

  /// Binds again with no relays, its next try timed.
  Future<void> _direct() async {
    _relays = _Relays.direct;
    await _shut(null);
    await _bind();
    _nextTry?.cancel();
    // Closed meanwhile, it tries nothing more.
    if (_closed) return;
    final after = _tryAfter;
    _nextTry = _timer(after, () {
      unawaited(
        _turns.run(() async {
          if (_relays != _Relays.direct) return;
          await _try('${saidDuration(after)} after a relay refused it');
        }),
      );
    });
  }

  /// Dials its relays again while it runs direct and Anywhere holds, for
  /// [why], logged: at once, or once its last connection closes, where a
  /// phone is connected.
  Future<void> _try(String why) async {
    if (_closed ||
        _until == null ||
        (_relays != _Relays.direct && _relays != _Relays.due)) {
      return;
    }
    _nextTry?.cancel();
    if (_connections > 0) {
      if (_relays == _Relays.direct) {
        _log(
          '$why, and a phone is connected: its relays are dialed again once '
          'no phone is',
        );
      }
      _relays = _Relays.due;
      return;
    }
    _log('$why: its relays are dialed again');
    _relays = _Relays.dialed;
    await _shut(null);
    await _bind();
  }

  /// The last of [endpoint]'s connections closed: what waited for it, a
  /// denial's fall to direct or a try, goes on.
  Future<void> _closedAll(Endpoint endpoint) async {
    if (!identical(_endpoint, endpoint) || _connections > 0) return;
    switch (_relays) {
      case _Relays.refused:
        await _direct();
      case _Relays.due:
        await _try('no phone is connected now');
      case _Relays.dialed || _Relays.direct:
        break;
    }
  }

  /// What the relays of [endpoint] tell, [statuses]: a denial; a relay
  /// connected, which lets it in after a denial, ends a loss, and is its
  /// home relay ([homeRelays]); or none connected, a loss once one was.
  void _told(Endpoint endpoint, List<RelayStatus> statuses) {
    if (!identical(_endpoint, endpoint) || _closed) return;
    for (final status in statuses) {
      if (status.authDeniedReason case final reason?) {
        unawaited(_turns.run(() => _denied(endpoint, reason)));
        return;
      }
    }
    final up = statuses.where((status) => status.connected).firstOrNull;
    if (up == null) {
      if (_relayUp != null) _lost();
      return;
    }
    if (_denials > 0 &&
        (_relays == _Relays.dialed || _relays == _Relays.refused)) {
      _denials = 0;
      _deniedUnder = null;
      _relays = _Relays.dialed;
      _log(
        'a relay let this server in again: phones reach it through '
        '${up.url} too',
      );
    }
    if (_lostAt case final lost? when _lostSaid) {
      _log(
        'Anywhere\'s relay ${up.url} is back, '
        'after ${saidDuration(_now().difference(lost))} away',
      );
    }
    _found();
    _relayUp = up.url;
    if (up.url != _homeRelay && !_homeRelays.isClosed) {
      _homeRelay = up.url;
      _homeRelays.add(up.url);
    }
  }

  /// Its relays out of reach from now, as one is lost or it binds, unless
  /// they are already, or it dials them only to try them after a denial:
  /// said once [lostFor] passes.
  void _lost() {
    if (_lostAt != null || _relays != _Relays.dialed || _denials > 0) return;
    _lostAt = _now();
    final relay = _relayUp ?? _dialed;
    _lostTimer = _timer(lostFor, () {
      if (_lostAt == null || _closed) return;
      _lostSaid = true;
      _log(
        'Anywhere\'s relay $relay is lost for ${saidDuration(lostFor)} '
        'now: a phone that can\'t reach this server directly reaches it '
        'once it\'s back',
      );
    });
  }

  /// Its relay's loss ends, said or not.
  void _found() {
    _lostTimer?.cancel();
    _lostTimer = null;
    _lostAt = null;
    _lostSaid = false;
  }

  /// Closes it, its connections with it, for good.
  Future<void> close() async {
    _closed = true;
    _nextTry?.cancel();
    _found();
    await _following?.cancel();
    await _turns.run(() => _shut(null));
    await _homeRelays.close();
  }

  /// Binds it, unless it's bound or closed for good, with its relays once
  /// ruddr.sh took its keys, unless one denied it since its last try:
  /// logged, and once bound, with the sockets a phone reaches it on
  /// directly and the relays it dials.
  Future<void> _bind() async {
    if (_closed || _endpoint != null) return;
    final dialed = _keysTaken && _relays == _Relays.dialed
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
      _dialed = dialed.join(' and ');
      _lost();
      _relayStatus = endpoint.homeRelayStatus().listen(
        (statuses) => _told(endpoint, statuses),
      );
    }
    unawaited(_accept(endpoint));
  }

  /// Closes it while it's bound, logged with [why] when there's one.
  Future<void> _shut(String? why) async {
    final endpoint = _endpoint;
    if (endpoint == null) return;
    _endpoint = null;
    _connections = 0;
    _relayUp = null;
    _found();
    await _relayStatus?.cancel();
    _relayStatus = null;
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
      unawaited(_take(endpoint, incoming));
    }
  }

  /// [incoming]'s connection to [endpoint], once its handshake is done,
  /// while it's admitted: counted open until it closes, and each stream it
  /// opens passed on to the Wi-Fi listener. A handshake that fails, as
  /// with another protocol, ends it.
  Future<void> _take(Endpoint endpoint, Incoming incoming) async {
    final Connection connection;
    try {
      connection = await incoming.accept();
    } on IrohException {
      return;
    }
    final id = endpointIdOf(connection.remoteId.asBytes());
    if (!await _admitted(id, connection)) return;
    if (!identical(_endpoint, endpoint)) return;
    _connections++;
    unawaited(
      connection
          .closed()
          .then<void>((_) {}, onError: (Object _) {})
          .then(
            (_) => _turns.run(() async {
              if (!identical(_endpoint, endpoint)) return;
              _connections--;
              await _closedAll(endpoint);
            }),
          ),
    );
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
    var closing = anywhereNotAdmitted;
    try {
      if (await admits(id)) return true;
    } on Object catch (error) {
      _log('a connection\'s admission couldn\'t be read: $error');
      closing = _notRead;
    }
    connection.close(
      errorCode: closing.errorCode,
      reason: utf8.encode(closing.reason),
    );
    return false;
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

  /// A QUIC stream as a side of a pass ([quicStreamSide]).
  static PassSide streamSide(SendStream send, RecvStream received) =>
      quicStreamSide(send, received);
}

/// Where an endpoint's relays stand since their last denial.
enum _Relays {
  /// Dialed, as they are until a relay denies it.
  dialed,

  /// Denied while a phone is connected: still dialed, iroh's redials going
  /// on, until its last connection closes, as running direct binds again.
  refused,

  /// Not dialed after a denial, the endpoint bound again direct, until its
  /// next try.
  direct,

  /// Its try due while a phone is connected: dialed again once its last
  /// connection closes.
  due,
}
