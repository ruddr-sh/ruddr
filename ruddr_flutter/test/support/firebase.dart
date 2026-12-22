import 'dart:async';

import 'package:firebase_core_platform_interface/test.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// firebase_messaging 17.0.1's channel to its native side.
const _messaging = MethodChannel('plugins.flutter.io/firebase_messaging');

/// Firebase behind its plug-ins' channels, as a build with its settings
/// starts it: firebase_core's default app made at once, and FCM's native
/// side, which keeps its auto-init as its SDK persists it, starting with
/// [autoInit], gives [token] as the phone's, and takes each call the app
/// makes of it.
final class FakeFirebase {
  FakeFirebase(
    this._messenger, {
    this.autoInit = false,
    this.token = 'fcm-target',
  }) {
    final messenger = _messenger;
    setupFirebaseCoreMocks();
    messenger.setMockMethodCallHandler(_messaging, _handle);
    addTearDown(() => messenger.setMockMethodCallHandler(_messaging, null));
  }

  final TestDefaultBinaryMessenger _messenger;

  /// FCM's auto-init, as its SDK keeps it from one launch to the next.
  bool autoInit;

  /// The phone's push target, as FCM gives it.
  final String token;

  /// Whether FCM answers what the app sets its auto-init to only once the
  /// test completes the ask's [heldAutoInits] completer, as a native side
  /// slow to answer does; each ask is taken as it comes all the same.
  var holdingAutoInit = false;

  /// Each auto-init's ask held, in order.
  final heldAutoInits = <Completer<void>>[];

  /// Each call the app made of FCM's native side, by its method, in
  /// order: auto-init's with what it set it to.
  final calls = <String>[];

  /// Brings a data message of [data] while the app is in front, as FCM's
  /// native side hands it over.
  Future<void> bringInFront(Map<String, String> data) =>
      _messenger.handlePlatformMessage(
        _messaging.name,
        _messaging.codec.encodeMethodCall(
          MethodCall('Messaging#onMessage', {'data': data}),
        ),
        (_) {},
      );

  Future<Object?> _handle(MethodCall call) async {
    switch (call.method) {
      case 'Messaging#setAutoInitEnabled':
        final enabled =
            (call.arguments as Map<Object?, Object?>)['enabled']! as bool;
        calls.add('${call.method} $enabled');
        if (holdingAutoInit) {
          final release = Completer<void>();
          heldAutoInits.add(release);
          await release.future;
        }
        autoInit = enabled;
        return {'isAutoInitEnabled': autoInit};
      case 'Messaging#getToken':
        calls.add(call.method);
        return {'token': token};
      // An iPhone's target comes once APNs gave the phone its own.
      case 'Messaging#getAPNSToken':
        calls.add(call.method);
        return {'token': 'apns-$token'};
      default:
        calls.add(call.method);
        return null;
    }
  }
}
