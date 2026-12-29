import 'dart:async';

import 'package:firebase_core_platform_interface/test.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// firebase_messaging 17.0.1's channel to its native side.
const _messaging = MethodChannel('plugins.flutter.io/firebase_messaging');

/// firebase_app_installations 0.5.1's channel for an installation's
/// delete, Pigeon's.
const _installationsDelete = BasicMessageChannel<Object?>(
  'dev.flutter.pigeon.firebase_app_installations_platform_interface.'
  'FirebaseAppInstallationsHostApi.delete',
  StandardMessageCodec(),
);

/// Firebase behind its plug-ins' channels, as a build with its settings
/// starts it: firebase_core's default app made at once, FCM's native side,
/// which keeps its auto-init as its SDK persists it, starting with
/// [autoInit], gives [token] as the phone's, a new one once the token or
/// the installation it was made for is deleted, and takes each call the
/// app makes of it, and the installation's, which deletes it; both reach
/// Google, while [reachable]. An iPhone's has an APNs token while
/// [apnsToken] holds one.
final class FakeFirebase {
  FakeFirebase(
    this._messenger, {
    this.autoInit = false,
    String token = 'fcm-target',
  }) : _first = token,
       token = token {
    final messenger = _messenger;
    setupFirebaseCoreMocks();
    messenger.setMockMethodCallHandler(_messaging, _handle);
    messenger.setMockDecodedMessageHandler(_installationsDelete, (_) async {
      calls.add('Installations#delete');
      if (!reachable) {
        return <Object?>['unavailable', 'Google can\'t be reached', null];
      }
      _made = false;
      return <Object?>[null];
    });
    addTearDown(() {
      messenger.setMockMethodCallHandler(_messaging, null);
      messenger.setMockDecodedMessageHandler(_installationsDelete, null);
    });
  }

  /// Whether Google answers: with no network, a delete fails.
  var reachable = true;

  final TestDefaultBinaryMessenger _messenger;

  /// FCM's auto-init, as its SDK keeps it from one launch to the next.
  bool autoInit;

  /// The phone's push target, as FCM last gave it, or will give it first.
  String token;

  /// The first [token], which each new one is named after.
  final String _first;

  /// How many tokens it gave since the first.
  var _newTokens = 0;

  /// Whether [token] still stands, neither it nor its installation
  /// deleted.
  var _made = true;

  /// The iPhone's APNs token, which FlutterFire asks for before any call
  /// of a push token's: none as on one that never registered with APNs,
  /// its auto-init off since its launch, until auto-init turned on
  /// registers it, as FlutterFire's iOS side does.
  String? apnsToken = 'apns-token';

  /// Whether FCM answers a push token's delete only once the test
  /// completes [heldDeletes]' completer for it, as one still in flight
  /// while Google answers; each is taken as it comes all the same.
  var holdingDeletes = false;

  /// Each delete of a push token held, in order.
  final heldDeletes = <Completer<void>>[];

  /// Whether FCM answers what the app sets its auto-init to only once the
  /// test completes the ask's [heldAutoInits] completer, as a native side
  /// slow to answer does; each ask is taken as it comes all the same.
  var holdingAutoInit = false;

  /// Each auto-init's ask held, in order.
  final heldAutoInits = <Completer<void>>[];

  /// What an iPhone's settings have of the app's notifications, as
  /// FlutterFire's iOS side reads them, each by its number there; none for a
  /// phone whose settings no test reads.
  Map<String, int>? settings;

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
        if (enabled) apnsToken ??= 'apns-token';
        return {'isAutoInitEnabled': autoInit};
      case 'Messaging#getToken':
        calls.add(call.method);
        if (!_made) {
          token = '$_first-${++_newTokens + 1}';
          _made = true;
        }
        return {'token': token};
      case 'Messaging#getNotificationSettings' when settings != null:
        return settings;
      // An iPhone's target comes once APNs gave the phone its own.
      case 'Messaging#getAPNSToken':
        calls.add(call.method);
        return {'token': apnsToken};
      case 'Messaging#deleteToken':
        calls.add(call.method);
        if (holdingDeletes) {
          final release = Completer<void>();
          heldDeletes.add(release);
          await release.future;
        }
        if (!reachable) {
          throw PlatformException(
            code: 'unavailable',
            message: 'Google can\'t be reached',
          );
        }
        _made = false;
        return null;
      default:
        calls.add(call.method);
        return null;
    }
  }
}
