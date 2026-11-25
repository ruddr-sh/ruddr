import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/machine/provider_accounts.dart'
    show TokenCheck;
import 'package:ruddr_server/src/machine/subscriptions.dart';
import 'package:serverpod/serverpod.dart' show Session;
import 'package:test/test.dart';

import '../../integration/test_tools/serverpod_test_tools.dart';

/// Claude's subscriptions besides Main as the server keeps them (S203),
/// on [builder]'s database, none kept before it, each token checked by
/// [check], none when not given, as on a machine with no Claude to check
/// one; its log in [log]. Closed, and its rows gone, after the test or
/// group that started it.
Future<Subscriptions> keptSubscriptions(
  TestSessionBuilder builder, {
  Future<TokenCheck> Function(String token)? check,
  List<String>? log,
  DateTime Function()? now,
}) async {
  Future<void> cleared() => ClaudeSubscription.db.deleteWhere(
    builder.build(),
    where: (t) => t.id.notEquals(null),
  );
  await cleared();
  addTearDown(cleared);
  final subscriptions = Subscriptions(
    withSession: <T>(Future<T> Function(Session session) action) =>
        action(builder.build()),
    check: check,
    now: now,
    log: log?.add,
  );
  await subscriptions.start();
  addTearDown(subscriptions.close);
  return subscriptions;
}

/// The store as a server starting again reads it from [builder]'s
/// database, nothing cleared first, each token added from now checked by
/// [check], none when not given. Closed after the test or group that
/// started it.
Future<Subscriptions> keptAgain(
  TestSessionBuilder builder, {
  Future<TokenCheck> Function(String token)? check,
}) async {
  final again = Subscriptions(
    withSession: <T>(Future<T> Function(Session session) action) =>
        action(builder.build()),
    check: check,
  );
  await again.start();
  addTearDown(again.close);
  return again;
}
