import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../model/chat.dart' show ChatId;
import '../model/chat_thread.dart' show ChatThreadId;
import '../model/thread.dart';

/// A chat, or a thread in it.
typedef LeftPlace = ({ChatId chat, ChatThreadId? thread});

/// What the window keeps of the chats and the threads you left, so that each
/// opens again as it was with nothing read: no heavier in all than [within]
/// bytes, what you left longest ago going first (A653). The one you left last
/// stays, whatever it weighs, for the way back to it. What goes is read again
/// as it opens, where it stood.
class LeftKept {
  LeftKept({required this.within});

  final int within;

  /// Each of them, the one left longest ago first.
  final _kept = <LeftPlace, ({int bytes, void Function() go})>{};
  var _bytes = 0;

  /// You left [place], what's kept of it weighing [bytes], which [go] lets go.
  /// What's past the bound goes right after, never at once: a chat or a thread
  /// is left as its provider goes, while which none may change, and what goes
  /// changes others.
  void left(
    LeftPlace place, {
    required int bytes,
    required void Function() go,
  }) {
    opened(place);
    _kept[place] = (bytes: bytes, go: go);
    _bytes += bytes;
    if (_bytes > within) scheduleMicrotask(_letGo);
  }

  void _letGo() {
    while (_bytes > within && _kept.length > 1) {
      final oldest = _kept.keys.first;
      final going = _kept[oldest]!;
      opened(oldest);
      going.go();
    }
  }

  /// [place] opened, or went: it's none of what you left.
  void opened(LeftPlace place) => _bytes -= _kept.remove(place)?.bytes ?? 0;
}

/// What this window keeps of what you left: 32 MiB of it, as of its pictures.
final leftKeptProvider = Provider((_) => LeftKept(within: 32 * 1024 * 1024));

/// About how many bytes [items] take: their words, at two a character, the
/// most a string takes, and as much again for each as its other fields do.
int bytesOfItems(Iterable<ThreadItem> items) =>
    items.fold(0, (bytes, item) => bytes + _anItem + 2 * _wordsIn(item));

/// About how many bytes a decision's or a page's card takes.
const bytesOfCard = 4096;

const _anItem = 512;

int _wordsIn(ThreadItem item) => switch (item) {
  YourMessage(:final text) ||
  AgentMessage(:final text) ||
  Thinking(:final text) ||
  Notice(:final text) ||
  FromAgent(:final text) ||
  TeamCall(:final text) => text.length,
  ToolCall(:final summary, :final files) =>
    (summary?.length ?? 0) +
        (files ?? const []).fold(0, (all, file) => all + file.length),
  _ => 0,
};
