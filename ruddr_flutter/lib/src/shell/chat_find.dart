import 'package:flutter/widgets.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart'
    show agentProvider, archivedProjectsProvider, drawnChats, projectsProvider;
import '../model/chat.dart';
import '../model/chat_find.dart' show FoundKind, MessagesIn;
import '../model/project.dart';
import '../theme/sizes.dart';
import '../widgets/buttons.dart';
import '../widgets/glide_list.dart';
import '../widgets/sliver_mouse_region.dart';
import 'chat_avatar.dart' show rowMarkOf;
import 'chat_draws.dart' show placedChats;
import 'chat_list.dart';
import 'chat_menu.dart' show archivedIn;
import 'find_field.dart';
import 'found_words.dart' as rows show FoundWords;
import 'list_groups.dart' show ListSection;
import 'messages_find_state.dart';
import 'needs_you.dart' show askWords, chatWaitsProvider;
import 'new_chat.dart' show draftRowsProvider;
import 'on_its_way.dart';
import 'project_decisions.dart' show NoneFound;
import 'projects_rail.dart' show projectsFound;
import 'rail_choices.dart';
import 'team.dart' show teamNameOf, teamsFound;
import 'warm_chat.dart';

// The Find over the lists of chats and of projects (shell.md, *One Find*;
// L642, L646), one on both devices: Home's on the phone, in its app bar, and
// the rail's on the desktop, in its head's place. As you type, the chats
// whose rows say your words show, each with its team, those archived under
// Archived, whatever the lens and the filter show; and a chat's number
// finds it. In Projects, the projects whose names hold them.

/// What the Find looks for in Chats, and in Projects, each keeping its own
/// words as you go from one to the other on the phone (L391).
final chatsFindProvider = NotifierProvider<FindText, String>(FindText.new);
final projectsFindProvider = NotifierProvider<FindText, String>(FindText.new);

/// The chats Chats lists, and through its Focus lens or not: as its filter
/// and its lens show them; and while [find] looks, those it found among
/// every chat, as All shows them, the lens and the filter standing as you
/// had them until it closes (L646). With the rows of the new chats you left
/// with words in their boxes.
///
/// They're read as they're placed, each row reading its own (A507); while
/// Find looks, as they draw, since it looks in what their rows say.
({List<Chat> chats, bool focus}) chatsListed(WidgetRef ref, String find) {
  final looks = find.trim().isNotEmpty;
  final chats = [
    ...looks ? ref.watch(drawnChats).chats : ref.watch(placedChats).chats,
    ...ref.watch(draftRowsProvider),
  ];
  if (looks) return (chats: chatsFound(ref, chats, find), focus: false);
  final choices = ref.watch(railChoicesProvider);
  return (
    chats: listedIn(
      chats,
      projects: false,
      project: null,
      choices: choices,
      needing: ref.watch(neededThoughHiddenProvider),
      away: ref.watch(archivedProjectsProvider),
    ),
    focus: choices.lens == ChatsLens.focus,
  );
}

/// The rows Chats shows for [find] while it looks, down the list: each chat
/// found where its list lists it, grouped by project where All is, then
/// those under Archived.
List<Chat> rowsFound(WidgetRef ref, String find) {
  final drafts = ref.watch(draftRowsProvider);
  final (:chats, focus: _) = chatsListed(ref, find);
  final (:listed, parts: _) = rowsListed(
    ref,
    chats,
    waits: ref.watch(
      chatWaitsProvider.select((all) => ListedWaits.of(all, focus: false)),
    ),
    focus: false,
    isDraft: (chat) => drafts.any((draft) => draft.id == chat.id),
  );
  final grouped = ref.watch(railChoicesProvider.select((rail) => rail.grouped));
  return [
    ...grouped ? byProject(listed).expand((run) => run) : listed,
    ...archivedIn(chats),
  ];
}

/// A row of what Find found among your chats: [chat]'s own, or, under
/// Messages, the message of it that says your words.
typedef FoundRow = ({ChatId chat, bool message});

/// The rows [find] found, down the list: those of [rowsFound], then those
/// under Messages.
List<FoundRow> allFound(WidgetRef ref, String find) {
  final rows = rowsFound(ref, find);
  return foundRows(rows, messagesListed(ref, rows));
}

/// [rows], then those of [found], under Messages, as [FoundRow]s.
List<FoundRow> foundRows(List<Chat> rows, List<FoundMessage> found) => [
  for (final chat in rows) (chat: chat.id, message: false),
  for (final (:said, words: _) in found) (chat: said.chat, message: true),
];

/// Whether [said] is the very message [chat]'s row names, told by its place
/// and never by its words, which its state's headline or another message can
/// hold too: by its id, or by its time where the server names no line. What
/// was said in a thread is no line of a row's, and a picture's row says
/// Picture, not the name it was found by.
bool _names(Chat chat, MessagesIn said) =>
    switch ((said.newest.kind, chat.line)) {
      (FoundKind.thread || FoundKind.attached, _) => false,
      (_, final line?) => line.id == said.newest.itemId,
      (_, null) => chat.latestWrittenAt?.isAtSameMomentAs(said.at) ?? false,
    };

/// What stands under Messages while Find looks (A630; shell.md, *One Find*):
/// each chat that says your words, in the order they were found, with the
/// newest that does; but for one of [rows], the chats found above, whose row
/// says that very message already.
List<FoundMessage> messagesListed(WidgetRef ref, List<Chat> rows) {
  final finding = ref.watch(messagesFindProvider);
  if (finding.chats.isEmpty) return const [];
  final waits = ref.watch(chatWaitsProvider);
  final chats = {for (final chat in ref.watch(drawnChats).chats) chat.id};
  final found = {for (final each in finding.chats) each.chat: each};
  bool saysIt(Chat chat) => switch (found[chat.id]) {
    null => false,
    final said =>
      _names(chat, said) &&
          waits[chat.id]?.turn == null &&
          saysLatest(
            chat,
            agent: ref.watch(agentProvider(chat.kind)),
            dotted: rowMarkOf(ref, chat) != null,
          ),
  };
  final said = {
    for (final chat in rows)
      if (saysIt(chat)) chat.id,
  };
  return [
    for (final each in finding.chats)
      if (chats.contains(each.chat) && !said.contains(each.chat))
        (words: finding.words, said: each),
  ];
}

/// The Find's field over Chats, or over [projects], with how many show for
/// it while it looks: in Chats, the rows its list shows, those under Archived
/// (L642) and under Messages too, "2 so far" until it has looked in every
/// chat's messages.
class ListFind extends ConsumerWidget {
  const ListFind({
    super.key,
    required this.projects,
    this.focusNode,
    this.onClose,
    this.onLook,
  });

  /// Whether it finds in Projects.
  final bool projects;

  /// The node its words take the keys on; its own unless given.
  final FocusNode? focusNode;

  /// Closes it, for the rail's ([FindField.onClose]).
  final VoidCallback? onClose;

  /// Told as you type in it.
  final VoidCallback? onLook;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = projects ? projectsFindProvider : chatsFindProvider;
    final find = ref.watch(provider);
    final int? found;
    var reads = false;
    if (find.trim().isEmpty) {
      found = null;
    } else if (projects) {
      found = ref.watch(
        projectsProvider.select(
          (projects) =>
              projectsFound(projects.value ?? const <Project>[], find).length,
        ),
      );
    } else {
      found = allFound(ref, find).length;
      reads = ref.watch(messagesFindProvider.select((said) => said.reads));
    }
    return FindField(
      // Each view's own field, with its own words.
      key: ValueKey(projects),
      hint: 'Find',
      text: find,
      onChanged: (words) {
        ref.read(provider.notifier).look(words);
        onLook?.call();
      },
      found: reads && found == 0 ? null : found,
      says: reads && found != 0 ? '$found so far' : null,
      maxWidth: double.infinity,
      focusNode: focusNode,
      onClose: onClose,
    );
  }
}

/// What Find found in your chats' messages, under the chats it found by
/// their rows: Messages, with how many, over each chat's row, its line the
/// message; then, while it looks, that it does, or that it couldn't. Where
/// no row stands, the list says so in its middle.
class FoundInMessages extends HookConsumerWidget {
  const FoundInMessages({super.key, required this.find, this.picked});

  static const label = 'Messages';

  final String find;

  /// The chat whose row here Enter opens; null for none.
  final ChatId? picked;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sizes = Sizes.of(context);
    final looks = find.trim().isNotEmpty;
    final named = looks ? rowsFound(ref, find) : const <Chat>[];
    final said = looks ? messagesListed(ref, named) : const <FoundMessage>[];
    final wait = messagesWaitOf(ref);
    final stands = named.isNotEmpty || said.isNotEmpty;
    final reads = useOnItsWay(stands && wait is ViewReading ? wait : null);
    return OverList.sliver(
      sliver: SliverMouseRegion(
        onExit: (_) => ref.read(warmChatProvider.notifier).drop(),
        sliver: rows.FoundWords(
          find: ref.watch(messagesFindProvider.select((said) => said.words)),
          child: ProjectNames(
            shown: true,
            child: GlideList(
              gap: sizes.rowsGap,
              gapOverFirst: false,
              selected: picked == null ? null : ValueKey(picked),
              selection: sizes.rowDecoration(rowGround(context)),
              children: [
                if (said.isNotEmpty)
                  ListSection(
                    label,
                    said.length,
                    key: const ValueKey(label),
                    padding: sizes.section,
                  ),
                for (final message in said)
                  ListedRow(
                    key: ValueKey(message.said.chat),
                    chat: message.said.chat,
                    found: message,
                    selected: message.said.chat == picked,
                    picked: message.said.chat == picked,
                  ),
                if (stands)
                  if (wait case final ViewFailed failed)
                    Padding(
                      key: const ValueKey('failed'),
                      padding: sizes.section,
                      child: OnItsWayLine.failed(failed),
                    )
                  else if (reads case ViewReading(:final what))
                    Padding(
                      key: const ValueKey('reads'),
                      padding: sizes.section,
                      child: OnItsWayLine(what: what),
                    ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The first row when Find in Chats has no matching chat.
class ChatFindEmpty extends ConsumerWidget {
  const ChatFindEmpty({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => Wrap(
    crossAxisAlignment: WrapCrossAlignment.center,
    children: [
      const NoneFound('No results'),
      Button(
        label: FindField.clearLabel,
        look: ButtonLook.ghost,
        small: true,
        onPressed: () => ref.read(chatsFindProvider.notifier).look(''),
      ),
    ],
  );
}

/// [chats] as a Find narrows them to those looking for [find], each with its
/// team around it ([teamsFound]): a chat whose row says it, its name, its
/// role, its project or its last line, or its name in its team; and the one
/// it numbers ([_numbers]). All of them while it looks for nothing.
List<Chat> chatsFound(WidgetRef ref, List<Chat> chats, String find) {
  if (find.trim().isEmpty) return chats;
  final waits = ref.watch(chatWaitsProvider);
  // Its row's line, as the row takes it: what its team asks you while that
  // holds its turn, else its latest.
  String? lineOf(Chat chat) => switch (waits[chat.id]?.turn) {
    final need? => askWords(
      need,
      chat,
      ref.watch(agentProvider(need.chat.kind)),
    ),
    null => chat.latest,
  };
  return teamsFound(
    chats,
    (chat) =>
        findsIn(find, [...namesOf(chat, chats), chat.project, ?lineOf(chat)]) ||
        _numbers(find, chat),
  );
}

/// What [chat] goes by among [chats]: its name, its name in its team, and
/// its role.
List<String> namesOf(Chat chat, List<Chat> chats) => [
  chat.name,
  if (chat.memberName case final name?)
    name
  else if (chat.coordinator case final id?)
    teamNameOf(chat, chats.where((each) => each.id == id).firstOrNull),
  ?chat.role,
];

/// A number alone, or as a chat is written by its number, `chat 26` or
/// `chat:26`; or `#26`, an issue's.
final _number = RegExp(r'^(?:chat[ :]|(#))?([0-9]+)$', caseSensitive: false);

/// Whether [find] is [chat]'s number, as `42` or `chat 42`; or, as `#42`,
/// the number of an issue it was started on, which its head names.
bool _numbers(String find, Chat chat) {
  final match = _number.firstMatch(find.trim());
  final number = int.tryParse(match?[2] ?? '');
  if (number == null) return false;
  return match![1] == null
      ? chat.id.value == number
      : chat.issues.contains(number);
}
