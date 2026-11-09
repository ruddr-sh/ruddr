import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../backend/backend.dart';
import '../model/chat.dart';
import '../model/role.dart';
import 'draft_sync.dart';
import 'open_chat.dart';
import 'time.dart';

/// A chat you opened with +, until its first message starts its agent (the
/// shell page, new). There's no form: it opens at once in the open chat's
/// folder, or with none known it asks for one, as its coordinator unless you
/// choose another role or none, and an empty one you leave goes away.
@immutable
class NewChat {
  const NewChat({
    required this.key,
    required this.seed,
    required this.folder,
    required this.at,
    this.kind = AgentKind.claude,
    this.role = Role.coordinator,
    this.roles,
    this.roleChosen = false,
    this.kindChosen = false,
    this.started,
    this.asks = 0,
  });

  /// What [copyWith] takes for a field it leaves as it is.
  static const _same = Object();

  /// What it stands in for in the window: a chat's id no chat has.
  static const id = ChatId(-1);

  /// What its row and its view are known by, which its chat keeps once it
  /// starts, so neither opens again.
  final Object key;

  /// What its avatar is drawn from, at random, for its agent's life.
  final String seed;

  /// Where its agent starts, which the folder chip changes until you send;
  /// null while no folder is known, which the chip asks for.
  final String? folder;

  /// When it opened, which places its row.
  final DateTime at;

  /// What its agent runs on, which Runs on changes until you send: the agent
  /// its role's file names, until you choose another.
  final AgentKind kind;

  /// The role its agent starts in, a role's name, or null for none, which the
  /// role chip changes until you send: the coordinator's unless you choose,
  /// while the server has it (the shell page, new, note 5).
  final String? role;

  /// The server's roles, by name, as they were when it opened: null until
  /// they come, and while the server can't be reached.
  final List<Role>? roles;

  /// Whether you chose [role], which the server's roles then leave as it is.
  final bool roleChosen;

  /// Whether you chose [kind] since you last chose a role, which the agent
  /// that role's file names then leaves as it is.
  final bool kindChosen;

  /// Its chat, once the first message started the agent.
  final ChatId? started;

  /// How many times it asked for its folder, as a message waited for one.
  final int asks;

  /// It as the rail's row and the chat's header draw it.
  Chat get chat => Chat(
    id: id,
    name: 'New chat',
    titled: false,
    project: switch (folder) {
      final folder? => projectOf(folder),
      null => '',
    },
    latest: 'Not started',
    latestAt: at,
    seed: seed,
    folder: folder,
  );

  /// It with the server's [roles]: in the coordinator's role while they hold
  /// it, else in none, unless you chose; and on the agent its role's file
  /// names, unless you chose another since.
  NewChat withRoles(List<Role> roles) {
    final role = roleChosen
        ? this.role
        : roles.any((file) => file.name == Role.coordinator)
        ? Role.coordinator
        : null;
    final file = roles.where((file) => file.name == role).firstOrNull;
    return copyWith(
      roles: List.unmodifiable(roles),
      role: role,
      kind: kindChosen ? kind : file?.agent ?? kind,
    );
  }

  NewChat copyWith({
    String? folder,
    AgentKind? kind,
    Object? role = _same,
    List<Role>? roles,
    bool? roleChosen,
    bool? kindChosen,
    ChatId? started,
    int? asks,
  }) => NewChat(
    key: key,
    seed: seed,
    folder: folder ?? this.folder,
    at: at,
    kind: kind ?? this.kind,
    role: identical(role, _same) ? this.role : role as String?,
    roles: roles ?? this.roles,
    roleChosen: roleChosen ?? this.roleChosen,
    kindChosen: kindChosen ?? this.kindChosen,
    started: started ?? this.started,
    asks: asks ?? this.asks,
  );
}

/// The folders a new chat can start in: the chats', the latest first.
List<String> foldersOf(List<Chat> chats) => [
  ...{for (final chat in byActivity(chats)) ?chat.folder},
];

/// Draws a new avatar's seed at random, as the shell page does.
final seedProvider = Provider<String Function()>((ref) {
  final random = math.Random();
  const digits = '0123456789abcdefghijklmnopqrstuvwxyz';
  return () =>
      'a${List.generate(3, (_) => digits[random.nextInt(digits.length)]).join()}';
});

/// What each started chat's row and view are known by: the key its new chat
/// had, so that it carries on in place instead of opening again.
final chatKeysProvider = NotifierProvider<ChatKeys, Map<ChatId, Object>>(
  ChatKeys.new,
);

class ChatKeys extends Notifier<Map<ChatId, Object>> {
  @override
  Map<ChatId, Object> build() => const {};

  void keep(ChatId chat, Object key) => state = {...state, chat: key};
}

/// The new chat in the window, or null while there is none.
final newChatProvider = NotifierProvider<NewChatNotifier, NewChat?>(
  NewChatNotifier.new,
);

class NewChatNotifier extends Notifier<NewChat?> {
  /// The start under way, which later messages wait for.
  Future<ChatId>? _starting;

  @override
  NewChat? build() {
    // Once its chat is in the list, the chat takes its place.
    ref.listen(chatsProvider, (_, chats) => _settle(chats.value));
    return null;
  }

  /// Opens a new chat in the open chat's folder, else in the latest chat's,
  /// else in none yet: its folder chip asks for one. It asks the server for
  /// its roles at once.
  void open() {
    if (state != null) return;
    final chats = ref.read(chatsProvider).value ?? const <Chat>[];
    final folder =
        ref.read(openChatProvider)?.folder ?? foldersOf(chats).firstOrNull;
    _starting = null;
    final draft = NewChat(
      key: Object(),
      seed: ref.read(seedProvider)(),
      folder: folder,
      at: ref.read(clockProvider).now(),
    );
    state = draft;
    ref.read(openChatIdProvider.notifier).close();
    unawaited(_readRoles(draft.key));
  }

  /// Gives the new chat known by [key] the server's roles, unless it has
  /// gone meanwhile; a message that didn't start it goes again with what
  /// they settle. Without them, as while the server can't be reached, it
  /// keeps the coordinator's role, and its menu offers that and No role.
  Future<void> _readRoles(Object key) async {
    final List<Role> roles;
    try {
      roles = await ref.read(backendProvider).roles();
    } catch (_) {
      return;
    }
    if (!ref.mounted) return;
    final draft = state;
    if (draft == null || draft.key != key) return;
    state = draft.withRoles(roles);
  }

  /// Starts it in [folder] instead, until you send.
  void moveTo(String folder) {
    final draft = state;
    if (draft == null || _starting != null) return;
    state = draft.copyWith(folder: folder);
  }

  /// Starts it in the role [name] instead, or in none when it's null, until
  /// you send. A role brings the agent its file names to Runs on; No role
  /// leaves Runs on as it is.
  void chooseRole(String? name) {
    final draft = state;
    if (draft == null || _starting != null) return;
    final file = draft.roles?.where((file) => file.name == name).firstOrNull;
    state = draft.copyWith(
      role: name,
      roleChosen: true,
      kind: name == null ? null : file?.agent,
      kindChosen: name == null ? null : false,
    );
  }

  /// Starts it on [kind] instead, until you send.
  void runOn(AgentKind kind) {
    final draft = state;
    if (draft == null || _starting != null) return;
    state = draft.copyWith(kind: kind, kindChosen: true);
  }

  /// Whether a message can go now: not while no folder is known, which the
  /// folder chip then asks for.
  bool ready() {
    final draft = state;
    if (draft == null || draft.folder != null || _starting != null) {
      return true;
    }
    state = draft.copyWith(asks: draft.asks + 1);
    return false;
  }

  /// Leaves it. One you sent nothing to goes away.
  void leave() {
    state = null;
    _starting = null;
  }

  /// Sends [text] from the new chat known by [key]: the first message starts
  /// the agent with it, and later ones go to that agent once it has started.
  /// Once its chat has taken its place, which its composer shows from the
  /// next frame, they go to the chat, which keeps its key.
  Future<void> send(Object key, String text) async {
    final draft = state;
    if (draft == null || draft.key != key) {
      final started = ref
          .read(chatKeysProvider)
          .entries
          .where((kept) => kept.value == key)
          .firstOrNull;
      if (started == null) return;
      return ref.read(draftSyncProvider).send(started.key, text);
    }
    final starting = _starting;
    if (starting != null) {
      final chat = await starting;
      return ref.read(draftSyncProvider).send(chat, text);
    }
    final folder = draft.folder;
    if (folder == null) return;
    final launch = ref
        .read(backendProvider)
        .launch(
          kind: draft.kind,
          folder: folder,
          task: text,
          seed: draft.seed,
          role: draft.role,
        );
    _starting = launch;
    final ChatId chat;
    try {
      chat = await launch;
    } catch (_) {
      if (identical(_starting, launch)) _starting = null;
      rethrow;
    }
    ref.read(chatKeysProvider.notifier).keep(chat, draft.key);
    if (state?.key != draft.key) return;
    state = draft.copyWith(started: chat);
    _settle(ref.read(chatsProvider).value);
  }

  /// Opens its chat in its place once the list holds it.
  void _settle(List<Chat>? chats) {
    final started = state?.started;
    if (started == null || !(chats ?? const []).any((c) => c.id == started)) {
      return;
    }
    ref.read(openChatIdProvider.notifier).open(started);
  }
}
