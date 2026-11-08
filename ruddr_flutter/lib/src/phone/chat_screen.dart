import 'package:flutter/widgets.dart';

import '../model/chat.dart';
import '../shell/chat_area.dart';
import '../shell/chat_avatar.dart';
import '../shell/new_chat.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import 'app_bar.dart';

/// A chat pushed over Home (the shell page's phone, Chat): its app bar, with
/// ←, the chat's avatar, and its name over its project, muted; then its
/// thread and the composer as the desktop has them, at the phone's sizes,
/// standing on the keyboard when one is up. A new chat's app bar has New
/// chat, muted, over its chips, whose menus rise as sheets.
class ChatScreen extends StatelessWidget {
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
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final draft = this.draft;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PhoneAppBar(
            onBack: () => Navigator.of(context).maybePop(),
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
                        draft == null ? chat.name : 'New chat',
                        maxLines: 1,
                        softWrap: false,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: _titleSize,
                          fontWeight: FontWeight.w600,
                          height: 1.25,
                          // Muted until its agent titles it.
                          color: draft == null && chat.titled
                              ? palette.ink
                              : palette.ink3,
                        ),
                      ),
                      if (draft == null)
                        Text(
                          chat.project,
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
