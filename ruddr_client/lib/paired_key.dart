/// The key a paired app's calls carry (S269; platform.md, *Answering as
/// you*): the token it was given at pairing, sent as a bearer header with
/// each call and stream; none while it holds none.
library;

import 'ruddr_client.dart';

/// [token] as each call's and stream's `Authorization`, for a client's
/// `authKeyProvider`.
final class PairedKey implements ClientAuthKeyProvider {
  PairedKey([String? token]) : _token = Future.value(token);

  Future<String?> _token;

  /// The token the app was given at pairing, from now on; none while it's
  /// unpaired.
  set token(String? token) => _token = Future.value(token);

  /// The token [loading] gives, as an app reads it from its keychain as it
  /// starts: each call and stream till then waits for it, so none goes out
  /// without the key it has. One that fails to load gives none.
  set loading(Future<String?> loading) =>
      _token = loading.then<String?>((token) => token, onError: (_) => null);

  @override
  Future<String?> get authHeaderValue async => switch (await _token) {
    final token? => wrapAsBearerAuthHeaderValue(token),
    null => null,
  };
}
