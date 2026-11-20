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
import '../widgets/tip.dart';
import 'chat_menu.dart';
import 'kept_choices.dart';
import 'new_chat.dart';
import 'warm_chat.dart';
import 'window_keys.dart' show Keys;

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
/// in its place that renames the chat ([NameInPlace]; shell.md, *Names are
/// yours to change*). Kept blank, the chat goes back to its agent's latest
/// title. A name kept shows at once, until the server took it and the
/// chat's row brought it ([keptNamesProvider]), and goes back if the server
/// refuses it. Rename in the chat's menu opens the field as a click does
/// ([renameAskProvider]).
class ChatName extends ConsumerWidget {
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
    final pending = ref.watch(
      keptNamesProvider.select((kept) => kept[chat.id]),
    );
    final id = chat.id;
    return NameInPlace(
      name: pending ?? chat.name,
      // Nothing for a chat its agent hasn't titled, whose name stands in
      // for one.
      opening: pending ?? (chat.titled ? chat.name : ''),
      style: style,
      shownStyle: pending == null && !chat.titled
          ? style.copyWith(color: untitled)
          : null,
      onKeep: (typed) => ref.read(keptNamesProvider.notifier).keep(id, typed),
      asked: ref.watch(renameAskProvider.select((ask) => ask == chat.id)),
      onAskTaken: () => ref.read(renameAskProvider.notifier).taken(id),
    );
  }
}

/// A new chat's name in its header, New chat until you give it one, which a
/// click or a tap turns into a field in its place as a chat's name does
/// ([ChatName]), and F2 too ([renameAskProvider], by [NewChat.id]). Its
/// first message starts its chat with the name you kept, which its agent's
/// titles never replace; left as New chat, its agent titles it (agents.md,
/// *A new chat takes its name as you make it*; L178).
class NewChatName extends ConsumerWidget {
  const NewChatName({
    super.key,
    required this.draft,
    required this.style,
    this.untitled,
  });

  final NewChat draft;

  /// The name's type, which the field keeps.
  final TextStyle style;

  /// New chat's colour while you haven't named it, when it differs.
  final Color? untitled;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final name = draft.name;
    return NameInPlace(
      name: name ?? 'New chat',
      // Nothing while you haven't named it, as for a chat its agent
      // hasn't titled.
      opening: name ?? '',
      style: style,
      shownStyle: name == null ? style.copyWith(color: untitled) : null,
      onKeep: ref.read(newChatProvider.notifier).keepName,
      asked: ref.watch(renameAskProvider.select((ask) => ask == NewChat.id)),
      onAskTaken: () => ref.read(renameAskProvider.notifier).taken(NewChat.id),
    );
  }
}

/// A name that a click or a tap turns into a field in its place
/// ([NameField]) to rename what it names: a chat's in its header
/// ([ChatName]), a thread's in its card's head. Enter, a click or a touch
/// elsewhere keeps what you typed, and Esc leaves the name as it was; what
/// was in the field as it opened, kept as it was, changes nothing. On the
/// desktop its tip says Rename. [asked] opens the field as a click does,
/// once the name shows, not warming out of sight, and tells [onAskTaken].
class NameInPlace extends HookWidget {
  const NameInPlace({
    super.key,
    required this.name,
    required this.opening,
    required this.style,
    required this.onKeep,
    this.shownStyle,
    this.asked = false,
    this.onAskTaken,
  });

  /// The name shown.
  final String name;

  /// What the field starts with as it opens.
  final String opening;

  /// The name's type, which the field keeps.
  final TextStyle style;

  /// The name's type while it shows, when it differs.
  final TextStyle? shownStyle;

  /// Keeps what you typed, its runs of whitespace one space and trimmed,
  /// when it isn't what the field opened with: the one given as the field
  /// opened, so that it renames what it named then.
  final ValueChanged<String> onKeep;

  final bool asked;
  final VoidCallback? onAskTaken;

  @override
  Widget build(BuildContext context) {
    final editing = useState(false);
    final field = useTextEditingController();
    final focus = useFocusNode(debugLabel: 'Name');
    // What the field renames, and what was in it as it opened.
    final renaming = useRef(onKeep);
    final opened = useRef('');

    void keep() {
      if (!editing.value) return;
      editing.value = false;
      final typed = foldedName(field.text);
      if (typed == foldedName(opened.value)) return;
      renaming.value(typed);
    }

    void startEditing() {
      renaming.value = onKeep;
      opened.value = opening;
      field.value = TextEditingValue(
        text: opening,
        selection: TextSelection(baseOffset: 0, extentOffset: opening.length),
      );
      editing.value = true;
    }

    // An ask opens it as the click does, the name shown, not warming out of
    // sight.
    final warm = WarmScope.of(context) != null;
    final starting = useRef(startEditing)..value = startEditing;
    final taking = useRef(onAskTaken)..value = onAskTaken;
    useEffect(() {
      if (!asked || warm) return null;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!context.mounted) return;
        taking.value?.call();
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
      return NameField(
        field: field,
        focus: focus,
        style: style,
        onKeep: keep,
        onLeave: () => editing.value = false,
      );
    }

    final shown = TouchTarget(
      child: MouseRegion(
        cursor: SystemMouseCursors.text,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: startEditing,
          child: Text(
            name,
            maxLines: 1,
            softWrap: false,
            overflow: TextOverflow.ellipsis,
            style: shownStyle ?? style,
          ),
        ),
      ),
    );
    return FormFactor.of(context) == FormFactor.phone
        ? shown
        : Tip(tip: 'Rename', keys: Keys.rename, child: shown);
  }
}

/// The field a name turns into as you rename it, in its place, as wide as
/// what is in it: a chat's in its header, on the well inside the line, and
/// a session's in Bring in's list, [ringed], on the page inside the
/// accent's ring (design page 17's `.nm.ed`). Enter keeps what you typed,
/// and so does a touch elsewhere, as a click does; Esc leaves the name as
/// it was. Its owner keeps what you typed as the focus leaves it.
class NameField extends StatelessWidget {
  const NameField({
    super.key,
    required this.field,
    required this.focus,
    required this.style,
    required this.onKeep,
    required this.onLeave,
    this.ringed = false,
  });

  final TextEditingController field;
  final FocusNode focus;

  /// The name's own type, which the field keeps.
  final TextStyle style;

  /// Keeps what was typed.
  final VoidCallback onKeep;

  /// Leaves the name as it was.
  final VoidCallback onLeave;

  /// Whether it is drawn on the page inside the accent's ring.
  final bool ringed;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return CallbackShortcuts(
      bindings: {
        // A keyboard's Enter, as well as the soft keyboard's Done.
        const SingleActivator(LogicalKeyboardKey.enter): onKeep,
        const SingleActivator(LogicalKeyboardKey.numpadEnter): onKeep,
        const SingleActivator(LogicalKeyboardKey.escape): onLeave,
      },
      child: Container(
        padding: ringed
            ? const EdgeInsets.symmetric(horizontal: 6, vertical: 2)
            : const EdgeInsets.symmetric(horizontal: 6),
        decoration: BoxDecoration(
          color: ringed ? palette.page : palette.well,
          borderRadius: BorderRadius.circular(Radii.control),
        ),
        foregroundDecoration: BoxDecoration(
          borderRadius: BorderRadius.circular(Radii.control),
          border: ringed
              ? Border.all(color: palette.accent, width: 1.5)
              : PixelBorder.allOf(context, color: palette.line),
        ),
        child: Material(
          type: MaterialType.transparency,
          child: IntrinsicWidth(
            child: TextField(
              controller: field,
              focusNode: focus,
              autofocus: true,
              maxLines: 1,
              onSubmitted: (_) => onKeep(),
              // A touch elsewhere keeps it, as a click does: a field keeps
              // its focus through a touch outside it.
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
}
