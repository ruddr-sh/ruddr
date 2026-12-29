import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/phone_pairing.dart';
import 'package:ruddr_flutter/src/phone/local_network.dart';
import 'package:ruddr_flutter/src/phone/pair_with_pc.dart';

import 'app.dart';
import 'motion.dart';
import 'phone.dart';

// The phone's Pair with your PC (A315): a camera that reads what the test
// shows it, and the phone that opens on it.

/// A camera that reads what the test shows it ([shows]): its view stands
/// dark, as the capture draws the camera's place.
final class StillScanner implements QrScanner {
  ValueChanged<String>? _onRead;

  @override
  Widget view({required ValueChanged<String> onRead}) {
    _onRead = onRead;
    return const ColoredBox(color: ScanScreen.ground);
  }

  /// The camera reads a QR of [words], as it sees one; nothing while Scan
  /// doesn't show.
  void shows(String words) => _onRead?.call(words);
}

/// A phone's ask to reach the Wi-Fi that asks nothing, counting its asks.
final class AskedNetwork implements LocalNetwork {
  var asks = 0;

  @override
  Future<void> ask() async => asks++;
}

/// Studio-PC's QR, as Pair a phone shows it: its Wi-Fi's way in, then its
/// tailnet's, the port, [code] and its key, the fake's, and its server's
/// [endpointId], none unless given.
PairingQr studioQr({String code = 'KTF4QX', String? endpointId}) => PairingQr(
  addresses: const ['192.168.1.23', '100.101.102.103'],
  port: FakeBackend.phonePort,
  code: code,
  key: FakeBackend.phoneKey,
  name: 'Studio-PC',
  endpointId: endpointId,
);

/// Office-PC's QR: another PC, at its Wi-Fi's 192.168.1.40 and its
/// tailnet's 100.64.0.7, on the fake's port and key.
const officeQr = PairingQr(
  addresses: ['192.168.1.40', '100.64.0.7'],
  port: FakeBackend.phonePort,
  code: 'R2D7KP',
  key: FakeBackend.phoneKey,
  name: 'Office-PC',
);

/// Studio-PC as the phone keeps it once paired by [studioQr].
final studioKept = PairedPc.of(studioQr());

/// Starts the app on a phone of [size], the drawing's unless given, on
/// [backend], its camera [scanner], with any other [overrides], and lets its
/// first lists come.
Future<void> showPairingPhone(
  WidgetTester tester,
  FakeBackend backend, {
  required StillScanner scanner,
  AskedNetwork? network,
  Size size = phoneDrawing,
  List<Override> overrides = const [],
}) async {
  setWindowSize(tester, size);
  await pumpApp(
    tester,
    backend: backend,
    overrides: [
      qrScannerProvider.overrideWithValue(scanner),
      localNetworkProvider.overrideWithValue(network ?? AskedNetwork()),
      ...overrides,
    ],
  );
  await deliver(tester);
}

/// Taps [finder] on the phone, then lets its screen slide in or out.
Future<void> tapAndSlide(WidgetTester tester, Finder finder) async {
  await tester.tap(finder);
  await tester.pump();
  await tester.pump(motionLimit);
}

/// Types [text] in Type it's field under [label], rests, and lets what it
/// reads come.
Future<void> typeIn(WidgetTester tester, String label, String text) async {
  await tester.enterText(typedField(label), text);
  await tester.pump(addressRests);
  await deliver(tester);
}

/// Type it's field under [label]: Address or Code.
Finder typedField(String label) => find.descendant(
  of: find.ancestor(of: find.text(label), matching: find.byType(Column)).first,
  matching: find.byType(EditableText),
);
