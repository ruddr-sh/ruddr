import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../backend/backend.dart';
import '../model/chat.dart';
import '../model/thread.dart';
import 'composer.dart';
import 'image_marks.dart';
import 'new_chat.dart';

/// How long the composer waits after what you type before it writes it to
/// the server (chat.md, *Your draft follows you*).
const draftPause = Duration(seconds: 1);

/// What you're writing in each chat, kept on the server for every device
/// (SPEC §6), and the order this device's writes and sends to each chat go
/// in: a send after the writes before it, a write after everything before
/// it.
final draftSyncProvider = Provider<DraftSync>((ref) {
  final sync = DraftSync(ref);
  ref.onDispose(sync._dispose);
  return sync;
});

/// Writes what you type in a chat's composer to the server after a pause,
/// never a draft it took, and takes the drafts the chat's stream brings into
/// the composer when they are newer than what this device wrote and nothing
/// of yours is waiting (SPEC §6). A new chat's composer, until its agent
/// starts, keeps what it holds on this device alone.
class DraftSync {
  DraftSync(this._ref);

  final Ref _ref;

  /// Where each composer stands, by the key its chat is drawn with: what
  /// this device wrote and typed in it, and what goes to its chat.
  final _composers = <Object?, _Writes>{};

  /// You typed in the composer known by [key]: what it holds goes to its
  /// chat after [draftPause], once you stop.
  void typed(Object? key) {
    final writes = _writesOf(key);
    writes.typed = true;
    writes.pause?.cancel();
    writes.pause = Timer(draftPause, () => _write(key, writes));
  }

  /// What you typed in the composer known by [key] went as a message: it
  /// isn't written as a draft, since the server clears the draft as it
  /// takes the message.
  void sent(Object? key) {
    final writes = _composers[key];
    if (writes == null) return;
    writes.pause?.cancel();
    writes.pause = null;
    writes.typed = false;
  }

  /// Sends [text] to [chat]'s agent, with [images], once what this device
  /// wrote to it before has gone, so that the clear the send makes lands
  /// after the write before it, and the next write after the clear. One
  /// that [keepsDraft], as a note sent from Notes (L153), leaves the chat's
  /// draft as it is.
  Future<void> send(
    ChatId chat,
    String text, {
    List<YourImage> images = const [],
    bool keepsDraft = false,
  }) {
    final backend = _ref.read(backendProvider);
    return _writesOf(_keyOf(chat)).send(
      () => backend.send(chat, text, images: images, keepsDraft: keepsDraft),
    );
  }

  /// [chat]'s stream brought [draft]. Its composer takes it when it is past
  /// this device's last write, with no write of its own on its way and
  /// nothing typed since that write went out, so that a late echo of an
  /// older write of its own never comes back. What you typed that no write
  /// holds, since its write failed or its new chat hadn't started, is
  /// written now that the chat's stream answers, and nothing takes its
  /// place.
  void heard(ChatId chat, ChatDraft draft) {
    final key = _keyOf(chat);
    final writes = _composers[key];
    if (writes != null &&
        writes.typed &&
        writes.pause == null &&
        writes.writing == 0) {
      _write(key, writes);
      return;
    }
    if (writes != null &&
        (writes.writing > 0 ||
            writes.typed ||
            draft.version <= (writes.written ?? -1))) {
      return;
    }
    _ref.read(composerDraftsProvider.notifier).take(key, draft.text);
  }

  /// Writes what the composer known by [key] holds now, after what went to
  /// its chat before it. A new chat's waits for its agent to start.
  void _write(Object? key, _Writes writes) {
    writes.pause = null;
    final chat = _chatOf(key);
    if (chat == null) return;
    writes.typed = false;
    writes.writing++;
    // Its words alone: the images it holds stay on this device (A66).
    final text = withoutImageMarks(
      _ref.read(composerDraftsProvider)[key] ?? '',
    );
    final backend = _ref.read(backendProvider);
    unawaited(
      writes.write(() async {
        try {
          final stored = await backend.setDraft(chat, text);
          writes.written = stored.version;
        } catch (error, stack) {
          // What you wrote stays yours, for no draft to take its place
          // until it is written again: at your next keystroke, or at the
          // next draft the chat's stream brings, once the server is back.
          writes.typed = true;
          FlutterError.reportError(
            FlutterErrorDetails(
              exception: error,
              stack: stack,
              library: 'ruddr',
              context: ErrorDescription('while saving a draft'),
            ),
          );
        } finally {
          writes.writing--;
        }
      }),
    );
  }

  _Writes _writesOf(Object? key) => _composers.putIfAbsent(key, _Writes.new);

  /// The chat whose composer is known by [key]: a chat's own id, or the key
  /// its new chat had once its agent started; none for a new chat.
  ChatId? _chatOf(Object? key) => switch (key) {
    final ChatId chat => chat,
    _ =>
      _ref
          .read(chatKeysProvider)
          .entries
          .where((kept) => kept.value == key)
          .firstOrNull
          ?.key,
  };

  /// What [chat]'s composer is known by.
  Object? _keyOf(ChatId chat) => _ref.read(chatKeysProvider)[chat] ?? chat;

  void _dispose() {
    for (final writes in _composers.values) {
      writes.pause?.cancel();
    }
    _composers.clear();
  }
}

/// What this device wrote and typed in one composer, and what it sends to
/// its chat.
class _Writes {
  /// The number the server gave this device's last write.
  int? written;

  /// How many of its writes haven't been answered yet.
  var writing = 0;

  /// Whether it holds what you typed that the server doesn't: typed since
  /// its last write went out, or in that write, which failed.
  var typed = false;

  /// The pause after what you typed, at whose end it is written.
  Timer? pause;

  /// Once everything that went to the chat so far, written or sent, has
  /// gone, whether it went through or not: the next write waits for it.
  Future<void> _gone = Future.value();

  /// Once its last write has gone: the next send waits for it.
  Future<void> _written = Future.value();

  /// How many of its writes and sends haven't gone yet.
  var _going = 0;

  /// Writes with [go] once what went to the chat before it, written or
  /// sent, has gone: at once when nothing is on its way.
  Future<void> write(Future<void> Function() go) {
    final done = _going == 0 ? Future.sync(go) : _gone.then((_) => go());
    _written = _track(done);
    return done;
  }

  /// Sends with [go] once the writes before it have gone: at once when
  /// none is on its way. Sends don't wait for one another, as they didn't
  /// before drafts (not_sent_test.dart, *both go straight*).
  Future<T> send<T>(Future<T> Function() go) {
    final done = writing == 0 ? Future.sync(go) : _written.then((_) => go());
    _track(done);
    return done;
  }

  /// Counts [done] until it has gone, and returns when it has.
  Future<void> _track(Future<Object?> done) {
    _going++;
    final gone = done.then<void>((_) {}, onError: (Object _) {})
      ..whenComplete(() => _going--);
    _gone = Future.wait([_gone, gone]);
    return gone;
  }
}
