import 'dart:convert';

import 'package:hc_client/hc_client.dart';

import '../agents/agent_programs.dart';
import '../generated/protocol.dart';
import '../one_line.dart';

/// The `PermissionRequest` hook's labels (SPEC §7.4, §8.4): the request it
/// asks, the server's reply, and what the hook did with it.
const askPrefix = 'ruddr.ask.';
const replyPrefix = 'ruddr.reply.';
const ackPrefix = 'ruddr.ack.';

/// A deny's reason (S55), beside its reply: what Claude reads in place of
/// the hook's own words.
const whyPrefix = 'ruddr.why.';

/// The server's answer to Claude's own dialog at a turn,
/// `ruddr.dialog.<turn>=allow|deny`, set before its key is pressed (§10).
const dialogPrefix = 'ruddr.dialog.';

/// What an agent's own dialog at a turn asks, as the server read it off
/// its screen for an agent whose words to hc don't name it, as Grok's for
/// a command (S430; AgentProgram.dialogAskOn): `ruddr.asked.<turn>`, its
/// `{"tool", "summary"}`, or `{}` for a screen that named neither, or
/// that couldn't be read within [dialogReadWait]. Its card waits for it,
/// and a restart finds it.
const askedPrefix = 'ruddr.asked.';

/// How long the server waits to read a dialog's screen before its card
/// reads its words instead ([askedPrefix]).
const dialogReadWait = Duration(seconds: 2);

/// Your answer to the approval [id] as [labels] tell it, `allow` or `deny`,
/// an own dialog's or a hook's reply; null for none yet.
String? answerIn(Map<String, String> labels, String id) =>
    switch (dialogOf(id)) {
      (address: _, :final turn) => labels['$dialogPrefix$turn'],
      null => labels['$replyPrefix$id'],
    };

/// The description an agent gave the call its hook's ask [value] is about, as
/// Claude's commands have: null for none.
String? askDescription(String? value) {
  if (value == null) return null;
  try {
    return switch (jsonDecode(value)) {
      {'tool_input': {'description': final String said}} => said,
      _ => null,
    };
  } on FormatException {
    return null;
  }
}

/// What [value], an [askedPrefix] label's, names the dialog asking: its
/// tool and what it asks, or null for neither.
({String tool, String summary})? askedIn(String value) {
  try {
    return switch (jsonDecode(value)) {
      {'tool': final String tool, 'summary': final String summary} => (
        tool: tool,
        summary: summary,
      ),
      _ => null,
    };
  } on FormatException {
    return null;
  }
}

/// [asked] as an [askedPrefix] label's value.
String askedLabel(({String tool, String summary})? asked) => jsonEncode(
  asked == null ? const {} : {'tool': asked.tool, 'summary': asked.summary},
);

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
/// ([dialogFrom]), and, for an agent whose card reads its screen, once
/// the server read it ([askedPrefix]). A finished terminal asks nothing.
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
  final program = programLabelled(terminal.labels);
  // What its screen showed of its ask, for an agent whose words don't name
  // it, once read (AgentProgram.dialogAskOn; S430); else, and where its
  // screen named neither, what its words name, as its program reads them
  // (AgentProgram.dialogAskIn).
  final ({String tool, String summary})? onScreen;
  if (program?.dialogAskOn != null) {
    final read = terminal.labels['$askedPrefix${terminal.turn}'];
    if (read == null) return const [];
    onScreen = askedIn(read);
  } else {
    onScreen = null;
  }
  final asked = onScreen ?? program?.dialogAskIn(status.msg ?? '');
  return [
    ApprovalRequest(
      id: dialogId(terminal.address, terminal.turn),
      agentId: terminal.address,
      kind: ApprovalKind.dialog,
      tool: asked?.tool ?? '?',
      summary: asked?.summary ?? status.msg ?? '',
      requestedAt: _at(terminal.statusMs ?? terminal.createdMs),
    ),
  ];
}

/// [asked], [terminal]'s approvals as its labels tell them now
/// ([approvalsOf]), going on from [before], those it last listed: a
/// permission keeps the id its card came with until it went, whatever asks
/// it meanwhile (S657).
///
/// An agent's own dialog has its card once its hook stayed silent for a
/// while ([dialogFrom]), and the hook may still ask, as on a machine that
/// stalled or just woke. Its ask then takes the dialog's place, and is the
/// same permission, as the block they share tells, never the words of
/// either: it goes on as the dialog did, under its id and since the same
/// time, with the ask as its [ApprovalRequest.askId]. As that hook gives up,
/// its dialog asks again, under the id it had. Once it went, or you
/// answered it, the ask that follows it in the same block is another
/// permission, under its own id ([_isItsHooks], by [answered], the newest
/// dialog of [terminal]'s an answer went to).
List<ApprovalRequest> goingOnFrom(
  Iterable<ApprovalRequest> before,
  HcTerminal terminal,
  List<ApprovalRequest> asked, {
  DialogAnswered? answered,
}) {
  for (final was in before) {
    final dialog = dialogOf(was.id);
    if (dialog == null) continue;
    final sameBlock =
        terminal.turn == dialog.turn &&
        terminal.status?.state == 'blocked' &&
        terminal.status?.kind == 'permission';
    // The dialog, or the ask that took its place already; else, while it's
    // the dialog, the ask that comes in its place: the oldest, as an agent
    // asks for one permission at a time.
    final askId = was.askId;
    final index = asked.indexWhere(
      (now) =>
          now.id == was.id ||
          (askId == null
              ? sameBlock && _isItsHooks(terminal, was.id, now.id, answered)
              : now.id == askId),
    );
    if (index < 0) continue;
    final now = asked[index];
    return [
      ...asked.take(index),
      // The dialog you answered keeps what it asked then: what hc names in
      // its block from there on is the next permission.
      now.id == was.id &&
              askId == null &&
              _isAnswered(terminal, was.id, answered)
          ? was
          : now.copyWith(
              id: was.id,
              askId: now.id == was.id ? null : now.id,
              requestedAt: was.requestedAt,
            ),
      ...asked.skip(index + 1),
    ];
  }
  return asked;
}

/// An own dialog this server answers, by its approval's [id]: when its key
/// was pressed, or null while the answer is on its way, its label in hc and
/// no key pressed.
typedef DialogAnswered = ({String id, DateTime? keyedAt});

/// Whether the ask [askId], in the block of [terminal]'s own dialog [id],
/// is that dialog's hook's, late.
///
/// It is until your answer's key went to the dialog, which ends its
/// permission: hc may tell the agent blocked still, as it asks for the next
/// one at once. From then on only a hook that asked before the key, its
/// label landing late, is the dialog's, as the second its id names tells;
/// one of the key's own second is the next permission's, whose hook asks at
/// once, where the dialog's has been silent since before its card. A dialog
/// answered before this server started has no hook to come.
bool _isItsHooks(
  HcTerminal terminal,
  String id,
  String askId,
  DialogAnswered? answered,
) {
  if (!_isAnswered(terminal, id, answered)) return true;
  final keyedAt = answered?.id == id ? answered?.keyedAt : null;
  final asked = askedAtMs(askId);
  return keyedAt != null &&
      asked != null &&
      asked ~/ 1000 < keyedAt.millisecondsSinceEpoch ~/ 1000;
}

/// Whether your answer's key went to [terminal]'s own dialog [id], the one
/// of its turn: as this server pressed it, or, for one answered before it
/// started, as the label set before its key tells.
bool _isAnswered(HcTerminal terminal, String id, DialogAnswered? answered) =>
    answered?.id == id
    ? answered?.keyedAt != null
    : terminal.labels.containsKey('$dialogPrefix${terminal.turn}');

/// Whether the dialog [id] still asks on [terminal], its card held back
/// until the server reads what it asks off its screen ([askedPrefix];
/// S430): listed nowhere meanwhile, and not gone, as after a start, or an
/// upgrade from a server that never read it. Its own program's card reads
/// its screen, hc reports the same turn's block, and no label tells its
/// read yet.
bool dialogAwaitsItsAsk(
  HcTerminal terminal,
  String id,
  Duration dialogAfter,
) {
  final dialog = dialogOf(id);
  return dialog != null &&
      dialog.address == terminal.address &&
      dialog.turn == terminal.turn &&
      programLabelled(terminal.labels)?.dialogAskOn != null &&
      !terminal.labels.containsKey('$askedPrefix${terminal.turn}') &&
      dialogFrom(terminal, dialogAfter) != null;
}

/// When Claude's own dialog on [terminal] shows, or null while there is
/// none to show: hc must report Claude blocked on a permission, with no ask
/// pending, and the hook's newest ack mustn't be an answer Claude is still
/// taking. It shows [dialogAfter] after the status became `blocked`.
///
/// The dialog card is an agent's with an Allow? hook only, as Claude's
/// ([AgentCan.allowHook]): a Codex agent blocked on a permission needs you
/// through its screen (§10, §17.1).
DateTime? dialogFrom(HcTerminal terminal, Duration dialogAfter) {
  final status = terminal.status;
  if (!terminal.live ||
      !(programLabelled(terminal.labels)?.can.contains(AgentCan.allowHook) ??
          false) ||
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
/// it isn't in the state it holds while its hook asks now
/// (AgentProgram.askingState: Claude's blocked, Codex's working, S189);
/// null while it is, or once the hook acked.
DateTime? askExpiresAt(HcTerminal terminal, String id, Duration after) {
  final asking = programLabelled(terminal.labels)?.askingState ?? 'blocked';
  if (terminal.status?.state == asking) return null;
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

/// Orders the hook's request ids by the time each names ([_nanos]), then,
/// of one second, by the process each asked from ([_pid]); ids of another
/// shape go by their text.
int compareRequestIds(String a, String b) {
  final (x, y) = (_nanos(a), _nanos(b));
  if (x != null && y != null && x != y) return x.compareTo(y);
  final (p, q) = (_pid(a), _pid(b));
  if (p != null && q != null && p != q) return p.compareTo(q);
  return a.compareTo(b);
}

/// The process a hook id of S268's form, `a<second>p<pid>`, asked from: of
/// two asks in one second on one terminal, the later's is the higher, as
/// Claude asks one at a time, each from a hook's process of its own.
int? _pid(String id) => switch (RegExp(r'^a\d{1,10}p(\d+)$').firstMatch(id)) {
  final match? => int.tryParse(match[1]!),
  null => null,
};

/// What the hook's ask [value] holds that its server can't read (S848), as the
/// name of what it lacks, `tool_name` or `tool_input`; or null: an ask read
/// whole, one from before S268, and no JSON, as an ask cut short.
String? missingOfAsk(String value) {
  try {
    return switch (jsonDecode(value)) {
      {'tool': _} => null,
      final Map<String, Object?> ask when ask['tool_name'] is! String =>
        'tool_name',
      final Map<String, Object?> ask when ask['tool_input'] is! Map =>
        'tool_input',
      _ => null,
    };
  } on FormatException {
    return null;
  }
}

/// The ask [value] tells: the hook's input as it came (S268), the call's
/// `tool_name` and what it does, the first of its input's `command`,
/// `file_path` and `url`, on one line, its first [whatLength] characters,
/// as the hook cut it before; or, from before S268, the hook's own
/// `{tool, what}`.
ApprovalRequest _askOf(HcTerminal terminal, String id, String value) {
  final Object? json;
  try {
    json = jsonDecode(value);
  } on FormatException {
    return _ask(terminal, id, tool: '?', summary: value);
  }
  final ask = json is Map ? json : const {};
  if (ask.containsKey('tool_name')) {
    final input = ask['tool_input'];
    final what = input is Map
        ? input['command'] ?? input['file_path'] ?? input['url']
        : null;
    return _ask(
      terminal,
      id,
      tool: switch (ask['tool_name']) {
        final String tool when tool.isNotEmpty => tool,
        _ => '?',
      },
      summary: summaryLine(switch (what) {
        null => '',
        final String text => text,
        _ => jsonEncode(what),
      }, whatLength),
    );
  }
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

/// How many characters of what a call does its ask shows.
const whatLength = 160;

/// [text], what an Allow? asks, on one line, as its ask and its line keep
/// it (SPEC §6): each of its line breaks a space, its first [max]
/// characters.
String summaryLine(String text, int max) =>
    startOf(text.replaceAll('\n', ' '), max);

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

/// The nanoseconds since the epoch in a hook id: the second it asked and
/// its process, `a$(date +%s)p$$` (S268), which every `date` writes; or,
/// from before it, `a$(date +%s%N)`, where a `date` without `%N` left
/// seconds and a literal `N`.
int? _nanos(String id) {
  if (RegExp(r'^a(\d{1,10})p\d+$').firstMatch(id) case final match?) {
    return int.parse(match[1]!) * 1000000000;
  }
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
