import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_inappwebview_android/flutter_inappwebview_android.dart';
import 'package:flutter_inappwebview_windows/flutter_inappwebview_windows.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/page_web.dart';
import 'package:ruddr_flutter/src/widgets/zoom.dart';

// A page's WebView2 view in a test, as the app makes it on Windows: the
// plugin, as the app forks it, over its channels, which the test answers
// and whose calls it keeps.

/// The plugin's channels for one view, answered as WebView2 would: the
/// view made, Windows at [wheelLines] lines a wheel's notch, and every
/// other call taken. Keeps what the view asked of WebView2 ([calls]) and
/// what it ran in the page ([scripts]).
class WebViewChannels {
  WebViewChannels({required this.wheelLines});

  final int wheelLines;

  /// The view's texture, and so its channels' names.
  static const id = 7;

  final calls = <MethodCall>[];
  final scripts = <MethodCall>[];

  static const _manager = MethodChannel(
    'com.pichillilorenzo/flutter_inappwebview_manager',
  );
  static const _view = MethodChannel(
    'com.pichillilorenzo/custom_platform_view_$id',
  );
  static const _events = EventChannel(
    'com.pichillilorenzo/custom_platform_view_${id}_events',
  );
  static const _page = MethodChannel(
    'com.pichillilorenzo/flutter_inappwebview_$id',
  );

  /// Answers the channels: still as the view goes, after the test.
  void answer(WidgetTester tester) {
    WindowsInAppWebViewPlatform.registerWith();
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(_manager, (call) async {
      return call.method == 'createInAppWebView' ? id : null;
    });
    messenger.setMockMethodCallHandler(_view, (call) async {
      calls.add(call);
      return call.method == 'getWheelScrollLines' ? wheelLines : null;
    });
    messenger.setMockStreamHandler(
      _events,
      MockStreamHandler.inline(onListen: (_, _) {}),
    );
    messenger.setMockMethodCallHandler(_page, (call) async {
      scripts.add(call);
      return null;
    });
  }

  /// The arguments of each call named [method] the view made, in turn.
  List<Object?> argumentsOf(String method) => [
    for (final call in calls)
      if (call.method == method) call.arguments,
  ];

  /// The arguments of each call of `__ruddr.<name>` the view made in the
  /// page, in turn.
  List<Map<String, dynamic>> pageCallsOf(String name) => [
    for (final call in scripts)
      if (call.method == 'callAsyncJavaScript' &&
          '${(call.arguments as Map)['functionBody']}'.contains(
            '__ruddr.$name(',
          ))
        jsonDecode((call.arguments as Map)['arguments'] as String)
            as Map<String, dynamic>,
  ];
}

/// The settings a page's view is made with on Android's web view, as the
/// app makes it on the phone (L56): the plugin, as the app forks it, over
/// Flutter's platform views, whose `create` the test answers and keeps.
class AndroidWebViewCreation {
  /// The settings the view was made with, by their names, as the plugin
  /// sends them to Android.
  final settings = <String, Object?>{};

  /// Answers the platform views' channel, still as the view goes, after the
  /// test.
  void answer(WidgetTester tester) {
    AndroidInAppWebViewPlatform.registerWith();
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform_views,
      (call) async {
        if (call.method != 'create') return null;
        final params =
            const StandardMessageCodec().decodeMessage(
                  ByteData.sublistView(
                    (call.arguments as Map)['params'] as Uint8List,
                  ),
                )
                as Map;
        settings.addAll({
          for (final MapEntry(:key, :value)
              in (params['initialSettings'] as Map).entries)
            '$key': value,
        });
        return null;
      },
    );
  }
}

/// Shows a page's view on the plugin's platform the test answers, WebView2's
/// ([WebViewChannels]) or Android's ([AndroidWebViewCreation]), as the app
/// does, [size] big in the app's points, at the window's top left or [at]
/// from it in the app's points as that changes, under the app's zoom of
/// [zoom], on a screen of a pixel a point, and lets the view take its size.
/// Returns the view's middle, in the window's points.
Future<Offset> showPageView(
  WidgetTester tester, {
  required Size size,
  required double zoom,
  ValueListenable<Offset>? at,
}) async {
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetDevicePixelRatio);
  final web = WebPageWeb(FakeBackend());
  addTearDown(web.dispose);
  final surface = web.surface();
  addTearDown(surface.dispose);
  final view = SizedBox.fromSize(
    size: size,
    child: Builder(builder: surface.build),
  );
  await tester.pumpWidget(
    Zoom(
      factor: zoom,
      child: Align(
        alignment: Alignment.topLeft,
        child: at == null
            ? view
            : ValueListenableBuilder(
                valueListenable: at,
                builder: (context, place, view) => Padding(
                  padding: EdgeInsets.only(left: place.dx, top: place.dy),
                  child: view,
                ),
                child: view,
              ),
      ),
    ),
  );
  for (var i = 0; i < 4; i++) {
    await tester.pump();
  }
  return (Offset(size.width, size.height) / 2 + (at?.value ?? Offset.zero)) *
      zoom;
}
