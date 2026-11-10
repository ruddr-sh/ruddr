import 'package:serverpod/serverpod.dart';

import '../generated/protocol.dart';
import '../services.dart';

/// The calls (SPEC §12.3, §24; S51): each call made while an app watches,
/// shown as where it is says.
class CallsEndpoint extends Endpoint {
  /// Each call while the app watches, from [place], where it is: it sends
  /// one at once, at each change and every 60 s. No snapshot.
  Stream<CallEvent> watch(Session session, Stream<AppPlace> place) =>
      RuddrServices.calls.watch(place);

  /// The newest call of [type] on chat [chatId], of [decisionId] or
  /// [approvalId] when its push named one, as the phone's notification
  /// shows it; null for none.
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
}
