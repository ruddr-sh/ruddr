import 'package:flutter/material.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../model/chat.dart';
import '../theme/palette.dart';
import '../theme/sizes.dart';
import '../widgets/toast.dart';
import 'chat_menu.dart';
import 'team.dart';

/// What a chat's menu says it did, or why it didn't, while its toast shows
/// (A101, A119): its head, the line under it when it has one, and how many
/// times one has shown, so that another shows its own.
final menuToastProvider =
    NotifierProvider<MenuToast, ({String head, String? line, int shown})?>(
      MenuToast.new,
    );

class MenuToast extends Notifier<({String head, String? line, int shown})?> {
  var _shown = 0;

  @override
  ({String head, String? line, int shown})? build() => null;

  /// Shows [head], with [line] under it.
  void show(String head, {String? line}) =>
      state = (head: head, line: line, shown: ++_shown);

  /// Says [refusal]'s words, as the server gave them, under [chat]'s name
  /// as its row has it; alone, once the chat is gone (L320).
  void showRefused(ChatId chat, Refused refusal) {
    final chats = ref.read(chatsProvider).value;
    Chat? named(ChatId id) => chats?.where((each) => each.id == id).firstOrNull;
    final refused = named(chat);
    final coordinator = switch (refused?.coordinator) {
      final id? => named(id),
      null => null,
    };
    switch (refused) {
      case final refused?:
        show(teamNameOf(refused, coordinator), line: refusal.reason);
      case null:
        show(refusal.reason);
    }
  }

  /// Takes the toast down once its time is up.
  void gone(int shown) {
    if (state?.shown == shown) state = null;
  }
}

/// The toast of words alone that a chat's menu leaves, with no action: a
/// Review the server refused, and why, in the server's words (A101;
/// review.md, *A chat's own work*), as a branch with no commit beyond its
/// base; the role a chat takes, or keeps, from Role… (A119). Where Start
/// fresh's stands, as that one rises in and fades out, after as long.
class MenuToastLayer extends ConsumerWidget {
  const MenuToastLayer({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final sizes = Sizes.of(context);
    final said = ref.watch(menuToastProvider);
    final showing = said == null ? null : ValueKey(('menu', said.shown));
    final toast = ToastSwitcher(
      showing: showing,
      alignment: Alignment.bottomRight,
      child: switch (said) {
        final said? => ToastStay(
          key: showing,
          shown: said.shown,
          onGone: () => ref.read(menuToastProvider.notifier).gone(said.shown),
          child: ToastFrame(
            child: ToastBody(
              head: Text(
                said.head,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: sizes.rowName,
                  fontWeight: FontWeight.w600,
                  color: palette.ink,
                ),
              ),
              line: switch (said.line) {
                final line? => Text(
                  line,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: sizes.rowText,
                    color: palette.ink3,
                  ),
                ),
                null => null,
              },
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
