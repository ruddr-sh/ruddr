import 'dart:async';

import 'package:hc_client/hc_client.dart';
import 'package:ruddr_server/src/agents/agent_machine.dart' as m;
import 'package:ruddr_server/src/agents/agent_service.dart';
import 'package:ruddr_server/src/chats/chat_list.dart';
import 'package:ruddr_server/src/generated/protocol.dart' show ChatListRow;
import 'package:test/test.dart' show printOnFailure;

/// How long a test waits for what it expects before it fails. A wait
/// detects a hang and measures no speed: a passing test takes no longer for
/// it, and a loaded machine never fails it. Minutes, as a land checks at a
/// load of 18 to 36 on 15 CPUs, where 30 s ran out (S253).
const hangAfter = Duration(minutes: 2);

/// How long a test watches for what must not happen: a passing run ends on
/// this wait, so it stays short, and every pass takes it whole.
const absentFor = Duration(seconds: 5);

/// What each world running now tells once a wait here runs out, by the
/// world (S627): the test that fails on it prints it, through
/// [printOnFailure], a setUpAll's too, as a wait runs in its zone.
final _tellsOnTimeout = <Object, String Function()>{};

/// Has [tell]'s words told once a wait here runs out, for [key], a world,
/// till [forgetOnTimeout] (mechanics only).
void tellOnTimeout(Object key, String Function() tell) =>
    _tellsOnTimeout[key] = tell;

/// Ends what [tellOnTimeout] began for [key].
void forgetOnTimeout(Object key) => _tellsOnTimeout.remove(key);

/// Tells what each world running now tells, for the test whose wait ran
/// out.
void _tellTimedOut() {
  for (final tell in _tellsOnTimeout.values) {
    printOnFailure(tell());
  }
}

/// The gateway's next change of type [T] that passes [where]. Call it before
/// the action that causes the change: the changes are not replayed.
Future<T> next<T extends HcChange>(
  HcGateway gateway, [
  bool Function(T change)? where,
]) => gateway.changes
    .where((change) => change is T && (where?.call(change) ?? true))
    .cast<T>()
    .first
    .timeout(
      hangAfter,
      onTimeout: () {
        _tellTimedOut();
        throw TimeoutException('waited for hc\'s next $T', hangAfter);
      },
    );

/// Waits until [condition] holds, checking again 10 ms after each check
/// ends, for up to [within]; then fails naming [what] it waited for, when
/// given. A check that reads, as a call does, has what's left of [within]
/// to answer in, so that one that never answers fails there too: as the
/// app reads a chat's page through the server, where a test's own read of
/// a server's file may see a write before the server took it (S562).
Future<void> until(
  FutureOr<bool> Function() condition, {
  Duration within = hangAfter,
  String? what,
}) async {
  final deadline = DateTime.now().add(within);
  Never late() {
    _tellTimedOut();
    throw TimeoutException(
      what == null ? 'the condition never held' : 'waited for $what',
      within,
    );
  }

  for (;;) {
    final held = condition();
    if (held is bool
        ? held
        : await held.timeout(
            deadline.difference(DateTime.now()),
            onTimeout: late,
          )) {
      return;
    }
    if (DateTime.now().isAfter(deadline)) late();
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
}

/// [future]'s value, waited for up to [within]; then fails naming [what]
/// it waited for, so a wait that never ends says which it was in seconds.
Future<T> untilDone<T>(
  Future<T> future,
  String what, {
  Duration within = hangAfter,
}) => future.timeout(
  within,
  onTimeout: () {
    _tellTimedOut();
    throw TimeoutException('waited for $what', within);
  },
);

/// The wait for chat [chatId]'s record, in [agents], to hold its terminal
/// [address] ended, the server having heard hc tell it ended, or lost,
/// followed from now: call it before the action that ends the terminal,
/// and await what it returns after, which gives the record as that end
/// left it. Its record keeps the terminal, where hc's mirror and the fleet
/// drop it once the server removes it, which it may do at once (L234,
/// L235); but only until a newer one comes, as its resume's does, since a
/// record keeps its live terminals and its newest alone (A1's retention).
/// So it reads the record as each of its moves stored it, from the record
/// as it stands now on, as the decisions' `restsFrom` does: a look after a
/// resume took the terminal's place would never see it end (S623). Fails
/// naming the terminal when no move ended it within [hangAfter].
Future<m.AgentRecord> Function() terminalEnds(
  AgentService agents,
  int chatId,
  String address,
) {
  bool holdsEnded(m.AgentRecord record) => record.terminals.any(
    (terminal) =>
        terminal.address == address && terminal.phase != m.TerminalPhase.live,
  );
  final ended = agents.until(chatId, holdsEnded, timeout: hangAfter);
  return () async => switch (await ended) {
    final record? when holdsEnded(record) => record,
    _ => throw TimeoutException(
      'waited for chat $chatId\'s record to hold $address ended',
      hangAfter,
    ),
  };
}

/// Waits until hc's mirror on [gateway] holds a terminal as [shows] wants,
/// terminal [address] when given, and returns it as it held it: what only hc
/// tells, as a terminal's labels and its turn, or a terminal before any
/// record took it. It counts from the moment it's called, as the mirror is
/// then and at each change after it, so what the mirror held and dropped
/// between two looks counts too: a label or a report may have the server end
/// its terminal at once, and the mirror drops a terminal once the server
/// removes it (L230, S739). A terminal's end is waited on its chat's record
/// instead ([terminalEnds]) (L235). Terminal [address] gone without having
/// been as wanted never will be: it fails then, saying so.
Future<HcTerminal> hcHolds(
  HcGateway gateway, {
  String? address,
  bool Function(HcTerminal terminal)? shows,
  String? what,
}) async {
  final awaited = what ?? 'hc\'s mirror to hold ${address ?? 'the terminal'}';
  final told = <HcTerminal>[];
  var gone = false;
  final changes = gateway.changes.listen((change) {
    switch (change) {
      case HcAdded(:final terminal) || HcChanged(:final terminal):
        told.add(terminal);
        if (terminal.address == address) gone = false;
      case HcResync(:final terminals):
        told.addAll(terminals.values);
      case HcRemoved(:final terminal):
        if (terminal.address == address) gone = true;
    }
  });
  HcTerminal? held() {
    final looked = [...told, ...gateway.terminals.values];
    told.clear();
    return looked
        .where((terminal) => address == null || terminal.address == address)
        .where((terminal) => shows?.call(terminal) ?? true)
        .firstOrNull;
  }

  HcTerminal? found;
  try {
    await until(() {
      found = held();
      if (found == null && gone) {
        throw StateError('waited for $awaited, and hc removed it first');
      }
      return found != null;
    }, what: awaited);
  } finally {
    await changes.cancel();
  }
  return found!;
}

/// Waits until [list]'s row of chat [chatId] reads as [reads] wants, then
/// until its record has taken what was told it by then: a row reads a
/// turn's end as its transcript tells it, and its record takes that end
/// after, so what the record decides next reads it too (L235).
Future<void> rowRead(
  ChatList list,
  int chatId,
  bool Function(ChatListRow row) reads, {
  Duration within = hangAfter,
  String? what,
}) async {
  await until(
    () {
      final row = list.rowOf(chatId);
      return row != null && reads(row);
    },
    within: within,
    what: what ?? 'chat $chatId\'s row',
  );
  await untilDone(
    list.agents.versionLinesWritten(chatId),
    'chat $chatId\'s record to take what its row read',
  );
}
