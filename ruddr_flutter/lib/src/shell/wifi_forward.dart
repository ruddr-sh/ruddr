import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'network_marks.dart';
import 'pc_network.dart';
import 'wifi_firewall.dart';
import 'wifi_relay.dart';
import 'window_place.dart' show keptFileHere, writeWhole;

// Ruddr's Windows app forwards your Wi-Fi to the server, after one Allow
// (A310; phone.md, *On your own Wi-Fi*; phone-net/p2 A).

/// How the forwarding stands: whether Pair a phone's Allow was ever
/// clicked, Windows' firewall as it was last read, none before a read, and
/// whether Windows' own ask is up, the app waiting on its answer.
typedef WifiForwardState = ({
  bool allowed,
  WifiFirewallRead? last,
  bool waiting,
});

/// The forwarding of your Wi-Fi to the server (phone-net/p2 A): from the
/// first Allow on, the app listens on the addresses the pairing QR carries
/// ([waysIn]), following them as they move, and keeps what Windows'
/// firewall does with it, so Pair a phone opens on it at once.
///
/// - **The first time,** nothing listens until Allow ([allow]): it listens
///   then, which brings Windows' own ask, and reads Windows' rules every
///   [askEvery] until they answer.
/// - **In a package,** [packaged], Windows has the app's rule from it, so
///   nothing asks: Pair a phone opening is the Allow ([refresh]; A410).
///   That rule leaves out a network marked Public, where Windows would ask
///   of itself, so it listens on the others' addresses alone ([marks]):
///   nowhere while every network is Public (A444).
/// - **From then on,** it listens as the app starts ([start]) and reads
///   Windows' rules there, and again each time Pair a phone opens
///   ([refresh]).
/// - **The addresses:** read again every [followEvery], and the marks with
///   them, it listens again only when they changed (the coordinator on A310,
///   1).
/// - **Kept** in [kept], whether Allow was clicked and the last read, so
///   the next start opens on them.
final class WifiForward {
  WifiForward({
    required this.network,
    required this.firewall,
    required this.relay,
    this.kept,
    this.marks,
    this.followEvery = const Duration(seconds: 30),
    this.askEvery = const Duration(seconds: 2),
  });

  final PcNetwork network;
  final WifiFirewall firewall;
  final WifiListen relay;

  /// Where it keeps how it stands; nowhere without one.
  final WifiKept? kept;

  /// How Windows marks this PC's networks, for an app that runs from a
  /// package of Windows' own; null for one that doesn't.
  final NetworkMarks? marks;

  /// Whether the app runs from a package of Windows' own, which holds the
  /// firewall's rule for it (`windows/package/AppxManifest.xml`): neither
  /// Ruddr nor Windows asks then.
  bool get packaged => marks != null;

  final Duration followEvery;
  final Duration askEvery;

  /// How it stands now, which Pair a phone's panel shows.
  ValueListenable<WifiForwardState> get state => _state;
  final _state = ValueNotifier<WifiForwardState>((
    allowed: false,
    last: null,
    waiting: false,
  ));

  Timer? _following;
  Timer? _asking;

  /// The read of Windows' rules going on, which another waits on.
  Future<void>? _reading;
  bool _closed = false;

  /// As the app starts: what it kept, then, once Allow was clicked, it
  /// listens and reads Windows' rules.
  Future<void> start() async {
    final kept = await this.kept?.read();
    _state.value = (
      allowed: kept?.allowed ?? false,
      last: kept?.last,
      waiting: false,
    );
    if (!_state.value.allowed) return;
    await _listen();
    _follow();
    await _read();
  }

  /// Pair a phone opened: once Allow was clicked, it listens where the
  /// addresses are now, and reads Windows' rules afresh. In a package its
  /// first opening is that click.
  Future<void> refresh() async {
    if (!_state.value.allowed) {
      if (!packaged) return;
      _set(allowed: true, last: _state.value.last, waiting: false);
    }
    await _listen();
    _follow();
    await _read();
  }

  /// Those of [ways], the PC's ways in, that it listens on: a code that
  /// carries another leads nowhere (A634).
  List<String> listensOn(List<String> ways) {
    final listening = relay.listening;
    return [
      for (final way in ways)
        if (listening.contains(InternetAddress(way))) way,
    ];
  }

  /// Pair a phone found the PC at an address it doesn't listen on yet (A634):
  /// once Allow was clicked, it listens where the addresses are now, not at
  /// its next look, which this ends on.
  Future<void> listenNow() async {
    if (_state.value.allowed) await _listen();
  }

  /// Allow, and Try again once Windows' rules went: it listens anew, which
  /// brings Windows' own ask where none of its rules holds for the app, and
  /// reads its rules until they answer. A second Allow while Windows asks
  /// does nothing.
  Future<void> allow() async {
    if (_state.value.waiting) return;
    _set(allowed: true, last: _state.value.last, waiting: true);
    await relay.close();
    await _listen();
    _follow();
    await _read();
  }

  /// Try again, once Windows said no: Windows' rules read afresh, then,
  /// where they went, Windows asked again ([allow]), but in a package,
  /// where nothing asks: there it listens first on a network marked Private
  /// since, for the code to be one a phone can scan. A read going on as it's
  /// clicked may have read the rules before the owner changed them, so it
  /// ends first, and one begins after the click.
  Future<void> tryAgain() async {
    if (packaged) await _listen();
    await _reading;
    await _read();
    if (!packaged && _state.value.last?.let == WifiLet.unasked) await allow();
  }

  /// Stops listening and following.
  Future<void> close() async {
    _closed = true;
    _following?.cancel();
    _asking?.cancel();
    await relay.close();
  }

  /// Listens on the addresses the QR carries now, unless it listens on
  /// each of them already: again on one it couldn't listen on last time,
  /// as when another program held its port there, as the app before a
  /// Reopen does until it ends. In a package, on those whose network is
  /// marked Private alone; while Windows can't say which are, it goes on as
  /// it listens. One at a time, so that marks read late never undo what
  /// newer ones said.
  Future<void> _listen() => _turn = _turn.then((_) => _listenOnce());

  /// Its listens, one after another.
  Future<void> _turn = Future.value();

  Future<void> _listenOnce() async {
    final private = await marks?.private();
    if (_closed || (packaged && private == null)) return;
    final read = network.read();
    final ways = waysIn((
      routed: read.routed,
      addresses: [
        for (final each in read.addresses)
          if (private?.contains(each.interface) ?? true) each,
      ],
    ));
    final now = {for (final way in ways) InternetAddress(way)};
    if (setEquals(now, relay.listening)) return;
    await relay.listenOn(now);
  }

  void _follow() {
    if (_closed) return;
    _following ??= Timer.periodic(followEvery, (_) => unawaited(_listen()));
  }

  /// Reads Windows' rules for the network the PC routes through, and keeps
  /// them; while Windows asks, again every [askEvery] until they answer,
  /// with no network routed meanwhile too. One read at a time: asked for
  /// while one goes on, it waits on that one. A read that fails keeps the
  /// last.
  Future<void> _read() =>
      _reading ??= _readOnce().whenComplete(() => _reading = null);

  Future<void> _readOnce() async {
    if (_closed) return;
    if (network.read().routed case final routed?) {
      try {
        final read = await firewall.read(routed);
        if (_closed) return;
        final waiting = _state.value.waiting && read.let == WifiLet.unasked;
        _set(allowed: _state.value.allowed, last: read, waiting: waiting);
      } on WifiFirewallFailed {
        // The last read stands.
      }
    }
    if (_state.value.waiting && !_closed) {
      _asking?.cancel();
      _asking = Timer(askEvery, () => unawaited(_read()));
    }
  }

  void _set({
    required bool allowed,
    required WifiFirewallRead? last,
    required bool waiting,
  }) {
    final state = (allowed: allowed, last: last, waiting: waiting);
    _state.value = state;
    if (kept case final kept?) {
      _writing = _writing.then((_) => kept.write(state));
    }
  }

  /// Its writes, one after another.
  Future<void> _writing = Future.value();
}

/// Where the forwarding keeps how it stands between the app's starts:
/// [WifiKeptFile] on Windows; a test's own.
abstract interface class WifiKept {
  /// What it kept: whether Allow was clicked and the last read; none for
  /// nothing kept, or what it can't read.
  Future<({bool allowed, WifiFirewallRead? last})?> read();

  /// Keeps [state].
  Future<void> write(WifiForwardState state);
}

/// How the forwarding stands, kept in [file], as JSON.
final class WifiKeptFile implements WifiKept {
  WifiKeptFile(this.file);

  final File file;

  /// Its file on this PC: `ruddr\wifi.json` in Windows' local app data
  /// ([keptFileHere]); none without it.
  static WifiKeptFile? here() => switch (keptFileHere('wifi.json')) {
    final file? => WifiKeptFile(file),
    null => null,
  };

  @override
  Future<({bool allowed, WifiFirewallRead? last})?> read() async {
    if (!await file.exists()) return null;
    try {
      final kept = jsonDecode(await file.readAsString());
      if (kept case {'allowed': final bool allowed}) {
        final last = switch (kept) {
          {'let': final String let, 'public': final bool public} => (
            let: WifiLet.values.byName(let),
            public: public,
          ),
          _ => null,
        };
        return (allowed: allowed, last: last);
      }
    } on FormatException {
      // Kept by no version that reads it as this one does.
    } on ArgumentError {
      // A let this version doesn't name.
    }
    return null;
  }

  @override
  Future<void> write(WifiForwardState state) => writeWhole(
    file,
    jsonEncode({
      'allowed': state.allowed,
      if (state.last case final last?) ...{
        'let': last.let.name,
        'public': last.public,
      },
    }),
  );
}

/// The forwarding of your Wi-Fi, which `main` sets on Windows alone, where
/// the server runs in WSL behind it: none elsewhere, where Pair a phone
/// shows its code at once.
final wifiForwardProvider = Provider<WifiForward?>((ref) => null);
