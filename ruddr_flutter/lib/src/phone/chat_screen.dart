import 'package:flutter/widgets.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../model/chat.dart';
import '../shell/chat_area.dart';
import '../shell/chat_avatar.dart';
import '../shell/new_chat.dart';
import '../shell/team.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../widgets/popover.dart';
import 'app_bar.dart';

/// A chat pushed over Home (the shell page's phone, Chat): its app bar, with
/// ←, the chat's avatar, and its name over its project, muted; then its
/// thread and the composer as the desktop has them, at the phone's sizes,
/// standing on the keyboard when one is up. A new chat's app bar has New
/// chat, muted, over its chips, whose menus rise as sheets.
///
/// A coordinator's app bar has its team's avatars, which open its team's
/// strip as a sheet (the phone page's chat, note 1). A member's chat comes
/// over its coordinator's, and its app bar has its name in the team over
/// its title, muted.
class ChatScreen extends ConsumerWidget {
  const ChatScreen({
    super.key,
    required this.known,
    required this.chat,
    this.draft,
  });

  /// What the chat is known by, as [ChatBody.known].
  final Object? known;

  final Chat chat;

  /// The new chat it is, until its agent starts.
  final NewChat? draft;

  /// The type size of the app bar's first line (`.ab-t b`).
  static const _titleSize = 16.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final draft = this.draft;
    final chats = draft == null
        ? ref.watch(chatsProvider).value ?? const <Chat>[]
        : const <Chat>[];
    final coordinator = switch (chat.coordinator) {
      final id? => chats.where((each) => each.id == id).firstOrNull,
      null => null,
    };
    final members = membersOf(chat, chats);
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PhoneAppBar(
            onBack: () => Navigator.of(context).maybePop(),
            actions: [
              if (members.isNotEmpty)
                Popover(
                  anchor: (context, toggle) =>
                      TeamButton(members: members, onTap: toggle),
                  panel: (context, close) =>
                      _TeamSheet(coordinator: chat.id, onOpened: close),
                ),
            ],
            title: Row(
              children: [
                ChatAvatar(
                  chat: chat,
                  size: 24,
                  dot: false,
                  ring: palette.page,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        switch ((draft, coordinator)) {
                          (null, final coordinator?) => teamNameOf(
                            chat,
                            coordinator,
                          ),
                          (null, null) => chat.name,
                          (_?, _) => 'New chat',
                        },
                        maxLines: 1,
                        softWrap: false,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: _titleSize,
                          fontWeight: FontWeight.w600,
                          height: 1.25,
                          // Muted until its agent titles it.
                          color:
                              draft == null &&
                                  (chat.titled || coordinator != null)
                              ? palette.ink
                              : palette.ink3,
                        ),
                      ),
                      if (draft == null)
                        Text(
                          coordinator == null ? chat.project : chat.name,
                          maxLines: 1,
                          softWrap: false,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: FontSizes.s,
                            height: 1.25,
                            color: palette.ink3,
                          ),
                        )
                      else
                        NewChatChips(draft: draft),
                    ],
                  ),
                ),
              ],
            ),
          ),
          // The thread's top border (the page's phone, Chat).
          Container(height: 1, color: palette.line),
          Expanded(
            child: ChatBody(known: known, chat: chat, draft: draft),
          ),
        ],
      ),
    );
  }
}

/// The team's strip as the phone's sheet: a row per member, which opens its
/// chat over its coordinator's and closes the sheet. It reads the team
/// itself, so the rows follow it while it's open.
class _TeamSheet extends ConsumerWidget {
  const _TeamSheet({required this.coordinator, required this.onOpened});

  final ChatId coordinator;
  final VoidCallback onOpened;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final chats = ref.watch(chatsProvider).value ?? const <Chat>[];
    final chat = chats.where((each) => each.id == coordinator).firstOrNull;
    return MenuPanel(
      children: [
        if (chat != null)
          for (final member in membersOf(chat, chats))
            StripRow(
              key: ValueKey(member.id),
              member: member,
              name: teamNameOf(member, chat),
              ground: palette.surface,
              onOpened: onOpened,
            ),
      ],
    );
  }
}
