import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// flutter_local_notifications' channel to its iOS side.
const _channel = MethodChannel('dexterous.com/flutter/local_notifications');

/// An iPhone's notifications behind flutter_local_notifications 22.3.3's
/// channel, as its iOS side keeps them: each shown known by its id, listed
/// with its id, its words and its payload but no tag, which only Android
/// gives back, and cancelled by its id alone. It keeps each permission the
/// app asked iOS for.
class FakeIOSNotifications {
  FakeIOSNotifications(TestDefaultBinaryMessenger messenger) {
    messenger.setMockMethodCallHandler(_channel, _handle);
    addTearDown(() => messenger.setMockMethodCallHandler(_channel, null));
  }

  /// What shows, each by its id.
  final shown = <int, Map<Object?, Object?>>{};

  /// Each permission the app asked iOS for, in turn, by what it asked:
  /// `alert`, `sound`, `badge` and the rest, each whether it was asked.
  final asked = <Map<Object?, Object?>>[];

  Future<Object?> _handle(MethodCall call) async {
    switch (call.method) {
      case 'initialize':
        return true;
      case 'show':
        final shown = call.arguments as Map<Object?, Object?>;
        this.shown[shown['id'] as int] = shown;
      case 'getActiveNotifications':
        return [
          for (final MapEntry(key: id, value: shown) in shown.entries)
            {
              'id': id,
              'title': shown['title'],
              'body': shown['body'],
              'payload': shown['payload'],
            },
        ];
      case 'cancel':
        shown.remove(call.arguments as int);
      case 'requestPermissions':
        asked.add(call.arguments as Map<Object?, Object?>);
        return true;
    }
    return null;
  }
}
