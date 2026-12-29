import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// flutter_local_notifications' channel to its iOS side.
const _channel = MethodChannel('dexterous.com/flutter/local_notifications');

/// The runner's own take-down of a call's notification (S551;
/// ios/Runner/ShownNotifications.swift).
const _runner = MethodChannel('ruddr/notifications');

/// An iPhone's notifications as iOS keeps them, behind
/// flutter_local_notifications 22.3.3's channel and the runner's own: each
/// shown under its request's identifier, with the id and the payload the
/// app keeps it by among its keys. One the app posts takes its id as its
/// identifier; one Ruddr's Notification Service Extension shows from a
/// push (S551) takes the identifier APNs gave it, its id and its payload
/// among its keys as the extension writes them ([showFromPush]). The plugin
/// lists each with its id, its words and its payload but no tag, which
/// only Android gives back, and cancels by identifier, the id as text; the
/// runner takes down each shown under an id. It keeps each permission the
/// app asked iOS for.
class FakeIOSNotifications {
  FakeIOSNotifications(TestDefaultBinaryMessenger messenger, {this.startedBy}) {
    messenger
      ..setMockMethodCallHandler(_channel, _handle)
      ..setMockMethodCallHandler(_runner, _takeDown);
    addTearDown(
      () => messenger
        ..setMockMethodCallHandler(_channel, null)
        ..setMockMethodCallHandler(_runner, null),
    );
  }

  /// What the notification you tapped to start the app keeps, as the runner
  /// has it from the scene that connected; none for any other start.
  final String? startedBy;

  /// What shows, each by its request's identifier: its id, its words and
  /// its payload.
  final shown = <String, Map<Object?, Object?>>{};

  /// How each the app posted itself is to come, in order, as its details
  /// tell iOS.
  final posted = <Map<Object?, Object?>>[];

  /// Each permission the app asked iOS for, in turn, by what it asked:
  /// `alert`, `sound`, `badge` and the rest, each whether it was asked.
  final asked = <Map<Object?, Object?>>[];

  /// Shows what the extension shows of a push, under APNs' [identifier]:
  /// its [title] and [body], and the [id] and the [payload] it keeps.
  void showFromPush(
    String identifier, {
    required int id,
    required String title,
    required String body,
    required String payload,
  }) => shown[identifier] = {
    'id': id,
    'title': title,
    'body': body,
    'payload': payload,
  };

  Future<Object?> _handle(MethodCall call) async {
    switch (call.method) {
      case 'initialize':
        return true;
      case 'show':
        final posted = call.arguments as Map<Object?, Object?>;
        shown['${posted['id']}'] = {
          'id': posted['id'],
          'title': posted['title'],
          'body': posted['body'],
          'payload': posted['payload'],
        };
        if (posted['platformSpecifics'] case final Map<Object?, Object?> how) {
          this.posted.add(how);
        }
      case 'getActiveNotifications':
        return [
          for (final each in shown.values) {...each},
        ];
      case 'cancel':
        shown.remove('${call.arguments as int}');
      case 'requestPermissions':
        asked.add(call.arguments as Map<Object?, Object?>);
        return true;
    }
    return null;
  }

  Future<Object?> _takeDown(MethodCall call) async {
    if (call.method == 'startedBy') return startedBy;
    if (call.method != 'remove') throw MissingPluginException();
    shown.removeWhere((_, each) => each['id'] == call.arguments);
    return null;
  }
}
