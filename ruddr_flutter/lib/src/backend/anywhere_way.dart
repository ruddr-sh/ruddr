import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';
import 'dart:ui' show IsolateNameServer;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:iroh_flutter/iroh_flutter.dart';
import 'package:ruddr_client/anywhere.dart';
import 'package:ruddr_client/endpoint_id.dart';
import 'package:ruddr_client/socket_pass.dart';
import 'package:ruddr_cloud_client/ruddr_cloud_client.dart' as cloud;

import '../model/phone_pairing.dart';
import 'token_keep.dart';

// The phone's third way to its PC (anywhere.md, *How the two meet*;
// phone.md, *On your own Wi-Fi*; A332): iroh's QUIC to its server's
// EndpointId, directly where the networks allow, else through a relay,
// one connection to each server, every call and stream a stream on it.

/// The phone's way to its PC's server through Anywhere (anywhere.md, *How
/// the two meet*; A332), which [PhoneWays] tries after the Wi-Fi's and the
/// tailnet's: one connection to each server, by the server's EndpointId,
/// each of the phone's https connections a stream on it.
abstract interface class AnywhereWay {
  /// Whether the phone reaches [pc]'s server through Anywhere now: the
  /// connection that stands to it, else one dialled now, once; never for a
  /// PC whose server's EndpointId it doesn't keep, nor, at once, while it
  /// waits after a relay's refusal (A441).
  Future<bool> reach(PairedPc pc);

  /// Its next [reach] dials, whatever a relay's refusal has it wait for
  /// (A441): as you ask it to try again.
  void tryNow();

  /// The phone's network changed or came back, or you came back to Ruddr
  /// (A566): its next [reach] dials ([tryNow]) by an endpoint of its own, as
  /// does the dial under way, since iroh waits ever longer between its tries
  /// while a phone is offline; and a connection that answers no more closes,
  /// for the phone to dial again.
  void networkChanged();

  /// A connection to [pc]'s server's Wi-Fi listener, as a socket of the
  /// phone's own, over the connection [reach] stands: TLS is the https's,
  /// inside it, pinned by the QR's key ([PinnedHttps]). Fails while none
  /// stands.
  Future<Socket> open(PairedPc pc);

  /// Asks ruddr.sh to let the phone through Anywhere's relays to [pc]'s
  /// server with the pairing [ticket] its QR carried (S480; anywhere.md,
  /// *What ruddr.sh does*), as a phone not paired yet does before it
  /// dials: whether ruddr.sh admitted it.
  Future<bool> admit(PairedPc pc, String ticket);

  /// The phone goes by another way to its PC now, as once it's home
  /// (A435): what goes through Anywhere goes on there until it ends, then
  /// its connections close, and its endpoint with them, so that a phone on
  /// its Wi-Fi keeps none at a relay. The next [reach] dials again, a
  /// relay's refusal before it forgotten (A441): what the phone may learn
  /// meanwhile, as that its account's Anywhere began, comes through its PC.
  void leave();

  /// Each server, by its EndpointId, that closed the phone's connection as
  /// it doesn't admit it (S574; [closedAsNotAdmitted]): the server's own
  /// word that the phone isn't paired with it.
  Stream<String> get notAdmitted;

  /// Ends its connections, and its endpoint where it bound one: the push
  /// handler's own, once its push is done, so that no endpoint of its
  /// stands beside the app's on the phone's key (A332's review). It
  /// reaches nothing after.
  Future<void> close();
}

/// What the phone asks ruddr.sh of Anywhere, with no credential
/// (anywhere.md, *What ruddr.sh does*; C34, C35), each key as 64 lowercase
/// hex characters ([endpointIdHex]).
abstract interface class AnywhereCloud {
  /// The home relay of the server whose EndpointId is [server]: none for
  /// a key no machine names its server's, while its account holds nothing,
  /// or before the server set one.
  Future<String?> homeRelay(String server);

  /// Whether ruddr.sh admits the phone [phone] through the relays to the
  /// server [server] by [ticket], until the ticket ends.
  Future<bool> admitPairing({
    required String server,
    required String ticket,
    required String phone,
  });
}

/// ruddr.sh at [address] (`ThisMachine.defaultCloud`'s,
/// `https://api.ruddr.sh/`, unless a build names another), through the
/// cloud's own client. A call it refuses, as past its limit, or can't make,
/// answers none: the phone goes on as if it named no relay, or admitted no
/// one.
final class RuddrSh implements AnywhereCloud {
  RuddrSh(this.address);

  /// Where ruddr.sh answers, ending in `/`.
  final String address;

  /// What a build names ruddr.sh by: `--dart-define=RUDDR_CLOUD=<url>`, as
  /// a development build's does; else ruddr.sh's own.
  static const defined = String.fromEnvironment(
    'RUDDR_CLOUD',
    defaultValue: 'https://api.ruddr.sh/',
  );

  @override
  Future<String?> homeRelay(String server) =>
      _asking((client) => client.anywhere.homeRelay(server: server), null);

  @override
  Future<bool> admitPairing({
    required String server,
    required String ticket,
    required String phone,
  }) => _asking(
    (client) => client.anywhere.admitPairing(
      server: server,
      ticket: ticket,
      phone: phone,
    ),
    false,
  );

  Future<T> _asking<T>(
    Future<T> Function(cloud.Client client) ask,
    T otherwise,
  ) async {
    final client = cloud.Client(address);
    try {
      return await ask(client);
    } catch (_) {
      return otherwise;
    } finally {
      client.close();
    }
  }
}

/// Anywhere's way through iroh (anywhere.md, *The binding*; A332): one
/// endpoint on the phone's own key ([TokenKeep.phoneKey]), bound with an
/// address lookup of the app's own, never iroh's plain `bind`, so nothing
/// reaches n0's servers, and dialling [relays]; and one connection to each
/// server.
///
/// - **Finding the server:** where it last stood for the phone, as iroh
///   reported the paths of their connection, its relay's and the direct
///   ones', which the keychain keeps ([TokenKeep.anywhereAt]); only when
///   that fails, or with none kept, ruddr.sh's lookup of its home relay
///   ([cloud]). Each dial goes to all of [relays] at once beside it, and the
///   first that reaches the server is the way (A564): its home relay moves
///   as one restarts, and back after.
/// - **One connection to each server:** a stream on it for each https
///   connection ([open]). When it closes, the next [reach] dials again.
/// - **One gone silent:** through a relay alone, a connection that heard
///   nothing for [silentWithin] closes, so that the phone dials again
///   ([_closeOnceSilent]; A564).
/// - **The phone's network back** ([networkChanged]; A566): iroh dials a
///   relay that stayed out of reach at growing steps, up to 32 s apart, and
///   nothing tells it that the network is back. So an endpoint from before
///   gives way to a new one, by which the dial under way goes on at once,
///   unless a connection on it answers within [answersWithin]. Where nothing
///   tells the app either, as a router's internet back, each dial that ends
///   at none of its relays has the next go by a new one too
///   ([_bindAnewOffline]).
/// - **Left** as the phone goes by another way ([leave]; A435): its
///   endpoint closes, its connections with it, once the streams on them
///   ended.
/// - **A relay's denial** of the phone's key closes its endpoint, so that
///   iroh redials no relay, each redial a call to ruddr.sh. The phone dials
///   Anywhere again at its first [reach] once a minute passed, then five,
///   then every fifteen ([relayTryAfter]; A441), as its server does (S608),
///   or once told to ([tryNow]). A connection with a direct path stands
///   through it, iroh's redials going on until it closes, as our binding
///   takes no relay from a running endpoint; a dial that may yet come in
///   direct ends first; and a redial a relay lets in ends the denial.
final class IrohAnywhere implements AnywhereWay {
  IrohAnywhere({
    required this.keep,
    required this.cloud,
    this.relays = anywhereRelays,
    Future<void> Function()? init,
    this.dialWithin = dialsWithin,
    DateTime Function()? now,
  }) : _init = init ?? Iroh.init,
       _now = now ?? DateTime.now;

  /// How long a dial waits for its connection, unless told another.
  static const dialsWithin = Duration(seconds: 10);

  /// How long a connection through a relay alone may hear nothing before the
  /// phone closes it (A564). One at rest hears its server at least once in
  /// 5 s and a round trip: iroh pings on it 5 s after the last packet that
  /// went or came, and the other end answers at once. So it takes two pings
  /// unanswered, each sent again as iroh finds it lost. iroh itself gives
  /// the connection up after 30 s.
  static const silentWithin = Duration(seconds: 10);

  /// How long after the last packet that went or came iroh pings on a
  /// connection at rest: it says how long ago one that heard nothing was
  /// last asked.
  static const _pingsAfter = Duration(seconds: 5);

  /// How long a connection may hear nothing, asked as the phone's network
  /// changed, before the phone closes it and dials again (A566): what's lost
  /// goes out again within 2 s, so it had a second try. It counts from
  /// iroh's own ping where one went unanswered before (A597): what was lost
  /// in a longer silence goes out again up to as long after it, and a dial
  /// takes a second.
  static const answersWithin = Duration(seconds: 3);

  /// How long its endpoint stays the one it dials by, whatever the phone's
  /// network does meanwhile (A566): iroh's tries are still under 2 s apart
  /// on one so new, and one change of network is often told twice, as it
  /// connects and as it's found to reach the internet.
  static const newFor = Duration(seconds: 2);

  /// Where the phone's key and the address it last reached each server at
  /// are kept.
  final TokenKeep keep;

  /// Where it asks for a server's home relay, and a pairing's admission.
  final AnywhereCloud cloud;

  /// The relays it dials, all of them at each dial: Ruddr's three
  /// ([anywhereRelays]), unless a test names its own.
  final List<String> relays;

  /// How long a dial waits for its connection.
  final Duration dialWithin;

  /// Loads iroh's library: the app's own, which its build carries.
  final Future<void> Function() _init;

  /// The time, as the wait after a relay's denial reads it.
  final DateTime Function() _now;

  /// Its endpoint, bound as it first dials; none again once it closed
  /// after a relay's denial ([_closeOnceDenied]).
  Future<Endpoint?>? _endpoint;

  /// When it bound its endpoint.
  DateTime? _boundAt;

  /// Done as its endpoint gives way to a new one ([_bindAnew]); another for
  /// each.
  var _anew = Completer<void>();

  /// What its endpoint's relays tell of it.
  StreamSubscription<List<RelayStatus>>? _relayStatus;

  /// Whether its endpoint is at one of its relays, as they last told.
  var _atRelay = false;

  /// Done as a relay denies its endpoint's key; another once one lets it in,
  /// or it's told to try now.
  var _denied = Completer<void>();

  /// How many of its endpoints in a row closed after a relay's denial: none
  /// since a relay let it in, ruddr.sh admitted it, or the phone went by
  /// another way.
  var _denials = 0;

  /// When it dials again after a relay's denial; none where it dials at its
  /// next [reach].
  DateTime? _dialsAt;

  /// Whether it waits, after a relay's denial, to dial again.
  bool get _waits => switch (_dialsAt) {
    final at? => _now().isBefore(at),
    null => false,
  };

  /// Whether it was closed ([close]): it dials nothing more.
  var _closed = false;

  /// What the push handler asks it through while it's lent
  /// ([lendBehind]).
  ReceivePort? _lent;

  @override
  Stream<String> get notAdmitted => _notAdmitted.stream;
  final _notAdmitted = StreamController<String>.broadcast();

  /// The connection that stands to each server, by its EndpointId.
  final _connections = <String, Connection>{};

  /// What each connection that stands had heard as the phone last listened,
  /// and for how many of the seconds it listened it had heard nothing by
  /// then.
  final _heard = <String, ({int datagrams, Duration silent})>{};

  /// The dial under way to each server, which a [reach] meanwhile shares.
  final _dialing = <String, Future<bool>>{};

  /// How many streams its connections carry now, the push handler's
  /// included.
  var _streams = 0;

  /// Whether the phone goes by another way since its last [reach]
  /// ([leave]).
  var _left = false;

  /// The address each server was last reached at, as the keychain gave it
  /// for the dial under way: what the endpoint's lookup gives iroh.
  final _addresses = <String, EndpointAddr>{};

  @override
  Future<bool> reach(PairedPc pc) => switch (pc.endpointId) {
    final server? => _reach(server),
    null => Future.value(false),
  };

  @override
  Future<Socket> open(PairedPc pc) async =>
      pairedOver(await _stream(pc.endpointId, pc.name));

  /// Reaches the server whose EndpointId is [server] ([reach]).
  Future<bool> _reach(String server) {
    _left = false;
    if (_connections.containsKey(server)) return Future.value(true);
    if (_waits) return Future.value(false);
    // Its end forgets it, a block so that it doesn't wait on itself, the
    // future the map gives back.
    return _dialing[server] ??= _dial(server).whenComplete(() {
      _dialing.remove(server);
      _closeOnceLeft();
      _closeOnceDenied();
      _bindAnewOffline();
    });
  }

  @override
  void tryNow() {
    _dialsAt = null;
    if (_denied.isCompleted) _denied = Completer();
  }

  @override
  void networkChanged() {
    tryNow();
    _bindAnew();
    for (final MapEntry(key: server, value: connection) in [
      ..._connections.entries,
    ]) {
      unawaited(_closeUnlessHeard(server, connection));
    }
  }

  /// Closes its endpoint, unless it's [newFor] or a connection stands on it:
  /// the dial under way, or the next, binds another.
  void _bindAnew() {
    final boundAt = _boundAt;
    if (boundAt == null ||
        _now().difference(boundAt).abs() < newFor ||
        _connections.isNotEmpty) {
      return;
    }
    unawaited(_unbind());
    _anew.complete();
    _anew = Completer();
  }

  /// Has the next dial bind another endpoint once the last one ended at none
  /// of its relays, as offline.
  void _bindAnewOffline() {
    if (relays.isNotEmpty && !_atRelay && _dialing.isEmpty) _bindAnew();
  }

  /// Closes [connection] to [server] where it hears nothing within
  /// [answersWithin], asked now by a datagram of no bytes, which iroh
  /// answers at the other end at once, or before by iroh's own ping, and its
  /// endpoint once none stands on it ([_bindAnew]). So one that fell silent
  /// as the network went never outlives that time, to end by itself
  /// ([_closeOnceSilent]) and leave the next dial an endpoint whose relay is
  /// as silent (A597). One that takes no datagram is left to that.
  Future<void> _closeUnlessHeard(String server, Connection connection) async {
    final heard = connection.stats.udpRxDatagrams;
    final silent = switch (_heard[server]) {
      (:final datagrams, :final silent) when datagrams == heard => silent,
      _ => Duration.zero,
    };
    final asked = silent > _pingsAfter ? silent - _pingsAfter : Duration.zero;
    if (asked < answersWithin) {
      try {
        connection.sendDatagram(const []);
      } on Object {
        return;
      }
      await Future<void>.delayed(answersWithin - asked);
    }
    if (!identical(_connections[server], connection) ||
        connection.stats.udpRxDatagrams != heard) {
      return;
    }
    _forget(server, connection);
    connection.close();
    _bindAnew();
  }

  /// Forgets every denial: the next one is the first.
  void _forgetDenials() {
    tryNow();
    _denials = 0;
  }

  @override
  void leave() {
    _left = true;
    _forgetDenials();
    _closeOnceLeft();
  }

  /// Closes its endpoint, its connections with it, once the phone [leave]s
  /// it, no stream goes through it and no dial is under way.
  void _closeOnceLeft() {
    if (_left && _streams == 0 && _dialing.isEmpty) unawaited(_unbind());
  }

  /// Closes its endpoint once a relay denied it, no dial is under way and
  /// none of its connections has a direct path; the next [reach] then waits,
  /// unless the phone left it already.
  void _closeOnceDenied() {
    if (!_denied.isCompleted ||
        _dialing.isNotEmpty ||
        _connections.values.any(
          (connection) => connection.paths.any((path) => path.isIp),
        )) {
      return;
    }
    if (!_left) _dialsAt = _now().add(relayTryAfter(++_denials));
    unawaited(_unbind());
  }

  /// Closes its endpoint, where it bound one, its connections with it.
  Future<void> _unbind() async {
    final bound = _endpoint;
    _endpoint = null;
    _boundAt = null;
    _atRelay = false;
    _connections.clear();
    _heard.clear();
    unawaited(_relayStatus?.cancel());
    _relayStatus = null;
    if (_denied.isCompleted) _denied = Completer();
    try {
      await (await bound)?.close();
    } on Object {
      // One that's closed already ended its connections.
    }
  }

  /// A stream of the connection that stands to the server whose
  /// EndpointId is [server], [name]'s.
  Future<PassSide> _stream(String? server, String name) async {
    final connection = _connections[server];
    if (connection == null) {
      throw SocketException('Anywhere reaches no server of $name now');
    }
    _streams++;
    var ended = false;
    void ends() {
      if (ended) return;
      ended = true;
      _streams--;
      _closeOnceLeft();
    }

    final PassSide side;
    try {
      final (send, received) = await connection.openBi();
      side = quicStreamSide(send, received);
    } on Object {
      ends();
      rethrow;
    }
    // A pass destroys its sides as it ends, or as one breaks
    // ([passBetween]).
    return (
      sends: side.sends,
      take: side.take,
      end: side.end,
      destroy: () {
        side.destroy();
        ends();
      },
    );
  }

  /// Lends it to the push handler's isolate while the app runs ([AnywhereBehind];
  /// anywhere.md, *How the two meet*): the handler's reach and each of its
  /// streams go through this isolate's endpoint and its connections, so
  /// that the two never dial the relay on one key at once. The handler
  /// runs in an engine of its own, so what goes between them is what any
  /// isolate takes: strings, ports and bytes.
  /// Its [close] lends it no more, the handler then dialling its own.
  void lendBehind() {
    final asks = ReceivePort();
    _lent = asks;
    IsolateNameServer.removePortNameMapping(AnywhereBehind.portName);
    IsolateNameServer.registerPortWithName(
      asks.sendPort,
      AnywhereBehind.portName,
    );
    asks.listen((ask) {
      switch (ask) {
        case [_reachAsk, final String server, final SendPort reply]:
          reply.send(_here);
          // A push comes behind the app, where nothing else looks for the
          // PC, and dials once: it waits for no step.
          tryNow();
          unawaited(
            _reach(
              server,
            ).then<void>(reply.send, onError: (Object _) => reply.send(false)),
          );
        case [
          _openAsk,
          final String server,
          final SendPort reply,
          final SendPort theirs,
        ]:
          reply.send(_here);
          unawaited(() async {
            final PassSide stream;
            try {
              stream = await _stream(server, 'the push');
            } on Object {
              reply.send(null);
              return;
            }
            final ours = ReceivePort();
            reply.send(ours.sendPort);
            await passBetween(stream, portSide(ours, theirs));
          }());
      }
    });
  }

  @override
  Future<bool> admit(PairedPc pc, String ticket) async {
    final server = endpointIdHex(pc.endpointId ?? '');
    final phone = endpointIdHex((await keep.phoneKey()).endpointId);
    if (server == null || phone == null) return false;
    final admitted = await cloud.admitPairing(
      server: server,
      ticket: ticket,
      phone: phone,
    );
    // Whatever a relay said of it before, ruddr.sh holds its key now.
    if (admitted) _forgetDenials();
    return admitted;
  }

  /// Dials [server], once: at the address it last stood at, else at the
  /// home relay ruddr.sh names, each with all of [relays] beside it; and
  /// keeps where it stands, as iroh reports the connection's paths, as they
  /// open and close while it stands ([_keepWhereItStands]). As its endpoint
  /// gives way to a new one ([_bindAnew]), it starts over by that one.
  Future<bool> _dial(String server) async {
    if (_closed) return false;
    // Read once an endpoint bound, which loads iroh's library.
    late final id = PublicKey.fromBytes(
      base64Url.decode(base64Url.normalize(server)),
    );
    EndpointAddr by(List<String> named, {List<String> directs = const []}) =>
        EndpointAddr(
          id,
          relayUrls: [
            for (final relay in {...named, ...relays}) RelayUrl.parse(relay),
          ],
          ipAddrs: directs,
        );
    final kept = await keep.anywhereAt(server);
    // Closed meanwhile, it would bind an endpoint nothing closes.
    if (_closed) return false;
    Connection? reached;
    bool again;
    do {
      final bound = _endpoint ??= _bind();
      // Whether it still goes by the endpoint this try dials by: one left
      // behind asks nothing more.
      bool stays() => identical(_endpoint, bound);
      final endpoint = await bound;
      if (endpoint == null) {
        _endpoint = null;
        break;
      }
      if (kept != null) {
        _addresses[server] = by(kept.relays, directs: kept.directs);
      }
      reached = await Future.any([
        () async {
          // The endpoint's lookup gives iroh the address kept.
          final there = kept == null
              ? null
              : await _connect(
                  endpoint,
                  EndpointAddr(id),
                  relayed: kept.directs.isEmpty,
                );
          if (there != null || _denied.isCompleted || !stays()) return there;
          final relay = await cloud.homeRelay(endpointIdHex(server)!);
          if (relay == null || !stays()) return null;
          return _connect(endpoint, by([relay]), relayed: true);
        }(),
        _anew.future.then((_) => null),
      ]);
      again = reached == null && !stays();
    } while (again && !_closed);
    _addresses.remove(server);
    if (reached == null) return false;
    final connection = reached;
    _connections[server] = connection;
    unawaited(
      connection
          .closed()
          .then<String?>((closed) => closed, onError: (Object _) => null)
          .then((closed) {
            _forget(server, connection);
            if (closed != null && closedAsNotAdmitted(closed) && !_closed) {
              _notAdmitted.add(server);
            }
          }),
    );
    _closeOnceSilent(server, connection);
    final at = _anywhereAtOf(connection.paths);
    if (at != null) await keep.keepAnywhereAt(server, at);
    unawaited(_keepWhereItStands(server, connection, at));
    return true;
  }

  /// [connection] to [server] closed: the next [reach] dials.
  void _forget(String server, Connection connection) {
    if (!identical(_connections[server], connection)) return;
    _connections.remove(server);
    _heard.remove(server);
    _closeOnceDenied();
  }

  /// Closes [connection] to [server] once it heard nothing for
  /// [silentWithin] while it goes through a relay alone, as when that relay
  /// restarts (A564): its streams end, and the look that follows dials.
  ///
  /// It counts the seconds it listened, never the time that passed: a phone
  /// that slept meanwhile, its app held, listened to nothing, and its
  /// connection may stand.
  void _closeOnceSilent(String server, Connection connection) {
    _heard[server] = (
      datagrams: connection.stats.udpRxDatagrams,
      silent: Duration.zero,
    );
    const every = Duration(seconds: 1);
    Timer.periodic(every, (listening) {
      if (!identical(_connections[server], connection)) {
        return listening.cancel();
      }
      final before = _heard[server]!;
      final now = connection.stats.udpRxDatagrams;
      final silent = now == before.datagrams
          ? before.silent + every
          : Duration.zero;
      _heard[server] = (datagrams: now, silent: silent);
      if (silent < silentWithin || connection.paths.any((path) => path.isIp)) {
        return;
      }
      listening.cancel();
      _forget(server, connection);
      connection.close();
    });
  }

  /// Keeps where [server] stands for the phone each time iroh reports
  /// [connection]'s paths moved, while it stands, as once a direct path
  /// opens beside the relay's: what the next dial goes to first. [kept] is
  /// what's kept already; a report of the same, or of no path, keeps
  /// nothing.
  Future<void> _keepWhereItStands(
    String server,
    Connection connection,
    AnywhereAt? kept,
  ) async {
    try {
      await for (final paths in connection.pathsStream()) {
        _closeOnceDenied();
        final at = _anywhereAtOf(paths);
        if (at == null ||
            kept != null &&
                listEquals(at.relays, kept.relays) &&
                listEquals(at.directs, kept.directs)) {
          continue;
        }
        kept = at;
        await keep.keepAnywhereAt(server, at);
      }
    } on Object {
      // A connection that ends reports no more.
    }
  }

  @override
  Future<void> close() async {
    _closed = true;
    if (_lent case final asks?) {
      _lent = null;
      // Another way lent since, as the next paired runtime's, stays lent.
      if (IsolateNameServer.lookupPortByName(AnywhereBehind.portName) ==
          asks.sendPort) {
        IsolateNameServer.removePortNameMapping(AnywhereBehind.portName);
      }
      asks.close();
    }
    unawaited(_notAdmitted.close());
    await _unbind();
  }

  /// The connection [endpoint] makes to [address] within [dialWithin]:
  /// none where it fails, as at an address that answers no more, nor, where
  /// it can only come through a relay, [relayed], once one denied the phone.
  Future<Connection?> _connect(
    Endpoint endpoint,
    EndpointAddr address, {
    required bool relayed,
  }) async {
    final connecting = endpoint.connect(address, utf8.encode(anywhereAlpn));
    Connection? connection;
    try {
      connection = await Future.any<Connection?>([
        connecting,
        if (relayed) _denied.future.then((_) => null),
      ]).timeout(dialWithin);
    } on Object {
      // An address that answers no more, or not in time.
    }
    if (connection == null) {
      // iroh dials on: one that connects after its time closes as it comes,
      // so that it never stands beside the next (A566).
      unawaited(
        connecting.then((late) => late.close(), onError: (Object _) {}),
      );
    }
    return connection;
  }

  /// The phone's endpoint, bound on its key with the app's own lookup,
  /// what its relays say of its key heard; none where it can't bind.
  Future<Endpoint?> _bind() async {
    _boundAt = _now();
    final Endpoint endpoint;
    try {
      await _init();
      final key = await keep.phoneKey();
      endpoint = await Endpoint.bindWithAddressLookup(
        resolve: (id) => _addresses[endpointIdOf(id.asBytes())],
        secretKey: SecretKey.fromBytes(key.seed),
        relayMode: RelayMode.custom(RelayMap.fromUrls(relays)),
      );
    } on Object {
      return null;
    }
    if (relays.isNotEmpty) {
      _relayStatus = endpoint.homeRelayStatus().listen((statuses) {
        _atRelay = statuses.any((status) => status.connected);
        if (statuses.any((status) => status.authDeniedReason != null)) {
          if (!_denied.isCompleted) _denied.complete();
          _closeOnceDenied();
        } else if (_atRelay) {
          _forgetDenials();
        }
      });
    }
    return endpoint;
  }
}

/// Where a server stands for the phone as iroh reports their connection's
/// [paths] (A332's review): the relay of each relay path and the address
/// of each direct one, each told as iroh's text tells it, `Relay(<url>)`
/// and `Ip(<host>:<port>)`; none where it reports neither.
AnywhereAt? _anywhereAtOf(List<PathInfo> paths) {
  final relays = <String>[];
  final directs = <String>[];
  for (final path in paths) {
    final address = RegExp(r'^\w+\((.+)\)$').firstMatch(path.remoteAddr)?[1];
    if (address == null) continue;
    if (path.isRelay) relays.add(address);
    if (path.isIp) directs.add(address);
  }
  if (relays.isEmpty && directs.isEmpty) return null;
  return (relays: relays, directs: directs);
}

/// [stream] as a socket of the phone's own (A332): a loopback pair made for
/// it, its other end passed both ways to [stream], so dart:io's TLS secures a
/// real socket. Only the pair's own end is taken: another app on the phone
/// that connects in that moment fails it.
Future<Socket> pairedOver(PassSide stream) async {
  final listener = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
  try {
    final accepting = listener.first;
    final Socket ours;
    try {
      ours = await Socket.connect(InternetAddress.loopbackIPv4, listener.port);
    } on Object {
      stream.destroy();
      rethrow;
    }
    final accepted = await accepting;
    if (accepted.remotePort != ours.port) {
      accepted.destroy();
      ours.destroy();
      stream.destroy();
      throw const SocketException('Another connection took the pair\'s end');
    }
    unawaited(passBetween(stream, socketSide(accepted)));
    return ours;
  } finally {
    await listener.close();
  }
}

/// What the push handler asks the app's way ([IrohAnywhere.lendBehind]).
const _reachAsk = 'reach';
const _openAsk = 'open';

/// What the app's way answers at once, before what it was asked: that it
/// runs.
const _here = 'here';

/// Anywhere's way of the push handler's isolate (SPEC §24; anywhere.md,
/// *How the two meet*: "The phone tries your Wi-Fi, then your tailnet, then
/// Anywhere"): while the app runs, the app's own ([IrohAnywhere.lendBehind]),
/// its reach and each of its streams through the app's endpoint, which
/// dials for both, once; while it doesn't, [own], dialled here on the
/// phone's key. An app that runs says so within [answerWithin] of each
/// ask; one that doesn't is gone, though its name stands.
final class AnywhereBehind implements AnywhereWay {
  AnywhereBehind({
    required AnywhereWay Function() own,
    this.answerWithin = const Duration(seconds: 2),
  }) : _makeOwn = own;

  /// The name the app's way is lent under.
  static const portName = 'ruddr.anywhere';

  final AnywhereWay Function() _makeOwn;

  /// How long an ask waits for the app to say it runs.
  final Duration answerWithin;

  /// Its own way, made as it first dials one: none while the app's
  /// answered every ask, and none once it's closed.
  AnywhereWay? _made;

  /// Whether it was closed ([close]): it makes no way of its own after,
  /// as a push whose time ended before it dialled would leave one bound
  /// on the phone's key that nothing closes (A332's flag).
  var _closed = false;

  /// Its own way: the one it made, else one made now; none once it's
  /// closed.
  AnywhereWay? get _own => _made ?? (_closed ? null : _made = _makeOwn());

  /// Whether the app's way answered its last reach, which its streams then
  /// go through.
  bool _lent = false;

  @override
  Future<bool> reach(PairedPc pc) async {
    final server = pc.endpointId;
    if (server == null) return false;
    // Once the app tried, the handler dials nothing of its own: the app's
    // dial is the one there is.
    if (await _ask(_reachAsk, server) case (:final answer)) {
      _lent = true;
      return answer == true;
    }
    _lent = false;
    return await _own?.reach(pc) ?? false;
  }

  @override
  Future<Socket> open(PairedPc pc) async {
    final server = pc.endpointId;
    if (!_lent || server == null) {
      return switch (_own) {
        final own? => own.open(pc),
        null => throw SocketException(
          'Anywhere reaches no server of ${pc.name} now',
        ),
      };
    }
    final ours = ReceivePort();
    if (await _ask(_openAsk, server, also: ours.sendPort) case (
      answer: final SendPort theirs,
    )) {
      return pairedOver(portSide(ours, theirs));
    }
    ours.close();
    throw SocketException('Anywhere reaches no server of ${pc.name} now');
  }

  /// A pairing's admission asks ruddr.sh alone, which dials nothing.
  @override
  Future<bool> admit(PairedPc pc, String ticket) async =>
      await _own?.admit(pc, ticket) ?? false;

  /// None: a push says nothing of the phone's pairing, whose end the app
  /// hears itself, as it runs or next starts.
  @override
  Stream<String> get notAdmitted => const Stream.empty();

  /// Has its own way dial at its next reach, where it made one; the app's
  /// does at each ask of it.
  @override
  void tryNow() => _made?.tryNow();

  /// Tells its own way, where it made one; the app hears its own network.
  @override
  void networkChanged() => _made?.networkChanged();

  /// Leaves its own way, where it made one; never the app's, whose phone
  /// goes by its own.
  @override
  void leave() => _made?.leave();

  /// Closes its own way, where it made one, and makes none after; never
  /// the app's, which goes on as the app does.
  @override
  Future<void> close() async {
    _closed = true;
    await _made?.close();
  }

  /// What the app's way answers [what] of [server], [also] given with it;
  /// none where no app runs to answer it.
  Future<({Object? answer})?> _ask(
    String what,
    String server, {
    SendPort? also,
  }) async {
    final app = IsolateNameServer.lookupPortByName(portName);
    if (app == null) return null;
    final reply = ReceivePort();
    final answers = StreamIterator<Object?>(reply);
    try {
      app.send([what, server, reply.sendPort, ?also]);
      final runs = await answers.moveNext().timeout(
        answerWithin,
        onTimeout: () => false,
      );
      if (!runs || answers.current != _here) return null;
      if (!await answers.moveNext()) return null;
      return (answer: answers.current);
    } finally {
      await answers.cancel();
    }
  }
}

/// A side of a pass ([passBetween]) between two isolates: the bytes that
/// come to [inbox] until their end, and what it takes, sent to [outbox],
/// then its end. Bytes go as [TransferableTypedData], its end as null, and
/// a break as false, as any isolate takes them.
PassSide portSide(ReceivePort inbox, SendPort outbox) {
  final sends = StreamController<List<int>>();
  inbox.listen((message) {
    switch (message) {
      case final TransferableTypedData bytes:
        sends.add(bytes.materialize().asUint8List());
      case null:
        inbox.close();
        unawaited(sends.close());
      default:
        inbox.close();
        sends.addError(const SocketException('Anywhere\'s stream broke'));
        unawaited(sends.close());
    }
  });
  return (
    sends: sends.stream,
    take: (bytes) async {
      await for (final chunk in bytes) {
        outbox.send(
          TransferableTypedData.fromList([
            chunk is Uint8List ? chunk : Uint8List.fromList(chunk),
          ]),
        );
      }
    },
    end: () async => outbox.send(null),
    destroy: () {
      outbox.send(false);
      inbox.close();
      if (!sends.isClosed) unawaited(sends.close());
    },
  );
}
