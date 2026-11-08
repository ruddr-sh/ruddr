import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../model/chat.dart';

/// Your latest choice for a chat, by the save that sends it.
@immutable
final class _Kept<T> {
  const _Kept(
    this.save,
    this.value, {
    this.answered = false,
    this.brought = false,
  });

  /// Which save it is, the latest the highest.
  final int save;

  final T value;

  /// Whether the server answered it, taking it.
  final bool answered;

  /// Whether the chat's row brought it since the save was made.
  final bool brought;

  _Kept<T> copyWith({bool? answered, bool? brought}) => _Kept(
    save,
    value,
    answered: answered ?? this.answered,
    brought: brought ?? this.brought,
  );
}

/// What you chose for each chat of something its row shows too, such as
/// its name or its idle rule, which the window shows in place of the row's
/// (shell.md, *Names are yours to change*). A choice shows until the server
/// answers its save, the chat's latest, and then until the row has brought
/// it since that save was made; from then on, the row's shows. The rows
/// count one by one as they come, and none from before the save. A save of
/// what the row shows as it's made has been brought, as the server sends no
/// row for what a row has already, once none of the saves before it is
/// open, a blank one's too, which keeps nothing to show: each closes as the
/// server answers or refuses it, and until the last closes, the row brings
/// it by changing to it. A listing of every chat brings what it shows. The
/// latest's refusal brings back the row's. Once the latest is answered, the
/// rows the server lists all again have the last word.
abstract class KeptChoices<T extends Object> extends Notifier<Map<ChatId, T>> {
  /// The latest save of each chat with a choice kept.
  final _kept = <ChatId, _Kept<T>>{};

  /// What each of their rows showed as it last came.
  final _rows = <ChatId, T>{};

  /// Each chat's saves since its latest choice settled that the server
  /// hasn't answered or refused yet, a blank one's too: each can still
  /// bring a row of its own.
  final _open = <ChatId, Set<int>>{};

  /// How many saves there have been, which numbers the next.
  var _saves = 0;

  /// What [row] shows of the choice.
  T shownBy(Chat row);

  /// Takes the server's refusal of any save, the latest or an earlier one,
  /// once the choices took it.
  void refused(Object error, StackTrace stack) {}

  @override
  Map<ChatId, T> build() {
    _kept.clear();
    _rows.clear();
    _open.clear();
    ref.listen(chatsProvider, (_, chats) {
      if (chats.value case final chats?) _heard(chats);
    });
    return const {};
  }

  /// Makes [value] [chat]'s latest choice, and sends it with [save]; null
  /// keeps none, so that the row's shows, as a name cleared for its agent's
  /// titles does.
  @protected
  void choose(ChatId chat, T? value, Future<void> Function() save) {
    final made = ++_saves;
    _kept.remove(chat);
    _rows.remove(chat);
    final open = _open.putIfAbsent(chat, () => {});
    if (value != null) {
      final row = _rowOf(chat, ref.read(chatsProvider).value);
      final shown = row == null ? null : shownBy(row);
      // A value the row shows as the save is made has been brought, once no
      // earlier save can bring a row first. Any other row from before the
      // save never counts.
      _kept[chat] = _Kept(made, value, brought: open.isEmpty && shown == value);
      if (shown != null) _rows[chat] = shown;
    }
    open.add(made);
    _show();
    unawaited(
      save().then(
        // An answer that comes once the window has gone does nothing.
        (_) {
          if (ref.mounted) _answered(chat, made);
        },
        onError: (Object error, StackTrace stack) {
          if (!ref.mounted) return;
          _refused(chat, made);
          refused(error, stack);
        },
      ),
    );
  }

  static Chat? _rowOf(ChatId chat, List<Chat>? chats) =>
      chats?.where((each) => each.id == chat).firstOrNull;

  /// Settles [chat]'s latest choice: its row shows from then on, and no
  /// save before it waits.
  void _settle(ChatId chat) {
    _kept.remove(chat);
    _open.remove(chat);
  }

  /// Closes [chat]'s save [save], which the server answered or refused: once
  /// no save before the latest is open, a row that shows the latest's
  /// choice has brought it.
  void _close(ChatId chat, int save) {
    final open = _open[chat]?..remove(save);
    if (open != null && open.isEmpty) _open.remove(chat);
    final kept = _kept[chat];
    if (kept == null || kept.save == save || kept.brought) return;
    final earlier = open?.where((each) => each != kept.save) ?? const [];
    if (earlier.isNotEmpty || _rows[chat] != kept.value) return;
    if (kept.answered) {
      _settle(chat);
    } else {
      _kept[chat] = kept.copyWith(brought: true);
    }
  }

  /// Takes the server's answer to [chat]'s save [save], which closes it: the
  /// latest's settles its choice once its row brought it, or with the next
  /// row that does.
  void _answered(ChatId chat, int save) {
    _close(chat, save);
    final kept = _kept[chat];
    if (kept != null && kept.save == save) {
      if (kept.brought) {
        _settle(chat);
      } else {
        _kept[chat] = kept.copyWith(answered: true);
      }
    }
    _show();
  }

  /// Takes the server's refusal of [chat]'s save [save], which closes it:
  /// the latest's brings back the row's.
  void _refused(ChatId chat, int save) {
    _close(chat, save);
    if (_kept[chat]?.save == save) _kept.remove(chat);
    _show();
  }

  /// Hears [chats] as they came: each row that brings a kept choice since
  /// its save counts, and once the server answered the save, settles it, as
  /// do the rows it lists all again.
  void _heard(List<Chat> chats) {
    if (_kept.isEmpty) return;
    final relisted = chats is ChatListing && chats.resync;
    for (final MapEntry(key: chat, value: kept) in [..._kept.entries]) {
      final row = _rowOf(chat, chats);
      if (row == null) continue;
      final shown = shownBy(row);
      // A row brings the kept choice as it changes to it; a listing shows it
      // whether it changed or not.
      final brought =
          kept.brought ||
          (shown == kept.value && (relisted || shown != _rows[chat]));
      _rows[chat] = shown;
      if (kept.answered && (brought || relisted)) {
        _settle(chat);
      } else if (brought && !kept.brought) {
        _kept[chat] = kept.copyWith(brought: true);
      }
    }
    _show();
  }

  /// Shows the choices kept, telling those that show them only of a change.
  void _show() {
    final shown = {
      for (final MapEntry(:key, :value) in _kept.entries) key: value.value,
    };
    if (!mapEquals(shown, state)) state = shown;
  }
}
