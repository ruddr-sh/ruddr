import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:ruddr_client/find_words.dart';

import '../backend/backend.dart';
import '../model/chat_find.dart';
import 'chat_find.dart' show chatsFindProvider;
import 'on_its_way.dart';

// What the Find among your chats looks for in their messages (A630; shell.md,
// *One Find*; design page 133): it looks at each key, as the server reads,
// and nothing you type waits for it.

/// What a Find among your chats found in their messages.
@immutable
class MessagesFinding {
  const MessagesFinding({
    this.words = '',
    this.chats = const [],
    this.reads = false,
    this.failed,
  });

  /// The words, as you typed them, that found [chats]: those before the ones
  /// in the field until these find something, or nothing.
  final String words;

  /// The chats that say them, in the order the server told them.
  final List<MessagesIn> chats;

  /// Whether it still looks for the words in the field.
  final bool reads;

  /// Why it couldn't look any further; null while it didn't fail.
  final Object? failed;

  MessagesFinding _with({
    String? words,
    List<MessagesIn>? chats,
    required bool reads,
    Object? failed,
  }) => MessagesFinding(
    words: words ?? this.words,
    chats: chats ?? this.chats,
    reads: reads,
    failed: failed,
  );
}

/// What the Find among your chats, on both devices, found in their messages:
/// nothing under [MessagesFind.fromLetters] letters.
final messagesFindProvider = NotifierProvider<MessagesFind, MessagesFinding>(
  MessagesFind.new,
);

class MessagesFind extends Notifier<MessagesFinding> {
  /// How many letters it looks from.
  static const fromLetters = 3;

  /// What it says while it looks, and where it couldn't.
  static const readingLabel = 'Searching your messages';
  static const failedLabel = "Couldn't search your messages";

  StreamSubscription<MessagesFound>? _reading;

  /// What it looks for; null while the field holds too few letters.
  FindWords? _words;

  @override
  MessagesFinding build() {
    ref
      ..onDispose(_stop)
      ..listen(chatsFindProvider, (_, typed) => _look(typed));
    _words = _wordsOf(ref.read(chatsFindProvider));
    if (_words == null) return const MessagesFinding();
    // The words that it first shows with, once it stands.
    scheduleMicrotask(() {
      if (ref.mounted && _reading == null) _find();
    });
    return const MessagesFinding(reads: true);
  }

  /// Looks again for the same words, after it couldn't.
  void again() => _find();

  static FindWords? _wordsOf(String typed) {
    final words = FindWords.of(typed);
    final letters = words.parts.fold(0, (all, part) => all + part.length);
    return letters < fromLetters ? null : words;
  }

  void _look(String typed) {
    final words = _wordsOf(typed);
    if (words != null && listEquals(words.parts, _words?.parts)) return;
    _words = words;
    if (words != null) return _find();
    _stop();
    state = const MessagesFinding();
  }

  /// Asks for the words in the field, dropping what it asked before.
  void _find() {
    _stop();
    if (_words == null) return;
    final typed = ref.read(chatsFindProvider);
    state = state._with(reads: true);
    var told = <MessagesIn>[];
    var done = false;
    void failed(Object error) {
      _stop();
      state = MessagesFinding(words: typed, chats: told, failed: error);
    }

    _reading = ref
        .read(backendProvider)
        .findInMessages(typed)
        .listen(
          (news) {
            done = news.done;
            told = _told(told, news.chats);
            // What the words before found stands until these say something.
            state = told.isEmpty && !done
                ? state._with(reads: true)
                : MessagesFinding(words: typed, chats: told, reads: !done);
          },
          onError: failed,
          onDone: () {
            if (!done) failed(const OutOfReach());
          },
          cancelOnError: true,
        );
  }

  /// [chats] with [news]: one of them told again in its own place, and the
  /// others under them, so that none that stands moves.
  static List<MessagesIn> _told(List<MessagesIn> chats, List<MessagesIn> news) {
    final again = {for (final each in news) each.chat: each};
    return List.unmodifiable([
      for (final each in chats) again.remove(each.chat) ?? each,
      ...again.values,
    ]);
  }

  void _stop() {
    unawaited(_reading?.cancel());
    _reading = null;
  }
}

/// What a list waits for while Find looks in the messages: that it does, or
/// that it couldn't; null once it did, or while it doesn't look.
ViewWait? messagesWaitOf(WidgetRef ref) {
  final (:reads, :failed) = ref.watch(
    messagesFindProvider.select(
      (finding) => (reads: finding.reads, failed: finding.failed),
    ),
  );
  if (reads) return const ViewReading(MessagesFind.readingLabel);
  if (failed == null) return null;
  return ViewFailed.of(
    MessagesFind.failedLabel,
    failed,
    again: ref.read(messagesFindProvider.notifier).again,
  );
}
