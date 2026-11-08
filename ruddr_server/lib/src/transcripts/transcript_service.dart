import 'dart:async';
import 'dart:convert';

import '../agents/agent_service.dart';
import '../agents/agent_views.dart';
import '../generated/protocol.dart';
import '../hc/gateway.dart';
import '../hc/mirror.dart';
import '../hc/terminal.dart';
import 'adapter.dart';
import 'chat_tail.dart';
import 'entry.dart';
import 'pager.dart';

/// One session as its `command.s.<session id>` label tells it (SPEC §9.1).
typedef LabelledSession = ({
  String sessionId,
  String path,
  String source,
  DateTime at,
});

/// The sessions [labels] name, oldest first. A label that is not the
/// hook's JSON is left out.
List<LabelledSession> labelledSessions(Map<String, String> labels) {
  final sessions = <LabelledSession>[];
  for (final MapEntry(:key, :value) in labels.entries) {
    if (!key.startsWith('command.s.')) continue;
    final sessionId = key.substring('command.s.'.length);
    try {
      final json = jsonDecode(value);
      if (json case {
        'path': final String path,
        'source': final String source,
        'at': final int at,
      } when sessionId.isNotEmpty) {
        sessions.add((
          sessionId: sessionId,
          path: path,
          source: source,
          at: DateTime.fromMillisecondsSinceEpoch(at, isUtc: true),
        ));
      }
    } on FormatException {
      // Not the hook's label.
    }
  }
  return sessions..sort((a, b) => a.at.compareTo(b.at));
}

/// The chats' transcripts (SPEC §9): which files each chat's agent wrote,
/// found from the hook's labels, its history newest first, and its live
/// tail.
///
/// Every session leaves a `command.s.<id>` label, so each snapshot (a
/// reconnect, a core restart, `missed`) brings back the transcripts made
/// while the server was away: a `/clear`, a resume.
final class TranscriptService {
  TranscriptService({
    required this.gateway,
    required this.withSession,
    required this.chatOf,
    this.senderChat,
    TranscriptPager Function(TranscriptAdapter adapter)? pager,
    void Function(String message)? log,
  }) : _pager = pager ?? ((adapter) => TranscriptPager(adapter: adapter)),
       _log = log ?? ((_) {});

  final HcGateway gateway;
  final WithSession withSession;

  /// This server's chat row [chatId], or null.
  final Chat? Function(int chatId) chatOf;

  /// The chat whose agent ran in hc terminal `terminal` when a message it
  /// sent was recorded `at`, or null: what a message from another agent
  /// names as its sender's chat (SPEC §9.4). None without it.
  final int? Function(String terminal, DateTime at)? senderChat;

  final TranscriptPager Function(TranscriptAdapter adapter) _pager;
  final void Function(String message) _log;
  final _rows = <int, Map<String, ChatTranscript>>{};
  final _pending = <int, Future<void>>{};
  final _tails = <int, Set<ChatTail>>{};
  StreamSubscription<HcChange>? _changes;

  /// Follows hc. Call it before the gateway starts, so the first snapshot
  /// counts.
  void start() {
    _changes = gateway.changes.listen(_onChange);
  }

  /// Stops following hc and ends the live tails.
  Future<void> close() async {
    await _changes?.cancel();
    await Future.wait(_pending.values);
    for (final tail in _tails.values.expand((tails) => tails).toList()) {
      await tail.close();
    }
    _tails.clear();
  }

  /// The chat's transcripts, oldest first; the last is its newest.
  Future<List<ChatTranscript>> transcriptsOf(int chatId) async {
    await _pending[chatId];
    final rows = await _load(chatId);
    return rows.values.toList()..sort(_order);
  }

  /// The page of [chatId]'s history ending at the cursor [before], or its
  /// newest page (§9.2).
  ///
  /// Throws [FormatException] for a cursor this server did not make.
  Future<ChatPage> page(int chatId, {String? before}) async {
    final chat = chatOf(chatId);
    if (chat == null) return ChatPage(items: [], before: null);
    final transcripts = await transcriptsOf(chatId);
    // The cursor's path: the transcript it reads first, then those after it,
    // in the order they had when paging began. A first page takes the order
    // now, newest `at` first (§9.2).
    final cursor = before == null ? null : _decode(before, transcripts);
    final path = cursor?.path ?? transcripts.reversed.toList();
    final files = [
      for (final row in path.reversed)
        TranscriptFile(key: row.sessionId, path: row.path),
    ];
    final page = await _pager(_adapterOf(chat)).page(
      files,
      before: cursor == null
          ? null
          : PagePosition(files.length - 1, cursor.offset),
    );
    return ChatPage(
      items: page.items,
      before: switch (page.before) {
        final PagePosition next => _encode(
          next.offset,
          // What is left to read, newest first: the transcript it stopped
          // in, then the older ones.
          path.sublist(path.length - 1 - next.index),
        ),
        null => null,
      },
    );
  }

  /// [chat]'s agent's adapter, its messages from other agents naming their
  /// sender's chat.
  TranscriptAdapter _adapterOf(Chat chat) {
    final adapter = adapterFor(chat.agentKind);
    final senderChat = this.senderChat;
    return senderChat == null ? adapter : _WithSenderChats(adapter, senderChat);
  }

  /// The live tail of [chatId]'s current transcript, which moves with each
  /// new one and closes when the agent's terminal goes. Null when the chat
  /// has no live agent. Close it when done.
  Future<ChatTail?> follow(int chatId) async {
    final chat = chatOf(chatId);
    final terminal = _terminalOf(chatId, gateway.terminals);
    if (chat == null || terminal == null || !terminal.live) return null;
    final path = terminal.labels['command.transcript'];
    final tail = ChatTail(
      adapter: _adapterOf(chat),
      key: terminal.labels['command.session'] ?? path,
      path: path,
      log: _log,
      onClose: (tail) => _tails[chatId]?.remove(tail),
    );
    (_tails[chatId] ??= {}).add(tail);
    await tail.ready;
    return tail;
  }

  void _onChange(HcChange change) {
    switch (change) {
      case HcResync(:final terminals):
        for (final terminal in terminals.values) {
          _reconcile(terminal);
        }
        _resyncTails(terminals);
      case HcAdded(:final terminal):
        _reconcile(terminal);
      case HcChanged(:final before, :final terminal):
        _reconcile(terminal);
        final was = chatIdOf(before);
        final now = chatIdOf(terminal);
        if (was != now) {
          // Another chat's terminal now: each chat's tails follow the
          // terminal it has now, whether the path changed or not.
          for (final chatId in [?was, ?now]) {
            _retarget(chatId, gateway.terminals);
          }
          return;
        }
        final path = terminal.labels['command.transcript'];
        if (path != null && path != before.labels['command.transcript']) {
          _switch(terminal, path);
        }
      case HcRemoved(:final terminal):
        // Only what was the removed terminal's ends: a second agent the
        // server stopped on a chat (§8.5) leaves the tails of the agent the
        // chat keeps, which follow its transcript as before.
        final chatId = chatIdOf(terminal);
        if (chatId != null) _retarget(chatId, gateway.terminals);
    }
  }

  /// After a snapshot, moves each live tail to its agent's transcript now,
  /// as after a `/clear` or a resume while the server was away, and ends
  /// the tails whose agent's terminal is gone.
  void _resyncTails(Map<String, HcTerminal> terminals) {
    for (final chatId in _tails.keys.toList()) {
      _retarget(chatId, terminals);
    }
  }

  /// Moves [chatId]'s tails to the transcript of its agent's terminal among
  /// [terminals], or ends them when it has none.
  void _retarget(int chatId, Map<String, HcTerminal> terminals) {
    final terminal = _terminalOf(chatId, terminals);
    final path = terminal?.labels['command.transcript'];
    for (final tail in _tails[chatId]?.toList() ?? <ChatTail>[]) {
      if (terminal == null) {
        unawaited(tail.close());
      } else if (path != null && path != tail.path) {
        final key = terminal.labels['command.session'] ?? path;
        unawaited(tail.switchTo(key: key, path: path));
      }
    }
  }

  /// [chatId]'s agent's terminal among [terminals]: the one its row names,
  /// else the live one labelled with it, as during a launch, before the row
  /// has its address.
  HcTerminal? _terminalOf(int chatId, Map<String, HcTerminal> terminals) {
    final named = terminals[chatOf(chatId)?.hcAddress];
    if (named != null && chatIdOf(named) == chatId) return named;
    return terminals.values
        .where((terminal) => terminal.live && chatIdOf(terminal) == chatId)
        .firstOrNull;
  }

  void _switch(HcTerminal terminal, String path) {
    final chatId = chatIdOf(terminal);
    // The transcript of a second agent, which the server stops, is never
    // the chat's: the tails stay on its own agent's, with no switch to it
    // left to make once it is removed.
    if (chatId == null || _secondOnChat(chatId, terminal)) return;
    final key = terminal.labels['command.session'] ?? path;
    for (final tail in _tails[chatId]?.toList() ?? <ChatTail>[]) {
      unawaited(tail.switchTo(key: key, path: path));
    }
  }

  /// Whether [terminal] is a second agent on chat [chatId] (§8.5): the
  /// chat's own is another, and runs.
  bool _secondOnChat(int chatId, HcTerminal terminal) {
    final own = chatOf(chatId)?.hcAddress;
    return own != null &&
        own != terminal.address &&
        (gateway.terminals[own]?.live ?? false);
  }

  /// Brings the chat's rows in line with [terminal]'s session labels, one
  /// chat at a time.
  void _reconcile(HcTerminal terminal) {
    final chatId = chatIdOf(terminal);
    if (chatId == null || chatOf(chatId) == null) return;
    final sessions = labelledSessions(terminal.labels);
    if (sessions.isEmpty) return;
    final previous = _pending[chatId] ?? Future<void>.value();
    final next = previous.then((_) => _store(chatId, sessions)).catchError((
      Object error,
    ) {
      _log('could not record chat $chatId\'s transcripts: $error');
    });
    _pending[chatId] = next;
    unawaited(
      next.whenComplete(() {
        if (identical(_pending[chatId], next)) _pending.remove(chatId);
      }),
    );
  }

  Future<void> _store(int chatId, List<LabelledSession> sessions) async {
    final rows = await _load(chatId);
    for (final session in sessions) {
      final row = rows[session.sessionId];
      if (row == null) {
        rows[session.sessionId] = await withSession(
          (db) => ChatTranscript.db.insertRow(
            db,
            ChatTranscript(
              chatId: chatId,
              sessionId: session.sessionId,
              path: session.path,
              source: session.source,
              at: session.at,
            ),
          ),
        );
      } else if (row.at != session.at ||
          row.source != session.source ||
          row.path != session.path) {
        final updated = row.copyWith(
          at: session.at,
          source: session.source,
          path: session.path,
        );
        await withSession(
          (db) => ChatTranscript.db.updateRow(
            db,
            updated,
            columns: (t) => [t.at, t.source, t.path],
          ),
        );
        rows[session.sessionId] = updated;
      }
    }
  }

  Future<Map<String, ChatTranscript>> _load(int chatId) async {
    final cached = _rows[chatId];
    if (cached != null) return cached;
    final rows = await withSession(
      (db) => ChatTranscript.db.find(
        db,
        where: (t) => t.chatId.equals(chatId),
      ),
    );
    return _rows[chatId] ??= {for (final row in rows) row.sessionId: row};
  }

  static int _order(ChatTranscript a, ChatTranscript b) {
    final byTime = a.at.compareTo(b.at);
    return byTime != 0 ? byTime : a.id!.compareTo(b.id!);
  }

  /// A cursor: the offset in the first transcript of its path (`end` for
  /// its last whole line), then the path's row ids, newest first.
  static String _encode(int? offset, List<ChatTranscript> path) =>
      base64Url.encode(
        utf8.encode(
          '${offset ?? 'end'}:${[for (final row in path) row.id].join(',')}',
        ),
      );

  static ({int? offset, List<ChatTranscript> path}) _decode(
    String cursor,
    List<ChatTranscript> rows,
  ) {
    FormatException refused() =>
        FormatException('not a page cursor of this chat', cursor);
    final String text;
    try {
      text = utf8.decode(base64Url.decode(cursor));
    } on FormatException {
      throw refused();
    }
    final parts = text.split(':');
    if (parts.length != 2) throw refused();
    final offset = int.tryParse(parts[0]);
    if (offset == null && parts[0] != 'end') throw refused();
    final byId = {for (final row in rows) row.id: row};
    final path = [
      for (final id in parts[1].split(','))
        byId[int.tryParse(id)] ?? (throw refused()),
    ];
    if (path.isEmpty) throw refused();
    return (offset: offset, path: path);
  }
}

/// [inner], with each message from another agent naming its sender's chat.
final class _WithSenderChats implements TranscriptAdapter {
  const _WithSenderChats(this.inner, this.senderChat);

  final TranscriptAdapter inner;
  final int? Function(String terminal, DateTime at) senderChat;

  @override
  List<String> get queueHints => inner.queueHints;

  @override
  TranscriptEntry parse(String line) => switch (inner.parse(line)) {
    ItemEntry(:final item, :final transient)
        when item.kind == ChatItemKind.fromAgent && item.fromTerminal != null =>
      ItemEntry(
        item.copyWith(fromChatId: senderChat(item.fromTerminal!, item.at)),
        transient: transient,
      ),
    final entry => entry,
  };
}
