import 'dart:async';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:serverpod/serverpod.dart' show Constant, Session;

import '../hc/support/fake_core.dart';
import '../hc/support/unsure_answers.dart' show typing;

/// A server killed as hc types: the database as it stood at that moment, put
/// back once the server is stopped, so nothing that it wrote since stands. A
/// process that's gone wrote none of it.
final class KilledServer {
  KilledServer._(this._session);

  /// Has the server on [core] killed as it next types into an agent: right
  /// after hc typed it, or, where not [typed], right before, and hc's answer
  /// lost with it (mechanics only).
  static KilledServer atNextTyping(
    FakeHcCore core,
    Session Function() session, {
    required bool typed,
  }) {
    final killed = KilledServer._(session);
    final answer = core.onCall;
    core.onCall = (method, params) async {
      if (!typing(method, params)) return answer(method, params);
      core.onCall = answer;
      if (typed) await Future.value(answer(method, params));
      await killed._keep();
      return FakeHcCore.noReply;
    };
    return killed;
  }

  final Session Function() _session;
  final _killed = Completer<void>();
  late final List<Chat> _chats;
  late final List<HeldMessage> _held;
  late final List<Decision> _decisions;
  late final List<Page> _pages;
  late final List<Routine> _routines;

  /// Completes once hc was asked to type, as the server was killed.
  Future<void> get killed => _killed.future;

  Future<void> _keep() async {
    final session = _session();
    _chats = await Chat.db.find(session);
    _held = await HeldMessage.db.find(session);
    _decisions = await Decision.db.find(session);
    _pages = await Page.db.find(session);
    _routines = await Routine.db.find(session);
    _killed.complete();
  }

  /// Puts back what stood as it was killed, its services stopped by now.
  Future<void> restore() async {
    final session = _session();
    await HeldMessage.db.deleteWhere(
      session,
      where: (_) => Constant.bool(true),
    );
    await HeldMessage.db.insert(session, _held);
    await Chat.db.update(session, _chats);
    await Decision.db.update(session, _decisions);
    await Page.db.update(session, _pages);
    await Routine.db.update(session, _routines);
  }
}
