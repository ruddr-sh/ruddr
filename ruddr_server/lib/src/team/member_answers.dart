import 'dart:async';

import '../agents/agent_service.dart' show AgentService, WithSession;
import '../approvals/approval_service.dart';
import '../chats/chat_list.dart';
import '../generated/protocol.dart';
import 'member_asks.dart';
import 'team_service.dart';

/// A coordinator's two answers to its member's asks (S55): `ruddr agent
/// deny`, which denies an Allow? with a reason, and `ruddr agent forward`,
/// which puts an Allow? or a stop in Needs you with a note, where it calls
/// as its kind does. Allowing stays the owner's: no agent allows another's
/// action.
final class MemberAnswers {
  MemberAnswers({
    required this.withSession,
    required this.team,
    required this.agents,
    required this.approvals,
    required this.list,
    required this.asks,
    void Function(String message)? log,
  }) : _log = log ?? ((_) {});

  final WithSession withSession;
  final TeamService team;
  final AgentService agents;
  final ApprovalService approvals;

  /// The rail's rows: each member's Allow?s and stop now.
  final ChatList list;
  final MemberAsks asks;
  final void Function(String message) _log;

  /// How long a reason waits for an agent to leave its own dialog, after
  /// its deny's keys, before it's typed in.
  static const reasonWait = Duration(seconds: 10);

  /// Denies the caller's member [name]'s Allow? [approvalId] with
  /// [reason], under the answers' gate (SPEC §10): a hook's ask gets the
  /// deny with `Denied by your coordinator: <reason>`, which Claude reads;
  /// an agent's own dialog gets its deny's keys alone, then the reason typed
  /// in as the caller's message, once: words a dialog takes would read as
  /// yours (S684). Returns the CLI's line: `denied <name>'s <id>` once the agent
  /// took it, `answering <name>'s <id>` while hc holds the reply, or
  /// `<id> went: <its end>` when another answer came first or it went.
  ///
  /// Throws [AgentException]: `unauthorized` for a [token] of no live
  /// chat; `invalid` for no reason, or a caller that isn't [name]'s
  /// coordinator; `notFound` for no such member, or no such Allow? of its.
  Future<String> deny(
    String token,
    String name,
    String approvalId,
    String reason,
  ) async {
    if (reason.trim().isEmpty) {
      throw _invalid(
        "give the reason: agent deny $name $approvalId <<'MD'",
      );
    }
    final (:caller, :member) = await _memberOf(token, name);
    final pending = list
        .rowOf(member.id!)
        ?.pendingApprovals
        .where((approval) => approval.id == approvalId)
        .firstOrNull;
    if (pending == null) return _wentOrNone(member, name, approvalId);
    final onDialog = pending.kind == ApprovalKind.dialog;
    final answer = await approvals.answer(
      approvalId,
      allow: false,
      reason: onDialog ? null : 'Denied by your coordinator: $reason',
    );
    switch (answer.outcome) {
      case ApprovalOutcome.done:
        if (onDialog) {
          await _typeReason(
            member,
            reason,
            from: AgentService.addressOfChat(caller.id!),
          );
        }
        return 'denied $name\'s $approvalId';
      case ApprovalOutcome.answering:
        return 'answering $name\'s $approvalId';
      case ApprovalOutcome.alreadyAnswered:
        return '$approvalId went: '
            '${answer.allow ?? false ? 'allowed' : 'denied'}';
      case ApprovalOutcome.expired || ApprovalOutcome.unknown:
        return _wentOrNone(member, name, approvalId);
    }
  }

  /// Forwards the caller's member [name]'s [item] to you with [note]: its
  /// Allow?, by its id, or its stop, by the id its line gave, as `s12`.
  /// Returns the CLI's line: `forwarded <name>'s <item>`,
  /// `forwarded already`, `<item> went` for one that's over, or
  /// `<name> isn't stopped`.
  ///
  /// Throws [AgentException] as [deny]: `invalid` for no note, `notFound`
  /// for no such Allow? or stop of the member's.
  Future<String> forward(
    String token,
    String name,
    String item,
    String note,
  ) async {
    if (note.trim().isEmpty) {
      throw _invalid(
        "give the note: agent forward $name $item <<'MD'",
      );
    }
    final (caller: _, :member) = await _memberOf(token, name);
    final chatId = member.id!;
    final row = list.rowOf(chatId);
    if (_stopId.firstMatch(item) case final match?) {
      final ask = asks.stopOf(chatId, int.parse(match[1]!));
      if (ask == null) {
        if (row?.stopped == null && row?.status?.state != AgentState.blocked) {
          return '$name isn\'t stopped';
        }
        throw _notFound('$name has no stop $item');
      }
      if (!asks.isCurrent(ask)) return '$item went';
      return await asks.forward(ask, note)
          ? 'forwarded $name\'s $item'
          : 'forwarded already';
    }
    final pending = row?.pendingApprovals
        .where((approval) => approval.id == item)
        .firstOrNull;
    if (pending == null) {
      final went = await _wentOrNone(member, name, item);
      return went.startsWith('$item went') ? '$item went' : went;
    }
    var ask = asks.of(CallType.approval, item);
    if (ask == null) {
      // Not seen by the calls yet: its row first, as they keep it.
      await asks.see(chatId, member.coordinatorChatId!, [
        for (final approval in row!.pendingApprovals)
          (
            type: CallType.approval,
            item: approval.id,
            approvalId: approval.id,
            what: approval.summary.isEmpty
                ? approval.tool
                : '${approval.tool}: ${approval.summary}',
          ),
      ]);
      ask = asks.of(CallType.approval, item)!;
    }
    return await asks.forward(ask, note)
        ? 'forwarded $name\'s $item'
        : 'forwarded already';
  }

  /// A stop's id, as its line gives it.
  static final _stopId = RegExp(r'^s([1-9][0-9]*)$');

  /// The caller, [token]'s, and its member [name]: only a member's own
  /// coordinator answers its asks.
  Future<({Chat caller, Chat member})> _memberOf(
    String token,
    String name,
  ) async {
    final caller = await team.callerOf(token);
    if (caller.coordinatorChatId != null) {
      throw _invalid('only $name\'s coordinator answers its asks');
    }
    // A coordinator's names are its members'.
    return (caller: caller, member: team.chatNamed(caller, name));
  }

  /// `<id> went: <its end>` for [member]'s Allow? [approvalId] that went,
  /// as its line keeps it; `notFound` for one it never had.
  Future<String> _wentOrNone(
    Chat member,
    String name,
    String approvalId,
  ) async {
    final line = await withSession(
      (session) => ApprovalLine.db.findFirstRow(
        session,
        where: (t) =>
            t.chatId.equals(member.id!) & t.approvalId.equals(approvalId),
      ),
    );
    if (line == null) throw _notFound('$name has no Allow? $approvalId');
    return '$approvalId went: ${switch (line.end) {
      ApprovalEnd.allowed => 'allowed',
      ApprovalEnd.denied => 'denied',
      ApprovalEnd.noAnswer || ApprovalEnd.unknown || null => 'no answer',
    }}';
  }

  /// Types [reason] into [member]'s agent from [from], the coordinator's
  /// chat's address, once it left its own dialog.
  Future<void> _typeReason(
    Chat member,
    String reason, {
    required String from,
  }) async {
    final deadline = DateTime.now().add(reasonWait);
    while (true) {
      try {
        await agents.sendToChat(member.id!, reason, caller: from);
        return;
      } on AgentException catch (error) {
        if (error.kind != AgentErrorKind.blocked ||
            DateTime.now().isAfter(deadline)) {
          _log(
            'could not type the deny\'s reason into chat ${member.id}: '
            '${error.message}',
          );
          return;
        }
        await Future<void>.delayed(const Duration(milliseconds: 200));
      }
    }
  }

  static AgentException _invalid(String message) =>
      AgentException(kind: AgentErrorKind.invalid, message: message);

  static AgentException _notFound(String message) =>
      AgentException(kind: AgentErrorKind.notFound, message: message);
}
