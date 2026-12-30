import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart' show addTearDown;
import 'package:ruddr_flutter/src/shell/page_script.dart';
import 'package:ruddr_flutter/src/shell/page_web.dart'
    show colorSchemeMedia, phoneViewport, siteKeys;

import 'captures.dart';

// Headless Chromium over its DevTools protocol, for what only a browser
// shows: an agent's page with the app's script on it, as WebView2, a
// Chromium too, runs it on Windows.

/// A headless Chromium of the test's own, on a profile of its own and its
/// DevTools on a free port, closed with its profile gone at the end of the
/// test, or the group's setUpAll, that started it, or before when it's
/// [close]d.
class Chromium {
  Chromium._(this._process, this._profile, this._devTools, this._pixelRatio);

  final Process _process;
  final Directory _profile;
  final _DevTools _devTools;
  final double _pixelRatio;

  /// Starts one that draws its pages at [pixelRatio] device pixels a CSS
  /// pixel, laid out in device pixels, as WebView2 lays out a page at the
  /// app's zoom: the DevTools' own device scale lays it out in CSS pixels
  /// instead, and so draws a border between two device pixels where
  /// WebView2 draws it on one. Its profile goes under the home folder,
  /// where snap's Chromium may write.
  ///
  /// It waits for its DevTools' address or its end, whichever comes, with
  /// no limit of its own but the test's (L547): a cold machine's first
  /// Chromium, its cores compiling, took past 30 s. An end before the
  /// address fails the start with Chromium's last lines. [program] is the
  /// Chromium it starts, `chromium` on the PATH unless named: the name an
  /// app job finds the files that start Chromium by (tool/ci/app.sh), which
  /// wait for its check.
  static Future<Chromium> start({
    required double pixelRatio,
    String? program,
  }) async {
    final profile = Directory(
      Platform.environment['HOME']!,
    ).createTempSync('ruddr-chromium-');
    final Process process;
    try {
      process = await Process.start(program ?? 'chromium', [
        '--headless=new',
        '--remote-debugging-port=0',
        '--no-first-run',
        '--no-default-browser-check',
        '--disable-gpu',
        '--disable-extensions',
        '--hide-scrollbars',
        '--force-device-scale-factor=$pixelRatio',
        '--user-data-dir=${profile.path}',
        'about:blank',
      ]);
    } on Object {
      profile.deleteSync(recursive: true);
      rethrow;
    }
    unawaited(process.stdout.drain<void>());
    final listening = Completer<String>();
    // Its last lines of stderr, which an end before the address says.
    final said = <String>[];
    final saidAll = Completer<void>();
    process.stderr
        .transform(utf8.decoder)
        .transform(const LineSplitter())
        .listen((line) {
          said.add(line);
          if (said.length > 20) said.removeAt(0);
          final address = RegExp(
            r'DevTools listening on (ws://\S+)',
          ).firstMatch(line)?[1];
          if (address != null && !listening.isCompleted) {
            listening.complete(address);
          }
        }, onDone: saidAll.complete);
    try {
      final first = await Future.any<Object>([
        listening.future,
        process.exitCode,
      ]);
      if (first is! String) {
        // What it said as it ended, which its stderr's end brings.
        await saidAll.future.timeout(
          const Duration(seconds: 1),
          onTimeout: () {},
        );
        throw StateError(
          '${program ?? 'chromium'} ended with $first before its DevTools '
          'listened, saying:\n${said.join('\n')}',
        );
      }
      final devTools = await _DevTools.connect(first);
      // For [ChromiumPage.nextTab].
      await devTools.send(
        'Target.setDiscoverTargets',
        params: {'discover': true},
      );
      final chromium = Chromium._(process, profile, devTools, pixelRatio);
      addTearDown(chromium.close);
      return chromium;
    } on Object {
      process.kill(ProcessSignal.sigkill);
      await process.exitCode;
      profile.deleteSync(recursive: true);
      rethrow;
    }
  }

  /// Shows [html] in a tab of its own as the app shows an agent's page: the
  /// app's script added before the page's own; as it shows a [site]'s page,
  /// the window's keys' alone ([siteKeys]); on an iPhone, with its viewport
  /// ([phoneViewport]). The tab is [size] big in CSS
  /// pixels, under the system's reduced motion when [reducedMotion] and its
  /// dark theme when [dark]. With [mobile], Chromium lays it out and
  /// adjusts text as a phone does. With [holdTimers], the page's timers run only
  /// as [ChromiumPage.elapse] passes their time, as a test's clock does.
  /// With [bridged], the app's bridge is ready at the document's start,
  /// before the page's own head is in, as WebView2's can be: what the
  /// script sends the app goes to [ChromiumPage.sent]. [at] is the state's
  /// anchor the page opens at, as `#head-a`. A page whose own address counts
  /// opens where a test has it [served], in place of [html]'s own. With
  /// [addressed], [html]'s has one, `/p1/v1/` on a free port of its own, as the
  /// app's server gives each of an agent's: from a `data:` page, Chromium
  /// follows no link to a part of it.
  Future<ChromiumPage> show(
    String html, {
    bool reducedMotion = false,
    bool dark = false,
    Size size = const Size(800, 600),
    bool holdTimers = false,
    bool site = false,
    bool bridged = false,
    bool mobile = false,
    bool addressed = false,
    String at = '',
    Uri? served,
  }) async {
    final server = addressed
        ? await HttpServer.bind(InternetAddress.loopbackIPv4, 0)
        : null;
    server?.listen((request) {
      request.response.headers.contentType = ContentType.html;
      request.response.write(html);
      unawaited(request.response.close());
    });
    final created = await _devTools.send(
      'Target.createTarget',
      params: {'url': 'about:blank'},
    );
    final target = created['targetId'] as String;
    final attached = await _devTools.send(
      'Target.attachToTarget',
      params: {'targetId': target, 'flatten': true},
    );
    final page = ChromiumPage._(
      _devTools,
      target,
      attached['sessionId'] as String,
      server,
      pixelRatio: _pixelRatio,
      theme: dark ? Brightness.dark : Brightness.light,
    );
    await page._send('Page.enable');
    await page._send(
      'Emulation.setDeviceMetricsOverride',
      // No device scale of the DevTools' own: the browser's.
      params: {
        'width': size.width.round(),
        'height': size.height.round(),
        'deviceScaleFactor': 0,
        'mobile': mobile,
      },
    );
    await page._send(
      'Emulation.setEmulatedMedia',
      params: {
        'features': [
          {
            'name': 'prefers-reduced-motion',
            'value': reducedMotion ? 'reduce' : 'no-preference',
          },
          {'name': 'prefers-color-scheme', 'value': dark ? 'dark' : 'light'},
        ],
      },
    );
    await page._send(
      'Page.addScriptToEvaluateOnNewDocument',
      // One script, so that the held timers come first.
      params: {
        'source': [
          if (holdTimers) _heldTimers,
          if (bridged) _bridge,
          site ? siteKeys : pageScript,
          if (defaultTargetPlatform == TargetPlatform.iOS) phoneViewport,
          if (bridged) _bridgeReady,
        ].join('\n'),
      },
    );
    final loaded = _devTools.events.firstWhere(
      (event) =>
          event['sessionId'] == page._session &&
          event['method'] == 'Page.loadEventFired',
    );
    await page._send(
      'Page.navigate',
      params: {
        'url':
            (served ??
                    (server == null
                        ? Uri.dataFromBytes(
                            utf8.encode(html),
                            mimeType: 'text/html',
                            parameters: {'charset': 'utf-8'},
                          )
                        : Uri.http('127.0.0.1:${server.port}', '/p1/v1/')))
                .replace(fragment: at.isEmpty ? null : at.substring(1))
                .toString(),
      },
    );
    await loaded.timeout(const Duration(seconds: 30));
    return page;
  }

  /// Closes it as its window would, and if it lingers, stops it by its pid;
  /// once, however many times it's called.
  Future<void> close() => _closing ??= _close();

  Future<void>? _closing;

  Future<void> _close() async {
    try {
      await _devTools.send('Browser.close').timeout(const Duration(seconds: 5));
    } on Object {
      // It may go before it answers.
    }
    await _devTools.close();
    await _process.exitCode.timeout(
      const Duration(seconds: 10),
      onTimeout: () {
        _process.kill(ProcessSignal.sigkill);
        return _process.exitCode;
      },
    );
    _profile.deleteSync(recursive: true);
  }
}

/// The page's timers, held for [ChromiumPage.elapse]: its `setTimeout` and
/// `clearTimeout` in place of the browser's, before any of the page's
/// scripts, so that a timer runs only once a test has passed its time, and
/// at that time on the page's held clock.
const _heldTimers = r'''
(() => {
  const held = new Map();
  let now = 0;
  let last = 0;
  window.setTimeout = (run, delay, ...args) => {
    last += 1;
    held.set(last, { at: now + Math.max(0, Number(delay) || 0), run: () => run(...args) });
    return last;
  };
  window.clearTimeout = (id) => { held.delete(id); };
  window.__elapseHeldTimers = (time) => {
    const until = now + time;
    for (;;) {
      let due = null;
      for (const [id, timer] of held) {
        if (timer.at <= until && (due === null || timer.at < held.get(due).at)) due = id;
      }
      if (due === null) break;
      const timer = held.get(due);
      held.delete(due);
      now = timer.at;
      timer.run();
    }
    now = until;
    return true;
  };
})();
''';

/// The app's bridge in the page, as the WebView's plugin puts it there,
/// keeping each message the script sends it, by its name, in turn.
const _bridge = r'''
window.__sent = [];
window.flutter_inappwebview = {
  callHandler: (name, data) => { window.__sent.push([name, data]); },
};
''';

/// The bridge's ready, as the plugin tells it, at the document's start.
const _bridgeReady = '''
dispatchEvent(new Event('flutterInAppWebViewPlatformReady'));
''';

/// A tab of [Chromium.show], with its page.
class ChromiumPage {
  ChromiumPage._(
    this._devTools,
    this._target,
    this._session,
    this._server, {
    required this.pixelRatio,
    required this.theme,
  });

  final _DevTools _devTools;
  final String _target;
  final String _session;

  /// What gives a `served` page its address, gone with the tab.
  final HttpServer? _server;

  /// The device pixels it draws a CSS pixel with, its Chromium's.
  final double pixelRatio;

  /// The system theme it was shown in, its `prefers-color-scheme`.
  final Brightness theme;

  Future<Map<String, dynamic>> _send(
    String method, {
    Map<String, Object?> params = const {},
  }) => _devTools.send(method, params: params, session: _session);

  /// Has the page draw in [brightness]'s scheme, DevTools' emulated media
  /// put on it as the app puts it on a page's view on WebView2
  /// ([colorSchemeMedia]).
  Future<void> takeScheme(Brightness brightness) =>
      _send('Emulation.setEmulatedMedia', params: colorSchemeMedia(brightness));

  /// What [expression] comes to in the page, once the promise it may give
  /// settles, as JSON gives it.
  Future<Object?> evaluate(String expression) async {
    final result = await _send(
      'Runtime.evaluate',
      params: {
        'expression': expression,
        'awaitPromise': true,
        'returnByValue': true,
      },
    );
    if (result['exceptionDetails'] case final Map<String, dynamic> details) {
      final exception = details['exception'] as Map<String, dynamic>?;
      throw StateError(
        'the page threw: ${exception?['description'] ?? details['text']}',
      );
    }
    return (result['result'] as Map<String, dynamic>)['value'];
  }

  /// What the script sent the app as [name], in turn, through the bridge
  /// of a page shown `bridged`.
  Future<List<Object?>> sent(String name) async =>
      await evaluate(
            'window.__sent.filter(([n]) => n === ${jsonEncode(name)})'
            '.map(([, data]) => data)',
          )
          as List<Object?>;

  /// Readies the app's bridge in a page shown without one, as a view whose
  /// plugin readies it only once the page loaded: what the script sends
  /// from then on goes to [sent].
  Future<void> bridge() =>
      evaluate('(() => { $_bridge $_bridgeReady return true; })()');

  /// Where the page's element at [selector] is, in CSS pixels.
  Future<Rect> rectOf(String selector) async {
    final rect =
        await evaluate('''(() => {
          const r = document.querySelector(${jsonEncode(selector)}).getBoundingClientRect();
          return [r.left, r.top, r.right, r.bottom];
        })()''')
            as List<Object?>;
    final [left, top, right, bottom] = [
      for (final edge in rect) (edge! as num).toDouble(),
    ];
    return Rect.fromLTRB(left, top, right, bottom);
  }

  /// Where [words] stand in the text of the page's element at [selector],
  /// their first time there, in CSS pixels: the box around their lines.
  Future<Rect> rectOfWords(String selector, String words) async {
    final rect =
        await evaluate('''(() => {
          const el = document.querySelector(${jsonEncode(selector)});
          const words = ${jsonEncode(words)};
          const walker = document.createTreeWalker(el, NodeFilter.SHOW_TEXT);
          let text = '';
          const at = [];
          for (let node = walker.nextNode(); node; node = walker.nextNode()) {
            for (let i = 0; i < node.nodeValue.length; i++) {
              text += node.nodeValue[i];
              at.push([node, i]);
            }
          }
          const i = text.indexOf(words);
          const range = document.createRange();
          range.setStart(...at[i]);
          const [last, end] = at[i + words.length - 1];
          range.setEnd(last, end + 1);
          const r = range.getBoundingClientRect();
          return [r.left, r.top, r.right, r.bottom];
        })()''')
            as List<Object?>;
    final [left, top, right, bottom] = [
      for (final edge in rect) (edge! as num).toDouble(),
    ];
    return Rect.fromLTRB(left, top, right, bottom);
  }

  /// Presses the mouse's main button at [from], moves it to [to] in one
  /// move, and lets go there, in CSS pixels, as a drag over the page's
  /// words selects them.
  Future<void> drag(Offset from, Offset to) async {
    for (final (type, at, buttons) in [
      ('mousePressed', from, 1),
      ('mouseMoved', to, 1),
      ('mouseReleased', to, 0),
    ]) {
      await _send(
        'Input.dispatchMouseEvent',
        params: {
          'type': type,
          'x': at.dx,
          'y': at.dy,
          'button': 'left',
          'buttons': buttons,
          'clickCount': 1,
        },
      );
    }
  }

  /// Moves the mouse to [at], in CSS pixels, as the system's pointer does.
  Future<void> movePointer(Offset at) => _send(
    'Input.dispatchMouseEvent',
    params: {'type': 'mouseMoved', 'x': at.dx, 'y': at.dy},
  );

  /// Turns the mouse's wheel [by] CSS pixels down at [at].
  Future<void> turnWheel(Offset at, double by) => _send(
    'Input.dispatchMouseEvent',
    params: {
      'type': 'mouseWheel',
      'x': at.dx,
      'y': at.dy,
      'deltaX': 0,
      'deltaY': by,
    },
  );

  /// Clicks the mouse's main button at [at], in CSS pixels, with Ctrl held
  /// when [ctrl], ⌘ when [command], Alt when [alt] and Shift when [shift].
  Future<void> click(
    Offset at, {
    bool ctrl = false,
    bool command = false,
    bool alt = false,
    bool shift = false,
  }) async {
    for (final type in ['mousePressed', 'mouseReleased']) {
      await _send(
        'Input.dispatchMouseEvent',
        params: {
          'type': type,
          'x': at.dx,
          'y': at.dy,
          'button': 'left',
          'clickCount': 1,
          'modifiers':
              (ctrl ? _ctrlModifier : 0) |
              (command ? _commandModifier : 0) |
              (alt ? _altModifier : 0) |
              (shift ? _shiftModifier : 0),
        },
      );
    }
  }

  /// Clicks the mouse's middle button, its wheel, at [at], in CSS pixels.
  Future<void> middleClick(Offset at) async {
    for (final type in ['mousePressed', 'mouseReleased']) {
      await _send(
        'Input.dispatchMouseEvent',
        params: {
          'type': type,
          'x': at.dx,
          'y': at.dy,
          'button': 'middle',
          'clickCount': 1,
        },
      );
    }
  }

  /// Where the tab's page goes next, as its frame navigates: the address
  /// it was asked to load, even one it can't reach.
  Future<String> nextPage() async {
    final went = await _devTools.events.firstWhere(
      (event) =>
          event['sessionId'] == _session &&
          event['method'] == 'Page.frameNavigated' &&
          ((event['params'] as Map)['frame'] as Map)['parentId'] == null,
    );
    final frame = (went['params'] as Map)['frame'] as Map;
    return (frame['unreachableUrl'] ?? frame['url']) as String;
  }

  /// Completes as the browser opens another tab or window: asked for before
  /// the click that opens it. It comes in front of this one, which then
  /// draws no frame, so [nextFrame] never would.
  Future<void> nextTab() => _devTools.events.firstWhere(
    (event) =>
        event['method'] == 'Target.targetCreated' &&
        ((event['params'] as Map)['targetInfo'] as Map)['type'] == 'page',
  );

  /// How many tabs the browser has open, this one among them, as a link
  /// opened in a tab or a window of its own adds one.
  Future<int> tabsOpen() async {
    final targets = await _devTools.send('Target.getTargets');
    return [
      for (final target in targets['targetInfos'] as List<Object?>)
        if ((target! as Map<String, Object?>)['type'] == 'page') target,
    ].length;
  }

  /// Clicks the mouse's second button at [at], in CSS pixels, as a right
  /// click does.
  Future<void> rightClick(Offset at) async {
    for (final type in ['mousePressed', 'mouseReleased']) {
      await _send(
        'Input.dispatchMouseEvent',
        params: {
          'type': type,
          'x': at.dx,
          'y': at.dy,
          'button': 'right',
          'clickCount': 1,
        },
      );
    }
  }

  /// Long-presses [at], in CSS pixels, as Android's web view tells a long
  /// press: a finger down, the context menu it opens while the finger is
  /// held, then the finger's touch cancelled for the menu. Chromium on
  /// Linux opens no menu for a held finger, so the menu's event is sent
  /// from the page, as Android's comes, to what's under the finger.
  Future<void> longPress(Offset at) async {
    await _send(
      'Input.dispatchTouchEvent',
      params: {
        'type': 'touchStart',
        'touchPoints': [
          {'x': at.dx, 'y': at.dy},
        ],
      },
    );
    await evaluate('''(() => {
      document.elementFromPoint(${at.dx}, ${at.dy}).dispatchEvent(new PointerEvent('contextmenu', {
        bubbles: true, cancelable: true, composed: true, pointerType: 'touch',
        clientX: ${at.dx}, clientY: ${at.dy},
      }));
      return true;
    })()''');
    await _send(
      'Input.dispatchTouchEvent',
      params: {'type': 'touchCancel', 'touchPoints': <Object>[]},
    );
  }

  /// Puts a finger down at [at], in CSS pixels, and leaves it there, as a
  /// second one beside [beside] when it's given.
  Future<void> fingerDown(Offset at, {Offset? beside}) => _send(
    'Input.dispatchTouchEvent',
    params: {
      'type': 'touchStart',
      'touchPoints': [
        if (beside != null) {'x': beside.dx, 'y': beside.dy, 'id': 0},
        {'x': at.dx, 'y': at.dy, 'id': beside == null ? 0 : 1},
      ],
    },
  );

  /// Moves the finger that is down to [at], in CSS pixels.
  Future<void> fingerMoves(Offset at) => _send(
    'Input.dispatchTouchEvent',
    params: {
      'type': 'touchMove',
      'touchPoints': [
        {'x': at.dx, 'y': at.dy, 'id': 0},
      ],
    },
  );

  /// Lifts every finger that is down.
  Future<void> fingerUp() => _send(
    'Input.dispatchTouchEvent',
    params: {'type': 'touchEnd', 'touchPoints': <Object>[]},
  );

  /// Taps [at], in CSS pixels: a finger down and up again.
  Future<void> tap(Offset at) async {
    await fingerDown(at);
    await fingerUp();
  }

  /// Presses Ctrl on the keyboard, as the system's does, and holds it.
  Future<void> holdCtrl() => _send('Input.dispatchKeyEvent', params: _ctrlKey);

  /// Presses ⌘ on the keyboard, as a Mac's does, and holds it.
  Future<void> holdCommand() =>
      _send('Input.dispatchKeyEvent', params: _commandKey);

  /// Presses the letter [key], `c` and the like, and lets it go, with Ctrl
  /// held when [ctrl] and ⌘ when [command].
  Future<void> pressLetter(
    String key, {
    bool ctrl = false,
    bool command = false,
  }) async {
    for (final type in ['rawKeyDown', 'keyUp']) {
      await _send(
        'Input.dispatchKeyEvent',
        params: {
          'type': type,
          'key': key,
          'code': 'Key${key.toUpperCase()}',
          'windowsVirtualKeyCode': key.toUpperCase().codeUnitAt(0),
          'modifiers':
              (ctrl ? _ctrlModifier : 0) | (command ? _commandModifier : 0),
        },
      );
    }
  }

  /// Presses [key] as the page names it, as `Escape`, `F2` or `1`, by its
  /// [code] and Windows' [keyCode], and lets it go, with Ctrl, ⌘
  /// ([command]) and Shift held when asked.
  Future<void> pressKey(
    String key, {
    required String code,
    required int keyCode,
    bool ctrl = false,
    bool command = false,
    bool shift = false,
  }) async {
    for (final type in ['rawKeyDown', 'keyUp']) {
      await _send(
        'Input.dispatchKeyEvent',
        params: {
          'type': type,
          'key': key,
          'code': code,
          'windowsVirtualKeyCode': keyCode,
          'modifiers':
              (ctrl ? _ctrlModifier : 0) |
              (command ? _commandModifier : 0) |
              (shift ? _shiftModifier : 0),
        },
      );
    }
  }

  /// Types [text] where the page's caret is, as the keyboard's characters
  /// come in, each a key of its own: Enter for each newline.
  Future<void> type(String text) async {
    for (final char in text.split('')) {
      final enter = char == '\n';
      await _send(
        'Input.dispatchKeyEvent',
        params: {
          'type': 'keyDown',
          'key': enter ? 'Enter' : char,
          'text': enter ? '\r' : char,
          if (enter) 'code': 'Enter',
          if (enter) 'windowsVirtualKeyCode': 13,
        },
      );
      await _send(
        'Input.dispatchKeyEvent',
        params: {'type': 'keyUp', 'key': enter ? 'Enter' : char},
      );
    }
  }

  /// The DevTools' bits for Alt, Ctrl, ⌘ and Shift among an event's
  /// modifiers.
  static const _altModifier = 1;
  static const _ctrlModifier = 2;
  static const _commandModifier = 4;
  static const _shiftModifier = 8;

  /// ⌘'s key going down, as the DevTools send it.
  static const _commandKey = {
    'type': 'rawKeyDown',
    'key': 'Meta',
    'code': 'MetaLeft',
    'windowsVirtualKeyCode': 91,
    'modifiers': _commandModifier,
  };

  /// Ctrl's key going down, as the DevTools send it.
  static const _ctrlKey = {
    'type': 'rawKeyDown',
    'key': 'Control',
    'code': 'ControlLeft',
    'windowsVirtualKeyCode': 17,
    'modifiers': _ctrlModifier,
  };

  /// Waits for the page's next frame and the one after it: what came before
  /// is taken in the first and drawn.
  Future<void> nextFrame() => evaluate(
    'new Promise((r) => requestAnimationFrame(() => requestAnimationFrame(() => r(true))))',
  );

  /// Waits for [what], once [met], an expression of the page's, holds, looked
  /// at each frame: for what a tap does, which Chromium tells the page apart
  /// from the finger's lift, later on a loaded machine.
  Future<void> until(String met, {required String what}) =>
      evaluate(
        'new Promise((r) => { const look = () => { ($met) ? r(true) : requestAnimationFrame(look); }; look(); })',
      ).timeout(
        const Duration(seconds: 20),
        onTimeout: () => throw StateError('Waited 20 s for $what'),
      );

  /// Passes [time] on the page's held timers ([Chromium.show]'s
  /// `holdTimers`), running each that falls due by then, in their order,
  /// then waits for the frames that draw what they did.
  Future<void> elapse(Duration time) async {
    await evaluate('__elapseHeldTimers(${time.inMicroseconds / 1000})');
    await nextFrame();
  }

  /// The page's pixels in [clip], in CSS pixels, as a PNG of its device
  /// pixels.
  Future<Uint8List> pixels(Rect clip) async {
    final shot = await _send(
      'Page.captureScreenshot',
      params: {
        'format': 'png',
        'clip': {
          'x': clip.left,
          'y': clip.top,
          'width': clip.width,
          'height': clip.height,
          'scale': 1,
        },
      },
    );
    return base64Decode(shot['data'] as String);
  }

  /// Closes the tab.
  Future<void> close() async {
    await _devTools.send('Target.closeTarget', params: {'targetId': _target});
    await _server?.close(force: true);
  }
}

/// Writes the page's pixels in [clip] as [writeCapture] does when the run
/// names a captures folder.
///
/// Returns the size of the capture, in pixels.
Future<Size> capturePage(ChromiumPage page, String name, Rect clip) async {
  final png = await page.pixels(clip);
  writeCapture(
    name,
    png,
    size: clip.size,
    pixelRatio: page.pixelRatio,
    theme: page.theme,
  );
  // A PNG's header gives its width, then its height.
  final header = ByteData.sublistView(png, 16, 24);
  return Size(header.getUint32(0).toDouble(), header.getUint32(4).toDouble());
}

/// Chromium's DevTools, over their socket: each call answered by its id,
/// and the events, each with the session of the tab it is from.
class _DevTools {
  _DevTools._(this._socket) {
    _socket.listen(
      (data) {
        final message = jsonDecode(data as String) as Map<String, dynamic>;
        if (message['id'] case final int id) {
          _answers.remove(id)?.complete(message);
        } else {
          _events.add(message);
        }
      },
      onDone: () {
        for (final answer in _answers.values) {
          answer.completeError(StateError('Chromium closed its DevTools'));
        }
        _answers.clear();
        unawaited(_events.close());
      },
    );
  }

  /// Connects to [address]. The test binding answers every request a test
  /// makes with 400; this one goes to Chromium.
  static Future<_DevTools> connect(String address) async => _DevTools._(
    await WebSocket.connect(
      address,
      customClient: HttpOverrides.runWithHttpOverrides(
        HttpClient.new,
        _Network(),
      ),
    ),
  );

  final WebSocket _socket;
  final _answers = <int, Completer<Map<String, dynamic>>>{};
  final _events = StreamController<Map<String, dynamic>>.broadcast();
  var _calls = 0;

  Stream<Map<String, dynamic>> get events => _events.stream;

  Future<Map<String, dynamic>> send(
    String method, {
    Map<String, Object?> params = const {},
    String? session,
  }) async {
    final id = ++_calls;
    final answer = Completer<Map<String, dynamic>>();
    _answers[id] = answer;
    _socket.add(
      jsonEncode({
        'id': id,
        'method': method,
        'params': params,
        'sessionId': ?session,
      }),
    );
    final message = await answer.future.timeout(const Duration(seconds: 30));
    if (message['error'] case final Map<String, dynamic> error) {
      throw StateError('$method: ${error['message']}');
    }
    return message['result'] as Map<String, dynamic>? ?? const {};
  }

  Future<void> close() => _socket.close();
}

/// No overrides: an HTTP client that goes to the network.
class _Network extends HttpOverrides {}
