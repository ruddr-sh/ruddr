import 'dart:async';
import 'dart:math' as math;

import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qr/qr.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/material.dart'
    show CustomPaint, Offset, TextField;
import 'package:ruddr_flutter/src/model/phone_pairing.dart';
import 'package:ruddr_flutter/src/shell/network_marks.dart';
import 'package:ruddr_flutter/src/shell/pair_phone.dart';
import 'package:ruddr_flutter/src/shell/pc_network.dart';

import 'app.dart';
import 'captures.dart' show paintWindow;
import 'descendant.dart';
import 'motion.dart';
import 'sign_in.dart';

// Pair a phone, in the R's menu (phone.md, *On your own Wi-Fi*; design page
// 84, #desk-menu to #desk-paired): its panel, its QR and what it carries.

/// What Windows tells of a PC's interfaces: its Wi-Fi's card and its
/// Ethernet's; a tunnel's, as Tailscale's; a virtual adapter's, as vEthernet;
/// the vEthernet of Hyper-V's external switch over the Ethernet's card, which
/// has the card's mac; and its loopback.
const wifiCard = (hardware: true, type: 71, mac: '02:00:00:00:00:0c');
const ethernetCard = (hardware: true, type: 6, mac: '02:00:00:00:00:05');
const tunnelAdapter = (hardware: false, type: 53, mac: '');
const virtualEthernet = (hardware: false, type: 6, mac: '00:15:5d:00:00:01');
const switchOverEthernet = (hardware: false, type: 6, mac: '02:00:00:00:00:05');
const loopback = (hardware: false, type: 24, mac: '');

/// This PC's network as Windows reads it: its [addresses], each on its
/// interface, what it [tells] of each of those, by their indexes in these
/// tests unless one says so, and the interface it routes through, [routed],
/// none while it routes through none; and the interfaces whose network Windows marks
/// [private], none unless a test says so, the rest Public; each as a test
/// changes it. While [held] is given, a read of the marks answers as they
/// stood as it began, once [held] ends.
class TableNetwork implements PcNetwork, NetworkMarks {
  TableNetwork(
    this.addresses, {
    required this.routed,
    this.tells = const {
      1: loopback,
      7: wifiCard,
      9: tunnelAdapter,
      12: wifiCard,
      20: virtualEthernet,
      41: virtualEthernet,
    },
    Set<int>? private = const {},
  }) : marked = private;

  final List<PcAddress> addresses;
  int? routed;
  final Map<int, WindowsInterface> tells;

  /// The interfaces whose network Windows marks Private; null while Windows
  /// can't say.
  Set<int>? marked;
  Completer<void>? held;

  @override
  PcAddresses read() =>
      windowsAddresses(addresses, routed: routed, interfaces: tells);

  @override
  Future<Set<int>?> private() async {
    final then = marked;
    await held?.future;
    return then;
  }
}

/// A Mac's network as macOS reads it (S573): its [addresses], each on its
/// interface, and the one it calls the internet [from], none while it can't.
class MacTable implements PcNetwork {
  const MacTable(this.addresses, {required this.from});

  final List<NamedAddress> addresses;
  final String? from;

  @override
  PcAddresses read() => macAddresses(addresses, from: from);
}

/// A Linux PC's network as Linux reads it (S573): its [addresses], each on its
/// interface, the one it calls the internet [from], none while it can't, and
/// by their names the interfaces that stand on its own [hardware] and its
/// [tunnels]'.
class LinuxTable implements PcNetwork {
  const LinuxTable(
    this.addresses, {
    required this.from,
    required this.hardware,
    required this.tunnels,
  });

  final List<NamedAddress> addresses;
  final String? from;
  final Set<String> hardware;
  final Set<String> tunnels;

  @override
  PcAddresses read() => linuxAddresses(
    addresses,
    from: from,
    standsOnHardware: hardware.contains,
    isTunnel: tunnels.contains,
  );
}

/// Starts the app on [backend] in a desktop window, telling the time by
/// [clock], as the server does, and reading this PC's [network] as its
/// system does, or none.
Future<void> startPairing(
  WidgetTester tester,
  FakeBackend backend, {
  required Clock clock,
  required PcNetwork? network,
}) async {
  await pumpApp(
    tester,
    backend: backend,
    frame: FakeFrame(),
    clock: clock,
    overrides: [pcNetworkProvider.overrideWithValue(network)],
  );
  await deliver(tester);
}

/// Pair a phone, in the R's menu.
final pairPhoneItem = inAccountMenu(find.text('Pair a phone'));

/// Its panel, risen from the R.
final pairPanel = find.byType(PairPhonePanel);

/// What [finder] finds in Pair a phone's panel.
Finder inPairPanel(Finder finder) =>
    descendant(of: pairPanel, matching: finder);

/// The machine's name, in the panel.
final pairNameField = inPairPanel(find.byType(TextField));

/// What the machine's name reads in the panel.
String nameShown(WidgetTester tester) =>
    tester.widget<TextField>(pairNameField).controller!.text;

/// The QR the panel shows.
final pairingQrCode = find.byType(PairingQrCode);

/// What the QR the panel shows carries, read back through its model, as a
/// phone's scan reads it; none while it carries nothing.
PairingQr? qrShown(WidgetTester tester) =>
    switch (tester.widget<PairingQrCode>(pairingQrCode).payload) {
      final payload? => PairingQr.read(payload),
      null => null,
    };

/// The modules of a QR of [payload], at the error correction a phone's
/// camera reads Pair a phone's at: a row to a string, `#` for a dark one
/// and `.` for a light one.
List<String> qrModules(String payload) {
  final image = QrImage(
    QrCode.fromData(data: payload, errorCorrectLevel: QrErrorCorrectLevel.L),
  );
  return [
    for (var row = 0; row < image.moduleCount; row++)
      [
        for (var column = 0; column < image.moduleCount; column++)
          image.isDark(row, column) ? '#' : '.',
      ].join(),
  ];
}

/// The QR the panel draws, read back from the window's pixels as a camera
/// reads it: the square its dark modules span, where it paints them, cut into
/// [count] modules a side, each read at its centre; a row to a string, as
/// [qrModules] gives them.
Future<List<String>> qrDrawn(WidgetTester tester, {required int count}) async {
  final painted = await paintWindow(tester);
  // What it paints its modules on, inside its white: its line and its
  // corners, which a dark theme draws dark, lie outside.
  final white = tester.getRect(
    find.descendant(
      of: pairingQrCode,
      matching: find.byWidgetPredicate(
        (widget) => widget is CustomPaint && widget.painter != null,
      ),
    ),
  );
  bool dark(Offset point) => painted.at(point).computeLuminance() < .5;
  const step = .25;
  var (left, top, right, bottom) = (
    white.right,
    white.bottom,
    white.left,
    white.top,
  );
  for (var y = white.top; y < white.bottom; y += step) {
    for (var x = white.left; x < white.right; x += step) {
      if (!dark(Offset(x, y))) continue;
      left = math.min(left, x);
      top = math.min(top, y);
      right = math.max(right, x + step);
      bottom = math.max(bottom, y + step);
    }
  }
  final across = (right - left) / count;
  final down = (bottom - top) / count;
  return [
    for (var row = 0; row < count; row++)
      [
        for (var column = 0; column < count; column++)
          dark(Offset(left + (column + .5) * across, top + (row + .5) * down))
              ? '#'
              : '.',
      ].join(),
  ];
}

/// Opens Pair a phone from the R's menu, and lets the menu, then its panel,
/// rise: its wait turns as long as it shows, as a sign-in's mark does in
/// the menu, so neither ever settles.
Future<void> openPairPhone(WidgetTester tester) async {
  await tester.tap(theR);
  await tester.pump();
  await tester.pump(motionLimit);
  await tester.tap(pairPhoneItem);
  await tester.pump();
  await tester.pump(motionLimit);
}

/// Clicks [finder] in the panel, and lets what it moves come to rest.
Future<void> clickInPairPanel(WidgetTester tester, Finder finder) async {
  await tester.tap(inPairPanel(finder));
  await tester.pump();
  await tester.pump(motionLimit);
}
