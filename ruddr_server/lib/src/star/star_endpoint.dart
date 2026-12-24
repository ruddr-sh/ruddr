import 'package:serverpod/serverpod.dart';

import '../generated/protocol.dart';
import '../pairing/pairing.dart' show Pairing;
import '../services.dart';

/// Your star for Ruddr on GitHub (S642; stars.md): whether the app may ask
/// you for it, the star itself, and the ask's end. A star is the one write
/// to GitHub as you outside Post (stars.md, What it writes).
class StarEndpoint extends Endpoint {
  /// Yours alone (S446; SPEC §15): every call takes a paired app's token,
  /// as Serverpod's dispatch checks it; an agent's is refused there, so no
  /// agent stars Ruddr as you.
  @override
  Set<Scope> get requiredScopes => {Pairing.owner};

  /// Whether Ruddr asks you for a star now, then again at each change.
  Stream<StarAsk> watch(Session session) => RuddrServices.star.watch();

  /// Stars Ruddr as the login this machine's `gh` has, by your click: what
  /// came of it. Starred once, it's never asked again.
  ///
  /// Throws [AgentException] `unavailable` while GitHub can't be reached or
  /// its rate limit holds every call: nothing went, and the ask stands.
  Future<StarOutcome> give(Session session) => RuddrServices.star.give();

  /// Ends the ask for good, by its card's ✕ or once its button opened
  /// Ruddr's page on GitHub: kept by the server, so a reinstalled app
  /// doesn't ask again.
  Future<void> close(Session session) => RuddrServices.star.close();
}
