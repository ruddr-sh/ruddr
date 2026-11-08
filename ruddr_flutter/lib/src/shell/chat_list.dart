import 'package:flutter/material.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../model/chat.dart';
import '../theme/palette.dart';
import '../theme/sizes.dart';
import '../theme/tokens.dart';
import '../widgets/glide_column.dart';
import '../widgets/line_box.dart';
import '../widgets/state_fade.dart';
import '../widgets/touch_target.dart';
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
      gap: Sizes.of(context).rowsGap,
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
    final sizes = Sizes.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: rowGround(context),
        borderRadius: BorderRadius.circular(sizes.rowRadius),
      ),
    );
  }
}

/// A list row's ground as it is hovered or chosen: the rail's raised hover,
/// or the page's on the phone (app.css's `.lrow:hover` and `.phone
/// .lrow:hover`).
Color rowGround(BuildContext context) {
  final palette = Palette.of(context);
  return Sizes.of(context).rowsOnPage ? palette.hover : palette.hoverRaised;
}

/// What a list row's avatar is ringed with, on its [ground]: the rail's or
/// the page's, or the row's own once it is hovered or chosen (app.css's
/// `--ring`).
Color rowRing(BuildContext context, {required bool ground}) {
  final palette = Palette.of(context);
  return switch ((Sizes.of(context).rowsOnPage, ground)) {
    (_, true) => rowGround(context),
    (true, false) => palette.page,
    (false, false) => palette.surface,
  };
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
    final sizes = Sizes.of(context);
    final ground = rowGround(context);
    final hovered = useState(false);
    final at = chat.latestAt;
    final now = useTime(
      ref.watch(clockProvider),
      (now) => at == null ? null : whenLabelChanges(at, now),
    );
    final muted = TextStyle(color: palette.ink3);
    // A new chat's row is the open chat's already.
    final opens = chat.id != NewChat.id;
    return TouchTarget(
      active: opens,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => hovered.value = true,
        onExit: (_) => hovered.value = false,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: opens
              ? () => ref.read(openChatIdProvider.notifier).open(chat.id)
              : null,
          child: StateFade(
            on: hovered.value,
            builder: (context, t, row) => Container(
              padding: sizes.rowPadding,
              decoration: BoxDecoration(
                color: ground.withValues(alpha: ground.a * t),
                borderRadius: BorderRadius.circular(sizes.rowRadius),
              ),
              child: row,
            ),
            child: Row(
              children: [
                ChatAvatar(
                  chat: chat,
                  size: sizes.avatar,
                  ring: rowRing(context, ground: hovered.value || selected),
                ),
                SizedBox(width: sizes.rowSpacing),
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
                            fontSize: sizes.rowName,
                            child: Text.rich(
                              TextSpan(
                                text: '${chat.name} ',
                                style: TextStyle(
                                  fontSize: sizes.rowName,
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
                            padding: EdgeInsets.only(left: sizes.rowSpacing),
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
                              fontSize: sizes.rowText,
                              child: Text(
                                latestOf(chat),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: muted.copyWith(fontSize: sizes.rowText),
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
      ),
    );
  }
}
