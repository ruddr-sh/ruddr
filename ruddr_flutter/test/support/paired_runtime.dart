import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;
import 'dart:ui' show IsolateNameServer;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' show ObjectKey;
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/app.dart';
import 'package:ruddr_flutter/src/backend/device_pictures.dart';
import 'package:ruddr_flutter/src/backend/phone_copy.dart';
import 'package:ruddr_flutter/src/backend/phone_ways.dart' show PhoneMove;
import 'package:ruddr_flutter/src/backend/token_keep.dart';
import 'package:ruddr_flutter/src/demo/demo_backend.dart';
import 'package:ruddr_flutter/src/model/phone_pairing.dart';
import 'package:ruddr_flutter/src/phone/local_network.dart';
import 'package:ruddr_flutter/src/phone/qr_scanner.dart';
import 'package:ruddr_flutter/src/phone/phone_runtime.dart';
import 'package:ruddr_flutter/src/phone/push.dart';
import 'package:ruddr_flutter/src/shell/in_turn.dart' show turnsProvider;
import 'package:ruddr_flutter/src/shell/time.dart';
import 'package:ruddr_flutter/src/shell/window_frame.dart';
import 'package:ruddr_flutter/src/theme/form_factor.dart';

import 'android_notifications.dart';
import 'anywhere_ways.dart';
import 'app.dart' show deliver, drawingClock;
import 'fake_api.dart';
import 'firebase.dart';
import 'ios_notifications.dart';
import 'pair_with_pc.dart';
import 'pc_tls.dart';
import 'phone.dart';

/// What the phone's paired runtime reaches outside it (A382's map, §4;
/// A387), each stood in for: FCM behind its channels, the PC's ways in on
/// the loopback, which count each look at them and close it at once, as a
/// PC whose server doesn't answer, Anywhere, and the server's API, which
/// holds the pairing's watch. Its ways in close as the test ends.
final class Outside {
  Outside._(this.firebase, this._waysIn, this.anywhere, this.api);

  /// It, its FCM behind [messenger]'s channels, and Anywhere's each dial
  /// waiting for [dialsAnswer], when given, before it reaches the PC, its
  /// streams reaching the server on the loopback's [anywhereReaches], one
  /// answering as the PC's; else the ways in, which don't answer.
  static Future<Outside> stand(
    TestDefaultBinaryMessenger messenger, {
    Future<void>? dialsAnswer,
    int? anywhereReaches,
  }) async {
    final waysIn = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(waysIn.close);
    final outside = Outside._(
      FakeFirebase(messenger),
      waysIn,
      StandInAnywhere(
        behind: anywhereReaches ?? waysIn.port,
        answering: dialsAnswer,
      ),
      FakeApi(),
    );
    waysIn.listen((look) {
      outside.looks++;
      look.destroy();
    });
    return outside;
  }

  /// FCM.
  final FakeFirebase firebase;

  final ServerSocket _waysIn;

  /// Anywhere.
  final StandInAnywhere anywhere;

  /// The server's API, at whichever way in the phone finds.
  final FakeApi api;

  /// Tells each time the phone may be nearer its PC, as its network
  /// changes.
  final moves = StreamController<PhoneMove>.broadcast();

  /// Each look at the PC's ways in.
  var looks = 0;

  /// Studio-PC's QR, its way in these, with [code], and its server's
  /// [endpointId] and Anywhere's [ticket], none unless given.
  PairingQr studioQr({
    String code = 'KTF4QX',
    String? endpointId,
    String? ticket,
  }) => PairingQr(
    addresses: const ['127.0.0.1'],
    port: _waysIn.port,
    code: code,
    key: testPcKey,
    name: 'Studio-PC',
    endpointId: endpointId,
    ticket: ticket,
  );

  /// Studio-PC, as the phone keeps it once paired.
  PairedPc get studio => PairedPc.of(studioQr());

  /// What the paired runtime is made with, here.
  PairedStarts get starts => (
    push: FirebasePushStarts.new,
    anywhere: (_) => anywhere,
    api: (_) => api,
    moves: () => moves.stream,
  );

  /// What reached outside the phone, by what it reached: each call to FCM,
  /// each look at the PC's ways in, each PC Anywhere dialled, and each
  /// opening of the pairing's watch.
  Map<String, Object> get reached => {
    'fcm': [...firebase.calls],
    'looks': looks,
    'dials': [...anywhere.reached],
    'watches': api.pairingWatches.length,
  };

  /// Forgets what reached outside so far: a later launch's test reads
  /// what that launch alone reached.
  void forget() {
    firebase.calls.clear();
    looks = 0;
    anywhere.reached.clear();
    api.pairingWatches.clear();
  }

  /// Nothing reached outside the phone, as [reached] says it.
  static const nothing = <String, Object>{
    'fcm': <String>[],
    'looks': 0,
    'dials': <PairedPc>[],
    'watches': 0,
  };
}

/// The phone as [platform]'s, its notifications behind [messenger]'s
/// channel, as its push posts them, until the test ends.
void standPhone(TargetPlatform platform, TestDefaultBinaryMessenger messenger) {
  debugDefaultTargetPlatformOverride = platform;
  addTearDown(() => debugDefaultTargetPlatformOverride = null);
  standNotifications(platform, messenger);
}

/// [platform]'s notifications behind [messenger]'s channel, as its push
/// posts them: a widget test's, whose variant makes the phone
/// [platform]'s, as flutter_test checks it's put back before its tree goes.
void standNotifications(
  TargetPlatform platform,
  TestDefaultBinaryMessenger messenger,
) {
  switch (platform) {
    case TargetPlatform.iOS:
      IOSFlutterLocalNotificationsPlugin.registerWith();
      FakeIOSNotifications(messenger);
    default:
      AndroidFlutterLocalNotificationsPlugin.registerWith();
      FakeAndroidNotifications(messenger);
  }
}

/// The phone's roots as the app launches them on [platform]'s phone,
/// Android's unless given, its keychain [keep], its build naming no server,
/// its paired runtimes made with [starts], each root starting from what
/// [kept] reads, nothing unless given, on your chats in [copy] and what it
/// has of their [pictures], none unless given, and its demo on the
/// drawing's clock, its world made [demoAt], the page's evening unless
/// given: the https its ways stand put back, and the runtime its root then
/// holds ended, or its demo, as the test ends.
Future<PhoneRuntimes> launchRoots(
  TokenKeep keep,
  PairedStarts starts, {
  TargetPlatform platform = TargetPlatform.android,
  Future<List<Override>> Function()? kept,
  PhoneCopy? copy,
  DevicePictures? pictures,
  DateTime? demoAt,
}) async {
  final https = HttpOverrides.current;
  addTearDown(() => HttpOverrides.global = https);
  final runtimes = await PhoneRuntimes.launch(
    keep: keep,
    built: null,
    platform: platform,
    starts: starts,
    kept: kept,
    copy: copy,
    pictures: pictures,
    unpaired: () => copy?.forget(),
    demo: () => DemoBackend(clock: drawingClock(demoAt)),
  );
  addTearDown(() async {
    // The demo that shows ends, and the name its root gave the handler
    // behind the app goes with it.
    runtimes.root.demo?.end();
    IsolateNameServer.removePortNameMapping(DemoShows.portName);
    await runtimes.root.runtime?.end();
  });
  return runtimes;
}

/// What a paired runtime is made with in a widget test, which reaches no
/// socket: FCM's push, behind the channels a [FakeFirebase] answers,
/// Anywhere stood in for, and [api].
PairedStarts startsOn(FakeApi api) => (
  push: FirebasePushStarts.new,
  anywhere: (_) => StandInAnywhere(behind: 1),
  api: (_) => api,
  moves: () => const Stream.empty(),
);

/// Starts the phone's app over [runtimes]' roots, at the drawing's size,
/// its camera [scanner], its ask of the Wi-Fi [network], one asking
/// nothing unless given, and draws its first frame alone.
Future<void> showFirstFrame(
  WidgetTester tester,
  PhoneRuntimes runtimes, {
  required StillScanner scanner,
  LocalNetwork? network,
  List<Override> overrides = const [],
}) async {
  setPhoneDrawingSize(tester);
  final binding = tester.binding;
  binding.attachRootWidget(
    binding.wrapWithDefaultView(
      PhoneRoots(
        runtimes: runtimes,
        overrides: [
          windowFrameProvider.overrideWithValue(null),
          turnsProvider.overrideWithValue(null),
          clockProvider.overrideWithValue(drawingClock()),
          onPhoneProvider.overrideWithValue(true),
          qrScannerProvider.overrideWithValue(scanner),
          localNetworkProvider.overrideWithValue(network ?? AskedNetwork()),
          ...overrides,
        ],
        child: const RuddrApp(),
      ),
    ),
  );
  // As a phone does, which builds the app before its first frame: a test's
  // binding, which holds a root already, would build it within that frame.
  binding.buildOwner!.buildScope(binding.rootElement!);
  await tester.pump();
}

/// [showFirstFrame], and lets its first lists come.
Future<void> showRoots(
  WidgetTester tester,
  PhoneRuntimes runtimes, {
  required StillScanner scanner,
  LocalNetwork? network,
  List<Override> overrides = const [],
}) async {
  await showFirstFrame(
    tester,
    runtimes,
    scanner: scanner,
    network: network,
    overrides: overrides,
  );
  await deliver(tester);
}

/// What the phone's screen shows, as its last frame drew it.
Future<ui.Image> screenNow(WidgetTester tester) async => (await tester.runAsync(
  () => captureImage(find.byType(PhoneRoots).evaluate().single),
))!;

/// Does [action], then pumps one frame after another, a screen's frame
/// apart, until [runtimes] shows another root and that root has drawn its
/// first frame, and gives back the last frame the root before it drew. One
/// that shows none within ten seconds throws.
Future<ui.Image> lastFrameBeforeTheSwap(
  WidgetTester tester,
  PhoneRuntimes runtimes,
  Future<void> Function() action,
) async {
  const frame = Duration(milliseconds: 16);
  const loop = Duration(seconds: 10);
  final before = runtimes.root;
  bool drawsAnother() =>
      !identical(runtimes.root, before) &&
      find.byKey(ObjectKey(runtimes.root)).evaluate().isNotEmpty;
  var last = await screenNow(tester);
  await action();
  for (var passed = Duration.zero; ; passed += frame) {
    if (!identical(runtimes.root, before)) {
      // Shown since the last frame: its first is the next.
      await tester.pump();
      return last;
    }
    if (passed >= loop) throw StateError('No root took its place in $loop');
    await tester.pump(frame);
    if (drawsAnother()) return last;
    last = await screenNow(tester);
  }
}
