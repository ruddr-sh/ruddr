import 'dart:typed_data';

import 'package:serverpod/serverpod.dart';

/// The calls whose body is bytes of their own, as a picture's (S795).
/// Serverpod's server reads every call's body whole, as JSON, before it
/// looks for its endpoint, but for its cloud storage's. So the body of a
/// call to one of these is kept aside for its endpoint, which reads it as
/// it comes ([of]), and Serverpod goes on with an empty one: the call
/// passes its token, its gates and its timing as any other.
abstract final class RawBodies {
  static final _aside = ContextProperty<Request>('the call with its body');

  /// Leaves the bodies of [server]'s calls to the endpoint [name] unread.
  /// One refused before its endpoint heard it is heard to its end, for a
  /// caller that's still sending to read why.
  static void leave(Server server, String name) => server.addMiddleware(
    (next) => (request) async {
      if (request.url.pathSegments.firstOrNull != name) return next(request);
      _aside[request] = request;
      final answer = await next(request.copyWith(body: Body.empty()));
      if (!request.body.isRead) await request.read().drain<void>();
      return answer;
    },
  );

  /// The body of [session]'s call, once.
  static Stream<Uint8List> of(Session session) =>
      _aside.get(session.request!).read();
}
