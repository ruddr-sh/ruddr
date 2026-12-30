import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:mobile_scanner/src/method_channel/mobile_scanner_method_channel.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/pairing.dart';
import 'package:ruddr_flutter/src/model/phone_pairing.dart';
import 'package:ruddr_flutter/src/phone/local_network.dart';
import 'package:ruddr_flutter/src/phone/pair_with_pc.dart';
import 'package:ruddr_flutter/src/phone/qr_scanner.dart';

import 'app.dart';
import 'fixtures.dart';
import 'machine_fixtures.dart';
import 'motion.dart';
import 'phone.dart';

// The phone's Pair with your PC (A315): a camera that reads what the test
// shows it, and the phone that opens on it.

/// A camera that reads what the test shows it ([shows]): its view stands
/// dark, as the capture draws the camera's place.
final class StillScanner implements QrScanner {
  ValueChanged<String>? _onRead;

  @override
  Widget view({
    required ValueChanged<String> onRead,
    required ScanCameraBuilder builder,
  }) {
    _onRead = onRead;
    return builder(
      const ColoredBox(color: ScanScreen.ground),
      ScanCamera.ready,
    );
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

/// A phone that keeps nothing, with the shell page's chats at rest for its
/// Home, on the machine page's PC, whose info names none.
FakeBackend unpairedPhone() =>
    FakeBackend(chats: ChatState.atRest, machine: MachineDrawn.pc)
      ..pairing.value = AppPairing.unpaired
      ..pairedToken = null;

/// Starts the app on a phone of [size], the drawing's unless given, on
/// [backend], its camera [scanner], with any other [overrides], and lets its
/// first lists come.
Future<void> showPairingPhone(
  WidgetTester tester,
  FakeBackend backend, {
  QrScanner? scanner,
  AskedNetwork? network,
  Size size = phoneDrawing,
  List<Override> overrides = const [],
}) async {
  setWindowSize(tester, size);
  await pumpApp(
    tester,
    backend: backend,
    onPhone: true,
    overrides: [
      if (scanner != null) qrScannerProvider.overrideWithValue(scanner),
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

/// The operating system and the scanner plugin's native side, standing
/// behind their channels so the scanner and pairing still run as in the app.
final class PhoneCamera {
  PhoneCamera(
    WidgetTester tester, {
    required bool present,
    required this.allowed,
    required List<bool> permissionAnswers,
    required ScanCamera afterOpening,
    this.startError,
  }) {
    // A widget test uses a new clock and messenger handlers. Give the real
    // channel driver fresh streams and a camera session for that test.
    final previousPlatform = MobileScannerPlatform.instance;
    MobileScannerPlatform.instance = MethodChannelMobileScanner();
    MobileScannerController.resetPlatformSessionOwner();
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(_access, (call) async {
      if (call.method != 'access') throw MissingPluginException(call.method);
      if (!present) return 'missing';
      return allowed ? 'allowed' : 'denied';
    });
    messenger.setMockStreamHandler(
      _states,
      MockStreamHandler.inline(
        onListen: (_, sink) {
          _state = sink;
        },
      ),
    );
    messenger.setMockStreamHandler(
      _barcodes,
      MockStreamHandler.inline(
        onListen: (_, sink) {
          _codes = sink;
        },
      ),
    );
    messenger.setMockStreamHandler(
      _orientation,
      MockStreamHandler.inline(onListen: (_, _) {}),
    );
    messenger.setMockMethodCallHandler(_scanner, (call) async {
      switch (call.method) {
        case 'state':
          return allowed ? 1 : 2;
        case 'request':
          if (dialogues < permissionAnswers.length) {
            allowed = permissionAnswers[dialogues++];
          }
          return allowed;
        case 'start':
          if (!present || !allowed) {
            throw StateError('The camera cannot start without access');
          }
          if (startError case final code?) throw PlatformException(code: code);
          reports(afterOpening);
          return {
            'textureId': 1,
            'size': {'width': 640.0, 'height': 480.0},
            'cameraDirection': 1,
            'handlesCropAndRotation': true,
            'naturalDeviceOrientation': 'PORTRAIT_UP',
            'sensorOrientation': 90,
            'initialDeviceOrientation': 'PORTRAIT_UP',
          };
        case 'stop':
        case 'updateScanWindow':
          return null;
        default:
          throw MissingPluginException(call.method);
      }
    });
    addTearDown(() {
      MobileScannerController.resetPlatformSessionOwner();
      MobileScannerPlatform.instance = previousPlatform;
      messenger.setMockMethodCallHandler(_access, null);
      messenger.setMockMethodCallHandler(_scanner, null);
      messenger.setMockStreamHandler(_states, null);
      messenger.setMockStreamHandler(_barcodes, null);
      messenger.setMockStreamHandler(_orientation, null);
    });
  }

  static const _access = MethodChannel('ruddr/scan_camera');
  static const _states = EventChannel('ruddr/scan_camera_state');
  static const _scanner = MethodChannel(
    'dev.steenbakker.mobile_scanner/scanner/method',
  );
  static const _barcodes = EventChannel(
    'dev.steenbakker.mobile_scanner/scanner/event',
  );
  static const _orientation = EventChannel(
    'dev.steenbakker.mobile_scanner/scanner/deviceOrientation',
  );

  bool allowed;
  String? startError;
  int dialogues = 0;
  late MockStreamHandlerEventSink _state;
  late MockStreamHandlerEventSink _codes;

  void reports(ScanCamera state) => _state.success(state.name);

  void reads(String words) => _codes.success({
    'name': 'barcode',
    'data': [
      {'rawValue': words},
    ],
  });
}
