import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../backend/backend.dart';
import '../backend/keyed_reads.dart';
import '../model/chat.dart';
import '../model/thread.dart';
import '../model/shortcuts.dart';
import 'composer.dart';
import 'image_marks.dart';
import 'new_chat.dart';

/// How long the composer waits after what you type before it writes it to
/// the server (chat.md, *Your draft follows you*).
const draftPause = Duration(seconds: 1);

/// This window's own part of each send's id (S301), so that no two sends of
/// any window, device or start share one.
final _window = [
  for (var at = 0; at < 4; at++)
    math.Random.secure().nextInt(1 << 32).toRadixString(36),
].join();

/// How many sends' ids this window made.
var _sendIds = 0;

/// A new id for a message you send (S301; startup.md, *A message is on its
/// way until a caught-up server confirms or refuses it*), which the server
/// types once: a send of it again, as Send again's, types nothing more.
String newSendId() => '$_window-${_sendIds++}';

/// What you're writing in each chat, kept on the server for every device
/// (SPEC §6), and the order this device's writes and sends to each chat go
/// in: a send after the writes before it, a write after everything before
/// it.
final draftSyncProvider = Provider<DraftSync>((ref) {
  final sync = DraftSync(ref);
  ref.onDispose(sync._dispose);
  return sync;
});

/// A box of its own, no chat's composer, whose words the server keeps for
/// every device as it keeps a chat's draft, as an issue's does (S591): its
/// key among the boxes' words ([composerDraftsProvider]), which knows where
/// they go. [DraftSync] writes and takes them by a chat's draft's rules.
abstract class KeptBox {
  const KeptBox();

  /// What keeps the text it's given as what the box holds, as it stands
  /// now, and answers with what the server stored; none while the server
  /// has nowhere to keep it.
  Future<ChatDraft> Function(String text)? keeper(Ref ref);

  /// You typed in it.
  void typed(Ref ref) {}

  /// It took the words another device wrote.
  void took(Ref ref) {}
}

/// Writes what you type in a chat's composer to the server after a pause,
/// never a draft it took, and takes the drafts the chat's stream brings into
/// the composer when they are newer than what this device wrote and nothing
/// of yours is waiting (SPEC §6). A new chat's composer, until its agent
/// starts, keeps what it holds on this device alone. A [KeptBox]'s words go
/// and come the same way, by its own key.
class DraftSync {
  DraftSync(this._ref);

  final Ref _ref;

  /// Where each composer stands, by the key its chat is drawn with: what
  /// this device wrote and typed in it, and what goes to its chat.
  final _composers = <Object?, _Writes>{};

  /// Each write, change and send that went to a chat, by the key its
  /// composer is drawn with (SPEC §12.5): only the last that went settles
  /// the composer as it answers ([_settle]).
  final _turns = KeyedReads<Object?>();

  /// You typed in the composer known by [key]: what it holds goes to its
  /// chat after [draftPause], once you stop.
  void typed(Object? key) {
    if (key case final KeptBox box) box.typed(_ref);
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
  /// draft as it is. With its [sendId], it's typed once ([Backend.send]).
  Future<void> send(
    ChatId chat,
    String text, {
    List<YourImage> images = const [],
    bool keepsDraft = false,
    List<MessageChip> chips = const [],
    String? sendId,
  }) {
    final backend = _ref.read(backendProvider);
    return sendFrom(
      keyOf(chat),
      () => backend.send(
        chat,
        text,
        images: images,
        keepsDraft: keepsDraft,
        chips: chips,
        sendId: sendId,
      ),
    );
  }

  /// Sends what the box known by [key] held with [go], once what this device
  /// wrote of it before has gone, as [send] does a message.
  Future<T> sendFrom<T>(Object? key, Future<T> Function() go) {
    // Nothing on its way before it puts back in the box what it sends.
    _turns.begin(key);
    return _writesOf(key).send(go);
  }

  /// [chat]'s draft as a message to it goes now, once what this device
  /// wrote of it before has gone.
  DraftAsSent asSent(ChatId chat) {
    final writes = _writesOf(keyOf(chat));
    final draft = DraftAsSent(writes.known);
    if (writes.writing > 0) {
      unawaited(writes._writesGone.then((_) => draft.version = writes.known));
    }
    return draft;
  }

  /// A message to [chat] that waited for the server went, leaving the
  /// chat's draft as it was: one still from before it, [draft], is its own
  /// words, and goes, as an ordinary send clears it. One written since, on
  /// any device, stays, so the chat's stream says first what the server
  /// holds now.
  void wentLate(ChatId chat, DraftAsSent draft) {
    final key = keyOf(chat);
    final writes = _writesOf(key);
    final version = draft.version;
    if (version == null ||
        (writes.known ?? -1) > version ||
        writes.typed ||
        writes.pause != null ||
        writes.writing > 0) {
      return;
    }
    _write(key, writes);
  }

  /// A message to [chat] the last start left goes on, by the [draft] it
  /// first went by: that draft is its own words, so the box holds none of
  /// it, unless you typed there since.
  void goesOn(ChatId chat, DraftAsSent draft) {
    final version = draft.version;
    if (version == null) return;
    final key = keyOf(chat);
    final writes = _writesOf(key);
    writes.written = math.max(writes.written ?? -1, version);
    if (writes.typed ||
        writes.pause != null ||
        writes.writing > 0 ||
        (writes.known ?? -1) > version) {
      return;
    }
    _ref.read(composerDraftsProvider.notifier).take(key, '');
  }

  /// Changes [chat]'s box on the server with [go], a stage, a bring back or
  /// a discard of a staged message (S118), once what this device wrote to
  /// the chat before it has gone, and answers with the draft the server
  /// stored. Its composer takes no draft the chat's stream brings while it
  /// is on its way, nor that one's echo after it; once it answers, the
  /// composer takes the newest the server holds, its answer or a draft the
  /// stream brought meanwhile, as another device may have written it,
  /// unless you typed since or something went to the chat after it
  /// ([_settle]). One the server refuses settles the same way with no
  /// answer of its own: the composer takes the newest draft the stream
  /// brought meanwhile, if any (L157). One that [writesFirst], a bring
  /// back, first writes what the box holds as it goes, even none, in the
  /// same turn as the change, so that the server stages those words in its
  /// place, whether a write before it went or failed; when that write
  /// fails, the change doesn't go, and fails with it, and the box keeps
  /// what you wrote. One that [stages] took what the box held with it, so
  /// the draft the server holds until it goes is its own words, which the
  /// box doesn't take back; [again], as its answer was lost, it empties only
  /// the server's draft: what the box holds by then came since, so it stays,
  /// and is written again ([_keepsBox]).
  Future<ChatDraft> change(
    ChatId chat,
    Future<ChatDraft> Function() go, {
    bool writesFirst = false,
    bool stages = false,
    bool again = false,
  }) {
    final key = keyOf(chat);
    final writes = _writesOf(key);
    // Its words alone, as a write's: the images stay on this device (A66).
    final first = writesFirst
        ? withoutImageMarks(_ref.read(composerDraftsProvider)[key] ?? '')
        : null;
    if (first != null) {
      writes.pause?.cancel();
      writes.pause = null;
      writes.typed = false;
    }
    writes.writing++;
    final turn = _turns.begin(key);
    final backend = _ref.read(backendProvider);
    return writes.write(() async {
      try {
        if (first != null) {
          try {
            writes.written = (await backend.setDraft(chat, first)).version;
          } catch (_) {
            // What you wrote stays yours, written again at your next
            // keystroke or the next draft the chat's stream brings.
            writes.typed = true;
            rethrow;
          }
        }
        final ChatDraft stored;
        final had = writes.known ?? -1;
        try {
          stored = await go();
        } catch (_) {
          if (stages) writes.written = math.max(writes.written ?? -1, had);
          _settle(key, writes, turn, null);
          rethrow;
        }
        writes.written = math.max(writes.written ?? -1, stored.version);
        if (stages && again) {
          _settle(key, writes, turn, null);
          _keepsBox(key, writes, stored);
        } else {
          _settle(key, writes, turn, stored);
        }
        return stored;
      } finally {
        writes.writing--;
      }
    });
  }

  /// A stage that went again was answered with [stored]: what the box known
  /// by [key] holds is written after it, unless its own pause does, or the
  /// server holds a newer draft than [stored], as where the stage had gone
  /// the first time.
  void _keepsBox(Object? key, _Writes writes, ChatDraft stored) {
    if (writes.pause != null) return;
    final held = withoutImageMarks(
      _ref.read(composerDraftsProvider)[key] ?? '',
    );
    final emptied = stored.version >= writes.known! && held != stored.text;
    if (writes.typed || emptied) _write(key, writes);
  }

  /// Writes what you typed in the composer known by [key] that no write
  /// holds, since its write failed or its new chat hadn't started, when
  /// nothing is on its way or waits to go; whether it did.
  bool _writesUnwritten(Object? key) {
    final writes = _composers[key];
    if (writes == null ||
        !writes.typed ||
        writes.pause != null ||
        writes.writing > 0) {
      return false;
    }
    _write(key, writes);
    return true;
  }

  /// [chat]'s stream brought [draft]. Its composer takes it when it is past
  /// this device's last write, with no write of its own on its way and
  /// nothing typed since that write went out, so that a late echo of an
  /// older write of its own never comes back. What you typed that no write
  /// holds, since its write failed or its new chat hadn't started, is
  /// written now that the chat's stream answers, and nothing takes its
  /// place.
  void heard(ChatId chat, ChatDraft draft) => heardIn(keyOf(chat), draft);

  /// The box known by [key] is told [draft], as [heard] tells a chat's.
  void heardIn(Object? key, ChatDraft draft) {
    _writesOf(key)._knows(draft.version);
    if (_writesUnwritten(key)) return;
    final writes = _composers[key];
    if (writes != null && draft.version <= (writes.written ?? -1)) return;
    if (writes != null && writes.writing > 0) {
      // Kept for when what's on its way answers, which may be older.
      if (draft.version > (writes.missed?.version ?? -1)) {
        writes.missed = draft;
      }
      return;
    }
    if (writes != null && writes.typed) return;
    writes?.missed = null;
    _take(key, draft.text);
  }

  /// The composer known by [key] takes [text], another device's. Its box is
  /// told the same words too, as another device may have moved them to its
  /// other side, as an issue's from Comment to Note (S591), which its own
  /// writes' answers never are ([_settle]).
  void _take(Object? key, String text) {
    final held = _ref.read(composerDraftsProvider)[key] ?? '';
    if (key case final KeptBox box when held != text || text.isNotEmpty) {
      box.took(_ref);
    }
    _ref.read(composerDraftsProvider.notifier).take(key, text);
  }

  /// Once this device's write or change [turn] has answered with [stored],
  /// or with none, refused: its composer takes the newest the server
  /// holds, that answer or a draft the chat's stream brought while it was
  /// on its way and past this device's last write, unless you typed since
  /// or something went to the chat after it, as a send whose box emptied,
  /// whose own answer then tells. Refused, with no such draft, it keeps
  /// what it holds.
  void _settle(
    Object? key,
    _Writes writes,
    KeyedRead<Object?> turn,
    ChatDraft? stored,
  ) {
    final missed = writes.missed;
    final newest = stored == null
        ? (missed != null && missed.version > (writes.written ?? -1)
              ? missed
              : null)
        : (missed != null && missed.version > stored.version ? missed : stored);
    if (newest == null) return;
    if (!turn.lands || writes.typed || writes.pause != null) return;
    writes.missed = null;
    writes.written = math.max(writes.written ?? -1, newest.version);
    final held = _ref.read(composerDraftsProvider)[key] ?? '';
    if (withoutImageMarks(held) != newest.text) _take(key, newest.text);
  }

  /// Writes what the composer known by [key] holds now, after what went to
  /// its chat before it. A new chat's waits for its agent to start.
  void _write(Object? key, _Writes writes) {
    writes.pause = null;
    final keep = _keeperOf(key);
    if (keep == null) return;
    writes.typed = false;
    writes.writing++;
    final turn = _turns.begin(key);
    // Its words alone: the images it holds stay on this device (A66).
    final text = withoutImageMarks(
      _ref.read(composerDraftsProvider)[key] ?? '',
    );
    unawaited(
      writes.write(() async {
        try {
          final stored = await keep(text);
          writes.written = math.max(writes.written ?? -1, stored.version);
          _settle(key, writes, turn, stored);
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

  /// What keeps the words of the composer known by [key] on the server: its
  /// chat's draft, or a [KeptBox]'s own; none for a new chat's, and for a
  /// box this device alone keeps.
  Future<ChatDraft> Function(String text)? _keeperOf(Object? key) {
    if (key case final KeptBox box) return box.keeper(_ref);
    final chat = _chatOf(key);
    if (chat == null) return null;
    final backend = _ref.read(backendProvider);
    return (text) => backend.setDraft(chat, text);
  }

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

  /// What [chat]'s composer is known by: the chat's id, or the key its new
  /// chat had, once its agent started.
  Object? keyOf(ChatId chat) => _ref.read(chatKeysProvider)[chat] ?? chat;

  void _dispose() {
    for (final writes in _composers.values) {
      writes.pause?.cancel();
    }
    _composers.clear();
    _turns.dropAll();
  }
}

/// A chat's draft as you sent a message of yours to it, by the number the
/// server gave it (A515): what the message's words were written in.
class DraftAsSent {
  DraftAsSent(this.version);

  /// Its number; null with none told.
  int? version;
}

/// What this device wrote and typed in one composer, and what it sends to
/// its chat.
class _Writes {
  /// The number the server gave this device's last write.
  int? get written => _written;
  int? _written;
  set written(int? version) {
    _written = version;
    if (version != null) _knows(version);
  }

  /// The number of the newest draft of its chat this device knows, its own
  /// or the server's word.
  int? known;

  void _knows(int version) => known = math.max(known ?? -1, version);

  /// How many of its writes haven't been answered yet.
  var writing = 0;

  /// Whether it holds what you typed that the server doesn't: typed since
  /// its last write went out, or in that write, which failed.
  var typed = false;

  /// The pause after what you typed, at whose end it is written.
  Timer? pause;

  /// The newest draft the chat's stream brought while a write or a change
  /// of this device's was on its way, which the composer takes once that
  /// answers, if it's newer than the answer.
  ChatDraft? missed;

  /// Once everything that went to the chat so far, written or sent, has
  /// gone, whether it went through or not: the next write waits for it.
  Future<void> _gone = Future.value();

  /// Once its last write has gone: the next send waits for it.
  Future<void> _writesGone = Future.value();

  /// How many of its writes and sends haven't gone yet.
  var _going = 0;

  /// Writes with [go] once what went to the chat before it, written or
  /// sent, has gone: at once when nothing is on its way.
  Future<T> write<T>(Future<T> Function() go) {
    final done = _going == 0 ? Future.sync(go) : _gone.then((_) => go());
    _writesGone = _track(done);
    return done;
  }

  /// Sends with [go] once the writes before it have gone: at once when
  /// none is on its way. Sends don't wait for one another, as they didn't
  /// before drafts (not_sent_test.dart, *both go straight*).
  Future<T> send<T>(Future<T> Function() go) {
    final done = writing == 0 ? Future.sync(go) : _writesGone.then((_) => go());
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
