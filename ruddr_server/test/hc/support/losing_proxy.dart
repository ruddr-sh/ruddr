import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:command_server/src/hc/frame.dart';

/// A Unix socket in front of a core that passes every connection through
/// whole, except that it loses hc's answer to the first `terminal.run`
/// (SPEC §12.3): from that call on it holds back what the core sends, and
/// when the core answers it, closes the connection instead, so the server
/// never hears the answer, nor the events before it. Later connections
/// pass through whole.
final class LosingProxy {
  LosingProxy._(this._folder, this.socketPath, this._coreSocket);

  /// Starts a proxy for the core at [coreSocket].
  static Future<LosingProxy> start(String coreSocket) async {
    // A Unix socket path holds at most 107 bytes.
    final folder = await Directory('/dev/shm').createTemp('px.');
    final proxy = LosingProxy._(folder, '${folder.path}/p.sock', coreSocket);
    proxy._server = await ServerSocket.bind(
      InternetAddress(proxy.socketPath, type: InternetAddressType.unix),
      0,
    );
    proxy._server!.listen(proxy._accept);
    return proxy;
  }

  final Directory _folder;
  final String _coreSocket;

  /// Where the server connects instead of the core.
  final String socketPath;

  ServerSocket? _server;
  final _sockets = <Socket>[];
  var _armed = true;
  final _lost = Completer<void>();

  /// Completes once the proxy lost an answer.
  Future<void> get lost => _lost.future;

  Future<void> _accept(Socket client) async {
    final Socket core;
    try {
      core = await Socket.connect(
        InternetAddress(_coreSocket, type: InternetAddressType.unix),
        0,
      );
    } on SocketException {
      client.destroy();
      return;
    }
    _sockets.addAll([client, core]);
    // A write to a peer that reset fails through done: the proxy closes
    // both ends anyway.
    for (final socket in [client, core]) {
      unawaited(socket.done.then<void>((_) {}, onError: (Object _) {}));
    }
    final losing = _armed;
    _armed = false;
    if (!losing) {
      client.listen(core.add, onDone: core.destroy, onError: (_) {});
      core.listen(client.add, onDone: client.destroy, onError: (_) {});
      return;
    }
    int? runId;
    final fromClient = _Reader();
    client.listen(
      (chunk) {
        core.add(chunk);
        for (final message in fromClient.messages(chunk)) {
          if (runId == null && message['method'] == 'terminal.run') {
            runId = message['id'] as int?;
          }
        }
      },
      onDone: core.destroy,
      onError: (_) {},
    );
    final fromCore = _Reader();
    core.listen(
      (chunk) {
        if (_lost.isCompleted) return;
        if (!fromCore.framed) {
          // The hello answer and any frames after it in this chunk.
          final before = fromCore.plainLength;
          final frames = fromCore.frames(chunk);
          client.add(chunk.sublist(0, fromCore.plainLength - before));
          _pass(client, core, frames, runId);
          return;
        }
        _pass(client, core, fromCore.frames(chunk), runId);
      },
      onDone: client.destroy,
      onError: (_) {},
    );
  }

  /// Passes [frames] to [client] until the call [runId] goes out; then
  /// holds them back, and closes the connection at its answer.
  void _pass(Socket client, Socket core, List<HcFrame> frames, int? runId) {
    for (final frame in frames) {
      if (runId == null) {
        client.add(frame.encode());
        continue;
      }
      if (frame.channel == 0 && frame.kind == HcFrameKind.data) {
        final message = jsonDecode(utf8.decode(frame.payload));
        if (message is Map && message['id'] == runId) {
          if (!_lost.isCompleted) _lost.complete();
          client.destroy();
          core.destroy();
          return;
        }
      }
    }
  }

  Future<void> stop() async {
    await _server?.close();
    for (final socket in _sockets) {
      socket.destroy();
    }
    await _folder.delete(recursive: true);
  }
}

/// One side's bytes: a plain hello line, then frames.
final class _Reader {
  final _plain = BytesBuilder(copy: false);
  final _decoder = HcFrameDecoder();
  var framed = false;
  var plainLength = 0;

  /// The frames [chunk] completes, after the hello line.
  List<HcFrame> frames(Uint8List chunk) {
    var bytes = chunk;
    if (!framed) {
      final newline = bytes.indexOf(0x0a);
      if (newline < 0) {
        _plain.add(bytes);
        plainLength += bytes.length;
        return const [];
      }
      _plain.add(Uint8List.sublistView(bytes, 0, newline + 1));
      plainLength += newline + 1;
      framed = true;
      bytes = Uint8List.sublistView(bytes, newline + 1);
    }
    return _decoder.add(bytes);
  }

  /// The JSON-RPC messages on channel 0 that [chunk] completes.
  Iterable<Map<String, Object?>> messages(Uint8List chunk) sync* {
    for (final frame in frames(chunk)) {
      if (frame.channel != 0 || frame.kind != HcFrameKind.data) continue;
      final message = jsonDecode(utf8.decode(frame.payload));
      if (message is Map) yield message.cast<String, Object?>();
    }
  }
}
