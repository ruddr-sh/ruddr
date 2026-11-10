import 'dart:convert';

import '../generated/protocol.dart';
import '../hc/terminal.dart';

/// The `PermissionRequest` hook's labels (SPEC §7.4, §8.4): the request it
/// asks, the server's reply, and what the hook did with it.
const askPrefix = 'ruddr.ask.';
const replyPrefix = 'ruddr.reply.';
const ackPrefix = 'ruddr.ack.';

/// A deny's reason (S55), beside its reply: what Claude reads in place of
/// the hook's own words.
const whyPrefix = 'ruddr.why.';

/// The label that answers the ask [id] on [terminal], beside the ask: a hook
/// from before the rename to Ruddr that still runs waits on
/// `command.reply.<id>`.
String replyLabel(HcTerminal terminal, String id) =>
    terminal.formerLabels.contains('$askPrefix$id')
    ? '${formerLabelPrefix}reply.$id'
    : '$replyPrefix$id';

/// The label that carries a deny's reason for the ask [id] on [terminal],
/// beside its reply ([replyLabel]).
String whyLabel(HcTerminal terminal, String id) =>
    terminal.formerLabels.contains('$askPrefix$id')
    ? '${formerLabelPrefix}why.$id'
    : '$whyPrefix$id';

/// The server's answer to Claude's own dialog at a turn,
/// `ruddr.dialog.<turn>=allow|deny`, set before its key is pressed (§10).
const dialogPrefix = 'ruddr.dialog.';

/// How long hc must report Claude blocked on a permission with no ask
/// before its own dialog shows, by default. hc names the action about 30 ms
/// before the hook's ask lands (SPEC Appendix A), so a dialog card shown at
/// once would flash before every Allow? card.
const defaultDialogAfter = Duration(seconds: 2);

/// How long the agent must have been out of `blocked`, with no ack, before
/// an ask is one it moved past, by default (§10): an answer typed in
/// Claude's TUI kills the hook, whose ask stays.
const defaultMovedPastAfter = Duration(seconds: 2);

/// The id of Claude's own dialog on terminal [address] at hc turn [turn]: a
/// new dialog is a new turn, so a late answer can't reach it (§10).
String dialogId(String address, int turn) => 'dialog:$address:$turn';

/// The terminal and turn the dialog id [id] names, or null when it isn't
/// one.
({String address, int turn})? dialogOf(String id) {
  final match = RegExp(r'^dialog:([^:]+):(\d+)$').firstMatch(id);
  if (match == null) return null;
  final turn = int.tryParse(match[2]!);
  return turn == null ? null : (address: match[1]!, turn: turn);
}

/// [terminal]'s pending approvals at [now] (SPEC §10), oldest first: one
/// per `ruddr.ask.<id>` label the agent hasn't moved past
/// ([askMovedPast]), and Claude's own dialog while hc reports it blocked on
/// a permission with no ask pending, once that has lasted [dialogAfter]
/// ([dialogFrom]). A finished terminal asks nothing.
List<ApprovalRequest> approvalsOf(
  HcTerminal terminal, {
  required DateTime now,
  required Duration dialogAfter,
  Duration movedPastAfter = defaultMovedPastAfter,
}) {
  if (!terminal.live) return const [];
  final asks = [
    for (final MapEntry(:key, :value) in terminal.labels.entries)
      if (key.startsWith(askPrefix) && key.length > askPrefix.length)
        if (!askMovedPast(
          terminal,
          key.substring(askPrefix.length),
          now: now,
          after: movedPastAfter,
        ))
          _askOf(terminal, key.substring(askPrefix.length), value),
  ]..sort(_byTime);
  if (asks.isNotEmpty) return asks;
  final from = dialogFrom(terminal, dialogAfter);
  if (from == null || now.isBefore(from)) return const [];
  final status = terminal.status!;
  final action = RegExp(
    r'^approve ([^:]+):\s*(.*)$',
  ).firstMatch(status.msg ?? '');
  return [
    ApprovalRequest(
      id: dialogId(terminal.address, terminal.turn),
      agentId: terminal.address,
      kind: ApprovalKind.dialog,
      tool: action?[1] ?? '?',
      summary: action?[2] ?? status.msg ?? '',
      requestedAt: _at(terminal.statusMs ?? terminal.createdMs),
    ),
  ];
}

/// When Claude's own dialog on [terminal] shows, or null while there is
/// none to show: hc must report Claude blocked on a permission, with no ask
/// pending, and the hook's newest ack mustn't be an answer Claude is still
/// taking. It shows [dialogAfter] after the status became `blocked`.
///
/// The dialog card is Claude's only: a Codex agent blocked on a permission
/// needs you through its screen (§10, §17.1).
DateTime? dialogFrom(HcTerminal terminal, Duration dialogAfter) {
  final status = terminal.status;
  if (!terminal.live ||
      terminal.labels['ruddr.agent'] != 'claude' ||
      status?.state != 'blocked' ||
      status?.kind != 'permission') {
    return null;
  }
  final labels = terminal.labels;
  if (labels.keys.any((key) => key.startsWith(askPrefix))) return null;
  final acks = [
    for (final key in labels.keys)
      if (key.startsWith(ackPrefix)) key.substring(ackPrefix.length),
  ]..sort(compareRequestIds);
  // After an answer the hook clears its ask, and Claude moves on about
  // 100 ms later; until then its ack stands for the dialog that's closing.
  if (acks.isNotEmpty && labels['$ackPrefix${acks.last}'] != 'expired') {
    return null;
  }
  return _at(terminal.statusMs ?? 0).add(dialogAfter);
}

/// Whether the agent moved past the ask [id] on [terminal] at [now]: it has
/// been out of `blocked` for [after], counted from when it last changed its
/// status word or asked, whichever came later, and no ack came (§10).
bool askMovedPast(
  HcTerminal terminal,
  String id, {
  required DateTime now,
  required Duration after,
}) {
  final at = askExpiresAt(terminal, id, after);
  return at != null && !now.isBefore(at);
}

/// When the ask [id] on [terminal] expires as one the agent moved past, if
/// it isn't blocked now; null while it is, or once the hook acked.
DateTime? askExpiresAt(HcTerminal terminal, String id, Duration after) {
  if (terminal.status?.state == 'blocked') return null;
  if (terminal.labels.containsKey('$ackPrefix$id')) return null;
  final since = terminal.statusMs ?? terminal.createdMs;
  final asked = askedAtMs(id) ?? since;
  return _at(asked > since ? asked : since).add(after);
}

/// When the hook asked [id], in milliseconds since the epoch, from the id;
/// null for an id of another shape.
int? askedAtMs(String id) => switch (_nanos(id)) {
  final nanos? => nanos ~/ 1000000,
  null => null,
};

/// The next time [terminal]'s pending approvals change with time alone,
/// after [now]: Claude's own dialog showing, or an ask the agent moved past
/// expiring. Null when nothing is due.
DateTime? approvalsChangeAt(
  HcTerminal terminal, {
  required DateTime now,
  required Duration dialogAfter,
  Duration movedPastAfter = defaultMovedPastAfter,
}) {
  if (!terminal.live) return null;
  final times = [
    ?dialogFrom(terminal, dialogAfter),
    for (final key in terminal.labels.keys)
      if (key.startsWith(askPrefix))
        ?askExpiresAt(
          terminal,
          key.substring(askPrefix.length),
          movedPastAfter,
        ),
  ].where((at) => at.isAfter(now)).toList()..sort();
  return times.firstOrNull;
}

/// Orders the hook's request ids, `a` and the nanoseconds it asked at, by
/// time; ids of another shape go by their text.
int compareRequestIds(String a, String b) {
  final (x, y) = (_nanos(a), _nanos(b));
  return x != null && y != null && x != y ? x.compareTo(y) : a.compareTo(b);
}

ApprovalRequest _askOf(HcTerminal terminal, String id, String value) {
  final Object? json;
  try {
    json = jsonDecode(value);
  } on FormatException {
    return _ask(terminal, id, tool: '?', summary: value);
  }
  final ask = json is Map ? json : const {};
  return _ask(
    terminal,
    id,
    tool: switch (ask['tool']) {
      final String tool when tool.isNotEmpty => tool,
      _ => '?',
    },
    summary: switch (ask['what']) {
      final String what => what,
      _ => '',
    },
  );
}

ApprovalRequest _ask(
  HcTerminal terminal,
  String id, {
  required String tool,
  required String summary,
}) => ApprovalRequest(
  id: id,
  agentId: terminal.address,
  kind: ApprovalKind.hook,
  tool: tool,
  summary: summary,
  requestedAt: switch (_nanos(id)) {
    final nanos? => DateTime.fromMicrosecondsSinceEpoch(
      nanos ~/ 1000,
      isUtc: true,
    ),
    null => _at(terminal.statusMs ?? terminal.createdMs),
  },
);

/// The nanoseconds since the epoch in a hook id, `a$(date +%s%N)`. A `date`
/// without `%N` leaves seconds and a literal `N`.
int? _nanos(String id) {
  final match = RegExp(r'^a(\d{1,19})(N?)$').firstMatch(id);
  final value = match == null ? null : int.tryParse(match[1]!);
  if (value == null) return null;
  return match![2]!.isEmpty ? value : value * 1000000000;
}

int _byTime(ApprovalRequest a, ApprovalRequest b) {
  final order = a.requestedAt.compareTo(b.requestedAt);
  return order != 0 ? order : compareRequestIds(a.id, b.id);
}

DateTime _at(int ms) => DateTime.fromMillisecondsSinceEpoch(ms, isUtc: true);
