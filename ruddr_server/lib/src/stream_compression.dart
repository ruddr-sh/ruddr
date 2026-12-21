import 'package:serverpod/serverpod.dart';

/// [server] answering the app's permessage-deflate offer on its method
/// streams' socket (S526, S550; SPEC §5.3), at relic's defaults: a 32 KB
/// window each way, kept from message to message, and messages under 64
/// bytes sent as they are, as relic_io 2.0 agreed on dart:io's defaults.
/// relic_io 2.1 compresses only an upgrade that asks for it, and
/// Serverpod 4.2.0's socket asks for none, whatever its adapter: a
/// device's first stream of chat 5's records would go 5.35 MB, not 1.47
/// (`docs/probes/s526-stream-compression.md`). An upgrade that asks for
/// its own compression keeps it.
void compressStreams(Server server) => server.addMiddleware(_compressed);

/// [next]'s answers, each WebSocket upgrade that asks for no compression
/// asking for relic's defaults.
Handler _compressed(Handler next) =>
    (request) async => switch (await next(request)) {
      final WebSocketUpgrade upgrade when upgrade.compression == null =>
        WebSocketUpgrade(
          upgrade.callback,
          allowAnyOrigin: upgrade.allowAnyOrigin,
          compression: WebSocketCompression.defaults,
        ),
      final result => result,
    };
