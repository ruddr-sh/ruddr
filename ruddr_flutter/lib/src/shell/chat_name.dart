import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../model/chat.dart';
import '../theme/form_factor.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../widgets/touch_target.dart';
import '../widgets/whole_pixels.dart';
import 'chat_menu.dart';
import 'kept_choices.dart';
import 'warm_chat.dart';

/// [name] as the server keeps a chat's name: its runs of whitespace one
/// space, and trimmed.
String foldedName(String name) => name.trim().replaceAll(RegExp(r'\s+'), ' ');

/// The names kept from the chats' name fields, which their headers show in
/// place of their rows' names, by chat (shell.md, *Names are yours to
/// change*), by [KeptChoices]' rule: a kept name shows until the server took
/// it and the chat's row brought it, and the latest's refusal brings back
/// the row's name.
final keptNamesProvider = NotifierProvider<KeptNames, Map<ChatId, String>>(
  KeptNames.new,
);

class KeptNames extends KeptChoices<String> {
  @override
  String shownBy(Chat row) => row.name;

  /// Renames [chat] [name], folded, or clears your name for it when [name]
  /// is blank, its agent's latest title showing again.
  void keep(ChatId chat, String name) {
    final yours = name.isEmpty ? null : name;
    choose(chat, yours, () => ref.read(backendProvider).rename(chat, yours));
  }
}

/// A chat's name in its header, which a click or a tap turns into a field
/// in its place that renames the chat (shell.md, *Names are yours to
/// change*). Enter, a click or a touch elsewhere keeps what you typed, and
/// Esc leaves the name as it was; what was in the field as it opened, kept
/// as it was, changes nothing. Kept blank, the chat goes back to its agent's
/// latest title. A name kept shows at once, until the server took it and
/// the chat's row brought it ([keptNamesProvider]), and goes back if the
/// server refuses it. On the desktop the name's tip says Rename. Rename in
/// the chat's menu opens the field as a click does ([renameAskProvider]).
class ChatName extends HookConsumerWidget {
  const ChatName({
    super.key,
    required this.chat,
    required this.style,
    this.untitled,
  });

  final Chat chat;

  /// The name's type, which the field keeps.
  final TextStyle style;

  /// The name's colour while its agent hasn't titled the chat, when it
  /// differs, as until then the name stands in for one.
  final Color? untitled;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final editing = useState(false);
    final field = useTextEditingController();
    final focus = useFocusNode(debugLabel: 'Chat name');
    // The chat the field renames, and what was in it as it opened.
    final renaming = useRef(chat.id);
    final opened = useRef('');
    final pending = ref.watch(
      keptNamesProvider.select((kept) => kept[chat.id]),
    );
    // What the field starts with: the name shown, or nothing for a chat its
    // agent hasn't titled, whose name stands in for one.
    final shownName = pending ?? (chat.titled ? chat.name : '');

    void keep() {
      if (!editing.value) return;
      editing.value = false;
      final typed = foldedName(field.text);
      if (typed == foldedName(opened.value)) return;
      ref.read(keptNamesProvider.notifier).keep(renaming.value, typed);
    }

    void startEditing() {
      renaming.value = chat.id;
      opened.value = shownName;
      field.value = TextEditingValue(
        text: shownName,
        selection: TextSelection(baseOffset: 0, extentOffset: shownName.length),
      );
      editing.value = true;
    }

    // Rename in the chat's menu opens it as the click does, the chat shown,
    // not warming out of sight.
    final asked = ref.watch(renameAskProvider.select((ask) => ask == chat.id));
    final warm = WarmScope.of(context) != null;
    final starting = useRef(startEditing)..value = startEditing;
    useEffect(() {
      if (!asked || warm) return null;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!context.mounted) return;
        ref.read(renameAskProvider.notifier).taken(chat.id);
        starting.value();
      });
      return null;
    }, [asked, warm]);

    // The focus leaves with the latest of what the field knows.
    final keeping = useRef(keep)..value = keep;
    useEffect(() {
      void moved() {
        if (!focus.hasFocus) keeping.value();
      }

      focus.addListener(moved);
      return () => focus.removeListener(moved);
    }, [focus]);

    if (editing.value) {
      return CallbackShortcuts(
        bindings: {
          // A keyboard's Enter, as well as the soft keyboard's Done.
          const SingleActivator(LogicalKeyboardKey.enter): keep,
          const SingleActivator(LogicalKeyboardKey.numpadEnter): keep,
          const SingleActivator(LogicalKeyboardKey.escape): () =>
              editing.value = false,
        },
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          decoration: BoxDecoration(
            color: palette.well,
            borderRadius: BorderRadius.circular(Radii.control),
          ),
          foregroundDecoration: BoxDecoration(
            borderRadius: BorderRadius.circular(Radii.control),
            border: PixelBorder.allOf(context, color: palette.line),
          ),
          child: Material(
            type: MaterialType.transparency,
            child: IntrinsicWidth(
              child: TextField(
                controller: field,
                focusNode: focus,
                autofocus: true,
                maxLines: 1,
                onSubmitted: (_) => keep(),
                // A touch elsewhere keeps it, as a click does: a field
                // keeps its focus through a touch outside it.
                onTapOutside: (_) => focus.unfocus(),
                cursorColor: palette.ink,
                // The name's own type, not the field's from the theme.
                style: style.copyWith(letterSpacing: 0, height: 1.2),
                decoration: const InputDecoration(
                  isCollapsed: true,
                  contentPadding: EdgeInsets.zero,
                  border: InputBorder.none,
                ),
              ),
            ),
          ),
        ),
      );
    }

    final name = TouchTarget(
      child: MouseRegion(
        cursor: SystemMouseCursors.text,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: startEditing,
          child: Text(
            pending ?? chat.name,
            maxLines: 1,
            softWrap: false,
            overflow: TextOverflow.ellipsis,
            style: pending == null && !chat.titled
                ? style.copyWith(color: untitled)
                : style,
          ),
        ),
      ),
    );
    return FormFactor.of(context) == FormFactor.phone
        ? name
        : Tooltip(message: 'Rename', child: name);
  }
}
