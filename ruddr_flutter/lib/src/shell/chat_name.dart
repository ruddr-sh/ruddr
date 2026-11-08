import 'dart:async';

import 'package:flutter/foundation.dart';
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

/// [name] as the server keeps a chat's name: its runs of whitespace one
/// space, and trimmed.
String foldedName(String name) => name.trim().replaceAll(RegExp(r'\s+'), ' ');

/// The latest name kept for a chat from its field, by the save that sends
/// it.
@immutable
final class _Kept {
  const _Kept(
    this.save,
    this.name, {
    this.answered = false,
    this.brought = false,
  });

  /// Which save it is, the latest the highest.
  final int save;

  final String name;

  /// Whether the server answered it, taking it.
  final bool answered;

  /// Whether the chat's row brought it since the save was made.
  final bool brought;
}

/// The names kept from the chats' name fields, which their headers show in
/// place of their rows' names, by chat (shell.md, *Names are yours to
/// change*). A kept name shows until the server answers its save, the
/// chat's latest, and then until the row has brought it since that save was
/// made; from then on, the row's name shows. The rows count one by one as
/// they come, and none from before the save, but that a save of the name
/// the row shows as it's made has been brought, as has one that a listing
/// of every chat shows. An earlier save's answer or refusal changes nothing;
/// the latest's refusal brings back the row's name. Once the latest is
/// answered, the rows the server lists all again have the last word.
final keptNamesProvider = NotifierProvider<KeptNames, Map<ChatId, String>>(
  KeptNames.new,
);

class KeptNames extends Notifier<Map<ChatId, String>> {
  /// The latest save of each chat with a name kept.
  final _kept = <ChatId, _Kept>{};

  /// The name each of their rows had as it last came.
  final _rows = <ChatId, String>{};

  /// How many saves there have been, which numbers the next.
  var _saves = 0;

  @override
  Map<ChatId, String> build() {
    _kept.clear();
    _rows.clear();
    ref.listen(chatsProvider, (_, chats) {
      if (chats.value case final chats?) _heard(chats);
    });
    return const {};
  }

  /// Renames [chat] [name], folded, or clears your name for it when [name]
  /// is blank, its agent's latest title showing again.
  void keep(ChatId chat, String name) {
    final save = ++_saves;
    _kept.remove(chat);
    _rows.remove(chat);
    if (name.isNotEmpty) {
      final row = _rowOf(chat, ref.read(chatsProvider).value);
      // A name the row shows as the save is made has been brought: the
      // server sends no row for the name a row has already. Any other row
      // from before the save never counts.
      _kept[chat] = _Kept(save, name, brought: row?.name == name);
      if (row != null) _rows[chat] = row.name;
    }
    _show();
    unawaited(
      ref
          .read(backendProvider)
          .rename(chat, name.isEmpty ? null : name)
          .then(
            // An answer that comes once the window has gone does nothing.
            (_) {
              if (ref.mounted) _answered(chat, save);
            },
            onError: (Object _) {
              if (ref.mounted) _refused(chat, save);
            },
          ),
    );
  }

  static Chat? _rowOf(ChatId chat, List<Chat>? chats) =>
      chats?.where((each) => each.id == chat).firstOrNull;

  /// Takes the server's answer to [chat]'s save [save]: the latest's settles
  /// it once its row brought it, or with the next that does.
  void _answered(ChatId chat, int save) {
    final kept = _kept[chat];
    if (kept == null || kept.save != save) return;
    if (kept.brought) {
      _kept.remove(chat);
    } else {
      _kept[chat] = _Kept(save, kept.name, answered: true);
    }
    _show();
  }

  /// Takes the server's refusal of [chat]'s save [save]: the latest's
  /// brings back the row's name.
  void _refused(ChatId chat, int save) {
    if (_kept[chat]?.save != save) return;
    _kept.remove(chat);
    _show();
  }

  /// Hears [chats] as they came: each row that brings a kept name since its
  /// save counts, and once the server answered the save, settles it, as do
  /// the rows it lists all again.
  void _heard(List<Chat> chats) {
    if (_kept.isEmpty) return;
    final relisted = chats is ChatListing && chats.resync;
    for (final MapEntry(key: chat, value: kept) in [..._kept.entries]) {
      final row = _rowOf(chat, chats);
      if (row == null) continue;
      // A row brings the kept name as it changes to it; a listing shows it
      // whether it changed or not.
      final brought =
          kept.brought ||
          (row.name == kept.name && (relisted || row.name != _rows[chat]));
      _rows[chat] = row.name;
      if (kept.answered && (brought || relisted)) {
        _kept.remove(chat);
      } else if (brought && !kept.brought) {
        _kept[chat] = _Kept(kept.save, kept.name, brought: true);
      }
    }
    _show();
  }

  /// Shows the names kept, telling the headers only of a change.
  void _show() {
    final shown = {
      for (final MapEntry(:key, :value) in _kept.entries) key: value.name,
    };
    if (!mapEquals(shown, state)) state = shown;
  }
}

/// A chat's name in its header, which a click or a tap turns into a field
/// in its place that renames the chat (shell.md, *Names are yours to
/// change*). Enter, a click or a touch elsewhere keeps what you typed, and
/// Esc leaves the name as it was; what was in the field as it opened, kept
/// as it was, changes nothing. Kept blank, the chat goes back to its agent's
/// latest title. A name kept shows at once, until the server took it and
/// the chat's row brought it ([keptNamesProvider]), and goes back if the
/// server refuses it. On the desktop the name's tip says Rename.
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
            border: Border.all(color: palette.line),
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
          onTap: () {
            renaming.value = chat.id;
            opened.value = shownName;
            field.value = TextEditingValue(
              text: shownName,
              selection: TextSelection(
                baseOffset: 0,
                extentOffset: shownName.length,
              ),
            );
            editing.value = true;
          },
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
