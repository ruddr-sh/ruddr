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
/// ([noteChatsOf]), each the @ list's row (design page 16's `.ml-r`), its
/// face and name; a click or a tap on one sends [note] to it
/// ([NotesNotifier.sendTo]), and closes it. With none, it says so. It reads
/// the chats itself, as the phone's sheet asks.
class SendNoteSheet extends HookConsumerWidget {
  const SendNoteSheet({super.key, required this.note, required this.close});

  final Note note;
  final VoidCallback close;

  /// How wide it is over the window, as the @ list is.
  static const width = MentionList.desktopWidth;

  /// Its head, and the tip and the label of what opens it.
  static const title = 'Send to an agent';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final chats = noteChatsOf(
      note.project,
      ref.watch(chatsProvider).value ?? const [],
    );
    final project = ref.watch(
      projectsProvider.select(
        (all) => all.value
            ?.where((project) => project.id == note.project)
            .firstOrNull
            ?.name,
      ),
    );
    // The row the pointer rests on, on the hover's ground.
    final resting = useState<ChatId?>(null);
    final phone = Popover.inSheet(context);
    // Words in from the panel's sides as the rows' are.
    final inset = EdgeInsets.symmetric(horizontal: phone ? 0 : 8);
    const padding = EdgeInsets.fromLTRB(6, 14, 6, 6);
    final corner = SheetPanel.rowCorner(context, padding: padding);
    return SheetPanel(
      width: width,
      padding: padding,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 8,
        children: [
          Padding(
            padding: inset,
            child: const SheetHead(glyph: Glyphs.message, title: title),
          ),
          if (chats.isEmpty)
            Padding(
              padding: inset.copyWith(bottom: 8),
              child: Text(
                'No chat in ${project ?? 'this project'} to send it to.',
                style: TextStyle(
                  fontSize: FontSizes.s,
                  height: 1.5,
                  color: palette.ink3,
                ),
              ),
            )
          else
            Flexible(
              child: GlideScrollView(
                bars: BarsAt.head,
                controller: Popover.scrollOf(context),
                child: Column(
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
                        onTap: () {
                          final notes = ref.read(
                            notesProvider(note.project).notifier,
                          );
                          close();
                          notes.sendTo(note.id, chat: chat.id, name: chat.name);
                        },
                      ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
