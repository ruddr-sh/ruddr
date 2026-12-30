import 'dart:async';
import 'dart:io';
import 'dart:isolate' show Isolate;
import 'dart:typed_data' show Uint8List;

import 'package:crypto/crypto.dart' show sha256;
import 'package:flutter/foundation.dart' show ValueListenable, ValueNotifier;
import 'package:ruddr_client/local_server.dart'
    show findWithin, firstAnswering, lookWithin;
import 'package:ruddr_client/socket_pass.dart' show SocketBringing;

import '../model/phone_pairing.dart';
import 'anywhere_way.dart';
import 'backend.dart' show KeyChanged, NoWayIn;
import 'reach.dart';
import 'server_address.dart';
import 'token_keep.dart';

// The phone's ways to its PC (phone.md, *On your own Wi-Fi*; design page
// 84; A309): the ways in it paired with, tried in order, then Anywhere
// (A332), over an https that takes its PC's key alone.

/// The phone's https to its PC (phone.md, *On your own Wi-Fi*, phone-net/p1
/// A): dart:io follows none of Android's network security config, so each
/// HttpClient the app makes, Serverpod's calls and streams included, makes
/// its own connections ([HttpClient.connectionFactory]). At one of [pc]'s
/// ways in, on its port, it takes a certificate by its SHA-256 alone, the
/// PC's key, whatever the platform's roots say of it, and over no proxy;
/// at [PhoneWays.anywhere], over a stream of [anywhere]'s connection to
/// [pc]'s server, under the same pin (A332);
/// [PhoneWays.nowhere] it never reaches; any other host's as the
/// platform's roots say, as before. A client's own `badCertificateCallback`
/// goes unheard: a certificate the roots refuse elsewhere stays refused.
///
/// One stands for each isolate, [here]: dart:io's WebSocket, which
/// Serverpod's streams open, makes one HttpClient for its isolate, through
/// the override that stands at its first opening, and keeps it. A pairing
/// has its own, for the PC it pairs with alone ([PhoneWays.pairingWith]).
final class PinnedHttps extends HttpOverrides {
  PinnedHttps._([this._pc]);

  /// This isolate's.
  static final here = PinnedHttps._();

  /// Makes [here] this isolate's https ([HttpOverrides.global]), pinned to
  /// [pc]: that of each HttpClient made on it from now on.
  static PinnedHttps standFor(PairedPc? pc) =>
      HttpOverrides.global = here..pc = pc;

  /// Runs [call] on an isolate of its own ([Isolate.run]), over the https
  /// it would take here: one pinned there to the PC that
  /// [HttpOverrides.current] is pinned to ([standFor]), as a new isolate
  /// takes none of this one's ([here]); the platform's where none is
  /// pinned, as off the phone (A327). The phone's call and the desktop's
  /// take the one way there; only the pin stands for the phone's.
  static Future<R> run<R>(Future<R> Function() call, {String? debugName}) {
    final pinned = switch (HttpOverrides.current) {
      PinnedHttps(:final pc) => (pc: pc),
      _ => null,
    };
    return Isolate.run(() {
      if (pinned case (:final pc)) standFor(pc);
      return call();
    }, debugName: debugName);
  }

  /// The PC whose key it takes; none before the phone paired on the
  /// Wi-Fi.
  PairedPc? get pc => _pc;
  PairedPc? _pc;
  set pc(PairedPc? pc) {
    // What stands, or is still knocked at, is the PC's before it.
    if (pc?.key != _pc?.key || pc?.port != _pc?.port) forget();
    _pc = pc;
  }

  /// Anywhere's way to [pc]'s server, which [PhoneWays.anywhere]'s
  /// connections take; none where the phone dials no Anywhere.
  AnywhereWay? anywhere;

  /// Told each time any of [pc]'s bytes come, and whether on a connection
  /// of its streams: a slow network brings them long before the event or the
  /// answer they're of is whole ([Reach.hears]; A597).
  void Function({required bool streams})? heard;

  /// The connections looks left standing ([knocks]), by their way in's host,
  /// for what opens there next.
  final _standing = <String, _Standing>{};

  /// The knock under way at each way in, by its host.
  final _knocking = <String, Future<bool>>{};

  /// The connection each way in's newest knock opens, by its host, its https
  /// still to come: past that knock's time, for the next to go on with.
  final _opening = <String, _Opening>{};

  /// The ways it serves, the last that started: what stands is theirs.
  PhoneWays? ways;

  /// How many times it [forget]s: a knock from before one leaves nothing.
  var _forgotten = 0;

  /// Whether [pc] is at [way], one of its ways in or Anywhere's: somebody
  /// takes a connection there within [within], and its https opens on it
  /// within [answersWithin] from then, under a certificate of [pc]'s key, which
  /// nobody else holds, so that nothing is asked of it (A616). A PC that's off
  /// or away takes none, and is told soon; a busy one takes it at once, its
  /// system does that, and its server can take many seconds to answer (A726).
  ///
  /// The connection stays, with nothing sent on it, for what opens there next to
  /// go on, until it's [letGo] or [_Standing.lasts] has passed: the streams'
  /// alone to take, as in the app, whose list comes by it, or, with no
  /// [streams], any call's, as in the push handler, which opens none. A knock at
  /// a way where one stands is answered at once, and one while another is under
  /// way there shares it, unless asked [anew], as once the phone's network is
  /// back, when the one before may never be answered.
  Future<bool> knocks(
    Uri way, {
    required Duration within,
    required Duration answersWithin,
    bool anew = false,
    bool streams = true,
  }) {
    if (standsAt(way)) return Future.value(true);
    if (_knocking[way.host] case final under? when !anew) return under;
    final knocking = _knocking[way.host] = _knocks(
      way,
      within: within,
      answersWithin: answersWithin,
      anew: anew,
      streams: streams,
    );
    unawaited(
      knocking.whenComplete(() {
        if (identical(_knocking[way.host], knocking)) {
          _knocking.remove(way.host);
        }
      }),
    );
    return knocking;
  }

  Future<bool> _knocks(
    Uri way, {
    required Duration within,
    required Duration answersWithin,
    required bool anew,
    required bool streams,
  }) async {
    final since = _forgotten;
    final _Opening opening;
    try {
      opening = await _openingAt(
        way,
        goingOnFor: answersWithin * 3,
        anew: anew,
      );
    } on Object {
      return false;
    }
    opening.awaited = true;
    var taken = false;
    Timer? slow;
    final Socket socket;
    try {
      await opening.taken.timeout(within);
      taken = true;
      // One that answers sooner, as another machine at the PC's old address
      // does, is no busy PC.
      slow = Timer(within - opening.age, () => ways?._awaits(opening));
      socket = await opening.secured.timeout(answersWithin);
    } on Object catch (error) {
      opening.awaited = false;
      // The next knock goes on with it, for as long as it waits there.
      if (taken && error is TimeoutException && _isAt(way, opening)) {
        opening.secured
            .whenComplete(() => opening.awaited ? null : _endAt(way, opening))
            .ignore();
      } else {
        _endAt(way, opening);
      }
      return false;
    } finally {
      slow?.cancel();
      ways?._awaitsNoMore(opening);
    }
    if (_isAt(way, opening)) _opening.remove(way.host);
    if (opening.ended || since != _forgotten) {
      socket.destroy();
      return false;
    }
    heard?.call(streams: false);
    // One asked anew left its own meanwhile.
    if (standsAt(way)) {
      socket.destroy();
      return true;
    }
    final standing = _standing[way.host] = _Standing(socket, streams: streams);
    unawaited(
      standing.ended.then((_) {
        if (identical(_standing[way.host], standing)) {
          _standing.remove(way.host);
        }
      }),
    );
    return true;
  }

  /// The connection to [way] a knock waits on: the one the knock before left
  /// waiting there, until [goingOnFor] after it began, as one to a PC that lost
  /// its power is never answered; else, or asked [anew], a new one.
  ///
  /// So a busy PC has one of the phone's to answer at a time, however many
  /// looks that takes (A726): dart:io closes none whose TLS is under way.
  Future<_Opening> _openingAt(
    Uri way, {
    required Duration goingOnFor,
    required bool anew,
  }) async {
    if (_opening[way.host] case final waiting?) {
      if (!anew && waiting.age < goingOnFor) return waiting;
      if (!waiting.awaited) _endAt(way, waiting);
    }
    final since = _forgotten;
    final opening = await _opens(way);
    if (since != _forgotten) {
      opening.end();
      throw const SocketException('The phone goes to another PC now');
    }
    return _opening[way.host] = opening;
  }

  bool _isAt(Uri way, _Opening opening) =>
      identical(_opening[way.host], opening);

  /// Gives up [opening], one to [way].
  void _endAt(Uri way, _Opening opening) {
    if (_isAt(way, opening)) _opening.remove(way.host);
    opening.end();
  }

  /// Whether what a knock left at [way] stands, for one to go on.
  bool standsAt(Uri way) => _standing[way.host]?.stands ?? false;

  /// Closes what stands, and has the knocks under way leave nothing, nor
  /// answer for the next at their ways in: as its ways end, or once it pairs
  /// with another PC.
  void forget() {
    _forgotten++;
    _knocking.clear();
    letGo();
  }

  /// Closes what stands, and gives up what opens, at each way [unless] doesn't
  /// keep; all of it with none given.
  void letGo({bool Function(String host)? unless}) {
    for (final host in [..._opening.keys]) {
      if (unless?.call(host) ?? false) continue;
      _opening.remove(host)?.end();
    }
    for (final host in [..._standing.keys]) {
      if (unless?.call(host) ?? false) continue;
      _standing.remove(host)?.letGo();
    }
  }

  /// The connection that stands at [url]'s way in, which it goes on, no
  /// one else's from then on; none where none does, nor for a call while
  /// what stands is the streams'.
  Socket? _taken(Uri url) {
    final standing = _standing[url.host];
    if (standing == null || standing.streams && !_streams(url)) return null;
    _standing.remove(url.host);
    return standing.take();
  }

  /// Whether [url] is the streams' connection: Serverpod's own path for
  /// their WebSocket.
  static bool _streams(Uri url) => url.path == '/v1/websocket';

  /// The ways in of [pc] whose certificate held another key than its own,
  /// by their host: a PC whose key changed, or another server at its
  /// address, as a pairing meets it (A315).
  final otherKeyAt = <String>{};

  /// The context a pinned connection checks its certificate in: one that
  /// trusts no root, so that every certificate comes to the pin.
  static final _noRoots = SecurityContext(withTrustedRoots: false);

  @override
  HttpClient createHttpClient(SecurityContext? context) {
    final client = super.createHttpClient(context);
    client.findProxy = (url) =>
        _pinned(url) ? 'DIRECT' : HttpClient.findProxyFromEnvironment(url);
    client.connectionFactory = (url, proxyHost, proxyPort) =>
        _connect(url, proxyHost, proxyPort, context);
    return client;
  }

  /// Whether [url] is at one of the PC's ways in, Anywhere's included.
  bool _pinned(Uri url) => switch (pc) {
    final pc? =>
      url.isScheme('https') &&
          (PhoneWays.throughAnywhere(url) ||
              pc.port == url.port && pc.addresses.contains(url.host)),
    null => false,
  };

  /// [connecting] to [url], telling [heard] of each byte it brings once it's
  /// open.
  ConnectionTask<Socket> _hearing(ConnectionTask<Socket> connecting, Uri url) {
    final streams = _streams(url);
    final socket = connecting.socket.then(
      (socket) => SocketBringing(
        socket,
        socket.map((bytes) {
          heard?.call(streams: streams);
          return bytes;
        }),
      ),
    );
    // As [_Opening]'s: a client that let go of it hears no failure.
    socket.ignore();
    return ConnectionTask.fromSocket(socket, connecting.cancel);
  }

  Future<ConnectionTask<Socket>> _connect(
    Uri url,
    String? proxyHost,
    int? proxyPort,
    SecurityContext? context,
  ) {
    if (url.host == PhoneWays.nowhere.host) {
      return Future.error(
        SocketException('A phone that paired with no PC reaches none'),
      );
    }
    if (PhoneWays.throughAnywhere(url) || _pinned(url)) {
      final standing = _taken(url);
      return (standing == null
              ? _opens(url).then((it) => it.task)
              : Future.value(
                  ConnectionTask.fromSocket(
                    Future.value(standing),
                    standing.destroy,
                  ),
                ))
          .then((it) => _hearing(it, url));
    }
    // Every other, as the client would connect with no factory.
    if (proxyHost != null && proxyPort != null) {
      return Socket.startConnect(proxyHost, proxyPort);
    }
    return url.isScheme('https')
        ? SecureSocket.startConnect(url.host, url.port, context: context)
        : Socket.startConnect(url.host, url.port);
  }

  /// A new connection to [way], one of [pc]'s ways in or Anywhere's, under
  /// TLS that takes [pc]'s key alone.
  Future<_Opening> _opens(Uri way) async {
    if (PhoneWays.throughAnywhere(way)) {
      final (pc, anywhere) = (this.pc, this.anywhere);
      if (pc == null || anywhere == null) {
        throw SocketException('This phone reaches no PC through Anywhere');
      }
      // A stream of the connection to [pc]'s server.
      final streaming = anywhere.open(pc);
      return _secured(
        way,
        streaming.then(pairedOver),
        breaks: () => streaming.then((stream) => stream.destroy()).ignore(),
      );
    }
    final connecting = await Socket.startConnect(way.host, way.port);
    return _secured(way, connecting.socket, breaks: connecting.cancel);
  }

  /// TLS that takes [pc]'s key alone over [connecting], a connection to [way],
  /// as it opens, which [breaks] breaks.
  _Opening _secured(
    Uri way,
    Future<Socket> connecting, {
    required void Function() breaks,
  }) => _Opening(
    taken: connecting,
    secured: connecting.then(
      (socket) => SecureSocket.secure(
        socket,
        host: way.host,
        context: _noRoots,
        onBadCertificate: (certificate) =>
            takes(certificate.der, host: way.host, port: way.port),
      ),
    ),
    breaks: breaks,
  );

  /// Whether it takes the certificate [der] from [host] on [port]: only at
  /// [pc]'s ways in, Anywhere's included, and only its key. Another key
  /// there is noted ([otherKeyAt]).
  bool takes(List<int> der, {required String host, required int port}) {
    final pc = this.pc;
    if (pc == null ||
        host != PhoneWays.anywhere.host &&
            (port != pc.port || !pc.addresses.contains(host))) {
      return false;
    }
    final taken = '${sha256.convert(der)}' == pc.key.toLowerCase();
    if (!taken) otherKeyAt.add(host);
    return taken;
  }
}

/// A connection to a way in as it opens ([PinnedHttps._opens]): somebody there
/// has [taken] it, then its https opens on it, [secured].
final class _Opening {
  _Opening({
    required this.taken,
    required this.secured,
    required this._breaks,
  }) {
    // One that fails is told to who waits for it, and one given up to nobody
    // (A566).
    taken.ignore();
    secured.ignore();
  }

  final Future<void> taken;
  final Future<Socket> secured;
  final void Function() _breaks;

  /// Whether a knock waits for it.
  var awaited = false;

  /// Whether it was given up.
  var ended = false;

  /// By the wall's clock, as a phone's timers stand still while it sleeps.
  final _since = DateTime.now();

  Duration get age => DateTime.now().difference(_since).abs();

  /// Gives it up: Anywhere's stream breaks at once, and a connection nobody has
  /// taken; one whose TLS is under way, which dart:io can't close, is closed as
  /// that ends.
  void end() {
    ended = true;
    _breaks();
    secured.then((socket) => socket.destroy()).ignore();
  }

  /// It, for a client to go on.
  ConnectionTask<Socket> get task => ConnectionTask.fromSocket(secured, end);
}

/// What a look asked its PC's ways in at once ([PhoneWays._find]): the way
/// the [first] of them to answer is, the Wi-Fi's ahead of the tailnet's, and
/// [each] in its own time, in order; none for one that doesn't.
typedef _Asked = ({Future<Uri?> first, List<Future<Uri?>> each});

/// What the phone's ways in hear of the phone ([PhoneWays.hear]).
enum PhoneMove {
  /// Its network changed, or came back (A435, A566): it has one.
  network,

  /// The app came to the front, whatever network the phone has.
  front,

  /// It has no network at all, as on a plane (L673): as the app starts
  /// listening, or since.
  offline,
}

/// A connection a look left standing at one of the PC's ways in
/// ([PinnedHttps.knocks]), its key checked and nothing sent on it: it's heard
/// ending, and brings what it's sent to who [take]s it.
final class _Standing {
  _Standing(this._socket, {required this.streams}) {
    _coming = _socket.listen(
      _brought.add,
      onError: _brought.addError,
      onDone: () {
        _ends();
        _brought.close();
      },
    );
    _brought
      ..onPause = _coming.pause
      ..onResume = _coming.resume
      ..onCancel = _coming.cancel;
    _lasts = Timer(lasts, letGo);
  }

  /// How long it stands with nobody taking it: longer than a stream waits to
  /// open again ([backoff]).
  static const lasts = Duration(seconds: 5);

  /// Whether it's a stream's alone to take.
  final bool streams;

  final Socket _socket;
  final _brought = StreamController<Uint8List>();
  late final StreamSubscription<Uint8List> _coming;
  late final Timer _lasts;

  /// By the wall's clock, as a phone's timers stand still while it sleeps.
  final _since = DateTime.now();

  final _ended = Completer<void>();

  /// Done once it ended, by the PC or as it was let go.
  Future<void> get ended => _ended.future;

  void _ends() {
    _lasts.cancel();
    if (!_ended.isCompleted) _ended.complete();
  }

  /// Whether it stands still, for one to take.
  bool get stands =>
      !_ended.isCompleted && DateTime.now().difference(_since).abs() < lasts;

  /// It, for the one that goes on it from now on; none once it stands no
  /// more.
  Socket? take() {
    if (!stands) {
      letGo();
      return null;
    }
    _lasts.cancel();
    return SocketBringing(_socket, _brought.stream);
  }

  /// Closes it, untaken.
  void letGo() {
    _ends();
    _socket.destroy();
  }
}

/// How long the phone's look waits for its PC's Wi-Fi's way in once its
/// tailnet's answered (the coordinator, on A315): at home the Wi-Fi's
/// answers within a few milliseconds and wins; away from home, the phone
/// goes to the tailnet's no later than that after its answer, where it
/// once waited out the Wi-Fi's whole [findWithin].
const wifiAhead = Duration(milliseconds: 300);

/// How long a phone's ways in may leave its look unanswered before it dials
/// Anywhere beside them (A615): a PC at home, or on the tailnet, answers
/// well within it, so that the dial, whose relay asks ruddr.sh, goes only
/// where they are likely not to.
const anywhereAhead = Duration(milliseconds: 600);

/// Where the phone finds its server (A309): at the PC [keep] holds, the
/// first of its ways in that answers ([firstAnswering]), else Anywhere
/// ([anywhere]; A332), its https taking that PC's key alone
/// ([PinnedHttps]); or, with none kept, as a phone paired before A309, at
/// the address its build names, [built]; with neither, [nowhere].
///
/// Its [server] is where the phone's calls and streams go
/// ([ClientApi.local]), looked for once before they go, as the app starts:
/// each stream lost looks again, as on the desktop, so a phone that left
/// the Wi-Fi reaches its PC on the tailnet with no restart, and one whose
/// look found none says so ([LocalServer.found]). While a look finds none,
/// they go to the PC's first way in, the Wi-Fi's.
/// loses no stream, as its tailnet and Anywhere go on there: as its network
/// changes, it asks the ways nearer than the one it goes by ([hear];
/// A435).
final class PhoneWays {
  PhoneWays._(
    this._keep,
    this.pins,
    this.built,
    this._pc,
    this._within,
    this._answersWithin,
    this._anywhere,
    this._anywhereWithin,
    this._anywhereAhead,
    this._last,
    this._streams,
  ) {
    _refusals = _anywhere?.notAdmitted.listen((server) {
      if (server == _pc?.endpointId) _refused.value++;
    });
  }

  /// The phone's ways, with the PC [keep] holds, its https made the app's
  /// own ([HttpOverrides.global]): that of the isolate it starts in, as
  /// the push handler's behind the app starts its own. It starts before
  /// the isolate's first WebSocket, which keeps the https that stood then
  /// ([PinnedHttps]), and ends once its first look, which every way in is
  /// asked in at once, has: somebody there within [within], as a PC that's off
  /// or away tells soon, and its answer within [answersWithin] from then, as a
  /// busy one takes its time (A726). Away from the Wi-Fi, it takes the
  /// tailnet's way in [wifiAhead] after it answered ([_find]), and
  /// [anywhere]'s, when given, dialled beside them once they left it
  /// unanswered for [ahead], within [anywhereWithin]. What a look leaves
  /// standing is the [streams]' connection's, or, where the isolate opens no
  /// stream, a call's ([PinnedHttps.knocks]).
  static Future<PhoneWays> start({
    required TokenKeep keep,
    required Uri? built,
    Duration within = findWithin,
    Duration answersWithin = lookWithin,
    AnywhereWay? anywhere,
    Duration anywhereWithin = IrohAnywhere.dialsWithin,
    Duration ahead = anywhereAhead,
    bool streams = true,
  }) async {
    final ways = await ready(
      keep: keep,
      built: built,
      within: within,
      answersWithin: answersWithin,
      anywhere: anywhere,
      anywhereWithin: anywhereWithin,
      ahead: ahead,
      streams: streams,
    );
    await ways.begin();
    return ways;
  }

  /// The phone's ways as [start] makes them, with nothing looked at and
  /// nothing dialled (A387): the PC [keep] holds, read on the phone alone,
  /// and its https made the app's own. Every look its [server] is asked for
  /// waits for [begin], so that a paired runtime made as a pairing opens
  /// reaches nothing outside the phone until the pairing's first outside
  /// work.
  static Future<PhoneWays> ready({
    required TokenKeep keep,
    required Uri? built,
    Duration within = findWithin,
    Duration answersWithin = lookWithin,
    AnywhereWay? anywhere,
    Duration anywhereWithin = IrohAnywhere.dialsWithin,
    Duration ahead = anywhereAhead,
    bool streams = true,
  }) async {
    final last = keep.lastWay().then<String?>(
      (host) => host,
      onError: (Object _) => null,
    );
    PairedPc? pc;
    try {
      pc = await keep.readPc();
    } catch (_) {
      // A keychain it can't read holds none it may go to.
    }
    final pins = PinnedHttps.standFor(pc)..anywhere = anywhere;
    final ways = PhoneWays._(
      keep,
      pins,
      built,
      pc,
      within,
      answersWithin,
      anywhere,
      anywhereWithin,
      ahead,
      await last,
      streams,
    );
    pins.ways = ways;
    ways.server = LocalServer(
      find: ways._find,
      fallback: pc?.ways.first ?? built ?? nowhere,
      nearer: ways._nearer,
      onFound: ways._goesBy,
    );
    ways.server.finds.addListener(ways._tellAnswers);
    return ways;
  }

  /// Makes the first look, which ends once every way in was asked within
  /// its time, as [start] says: the looks asked for before it go on with
  /// it. Once.
  Future<void> begin() {
    if (!_begun.isCompleted) _begun.complete();
    return server.firstLook();
  }

  /// Done as [begin] lets the looks go.
  final _begun = Completer<void>();

  /// Whether it [end]ed.
  var _ended = false;

  /// Ends it whole, as its paired runtime ends (A387): no look goes out
  /// from now on, a look under way goes no further than its ways in, and
  /// Anywhere closes, a dial under way with it, so that what comes late
  /// keeps nothing.
  Future<void> end() async {
    _ended = true;
    unawaited(_back.close());
    // Not a runtime's that took its place already.
    if (identical(pins.ways, this)) pins.forget();
    await _changes?.cancel();
    await _refusals?.cancel();
    await _anywhere?.close();
  }

  /// Hears each of [changes], as the phone's network changing or the app
  /// coming to the front, until it [end]s (A435): the ways in nearer than
  /// the one the phone goes by are asked again, and its calls and streams
  /// move to the first that answers ([LocalServer.lookNearer]). It asks at
  /// no other time. A phone out of its PC's reach tries that moment, on
  /// every way (A566): a look under way asks the ways in again ([_find]),
  /// Anywhere is dialled as on a new network ([AnywhereWay.networkChanged]),
  /// and each stream of [reach] that waits to open again opens, its waits
  /// beginning anew ([Reach.tryAnew]). And [reach] is told as any bytes of
  /// the PC's come ([PinnedHttps.heard]).
  ///
  /// With no network ([PhoneMove.offline]) it asks nothing: no way in can
  /// answer, so that none did says nothing of the PC ([answers]; L673), and
  /// [reach] is lost until there's a network again.
  void hear(Stream<PhoneMove> changes, Reach reach) {
    if (_ended) return;
    pins.heard = reach.hears;
    _changes = changes.listen((move) {
      switch (move) {
        case PhoneMove.offline:
          _offline = true;
          _unasked = true;
          _tellAnswers();
          reach.offline();
          return;
        case PhoneMove.network:
          _offline = false;
          reach.online();
        case PhoneMove.front:
      }
      _back.add(null);
      _anywhere?.networkChanged();
      reach.tryAnew();
      unawaited(server.lookNearer());
    });
  }

  /// Has the next look dial Anywhere, whatever a relay's refusal has it
  /// wait for ([AnywhereWay.tryNow]; A441), as you ask for the PC again.
  void tryNow() => _anywhere?.tryNow();

  StreamSubscription<PhoneMove>? _changes;

  /// Whether the phone has no network, as it last heard ([hear]).
  var _offline = false;

  /// Whether no look asked the ways in over a network since the phone had
  /// none: the last look's end says nothing of the PC then.
  var _unasked = false;

  /// Whether the PC answers at one of its ways in, as far as the phone can
  /// tell: false once a look the phone had a network for found none, as
  /// when the PC moved, which Home's foot says with Scan again; true while
  /// it has no network, and until a look over the next one ends (L673), its
  /// first as the app starts included, and while a look waits for the answer of
  /// somebody there ([_awaited]; A726).
  ValueListenable<bool> get answers => _answers;
  late final ValueNotifier<bool> _answers = ValueNotifier(
    server.foundAtStart.value ?? true,
  );

  void _tellAnswers() =>
      _answers.value = server.found || _unasked || _awaited.isNotEmpty;

  /// The connections somebody at a way in took, and whose https a look has
  /// waited for longer than the PC takes when it isn't busy: until the look
  /// ends, that's a PC that takes its time, not one that moved (A726).
  final _awaited = <_Opening>{};

  void _awaits(_Opening opening) {
    _awaited.add(opening);
    _tellAnswers();
  }

  void _awaitsNoMore(_Opening opening) => _awaited.remove(opening);

  /// Tells the look under way each change [hear] hears, at once.
  final _back = StreamController<void>.broadcast(sync: true);

  /// What a look gives once its ways ended: nothing, ever, so that each
  /// stream that waits for it waits on, reaching nowhere.
  static Future<Uri?> _never() => Completer<Uri?>().future;

  /// Where a phone with no PC kept and no address built in goes: nowhere
  /// its https reaches ([PinnedHttps]), so that each call and stream fails
  /// at once until it pairs.
  static final nowhere = Uri.parse('https://nowhere.invalid/');

  /// Where the phone's calls and streams go through Anywhere (A332): a host
  /// no network names, whose connections are streams of the connection to
  /// its PC's server ([PinnedHttps]).
  static final anywhere = Uri.parse('https://anywhere.invalid/');

  /// Whether [url] goes through Anywhere ([anywhere]): the one rule its
  /// calls' way ([PinnedHttps]) and its streams' wait (ClientApi) take.
  static bool throughAnywhere(Uri url) => url.host == anywhere.host;

  final TokenKeep _keep;

  /// The https the phone talks to its PC over, its isolate's.
  final PinnedHttps pins;

  /// The address the build names, where a phone with no PC kept goes; none
  /// for a build that names none.
  final Uri? built;

  /// How long the phone waits for somebody to be at a way in.
  final Duration _within;

  /// How long it then waits for the PC's server to answer there, which a busy
  /// one can take (A726): as long as the app gives one that says nothing
  /// ([Reach.lostAfter]).
  final Duration _answersWithin;

  /// Anywhere's way to the PC's server; none where the phone dials no
  /// Anywhere.
  final AnywhereWay? _anywhere;

  /// How long each try through Anywhere has to reach the PC, its dial and its
  /// ask of ruddr.sh included (A332's review); the PC's answer then has its own
  /// time, as at any way in (A726).
  final Duration _anywhereWithin;

  /// How long the PC's ways in may leave a look unanswered before it dials
  /// Anywhere beside them.
  final Duration _anywhereAhead;

  /// Where the phone's calls and streams go.
  late final LocalServer server;

  PairedPc? _pc;

  /// The PC it goes to; none, with none kept.
  PairedPc? get pc => _pc;

  /// The PC the keychain keeps, as the screens name it (A315): [pc], told
  /// as a pairing or the machine's info changes it.
  ValueListenable<PairedPc?> get kept => _kept;
  late final ValueNotifier<PairedPc?> _kept = ValueNotifier(_pc);

  /// How many times the PC's server, reached through Anywhere, said since
  /// the phone last paired that it isn't paired with it (S574;
  /// [AnywhereWay.notAdmitted]), as one unpaired while the phone was off
  /// does: no call or stream of the phone's gets there, so its
  /// `pairing.watch` never says so.
  ValueListenable<int> get refused => _refused;
  final _refused = ValueNotifier(0);
  StreamSubscription<String>? _refusals;

  /// Where a look finds it: the first of the PC's ways in that answers, the
  /// Wi-Fi's whenever it answers, at once as at home, else the tailnet's,
  /// within [wifiAhead] of its answer while the Wi-Fi's hasn't, as away
  /// from home; each look again goes back to the Wi-Fi's as it answers. Once
  /// neither answered for [anywhereAhead], or both failed, Anywhere's is
  /// asked beside them ([_overAnywhere]; A615), and the first that answers
  /// is taken. The way the phone went by last waits for no other: it's asked
  /// at once, and taken as it answers (A616). A nearer one lets the dial go
  /// ([_goesBy]), and one that answers after the one taken, in its own time,
  /// takes the phone over ([_takesOver]). Each time the phone is back
  /// meanwhile, on another network or at the front ([hear]; A566), it begins
  /// the asks anew, beside what it asked before, which may never answer, and
  /// takes the first of them all that does: Anywhere's too, whose dial then
  /// asks ruddr.sh again, once each time. Or, with none kept, the build's
  /// address. None looks before [begin], nor once it [end]ed.
  Future<Uri?> _find() async {
    await _begun.future;
    if (_ended) return _never();
    final pc = _pc;
    if (pc == null) return built;
    final last = _last;
    final found = Completer<Uri?>();
    var asked = 0;
    Future<void> ask(Future<Uri?> Function() ways) async {
      asked++;
      Uri? way;
      try {
        way = await ways();
      } on Object {
        // A way that fails is none.
      }
      asked--;
      if (_ended || found.isCompleted) return;
      if (way != null || asked == 0) found.complete(way);
    }

    // Every way, the one it went by last on its own, [anew] beside what was
    // asked of it before.
    final asks = <_Asked>[];
    void askAll({bool anew = false}) {
      final near = _firstOf(pc.ways, anew: anew);
      final each = {
        for (final way in pc.ways)
          way.host: _knocks(way).then((there) => there ? way : null),
      };
      asks.add((first: near, each: [...each.values]));
      unawaited(ask(() => near));
      if (each[last] case final first?) unawaited(ask(() => first));
      if (_anywhere == null) return;
      unawaited(
        ask(() async {
          if (last != anywhere.host) {
            final ahead = Completer<void>();
            final waits = Timer(_anywhereAhead, ahead.complete);
            await Future.any([near, ahead.future]);
            waits.cancel();
          }
          if (_ended || found.isCompleted) return null;
          return _overAnywhere(
            pc,
            answers: (way) => _knocks(way, anew: anew),
            unless: () => found.isCompleted,
          );
        }),
      );
    }

    _finding++;
    askAll();
    final backs = _back.stream.listen((_) => askAll(anew: true));
    final way = await found.future;
    _finding--;
    unawaited(backs.cancel());
    if (!_offline) {
      _unasked = false;
      // One that found it says so as the server takes it.
      if (way == null) _tellAnswers();
    }
    if (way != null) {
      for (final asked in asks) {
        unawaited(_takesOver(pc, asked));
      }
    }
    return way;
  }

  /// How many looks are under way.
  var _finding = 0;

  /// The host of the way the phone went by last, in this run or the one
  /// before, which waits for no other as a look asks it ([_find]; A616).
  String? _last;

  /// Whether this isolate opens streams, which what a look leaves is for.
  final bool _streams;

  /// Its PC's ways in, in order; none with none kept.
  List<Uri> get _waysIn => _pc?.ways ?? const [];

  /// Whether [way] is nearer than [than], in the order the phone goes by:
  /// the Wi-Fi's, the tailnet's, then Anywhere's.
  bool _isNearer(String way, {required String than}) {
    final hosts = [for (final way in _waysIn) way.host, anywhere.host];
    final (at, before) = (hosts.indexOf(way), hosts.indexOf(than));
    return at != -1 && at < before;
  }

  /// Whether the PC is at [way] ([PinnedHttps.knocks]), its connection left
  /// for what opens there next, or closed at once where the phone goes by a
  /// nearer way already.
  Future<bool> _knocks(Uri way, {bool anew = false}) async {
    final there = await _outside(
      () => pins.knocks(
        way,
        within: _within,
        answersWithin: _answersWithin,
        anew: anew,
        streams: _streams,
      ),
    );
    if (there != true) return false;
    if (_finding == 0 &&
        server.found &&
        !_stays(way.host, by: server.address.host)) {
      _letGo(unless: (host) => host != way.host);
    }
    return true;
  }

  /// Has the https close what this one's looks left and opened at each way
  /// [unless] doesn't keep ([PinnedHttps.letGo]): nothing once another took its
  /// place there, whose looks go on.
  void _letGo({required bool Function(String host) unless}) {
    if (identical(pins.ways, this)) pins.letGo(unless: unless);
  }

  /// Whether what a look left standing at [way] stays, the phone going [by]
  /// another: its own, and a nearer one's, which takes it over.
  bool _stays(String way, {required String by}) =>
      way == by || _isNearer(way, than: by);

  /// Has the phone go over to a way in nearer than the one a look took, as
  /// one [asked] by it answers in the time it has left, by that answer, asking
  /// it no second time ([LocalServer.heardNearer]): a PC at home that was slow
  /// for a second keeps no phone on the relay (A615), nor on the way it went
  /// by away from home (A616). The first of them to answer goes first, as a
  /// look takes it, then each other in its own time: one answer is gone by
  /// once, whether or not its streams' connection opened there.
  Future<void> _takesOver(PairedPc pc, _Asked asked) async {
    Future<void> goesBy(Uri? way) async {
      if (way == null || _ended) return;
      await server.heardNearer(
        (at) => _pc?.key == pc.key && _isNearer(way.host, than: at.host)
            ? way
            : null,
      );
    }

    final first = await asked.first;
    await goesBy(first);
    for (final each in asked.each) {
      unawaited(each.then((way) => way == first ? null : goesBy(way)));
    }
  }

  /// The first to answer of the PC's ways in nearer than [at], the one the
  /// phone goes by, as a look asks them ([_find]): from Anywhere, all of
  /// them; from the tailnet's, the Wi-Fi's; from the Wi-Fi's, and before
  /// [begin], none. It asks once all that the look before asked has
  /// answered or run out: one that took the tailnet's still waits for the
  /// Wi-Fi's then, and a way is never asked twice at once by the phone's
  /// changes of network while it reaches its PC.
  Future<Uri?> _nearer(Uri at) async {
    final pc = _pc;
    if (pc == null || !_begun.isCompleted) return null;
    final nearer = at == anywhere
        ? pc.ways
        : pc.ways.takeWhile((way) => way != at).toList();
    if (nearer.isEmpty) return null;
    await _asked;
    return _firstOf(nearer);
  }

  /// The first of [ways] that answers, the Wi-Fi's [wifiAhead] of the
  /// tailnet's.
  Future<Uri?> _firstOf(List<Uri> ways, {bool anew = false}) => _outside(() {
    final asks = <Future<bool>>[];
    final first = firstAnswering(
      ways,
      within: _within,
      ahead: wifiAhead,
      answers: (way, {within = findWithin}) {
        final answers = _knocks(way, anew: anew);
        asks.add(answers);
        return answers;
      },
    );
    _asked = Future.wait([_asked, ...asks]);
    return first;
  });

  /// Done once every way the looks until now asked has answered or run out,
  /// those they took another before included.
  Future<void> _asked = Future.value();

  /// The phone goes by [way] now: what a look left standing farther away
  /// closes, and, by one of its PC's ways in, it leaves Anywhere
  /// ([AnywhereWay.leave]). The keychain keeps which way, for the next start
  /// ([_last]).
  void _goesBy(Uri way) {
    _letGo(unless: (host) => _stays(host, by: way.host));
    if (way != anywhere) _anywhere?.leave();
    if (_pc == null || way.host == _last) return;
    _last = way.host;
    // One it can't keep only waits for the others at the next start.
    unawaited(_keep.keepLastWay(way.host).then((_) {}, onError: (Object _) {}));
  }

  /// [anywhere], where the phone reaches [pc]'s server through Anywhere within
  /// [_anywhereWithin], and it [answers] there, over the https the look runs
  /// under; none where it doesn't, or where the phone dials no Anywhere. A dial
  /// that takes longer goes on, for the next look to take. Nothing is asked
  /// through one that ends once [unless] says that the phone goes by a nearer
  /// way.
  Future<Uri?> _overAnywhere(
    PairedPc pc, {
    required Future<bool> Function(Uri way) answers,
    bool Function()? unless,
  }) async {
    final way = _anywhere;
    if (way == null) return null;
    final reached = await _outside(
      () => way.reach(pc),
    ).timeout(_anywhereWithin, onTimeout: () => null);
    if (reached != true || (unless?.call() ?? false)) return null;
    return await answers(anywhere) ? anywhere : null;
  }

  /// Pairs with [pc] by [claim]: at the first of its ways in that answers,
  /// found and claimed at over an https of their own that takes [pc]'s key
  /// alone ([HttpOverrides.runWithHttpOverrides]), while the phone's calls
  /// and streams go on to the PC before it, over this isolate's, which
  /// takes that one's key alone, the looks for it included. With a
  /// [ticket] its QR carried, when none of its ways in answers, through
  /// Anywhere once ruddr.sh admitted the phone by it ([AnywhereWay.admit];
  /// anywhere.md, *How the two meet*; A332); with none, on its Wi-Fi or
  /// its tailnet alone. None of them answering is [NoWayIn], and
  /// [KeyChanged] when one answered with another key (A315). The way in it
  /// claimed at, and what the claim gave.
  ///
  /// Each way in has the look's own times (A726): a PC that has just installed
  /// Ruddr reads all its chats as you pair, and takes its time to answer.
  Future<({Uri address, T claimed})> pairingWith<T>(
    PairedPc pc,
    Future<T> Function(Uri address) claim, {
    String? ticket,
  }) {
    final pins = PinnedHttps._(pc)..anywhere = _anywhere;
    // Its claim takes the connection the knock leaves.
    Future<bool> answers(Uri way) async =>
        await _outside(
          () => pins.knocks(
            way,
            within: _within,
            answersWithin: _answersWithin,
            streams: false,
          ),
        ) ??
        false;
    return HttpOverrides.runWithHttpOverrides(() async {
      try {
        final address =
            await firstAnswering(
              pc.ways,
              ahead: findWithin,
              answers: (way, {within = findWithin}) => answers(way),
            ) ??
            await _pairingOverAnywhere(pc, ticket, answers: answers) ??
            (throw pins.otherKeyAt.isEmpty ? NoWayIn(pc) : KeyChanged(pc));
        return (address: address, claimed: await claim(address));
      } finally {
        pins.forget();
      }
    }, pins);
  }

  /// [anywhere], where ruddr.sh admits the phone by [ticket] and Anywhere
  /// reaches [pc]'s server, which [answers] there ([_overAnywhere]); none with
  /// no ticket.
  Future<Uri?> _pairingOverAnywhere(
    PairedPc pc,
    String? ticket, {
    required Future<bool> Function(Uri way) answers,
  }) async {
    final way = _anywhere;
    if (way == null || ticket == null || pc.endpointId == null) return null;
    if (await _outside(() => way.admit(pc, ticket)) != true) return null;
    return _overAnywhere(pc, answers: answers);
  }

  /// The phone paired with [pc] at [address], the way in [pairingWith]
  /// claimed at, and the keychain kept it: its calls and streams go there
  /// from now on, its https taking [pc]'s key alone
  /// ([LocalServer.foundAt]).
  void paired(PairedPc pc, {required Uri address}) {
    if (_ended) return;
    _pc = pc;
    _kept.value = pc;
    _refused.value = 0;
    pins.pc = pc;
    server.foundAt(address);
  }

  /// The key the server at [host] offers on [port], the SHA-256 of its
  /// certificate in hex, whatever its roots or the pins say of it, for you
  /// to match with your PC's, as Type it reads it (A315): none when
  /// nobody takes a connection there, or answers it over TLS, within the look's
  /// times (A726), nor once its ways [end]ed ([_outside]).
  Future<String?> keyAt(String host, int port) => _outside(() async {
    ConnectionTask<RawSocket>? connecting;
    // Its own, to close whether or not its TLS ever opens.
    RawSocket? taken;
    try {
      connecting = await RawSocket.startConnect(host, port);
      taken = await connecting.socket.timeout(_within);
      final secured = await RawSecureSocket.secure(
        taken,
        host: host,
        onBadCertificate: (_) => true,
      ).timeout(_answersWithin);
      final der = secured.peerCertificate?.der;
      return der == null ? null : '${sha256.convert(der)}';
    } on Object {
      return null;
    } finally {
      if (taken == null) connecting?.cancel();
      connecting?.socket.then((socket) => socket.close()).ignore();
    }
  });

  /// Starts [work], what the ways reach outside the phone for, while they
  /// haven't [end]ed, and gives what it found; once they have, it starts
  /// none and gives none (A382's map, §4, row 9; A387). The one place a
  /// look at the PC's ways in, a read of its key and a dial or an
  /// admission through Anywhere begin, so that whatever goes on after Back,
  /// from Scan, Type it or any caller after them, finds the ways ended
  /// there and reaches nothing.
  Future<T?> _outside<T>(Future<T?> Function() work) async =>
      _ended ? null : await work();

  /// Takes the [name] the machine's info gives its PC, in place of the one
  /// kept: none, from a server that gives none, keeps it.
  Future<void> named(String? name) async {
    final pc = _pc;
    if (pc == null || name == null || name == pc.name) return;
    final renamed = pc.named(name);
    _pc = renamed;
    _kept.value = renamed;
    pins.pc = renamed;
    await _keep.writePc(renamed);
  }
}
