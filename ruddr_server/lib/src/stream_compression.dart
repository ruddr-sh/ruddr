import 'package:serverpod/serverpod.dart';

/// [server] answering the app's permessage-deflate offer on its method
/// streams' socket (S526, S550; SPEC §5.3), at relic's defaults: a 32 KB
/// window each way, kept from message to message, and messages under 64
/// bytes sent as they are, as relic_io 2.0 agreed on dart:io's defaults.
/// relic_io 2.1 compresses only an upgrade that asks for it, and
/// Serverpod 4.2.0's socket asks for none, whatever its adapter: a
/// device's first stream of a team's long chat would go 5.35 MB, not 1.47
/// (`docs/probes/s526-stream-compression.md`). An upgrade that asks for
/// its own compression keeps it.
///
/// An upgrade that [asItIs] holds goes as Serverpod made it, with no
/// compression: on the API's port, one of this machine itself, the
/// desktop's and the agents' command's (S622), as their calls' answers go
/// (`compressAnswers`'s `asItIs`). Deflate saves them no byte on any
/// network, and it takes the server's one thread for each event it sends:
/// 120 ms of one chat's first stream, and the desktop's inflate 136 (S526).
void compressStreams(
  Server server, {
  bool Function(Request request) asItIs = _none,
}) => server.addMiddleware(
  (next) =>
      (request) async => switch (asItIs(request)) {
        true => next(request),
        false => _compressed(next)(request),
      },
);

/// No upgrade: each one asking for no compression asks for relic's
/// defaults.
bool _none(Request request) => false;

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
