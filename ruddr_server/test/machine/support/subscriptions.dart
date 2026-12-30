import 'dart:async';

import 'package:ruddr_server/src/agents/launch_recipe.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/machine/login_folders.dart';
import 'package:ruddr_server/src/machine/provider_accounts.dart'
    show ProviderAccounts, TokenCheck;
import 'package:ruddr_server/src/machine/subscription_limits.dart';
import 'package:ruddr_server/src/machine/subscriptions.dart';
import 'package:serverpod/serverpod.dart' show Session;
import 'package:test/test.dart';

import '../../hc/support/waits.dart';
import '../../integration/test_tools/serverpod_test_tools.dart';

/// Claude's subscriptions besides Main as the server keeps them (S203),
/// on [builder]'s database, none kept before it, nor Main's windows
/// (S315), each token checked by [check], none when not given, as on a
/// machine with no Claude to check one; its log in [log]. Closed, and its
/// rows gone, after the test or group that started it. With [logins], a
/// subscription removed takes the folder Ruddr signed it in in (S351);
/// with [signOut], its login is signed out first (S411). [timer] times how
/// long it waits for a check (S779), a real one's when not given.
Future<Subscriptions> keptSubscriptions(
  TestSessionBuilder builder, {
  Future<TokenCheck> Function(String token)? check,
  List<String>? log,
  DateTime Function()? now,
  Timer Function(Duration after, void Function() then)? timer,
  LoginFolders? logins,
  Future<void> Function(AgentKind kind, String file)? signOut,
}) async {
  Future<void> cleared() async {
    final session = builder.build();
    await AgentSubscription.db.deleteWhere(
      session,
      where: (t) => t.id.notEquals(null),
    );
    await MainReading.db.deleteWhere(
      session,
      where: (t) => t.id.notEquals(null),
    );
  }

  await cleared();
  addTearDown(cleared);
  final subscriptions = Subscriptions(
    withSession: <T>(Future<T> Function(Session session) action) =>
        action(builder.build()),
    check: check,
    logins: logins,
    signOut: signOut,
    now: now,
    timer: timer,
    log: log?.add,
  );
  await subscriptions.start();
  addTearDown(subscriptions.close);
  return subscriptions;
}

/// Claude's subscriptions with none besides Main, as a server whose
/// database holds none has them, read from no database (mechanics only).
/// Closed after the test or group that made them.
Subscriptions mainAlone() {
  final subscriptions = Subscriptions(
    withSession: <T>(Future<T> Function(Session session) action) =>
        throw StateError('no database: Main alone'),
  );
  addTearDown(subscriptions.close);
  return subscriptions;
}

/// The store what ran out of each subscription is kept in (S219), on
/// [builder]'s database, emptied before and after the test or group that
/// made it.
Future<SubscriptionLimits> keptLimits(TestSessionBuilder builder) async {
  Future<void> cleared() => SubscriptionLimit.db.deleteWhere(
    builder.build(),
    where: (t) => t.id.notEquals(null),
  );
  await cleared();
  addTearDown(cleared);
  return SubscriptionLimits(
    withSession: <T>(Future<T> Function(Session session) action) =>
        action(builder.build()),
  );
}

/// The store as a server starting again reads it from [builder]'s
/// database, nothing cleared first, each token added from now checked by
/// [check], none when not given; its log in [log]; with [logins], as
/// [keptSubscriptions] has them. Closed after the test or group that
/// started it.
Future<Subscriptions> keptAgain(
  TestSessionBuilder builder, {
  Future<TokenCheck> Function(String token)? check,
  List<String>? log,
  DateTime Function()? now,
  LoginFolders? logins,
}) async {
  final again = Subscriptions(
    withSession: <T>(Future<T> Function(Session session) action) =>
        action(builder.build()),
    check: check,
    logins: logins,
    now: now,
    log: log?.add,
  );
  await again.start();
  addTearDown(again.close);
  return again;
}

/// Claude's login as a test has it answer the checks of its subscriptions'
/// tokens (S779): each [check] waits until the test [answers].
final class HeldClaude {
  /// Each token it was asked about, in order.
  final asked = <String>[];
  final _waiting = <Completer<TokenCheck>>[];

  Future<TokenCheck> check(String token) {
    asked.add(token);
    final answer = Completer<TokenCheck>();
    _waiting.add(answer);
    return answer.future;
  }

  /// Waits until it was asked about a token [times] times.
  Future<void> untilAsked([int times = 1]) => until(
    () => asked.length >= times,
    what: 'Claude to be asked about a token $times times',
  );

  /// Answers each check that waits with [answer].
  void answers(TokenCheck answer) {
    for (final waiting in _waiting) {
      waiting.complete(answer);
    }
    _waiting.clear();
  }
}

/// Accounts whose token check runs a Claude that takes every token, its
/// turn reporting the account's week [usedPercent] used until [weekEnds],
/// read at [now]'s. Closed after the test or group that made them.
ProviderAccounts checkReportingWeek({
  required double usedPercent,
  required DateTime weekEnds,
  DateTime Function()? now,
}) {
  final accounts = ProviderAccounts(
    checks: {
      AgentKind.claude: [
        '/bin/sh',
        '-c',
        'read -r line; printf \'%s\\n\' '
            '\'{"type":"rate_limit_event","rate_limit_info":{"status":"allowed",'
            '"unifiedWindows":{"seven_day":{"utilization":${usedPercent / 100},'
            '"resetsAt":${weekEnds.millisecondsSinceEpoch ~/ 1000}}}}}\' '
            '\'{"type":"result","subtype":"success","is_error":false,"result":"OK"}\'',
      ],
    },
    now: now,
  );
  addTearDown(accounts.close);
  return accounts;
}

/// Accounts whose token check runs a Claude that refuses every token with
/// [status], its words echoing the token it was given; their log in
/// [log]. Closed after the test or group that made them.
ProviderAccounts checkRefusing(int status, {List<String>? log}) {
  final accounts = ProviderAccounts(
    checks: {
      AgentKind.claude: [
        '/bin/sh',
        '-c',
        'read -r line; '
            'printf \'{"type":"result","is_error":true,'
            '"api_error_status":$status,"result":"Refused %s"}\\n\' '
            '"\$${LaunchRecipe.credentialVariable}"',
      ],
    },
    log: log?.add,
  );
  addTearDown(accounts.close);
  return accounts;
}
