import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderListenable;
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../model/chat.dart';
import '../model/project.dart' show ProjectId;
import '../widgets/leaving.dart';
import 'team.dart'
    show
        chatsOf,
        interruptedMarks,
        memberNeedsYou,
        membersOf,
        teamMarkOf,
        teamNameOf;
import 'time.dart';

// What a row, a face or a head draws of its chat (A507). Each is handed a
// chat's id, and reads one record of what it draws, whose equal builds
// nothing: a field it doesn't draw can't wake it, and one the record hasn't
// can't be drawn.

/// What a view draws of chat [id], as [draws] reads it of the chat the window
/// has, told only once that changes; null while the window has no such chat,
/// as for no [id], or it says none.
ProviderListenable<T?> drawnOf<T extends Object>(
  ChatId? id,
  T? Function(Chat chat) draws,
) => chatsProvider.select(
  (chats) => switch (chats.value?.where((chat) => chat.id == id).firstOrNull) {
    final chat? => draws(chat),
    null => null,
  },
);

/// What [drawn] tells, and once its chat is gone from the window, what it told
/// last, while the view that draws it goes; null before it told any. While
/// that view folds away ([Leaving]), it's what it told last too, whatever
/// becomes of its chat. What it draws [instead], while there is any, stands in
/// its place, as of a new chat, which the window doesn't list.
T? useDrawn<T extends Object>(
  WidgetRef ref,
  ProviderListenable<T?> drawn, {
  T? instead,
}) {
  final last = useRef<T?>(null);
  final told = instead ?? ref.watch(drawn);
  if (last.value != null && Leaving.of(useContext())) return last.value;
  return last.value = told ?? last.value;
}

/// Chats by their ids, in their order: the same as another of the same ones.
@immutable
class ChatIds {
  const ChatIds(this.ids);

  static const none = ChatIds([]);

  final List<ChatId> ids;

  bool get isEmpty => ids.isEmpty;
  bool get isNotEmpty => ids.isNotEmpty;

  @override
  bool operator ==(Object other) =>
      other is ChatIds && listEquals(other.ids, ids);

  @override
  int get hashCode => Object.hashAll(ids);
}

/// Chat [id] whole, as it draws ([Chat.drawsAs]), or [draft], the chat a new
/// one shows as until its agent starts, which the window doesn't list as
/// [id]; and as it was, once it is gone from the window or the view that draws
/// it folds away, as [useDrawn].
Chat? useChat(WidgetRef ref, ChatId id, {Chat? draft}) {
  final last = useRef<Chat?>(null);
  final told = draft ?? ref.watch(drawnChatOf(id)).chats.firstOrNull;
  if (last.value != null && Leaving.of(useContext())) return last.value;
  return last.value = told ?? last.value;
}

/// The chats that chat [id]'s row in the list stands for ([listedChatOf]): its
/// own, unless it stands under its coordinator's, and its team's.
ProviderListenable<ChatIds> listedAs(ChatId id) =>
    chatsProvider.select((chats) {
      final all = chats.value ?? const <Chat>[];
      return ChatIds([
        for (final chat in all)
          if (listedChatOf(chat, all).id == id) chat.id,
      ]);
    });

/// The members of chat [id]'s team that work ([Chat.works]), whose faces its
/// row in the list shows.
ProviderListenable<ChatIds> workingOf(ChatId id) =>
    chatsProvider.select((chats) {
      final all = chats.value ?? const <Chat>[];
      final chat = all.where((each) => each.id == id).firstOrNull;
      return chat == null
          ? ChatIds.none
          : ChatIds([
              for (final member in membersOf(chat, all))
                if (member.works) member.id,
            ]);
    });

/// The faces that stand for [team] in its chat's header, [most] of them at
/// most (small-r8/p1 D; shell.md, *A long team shows eight faces*): the whole
/// team where it has no more. Else those that need you come first
/// ([memberNeedsYou]), then those that work ([Chat.works]), then the rest,
/// each in the team's own order, so that they keep their places as others
/// start and end. Null while the window has none of the team.
ProviderListenable<ChatIds?> headFacesOf(ChatIds team, {required int most}) =>
    chatsProvider.select((chats) {
      if (team.ids.length <= most) return team;
      final members = chatsOf(team.ids, chats.value ?? const []);
      if (members.isEmpty) return null;
      int rankOf(Chat member) => switch (member) {
        _ when memberNeedsYou(member) => 0,
        Chat(works: true) => 1,
        _ => 2,
      };
      return ChatIds(
        [
          for (final rank in [0, 1, 2])
            for (final member in members)
              if (rankOf(member) == rank) member.id,
        ].take(most).toList(),
      );
    });

/// How many of a [team] longer than [most] work ([Chat.works]), and how many
/// don't; null for a shorter one, and while the window has none of them.
ProviderListenable<({int atWork, int atRest})?> workOf(
  ChatIds team, {
  required int most,
}) => chatsProvider.select((chats) {
  if (team.ids.length <= most) return null;
  final members = chatsOf(team.ids, chats.value ?? const []);
  if (members.isEmpty) return null;
  final atWork = members.where((member) => member.works).length;
  return (atWork: atWork, atRest: members.length - atWork);
});

/// Those of [team] whose faces wear a dot ([teamMarkOf]).
ProviderListenable<ChatIds> dottedOf(ChatIds team) => chatsProvider.select(
  (chats) => ChatIds([
    for (final member in chatsOf(team.ids, chats.value ?? const []))
      if (teamMarkOf(member, const []) != null) member.id,
  ]),
);

/// Every chat as its list places it: for what holds the list, which builds
/// once a row comes, goes, moves or stands in another group, and not for what
/// a row draws, as its agent's latest line, which the row reads itself
/// ([ListedRow]; A507). What [chats] say beyond that may be behind.
@immutable
class PlacedChats {
  PlacedChats(this.chats);

  final List<Chat> chats;

  late final Set<ChatId> _ids = {for (final chat in chats) chat.id};

  /// What places [chat] among the others: whose member it is, and its own
  /// members; its group's name and colour; its times, and whether it works,
  /// rests paused or calls you.
  Object _placeOf(Chat chat) => (
    chat.id,
    chat.coordinator,
    ChatIds([for (final member in chat.members) member.chat]),
    (chat.projectId, chat.project, chat.inNoProject, chat.palette),
    // Its latest line's time stands in for its news' where the server says
    // none, a member's adding nothing ([teamNewsOf]).
    chat.newsAt ?? (_ids.contains(chat.coordinator) ? null : chat.latestAt),
    (chat.wroteAt, chat.archivedAt),
    (chat.works, chat.atWork, chat.paused, chat.pausing),
    (teamMarkOf(chat, const []), chat.heldByLimit, interruptedMarks(chat)),
  );

  @override
  bool operator ==(Object other) =>
      other is PlacedChats &&
      other.chats.length == chats.length &&
      chats.indexed.every((at) {
        final (index, chat) = at;
        final was = other.chats[index];
        return chat.drawsAs(was) || _placeOf(chat) == other._placeOf(was);
      });

  @override
  int get hashCode => Object.hashAll(_ids);
}

/// Every chat as its list places it ([PlacedChats]), none before the window
/// has them.
final placedChats = chatsProvider.select(
  (chats) => PlacedChats(chats.value ?? const <Chat>[]),
);

/// The members of a coordinator's chat that the window has, the oldest first,
/// ended ones too ([membersOf]); null while the window has no such chat.
final teamProvider = Provider.autoDispose.family<ChatIds?, ChatId>((
  ref,
  coordinator,
) {
  final chats = ref.watch(chatsProvider).value ?? const <Chat>[];
  final chat = chats.where((each) => each.id == coordinator).firstOrNull;
  if (chat == null) return null;
  return ChatIds([for (final member in membersOf(chat, chats)) member.id]);
});

/// The issues Start gave a chat ([Chat.issues]; github.md: "its head names the
/// number"; A400's answer 4), as its head says them after its name: each by
/// its number, the oldest first; and [short] of room, the oldest and how many
/// more, `#5921 +4`.
typedef HeadIssues = ({String all, String short});

HeadIssues? _issuesOf(List<int> issues) => switch (issues) {
  [] => null,
  [final only] => (all: '#$only', short: '#$only'),
  [final oldest, ...final more] => (
    all: issues.map((number) => '#$number').join(', '),
    short: '#$oldest +${more.length}',
  ),
};

/// What a chat's head draws of it, on the desktop and the phone alike: its
/// [name], as its [coordinator]'s team has it for a member, whether its agent
/// [titled] it, and its [issues]; its project, by its [projectId] once the
/// server placed it in one, or [inNoProject]; and whether it's [archived].
typedef HeadDraws = ({
  String name,
  bool titled,
  HeadIssues? issues,
  String project,
  ProjectId? projectId,
  bool inNoProject,
  ({ChatId chat, String name})? coordinator,
  bool archived,
});

/// What chat [id]'s head draws, told only as that changes; null while the
/// window has no such chat.
ProviderListenable<HeadDraws?> headOf(ChatId id) =>
    chatsProvider.select((chats) {
      final all = chats.value ?? const <Chat>[];
      final chat = all.where((each) => each.id == id).firstOrNull;
      if (chat == null) return null;
      final coordinator = switch (chat.coordinator) {
        final id? => all.where((each) => each.id == id).firstOrNull,
        null => null,
      };
      return (
        name: coordinator == null ? chat.name : teamNameOf(chat, coordinator),
        titled: chat.titled,
        issues: _issuesOf(chat.issues),
        project: chat.project,
        projectId: chat.projectId,
        inNoProject: chat.inNoProject,
        coordinator: coordinator == null
            ? null
            : (chat: coordinator.id, name: coordinator.name),
        archived: chat.archived,
      );
    });

/// Whether a chat's agent is quiet now ([Chat.quietAt]): told as it goes
/// quiet and as it no longer is, and not for each line that puts that off.
final chatQuietProvider = NotifierProvider.autoDispose
    .family<ChatQuiet, bool, ChatId>(ChatQuiet.new);

class ChatQuiet extends Notifier<bool> {
  ChatQuiet(this.chat);

  final ChatId chat;

  @override
  bool build() {
    final from = ref
        .watch(drawnOf(chat, (chat) => (from: chat.quietFrom)))
        ?.from;
    if (from == null) return false;
    final left = from.difference(ref.watch(clockProvider).now());
    if (left <= Duration.zero) return true;
    final timer = Timer(left, ref.invalidateSelf);
    // Its timer may not have run while the app was away ([useTime]).
    final life = AppLifecycleListener(onResume: ref.invalidateSelf);
    ref
      ..onDispose(timer.cancel)
      ..onDispose(life.dispose);
    return false;
  }
}

/// [builder]'s view of chat [chat] whole, for one that draws nearly all of it,
/// as its agent's screen does: built again as the chat draws otherwise
/// ([Chat.drawsAs]), and alone. It stands as it was once its chat is gone from
/// the window, or as it folds away ([useChat]).
class OfChat extends HookConsumerWidget {
  const OfChat({
    super.key,
    required this.chat,
    this.draft,
    required this.builder,
  });

  final ChatId chat;

  /// The chat a new one shows as until its agent starts ([useChat]).
  final Chat? draft;
  final Widget Function(BuildContext context, Chat chat) builder;

  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      switch (useChat(ref, chat, draft: draft)) {
        final chat? => builder(context, chat),
        null => const SizedBox.shrink(),
      };
}
