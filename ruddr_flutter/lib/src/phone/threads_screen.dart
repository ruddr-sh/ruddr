import 'package:flutter/widgets.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../model/chat.dart';
import '../shell/chat_threads.dart';
import '../shell/decisions_state.dart';
import 'page_screen.dart';

/// A chat's threads on the phone, over its chat (design page 11, *Phone*,
/// lane B; threads.md, *The phone*), from its app bar's Threads: the
/// desktop's cards on the margin's ground, Answered at its line until a tap
/// opens it whole in its card, the box at the foot; a long thread on a
/// screen of its own from its card's head, its topic over its chat in the
/// app bar, where a tap on it edits it in place ([ThreadTitle]). Back goes
/// up one level, as ‹ does: a thread back into its card, a card back among
/// the others, then the chat.
class ThreadsScreen extends ConsumerWidget {
  const ThreadsScreen({super.key, required this.chat});

  final ChatId chat;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final shows = ref.watch(sidePanelProvider.select((p) => p.threadShows));
    final name = ref.watch(
      chatsProvider.select(
        (chats) =>
            chats.value?.where((each) => each.id == chat).firstOrNull?.name,
      ),
    );
    final whole = switch (shows) {
      ThreadFocus(:final thread, panel: true) => ref.watch(
        chatThreadProvider((chat, thread)),
      ),
      _ => null,
    };
    return PopScope(
      canPop: shows is ThreadList,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) ref.read(sidePanelProvider.notifier).up();
      },
      child: ListScreen(
        title: whole?.topic ?? PanelKind.threads.label,
        named: switch (whole) {
          final whole? => (style) => ThreadTitle(
            chat: chat,
            thread: whole,
            style: style,
          ),
          null => null,
        },
        detail: whole == null ? name : 'Thread · ${name ?? ''}',
        child: whole == null
            ? ChatThreads(chat: chat)
            : ThreadWhole(chat: chat, thread: whole, bar: false),
      ),
    );
  }
}
