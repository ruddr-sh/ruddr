import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../model/chat.dart' show ChatId;
import '../model/chat_thread.dart' show ChatThreadId;
import '../model/page_changes.dart' show PageChanges, RenderedElement;
import '../model/thread.dart';

/// A chat, a thread in it, or the run of a subagent of its agent's, by its id
/// (A766).
typedef LeftPlace = ({ChatId chat, ChatThreadId? thread, String? run});

/// What the window keeps of the places you left, as chats and their threads, so
/// that each opens again as it was with nothing read: no heavier in all than
/// [within] bytes, what you left longest ago going first (A653). What goes is
/// read again as it opens, where it stood.
class LeftKept<P extends Object> {
  LeftKept({required this.within, this.keepsLast = true, this.waits});

  final int within;

  /// Whether the one you left last stays, whatever it weighs, for the way back
  /// to it.
  final bool keepsLast;

  /// Whether what's kept of a place waits for you there, so that it stays,
  /// whatever it all weighs; with none, nothing does.
  final bool Function(P place)? waits;

  /// Each of them, the one left longest ago first.
  final _kept = <P, ({int bytes, void Function() go})>{};
  var _bytes = 0;

  /// You left [place], what's kept of it weighing [bytes], which [go] lets go.
  /// What's past the bound goes right after, never at once: a chat or a thread
  /// is left as its provider goes, while which none may change, and what goes
  /// changes others.
  void left(P place, {required int bytes, required void Function() go}) {
    opened(place);
    _kept[place] = (bytes: bytes, go: go);
    _bytes += bytes;
    if (_bytes > within) scheduleMicrotask(_letGo);
  }

  void _letGo() {
    for (final place in [..._kept.keys]) {
      if (_bytes <= within) return;
      if (keepsLast && place == _kept.keys.last) return;
      if (waits?.call(place) ?? false) continue;
      final going = _kept[place];
      opened(place);
      going?.go();
    }
  }

  /// [place] opened, or went: it's none of what you left.
  void opened(P place) => _bytes -= _kept.remove(place)?.bytes ?? 0;
}

/// What this window keeps of what you left: 32 MiB of it, as of its pictures.
final leftKeptProvider = Provider(
  (_) => LeftKept<LeftPlace>(within: 32 * 1024 * 1024),
);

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

/// About how many bytes what changed in a page takes, its paths.
int bytesOfChanges(PageChanges changes) => changes.outline.fold(
  _anElement,
  (bytes, path) => bytes + _aPath + 2 * path.length,
);

const _aPath = 24;

/// About how many bytes a page takes as rendered, by its [elements].
int bytesOfRendered(Iterable<RenderedElement> elements) => elements.fold(
  0,
  (bytes, each) =>
      bytes +
      _anElement +
      2 *
          (each.path.length +
              each.tag.length +
              each.attributes.length +
              each.ownText.length +
              each.textStart.length),
);

const _anElement = 160;
