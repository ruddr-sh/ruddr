import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import '../machine/system_reader.dart';
import '../process_end.dart';

/// A browser that ended, or never listened, with what was asked of it.
final class ChromiumEnded implements Exception {
  const ChromiumEnded(this.message);

  final String message;

  @override
  String toString() => message;
}

/// A headless Chromium the server starts for a page's pictures (S93), and
/// to shoot a state of a page's drawing (L305), the engine of the app's
/// WebView2, driven over DevTools: each page in a tab of its own ([tab]).
/// Its DevTools go by a pipe of the server's own (S958), never a port, which
/// every account of the computer could ask, and Chromium asks nobody there
/// who they are. A server that ends, however it does, ends it with the pipe.
/// Its profile is a folder of its own under the home folder, since snap
/// Chromium reads no hidden folder, and it's stopped by its own pid, which
/// is Chromium's browser process, its other processes ending with it, and
/// its profile removed ([stop]); one a server stopped mid-picture left goes
/// at the next server's first picture ([sweep]).
final class HeadlessChromium {
  HeadlessChromium._(this._process, this._profile);

  final Process _process;
  final Directory _profile;
  final _pending = <int, Completer<Map<String, Object?>>>{};
  final _tabs = <String, ChromiumTab>{};
  var _next = 0;
  var _over = false;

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

  /// Starts [program], by its full path, its profile under [home]; its first
  /// [tab] waits for it to answer. Throws [ProcessException] for a program
  /// that isn't there.
  static Future<HeadlessChromium> launch(
    String program, {
    required String home,
  }) async {
    final profile = await Directory(home).createTemp('ruddr-chromium-$pid-');
    final arguments = [
      '--headless=new',
      '--remote-debugging-pipe',
      '--no-first-run',
      '--no-default-browser-check',
      '--disable-gpu',
      '--disable-dev-shm-usage',
      '--disable-extensions',
      '--hide-scrollbars',
      // A name under `localhost` is where its server listens, 127.0.0.1, and
      // never ::1, which Chromium asks first, and where another account's
      // program could be the one that answers (S956).
      '--host-resolver-rules=MAP *.localhost 127.0.0.1',
      // A page that scrolls itself smoothly is there at once: under way, its
      // scroll could go on past the shot's own to the top (S810).
      '--disable-smooth-scrolling',
      // Colours as the app paints them, whatever the display's profile.
      '--force-color-profile=srgb',
      '--mute-audio',
      '--user-data-dir=${profile.path}',
      'about:blank',
    ];
    final Process process;
    try {
      if (!await File(program).exists()) {
        throw ProcessException(program, arguments, 'it is not there');
      }
      process = await Process.start('/bin/sh', [
        '-c',
        _onItsPipe,
        program,
        ...arguments,
      ]);
    } on Object {
      await profile.delete(recursive: true);
      rethrow;
    }
    return HeadlessChromium._(process, profile).._hears();
  }

  /// Runs a program in the shell's own place, so its pid is the process's,
  /// with what the server writes to it as its open file 3 and what it reads
  /// as its 4: where Chromium's `--remote-debugging-pipe` takes what it's
  /// asked and answers.
  static const _onItsPipe = r'exec "$0" "$@" 3<&0 4>&1 </dev/null >/dev/null';

  /// Listens to what it says: each message JSON, ended by a zero byte.
  void _hears() {
    // One that fails is told by its end.
    unawaited(_process.stdin.done.catchError((Object _) {}));
    unawaited(_process.stderr.drain<void>().catchError((Object _) {}));
    final message = BytesBuilder(copy: false);
    _process.stdout.listen(
      (bytes) {
        var from = 0;
        for (
          var end = bytes.indexOf(0);
          end >= 0;
          end = bytes.indexOf(0, from)
        ) {
          message.add(Uint8List.sublistView(bytes as Uint8List, from, end));
          _heard(utf8.decode(message.takeBytes()));
          from = end + 1;
        }
        message.add(Uint8List.sublistView(bytes as Uint8List, from));
      },
      onError: (Object _) {},
      onDone: _isOver,
    );
  }

  void _heard(String text) {
    final message = jsonDecode(text) as Map<String, Object?>;
    final id = message['id'];
    if (id is int) {
      _pending.remove(id)?.complete(message);
    } else if (message['method'] == 'Page.loadEventFired') {
      _tabs[message['sessionId']]?._loaded();
    }
  }

  /// Its pipe closed, as its end closes it: nothing more is answered.
  void _isOver() {
    _over = true;
    const ended = ChromiumEnded('Chromium ended');
    for (final call in _pending.values) {
      call.completeError(ended);
    }
    _pending.clear();
    for (final tab in _tabs.values) {
      tab._failed(ended);
    }
    _tabs.clear();
  }

  /// Asks it [message], which it reads once it's up.
  void _asks(Map<String, Object?> message) => _process.stdin
    ..add(utf8.encode(jsonEncode(message)))
    ..add(const [0]);

  /// Done once it ended, stopped or by itself.
  Future<void> get ended =>
      _process.exitCode.then<void>((_) {}, onError: (Object _) {});

  /// A tab of its own, in a context of its own, so that it sees no other's
  /// page, storage or theme, however many are open (S810). Throws
  /// [ChromiumEnded] once it ended.
  Future<ChromiumTab> tab() async {
    final made = await _call('Target.createBrowserContext');
    final context = made['browserContextId'] as String;
    final target = await _call('Target.createTarget', {
      'url': 'about:blank',
      'browserContextId': context,
    });
    final attached = await _call('Target.attachToTarget', {
      'targetId': target['targetId'],
      'flatten': true,
    });
    final session = attached['sessionId'] as String;
    final tab = _tabs[session] = ChromiumTab._(this, context, session);
    await tab._call('Page.enable');
    // Each its window's only tab, but the browser gives one alone the focus:
    // each draws as the one in front.
    await tab._call('Emulation.setFocusEmulationEnabled', {'enabled': true});
    return tab;
  }

  /// Closes the browser as its window would, stops it by its pid, gently
  /// then not, if it doesn't end within 5 s each ([endProcess]), and
  /// removes its profile.
  Future<void> stop() async {
    await endProcess(
      _process,
      ask: () async => _asks({'id': ++_next, 'method': 'Browser.close'}),
    );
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

  /// Calls [method], in the tab [session] names when given, and returns its
  /// result.
  Future<Map<String, Object?>> _call(
    String method, [
    Map<String, Object?> params = const {},
    String? session,
  ]) async {
    if (_over) throw const ChromiumEnded('Chromium ended');
    final id = ++_next;
    final answer = _pending[id] = Completer<Map<String, Object?>>();
    _asks({
      'id': id,
      'method': method,
      'params': params,
      'sessionId': ?session,
    });
    final message = await answer.future;
    if (message['error'] case final Map<String, Object?> error) {
      throw StateError('$method: ${error['message']}');
    }
    return (message['result'] as Map<String, Object?>?) ?? const {};
  }
}

/// A tab of a [HeadlessChromium]'s, its window [width] by [height] unless a
/// page is opened at another size ([open]).
final class ChromiumTab {
  ChromiumTab._(this._browser, this._context, this._session);

  final HeadlessChromium _browser;
  final String _context;
  final String _session;
  final _loads = <Completer<void>>[];

  /// The window it shows pages in, once set ([open]): its width and height
  /// in logical pixels, and its pixels a logical pixel.
  (int, int, double)? _window;

  /// The window a page is shown in.
  static const width = 1280;
  static const height = 800;

  /// The page at [url], loaded in its [dark] or light theme, as
  /// `prefers-color-scheme`, its fonts and two frames awaited, in a window
  /// [width] by [height] logical pixels at [scale] pixels each.
  Future<void> open(
    Uri url, {
    required bool dark,
    int width = ChromiumTab.width,
    int height = ChromiumTab.height,
    double scale = 1,
  }) async {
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
    // Its browser's end fails the navigation first, with nobody waiting here.
    final loaded = Completer<void>()..future.ignore();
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

  /// Closes it, with all its context kept.
  Future<void> close() async {
    _browser._tabs.remove(_session);
    await _browser._call('Target.disposeBrowserContext', {
      'browserContextId': _context,
    });
  }

  Future<Map<String, Object?>> _call(
    String method, [
    Map<String, Object?> params = const {},
  ]) => _browser._call(method, params, _session);

  void _loaded() {
    for (final loaded in _loads) {
      loaded.complete();
    }
    _loads.clear();
  }

  void _failed(ChromiumEnded ended) {
    for (final loaded in _loads) {
      loaded.completeError(ended);
    }
    _loads.clear();
  }
}
