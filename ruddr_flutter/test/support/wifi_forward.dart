import 'dart:async';
import 'dart:io';

import 'package:clock/clock.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/app.dart' show RuddrApp;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/pc_network.dart';
import 'package:ruddr_flutter/src/shell/wifi_firewall.dart';
import 'package:ruddr_flutter/src/shell/wifi_forward.dart';
import 'package:ruddr_flutter/src/shell/wifi_relay.dart';

import 'app.dart';
import 'pair_phone.dart';

// Ruddr's Windows app forwards your Wi-Fi to the server, after one Allow
// (A310; design page 84, #desk-allow and #desk-blocked): Windows' firewall,
// the relay and what the forwarding kept, each as a test has them.

/// Windows' firewall as a test has it answer: [now], what its rules do
/// with the app; each read answers as they stood as it began, and waits on
/// [held] while it's given, as a read still running does.
class AnsweringFirewall implements WifiFirewall {
  AnsweringFirewall(this.now);

  WifiFirewallRead now;
  Completer<void>? held;

  @override
  Future<WifiFirewallRead> read(int index) async {
    final then = now;
    await held?.future;
    return then;
  }
}

/// The relay as a test has it: the addresses it was told to listen on,
/// each time, joined, and how many times it was closed. It listens on each
/// it's told to but those in [held], where another program holds its port,
/// as the app before a Reopen does until it ends; and, while [answers] is
/// given, on none of those it's told to meanwhile until that ends.
class ListenLog implements WifiListen {
  ListenLog({Set<String>? held}) : held = held ?? {};

  final Set<String> held;
  Completer<void>? answers;
  final told = <String>[];
  var closes = 0;

  @override
  Set<InternetAddress> listening = {};

  @override
  Future<void> listenOn(Iterable<InternetAddress> addresses) async {
    told.add([for (final address in addresses) address.address].join(', '));
    await answers?.future;
    listening = {
      for (final address in addresses)
        if (!held.contains(address.address)) address,
    };
  }

  @override
  Future<void> close() async {
    closes++;
    listening = {};
  }
}

/// What the forwarding kept, as a test has it: [kept] as the app starts,
/// and each state it kept since, in [written].
class KeptHere implements WifiKept {
  KeptHere([this.kept]);

  final ({bool allowed, WifiFirewallRead? last})? kept;
  final written = <WifiForwardState>[];

  @override
  Future<({bool allowed, WifiFirewallRead? last})?> read() async => kept;

  @override
  Future<void> write(WifiForwardState state) async => written.add(state);
}

/// Windows with no rule for the app, on a Wi-Fi marked Private.
const unasked = (let: WifiLet.unasked, public: false);

/// Windows' rules letting the app answer, on a Wi-Fi marked Private.
const allowedThere = (let: WifiLet.allowed, public: false);

/// Windows' rules blocking the app, on a Wi-Fi marked Private.
const blockedThere = (let: WifiLet.blocked, public: false);

/// Windows' rules blocking the app, on a Wi-Fi marked Public.
const blockedOnPublic = (let: WifiLet.blocked, public: true);

/// Starts the app on [backend] in a desktop window, at [clock], reading
/// this PC's [network] and forwarding its Wi-Fi as the Windows app does,
/// through [firewall], [relay] and [kept], from the app's start: the one
/// from its package when [packaged].
Future<void> startForwarding(
  WidgetTester tester,
  FakeBackend backend, {
  required Clock clock,
  required TableNetwork network,
  required WifiFirewall firewall,
  required WifiListen relay,
  required WifiKept kept,
  required bool packaged,
}) async {
  await pumpApp(
    tester,
    backend: backend,
    frame: FakeFrame(),
    clock: clock,
    overrides: [
      pcNetworkProvider.overrideWithValue(network),
      wifiForwardProvider.overrideWith((ref) {
        final forward = WifiForward(
          network: network,
          firewall: firewall,
          relay: relay,
          kept: kept,
          marks: packaged ? network : null,
        );
        ref.onDispose(() => unawaited(forward.close()));
        unawaited(forward.start());
        return forward;
      }),
    ],
  );
  // As the app starts on Windows, the forwarding does.
  ProviderScope.containerOf(
    tester.element(find.byType(RuddrApp)),
  ).read(wifiForwardProvider);
  await deliver(tester);
}

/// Ruddr's ask before Windows', in Pair a phone's panel.
final wifiAsk = inPairPanel(find.text('Let your phone reach Ruddr'));

/// Windows' no, in Pair a phone's panel.
final wifiBlocked = inPairPanel(
  find.text('Windows blocked Ruddr on your Wi-Fi'),
);

/// The blocked steps' line for a Wi-Fi marked Public.
final publicLine = inPairPanel(
  find.textContaining('Your Wi-Fi is marked Public', findRichText: true),
);
