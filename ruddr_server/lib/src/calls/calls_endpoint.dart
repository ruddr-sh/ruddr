import 'package:serverpod/serverpod.dart';

import '../generated/protocol.dart';
import '../services.dart';
import '../pairing/pairing.dart' show Pairing;

/// The calls (SPEC §12.3, §24; S51): each call made while an app watches,
/// shown as where it is says.
class CallsEndpoint extends Endpoint {
  /// Yours alone (S446; SPEC §15): every call and stream takes a paired
  /// app's token, as Serverpod's dispatch checks it.
  @override
  Set<Scope> get requiredScopes => {Pairing.owner};

  /// Each call while the app watches, from [place], where it is: it sends
  /// one at once, at each change and every 60 s. No snapshot.
  Stream<CallEvent> watch(Session session, Stream<AppPlace> place) =>
      RuddrServices.calls.watch(place, app: Pairing.appOf(session));

  /// The newest call of [type] on chat [chatId], of [decisionId] or
  /// [approvalId] when its push named one; null for none. An Android
  /// phone's Ruddr from before A576 reads its notification's words here;
  /// one since shows those its push carries.
  Future<CallView?> read(
    Session session,
    int chatId,
    CallType type,
    int? decisionId,
    String? approvalId,
  ) => RuddrServices.calls.read(
    chatId,
    type,
    decisionId: decisionId,
    approvalId: approvalId,
  );

  /// Which of [calls], by their rows, wait for you no more (A650): a phone
  /// asks it of the notifications it shows, and takes those down. One the
  /// server doesn't know, or can't tell of yet as it starts, isn't among
  /// them.
  Future<List<int>> over(Session session, List<int> calls) =>
      RuddrServices.calls.over(calls);
}
