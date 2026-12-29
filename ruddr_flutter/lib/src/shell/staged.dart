import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../backend/acts.dart';
import '../backend/backend.dart';
import '../model/chat.dart';
import '../model/thread.dart';
import 'composer.dart';
import 'composer_images.dart';
import 'draft_sync.dart';
import 'image_marks.dart';
import 'sent_once.dart' show sendUnderId, sendsAgainProvider;
import 'time.dart';

// Staged messages (chat.md, *Stage a message, send another, bring it back*;
// design page 22; S118, A104): what the box holds, set aside on the chat's
// staged list, to send something else and bring it back after.

/// A message staged in a chat as this device shows it: one the server
/// keeps, by its [id], or one on its way there, by the [token] of its stage
/// until the server answers.
@immutable
class Staged {
  const Staged({this.id, this.token, required this.text, required this.at});

  Staged.of(StagedMessage message)
    : this(id: message.id, text: message.text, at: message.at);

  /// Its number in its chat, once the server has it.
  final int? id;

  /// What its stage is known by on this device, while it goes.
  final Object? token;

  /// Its words, as the list shows them, its images' marks left out.
  final String text;

  /// When it was staged.
  final DateTime at;

  /// What it is known by on this device: its id, or its stage's token.
  Object get key => id ?? token!;

  @override
  bool operator ==(Object other) =>
      other is Staged &&
      other.id == id &&
      other.token == token &&
      other.text == text &&
      other.at == at;

  @override
  int get hashCode => Object.hash(id, token, text, at);
}

/// Which way the words of a chat's box went last, by the key its composer
/// is known by, for the box to move them (motion.md; page 22): down out of
/// the box as they're staged, or up into it as they're brought back.
final boxMovesProvider = NotifierProvider<BoxMoves, Map<Object?, BoxMove>>(
  BoxMoves.new,
);

/// One move of a box's words: [staged], with the [words] that left, or
/// brought back; each its own, by its [serial].
@immutable
class BoxMove {
  const BoxMove({
    required this.staged,
    required this.words,
    required this.serial,
  });

  final bool staged;

  /// The words that left the box, its images' marks left out, when
  /// [staged]; empty otherwise.
  final String words;

  final int serial;
}

class BoxMoves extends Notifier<Map<Object?, BoxMove>> {
  @override
  Map<Object?, BoxMove> build() => const {};

  var _serial = 0;

  void _moved(Object? key, {required bool staged, String words = ''}) => state =
      {...state, key: BoxMove(staged: staged, words: words, serial: ++_serial)};
}

/// Each chat's staged messages as this device shows them, the newest first
/// (S118): the server's, as the chat's stream and the server's answers
/// bring them, with what this device stages, brings back and discards
/// shown at once, before the server answers (motion.md, *Motion never
/// delays an action*). Each staged message's images stay on this device,
/// as a draft's do (A66): one staged elsewhere, or brought back elsewhere,
/// comes with its words alone.
final stagedProvider =
    NotifierProvider<StagedMessages, Map<ChatId, List<Staged>>>(
      StagedMessages.new,
    );

class StagedMessages extends Notifier<Map<ChatId, List<Staged>>> {
  @override
  Map<ChatId, List<Staged>> build() => const {};

  /// Each chat's box as the server last told of it, the newest number
  /// first: in the stream or in an answer, whichever came later.
  final _server = <ChatId, ChatDraft>{};

  /// How many of each chat's stages, bring backs and discards haven't been
  /// answered yet: while one goes, the list shows what this device did.
  final _going = <ChatId, int>{};

  /// What each staged message held on this device, its words with each
  /// image's token and its images, by its chat and what it is known by.
  final _held = <(ChatId, Object), ({String text, List<YourImage> images})>{};

  /// Each stage the server hasn't answered yet, by its token, done once it
  /// has, whichever way.
  final _stages = <Object, Future<void>>{};

  /// The id each stage on its way got, by its token, once the server
  /// answered it, and each such token by its id.
  final _ids = <Object, int>{};
  final _tokens = <int, Object>{};

  /// [chat]'s staged messages, the newest first.
  List<Staged> of(ChatId chat) => state[chat] ?? const [];

  /// What [staged] is drawn by: what this device staged keeps its stage's
  /// token once the server gives it its id, so that its row stays as the
  /// list takes the server's.
  Object shownKey(Staged staged) =>
      staged.token ?? _tokens[staged.id] ?? staged.key;

  /// [chat]'s stream brought [draft], with its staged messages: shown,
  /// unless something this device did is on its way.
  void heard(ChatId chat, ChatDraft draft) {
    _take(chat, draft);
    if ((_going[chat] ?? 0) == 0) _show(chat);
  }

  /// Stages what [chat]'s box holds, its images too, on top of its list
  /// (page 22, 1): the box empties, keeping its focus. Nothing, while it
  /// holds no words.
  void stage(ChatId chat) {
    final sync = ref.read(draftSyncProvider);
    final key = sync.keyOf(chat);
    final field = ref.read(composerDraftsProvider)[key] ?? '';
    final words = withoutImageMarks(field);
    if (words.trim().isEmpty) return;
    final held = ref.read(composerImagesProvider.notifier).take(key, field);
    ref.read(composerDraftsProvider.notifier).sent(key);
    final token = Object();
    if (held.images.isNotEmpty) _held[(chat, token)] = held;
    _show(chat, [
      Staged(token: token, text: words, at: ref.read(clockProvider).now()),
      ...of(chat),
    ]);
    _moved(key, staged: true, words: words);
    final backend = ref.read(backendProvider);
    // An answer lost goes again under its send's id, so that the server
    // never stages it twice (A509), each time in a turn of its own, as a
    // message does: while it waits for the server, nothing you send or write
    // in the chat after it waits for it.
    var went = false;
    Future<ChatDraft> stages(String sendId) {
      final again = went;
      went = true;
      return sync.change(
        chat,
        () async {
          final draft = await backend.stage(chat, words, sendId: sendId);
          _staged(chat, token, draft.version);
          return draft;
        },
        stages: true,
        again: again,
      );
    }

    // An act of yours, by its token, so that its row says On its way past
    // its wait.
    final going = ref
        .read(actsProvider.notifier)
        .act(
          const [],
          () => sendUnderId(
            backend.reach,
            stages,
            again: () => ref.mounted && ref.read(sendsAgainProvider),
          ),
          what: token,
        );
    _stages[token] = going.then<void>((_) {}, onError: (Object _) {})
      ..whenComplete(() => _stages.remove(token));
    unawaited(
      _go(
        chat,
        () => going,
        // What didn't go comes back into the box, unless it was brought
        // back or discarded meanwhile.
        failed: (_) {
          if (!of(chat).any((staged) => staged.token == token)) return;
          ref
              .read(composerDraftsProvider.notifier)
              .restore(key, held.text, images: held.images);
        },
        doing: 'while staging a message',
      ),
    );
  }

  /// Brings [chat]'s staged message [which] back into its box, the newest
  /// when null, as you left it, its images too, the caret at its end (page
  /// 22, 4). What the box holds, when it holds words, is staged in its
  /// place, so nothing is lost. Nothing, while nothing is staged.
  void bringBack(ChatId chat, [Staged? which]) {
    final staged = which ?? of(chat).firstOrNull;
    if (staged == null) return;
    if (_stages.containsKey(staged.token)) return _takeBack(chat, staged);
    final sync = ref.read(draftSyncProvider);
    final key = sync.keyOf(chat);
    final had = ref.read(composerDraftsProvider)[key] ?? '';
    final hadWords = withoutImageMarks(had);
    final swaps = hadWords.trim().isNotEmpty;
    final token = Object();
    // The server stages its draft in the brought one's place, so what you
    // typed that it doesn't hold goes first, before the box changes, even
    // none. What it stages there is known by its id before anything after
    // it in the chat's turn goes.
    final backend = ref.read(backendProvider);
    final call = sync.change(chat, () async {
      final draft = await backend.bringBack(chat, _idOf(staged));
      _held.remove((chat, _keyOf(staged)));
      if (swaps && draft.staged.firstOrNull?.id == draft.version) {
        _staged(chat, token, draft.version);
      }
      return draft;
    }, writesFirst: true);
    final images = ref.read(composerImagesProvider.notifier);
    final swapped = swaps ? images.take(key, had) : null;
    if (swapped != null && swapped.images.isNotEmpty) {
      _held[(chat, token)] = swapped;
    }
    final kept = _held[(chat, _keyOf(staged))];
    final field = kept == null
        ? staged.text
        : images.placeBack(key, kept.text, kept.images);
    ref.read(composerDraftsProvider.notifier).take(key, field);
    _show(chat, [
      if (swaps)
        Staged(token: token, text: hadWords, at: ref.read(clockProvider).now()),
      for (final each in of(chat))
        if (each.key != staged.key) each,
    ]);
    _moved(key, staged: false);
    unawaited(
      _go(
        chat,
        () => call,
        // What the box held comes back into it. In the box as it was
        // brought back, the brought one goes, as it stays staged; once you
        // wrote in it since, what the box held comes ahead of it, so that
        // nothing you wrote is lost. One whose stage didn't go stays in
        // the box, as nothing stages it.
        failed: (error) {
          final drafts = ref.read(composerDraftsProvider.notifier);
          if (error is! _Unstaged &&
              ref.read(composerDraftsProvider)[key] == field) {
            images.take(key, field);
            drafts.take(key, '');
          }
          if (swapped == null) return;
          drafts.restore(key, swapped.text, images: swapped.images);
        },
        doing: 'while bringing back a staged message',
      ),
    );
  }

  /// Brings [staged] back into [chat]'s box as [bringBack] does, while the
  /// server hasn't answered its stage, and may hold it or not (A509): what
  /// the box holds is staged by itself, [staged]'s words are the box's as if
  /// you had typed them, and the server lets go of it once it has answered.
  void _takeBack(ChatId chat, Staged staged) {
    final sync = ref.read(draftSyncProvider);
    final key = sync.keyOf(chat);
    stage(chat);
    final kept = _held[(chat, staged.key)];
    ref
        .read(composerDraftsProvider.notifier)
        .take(
          key,
          kept == null
              ? staged.text
              : ref
                    .read(composerImagesProvider.notifier)
                    .placeBack(key, kept.text, kept.images),
        );
    sync.typed(key);
    discard(chat, staged);
    _moved(key, staged: false);
  }

  /// Discards [chat]'s staged message [staged] (page 22, 3), once the
  /// server has answered its stage.
  void discard(ChatId chat, Staged staged) {
    final sync = ref.read(draftSyncProvider);
    final backend = ref.read(backendProvider);
    _show(chat, [
      for (final each in of(chat))
        if (each.key != staged.key) each,
    ]);
    Future<ChatDraft> discards() => sync.change(chat, () async {
      final draft = await backend.discardStaged(chat, _idOf(staged));
      _held.remove((chat, _keyOf(staged)));
      return draft;
    });
    unawaited(
      _go(
        chat,
        () => switch (_stages[staged.token]) {
          final going? => going.then((_) => discards()),
          null => discards(),
        },
        doing: 'while discarding a staged message',
      ),
    );
  }

  /// Makes [call], one of [chat]'s changes, and tells [failed] why the
  /// server didn't take it, reported as [doing]: a change of a message
  /// whose stage didn't go isn't, as its stage's failure was. Once none of
  /// the chat's is on its way, the list is the server's.
  Future<void> _go(
    ChatId chat,
    Future<ChatDraft> Function() call, {
    void Function(Object error)? failed,
    required String doing,
  }) async {
    _going[chat] = (_going[chat] ?? 0) + 1;
    try {
      final draft = await call();
      if (!ref.mounted) return;
      _take(chat, draft);
    } catch (error, stack) {
      if (!ref.mounted) return;
      if (error is! _Unstaged) {
        FlutterError.reportError(
          FlutterErrorDetails(
            exception: error,
            stack: stack,
            library: 'ruddr',
            context: ErrorDescription(doing),
          ),
        );
      }
      failed?.call(error);
    } finally {
      if (ref.mounted) {
        _going[chat] = _going[chat]! - 1;
        if (_going[chat] == 0) _show(chat);
      }
    }
  }

  /// Keeps [draft] as what the server last told of [chat]'s box, unless it
  /// told of a later one already.
  void _take(ChatId chat, ChatDraft draft) {
    final had = _server[chat];
    if (had == null || draft.version >= had.version) _server[chat] = draft;
  }

  /// Shows [list] as [chat]'s staged messages, or the server's when null,
  /// what this device holds of those no longer staged let go.
  void _show(ChatId chat, [List<Staged>? list]) {
    final shown =
        list ??
        [
          for (final message in _server[chat]?.staged ?? const [])
            Staged.of(message),
        ];
    if (list == null) {
      final ids = {for (final staged in shown) staged.id};
      _held.removeWhere((held, _) => held.$1 == chat && !ids.contains(held.$2));
    }
    if (listEquals(of(chat), shown)) return;
    state = {...state, chat: List.unmodifiable(shown)};
  }

  void _moved(Object? key, {required bool staged, String words = ''}) => ref
      .read(boxMovesProvider.notifier)
      ._moved(key, staged: staged, words: words);

  /// The stage known by [token] in [chat] has [id] on the server: its
  /// images are held by it from now on.
  void _staged(ChatId chat, Object token, int id) {
    _ids[token] = id;
    _tokens[id] = token;
    if (_held.remove((chat, token)) case final held?) _held[(chat, id)] = held;
  }

  /// What [staged] is known by on this device now: its id, once the server
  /// answered its stage.
  Object _keyOf(Staged staged) => staged.id ?? _ids[staged.token] ?? staged.key;

  /// [staged]'s id on the server, once its stage was answered, or the bring
  /// back that staged it, before it in the chat's turn: a bring back or a
  /// discard has nothing to change once that didn't go.
  int _idOf(Staged staged) =>
      staged.id ?? _ids[staged.token] ?? (throw const _Unstaged());
}

/// A staged message's stage didn't go, so nothing on the server stages it.
class _Unstaged implements Exception {
  const _Unstaged();
}
