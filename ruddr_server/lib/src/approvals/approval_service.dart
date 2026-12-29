import 'dart:async';

import 'package:hc_client/hc_client.dart';
import 'package:meta/meta.dart';

import '../agents/agent_programs.dart';
import '../agents/agent_service.dart';
import '../agents/agent_views.dart';
import '../agents/enter_pressed.dart';
import '../agents/server_hc.dart';
import '../generated/protocol.dart';
import '../server_clock.dart';
import '../timing/call_timing.dart';
import 'approval_lines.dart';
import 'pending_approvals.dart';

/// Answers the chats' approvals (SPEC §10), each at most once.
///
/// A hook's request is pending while its `ruddr.ask.<id>` label is in hc,
/// answering once the server wrote its `ruddr.reply.<id>`, and settled
/// when the hook's `ruddr.ack.<id>` says what it did. The state lives in
/// those labels, so a restarted server finds it again in the snapshot; this
/// service keeps in memory only the answers in flight and the outcomes it
/// saw, for the answers that come after.
///
/// Claude's own dialog is answered with its keys, Enter or Esc, only while
/// hc reports the agent still blocked at the turn the card showed. Its
/// answer is a label first, `ruddr.dialog.<turn>`, so a second answer to
/// that turn finds it, after a restart or a lost reply too.
///
/// It tidies the labels of the fleet's terminals: an ack once recorded (an
/// answer's only once Claude has moved on, since it holds the dialog card
/// back until then), a reply whose ask is gone, an ask the agent moved past
/// with any reply (§10), and a dialog's answer once the turn changed. An ack
/// or a dialog's answer whose Allow?'s line [lines] holds stays until its
/// end is written (S31).
final class ApprovalService {
  ApprovalService({
    required this.agents,
    this.lines,
    this.ackWait = const Duration(seconds: 10),
    this.wordsWithin = const Duration(seconds: 10),
    this.screenEvery = const Duration(milliseconds: 250),
    DateTime Function()? now,
    void Function(String message)? log,
  }) : _now = now ?? serverNow,
       _log = log ?? ((_) {});

  final AgentService agents;

  /// The lines of the Allow?s that went (S31), told of each key pressed on
  /// Claude's dialog; their ends are written before the labels they read
  /// are tidied. None without it.
  final ApprovalLines? lines;

  /// How long an answer waits for the hook's ack before it says
  /// `answering`. The hook reads replies every 300 ms.
  final Duration ackWait;

  /// How long what follows a deny's keys, its reason's words or Enter alone
  /// (AgentProgram.dialogAnswer), waits for the agent to be past its dialog
  /// ([_pastDialog]).
  final Duration wordsWithin;

  /// How often the agent's screen is read meanwhile.
  final Duration screenEvery;
  final DateTime Function() _now;
  final void Function(String message) _log;

  /// The hook's ask each approval that came as a dialog was last answered by
  /// ([_asksAs]), by its id: what tells of it once it went.
  final _askedBy = <String, String>{};

  /// Each Allow? as an answer of yours to it is taken (S642): one that went
  /// in, or that waits for its hook. A coordinator's isn't yours.
  Stream<String> get yourAnswers => _yourAnswers.stream;
  final _yourAnswers = StreamController<String>.broadcast(sync: true);

  /// The answers in flight, by approval id: the first one's.
  final _answering = <String, bool>{};

  /// Each hook reply this server wrote that hc hasn't confirmed, by
  /// approval id: taken from the moment its write went to hc, since a write
  /// whose reply is lost may have landed (§10). It stays until hc's label
  /// for it reaches the mirror, which tells from then on, or the approval
  /// ends, as it does with its terminal; only hc's refusal, or a write that
  /// never left, drops it sooner. No bound evicts one: each is a reply in
  /// flight. Each keeps its terminal's address.
  final _replied = <String, ({String address, bool allow})>{};

  /// How many replies hc hasn't confirmed this server keeps.
  @visibleForTesting
  int get unconfirmedReplies => _replied.length;

  /// What each approval this server saw end came to, by id: its answer,
  /// or null when it expired. The newest [_settledKept] only.
  final _settled = <String, bool?>{};
  static const _settledKept = 4096;
  final _waiters = <String, _Waiter>{};

  /// The labels a tidy call is removing now, as `address key`.
  final _tidying = <String>{};

  /// When each terminal's next ask expires as one its agent moved past.
  final _expiries = <String, ({DateTime at, Timer timer})>{};
  StreamSubscription<HcChange>? _changes;
  StreamSubscription<String>? _released;

  HcGateway get gateway => agents.gateway;

  /// Follows hc's labels, from the mirror as it is now, and tidies a
  /// terminal again once an Allow?'s line no longer holds its labels.
  void start() {
    _changes = gateway.changes.listen(_onChange);
    _released = lines?.released.listen((address) {
      if (gateway.terminals[address] case final terminal?) _tidy(terminal);
    });
    _onChange(HcResync(gateway.terminals));
  }

  /// Stops following hc. Answers still waiting for their ack say
  /// `answering`.
  Future<void> close() async {
    await _changes?.cancel();
    await _released?.cancel();
    for (final expiry in _expiries.values) {
      expiry.timer.cancel();
    }
    _expiries.clear();
    for (final waiter in _waiters.values.toList()) {
      waiter.finish(ApprovalOutcome.answering, waiter.allow);
    }
    await _yourAnswers.close();
  }

  /// Answers the approval [approvalId] with [allow]: Allow or Deny.
  ///
  /// The request must exist first: one that's gone is expired, however
  /// many answer it. Then the first answer wins: one that comes later, or
  /// while the first is in flight, gets `alreadyAnswered` with the first's.
  /// An answer is `done` once the hook's ack names it or the dialog's key
  /// went in, and `expired` when the hook gave up, the request is gone or
  /// moved past, or the dialog moved on. When the ack hasn't come after
  /// [ackWait] it is `answering`, and the chat stream tells when the
  /// request goes.
  ///
  /// Throws [AgentException] `unavailable` when hc can't be reached; the
  /// reply may have gone in, and the next answer finds it. So it does until
  /// hc first told the server its terminals, as while the server starts:
  /// no request is gone before then.
  ///
  /// A deny's [reason] (S55) goes to a hook's ask with it, as what Claude
  /// reads, under the same gate: only the answer that counts carries one.
  /// An agent's own dialog takes it where its keys take words, as
  /// Antigravity's does (AgentProgram.dialogAnswer); Claude's takes none.
  ///
  /// The answer goes to what asks the permission now: a dialog's, to the
  /// hook's late ask in its place ([goingOnFrom]), and so does one on its
  /// way to the dialog as that ask lands, before any key (S657).
  ///
  /// [yours], once taken, is told by [yourAnswers].
  Future<ApprovalAnswer> answer(
    String approvalId, {
    required bool allow,
    String? reason,
    bool yours = false,
  }) async {
    final answer = await _answer(approvalId, allow: allow, reason: reason);
    if (yours && !_yourAnswers.isClosed) {
      if (answer.outcome
          case ApprovalOutcome.done || ApprovalOutcome.answering) {
        _yourAnswers.add(approvalId);
      }
    }
    return answer;
  }

  Future<ApprovalAnswer> _answer(
    String approvalId, {
    required bool allow,
    required String? reason,
  }) async {
    if (!agents.gateway.synced) {
      throw AgentException(
        kind: AgentErrorKind.unavailable,
        message: 'hc hasn\'t told this server its terminals yet',
      );
    }
    var asks = _asksAs(approvalId);
    while (true) {
      final answer = await _answerAs(asks, allow: allow, reason: reason);
      final now = _asksAs(approvalId);
      if (answer.outcome != ApprovalOutcome.expired || now == asks) {
        return answer;
      }
      asks = now;
    }
  }

  /// The id the approval [id] is answered by now: its own, or that of the
  /// hook's ask that took its dialog's place ([ApprovalRequest.askId]); of
  /// one that went, the last that asked it.
  String _asksAs(String id) {
    final dialog = dialogOf(id);
    if (dialog == null) return id;
    final approval = agents.agents[dialog.address]?.pendingApprovals
        .where((approval) => approval.id == id)
        .firstOrNull;
    if (approval == null) return _askedBy[id] ?? id;
    _askedBy.remove(id);
    final askId = approval.askId;
    if (askId == null) return id;
    _askedBy[id] = askId;
    while (_askedBy.length > _settledKept) {
      _askedBy.remove(_askedBy.keys.first);
    }
    return askId;
  }

  /// Answers [approvalId], the hook's ask or the dialog that asks now, as
  /// [answer] says.
  Future<ApprovalAnswer> _answerAs(
    String approvalId, {
    required bool allow,
    required String? reason,
  }) async {
    if (_settled.containsKey(approvalId)) return _later(_settled[approvalId]);
    final dialog = dialogOf(approvalId);
    final (:told, :open) = dialog == null
        ? _askState(approvalId)
        : _dialogState(approvalId, dialog.address, dialog.turn);
    if (told != null) return told;
    if (_answering[approvalId] ?? _replied[approvalId]?.allow
        case final first?) {
      return ApprovalAnswer(
        outcome: ApprovalOutcome.alreadyAnswered,
        allow: first,
      );
    }
    _answering[approvalId] = allow;
    try {
      return dialog == null
          ? await _answerHook(approvalId, open!, allow, reason)
          : await _answerDialog(
              approvalId,
              dialog.address,
              dialog.turn,
              allow,
              reason,
            );
    } on HcUnavailableException catch (error) {
      throw AgentException(
        kind: AgentErrorKind.unavailable,
        message: error.message,
      );
    } finally {
      _answering.remove(approvalId);
    }
  }

  /// What hc's labels already tell of the hook's request [id]: how it came
  /// out, or else the terminal whose ask waits for an answer.
  ({ApprovalAnswer? told, HcTerminal? open}) _askState(String id) {
    final terminal = _holderOf(id);
    if (terminal == null) return (told: _expired, open: null);
    final labels = terminal.labels;
    if (labels['$ackPrefix$id'] case final ack?) {
      return (told: _later(_settle(id, _answerOf(ack))), open: null);
    }
    if (!terminal.live ||
        !labels.containsKey('$askPrefix$id') ||
        _movedPast(terminal, id)) {
      return (told: _expired, open: null);
    }
    if (labels['$replyPrefix$id'] case final reply?) {
      return (
        told: ApprovalAnswer(
          outcome: ApprovalOutcome.alreadyAnswered,
          allow: reply == 'allow',
        ),
        open: null,
      );
    }
    return (told: null, open: terminal);
  }

  /// What hc's labels already tell of Claude's dialog [id] on [address] at
  /// [turn]: its answer, or that it's gone; null while its card shows.
  ({ApprovalAnswer? told, HcTerminal? open}) _dialogState(
    String id,
    String address,
    int turn,
  ) {
    final terminal = gateway.terminals[address];
    if (terminal == null || !_ours(terminal)) {
      return (told: _expired, open: null);
    }
    if (terminal.labels['$dialogPrefix$turn'] case final answer?) {
      return (told: _later(_settle(id, answer == 'allow')), open: null);
    }
    if (!_showing(terminal, id)) return (told: _expired, open: null);
    return (told: null, open: terminal);
  }

  Future<ApprovalAnswer> _answerHook(
    String id,
    HcTerminal terminal,
    bool allow,
    String? reason,
  ) async {
    final waiter = _waiters[id] = _Waiter(id, terminal.address, allow);
    _replied[id] = (address: terminal.address, allow: allow);
    try {
      final HcTerminal after;
      try {
        // With its reason in the same write: the hook reads both at once.
        after = await gateway.label(terminal.address, {
          '$replyPrefix$id': allow ? 'allow' : 'deny',
          if (!allow && reason != null) '$whyPrefix$id': reason,
        });
      } on HcException catch (error) {
        // hc refused it: nothing was written.
        _replied.remove(id);
        if (error.kind == 'not_found') return _expired;
        throw AgentException(
          kind: AgentErrorKind.failed,
          message: error.message,
        );
      } on HcUnavailableException catch (error) {
        if (!error.sent) _replied.remove(id);
        rethrow;
      }
      // The call's answer may be ahead of the events: check it too.
      _check(waiter, after);
      // Waiting for its hook's ack, the call works no more (S155).
      return await CallTiming.waiting(
        () => waiter.answer.timeout(
          ackWait,
          onTimeout: () => ApprovalAnswer(
            outcome: ApprovalOutcome.answering,
            allow: allow,
          ),
        ),
      );
    } finally {
      _waiters.remove(id);
    }
  }

  Future<ApprovalAnswer> _answerDialog(
    String id,
    String address,
    int turn,
    bool allow,
    String? reason,
  ) async {
    // What hc says now: whose terminal it is, and whether the same dialog
    // still shows, before any key.
    final HcTerminal terminal;
    try {
      terminal = await gateway.get(address);
    } on HcException {
      return _expired;
    }
    if (!_ours(terminal)) return _expired;
    if (terminal.labels['$dialogPrefix$turn'] case final answer?) {
      return _later(_settle(id, answer == 'allow'));
    }
    if (!_showing(terminal, id)) return await _dialogWent(address, id);
    // Its dialog's own keys for the answer, as its program reads them off
    // its screen as it is now (S226), read before anything is written: a
    // dialog that shows no option for it takes no label and no key, and
    // its card stays for its screen. Only an agent with an Allow? hook has
    // a dialog card (dialogFrom), so its program is known.
    final program = programLabelled(terminal.labels)!;
    final String screen;
    try {
      screen = (await gateway.read(address)).text;
    } on HcException catch (error) {
      if (error.kind == 'not_found' || error.kind == 'finished') {
        return _expired;
      }
      throw _noKeys(program, allow, 'its screen can\'t be read: $error');
    }
    final answer = program.dialogAnswer(
      allow: allow,
      reason: reason,
      screen: screen,
    );
    if (answer == null) throw _noKeys(program, allow, null);
    // Its line counts the answer only once its key went (S31).
    lines?.keying(id);
    agents.dialogAnswered(address, id);
    try {
      // The answer goes in a label before its key: a second answer to this
      // turn finds it, after a restart or a lost reply too.
      final label = '$dialogPrefix$turn';
      HcTerminal written;
      try {
        written = await gateway.label(address, {
          label: allow ? 'allow' : 'deny',
        });
      } on HcUnavailableException catch (error) {
        // hc may have written it (S750), and says so if asked: then its key
        // still goes, as no answer after it would press one.
        if (!mayHaveDone(error)) rethrow;
        written = await gateway.get(address);
        if (!written.labels.containsKey(label)) rethrow;
      }
      // Again right before the key, with nothing awaited since: a key for a
      // dialog that moved on would reach the next one, and one for a
      // terminal no longer this server's would reach another's. Only the
      // race with the TUI itself remains (§10).
      final now = gateway.terminals[address];
      if (!_ours(written) ||
          !_showing(written, id) ||
          now == null ||
          !_ours(now) ||
          !_showing(now, id)) {
        _log(
          '$address: the dialog of turn $turn moved on, or its terminal '
          'left this server, before its key',
        );
        _settle(id, null);
        return await _dialogWent(address, id);
      }
      // Its dialog's own keys, as its program read them, then the words it
      // takes after them: a deny's reason, or an empty line for none
      // (AgentProgram.dialogAnswer).
      final (keys: pressing, :words) = answer;
      _settle(id, allow);
      agents.dialogAnswered(address, id, keyed: true);
      HcKeysResult? keys;
      try {
        keys = await gateway.keys(address, pressing);
        // Its line counts the answer as its key went, whatever its words do.
        lines?.keyed(id, allow: allow);
      } on HcUnavailableException catch (error) {
        // hc may have pressed them (S750): the words that wait for its
        // agent to be past its dialog, below, tell. None that go into the
        // dialog itself follow: with no key pressed, their Enter would
        // choose its marked option.
        if (!mayHaveDone(error) || words == null || program.dialogTakesWords) {
          rethrow;
        }
      }
      switch (words) {
        case null:
          break;
        // Into its dialog's own box, which the reject's keys just opened, as
        // Grok's takes your words (S317): the one input the server forces
        // into a blocked agent, your own answer to its dialog, only once
        // hc, asked again after those keys, shows that turn still blocked
        // (SPEC §10, §15); hc's `if` takes no `blocked`, so that check is
        // the guard. Out of its block, or its turn moved on, it takes no
        // more key, since Enter would choose the marked option of the
        // dialog it shows by then (S653).
        case final words when program.dialogTakesWords:
          final fresh = await gateway.get(address);
          if (keys?.turn == turn &&
              fresh.turn == turn &&
              _ours(fresh) &&
              EnterPressed.isBlocked(fresh)) {
            await gateway.call('terminal.send', {
              'terminal': address,
              'text': words,
              'force': true,
            });
          } else {
            _log(
              '$address: the dialog of turn $turn moved on after its keys, '
              'so its words were skipped, with no key',
            );
          }
        // At the question it asks once a deny took, as Antigravity's: your
        // words, as its program takes them typed (S335, S369;
        // AgentProgram.typable), or, for a deny with none, Enter alone,
        // which skips it.
        case final words when await _pastDialog(address, program):
          if (keys == null) lines?.keyed(id, allow: allow);
          if (words.isEmpty) {
            await gateway.keys(address, const ['enter']);
          } else {
            await agents.typeAnswer(address, words);
          }
        case _:
          _log(
            '$address: still at its dialog $wordsWithin after its keys, so '
            'nothing followed them',
          );
      }
      if (keys != null && keys.turn != turn) {
        _log(
          '$address: the dialog of turn $turn was answered at turn '
          '${keys.turn}',
        );
      }
    } on HcException catch (error) {
      if (error.kind == 'not_found' || error.kind == 'finished') {
        return _expired;
      }
      throw AgentException(kind: AgentErrorKind.failed, message: error.message);
    } finally {
      // A dialog that went while its key was on its way ends as it tells
      // (S499).
      lines?.keyEnded(id);
    }
    return ApprovalAnswer(outcome: ApprovalOutcome.done, allow: allow);
  }

  /// What an answer gets from the dialog [id] that hc's own word on
  /// [address] no longer shows, once hc's mirror tells it too, so that what
  /// asks in its place is known ([_asksAs]).
  Future<ApprovalAnswer> _dialogWent(String address, String id) async {
    await gateway.mirroredWhen(
      address,
      (terminal) =>
          terminal == null || !_ours(terminal) || !_showing(terminal, id),
      within: ackWait,
    );
    return _expired;
  }

  /// Whether [address]'s agent, [program]'s, is past the dialog its keys
  /// just answered, within [wordsWithin]: its screen shows that dialog no
  /// more, and hc, asked then, reports it out of `blocked`. Until both, an
  /// Enter would choose the dialog's marked option, its Yes (S653).
  Future<bool> _pastDialog(String address, AgentProgram program) async {
    final waited = Stopwatch()..start();
    while (true) {
      await gateway.mirroredWhen(
        address,
        (terminal) => !EnterPressed.isBlocked(terminal),
        within: wordsWithin - waited.elapsed,
      );
      final screen = (await gateway.read(address)).text;
      // hc's word comes last, asked after the screen: its mirror may hear
      // of a block after hc's answer to a read it came before.
      if (program.dialogAnswer(allow: true, screen: screen) == null &&
          !EnterPressed.isBlocked(await gateway.get(address))) {
        return true;
      }
      if (waited.elapsed >= wordsWithin) return false;
      await Future<void>.delayed(screenEvery);
    }
  }

  void _onChange(HcChange change) {
    switch (change) {
      case HcResync(:final terminals):
        _replied.removeWhere(
          (_, reply) => !(terminals[reply.address]?.live ?? false),
        );
        for (final terminal in terminals.values) {
          _record(terminal);
        }
        for (final waiter in _waiters.values.toList()) {
          _check(waiter, terminals[waiter.address]);
        }
        for (final terminal in terminals.values) {
          _tidy(terminal);
        }
        for (final address in _expiries.keys.toList()) {
          if (!terminals.containsKey(address)) {
            _expiries.remove(address)?.timer.cancel();
          }
        }
      case HcAdded(:final terminal) || HcChanged(:final terminal):
        if (!terminal.live) _forgetReplies(terminal.address);
        _record(terminal);
        for (final waiter in _waiters.values.toList()) {
          if (waiter.address == terminal.address) _check(waiter, terminal);
        }
        _tidy(terminal);
      case HcRemoved(:final terminal):
        _forgetReplies(terminal.address);
        _expiries.remove(terminal.address)?.timer.cancel();
        for (final waiter in _waiters.values.toList()) {
          if (waiter.address == terminal.address) _check(waiter, null);
        }
    }
  }

  /// Drops the unconfirmed replies to [address]'s requests: their approvals
  /// ended with its program, or its terminal went.
  void _forgetReplies(String address) =>
      _replied.removeWhere((_, reply) => reply.address == address);

  /// Settles each request whose ack [terminal] carries, and each dialog
  /// whose answer it carries, and confirms each reply it carries. A request
  /// whose ask left it with no ack has expired (§10): its unconfirmed reply
  /// goes with it.
  void _record(HcTerminal terminal) {
    if (!_ours(terminal)) return;
    final labels = terminal.labels;
    for (final MapEntry(key: id, value: reply) in _replied.entries.toList()) {
      if (reply.address == terminal.address &&
          !labels.containsKey('$askPrefix$id') &&
          !labels.containsKey('$ackPrefix$id')) {
        _settle(id, null);
      }
    }
    for (final MapEntry(:key, :value) in labels.entries) {
      if (key.startsWith(replyPrefix)) {
        // hc confirmed it: its label answers a second device from now on.
        _replied.remove(key.substring(replyPrefix.length));
      } else if (key.startsWith(ackPrefix)) {
        _settle(key.substring(ackPrefix.length), _answerOf(value));
      } else if (key.startsWith(dialogPrefix)) {
        final turn = int.tryParse(key.substring(dialogPrefix.length));
        if (turn != null) {
          _settle(dialogId(terminal.address, turn), value == 'allow');
        }
      }
    }
  }

  /// Finishes [waiter] if [terminal], as it is now, tells how its reply
  /// ended. An ack settles it first, whatever became of the terminal.
  void _check(_Waiter waiter, HcTerminal? terminal) {
    final labels = terminal?.labels ?? const <String, String>{};
    if (labels['$ackPrefix${waiter.id}'] case final ack?) {
      final taken = _answerOf(ack);
      _settle(waiter.id, taken);
      return switch (taken) {
        null => waiter.finish(ApprovalOutcome.expired, null),
        _ when taken == waiter.allow => waiter.finish(
          ApprovalOutcome.done,
          taken,
        ),
        _ => waiter.finish(ApprovalOutcome.alreadyAnswered, taken),
      };
    }
    if (terminal == null ||
        !terminal.live ||
        !labels.containsKey('$askPrefix${waiter.id}') ||
        _movedPast(terminal, waiter.id)) {
      _settle(waiter.id, null);
      waiter.finish(ApprovalOutcome.expired, null);
    }
  }

  /// Removes [terminal]'s approval labels whose work is done:
  ///
  /// - an expired ack, and an answer's ack once Claude moved on from it:
  ///   the status left `blocked`, the hook asked or acked again since, or
  ///   the blocked stretch began after its ask, as a snapshot can show;
  /// - an ask the agent moved past, which expires, with its reply (§10);
  /// - a reply whose ask is gone;
  /// - a dialog's answer once the turn changed;
  /// - what a dialog asked, as its screen showed it, once the turn changed
  ///   (S430): its card's line keeps its own.
  void _tidy(HcTerminal terminal) {
    if (!_ours(terminal) || !terminal.live) {
      _expiries.remove(terminal.address)?.timer.cancel();
      return;
    }
    final labels = terminal.labels;
    String? idOf(String key, String prefix) =>
        key.startsWith(prefix) ? key.substring(prefix.length) : null;
    final newest =
        [
          for (final key in labels.keys)
            ?idOf(key, askPrefix) ?? idOf(key, ackPrefix),
        ].fold<String?>(
          null,
          (newest, id) =>
              newest == null || compareRequestIds(id, newest) > 0 ? id : newest,
        );
    final blocked = terminal.status?.state == 'blocked';
    final since = terminal.statusMs;
    bool before(String id) {
      final asked = askedAtMs(id);
      return asked != null && since != null && asked < since - 1000;
    }

    final movedPast = {
      for (final key in labels.keys)
        if (idOf(key, askPrefix) case final id? when _movedPast(terminal, id))
          id,
    };
    // What an Allow?'s line reads its end from stays until that end is
    // written (S31).
    bool holds(String id) => lines?.holds(id) ?? false;
    bool done(String key) {
      if (idOf(key, ackPrefix) case final id?) {
        return !holds(id) &&
            (labels[key] == 'expired' ||
                !blocked ||
                id != newest ||
                before(id));
      }
      if (idOf(key, askPrefix) case final id?) return movedPast.contains(id);
      if (idOf(key, replyPrefix) ?? idOf(key, whyPrefix) case final id?) {
        return !labels.containsKey('$askPrefix$id') || movedPast.contains(id);
      }
      if (idOf(key, askedPrefix) case final turn?) {
        return turn != '${terminal.turn}';
      }
      if (idOf(key, dialogPrefix) case final turn?) {
        final number = int.tryParse(turn);
        return turn != '${terminal.turn}' &&
            (number == null || !holds(dialogId(terminal.address, number)));
      }
      return false;
    }

    for (final id in movedPast) {
      _settle(id, null);
    }
    _watchExpiry(terminal);
    final address = terminal.address;
    final removing = [
      for (final key in labels.keys)
        if (done(key) && _tidying.add('$address $key')) key,
    ];
    if (removing.isEmpty) return;
    unawaited(
      gateway
          .label(address, {
            for (final key in removing) key: '',
          })
          .then<void>(
            (_) {},
            onError: (Object error) {
              _log('could not remove $removing from $address: $error');
            },
          )
          .whenComplete(() {
            for (final key in removing) {
              _tidying.remove('$address $key');
            }
          }),
    );
  }

  /// Tidies [terminal] again when its next ask expires as one its agent
  /// moved past.
  void _watchExpiry(HcTerminal terminal) {
    final address = terminal.address;
    final now = _now();
    final at =
        [
              for (final key in terminal.labels.keys)
                if (key.startsWith(askPrefix))
                  ?askExpiresAt(
                    terminal,
                    key.substring(askPrefix.length),
                    agents.movedPastAfter,
                  ),
            ]
            .where((at) => at.isAfter(now))
            .fold<DateTime?>(
              null,
              (soonest, at) =>
                  soonest == null || at.isBefore(soonest) ? at : soonest,
            );
    if (at == null) {
      _expiries.remove(address)?.timer.cancel();
      return;
    }
    if (_expiries[address]?.at == at) return;
    _expiries.remove(address)?.timer.cancel();
    _expiries[address] = (
      at: at,
      timer: Timer(at.difference(now) + const Duration(milliseconds: 1), () {
        _expiries.remove(address);
        final terminal = gateway.terminals[address];
        if (terminal == null) return;
        for (final waiter in _waiters.values.toList()) {
          if (waiter.address == address) _check(waiter, terminal);
        }
        _tidy(terminal);
      }),
    );
  }

  /// The refusal of an answer to [program]'s own dialog whose screen shows
  /// no option for it (S226): nothing was pressed or written, and its card
  /// stays, to be answered in its screen; [why] logged when given.
  AgentException _noKeys(AgentProgram program, bool allow, String? why) {
    if (why != null) _log('${program.name}\'s dialog: $why');
    return AgentException(
      kind: AgentErrorKind.failed,
      message:
          '${program.name}\'s dialog shows no ${allow ? 'Yes' : 'No'} to '
          'choose: answer it in its screen',
    );
  }

  /// Whether Claude's dialog [id] shows on [terminal] now.
  bool _showing(HcTerminal terminal, String id) => approvalsOf(
    terminal,
    now: _now(),
    dialogAfter: agents.dialogAfter,
    movedPastAfter: agents.movedPastAfter,
  ).any((approval) => approval.id == id);

  /// Whether the agent of [terminal] moved past the ask [id] (§10).
  bool _movedPast(HcTerminal terminal, String id) =>
      askMovedPast(terminal, id, now: _now(), after: agents.movedPastAfter);

  /// The terminal of this server's chats whose labels name the request
  /// [id].
  HcTerminal? _holderOf(String id) {
    for (final terminal in gateway.terminals.values) {
      if (!_ours(terminal)) continue;
      final labels = terminal.labels;
      if (labels.containsKey('$askPrefix$id') ||
          labels.containsKey('$ackPrefix$id') ||
          labels.containsKey('$replyPrefix$id')) {
        return terminal;
      }
    }
    return null;
  }

  /// Whether [terminal] belongs to a chat of this server: another server's
  /// approvals on the same core are its own.
  bool _ours(HcTerminal terminal) =>
      agents.chat(chatIdOf(terminal) ?? -1) != null;

  /// Records that [id] came to [allow] (null: expired), unless it already
  /// had, and returns what it came to first.
  bool? _settle(String id, bool? allow) {
    _replied.remove(id);
    if (_settled.containsKey(id)) return _settled[id];
    _settled[id] = allow;
    while (_settled.length > _settledKept) {
      _settled.remove(_settled.keys.first);
    }
    return allow;
  }

  /// An ack's answer: Allow, Deny, or null when the hook gave up. The hook
  /// denies anything but `allow`.
  static bool? _answerOf(String ack) => switch (ack) {
    'expired' => null,
    'allow' => true,
    _ => false,
  };

  /// What an answer gets after the request came to [first].
  static ApprovalAnswer _later(bool? first) => first == null
      ? _expired
      : ApprovalAnswer(outcome: ApprovalOutcome.alreadyAnswered, allow: first);

  static final _expired = ApprovalAnswer(outcome: ApprovalOutcome.expired);
}

/// An answer whose reply is written, waiting for the hook's ack.
final class _Waiter {
  _Waiter(this.id, this.address, this.allow);

  final String id;
  final String address;
  final bool allow;
  final _done = Completer<ApprovalAnswer>();

  Future<ApprovalAnswer> get answer => _done.future;

  void finish(ApprovalOutcome outcome, bool? allow) {
    if (_done.isCompleted) return;
    _done.complete(ApprovalAnswer(outcome: outcome, allow: allow));
  }
}
