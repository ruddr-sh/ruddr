import 'dart:async';
import 'dart:typed_data';

import 'package:hc_client/hc_client.dart';

import '../generated/protocol.dart';

/// How many bytes of a live terminal's output the app may have been sent
/// and not drawn yet before the server stops taking more (S142).
const terminalWindow = 1 << 20;

/// The terminal at [address], watched (S142; shell.md, The agent's live
/// terminal): hc's `terminal.attach` as [HcGateway.attach] makes it, which
/// only watches, never typing into the terminal or resizing it, so the
/// agent's session never knows. Its events, as [TerminalEvent]s: the size
/// first, then the output from the screen now on, raw, colours and all, a
/// new size before the output drawn at it, and the end when the program
/// ends, the last.
///
/// The app tells in [drawn] how many of the output's bytes it has drawn,
/// in all, as it draws them. Once it has been sent [window] bytes more
/// than that, the watch takes no more output until it catches up: hc
/// holds it back, and past its own limit sends a fresh paint in place of
/// what the app missed. So a slow app never has more than [window] and
/// one output waiting for it on the server.
///
/// It ends when its listener cancels, as when the app's view closes or the
/// app goes, after hc let its viewer go; when the program ends; and with
/// an error, [failure]'s of hc's when given, when the attach fails or hc's
/// connection goes. No viewer of it stays on the core.
Stream<TerminalEvent> watchTerminal(
  HcGateway gateway,
  String address, {
  required Stream<int> drawn,
  int window = terminalWindow,
  Object Function(Object error)? failure,
}) {
  HcViewer? viewer;
  StreamSubscription<HcViewerEvent>? events;
  StreamSubscription<int>? acks;
  Future<void>? ending;
  late final StreamController<TerminalEvent> out;
  // What it sent and what the app drew, in bytes of output; whether it
  // holds the output back for it.
  var sent = 0;
  var taken = 0;
  var holding = false;
  (int, int)? size;

  Future<void> end() => ending ??= () async {
    await acks?.cancel();
    await events?.cancel();
    await viewer?.close();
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
      TerminalEvent(kind: TerminalEventKind.size, cols: cols, rows: rows),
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
      final HcViewer attached;
      try {
        attached = await gateway.attach(address);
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
      acks = drawn.listen(
        (count) {
          if (count <= taken) return;
          taken = count;
          pace();
        },
        // An app that stops telling is one that draws no more.
        onError: (Object _) {},
      );
      events = attached.events.listen(
        tell,
        onError: fail,
        onDone: () {
          if (ending == null) finish();
        },
      );
    },
    onPause: () => events?.pause(),
    onResume: () => events?.resume(),
    onCancel: end,
  );
  return out.stream;
}
