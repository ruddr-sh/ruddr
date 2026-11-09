import 'dart:async';

import 'package:ruddr_client/ruddr_client.dart' as wire;

import '../model/chat.dart';
import '../model/role.dart';
import '../model/thread.dart';
import 'backend.dart';
import 'reconnecting.dart';
import 'server_api.dart';
import 'wire.dart';

/// The backend over the app's server (SPEC §12.3): the rail's rows, each
/// chat's thread, and what you do in a chat, through [ServerApi]. Its
/// streams open again after the WebSocket drops, waiting longer after each
/// try that brings nothing, and start over from the server's snapshot and
/// `resync`, after which a chat reads its newest page again (SPEC §12.4).
final class ServerBackend implements Backend {
  ServerBackend(this._api, {this.wait = backoff});

  /// The backend over the server at [uri].
  ServerBackend.at(Uri uri) : this(ClientApi.at(uri));

  final ServerApi _api;

  /// How long it waits before it opens a dropped stream again.
  final Duration Function(int attempt) wait;

  /// The rows as the server last listed them, by chat: what each chat's
  /// agent is, for what you do in it.
  final _rows = <int, wire.ChatListRow>{};

  /// The agents launched here whose chats the rows don't list yet, by chat:
  /// a message that waited for a launch goes to its agent before the rail's
  /// event comes.
  final _launched = <int, String>{};

  /// What each chat's agent's screen showed when its chat's stream last sent
  /// it: Claude's own dialog, or a block no Allow? answers (SPEC §10).
  final _screens = <int, String>{};

  /// Tells the rail's rows that a screen changed.
  final _screensChanged = StreamController<void>.broadcast(sync: true);

  @override
  Stream<List<Chat>> watchChats() => Stream.multi((listener) {
    final rows = <int, wire.ChatListRow>{};
    var listed = false;
    void list({bool resync = false}) {
      if (!listed) return;
      listener.add(
        ChatListing([
          for (final row in rows.values)
            chatOf(row, screen: _screens[row.chatId]),
        ], resync: resync),
      );
    }

    final changes = reconnecting(_api.watchList, wait: wait).listen((event) {
      switch (event.kind) {
        case wire.ChatListEventKind.snapshot:
          rows
            ..clear()
            ..addAll({
              for (final row in event.rows ?? const <wire.ChatListRow>[])
                row.chatId: row,
            });
        case wire.ChatListEventKind.added || wire.ChatListEventKind.changed:
          final row = event.row;
          if (row == null) return;
          rows[row.chatId] = row;
        case wire.ChatListEventKind.removed:
          rows.remove(event.chatId);
        case wire.ChatListEventKind.unknown:
          return;
      }
      _rows
        ..clear()
        ..addAll(rows);
      _launched.removeWhere((chat, _) => rows.containsKey(chat));
      listed = true;
      list(resync: event.kind == wire.ChatListEventKind.snapshot);
    }, onError: listener.addError);
    final screens = _screensChanged.stream.listen((_) => list());
    listener.onCancel = () async {
      await screens.cancel();
      await changes.cancel();
    };
  });

  @override
  Future<ThreadPage> page(ChatId chat, {String? before}) async =>
      pageOf(await _api.page(chat.value, before: before));

  /// The server's answer that ends the stream, such as that it has no such
  /// chat, comes as the stream's last change, then as its error.
  @override
  Stream<ThreadChange> watchThread(ChatId chat) {
    var opened = 0;
    // What the CLI answered in the results the stream brought, by the call's
    // id, so that a take of the call it brings after one reads as answered.
    final answers = <String, CliAnswer>{};
    return reconnecting(() {
      // The first opening's resync is the thread's start; each later one
      // follows a drop, after which the thread reads its newest page again.
      final again = opened++ > 0;
      return _api
          .watchChat(chat.value)
          .expand(
            (event) => [
              ?_changeOf(chat.value, event, again: again, answers: answers),
            ],
          );
    }, wait: wait).transform(
      StreamTransformer.fromHandlers(
        handleError: (error, stack, sink) {
          if (error is wire.AgentException) {
            sink.add(ThreadChange(ended: refusalOf(error)));
          }
          sink.addError(error, stack);
        },
      ),
    );
  }

  /// What [event] of [chat]'s stream changes in its thread, if anything. Its
  /// status and Allow?s come with the rail's rows; the screen text it brings
  /// goes to them too. Its team lines take what the CLI answered them in
  /// its results, or in those the stream brought before, its [answers],
  /// which its results join.
  ThreadChange? _changeOf(
    int chat,
    wire.ChatEvent event, {
    required bool again,
    required Map<String, CliAnswer> answers,
  }) {
    switch (event.kind) {
      case wire.ChatEventKind.resync:
        _screen(chat, event.screenText);
        final drawn = _heardOf(event.items, answers);
        return ThreadChange(
          items: drawn.items,
          answers: drawn.answers,
          resync: again,
          reread: again,
          expiry: HistoryExpiry(event.historyExpiresAt),
          draft: switch (event.draft) {
            final draft? => draftOf(draft),
            null => null,
          },
        );
      case wire.ChatEventKind.historyExpiry:
        return ThreadChange(expiry: HistoryExpiry(event.historyExpiresAt));
      case wire.ChatEventKind.draft:
        return switch (event.draft) {
          final draft? => ThreadChange(draft: draftOf(draft)),
          null => null,
        };
      case wire.ChatEventKind.items:
        final drawn = _heardOf(event.items, answers);
        return ThreadChange(
          items: drawn.items,
          answers: drawn.answers,
          gone: event.removedIds ?? const [],
        );
      case wire.ChatEventKind.approval || wire.ChatEventKind.needsAttention:
        if (event.screenText case final text?) _screen(chat, text);
        return null;
      case wire.ChatEventKind.transcriptSwitched:
        return const ThreadChange(reread: true);
      // Its status and Allow?s come with the rail's rows; a turn's end, an
      // Allow? that went, and a kind the app doesn't know yet change nothing
      // in it.
      default:
        return null;
    }
  }

  /// [items] as the stream brings them, drawn as [drawnOf] draws them, each
  /// team line answered by [answers] too, the stream's earlier results,
  /// which those among [items] join.
  static ({List<ThreadItem> items, Map<String, CliAnswer> answers}) _heardOf(
    List<wire.ChatItem>? items,
    Map<String, CliAnswer> answers,
  ) {
    final drawn = drawnOf(items);
    answers.addAll(drawn.answers);
    return (
      items: [for (final item in drawn.items) answeredBy(item, answers)],
      answers: drawn.answers,
    );
  }

  /// Keeps [text] as what [chat]'s agent's screen shows, or forgets it.
  void _screen(int chat, String? text) {
    if (_screens[chat] == text) return;
    if (text == null) {
      _screens.remove(chat);
    } else {
      _screens[chat] = text;
    }
    _screensChanged.add(null);
  }

  /// [chat]'s agent's terminal, as the rows last named it, or as its launch
  /// answered until they list it.
  String _agentOf(ChatId chat) =>
      _rows[chat.value]?.agentId ??
      _launched[chat.value] ??
      (throw StateError('chat ${chat.value} has no agent'));

  /// To the chat, which the server gives its agent straight, or keeps for it
  /// while it is paused, starting or behind what waits (SPEC §21).
  @override
  Future<void> send(ChatId chat, String text) async {
    await _api.sendToChat(chat.value, text);
  }

  @override
  Future<void> interrupt(ChatId chat) async => _api.interrupt(_agentOf(chat));

  /// The first answer counts, from any device: one that comes too late, or
  /// after another, leaves the Allow? as the server settled it.
  @override
  Future<void> answer(
    ChatId chat,
    Approval approval, {
    required bool allow,
  }) async {
    await _api.answer(approval.id, allow: allow);
  }

  @override
  Future<ScreenText> screen(ChatId chat) async {
    final view = await _api.screen(_agentOf(chat));
    return ScreenText(text: view.text, readAt: view.readAt);
  }

  @override
  Future<void> keys(ChatId chat, String key) async {
    if (!canPress(key)) {
      throw ArgumentError.value(key, 'key', "can't press");
    }
    return _api.keys(_agentOf(chat), key);
  }

  @override
  Future<ChatId> launch({
    required AgentKind kind,
    required String folder,
    required String task,
    required String seed,
    String? role,
  }) async {
    final agent = await _api.launch(
      wire.LaunchRequest(
        kind: wireKindOf(kind),
        cwd: folder,
        task: task,
        avatarSeed: seed,
        role: role,
      ),
    );
    if (!_rows.containsKey(agent.chatId)) _launched[agent.chatId] = agent.id;
    return ChatId(agent.chatId);
  }

  @override
  Future<void> rename(ChatId chat, String? name) =>
      _api.rename(chat.value, name);

  @override
  Future<void> compact(ChatId chat) => _api.compact(chat.value);

  @override
  Future<void> setAutoCompact(ChatId chat, {required bool on}) =>
      _api.setAutoCompact(chat.value, on);

  /// Answered once the pause is under way: the rows say the rest (SPEC §21).
  @override
  Future<void> pause(ChatId chat) => _api.pause(chat.value);

  /// Its agent comes with the rows, which name its terminal once it joins.
  @override
  Future<void> resume(ChatId chat) async {
    await _api.resume(chat.value);
  }

  @override
  Future<void> cancel(ChatId chat, String message) =>
      _api.cancel(chat.value, message);

  @override
  Future<ChatDraft> setDraft(ChatId chat, String text) async =>
      draftOf(await _api.setDraft(chat.value, text));

  @override
  Future<List<Role>> roles() async => [
    for (final role in await _api.roles()) roleOf(role),
  ];
}
