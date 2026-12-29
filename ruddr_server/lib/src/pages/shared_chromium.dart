import 'dart:async';

import '../machine/system_reader.dart';
import '../timing/call_timing.dart';
import 'headless_chromium.dart';

/// The one Chromium the server draws pages in (S810): it starts for the
/// first drawing that comes, serves those that come while it runs, each in
/// a tab of its own ([HeadlessChromium.tab]), and stops once none came for
/// [rests], so that nothing stays running between them.
///
/// - **[atOnce] at a time,** the rest in the order they came, but for one
///   that goes ahead ([draw]).
/// - **A browser that ends, or in which a drawing runs past [deadline],
///   takes no other:** those in it end with it or go on in it, it stops
///   after the last of them, and the next drawing starts another.
final class SharedChromium {
  SharedChromium({
    required this.program,
    required this.home,
    required this.system,
    required this.deadline,
    this.rests = const Duration(seconds: 20),
    Timer Function(Duration after, void Function() then)? timer,
    void Function(String message)? log,
  }) : _timer = timer ?? Timer.new,
       _log = log ?? ((_) {});

  /// Chromium's program.
  final String program;

  /// The folder each browser's profile goes in.
  final String home;

  /// The system's reader, which tells whose profiles were left (S271).
  final SystemReader system;

  /// The most a drawing may take from its turn on, Chromium's start
  /// included.
  final Duration deadline;

  /// How long the browser waits for another drawing before it stops.
  final Duration rests;

  final Timer Function(Duration after, void Function() then) _timer;
  final void Function(String message) _log;

  /// How many drawings are made at once: each its own page, whose memory
  /// and work the machine has for your agents too.
  static const atOnce = 3;

  /// Those waiting for their turn, in the order they came.
  final _waiting = <_Drawing>[];
  var _drawing = 0;

  /// The browser the next drawing goes to; none while none runs.
  _Browser? _browser;
  Timer? _resting;

  /// The browsers being stopped.
  final _stopping = <Future<void>>{};

  /// The profiles left under [home] by servers that ended mid-picture,
  /// removed before the first browser starts ([HeadlessChromium.sweep]).
  Future<void>? _swept;

  /// Done once nothing is drawn and the last browser stopped, once closed.
  Completer<void>? _closed;

  /// What [work] makes in a tab of its own, once its turn comes: ahead of
  /// those waiting while [ahead] says so, as asked each time a turn is
  /// given. How long it waits counts as its call's wait for the lock
  /// `page pictures`.
  ///
  /// Throws [TimeoutException] for one not made within [deadline], and
  /// [ChromiumEnded] for one whose browser ended, or that waited as
  /// [close] came.
  Future<T> draw<T>(
    Future<T> Function(ChromiumTab tab) work, {
    bool Function()? ahead,
  }) {
    if (_closed != null) return Future.error(_stops);
    final done = Completer<T>();
    final waited = Stopwatch()..start();
    // Run in the zone it was asked in: the waiting call's own.
    final zone = Zone.current;
    _waiting.add((
      ahead: ahead ?? () => false,
      make: () => zone.run(() async {
        CallTiming.addLock('page pictures', waited.elapsed);
        try {
          done.complete(await _made(work));
        } on Object catch (error, stack) {
          done.completeError(error, stack);
        }
      }),
      drop: () => done.completeError(_stops),
    ));
    _next();
    return done.future;
  }

  static const _stops = ChromiumEnded('Ruddr\'s server stopped');

  /// Draws nothing from now on: those waiting are dropped, those being made
  /// waited for, and the browser stopped.
  Future<void> close() async {
    if (_closed case final closed?) return closed.future;
    final closed = _closed = Completer<void>();
    for (final drawing in _waiting) {
      drawing.drop();
    }
    _waiting.clear();
    if (_drawing == 0) _rest();
    await closed.future;
    await Future.wait(_stopping.toList());
  }

  void _next() {
    while (_drawing < atOnce && _waiting.isNotEmpty) {
      final first = _waiting.indexWhere((drawing) => drawing.ahead());
      final next = _waiting.removeAt(first < 0 ? 0 : first);
      _drawing++;
      unawaited(
        next.make().whenComplete(() {
          _drawing--;
          _next();
          if (_drawing == 0) _rest();
        }),
      );
    }
  }

  /// Nothing is drawn now: the browser stops unless another drawing comes
  /// within [rests]; at once, once closed.
  void _rest() {
    final browser = _browser;
    if (_closed case final closed?) {
      if (browser != null) _leave(browser);
      closed.complete();
    } else if (browser != null) {
      _resting = _timer(rests, () => _leave(browser));
    }
  }

  Future<T> _made<T>(Future<T> Function(ChromiumTab tab) work) async {
    _resting?.cancel();
    final browser = _browser ??= _started();
    browser.drawing++;
    ChromiumTab? tab;
    try {
      return await () async {
        final made = tab = await (await browser.launched).tab();
        return await work(made);
      }().timeout(deadline);
    } on Object catch (error) {
      if (error is TimeoutException || error is ChromiumEnded) _leave(browser);
      rethrow;
    } finally {
      // One that hangs, or whose browser ended, goes with its browser.
      tab?.close().ignore();
      if (--browser.drawing == 0 && browser.left) _stop(browser);
    }
  }

  _Browser _started() {
    final browser = _Browser(() async {
      await (_swept ??= HeadlessChromium.sweep(
        home,
        system: system,
        log: _log,
      ));
      return HeadlessChromium.launch(program, home: home);
    }());
    unawaited(
      browser.launched
          .then(
            (chromium) => chromium.ended,
            onError: (Object _) {},
          )
          .then((_) => _leave(browser)),
    );
    return browser;
  }

  /// Gives [browser] no other drawing, and stops it once those in it ended.
  void _leave(_Browser browser) {
    if (browser.left) return;
    browser.left = true;
    if (identical(_browser, browser)) _browser = null;
    if (browser.drawing == 0) _stop(browser);
  }

  void _stop(_Browser browser) {
    late final Future<void> stopping;
    stopping = browser.launched
        .then((chromium) => chromium.stop(), onError: (Object _) {})
        .catchError((Object error) => _log('could not stop Chromium: $error'))
        .whenComplete(() => _stopping.remove(stopping));
    _stopping.add(stopping);
  }
}

/// A drawing that waits for its turn: whether it goes ahead of the others,
/// what makes it, and what drops it.
typedef _Drawing = ({
  bool Function() ahead,
  Future<void> Function() make,
  void Function() drop,
});

/// A browser, started, with how many drawings are made in it, and whether
/// it takes no more.
final class _Browser {
  _Browser(this.launched);

  final Future<HeadlessChromium> launched;
  var drawing = 0;
  var left = false;
}
