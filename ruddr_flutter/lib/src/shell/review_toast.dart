import 'package:flutter/material.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart' show chatsProvider;
import '../model/chat.dart';
import '../theme/palette.dart';
import '../theme/sizes.dart';
import '../widgets/toast.dart';
import 'chat_menu.dart';

/// Why a chat's Review didn't open, in the server's words, while its toast
/// shows (A101), with how many times one has, so that another shows its
/// own.
final reviewToastProvider =
    NotifierProvider<ReviewToast, ({ChatId chat, String reason, int shown})?>(
      ReviewToast.new,
    );

class ReviewToast extends Notifier<({ChatId chat, String reason, int shown})?> {
  var _shown = 0;

  @override
  ({ChatId chat, String reason, int shown})? build() => null;

  /// Shows why [chat]'s Review didn't open, [reason].
  void show(ChatId chat, String reason) =>
      state = (chat: chat, reason: reason, shown: ++_shown);

  /// Takes the toast down once its time is up.
  void gone(int shown) {
    if (state?.shown == shown) state = null;
  }
}

/// The toast of a Review the server refused (A101; review.md, *A chat's own
/// work*): that the chat has no review yet, and why, in the server's words,
/// as a branch with no commit beyond its base. Where Start fresh's stands,
/// as that one rises in and fades out, after as long.
class ReviewToastLayer extends ConsumerWidget {
  const ReviewToastLayer({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final sizes = Sizes.of(context);
    final refused = ref.watch(reviewToastProvider);
    final name = refused == null
        ? null
        : ref.watch(
            chatsProvider.select(
              (chats) => chats.value
                  ?.where((chat) => chat.id == refused.chat)
                  .firstOrNull
                  ?.name,
            ),
          );
    final showing = refused == null
        ? null
        : ValueKey(('review', refused.shown));
    final toast = ToastSwitcher(
      showing: showing,
      alignment: Alignment.bottomRight,
      child: switch (refused) {
        final refused? => ToastStay(
          key: showing,
          shown: refused.shown,
          onGone: () =>
              ref.read(reviewToastProvider.notifier).gone(refused.shown),
          child: ToastFrame(
            child: ToastBody(
              head: Text(
                'No review of ${name ?? 'this chat'} yet',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: sizes.rowName,
                  fontWeight: FontWeight.w600,
                  color: palette.ink,
                ),
              ),
              line: Text(
                refused.reason,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: sizes.rowText, color: palette.ink3),
              ),
              onOpen: null,
            ),
          ),
        ),
        null => const SizedBox.shrink(),
      },
    );
    return FreshToastLayer.placedAtFoot(context, ref, toast);
  }
}
