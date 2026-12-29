import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:xml/xml.dart';

/// Windows as the app's notifications reach it, in place of
/// flutter_local_notifications' Windows side, which registers the app and
/// hears each click, and of the runner's channel
/// (`windows/runner/call_notifications.cpp`): each toast is kept by the ID
/// of the app it's shown under and its tag, and goes only when it's taken
/// down under both.
class FakeWindowsToasts extends FlutterLocalNotificationsPlatform
    implements FlutterLocalNotificationsWindows {
  /// It stays the package's platform until another takes its place: a test
  /// has none of its own to put back.
  FakeWindowsToasts(TestDefaultBinaryMessenger messenger) {
    FlutterLocalNotificationsPlatform.instance = this;
    messenger.setMockMethodCallHandler(_channel, _handle);
    addTearDown(() => messenger.setMockMethodCallHandler(_channel, null));
  }

  static const _channel = MethodChannel('ruddr/notifications');

  /// The ID the app registered itself under, to hear its clicks; none
  /// before it did.
  String? registered;

  /// The toasts that show, in order, each by its app's ID and its tag.
  final showing = <(String app, String tag)>[];

  /// Whether Windows shows the app's toasts, as its settings have it; it
  /// refuses to say of an ID it doesn't know, as null here.
  bool? notifies = true;

  /// The XML of each toast that shows, by its tag.
  final xml = <String, String>{};

  DidReceiveNotificationResponseCallback? _clicked;

  /// You click a toast whose `launch` is [launch].
  void click(String launch) => _clicked!(
    NotificationResponse(
      notificationResponseType:
          NotificationResponseType.selectedNotificationAction,
      payload: launch,
    ),
  );

  @override
  Future<bool> initialize({
    required WindowsInitializationSettings settings,
    DidReceiveNotificationResponseCallback? onDidReceiveNotificationResponse,
  }) async {
    registered = settings.appUserModelId;
    _clicked = onDidReceiveNotificationResponse;
    return true;
  }

  Future<Object?> _handle(MethodCall call) async {
    final given = call.arguments as Map<Object?, Object?>;
    if (call.method == 'notifies') {
      if (notifies == null) throw PlatformException(code: 'windows');
      return notifies;
    }
    final app = given['app']! as String;
    if (call.method == 'showing') {
      return [
        for (final (owner, tag) in showing)
          if (owner == app)
            XmlDocument.parse(xml[tag]!).rootElement.getAttribute('launch') ??
                '',
      ];
    }
    final toast = (app, given['tag']! as String);
    switch (call.method) {
      case 'show':
        if (!showing.contains(toast)) showing.add(toast);
        xml[toast.$2] = given['xml']! as String;
      case 'remove':
        showing.remove(toast);
        xml.remove(toast.$2);
    }
    return null;
  }

  // The app shows each toast through the runner's channel, never through
  // these, whose shapes on Windows are their own.
  @override
  Future<void> show({
    required int id,
    String? title,
    String? body,
    String? payload,
    WindowsNotificationDetails? notificationDetails,
  }) => throw UnimplementedError();

  @override
  Future<void> periodicallyShow({
    required int id,
    String? title,
    String? body,
    required RepeatInterval repeatInterval,
    WindowsNotificationDetails? notificationDetails,
    String? payload,
  }) => throw UnimplementedError();

  @override
  Future<void> zonedSchedule({
    required int id,
    String? title,
    String? body,
    required Object scheduledDate,
    String? payload,
    DateTimeComponents? matchDateTimeComponents,
    WindowsNotificationDetails? notificationDetails,
  }) => throw UnimplementedError();

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
