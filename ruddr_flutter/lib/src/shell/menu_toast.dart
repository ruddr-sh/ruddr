import 'package:flutter/material.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../model/chat.dart';
import '../theme/palette.dart';
import '../theme/sizes.dart';
import '../theme/text_size.dart';
import '../widgets/glyph.dart';
import '../widgets/toast.dart';
import 'chat_menu.dart';
import 'team.dart';

/// What a menu's toast says: its head, with its [glyph] before it when it
/// has one, the line under it when it has one, its [action] at its end
/// when it has one, and how many times one has shown, so that another
/// shows its own.
typedef MenuToastSaid = ({
  String head,
  GlyphData? glyph,
  String? line,
  MenuToastAction? action,
  int shown,
});

/// A menu toast's button: its [label], and what a click on it does, [onTap],
/// as the toast goes, as the paired phone's Anywhere opens the R's menu
/// (A438).
typedef MenuToastAction = ({String label, VoidCallback onTap});

/// What a chat's menu says it did, or why it didn't, while its toast shows
/// (A101, A119), that a Start fresh waits for its agent's shells (L445),
/// and what Pair a phone says once a phone paired (A308).
final menuToastProvider = NotifierProvider<MenuToast, MenuToastSaid?>(
  MenuToast.new,
);

class MenuToast extends Notifier<MenuToastSaid?> {
  var _shown = 0;

  @override
  MenuToastSaid? build() => null;

  /// Shows [head], with [glyph] before it, [line] under it and [action] at
  /// its end.
  void show(
    String head, {
    GlyphData? glyph,
    String? line,
    MenuToastAction? action,
  }) => state = (
    head: head,
    glyph: glyph,
    line: line,
    action: action,
    shown: ++_shown,
  );

  /// Says [refusal]'s words, as the server gave them, of [chat] ([showOf]).
  void showRefused(ChatId chat, Refused refusal) =>
      showOf(chat, refusal.reason);

  /// Says [words] under [chat]'s name as its row has it; alone, once the chat
  /// is gone (L320).
  void showOf(ChatId chat, String words) {
    switch (nameOf(chat)) {
      case final name?:
        show(name, line: words);
      case null:
        show(words);
    }
  }

  /// Says that [chat], by its name as its row has it, starts fresh once its
  /// agent's shells end (L445), with no Undo: its fresh start's toast comes
  /// then. Returns how many times one has shown, which this one is.
  int showFreshAtRest(ChatId chat) {
    show('${nameOf(chat) ?? 'It'} starts fresh once its shells end');
    return _shown;
  }

  /// [chat]'s name as its row has it, in its team; null once it's gone.
  String? nameOf(ChatId chat) {
    final chats = ref.read(chatsProvider).value;
    Chat? named(ChatId id) => chats?.where((each) => each.id == id).firstOrNull;
    final chatOf = named(chat);
    if (chatOf == null) return null;
    final coordinator = switch (chatOf.coordinator) {
      final id? => named(id),
      null => null,
    };
    return teamNameOf(chatOf, coordinator);
  }

  /// Which toast shows, or showed last ([MenuToastSaid.shown]), for what
  /// takes its own down before its time.
  int get showing => _shown;

  /// Takes the toast down once its time is up.
  void gone(int shown) {
    if (state?.shown == shown) state = null;
  }
}

/// The toast of words that a chat's menu leaves, with no action: a Review
/// the server refused, and why, in the server's words (A101; review.md, *A
/// chat's own work*), as a branch with no commit beyond its base; the role
/// a chat takes, or keeps, from Role… (A119); and a phone paired, whose
/// Anywhere, while no plan is held, opens the R's menu on its offer, and
/// takes the toast down (A438). Where Start fresh's stands, as that one
/// rises in and fades out, after as long.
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
              head: Row(
                spacing: 8,
                children: [
                  if (said.glyph case final glyph?)
                    Glyph(glyph, size: 14, color: palette.ink),
                  Flexible(
                    child: Text(
                      said.head,
                      maxLines: TextSize.larger(context) ? 3 : 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: sizes.rowName,
                        fontWeight: FontWeight.w600,
                        color: palette.ink,
                      ),
                    ),
                  ),
                ],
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
              onOpen: switch (said.action) {
                final action? => () {
                  ref.read(menuToastProvider.notifier).gone(said.shown);
                  action.onTap();
                },
                null => null,
              },
              action: said.action?.label ?? 'Open',
            ),
          ),
        ),
        null => const SizedBox.shrink(),
      },
    );
    return FreshToastLayer.placedAtFoot(context, ref, toast);
  }
}
