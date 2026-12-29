import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:hc_client/hc_client.dart';

import '../generated/protocol.dart';
import '../serial.dart';
import 'agent_program.dart' show readersColumns;
import 'server_hc.dart' show terminalEnded;

/// How many bytes of a live terminal's output the app may have been sent
/// and not drawn yet before the server stops taking more (S142).
const terminalWindow = 1 << 20;

/// How many lines of hc's history a watch asks for before its first paint
/// (S228; terminal.md, *Scrolling*): as many as the app's view keeps to
/// scroll back through, its `terminalScrollback`. hc keeps them of the
/// main screen alone: a program on the alternate screen, as Claude
/// 2.1.332's fullscreen renderer is, brings its screen and nothing above.
const terminalHistory = 5000;

/// The terminal at [address], watched (S142; shell.md, The agent's live
/// terminal): hc's `terminal.attach` as [HcGateway.attach] makes it, a
/// viewer that only watches, never typing into the terminal, so the
/// agent's session never knows, with [history] lines of hc's history
/// before its first paint. Its events, as [TerminalEvent]s: the size
/// first, saying whether it's narrower than [readersColumns], then the
/// output from the history and the screen now on, raw, colours and all, a
/// new size before the output drawn at it, and the end when the program
/// ends, the last.
///
/// With [sizes], its view sizes the terminal (S228; terminal.md, *Its
/// size*): each size [view] tells goes to [sizes], which sizes the
/// terminal to the narrowest view open on it, and the watch attaches once
/// the first is in, so its history and its first paint come at that size.
/// What the view types, as the view that holds the keys (terminal/p2 A),
/// [sizes] types through the terminal's one sizer, in the order it came.
/// Without, it only watches, as for an app from before S228, and never
/// resizes or types into the terminal. A terminal with no [readers], as a
/// terminal of yours (S378; ChatTerminals), whose screen Ruddr never reads,
/// is never narrow, whatever its size.
///
/// The app tells in [view] how many of the output's bytes it has drawn,
/// in all, as it draws them. Once it has been sent [window] bytes more
/// than that, the watch takes no more output until it catches up: hc
/// holds it back, and past its own limit sends a fresh paint in place of
/// what the app missed. So a slow app never has more than [window] and
/// one output waiting for it on the server. What [view] tells of a kind
/// the server doesn't know, missing what its kind tells, or a size hc
/// can't take, is left out.
///
/// It ends when its listener cancels, as when the app's view closes or the
/// app goes, after hc let its viewer go; when the program ends; with
/// [sizes], when [view] ends before it told a size; and with an error,
/// [failure]'s of hc's when given, when the attach fails or hc's
/// connection goes, at once, though the app is behind on its output. No
/// viewer of it stays on the core, and [sizes] forgets its view.
Stream<TerminalEvent> watchTerminal(
  HcGateway gateway,
  String address, {
  required Stream<TerminalView> view,
  TerminalSizes? sizes,
  bool readers = true,
  int window = terminalWindow,
  int history = terminalHistory,
  Object Function(Object error)? failure,
}) {
  HcViewer? viewer;
  StreamSubscription<HcViewerEvent>? events;
  StreamSubscription<TerminalView>? tells;
  StreamSubscription<bool>? connection;
  Future<void>? ending;
  late final StreamController<TerminalEvent> out;
  // What it sent and what the app drew, in bytes of output; whether it
  // holds the output back for it.
  var sent = 0;
  var taken = 0;
  var holding = false;
  (int, int)? size;
  // The view, as [sizes] keeps it, and its first size in, the terminal at
  // the narrowest open view's.
  final shown = Object();
  final sized = Completer<void>();

  Future<void> end() => ending ??= () async {
    if (!sized.isCompleted) sized.complete();
    await connection?.cancel();
    await tells?.cancel();
    await events?.cancel();
    await viewer?.close();
    await sizes?.forget(address, shown);
  }();

  void finish() => unawaited(end().whenComplete(out.close));

  void fail(Object error, StackTrace stack) {
    if (out.isClosed || ending != null) return;
    out.addError(failure?.call(error) ?? error, stack);
    finish();
  }

  void tellSize(int cols, int rows) {
    if (size == (cols, rows)) return;
    size = (cols, rows);
    out.add(
      TerminalEvent(
        kind: TerminalEventKind.size,
        cols: cols,
        rows: rows,
        narrow: readers && cols < readersColumns,
      ),
    );
  }

  // Holds the output back while the app is [window] behind, else lets it go.
  void pace() {
    final behind = sent - taken >= window;
    if (behind && !holding) {
      holding = true;
      events?.pause();
    } else if (!behind && holding) {
      holding = false;
      events?.resume();
    }
  }

  void heard(TerminalView told) {
    if (ending != null) return;
    switch (told) {
      case TerminalView(kind: TerminalViewKind.drawn, drawn: final count?):
        if (count <= taken) return;
        taken = count;
        pace();
      case TerminalView(
            kind: TerminalViewKind.size,
            cols: final cols?,
            rows: final rows?,
          )
          when _fits(cols) && _fits(rows):
        final moved = sizes?.show(address, shown, cols: cols, rows: rows);
        if (moved != null && !sized.isCompleted) sized.complete(moved);
      case TerminalView(kind: TerminalViewKind.input, bytes: final bytes?):
        unawaited(sizes?.type(address, shown, Uint8List.sublistView(bytes)));
      default:
    }
  }

  void tell(HcViewerEvent event) {
    if (ending != null) return;
    switch (event) {
      case HcResize(:final cols, :final rows):
        tellSize(cols, rows);
      case HcOutput(:final bytes):
        sent += bytes.length;
        out.add(
          TerminalEvent(
            kind: TerminalEventKind.output,
            bytes: ByteData.sublistView(bytes),
          ),
        );
        pace();
      case HcEnd(:final reason, :final exitCode):
        out.add(
          TerminalEvent(
            kind: TerminalEventKind.ended,
            reason: reason,
            exitCode: exitCode,
          ),
        );
        finish();
    }
  }

  out = StreamController<TerminalEvent>(
    onListen: () async {
      tells = view.listen(
        heard,
        // An app that stops telling is one that draws no more.
        onError: (Object _) {},
        onDone: () {
          if (sizes != null && !sized.isCompleted) finish();
        },
      );
      if (sizes != null) await sized.future;
      if (ending != null) return;
      // hc's connection going ends the watch, and its view leaves [sizes],
      // while the output is held back for an app behind on it: the viewer's
      // own end comes after what it holds, which waits for the app (pace).
      connection = gateway.connectedChanges.listen((connected) {
        if (!connected) {
          fail(
            const HcUnavailableException('hc\'s connection went'),
            StackTrace.current,
          );
        }
      });
      final HcViewer attached;
      try {
        attached = await gateway.attach(address, history: history);
      } on Object catch (error, stack) {
        fail(error, stack);
        return;
      }
      viewer = attached;
      // The app went while it attached.
      if (ending != null) {
        await attached.close();
        return;
      }
      tellSize(attached.cols, attached.rows);
      events = attached.events.listen(
        tell,
        onError: fail,
        onDone: () {
          if (ending == null) finish();
        },
      );
      pace();
    },
    onPause: () => events?.pause(),
    onResume: () => events?.resume(),
    onCancel: end,
  );
  return out.stream;
}

/// What a view of [terminal] gets once its program ended before the view
/// opened, or opened again, an agent's terminal and one of yours alike
/// (S378, A627): its last screen, hc's screen and history as text at its last
/// size, then its end, why and when. One hc let go of has no screen left, and
/// gives its end alone.
///
/// Fails with [failure]'s of hc's error when given, as while hc isn't
/// connected.
Stream<TerminalEvent> endedTerminal(
  HcGateway gateway,
  HcTerminal terminal, {
  Object Function(Object error)? failure,
}) async* {
  ({String text, int cols, int rows})? last;
  try {
    last = gateway.terminals.containsKey(terminal.address)
        ? await _readLast(gateway, terminal.address)
        : null;
  } on Object catch (error) {
    // Let go of as it was read.
    if (!terminalEnded(error)) throw failure?.call(error) ?? error;
  }
  if (last != null) {
    yield TerminalEvent(
      kind: TerminalEventKind.size,
      cols: last.cols,
      rows: last.rows,
      narrow: false,
    );
    yield TerminalEvent(
      kind: TerminalEventKind.output,
      bytes: ByteData.sublistView(
        Uint8List.fromList(utf8.encode(last.text.replaceAll('\n', '\r\n'))),
      ),
    );
  }
  yield TerminalEvent(
    kind: TerminalEventKind.ended,
    reason: terminal.reason,
    exitCode: terminal.exitCode,
    endedAt: switch (terminal.finishedMs) {
      final at? => DateTime.fromMillisecondsSinceEpoch(at, isUtc: true),
      null => null,
    },
  );
}

/// The screen and history of the terminal at [address], as text, with its
/// size, as hc keeps them.
Future<({String text, int cols, int rows})> _readLast(
  HcGateway gateway,
  String address,
) async {
  final screen = await gateway.read(address, lines: terminalHistory);
  final record = await gateway.call('terminal.get', {'terminal': address});
  final fields = record is Map ? record : const {};
  return (
    text: screen.text,
    cols: fields['cols'] is int ? fields['cols'] as int : 0,
    rows: fields['rows'] is int ? fields['rows'] as int : 0,
  );
}

/// A side hc can size a terminal at, in cells.
bool _fits(int cells) => cells >= 1 && cells <= 0xffff;

/// The sizes of the views open on each agent's terminal, and the one
/// viewer that sizes it to the narrowest of them (S228; terminal.md, *Its
/// size*, terminal/p1 C): of two views, the one of fewer columns, and of
/// two as wide, the one of fewer rows, whole. hc sizes a terminal to its
/// sizing viewer that attached or resized last, so Ruddr holds one on each
/// terminal its views size, never one a view. With none left it lets it
/// go, and hc gives the terminal back its size for no viewer, 200 × 120.
///
/// What a view types goes through that viewer too (terminal/p2 A;
/// terminal.md, *Your keys reach the program as bytes*): hc gives a
/// terminal the size of the viewer that typed last, as of the one that
/// resized last, so typing through the one sizer keeps the narrowest view
/// winning.
///
/// hc's connection takes a sizing viewer with it, and each view's watch
/// ends with it: the views opened again tell their sizes, and a sizing
/// viewer attached anew sizes the terminal at the narrowest.
final class TerminalSizes {
  TerminalSizes(this.gateway, {void Function(String message)? log})
    : _log = log ?? ((_) {});

  final HcGateway gateway;
  final void Function(String message) _log;
  final _terminals = <String, _Sizing>{};

  /// Each terminal's moves, one after another.
  final _moves = KeyedSerial<String>('terminal sizes');

  /// [view] shows [address]'s terminal at [cols] × [rows], each 1 to
  /// 65535: done once the terminal is at the narrowest open view's size,
  /// or once it couldn't be, why in the log.
  Future<void> show(
    String address,
    Object view, {
    required int cols,
    required int rows,
  }) {
    (_terminals[address] ??= _Sizing()).views[view] = (cols: cols, rows: rows);
    return _move(address);
  }

  /// [view], open on [address]'s terminal, types [bytes] into it, as a
  /// terminal sends a key press or a paste, through its sizing viewer,
  /// after every move and typing given before it: done once they went to
  /// hc. A view that told no size yet, or a terminal with no sizing viewer,
  /// as one whose attach failed, types nothing.
  Future<void> type(String address, Object view, List<int> bytes) =>
      _moves.run(address, () async {
        final sizing = _terminals[address];
        if (sizing == null || !sizing.views.containsKey(view)) return;
        sizing.viewer?.input(bytes);
      });

  /// [view] no longer shows [address]'s terminal: done once the terminal
  /// is at the narrowest view left's size, or, with none, its sizing viewer
  /// let go.
  Future<void> forget(String address, Object view) {
    final sizing = _terminals[address];
    if (sizing == null || sizing.views.remove(view) == null) {
      return Future.value();
    }
    return _move(address);
  }

  /// Sizes [address]'s terminal as its views open now say.
  Future<void> _move(String address) => _moves.run(address, () async {
    final sizing = _terminals[address];
    if (sizing == null) return;
    final narrowest = sizing.narrowest;
    final viewer = sizing.viewer;
    if (narrowest == null) {
      _terminals.remove(address);
      sizing.viewer = null;
      await viewer?.close();
      return;
    }
    if (viewer != null) {
      if (sizing.at != narrowest) viewer.resize(narrowest.cols, narrowest.rows);
      sizing.at = narrowest;
      return;
    }
    final HcViewer attached;
    try {
      attached = await gateway.attach(address, size: narrowest);
    } on Object catch (error) {
      _log(
        'could not size $address at ${narrowest.cols} × ${narrowest.rows}: '
        '$error',
      );
      return;
    }
    sizing
      ..viewer = attached
      ..at = narrowest;
    // Its end, the program's or the connection's: the next move attaches
    // anew, since an ended viewer resizes nothing.
    attached.events.listen(
      null,
      onError: (Object _) {},
      onDone: () {
        if (!identical(sizing.viewer, attached)) return;
        sizing
          ..viewer = null
          ..at = null;
      },
    );
  });
}

/// The views open on one terminal, and its sizing viewer.
final class _Sizing {
  final views = <Object, ({int cols, int rows})>{};

  /// The viewer that sizes the terminal, while it lasts, and at what size.
  HcViewer? viewer;
  ({int cols, int rows})? at;

  /// The narrowest view's size, whole: null with none open.
  ({int cols, int rows})? get narrowest {
    ({int cols, int rows})? least;
    for (final size in views.values) {
      if (least == null ||
          size.cols < least.cols ||
          (size.cols == least.cols && size.rows < least.rows)) {
        least = size;
      }
    }
    return least;
  }
}
