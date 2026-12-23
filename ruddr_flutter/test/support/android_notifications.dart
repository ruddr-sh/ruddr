import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// flutter_local_notifications' channel to its Android side.
const _channel = MethodChannel('dexterous.com/flutter/local_notifications');

/// Android's notifications behind flutter_local_notifications 22.3.3's
/// channel, as its Android side keeps them: each shown known by its tag and
/// its id, listed with those and its words but no payload, which only iOS
/// and macOS give back, and cancelled by its tag and its id.
class FakeAndroidNotifications {
  FakeAndroidNotifications(TestDefaultBinaryMessenger messenger) {
    messenger.setMockMethodCallHandler(_channel, _handle);
    addTearDown(() => messenger.setMockMethodCallHandler(_channel, null));
  }

  /// What shows, each by its tag and its id.
  final shown = <(String?, int), Map<Object?, Object?>>{};

  /// Whether they fail to start, as a phone's that refuses their setup.
  var failToStart = false;

  Future<Object?> _handle(MethodCall call) async {
    switch (call.method) {
      case 'initialize':
        if (failToStart) {
          throw PlatformException(code: 'error', message: 'Not set up');
        }
        return true;
      case 'show':
        final shown = call.arguments as Map<Object?, Object?>;
        final details = shown['platformSpecifics'] as Map<Object?, Object?>?;
        this.shown[(details?['tag'] as String?, shown['id'] as int)] = shown;
      case 'getActiveNotifications':
        return [
          for (final MapEntry(key: (tag, id), value: shown) in shown.entries)
            {
              'id': id,
              'channelId': 'calls',
              'tag': tag,
              'groupKey': null,
              'title': shown['title'],
              'body': shown['body'],
              'bigText': null,
            },
        ];
      case 'cancel':
        final cancelled = call.arguments as Map<Object?, Object?>;
        shown.remove((cancelled['tag'] as String?, cancelled['id'] as int));
    }
    return null;
  }
}
