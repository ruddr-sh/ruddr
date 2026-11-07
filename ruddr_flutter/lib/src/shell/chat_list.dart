import 'package:flutter/material.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../model/chat.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../widgets/glide_column.dart';
import '../widgets/line_box.dart';
import '../widgets/state_fade.dart';
import 'attention.dart';
import 'chat_avatar.dart';
import 'new_chat.dart';
import 'open_chat.dart';
import 'time.dart';

/// Every chat by its latest activity (shell.md, *One list by activity*). A row
/// glides to its new place as activity reorders the list, and the selection
/// glides to the row of the chat you open.
class ChatList extends ConsumerWidget {
  const ChatList({super.key, required this.chats});

  final List<Chat> chats;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final open = ref.watch(openChatIdProvider);
    final draft = ref.watch(newChatProvider);
    final keys = ref.watch(chatKeysProvider);
    // A new chat has a row of its own until its chat comes, which carries on
    // in it.
    Key keyOf(Chat chat) => ValueKey<Object?>(
      chat.id == NewChat.id ? draft!.key : keys[chat.id] ?? chat.id,
    );
    final drafted = draft?.chat;
    final selected =
        drafted ?? chats.where((chat) => chat.id == open).firstOrNull;
    return GlideColumn(
      gap: 2,
      selected: selected == null ? null : keyOf(selected),
      selection: const RowSelection(),
      children: [
        for (final chat in byActivity([...chats, ?drafted]))
          ChatRow(
            key: keyOf(chat),
            chat: chat,
            selected: identical(chat, selected),
          ),
      ],
    );
  }
}

/// What a chat's row says under its name: why its agent stopped, while it
/// is stopped, else its latest message.
String latestOf(Chat chat) => switch (chat) {
  Chat(state: AgentState.stopped, :final stop?, :final kind) =>
    '${stopReason(stop, kind)}.',
  _ => chat.latest ?? '',
};

/// The selected row's ground, drawn under it.
class RowSelection extends StatelessWidget {
  const RowSelection({super.key});

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Palette.of(context).hoverRaised,
        borderRadius: BorderRadius.circular(Radii.control),
      ),
    );
  }
}

/// A chat in the list: its avatar, its name with its project muted, when it
/// last had something new, and its latest message muted. Tapping it opens the
/// chat.
class ChatRow extends HookConsumerWidget {
  const ChatRow({super.key, required this.chat, this.selected = false});

  final Chat chat;
  final bool selected;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final hovered = useState(false);
    final at = chat.latestAt;
    final now = useTime(
      ref.watch(clockProvider),
      (now) => at == null ? null : whenLabelChanges(at, now),
    );
    final muted = TextStyle(color: palette.ink3);
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => hovered.value = true,
      onExit: (_) => hovered.value = false,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        // A new chat's row is the open chat's already.
        onTap: chat.id == NewChat.id
            ? null
            : () => ref.read(openChatIdProvider.notifier).open(chat.id),
        child: StateFade(
          on: hovered.value,
          builder: (context, t, row) => Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
            decoration: BoxDecoration(
              color: palette.hoverRaised.withValues(
                alpha: palette.hoverRaised.a * t,
              ),
              borderRadius: BorderRadius.circular(Radii.control),
            ),
            child: row,
          ),
          child: Row(
            children: [
              ChatAvatar(
                chat: chat,
                ring: hovered.value || selected
                    ? palette.hoverRaised
                    : palette.surface,
              ),
              const SizedBox(width: 10),
              Expanded(
                // The page's grid: the time takes the room it needs at the
                // end of the first line, and the message ends under the name.
                child: Table(
                  columnWidths: const {
                    0: FlexColumnWidth(),
                    1: IntrinsicColumnWidth(),
                  },
                  defaultVerticalAlignment: TableCellVerticalAlignment.middle,
                  children: [
                    TableRow(
                      children: [
                        LineBox(
                          fontSize: FontSizes.m,
                          child: Text.rich(
                            TextSpan(
                              text: '${chat.name} ',
                              style: TextStyle(
                                fontWeight: FontWeight.w500,
                                // Muted until its agent titles it.
                                color: chat.titled ? null : palette.ink3,
                              ),
                              children: [
                                // A new chat with no folder yet has none.
                                if (chat.project.isNotEmpty)
                                  TextSpan(
                                    text: '· ${chat.project}',
                                    style: muted.copyWith(
                                      fontWeight: FontWeight.w400,
                                    ),
                                  ),
                              ],
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.only(left: 10),
                          child: Text(
                            at == null ? '' : whenLabel(at, now),
                            maxLines: 1,
                            softWrap: false,
                            style: muted.copyWith(
                              fontSize: FontSizes.xs,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                    TableRow(
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(top: 1),
                          child: LineBox(
                            fontSize: FontSizes.s,
                            child: Text(
                              latestOf(chat),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: muted.copyWith(fontSize: FontSizes.s),
                            ),
                          ),
                        ),
                        const SizedBox.shrink(),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
