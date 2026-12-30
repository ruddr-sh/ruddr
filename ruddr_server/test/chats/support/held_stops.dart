import 'dart:async';

import 'package:ruddr_server/src/agents/agent_machine.dart' as m;
import 'package:ruddr_server/src/agents/agent_rows.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:serverpod/serverpod.dart' show Session;
import 'package:test/test.dart';

import '../../agents/support/held_messages.dart' show untilHeld;
import '../../hc/support/waits.dart';
import '../../integration/test_tools/serverpod_test_tools.dart';
import 'pause_world.dart';
import 'sends.dart';

/// The sessions a server's agents write with, which hold one write of a kind
/// ([hold]), as one a busy disk is slow at, while the others go on, and take
/// none from [end] on, as once that server is killed.
final class HeldWrites {
  HeldWrites(this.builder);

  final TestSessionBuilder builder;
  bool Function<T>()? _holds;
  late Completer<void> _reached;
  late Completer<void> _released;
  var _ended = false;

  /// Holds the next action that gives a [Row], until [release]: [reached] is
  /// done once it waits. What it gives is this hold's own, for one held while
  /// another is.
  ({Future<void> reached, void Function() release}) hold<Row>() {
    _holds = <T>() => T == Row;
    final reached = _reached = Completer<void>();
    final released = _released = Completer<void>();
    addTearDown(() {
      if (!released.isCompleted) released.complete();
    });
    return (reached: reached.future, release: released.complete);
  }

  Future<void> get reached => _reached.future;

  void release() => _released.complete();

  void end() => _ended = true;

  Future<T> call<T>(Future<T> Function(Session session) action) async {
    if (_holds?.call<T>() ?? false) {
      _holds = null;
      _reached.complete();
      await _released.future;
    }
    if (_ended) throw StateError('its server was killed');
    return action(builder.build());
  }
}

/// Has [agent] come to rest, and the server of [world] stop as it types what it
/// holds for it: its typing, behind a pull of its queue, is refused as the
/// server stops, and what's held, [rows] on disk, waits again, before the stop
/// lets go of it, a write of its [writes] under way (mechanics only).
Future<void> stopsRefusing(
  PauseWorld world,
  AgentView agent, {
  required HeldWrites writes,
  required List<(String, HeldState)> rows,
}) async {
  final (:release) = await _typesBehindPull(
    world,
    agent,
    comes: () => world.status(agent.id, 'idle'),
  );
  writes.hold<Chat>();
  unawaited(
    world.agents.answersRead(agent.chatId, readTo: DateTime.now()),
  );
  await untilDone(writes.reached, 'the write under way');
  world.agents.beforeHcStops = () async {
    await release();
    await _untilRecord(
      world,
      agent,
      (record) => record.asks.any(
        (it) => it.what == m.Typing.held && it.phase == m.AskPhase.refused,
      ),
    );
    await untilHeld(writes.builder, agent.chatId, rows);
    writes.release();
  };
  await world.close();
}

/// Has [agent] come to rest, and the server of [world] stop as it marks what it
/// holds for it going in, that write of its [writes] under way: its record keeps
/// that it asked, and that nothing waits (mechanics only).
Future<void> stopsAsking(
  PauseWorld world,
  AgentView agent, {
  required HeldWrites writes,
}) async {
  writes.hold<HeldMessage>();
  await world.status(agent.id, 'idle');
  await untilDone(writes.reached, 'the message going in');
  world.agents.beforeHcStops = () async {
    // The stop lets go of what it holds first.
    await until(
      () => world.agents.heldOf(agent.chatId).isEmpty,
      what: 'the stop letting go of what it holds',
    );
    writes.release();
    await _untilRecord(
      world,
      agent,
      (record) => !record.batches.any((it) => it.open),
    );
  };
  await world.close();
}

/// Has the server of [world] killed as it types what it holds for [agent],
/// once [comes] made it, before it asked hc to: [rows] on disk are as they go
/// in, and [agent]'s record there asks for that typing, beside the ask that
/// [before] picks, when given (mechanics only).
Future<void> killedAsking(
  PauseWorld world,
  AgentView agent, {
  required HeldWrites writes,
  required Future<void> Function() comes,
  required List<(String, HeldState)> rows,
  bool Function(m.AskRec ask)? before,
}) async {
  final (:release) = await _typesBehindPull(world, agent, comes: comes);
  await _killed(
    world,
    agent,
    writes: writes,
    asks: [(ask) => ask.unhanded, ?before],
    rows: rows,
  );
  await release();
}

/// Has [agent] come to rest, and the server of [world] killed once hc refused
/// what it holds for it and its record kept that, [rows] on disk still as they
/// went in, that write of its [writes] under way. hc takes what comes after
/// (mechanics only).
Future<void> killedRefused(
  PauseWorld world,
  AgentView agent, {
  required HeldWrites writes,
  required List<(String, HeldState)> rows,
}) async {
  final (:release) = await _typesBehindPull(
    world,
    agent,
    comes: () => world.status(agent.id, 'idle'),
  );
  writes.hold<HeldMessage>();
  world.terminals.refuseSend = 'unavailable';
  await release();
  await untilDone(writes.reached, 'the message going back');
  await _killed(
    world,
    agent,
    writes: writes,
    asks: [(ask) => ask.refusedHeld && ask.form != null],
    rows: rows,
  );
  writes.release();
  world.terminals.refuseSend = null;
}

/// Has [agent] come to rest, and the server of [world] killed once hc typed what
/// it holds for it, before it answered: its record on disk still asks, and
/// [rows] stand as they went in. hc answers what comes after (mechanics only).
Future<void> killedTyped(
  PauseWorld world,
  AgentView agent, {
  required HeldWrites writes,
  required List<(String, HeldState)> rows,
}) async {
  final typed = Completer<void>();
  final answering = world.terminals.answeringSend;
  world.terminals.answeringSend = (terminal, text) async {
    world.terminals.answeringSend = answering;
    await answering?.call(terminal, text);
    typed.complete();
    await Completer<void>().future;
  };
  await world.status(agent.id, 'idle');
  await untilDone(typed.future, 'hc typing it');
  await _killed(
    world,
    agent,
    writes: writes,
    asks: [
      (ask) =>
          ask.what == m.Typing.held &&
          ask.phase == m.AskPhase.asked &&
          ask.form != null,
    ],
    rows: rows,
  );
}

/// The server of [world] killed: none of its [writes] lands from here on. What
/// the next start reads is on disk, before the kill and after it: an ask of
/// [agent]'s for each of [asks], and what's held for it, [rows].
Future<void> _killed(
  PauseWorld world,
  AgentView agent, {
  required HeldWrites writes,
  required List<bool Function(m.AskRec ask)> asks,
  required List<(String, HeldState)> rows,
}) async {
  Future<void> onDisk() async {
    await until(() async {
      final chat = await Chat.db.findById(writes.builder.build(), agent.chatId);
      final kept = AgentRows.storedOf(chat!)!.asks;
      return asks.every(kept.any);
    }, what: 'its record on disk');
    await untilHeld(writes.builder, agent.chatId, rows);
  }

  await onDisk();
  writes.end();
  await world.close();
  await onDisk();
}

/// What [world] holds for [agent] typed behind a pull of its queue, once
/// [comes] made it, until [release] ends the pull.
Future<({Future<void> Function() release})> _typesBehindPull(
  PauseWorld world,
  AgentView agent, {
  required Future<void> Function() comes,
}) async {
  final pull = await holdPull(world.agents, agent.id);
  await comes();
  await until(
    () => world.agents.unansweredIn(agent.id) > 0,
    what: 'its typing behind the pull',
  );
  return pull;
}

Future<void> _untilRecord(
  PauseWorld world,
  AgentView agent,
  bool Function(m.AgentRecord record) holds,
) => until(
  () => switch (world.agents.recordOf(agent.chatId)) {
    final record? => holds(record),
    null => false,
  },
  what: 'its record told',
);
