import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import '../machine/system_reader.dart';
import '../process_end.dart';

/// A headless Chromium the server starts for a page's pictures (S93), and
/// to shoot a state of a page's drawing (L305), the engine of the app's
/// WebView2: one tab, driven over DevTools, its window [width] by [height]
/// unless a page is opened at another size ([open]). Its profile is a
/// folder of its own under the home folder, since snap Chromium reads no hidden folder, and it's stopped by
/// its own pid, which is Chromium's browser process, its other processes
/// ending with it, and its profile removed ([stop]); one a server stopped
/// mid-picture left goes at the next server's first picture ([sweep]).
final class HeadlessChromium {
  HeadlessChromium._(this._process, this._profile);

  final Process _process;
  final Directory _profile;
  WebSocket? _socket;
  final _pending = <int, Completer<Map<String, Object?>>>{};
  final _loads = <Completer<void>>[];
  var _next = 0;
  String? _session;
  final _address = Completer<String>();

  /// The window its tab shows pages in, once set ([open]): its width and
  /// height in logical pixels, and its pixels a logical pixel.
  (int, int, double)? _window;

  /// The window a page is shown in.
  static const width = 1280;
  static const height = 800;

  /// A profile's folder's name: `ruddr-chromium-<pid>-…`, the pid the
  /// server's that started it, so [sweep] tells whose it is.
  static final _profileName = RegExp(r'^ruddr-chromium-([0-9]+)-');

  /// Removes the profiles under [home] no running server owns: those left
  /// by a server stopped mid-picture, as by an install, its browser ended
  /// with it, as [system], the system's reader, tells (S271). A profile of
  /// a server still running stays, as does one whose name names no server.
  static Future<void> sweep(
    String home, {
    required SystemReader system,
    void Function(String message)? log,
  }) async {
    try {
      await for (final entry in Directory(home).list()) {
        if (entry is! Directory) continue;
        final name = entry.path.substring(entry.path.lastIndexOf('/') + 1);
        final match = _profileName.firstMatch(name);
        if (match == null) continue;
        final owner = int.tryParse(match[1]!);
        if (owner == null || system.startOf(owner) != null) continue;
        await entry.delete(recursive: true);
        log?.call('removed $name, left by a server that ended');
      }
    } on FileSystemException catch (error) {
      log?.call('could not remove the profiles left in $home: $error');
    }
  }

  /// Starts [program], its profile under [home]; [open] waits for it to
  /// listen. Throws [ProcessException] for a program that can't start.
  static Future<HeadlessChromium> launch(
    String program, {
    required String home,
  }) async {
    final profile = await Directory(home).createTemp('ruddr-chromium-$pid-');
    final Process process;
    try {
      process = await Process.start(program, [
        '--headless=new',
        '--remote-debugging-port=0',
        '--no-first-run',
        '--no-default-browser-check',
        '--disable-gpu',
        '--disable-dev-shm-usage',
        '--disable-extensions',
        '--hide-scrollbars',
        // Colours as the app paints them, whatever the display's profile.
        '--force-color-profile=srgb',
        '--mute-audio',
        '--user-data-dir=${profile.path}',
        'about:blank',
      ]);
    } on Object {
      await profile.delete(recursive: true);
      rethrow;
    }
    final chromium = HeadlessChromium._(process, profile);
    // Its end before it listens fails an open, never the server.
    chromium._address.future.ignore();
    unawaited(process.stdout.drain<void>());
    // Chromium says where its DevTools listen as it starts.
    process.stderr
        .transform(const Utf8Decoder(allowMalformed: true))
        .transform(const LineSplitter())
        .listen(
          (line) {
            final match = RegExp(
              r'DevTools listening on (ws://\S+)',
            ).firstMatch(line);
            if (match != null && !chromium._address.isCompleted) {
              chromium._address.complete(match[1]);
            }
          },
          onError: (_) {},
          onDone: () {
            if (!chromium._address.isCompleted) {
              chromium._address.completeError(
                ProcessException(program, const [], 'ended before listening'),
              );
            }
          },
        );
    return chromium;
  }

  /// The page at [url], loaded in its [dark] or light theme, as
  /// `prefers-color-scheme`, its fonts and two frames awaited, in a window
  /// [width] by [height] logical pixels at [scale] pixels each.
  Future<void> open(
    Uri url, {
    required bool dark,
    int width = HeadlessChromium.width,
    int height = HeadlessChromium.height,
    double scale = 1,
  }) async {
    await _connected();
    final window = (width, height, scale);
    if (window != _window) {
      await _call('Emulation.setDeviceMetricsOverride', {
        'width': width,
        'height': height,
        'deviceScaleFactor': scale,
        'mobile': false,
      });
      _window = window;
    }
    await _call('Emulation.setEmulatedMedia', {
      'features': [
        {'name': 'prefers-color-scheme', 'value': dark ? 'dark' : 'light'},
      ],
    });
    final loaded = Completer<void>();
    _loads.add(loaded);
    final navigated = await _call('Page.navigate', {'url': '$url'});
    if (navigated['errorText'] case final String error when error.isNotEmpty) {
      throw HttpException(error, uri: url);
    }
    await loaded.future;
    await evaluate('document.fonts.ready.then(() => true)');
    await evaluate(
      'new Promise((done) => requestAnimationFrame(() => '
      'requestAnimationFrame(() => done(true))))',
    );
  }

  /// What [expression], run in the page, gives, its promise awaited, as
  /// JSON gives it. Throws [FormatException] when it throws.
  Future<Object?> evaluate(String expression) async {
    final result = await _call('Runtime.evaluate', {
      'expression': expression,
      'awaitPromise': true,
      'returnByValue': true,
    });
    if (result['exceptionDetails'] != null) {
      throw const FormatException('the page\'s script failed');
    }
    return (result['result'] as Map<String, Object?>?)?['value'];
  }

  /// The window as it shows the page now, as WebP at [quality].
  Future<Uint8List> picture({required int quality}) async {
    final shot = await _call('Page.captureScreenshot', {
      'format': 'webp',
      'quality': quality,
      'clip': {'x': 0, 'y': 0, 'width': width, 'height': height, 'scale': 1},
    });
    return base64Decode(shot['data'] as String);
  }

  /// The window's top left corner, [width] by [height] logical pixels, as
  /// it shows the page now, as PNG at the pixels a logical pixel it was
  /// opened at ([open]).
  Future<Uint8List> shot({required num width, required num height}) async {
    final shot = await _call('Page.captureScreenshot', {
      'format': 'png',
      'clip': {'x': 0, 'y': 0, 'width': width, 'height': height, 'scale': 1},
    });
    return base64Decode(shot['data'] as String);
  }

  /// Closes the browser as its window would, stops it by its pid, gently
  /// then not, if it doesn't end within 5 s each ([endProcess]), and
  /// removes its profile.
  Future<void> stop() async {
    final socket = _socket;
    await endProcess(
      _process,
      ask: socket == null
          ? null
          : () async => socket.add(
              jsonEncode({'id': ++_next, 'method': 'Browser.close'}),
            ),
    );
    await socket?.close();
    // Its other processes may still write there for a moment as they end,
    // even make it again: removed until it stays gone, for up to 3 s.
    final waited = Stopwatch()..start();
    while (true) {
      try {
        if (await _profile.exists()) await _profile.delete(recursive: true);
      } on FileSystemException {
        // Written as it went: once more.
      }
      await Future<void>.delayed(const Duration(milliseconds: 200));
      if (!await _profile.exists() ||
          waited.elapsed > const Duration(seconds: 3)) {
        return;
      }
    }
  }

  /// Connects to its DevTools once, and opens its tab, its window set as
  /// [open] asks.
  Future<void> _connected() async {
    if (_socket != null) return;
    final socket = _socket = await WebSocket.connect(await _address.future);
    socket.listen(
      (data) {
        final message = jsonDecode(data as String) as Map<String, Object?>;
        final id = message['id'];
        if (id is int) {
          _pending.remove(id)?.complete(message);
        } else if (message['method'] == 'Page.loadEventFired') {
          for (final loaded in _loads) {
            loaded.complete();
          }
          _loads.clear();
        }
      },
      onDone: () {
        for (final call in _pending.values) {
          call.completeError(const SocketException('DevTools closed'));
        }
        _pending.clear();
      },
    );
    final target = await _call('Target.createTarget', {'url': 'about:blank'});
    final attached = await _call('Target.attachToTarget', {
      'targetId': target['targetId'],
      'flatten': true,
    });
    _session = attached['sessionId'] as String;
    await _call('Page.enable');
  }

  /// Calls [method], in the tab once it's open, and returns its result.
  Future<Map<String, Object?>> _call(
    String method, [
    Map<String, Object?> params = const {},
  ]) async {
    final id = ++_next;
    final answer = _pending[id] = Completer<Map<String, Object?>>();
    _socket!.add(
      jsonEncode({
        'id': id,
        'method': method,
        'params': params,
        'sessionId': ?_session,
      }),
    );
    final message = await answer.future;
    if (message['error'] case final Map<String, Object?> error) {
      throw StateError('$method: ${error['message']}');
    }
    return (message['result'] as Map<String, Object?>?) ?? const {};
  }
}
