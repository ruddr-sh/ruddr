import 'dart:async';
import 'dart:io';

import 'package:crypto/crypto.dart' show sha256;
import 'package:flutter/foundation.dart' show ValueListenable, ValueNotifier;
import 'package:ruddr_client/local_server.dart' show findWithin, firstAnswering;

import '../model/phone_pairing.dart';
import 'backend.dart' show NoWayIn;
import 'server_address.dart';
import 'token_keep.dart';

// The phone's ways to its PC (phone.md, *On your own Wi-Fi*; design page
// 84; A309): the ways in it paired with, tried in order, over an https
// that takes its PC's key alone.

/// The phone's https to its PC (phone.md, *On your own Wi-Fi*, phone-net/p1
/// A): dart:io follows none of Android's network security config, so each
/// HttpClient the app makes, Serverpod's calls and streams included, makes
/// its own connections ([HttpClient.connectionFactory]). At one of [pc]'s
/// ways in, on its port, it takes a certificate by its SHA-256 alone, the
/// PC's key, whatever the platform's roots say of it, and over no proxy;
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

  /// The PC whose key it takes; none before the phone paired on the
  /// Wi-Fi.
  PairedPc? pc;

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

  /// Whether [url] is at one of the PC's ways in.
  bool _pinned(Uri url) => switch (pc) {
    final pc? =>
      url.isScheme('https') &&
          pc.port == url.port &&
          pc.addresses.contains(url.host),
    null => false,
  };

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
    if (_pinned(url)) {
      return SecureSocket.startConnect(
        url.host,
        url.port,
        context: _noRoots,
        onBadCertificate: (certificate) =>
            takes(certificate.der, host: url.host, port: url.port),
      );
    }
    // Every other, as the client would connect with no factory.
    if (proxyHost != null && proxyPort != null) {
      return Socket.startConnect(proxyHost, proxyPort);
    }
    return url.isScheme('https')
        ? SecureSocket.startConnect(url.host, url.port, context: context)
        : Socket.startConnect(url.host, url.port);
  }

  /// Whether it takes the certificate [der] from [host] on [port]: only at
  /// [pc]'s ways in, and only its key.
  bool takes(List<int> der, {required String host, required int port}) {
    final pc = this.pc;
    return pc != null &&
        port == pc.port &&
        pc.addresses.contains(host) &&
        '${sha256.convert(der)}' == pc.key.toLowerCase();
  }
}

/// Where the phone finds its server (A309): at the PC [keep] holds, the
/// first of its ways in that answers ([firstAnswering]), its https taking
/// that PC's key alone ([PinnedHttps]); or, with none kept, as a phone
/// paired before A309, at the address its build names, [built]; with
/// neither, [nowhere].
///
/// Its [server] is where the phone's calls and streams go
/// ([ClientApi.local]), looked for once before they go, as the app starts:
/// each stream lost looks again, as on the desktop, so a phone that left
/// the Wi-Fi reaches its PC on the tailnet with no restart, and one whose
/// look found none says so ([LocalServer.found]). While a look finds none,
/// they go to the PC's first way in, the Wi-Fi's.
final class PhoneWays {
  PhoneWays._(this._keep, this.pins, this.built, this._pc, this._within);

  /// The phone's ways, with the PC [keep] holds, its https made the app's
  /// own ([HttpOverrides.global]): that of the isolate it starts in, as
  /// the push handler's behind the app starts its own. It starts before
  /// the isolate's first WebSocket, which keeps the https that stood then
  /// ([PinnedHttps]), and ends once its first look, which every way in is
  /// asked in at once within [within], has.
  static Future<PhoneWays> start({
    required TokenKeep keep,
    required Uri? built,
    Duration within = findWithin,
  }) async {
    PairedPc? pc;
    try {
      pc = await keep.readPc();
    } catch (_) {
      // A keychain it can't read holds none it may go to.
    }
    final pins = PinnedHttps.here..pc = pc;
    HttpOverrides.global = pins;
    final ways = PhoneWays._(keep, pins, built, pc, within);
    ways.server = await LocalServer.start(
      find: ways._find,
      fallback: pc?.ways.first ?? built ?? nowhere,
    );
    return ways;
  }

  /// Where a phone with no PC kept and no address built in goes: nowhere
  /// its https reaches ([PinnedHttps]), so that each call and stream fails
  /// at once until it pairs.
  static final nowhere = Uri.parse('https://nowhere.invalid/');

  final TokenKeep _keep;

  /// The https the phone talks to its PC over, its isolate's.
  final PinnedHttps pins;

  /// The address the build names, where a phone with no PC kept goes; none
  /// for a build that names none.
  final Uri? built;

  final Duration _within;

  /// Where the phone's calls and streams go.
  late final LocalServer server;

  PairedPc? _pc;

  /// The PC it goes to; none, with none kept.
  PairedPc? get pc => _pc;

  /// [pc], told as a pairing or the machine's info changes it.
  ValueListenable<PairedPc?> get kept => _kept;
  late final ValueNotifier<PairedPc?> _kept = ValueNotifier(_pc);

  /// Where a look finds it: the first of the PC's ways in that answers, or
  /// with none kept, the build's address.
  Future<Uri?> _find() async => switch (_pc) {
    final pc? => firstAnswering(pc.ways, within: _within),
    null => built,
  };

  /// Pairs with [pc] by [claim]: at the first of its ways in that answers,
  /// found and claimed at over an https of their own that takes [pc]'s key
  /// alone ([HttpOverrides.runWithHttpOverrides]), while the phone's calls
  /// and streams go on to the PC before it, over this isolate's, which
  /// takes that one's key alone, the looks for it included. None of its
  /// ways in answering is [NoWayIn]. The way in it claimed at, and what the
  /// claim gave.
  Future<({Uri address, T claimed})> pairingWith<T>(
    PairedPc pc,
    Future<T> Function(Uri address) claim,
  ) => HttpOverrides.runWithHttpOverrides(() async {
    final address =
        await firstAnswering(pc.ways, within: _within) ?? (throw NoWayIn(pc));
    return (address: address, claimed: await claim(address));
  }, PinnedHttps._(pc));

  /// The phone paired with [pc] at [address], the way in [pairingWith]
  /// claimed at, and the keychain kept it: its calls and streams go there
  /// from now on, its https taking [pc]'s key alone
  /// ([LocalServer.foundAt]).
  void paired(PairedPc pc, {required Uri address}) {
    _pc = pc;
    _kept.value = pc;
    pins.pc = pc;
    server.foundAt(address);
  }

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
