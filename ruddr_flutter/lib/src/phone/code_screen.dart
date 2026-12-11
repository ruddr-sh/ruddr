import 'package:flutter/widgets.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../model/chat.dart';
import '../model/page.dart';
import '../shell/decisions_state.dart';
import '../shell/files_view.dart' show ChatCode;
import '../shell/on_show.dart';
import '../shell/phone_decision.dart';
import '../shell/review_pane.dart';
import 'page_screen.dart' show ListScreen;

// A chat's Code on the phone (A156; review.md, *Round 4*, Where a review
// opens: "The phone has Code too"): its work and its worktree's files from
// its doors row, and a review over them, as the side panel's Code holds
// them on the desktop.

/// Chat [chat]'s code on the phone, over its chat, from its doors row's
/// Code: Code's switch over its work, a row opening its review over it, or
/// its worktree's files ([ChatCode]), Code over the chat's name in the app
/// bar. Back goes to the chat.
class ChatCodeScreen extends ConsumerWidget {
  const ChatCodeScreen({super.key, required this.chat});

  final ChatId chat;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final shows = ref.watch(sidePanelProvider.select((p) => p.code.shows));
    final name = ref.watch(
      chatsProvider.select(
        (chats) =>
            chats.value?.where((each) => each.id == chat).firstOrNull?.name,
      ),
    );
    return ListScreen(
      title: PanelKind.code.label,
      detail: name,
      child: ChatCode(chat: chat, shows: shows),
    );
  }
}

/// Review [review] on the phone, full screen, as the side panel's Code
/// holds it: its list and its code in its own pane, its threads in the
/// page's sheet (A103), never a page (A156). It shows while no decision is
/// over it.
class ReviewScreen extends ConsumerWidget {
  const ReviewScreen({super.key, required this.review});

  final PageId review;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final code = ref.watch(sidePanelProvider.select((panel) => panel.code));
    // On show while no decision stands over it: only what reads that builds
    // as one comes or goes (A280).
    return Consumer(
      builder: (context, ref, pane) => OnShow(
        active: ref.watch(phoneDecisionProvider) == null,
        child: pane!,
      ),
      child: ReviewPane(
        key: ValueKey(review),
        page: review,
        expanded: false,
        threads: code.reviewThreads,
        shows: code.reviewShows,
        goes: code.reviewGoes,
      ),
    );
  }
}
