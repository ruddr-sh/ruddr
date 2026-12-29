import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/machine/provider_accounts.dart';
import 'package:test/test.dart';

import '../agents/support/timer_gate.dart';
import '../contract/support/kit.dart';
import '../contract/support/player.dart';
import '../hc/support/waits.dart';
import '../projects/support/folders.dart' show scratchFolder;

/// Codex's login's status (S384; other-agents.md, Version, log in): `codex
/// login status`, which starts no session, answering on its error output
/// as Codex 0.169 did (S384's probe): "Logged in using ChatGPT" and 0, or
/// "Not logged in" and 1, a warning of its own before it in a folder it
/// can't write. Its program here is a stand-in that prints those words,
/// or its kit's player, as its live run recorded it answering (S542).
void main() {
  /// The server's login reads, Codex's run as [script], each waited for
  /// [wait] when given, else as the server waits (mechanics only).
  ProviderAccounts codexAnswering(String script, {Duration? wait}) {
    final accounts = ProviderAccounts(
      logins: {
        AgentKind.codex: ['/bin/sh', '-c', script],
      },
      wait: wait,
    );
    addTearDown(accounts.close);
    return accounts;
  }

  /// The server's login reads, Codex's run as its kit's [recording] plays
  /// it (mechanics only).
  ProviderAccounts codexPlaying(String recording) {
    final accounts = ProviderAccounts(
      logins: {AgentKind.codex: Player(Kit.named('codex')).program(recording)},
    );
    addTearDown(accounts.close);
    return accounts;
  }

  test(
    'Given Codex\'s login status as its kit recorded it logged in, '
    'when the server reads it, '
    'then it\'s in, with no time it runs out.',
    () async {
      final accounts = codexPlaying('login/logged_in.jsonl');

      final status = await accounts.loginStatus(AgentKind.codex);

      expect((status?.loggedIn, status?.expiresAt), (true, null));
    },
  );

  test(
    'Given Codex\'s login status as its kit recorded it logged out, '
    'when the server reads it, '
    'then it\'s out.',
    () async {
      final accounts = codexPlaying('login/logged_out.jsonl');

      final status = await accounts.loginStatus(AgentKind.codex);

      expect(status?.loggedIn, isFalse);
    },
  );

  test(
    'Given Codex\'s login status saying "Logged in using ChatGPT" and ending with 0, '
    'when the server reads it, '
    'then it\'s in, with no time it runs out.',
    () async {
      final accounts = codexAnswering(
        'echo "Logged in using ChatGPT" >&2; exit 0',
      );

      final status = await accounts.loginStatus(AgentKind.codex);

      expect((status?.loggedIn, status?.expiresAt), (true, null));
    },
  );

  test(
    'Given Codex\'s login status warning that it made no PATH aliases, then saying "Not logged in" and ending with 1, '
    'when the server reads it, '
    'then it\'s out.',
    () async {
      final accounts = codexAnswering(
        'echo "WARNING: proceeding, even though we could not create PATH '
        'aliases: made-up" >&2; echo "Not logged in" >&2; exit 1',
      );

      final status = await accounts.loginStatus(AgentKind.codex);

      expect(status?.loggedIn, isFalse);
    },
  );

  test(
    'Given Codex\'s login status saying "Error checking login status: made-up" and ending with 1, '
    'when the server reads it, '
    'then the read fails with those words, telling neither.',
    () async {
      final accounts = codexAnswering(
        'echo "Error checking login status: made-up" >&2; exit 1',
      );
      Object? failed;

      try {
        await accounts.loginStatus(AgentKind.codex);
      } on AccountException catch (error) {
        failed = error.message;
      }

      expect(
        failed,
        'Codex\'s login status ended with 1: '
        'Error checking login status: made-up',
      );
    },
  );

  test(
    'Given Codex\'s login status that never ends, and the server waiting 1 s for a read, '
    'when the server reads it, '
    'then the read fails as Codex didn\'t answer within 1 s.',
    () async {
      final ran = File('${await scratchFolder('codex')}/ran');
      final second = TimerGate(const Duration(seconds: 1));
      final accounts = codexAnswering(
        ': > ${ran.path}; exec tail -f /dev/null',
        wait: second.delay,
      );

      final reading = second.run(() async {
        try {
          await accounts.loginStatus(AgentKind.codex);
          return null;
        } on AccountException catch (error) {
          return error.message;
        }
      });
      // Its second passes once it runs, however late this machine starts it
      // (S800).
      await until(
        () => second.pending && ran.existsSync(),
        what: 'Codex\'s login status to run',
      );
      second.fire();
      final failed = await untilDone(reading, 'Codex\'s login read to end');

      expect(failed, 'Codex didn\'t answer within 1 s');
    },
  );
}
