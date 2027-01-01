import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_inappwebview_android/flutter_inappwebview_android.dart';
import 'package:flutter_inappwebview_ios/flutter_inappwebview_ios.dart';
import 'package:flutter_inappwebview_linux/flutter_inappwebview_linux.dart';
import 'package:flutter_inappwebview_macos/flutter_inappwebview_macos.dart';
import 'package:flutter_inappwebview_platform_interface/flutter_inappwebview_platform_interface.dart'
    show NavigationActionPolicy, UserScriptInjectionTime;
import 'package:flutter_inappwebview_windows/flutter_inappwebview_windows.dart';
import 'package:flutter_inappwebview_windows/src/in_app_webview/custom_platform_view.dart'
    show CustomPlatformView;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/page_life.dart';
import 'package:ruddr_flutter/src/shell/page_web.dart';
import 'package:ruddr_flutter/src/widgets/zoom.dart';

// A page's WebView2 view in a test, as the app makes it on Windows: the
// plugin, as the app forks it, over its channels, which the test answers
// and whose calls it keeps.

/// The plugin's channels for one view, answered as WebView2 would: the
/// view made, and its environment ([environments]), Windows at
/// [wheelLines] lines a wheel's notch, what the view runs in the page by
/// [page] (nothing, when none is given), and every other call taken. Keeps
/// what the view was made with ([made]), what it asked of WebView2
/// ([calls]) and what it ran in the page ([scripts]). WebView2 refuses the
/// first [refusals] environments it's asked for, as it does while another
/// run holds their folder with other settings (S415), and the first
/// [viewRefusals] views. Each view stands once [making] ends, at once unless given,
/// and the app lets go of some by the ids that keep them ([letGo]).
class WebViewChannels {
  WebViewChannels({
    required this.wheelLines,
    this.page,
    this.refusals = 0,
    this.viewRefusals = 0,
    this.making,
  });

  final FutureOr<int> wheelLines;

  final int refusals;
  final int viewRefusals;
  final Future<void> Function()? making;

  /// The page's answer to what the view runs in it: the result as the
  /// plugin passes it back, `{"value": …, "error": …}` in JSON.
  final Future<String?> Function(MethodCall call)? page;

  /// The view's texture, and so its channels' names.
  static const id = 7;

  final made = <Map<Object?, Object?>>[];
  final letGo = <Object?>[];

  /// The ids that keep the views that stand: made, and not let go since.
  List<Object?> get standing => [
    for (final view in made)
      if (!letGo.contains(view['keepAliveId'])) view['keepAliveId'],
  ];
  final calls = <MethodCall>[];
  final scripts = <MethodCall>[];

  /// Each environment WebView2 was asked to make, in turn: what it was made
  /// with, its `id` among it, whether the window had laid out its first
  /// frame by then, and whether WebView2 refused it.
  final environments =
      <({Map<Object?, Object?> made, bool drawn, bool refused})>[];

  static const _manager = MethodChannel(
    'com.pichillilorenzo/flutter_inappwebview_manager',
  );
  static const _environment = MethodChannel(
    'com.pichillilorenzo/flutter_webview_environment',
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

  /// Sets the plugin's platform.
  void register() => WindowsInAppWebViewPlatform.registerWith();

  /// What the plugin hands the app of a call the page made, with
  /// [arguments], in JSON.
  Map<String, Object?> handed(String arguments) => {'args': arguments};

  /// Answers the channels: still as the view goes, after the test.
  void answer(WidgetTester tester) {
    register();
    final messenger = tester.binding.defaultBinaryMessenger;
    Future<String?> inPage(MethodCall call) async {
      scripts.add(call);
      return page?.call(call);
    }

    messenger.setMockMethodCallHandler(_manager, (call) async {
      if (call.method == 'disposeKeepAlive') {
        letGo.add((call.arguments as Map<Object?, Object?>)['keepAliveId']);
      }
      if (call.method != 'createInAppWebView') return null;
      final made = call.arguments as Map<Object?, Object?>;
      this.made.add(made);
      if (this.made.length <= viewRefusals) {
        // As the plugin tells it.
        throw PlatformException(
          code: '0',
          message: 'Cannot create the InAppWebView instance!',
        );
      }
      // A view kept alive between its builds speaks on a channel named for
      // its keeping, as the plugin names it (L105).
      if (made['keepAliveId'] case final String kept) {
        final channel = MethodChannel(
          'com.pichillilorenzo/flutter_inappwebview_$kept',
        );
        messenger.setMockMethodCallHandler(channel, inPage);
        addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
      }
      await making?.call();
      return id;
    });
    messenger.setMockMethodCallHandler(_environment, (call) async {
      if (call.method != 'create') return null;
      final refused = environments.length < refusals;
      environments.add((
        made: call.arguments as Map<Object?, Object?>,
        drawn: tester.binding.renderViews.first.child?.hasSize ?? false,
        refused: refused,
      ));
      if (refused) {
        // As the plugin tells WebView2's refusal.
        throw PlatformException(
          code: '0',
          message:
              'Cannot create WebViewEnvironment: the group or resource '
              'is not in the correct state to perform the requested operation.',
        );
      }
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(_environment, null));
    messenger.setMockMethodCallHandler(_view, (call) async {
      calls.add(call);
      return call.method == 'getWheelScrollLines' ? wheelLines : null;
    });
    messenger.setMockStreamHandler(
      _events,
      MockStreamHandler.inline(
        onListen: (_, sink) {
          _told = sink;
        },
        onCancel: (_) => _told = null,
      ),
    );
    messenger.setMockMethodCallHandler(_page, inPage);
  }

  /// What the view's host tells the app on the view's events.
  MockStreamHandlerEventSink? _told;

  /// Whether the app hears the view's events.
  bool get hears => _told != null;

  /// Has the view's host tell the app [event] on the view's events, as the
  /// plugin tells a frame landing, `{'type': 'frame'}`, or Ctrl+Enter read
  /// from WebView2's own key event, `{'type': 'sendKey'}` (L355).
  void hostTells(Map<String, Object?> event) => _told!.success(event);

  /// Has the view made last tell the app [call], as WebView2 tells it, on
  /// its own: a load's failure, as [answeredCall] or [unreachedCall]. A
  /// view kept alive speaks on its keeping's channel.
  Future<void> tells(WidgetTester tester, MethodCall call) =>
      tester.binding.defaultBinaryMessenger.handlePlatformMessage(
        'com.pichillilorenzo/flutter_inappwebview_'
        '${made.last['keepAliveId'] ?? id}',
        const StandardMethodCodec().encodeMethodCall(call),
        (_) {},
      );

  /// Has the page in the view made last call the app by [name] with
  /// [argument], as its script's `callHandler` does, and gives what the call
  /// resolves with there, in JSON, as the plugin's Windows side hands it on:
  /// `null` for an answer of nothing (A422). Throws when the app answers
  /// with an error, or no one hears the call.
  Future<String> pageCalls(
    WidgetTester tester,
    String name,
    Object? argument,
  ) async {
    final reply = await tester.binding.defaultBinaryMessenger
        .handlePlatformMessage(
          viewChannelOf(made.last['keepAliveId'] ?? id),
          const StandardMethodCodec().encodeMethodCall(
            MethodCall('onCallJsHandler', {
              'handlerName': name,
              ...handed(jsonEncode([argument])),
            }),
          ),
          null,
        );
    if (reply == null) throw StateError('no one heard $name');
    return const StandardMethodCodec().decodeEnvelope(reply) as String? ??
        'null';
  }

  /// Has the page of the view made last move to [address] by itself, as
  /// WebView2 asks the app before a page's move, by [method], told that a
  /// press of yours began it or, not [byPress], that none did; and returns
  /// whether the app lets it go on.
  Future<bool> moves(
    WidgetTester tester,
    String address, {
    required bool byPress,
    String method = 'GET',
  }) => _asksOfMove(
    tester,
    viewChannelOf(made.last['keepAliveId'] ?? id),
    address,
    method: method,
    main: true,
    byPress: byPress,
  );

  /// Has the page of the view made last hand the app a click on its link to
  /// [address], or one of its other clicks, by its [way], as its script does
  /// once the page leaves it one (A727); and, of a Markdown file's page in
  /// Files, that address as the file has it [written] (A731).
  Future<void> clicksLink(
    WidgetTester tester,
    String address, {
    String way = 'front',
    String? written,
  }) => _handsClick(
    tester,
    viewChannelOf(made.last['keepAliveId'] ?? id),
    handed(jsonEncode([way, address, ?written])),
  );

  /// The addresses the views were asked to load, in turn.
  List<String> get loadsAsked => [
    for (final call in scripts)
      if (call.method == 'loadUrl')
        '${((call.arguments as Map)['urlRequest'] as Map)['url']}',
  ];

  /// Has the page of the view made last ask for a window at [address], which
  /// WebView2 holds as [window], told that a press of yours began it or, not
  /// [byPress], that none did; and returns whether the app takes it.
  Future<bool> asksWindow(
    WidgetTester tester,
    String address, {
    required int window,
    required bool byPress,
  }) => _asksForWindow(
    tester,
    viewChannelOf(made.last['keepAliveId'] ?? id),
    address,
    window: window,
    byPress: byPress,
  );

  /// The arguments of each function with the body [body] the view ran in
  /// the page, in turn.
  List<Map<String, dynamic>> pageRunsOf(String body) => [
    for (final call in scripts)
      if (call.method == 'callAsyncJavaScript' &&
          (call.arguments as Map)['functionBody'] == body)
        jsonDecode((call.arguments as Map)['arguments'] as String)
            as Map<String, dynamic>,
  ];

  /// The arguments of each call named [method] the view made, in turn.
  List<Object?> argumentsOf(String method) => [
    for (final call in calls)
      if (call.method == method) call.arguments,
  ];

  /// The arguments of each call of `__ruddr.<name>` the view made in the
  /// page, in turn.
  List<Map<String, dynamic>> pageCallsOf(String name) =>
      _pageCallsOf(scripts, name);
}

/// Hands the app, on [channel], a click on a page's link, as the page's script
/// does: its way and address in what the plugin [handed] on.
Future<void> _handsClick(
  WidgetTester tester,
  String channel,
  Map<String, Object?> handed,
) => _asks(
  tester,
  channel,
  MethodCall('onCallJsHandler', {'handlerName': siteLinksHandler, ...handed}),
);

/// Asks the app, on [channel], whether a view's page moves to [address] by
/// [method], a frame's of it where not [main], [byPress] saying whether a
/// press began it, where the platform says, and returns its answer.
Future<bool> _asksOfMove(
  WidgetTester tester,
  String channel,
  String address, {
  required String method,
  required bool main,
  bool? byPress,
}) async {
  final answer = await _asks(
    tester,
    channel,
    MethodCall('shouldOverrideUrlLoading', {
      'request': {'url': address, 'method': method},
      'isForMainFrame': main,
      'hasGesture': byPress,
    }),
  );
  return answer == NavigationActionPolicy.ALLOW.toNativeValue();
}

/// Asks the app, on [channel], whether it takes the [window] a view's page
/// asks for at [address], [byPress] saying whether a press began it, where
/// the platform says, and returns its answer.
Future<bool> _asksForWindow(
  WidgetTester tester,
  String channel,
  String address, {
  required int window,
  bool? byPress,
}) async {
  final answer = await _asks(
    tester,
    channel,
    MethodCall('onCreateWindow', {
      'windowId': window,
      'request': {'url': address, 'method': 'GET'},
      'isForMainFrame': false,
      'hasGesture': byPress,
    }),
  );
  return answer == true;
}

/// Asks the app [call] on [channel], as a view does, and returns its answer.
Future<Object?> _asks(
  WidgetTester tester,
  String channel,
  MethodCall call,
) async {
  ByteData? reply;
  await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
    channel,
    const StandardMethodCodec().encodeMethodCall(call),
    (answer) => reply = answer,
  );
  await tester.pump();
  await tester.pump();
  return const StandardMethodCodec().decodeEnvelope(reply!);
}

List<Map<String, dynamic>> _pageCallsOf(
  List<MethodCall> scripts,
  String name,
) => [
  for (final call in scripts)
    if (call.method == 'callAsyncJavaScript' &&
        '${(call.arguments as Map)['functionBody']}'.contains('__ruddr.$name('))
      Map<String, dynamic>.from(switch ((call.arguments as Map)['arguments']) {
        final String encoded => jsonDecode(encoded) as Map,
        final Map arguments => arguments,
        _ => throw StateError('No arguments for $name'),
      }),
];

/// [WebViewChannels] as the plugin's Linux part speaks on them (A485;
/// third_party/flutter_inappwebview_linux), with WebKit started.
class WebKitChannels extends WebViewChannels {
  WebKitChannels({super.page}) : super(wheelLines: 3);

  @override
  void register() => LinuxInAppWebViewPlatform.registerWith();

  @override
  Map<String, Object?> handed(String arguments) => {
    'data': {'args': arguments},
  };

  /// What each view last was, in sight or hidden, as it was told.
  List<Object?> get visible => [
    for (final call in scripts)
      if (call.method == 'setVisible') call.arguments,
  ];
}

/// The settings a page's view is made with on a platform's web view, as
/// [register] sets the plugin's platform: the plugin over Flutter's platform
/// views, whose `create` the test answers and keeps.
abstract class PlatformViewCreation {
  /// Sets the plugin's platform.
  void register();

  /// The settings the view was made with, by their names, as the plugin
  /// sends them to the platform.
  final settings = <String, Object?>{};

  /// The scripts the views were made to run in their pages, in turn, as the
  /// plugin sends them to the platform: each one's source, and when in the
  /// page's load it runs.
  final scripts = <({Object? source, UserScriptInjectionTime? at})>[];

  /// How many views were made.
  var made = 0;

  /// Whether the content rules the view was made with let it load
  /// [address], as WebKit holds a load to them: each rule whose address
  /// pattern matches, in turn, blocks the load or lifts the ones before it;
  /// a load none blocks goes.
  bool lets(String address) {
    var blocked = false;
    for (final rule in settings['contentBlockers'] as List? ?? const []) {
      final trigger = (rule as Map)['trigger'] as Map;
      final matches = RegExp(
        trigger['url-filter'] as String,
        caseSensitive: trigger['url-filter-is-case-sensitive'] == true,
      ).hasMatch(address);
      if (!matches) continue;
      switch ((rule['action'] as Map)['type']) {
        case 'block':
          blocked = true;
        case 'ignore-previous-rules':
          blocked = false;
      }
    }
    return !blocked;
  }

  /// Whether the view made last was asked of Flutter's platform views by
  /// hybrid composition, its view over the app's frames; else it draws
  /// into a texture in them.
  bool? hybrid;

  /// What the views' next answers of whether they can go back wait for,
  /// one each in turn, as a view's history answers in its own time; none
  /// once it's spent.
  final historyWaits = <Future<void>>[];

  /// What the views' next readings of their page's icon answer, one each in
  /// turn, each once its wait is over, as a page answers in its own time;
  /// none once it's spent.
  final iconAnswers = <({Future<void> wait, String icon})>[];

  /// What the views answer for their page's title as it's read, as its
  /// document holds it; none until a test says.
  String? title;

  /// What the views' next answers of whether they show what their page
  /// draws wait for, one each in turn, as Android's visual state callback
  /// and WebKit's snapshot after its screen updates come once the view
  /// draws (L260); none once it's spent.
  final drawWaits = <Future<void>>[];

  /// Each call the views made to learn whether they show what their page
  /// draws, in turn: Android's `postVisualStateCallback`, WebKit's
  /// `takeScreenshot` (L260).
  final drawCalls = <MethodCall>[];

  /// Each address the views were asked to load, in turn.
  final loadsAsked = <String>[];

  final _pageScripts = <MethodCall>[];

  List<Map<String, dynamic>> pageCallsOf(String name) =>
      _pageCallsOf(_pageScripts, name);

  /// The channels the plugin tells the views' events on, each named for its
  /// view's keeping when it's kept alive, else for the view, in the order
  /// they were made.
  final _channels = <String>{};

  /// Each view's id, its keeping's when it's kept alive, as its controller
  /// gives it, in the order they were made.
  final _views = <Object>[];

  /// Answers the platform views' channel, and each view's own as the
  /// platform would, its history holding one page, still as the view goes,
  /// after the test.
  void answer(WidgetTester tester) {
    register();
    final messenger = tester.binding.defaultBinaryMessenger;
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
        scripts.addAll([
          for (final script in params['initialUserScripts'] as List? ?? [])
            (
              source: (script as Map)['source'],
              at: UserScriptInjectionTime.fromNativeValue(
                script['injectionTime'] as int?,
              ),
            ),
        ]);
        hybrid = (call.arguments as Map)['hybrid'] == true;
        final view =
            params['keepAliveId'] ?? (call.arguments as Map)['id'] as Object;
        _views.add(view);
        final channel = viewChannelOf(view);
        _channels.add(channel);
        messenger.setMockMethodCallHandler(MethodChannel(channel), (
          call,
        ) async {
          if (call.method == 'canGoBack' && historyWaits.isNotEmpty) {
            await historyWaits.removeAt(0);
          }
          if (call.method == 'postVisualStateCallback' ||
              call.method == 'takeScreenshot') {
            drawCalls.add(call);
            if (drawWaits.isNotEmpty) await drawWaits.removeAt(0);
            return call.method == 'postVisualStateCallback' ? true : null;
          }
          if (call.method == 'loadUrl') {
            loadsAsked.add(
              '${((call.arguments as Map)['urlRequest'] as Map)['url']}',
            );
          }
          if (call.method == 'callAsyncJavaScript') _pageScripts.add(call);
          if (call.method == 'evaluateJavascript' && iconAnswers.isNotEmpty) {
            final (:wait, :icon) = iconAnswers.removeAt(0);
            await wait;
            return jsonEncode(icon);
          }
          return switch (call.method) {
            'canGoBack' || 'canGoForward' => false,
            'getTitle' => title,
            _ => null,
          };
        });
        addTearDown(
          () =>
              messenger.setMockMethodCallHandler(MethodChannel(channel), null),
        );
        made++;
        madeWith(params, channel);
        return null;
      },
    );
  }

  /// The platform made a view of [params], which speaks on [channel], before
  /// the app hears of it.
  void madeWith(Map<Object?, Object?> params, String channel) {}

  /// Has the view made last tell the app its page's title is [title], as
  /// Android tells it, on its own.
  Future<void> tellsTitle(WidgetTester tester, String title) =>
      _tellsLast(tester, MethodCall('onTitleChanged', {'title': title}));

  /// Has the view made last tell the app it went to [url], as Android tells
  /// a page's history, on its own.
  Future<void> goesTo(WidgetTester tester, Uri url) => _tellsLast(
    tester,
    MethodCall('onUpdateVisitedHistory', {'url': '$url', 'isReload': false}),
  );

  /// Has the view made last tell the app its page at [url] has loaded, as
  /// Android tells it, on its own.
  Future<void> loads(WidgetTester tester, Uri url) =>
      _tellsLast(tester, MethodCall('onLoadStop', {'url': '$url'}));

  /// Has the document's script tell the app it is ready.
  Future<void> ready(WidgetTester tester) => _tellsLast(
    tester,
    const MethodCall('onCallJsHandler', {
      'handlerName': 'ruddrReady',
      'args': '[{"address":""}]',
    }),
  );

  /// Has the view made last tell the app [call], as the platform tells it,
  /// on its own: a load's failure, as [answeredCall] or [unreachedCall].
  Future<void> tells(WidgetTester tester, MethodCall call) =>
      _tellsLast(tester, call);

  /// Has the view made last ask the app for a key, as Android asks it once
  /// [host] asks the view to sign in to [realm], the [asked]th time in a
  /// row, as the plugin counts the asks since its page last loaded or
  /// failed; and returns the app's answer, as the plugin takes it back:
  /// its action, user name and password, or null for none, which leaves it
  /// to the view.
  Future<Map<Object?, Object?>?> asksKey(
    WidgetTester tester, {
    required String host,
    required String realm,
    required int asked,
  }) async {
    ByteData? reply;
    await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
      _channels.last,
      const StandardMethodCodec().encodeMethodCall(
        MethodCall('onReceivedHttpAuthRequest', {
          'protectionSpace': {'host': host, 'realm': realm},
          'previousFailureCount': asked,
        }),
      ),
      (answer) => reply = answer,
    );
    await tester.pump();
    return switch (reply) {
      final ByteData answer =>
        const StandardMethodCodec().decodeEnvelope(answer)
            as Map<Object?, Object?>?,
      null => null,
    };
  }

  /// Has the page of the view made last move to [address] by itself, as the
  /// platform asks the app before a page's move, by [method], a frame's of
  /// the page where not [main]; and returns whether the app lets it go on.
  /// Android says whether a press of yours began it, [byPress], and WebKit
  /// says nothing of one.
  Future<bool> moves(
    WidgetTester tester,
    String address, {
    String method = 'GET',
    bool main = true,
    bool? byPress,
  }) => _asksOfMove(
    tester,
    _channels.last,
    address,
    method: method,
    main: main,
    byPress: byPress,
  );

  /// Has the page of the view made last hand the app a click on its link to
  /// [address], as its script does once the page leaves it one (A727).
  Future<void> clicksLink(WidgetTester tester, String address) =>
      _handsClick(tester, _channels.last, {
        'args': jsonEncode(['front', address]),
      });

  /// Has the page of the view made last ask for a window at [address], as
  /// `window.open` does, which the platform holds as [window]; and returns
  /// whether the app takes it.
  Future<bool> asksWindow(
    WidgetTester tester,
    String address, {
    required int window,
  }) => _asksForWindow(tester, _channels.last, address, window: window);

  Future<void> _tellsLast(WidgetTester tester, MethodCall call) =>
      tester.binding.defaultBinaryMessenger.handlePlatformMessage(
        _channels.last,
        const StandardMethodCodec().encodeMethodCall(call),
        (_) {},
      );
}

/// The settings a page's view is made with on Android's web view, as the
/// app makes it on the phone (L56): the plugin, as the app forks it, over
/// Flutter's platform views, whose `create` the test answers and keeps.
class AndroidWebViewCreation extends PlatformViewCreation {
  @override
  void register() => AndroidInAppWebViewPlatform.registerWith();

  /// Has the renderer go, as Android ends it under memory pressure: Android
  /// tells every view made so far, shown or kept out of the window, and the
  /// plugin tells the app (A93).
  Future<void> rendererGoes(WidgetTester tester) async {
    for (final channel in [..._channels]) {
      await rendererGoesOn(tester, channel);
    }
  }
}

/// A page's view on an iPhone's WKWebView, as the app makes it there
/// (S548): the plugin's iOS part over Flutter's platform views, whose
/// `create` the test answers and keeps.
class IOSWebViewCreation extends PlatformViewCreation {
  @override
  void register() => IOSInAppWebViewPlatform.registerWith();

  /// Where the page of each window the app takes moves first, by the id
  /// WebKit holds it as, which the plugin asks the app about as it makes the
  /// window's view, before the app hears that view, its page's size after it.
  final firstMoves = <int, String>{};

  /// Whether the app let each window's first move go on, by the same id; an
  /// ask the app never heard lets it.
  final firstMovesGoOn = <int, bool>{};

  @override
  void madeWith(Map<Object?, Object?> params, String channel) {
    final window = params['windowId'] as int?;
    final address = firstMoves[window];
    if (window == null || address == null) return;
    void says(MethodCall call, [void Function(ByteData? reply)? answered]) =>
        ServicesBinding.instance.channelBuffers.push(
          channel,
          const StandardMethodCodec().encodeMethodCall(call),
          answered ?? (_) {},
        );
    says(
      MethodCall('shouldOverrideUrlLoading', {
        'request': {'url': address, 'method': 'GET'},
        'isForMainFrame': true,
      }),
      (reply) => firstMovesGoOn[window] =
          reply == null ||
          const StandardMethodCodec().decodeEnvelope(reply) !=
              NavigationActionPolicy.CANCEL.toNativeValue(),
    );
    const none = {'width': 0.0, 'height': 0.0};
    says(
      const MethodCall('onContentSizeChanged', {
        'oldContentSize': none,
        'newContentSize': none,
      }),
    );
  }
}

/// The app's own runner on a Mac, answered as it answers, on the app's one
/// channel into it, `ruddr/send_key`, named for its first use, its method
/// names as the runner reads them: `take`, whether a view takes ⌘+Enter,
/// which it reads from the key itself (L356), and `theme`, the window's
/// (A374). It keeps what the app tells it.
class MacRunner {
  static const _channel = MethodChannel('ruddr/send_key');

  /// Each `take` the app asked, in turn: the view, by its id, and whether
  /// it takes ⌘+Enter from its page.
  final takes = <Map<Object?, Object?>>[];

  /// Each theme the app told the window to take, in turn, by its name.
  final themes = <String>[];

  /// Answers the runner's channel until the test ends.
  void answer(WidgetTester tester) {
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(_channel, (call) async {
      switch (call.method) {
        case 'take':
          takes.add(call.arguments as Map<Object?, Object?>);
        case 'theme':
          themes.add(call.arguments as String);
        default:
          throw MissingPluginException();
      }
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(_channel, null));
  }

  /// Has the runner tell the app ⌘+Enter was pressed in [view], by its id,
  /// as it reads it from the key itself while the view takes it.
  Future<void> readsSendKey(WidgetTester tester, Object view) =>
      tester.binding.defaultBinaryMessenger.handlePlatformMessage(
        _channel.name,
        const StandardMethodCodec().encodeMethodCall(
          MethodCall('pressed', {'view': '$view'}),
        ),
        (_) {},
      );
}

/// A page's view on a Mac's WKWebView, as the app makes it there (A123):
/// the plugin over Flutter's platform views, whose `create` the test
/// answers and keeps, beside the app's runner ([runner]).
class MacWebViewCreation extends PlatformViewCreation {
  @override
  void register() => MacOSInAppWebViewPlatform.registerWith();

  /// The app's runner, which reads ⌘+Enter in a view from the key itself
  /// and takes the app's theme for its window.
  final runner = MacRunner();

  /// What the app told the runner of the view made last, in turn: whether
  /// it takes ⌘+Enter from its page.
  List<bool> get takesSendKey => [
    for (final take in runner.takes)
      if (take['view'] == '${_views.last}') take['takes'] as bool,
  ];

  @override
  void answer(WidgetTester tester) {
    super.answer(tester);
    runner.answer(tester);
  }

  /// Has the runner tell the app ⌘+Enter was pressed in the view made last,
  /// as it reads it from the key itself while the view takes it.
  Future<void> runnerReadsSendKey(WidgetTester tester) =>
      runner.readsSendKey(tester, _views.last);

  /// Has WebKit end the content process of every view made so far, as it
  /// ends one that crashed or ran out of memory, and the plugin tell the
  /// app.
  Future<void> contentProcessEnds(WidgetTester tester) async {
    for (final channel in [..._channels]) {
      await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
        channel,
        const StandardMethodCodec().encodeMethodCall(
          const MethodCall('onWebContentProcessDidTerminate'),
        ),
        (_) {},
      );
    }
  }
}

/// The channel the plugin tells an Android web view's events on, named for
/// [view]: its keeping's id when it's kept alive, else the view's.
String viewChannelOf(Object view) =>
    'com.pichillilorenzo/flutter_inappwebview_$view';

/// Has the renderer of the Android web view that speaks on [channel] go, as
/// Android ends it under memory pressure and tells the plugin (A93).
Future<void> rendererGoesOn(WidgetTester tester, String channel) =>
    tester.binding.defaultBinaryMessenger.handlePlatformMessage(
      channel,
      const StandardMethodCodec().encodeMethodCall(
        const MethodCall('onRenderProcessGone', {
          'didCrash': false,
          'rendererPriorityAtExit': 0,
        }),
      ),
      (_) {},
    );

/// The plugin's proxy controller on Android, whose override every web view
/// of the app goes through.
const _proxyController = MethodChannel(
  'com.pichillilorenzo/flutter_inappwebview_proxycontroller',
);

/// Answers the plugin's proxy controller on Android, as Android does once
/// it set or took off the override, after [takes], when given, as Android
/// takes it in its own time; keeping each call, in turn, until the test
/// ends.
List<MethodCall> answerProxyController({Future<void>? takes}) {
  final calls = <MethodCall>[];
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(_proxyController, (call) async {
    calls.add(call);
    await takes;
    return true;
  });
  addTearDown(() => messenger.setMockMethodCallHandler(_proxyController, null));
  return calls;
}

/// What [call] to the proxy controller has every web view go through: the
/// proxies' addresses and the bypass rules, as Android takes them; null
/// for a call that takes the override off.
({List<Object?> proxies, List<Object?> bypass})? overrideOf(MethodCall call) {
  if (call.method != 'setProxyOverride') return null;
  final settings = (call.arguments as Map)['settings'] as Map;
  return (
    proxies: [
      for (final rule in settings['proxyRules'] as List) (rule as Map)['url'],
    ],
    bypass: settings['bypassRules'] as List,
  );
}

/// The runner's own channel on an iPhone, through which every web view of
/// the app takes the server's proxy (S552; ios/Runner/LocalhostProxy.swift).
const _iPhoneProxy = MethodChannel('ruddr/localhost_proxy');

/// Answers the runner's proxy channel on an iPhone as iOS does, whether it
/// [takes] a proxy for the web views: from iOS 17 on, and never below;
/// keeping each call, in turn, until the test ends.
List<MethodCall> answerIPhoneProxy({required bool takes}) {
  final calls = <MethodCall>[];
  _onIPhoneProxy((call) async {
    calls.add(call);
    return takes;
  });
  return calls;
}

/// Has the runner's proxy channel on an iPhone fail each call, as it does
/// for arguments it can't read, until the test ends.
void failIPhoneProxy() =>
    _onIPhoneProxy((_) => throw PlatformException(code: 'arguments'));

void _onIPhoneProxy(Future<Object?> Function(MethodCall call) answer) {
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(_iPhoneProxy, answer);
  addTearDown(() => messenger.setMockMethodCallHandler(_iPhoneProxy, null));
}

/// The plugin's manager on Android, which takes what is asked of every
/// view.
const _androidManager = MethodChannel(
  'com.pichillilorenzo/flutter_inappwebview_manager',
);

/// Answers the plugin's manager on Android, keeping each call's name, in
/// turn, until the test ends.
List<String> answerManager(WidgetTester tester) {
  final calls = <String>[];
  final messenger = tester.binding.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(_androidManager, (call) async {
    calls.add(call.method);
    return true;
  });
  addTearDown(() => messenger.setMockMethodCallHandler(_androidManager, null));
  return calls;
}

/// A page rendered off the window on a platform's web view, as [register]
/// sets the plugin's platform and the app renders one (pages.md, *K4's
/// results*): the plugin runs a view with no window over its channels,
/// whose `run` the test answers and keeps, and whose `dispose` it takes.
abstract class PlatformHeadlessRun {
  /// Sets the plugin's platform.
  void register();

  /// The settings the view was run with, by their names, as the plugin
  /// sends them to the platform.
  final settings = <String, Object?>{};

  /// The view's id, as the plugin names its channels.
  String? _id;

  static const _headless = MethodChannel(
    'com.pichillilorenzo/flutter_headless_inappwebview',
  );

  /// Answers the plugin's channels for the view, still as it goes, after
  /// the test.
  void answer(WidgetTester tester) {
    register();
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(_headless, (call) async {
      if (call.method != 'run') return null;
      final run = call.arguments as Map;
      final id = _id = run['id'] as String;
      final params = run['params'] as Map;
      settings.addAll({
        for (final MapEntry(:key, :value)
            in (params['initialSettings'] as Map).entries)
          '$key': value,
      });
      final view = MethodChannel(
        'com.pichillilorenzo/flutter_headless_inappwebview_$id',
      );
      messenger.setMockMethodCallHandler(view, (_) async => null);
      addTearDown(() => messenger.setMockMethodCallHandler(view, null));
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(_headless, null));
  }

  /// Has the plugin tell the app [call] of the view, as its platform tells
  /// it.
  Future<void> _tells(WidgetTester tester, MethodCall call) =>
      tester.binding.defaultBinaryMessenger.handlePlatformMessage(
        'com.pichillilorenzo/flutter_inappwebview_${_id!}',
        const StandardMethodCodec().encodeMethodCall(call),
        (_) {},
      );
}

/// A page rendered off the window on Android's web view, as the app renders
/// one (pages.md, *K4's results*): the plugin, as the app forks it, runs a
/// view with no window over its channels, whose `run` the test answers and
/// keeps, and whose `dispose` it takes.
class AndroidHeadlessRun extends PlatformHeadlessRun {
  @override
  void register() => AndroidInAppWebViewPlatform.registerWith();

  /// Has the view's renderer go, as Android ends it, the plugin telling the
  /// app as Android tells it (A93).
  Future<void> rendererGoes(WidgetTester tester) => _tells(
    tester,
    const MethodCall('onRenderProcessGone', {
      'didCrash': false,
      'rendererPriorityAtExit': 0,
    }),
  );
}

/// A page rendered off the window on a Mac's WKWebView, as the app renders
/// one there (A123): the plugin runs a view with no window over its
/// channels, whose `run` the test answers and keeps, and whose `dispose` it
/// takes.
class MacHeadlessRun extends PlatformHeadlessRun {
  @override
  void register() => MacOSInAppWebViewPlatform.registerWith();

  /// Has WebKit end the view's content process, as it ends one that crashed
  /// or ran out of memory, the plugin telling the app.
  Future<void> contentProcessEnds(WidgetTester tester) =>
      _tells(tester, const MethodCall('onWebContentProcessDidTerminate'));
}

/// Shows [surface] in the window, as a pane that takes it does, and lets its
/// view be made: again, for one whose view was kept alive as its pane went.
Future<void> showSurface(WidgetTester tester, WebSurface surface) async {
  await tester.pumpWidget(
    Directionality(
      textDirection: TextDirection.ltr,
      child: Builder(builder: surface.build),
    ),
  );
  for (var i = 0; i < 4; i++) {
    await tester.pump();
  }
}

/// The ids that keep the views the window builds on WebView2 in what [places] finds, in
/// sight or out of it ([WebViewChannels.standing]).
Set<Object?> viewsIn(WidgetTester tester, Finder places) => {
  for (final view in tester.widgetList<CustomPlatformView>(
    find.descendant(
      of: places,
      matching: find.byType(CustomPlatformView, skipOffstage: false),
      skipOffstage: false,
    ),
  ))
    (view.creationParams as Map<Object?, Object?>)['keepAliveId'],
};

/// A page served at [url], whichever version of it is asked for.
class _ServedAt implements PageRoot {
  const _ServedAt(this.url);

  final Uri url;

  @override
  Future<Uri> urlOf(int version, String file, {String address = ''}) async =>
      url;

  @override
  Future<void> drop() async {}
}

/// Opens [version] of an agent's page in the window on WebView2, which the
/// test answers, from [url], as a pane of it does, on a web side of its own:
/// its view is asked to load it, and its script says nothing yet.
Future<AgentPageLife> loadPage(
  WidgetTester tester, {
  required Uri url,
  required int version,
}) async {
  final web = WebPageWeb(FakeBackend(), windows: true);
  addTearDown(web.dispose);
  final life = AgentPageLife.at(web, _ServedAt(url));
  addTearDown(life.dispose);
  await showSurface(tester, life.surface);
  life.show((version: version, file: url.pathSegments.last));
  await tester.pumpAndSettle();
  return life;
}

/// The pane [life]'s page is in goes from the window, its view kept alive,
/// as you go to another chat.
Future<void> leavePage(WidgetTester tester, AgentPageLife life) async {
  life.pause();
  await tester.pumpWidget(const SizedBox());
}

/// A pane shows [life]'s page again, as you come back to its chat.
Future<void> returnToPage(WidgetTester tester, AgentPageLife life) async {
  life.resume();
  await showSurface(tester, life.surface);
}

/// Shows a page's view on the plugin's platform the test answers, WebView2's
/// ([WebViewChannels]), Android's ([AndroidWebViewCreation]), a Mac's
/// ([MacWebViewCreation]) or an iPhone's ([IOSWebViewCreation]), as the
/// app does, a page of the app's or, with [site], a site's by its address,
/// [size] big in the app's points, at the window's top left or [at] from it
/// in the app's points as that changes, under the app's zoom of [zoom], on
/// a screen of a pixel a point, and lets the view take its size; each time
/// its surface tells its renderer went goes to [onGone], each place a
/// site's tells it is at to [onSite], each failure of its page's load a
/// site's tells, and each start that ends it, to [onFailure], and what a
/// page's tells to [onPage]. Its surface is [web]'s, else a web side's of
/// its own. Returns the view's middle, in the window's points.
Future<Offset> showPageView(
  WidgetTester tester, {
  required Size size,
  required double zoom,
  WebPageWeb? web,
  ValueListenable<Offset>? at,
  bool site = false,
  void Function()? onGone,
  void Function(SiteAt at)? onSite,
  void Function(PageEvent event)? onPage,
  void Function(LoadFailed? failed)? onFailure,
  void Function(WebSurface surface)? onSurface,
}) async {
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetDevicePixelRatio);
  final pages = web ?? WebPageWeb(FakeBackend());
  if (web == null) addTearDown(pages.dispose);
  final Widget Function(BuildContext) build;
  final Stream<void> gone;
  if (site) {
    final surface = pages.site();
    addTearDown(surface.dispose);
    onSurface?.call(surface);
    build = surface.build;
    gone = surface.gone;
    final told = surface.events.listen((at) => onSite?.call(at));
    addTearDown(told.cancel);
    final failures = surface.failures.listen(
      (failed) => onFailure?.call(failed),
    );
    addTearDown(failures.cancel);
  } else {
    final surface = pages.surface();
    addTearDown(surface.dispose);
    onSurface?.call(surface);
    build = surface.build;
    gone = surface.gone;
    final told = surface.events.listen((event) => onPage?.call(event));
    addTearDown(told.cancel);
  }
  final heard = gone.listen((_) => onGone?.call());
  addTearDown(heard.cancel);
  final view = SizedBox.fromSize(
    size: size,
    child: Builder(builder: build),
  );
  await tester.pumpWidget(
    // The app's direction, which a Mac's view reads as it's made.
    Directionality(
      textDirection: TextDirection.ltr,
      child: Zoom(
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
    ),
  );
  for (var i = 0; i < 4; i++) {
    await tester.pump();
  }
  return (Offset(size.width, size.height) / 2 + (at?.value ?? Offset.zero)) *
      zoom;
}

/// The plugin's message that a load of [url] was answered with [status],
/// in the view's main frame, or, not [mainFrame], for a picture or a script
/// inside its page, as a platform's web view tells it.
MethodCall answeredCall(Uri url, int status, {bool mainFrame = true}) =>
    MethodCall('onReceivedHttpError', {
      'request': _requestOf(url, mainFrame),
      'errorResponse': {'statusCode': status, 'reasonPhrase': ''},
    });

/// The request of a load of [url], its frame said as [mainFrame], or not at
/// all, null, as a Mac's failed navigation says none.
Map<String, Object?> _requestOf(Uri url, bool? mainFrame) => {
  'url': '$url',
  'method': 'GET',
  'isForMainFrame': ?mainFrame,
};

/// The plugin's message that a load of [url] couldn't reach it, for the
/// reason [type], the platform's own number or name for it, in the view's main
/// frame, or, not [mainFrame], for a picture or a script inside its page,
/// or with no frame said, null, as a Mac says none; as a platform's web
/// view tells it.
MethodCall unreachedCall(
  Uri url,
  Object type, {
  bool? mainFrame = true,
  String description = '',
}) => MethodCall('onReceivedError', {
  'request': _requestOf(url, mainFrame),
  'error': {'type': type, 'description': description},
});
