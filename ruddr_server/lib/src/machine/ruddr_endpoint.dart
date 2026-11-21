import 'package:serverpod/serverpod.dart';

/// What the server is, by name, for an app that looks for it on this
/// machine's ports (A121): the server that names itself `ruddr` is Ruddr's,
/// and another one on a port of them is never taken for it. It takes no
/// token and reads nothing, as `changes.list` takes none.
class RuddrEndpoint extends Endpoint {
  /// The server's name, `ruddr`, as the app's `answersAsRuddr` reads it.
  Future<String> identify(Session session) async => 'ruddr';
}
