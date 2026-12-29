import 'dart:async';
import 'dart:io';
import 'dart:isolate' show Isolate;

import 'package:crypto/crypto.dart' show sha256;
import 'package:flutter/foundation.dart' show ValueListenable, ValueNotifier;
import 'package:ruddr_client/local_server.dart'
    show answersAsRuddr, findWithin, firstAnswering;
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
  PinnedHttps._([this.pc]);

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
  PairedPc? pc;

  /// Anywhere's way to [pc]'s server, which [PhoneWays.anywhere]'s
  /// connections take; none where the phone dials no Anywhere.
  AnywhereWay? anywhere;

  /// Told each time any of [pc]'s bytes come, and whether on a connection
  /// of its streams: a slow network brings them long before the event or the
  /// answer they're of is whole ([Reach.hears]; A597).
  void Function({required bool streams})? heard;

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
    // Serverpod's own path for its streams' WebSocket.
    final streams = url.path == '/v1/websocket';
    final socket = connecting.socket.then(
      (socket) => SocketBringing(
        socket,
        socket.map((bytes) {
          heard?.call(streams: streams);
          return bytes;
        }),
      ),
    );
    // As [_overAnywhere]'s: a client that let go of it hears no failure.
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
    if (PhoneWays.throughAnywhere(url)) {
      return _overAnywhere(url).then((it) => _hearing(it, url));
    }
    if (_pinned(url)) {
      return SecureSocket.startConnect(
        url.host,
        url.port,
        context: _noRoots,
        onBadCertificate: (certificate) =>
            takes(certificate.der, host: url.host, port: url.port),
      ).then((it) => _hearing(it, url));
    }
    // Every other, as the client would connect with no factory.
    if (proxyHost != null && proxyPort != null) {
      return Socket.startConnect(proxyHost, proxyPort);
    }
    return url.isScheme('https')
        ? SecureSocket.startConnect(url.host, url.port, context: context)
        : Socket.startConnect(url.host, url.port);
  }

  /// A connection to [url], Anywhere's: a stream of the connection to
  /// [pc]'s server, under TLS that takes [pc]'s key alone, as its Wi-Fi's
  /// does; none while the phone keeps no PC, or dials no Anywhere.
  Future<ConnectionTask<Socket>> _overAnywhere(Uri url) {
    final (pc, anywhere) = (this.pc, this.anywhere);
    if (pc == null || anywhere == null) {
      return Future.error(
        SocketException('This phone reaches no PC through Anywhere'),
      );
    }
    final secured = anywhere
        .open(pc)
        .then(
          (stream) => SecureSocket.secure(
            stream,
            host: url.host,
            context: _noRoots,
            onBadCertificate: (certificate) =>
                takes(certificate.der, host: url.host, port: url.port),
          ),
        );
    // One that fails is told to who waits for the task's socket. The task's
    // cancel takes it too, so that a client that let go of it first leaves
    // no failure nobody heard (A566).
    secured.ignore();
    return Future.value(
      ConnectionTask.fromSocket(
        secured,
        () => secured.then((socket) => socket.destroy(), onError: (_) {}),
      ),
    );
  }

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
    this._anywhere,
    this._anywhereWithin,
    this._anywhereAhead,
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
  /// asked in at once within [within], has: away from the Wi-Fi, the
  /// tailnet's way in [wifiAhead] after it answered ([_find]), and
  /// [anywhere]'s, when given, dialled beside them once they left it
  /// unanswered for [ahead], within [anywhereWithin].
  static Future<PhoneWays> start({
    required TokenKeep keep,
    required Uri? built,
    Duration within = findWithin,
    AnywhereWay? anywhere,
    Duration anywhereWithin = IrohAnywhere.dialsWithin,
    Duration ahead = anywhereAhead,
  }) async {
    final ways = await ready(
      keep: keep,
      built: built,
      within: within,
      anywhere: anywhere,
      anywhereWithin: anywhereWithin,
      ahead: ahead,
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
    AnywhereWay? anywhere,
    Duration anywhereWithin = IrohAnywhere.dialsWithin,
    Duration ahead = anywhereAhead,
  }) async {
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
      anywhere,
      anywhereWithin,
      ahead,
    );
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
  /// it has no network, and until a look over the next one ends (L673).
  ValueListenable<bool> get answers => _answers;
  late final ValueNotifier<bool> _answers = ValueNotifier(server.found);

  void _tellAnswers() => _answers.value = server.found || _unasked;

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

  final Duration _within;

  /// Anywhere's way to the PC's server; none where the phone dials no
  /// Anywhere.
  final AnywhereWay? _anywhere;

  /// How long each try through Anywhere takes at most, its dial, its ask
  /// of ruddr.sh and its answer as Ruddr's included (A332's review).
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
  /// is taken: a nearer one lets the dial go ([_goesBy]), and one that
  /// answers after Anywhere's, in its own time, takes the phone over
  /// ([_takesOver]). Each time the phone is back meanwhile ([hear]; A566), it
  /// asks them all again from the start, Anywhere's too, beside what it asked
  /// before, which may never answer, and takes the first of them all that
  /// does. Or, with none kept, the build's address. None looks before
  /// [begin], nor once it [end]ed.
  Future<Uri?> _find() async {
    await _begun.future;
    if (_ended) return _never();
    final pc = _pc;
    if (pc == null) return built;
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

    final asksNear = <Future<Uri?>>[];
    void askAll() {
      final near = _firstOf(pc.ways);
      asksNear.add(near);
      unawaited(ask(() => near));
      if (_anywhere == null) return;
      unawaited(
        ask(() async {
          final ahead = Completer<void>();
          final waits = Timer(_anywhereAhead, ahead.complete);
          await Future.any([near, ahead.future]);
          waits.cancel();
          if (_ended || found.isCompleted) return null;
          return _overAnywhere(pc, unless: () => found.isCompleted);
        }),
      );
    }

    askAll();
    final backs = _back.stream.listen((_) => askAll());
    final way = await found.future;
    unawaited(backs.cancel());
    if (!_offline) {
      _unasked = false;
      // One that found it says so as the server takes it.
      if (way == null) _tellAnswers();
    }
    if (way == anywhere) {
      for (final near in asksNear) {
        unawaited(_takesOver(pc, near));
      }
    }
    return way;
  }

  /// Once one of [pc]'s ways in answers [near], asked by a look that took
  /// Anywhere's before, the phone goes by it, asking it no second time
  /// ([LocalServer.heardNearer]): a PC at home that was slow for a second
  /// keeps no phone on the relay (A615).
  Future<void> _takesOver(PairedPc pc, Future<Uri?> near) async {
    final way = await near;
    if (way == null || _ended) return;
    await server.heardNearer(
      (at) => at == anywhere && _pc?.key == pc.key ? way : null,
    );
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
  Future<Uri?> _firstOf(List<Uri> ways) => _outside(() {
    final asks = <Future<bool>>[];
    final first = firstAnswering(
      ways,
      within: _within,
      ahead: wifiAhead,
      answers: (way, {within = findWithin}) {
        final answers = answersAsRuddr(way, within: within);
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

  /// The phone goes by [way] now: by one of its PC's ways in, it leaves
  /// Anywhere ([AnywhereWay.leave]).
  void _goesBy(Uri way) {
    if (way != anywhere) _anywhere?.leave();
  }

  /// [anywhere], where the phone reaches [pc]'s server through Anywhere and
  /// it answers there as Ruddr's, over the https the look runs under,
  /// within [_anywhereWithin]; none where it doesn't, or where the phone
  /// dials no Anywhere. A dial that takes longer goes on, for the next look
  /// to take. Nothing is asked through one that ends once [unless] says that
  /// the phone goes by a nearer way.
  Future<Uri?> _overAnywhere(PairedPc pc, {bool Function()? unless}) async {
    final way = _anywhere;
    if (way == null) return null;
    Future<Uri?> trying() async {
      if (await _outside(() => way.reach(pc)) != true) return null;
      if (unless?.call() ?? false) return null;
      final answers = await _outside(
        () => answersAsRuddr(anywhere, within: _within),
      );
      return answers == true ? anywhere : null;
    }

    return trying().timeout(_anywhereWithin, onTimeout: () => null);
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
  Future<({Uri address, T claimed})> pairingWith<T>(
    PairedPc pc,
    Future<T> Function(Uri address) claim, {
    String? ticket,
  }) {
    final pins = PinnedHttps._(pc)..anywhere = _anywhere;
    return HttpOverrides.runWithHttpOverrides(() async {
      final address =
          await _outside(() => firstAnswering(pc.ways, within: _within)) ??
          await _pairingOverAnywhere(pc, ticket) ??
          (throw pins.otherKeyAt.isEmpty ? NoWayIn(pc) : KeyChanged(pc));
      return (address: address, claimed: await claim(address));
    }, pins);
  }

  /// [anywhere], where ruddr.sh admits the phone by [ticket] and Anywhere
  /// reaches [pc]'s server ([_overAnywhere]); none with no ticket.
  Future<Uri?> _pairingOverAnywhere(PairedPc pc, String? ticket) async {
    final way = _anywhere;
    if (way == null || ticket == null || pc.endpointId == null) return null;
    if (await _outside(() => way.admit(pc, ticket)) != true) return null;
    return _overAnywhere(pc);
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
  /// nothing answers there over TLS within the look's time, nor once its
  /// ways [end]ed ([_outside]).
  Future<String?> keyAt(String host, int port) => _outside(() async {
    final connecting = SecureSocket.connect(
      host,
      port,
      onBadCertificate: (_) => true,
      timeout: _within,
    );
    try {
      final socket = await connecting.timeout(_within);
      final der = socket.peerCertificate?.der;
      socket.destroy();
      return der == null ? null : '${sha256.convert(der)}';
    } catch (_) {
      // One that connects after its time is closed as it comes.
      unawaited(
        connecting.then((late) => late.destroy(), onError: (Object _) {}),
      );
      return null;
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
