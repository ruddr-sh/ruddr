/// How a server says that it lacks a call, for the app, which a store may
/// update days before the PC it's paired with (A642). Apart from the client's
/// main library, as the agents' CLI always comes with its own server.
library;

import 'ruddr_client.dart';

/// The server's answer that it has no [call]: it's older than the app, which
/// goes on by what that server has. The one place that tells it, whatever
/// Serverpod answers for it, so that every fallback goes by this alone.
final class ServerLacks implements Exception {
  const ServerLacks(this.call);

  /// Its endpoint and its method, as `notes.setTitle`.
  final String call;

  /// [error], what [call] failed with, a call or a stream: this where it's
  /// the server's answer that it lacks it, else [error] itself.
  ///
  /// Serverpod answers 404 where the whole endpoint is missing, 400 with a
  /// sentence of its own where the endpoint is there and the method isn't,
  /// and one not found for a stream either way.
  static Object asTold(Object error, String call) => switch (error) {
    ServerpodClientNotFound() => ServerLacks(call),
    ServerpodClientBadRequest(:final message)
        when message.contains(_noMethod) =>
      ServerLacks(call),
    _ => error,
  };

  /// The same for a call the app makes over http itself, as a picture's
  /// bytes, answered with [status] and [words]: this, or the exception that
  /// Serverpod's own calls throw for that answer.
  static Exception ofAnswer(int status, String words, String call) =>
      switch (status) {
        400 when !words.contains(_noMethod) => ServerpodClientBadRequest(words),
        400 || 404 => ServerLacks(call),
        401 => ServerpodClientUnauthorized(),
        403 => ServerpodClientForbidden(),
        500 => ServerpodClientInternalServerError(),
        _ => ServerpodClientUnknownHttpException(words, status),
      };

  /// Serverpod's words where the endpoint lacks the method
  /// (`EndpointDispatch`).
  static const _noMethod = 'Method not found in endpoint';

  @override
  String toString() => 'ServerLacks: $call';
}
