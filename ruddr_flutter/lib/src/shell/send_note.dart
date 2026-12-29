import 'package:flutter/material.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../model/chat.dart';
import '../model/project.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../widgets/glyph.dart';
import '../widgets/popover.dart';
import '../widgets/wheel_glide.dart';
import 'mentions.dart';
import 'notes_state.dart';
import 'team.dart';

// A note goes to an agent (shell.md, *A note goes to an agent*; L153): its
// Send to an agent opens the project's chats, and a click on one sends the
// note there as your message.

/// The chats a note of [project]'s goes to, of [chats], as the rail parts
/// them, with no row leading for its dot ([needsYouFirst]): its
/// coordinators and the chats on their own, never a team's member, none
/// archived.
List<Chat> noteChatsOf(ProjectId project, List<Chat> chats) => [
  for (final chat in listedChats(
    needsYouFirst([
      for (final chat in chats)
        if (chat.projectId == project) chat,
    ]),
  ))
    if (chat.coordinator == null && !chat.archived) chat,
];

/// Send to an agent's sheet over the window, the phone's sheet on the phone
/// (L153): its head, then the project's chats a note goes to
/// ([ChatsToSendTo]); a click or a tap on one sends [note] to it
/// ([NotesNotifier.sendTo]), and closes it.
class SendNoteSheet extends ConsumerWidget {
  const SendNoteSheet({super.key, required this.note, required this.close});

  final Note note;
  final VoidCallback close;

  /// How wide it is over the window, as the @ list is.
  static const width = MentionList.desktopWidth;

  /// Its head, and the tip and the label of what opens it.
  static const title = 'Send to an agent';

  /// The room around what it holds, inside its line, as Ask an agent's
  /// sheet keeps it too (A392).
  static const padding = EdgeInsets.fromLTRB(6, 14, 6, 6);

  /// How far in from the panel's sides its words stand, as its rows' do.
  static EdgeInsets insetIn(BuildContext context) =>
      EdgeInsets.symmetric(horizontal: Popover.inSheet(context) ? 0 : 8);

  @override
  Widget build(BuildContext context, WidgetRef ref) => SheetPanel(
    width: width,
    padding: padding,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 8,
      children: [
        Padding(
          padding: insetIn(context),
          child: const SheetHead(glyph: Glyphs.message, title: title),
        ),
        Flexible(
          child: GlideScrollView(
            bars: BarsAt.head,
            controller: Popover.scrollOf(context),
            child: ChatsToSendTo(
              project: note.project,
              onChat: (chat) {
                final notes = ref.read(notesProvider(note.project).notifier);
                close();
                notes.sendTo(note.id, chat: chat.id, name: chat.name);
              },
            ),
          ),
        ),
      ],
    ),
  );
}

/// The project [project]'s chats a note or an ask goes to ([noteChatsOf]),
/// in Send to an agent's sheet and Ask an agent's (L153; A392), each the @
/// list's row (design page 16's `.ml-r`), its face and name, the one the
/// pointer rests on on the hover's ground; a click or a tap on one gives
/// it to [onChat]. With none, it says so. It reads the chats itself, as
/// the phone's sheet asks, and its sheet scrolls it.
class ChatsToSendTo extends HookConsumerWidget {
  const ChatsToSendTo({
    super.key,
    required this.project,
    this.only,
    required this.onChat,
  });

  final ProjectId project;

  /// The one chat it offers, when one alone may take it, as a review its
  /// chat holds (S567); null for each of the project's.
  final ChatId? only;

  final ValueChanged<Chat> onChat;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final chats = [
      for (final chat in noteChatsOf(
        project,
        ref.watch(chatsProvider).value ?? const [],
      ))
        if (only == null || chat.id == only) chat,
    ];
    final name = ref.watch(
      projectsProvider.select(
        (all) =>
            all.value?.where((each) => each.id == project).firstOrNull?.name,
      ),
    );
    // The row the pointer rests on, on the hover's ground.
    final resting = useState<ChatId?>(null);
    final inset = SendNoteSheet.insetIn(context);
    final corner = SheetPanel.rowCorner(
      context,
      padding: SendNoteSheet.padding,
    );
    if (chats.isEmpty) {
      return Padding(
        padding: inset.copyWith(bottom: 8),
        child: Text(
          // One started takes nothing that's for [only].
          only == null
              ? 'No open chat in ${name ?? 'this project'}. Start one, then '
                    'send it.'
              : 'The chat it belongs to is archived. Bring it back, then '
                    'send it.',
          style: TextStyle(
            fontSize: FontSizes.s,
            height: 1.5,
            color: palette.ink3,
          ),
        ),
      );
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 1,
      children: [
        for (final chat in chats)
          MentionRow(
            key: ValueKey(chat.id),
            corner: corner,
            found: (
              row: Mentionable(
                chat: chat,
                mention: Mention(chat.id, chat.name),
                about: '',
                stands: '',
                team: false,
              ),
              inName: TextRange.empty,
              inAbout: TextRange.empty,
            ),
            selected: resting.value == chat.id,
            onRest: () => resting.value = chat.id,
            onTap: () => onChat(chat),
          ),
      ],
    );
  }
}
