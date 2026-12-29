import 'package:flutter/widgets.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../model/chat.dart';
import '../shell/chat_find_view.dart';
import '../shell/decisions_state.dart';
import 'page_screen.dart';

/// A chat's Find on the phone (A550; design page 129's `#phone-find`), over
/// its chat, from its ⋮: its field in the app bar, as the chat's Threads has
/// its own, over what it found, as the desktop's panel lists it. A tap on one
/// opens the chat there, over this ([FoundInChatBar]), and Back comes back to
/// it as you left it; Back from here is the chat where you were reading.
class FindScreen extends ConsumerWidget {
  const FindScreen({super.key, required this.chat});

  final ChatId chat;

  @override
  Widget build(BuildContext context, WidgetRef ref) => ListScreen(
    title: PanelKind.find.label,
    detail: ref.watch(
      chatsProvider.select(
        (chats) =>
            chats.value?.where((each) => each.id == chat).firstOrNull?.name,
      ),
    ),
    find: ChatFindField(chat: chat),
    child: ChatFoundList(chat: chat),
  );
}
