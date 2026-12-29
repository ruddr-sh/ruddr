import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../backend/acts.dart';
import '../backend/backend.dart';
import '../model/chat.dart';
import '../model/box_draft.dart';
import '../model/thread.dart' show YourImage;
import 'composer.dart';
import 'composer_images.dart';
import 'draft_sync.dart';
import 'image_marks.dart';
import 'kept_boxes.dart';
import 'kept_sends.dart';
import 'mentions.dart' show mentionMarksProvider;
import 'send_to.dart';
import 'time.dart';

// Staged messages (chat.md, *Stage a message, send another, bring it back*;
// design page 22; S118, A104): what the box holds, set aside on the chat's
// staged list, to send something else and bring it back after.

/// A message staged in a chat as this device shows it: one the server
/// keeps, by its [id], or one on its way there, by the [token] of its stage
/// until the server answers.
@immutable
class Staged {
  const Staged({this.id, this.token, required this.box, required this.at});

  Staged.of(StagedMessage message)
    : this(id: message.id, box: message.box, at: message.at);

  /// Its number in its chat, once the server has it.
  final int? id;

  /// What its stage is known by on this device, while it goes.
  final Object? token;

  /// What it holds, as the box held it: its words, each of its images the
  /// server keeps, its chips, and what the box kept beside them.
  final BoxDraft box;

  /// When it was staged.
  final DateTime at;

  /// What it is known by on this device: its id, or its stage's token.
  Object get key => id ?? token!;

  @override
  bool operator ==(Object other) =>
      other is Staged &&
      other.id == id &&
      other.token == token &&
      other.box == box &&
      other.at == at;

  @override
  int get hashCode => Object.hash(id, token, box, at);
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
/// delays an action*). Each staged message holds its images, its chips and
/// what the box set as a draft does (S748), so that it comes back whole on
/// any device.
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

  /// The images of each message staged on this device, by its chat and what
  /// it is known by, each in its place in its words: those the server
  /// doesn't keep yet too, and all with their bytes.
  final _held = <(ChatId, Object), List<KeptPicture>>{};

  /// Each stage the server hasn't answered yet, by its token: the id it goes
  /// under, and done once it has, whichever way.
  final _stages = <Object, ({String sendId, Future<void> done})>{};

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

  /// The pictures [staged], one of [chat]'s, holds, in their order there:
  /// with their bytes where this device staged it, one still on its way up
  /// too, else as the server keeps them.
  List<YourImage> picturesIn(ChatId chat, Staged staged) => [
    for (final (:image, at: _)
        in _held[(chat, _keyOf(staged))] ?? picturesOf(staged.box))
      image,
  ];

  /// [chat]'s stream brought [draft], with its staged messages: shown,
  /// unless something this device did is on its way. As it first tells them,
  /// what the last start left on its way stands on top of them (A517).
  void heard(ChatId chat, ChatDraft draft) {
    final first = !_server.containsKey(chat);
    _take(chat, draft);
    if ((_going[chat] ?? 0) == 0) return _show(chat);
    if (!first) return;
    _show(chat, [
      ...of(chat),
      for (final message in draft.staged) Staged.of(message),
    ]);
  }

  /// Stages what [chat]'s box holds, its images too, on top of its list
  /// (page 22, 1): the box empties, keeping its focus. Nothing, while it
  /// holds neither words nor a picture ([_isBlank]).
  void stage(ChatId chat) {
    final sync = ref.read(draftSyncProvider);
    final key = sync.keyOf(chat);
    final field = ref.read(composerDraftsProvider)[key] ?? '';
    if (_isBlank(key, field)) return;
    final words = withoutImageMarks(field);
    final box = sync.holds(key);
    final whole = sync.whole(key);
    final draft = sync.asSent(key);
    final token = Object();
    _takeOut(chat, key, token, field);
    final pictures = _held[(chat, token)] ?? const <KeptPicture>[];
    final to = ToStage(chat, at: [for (final (image: _, :at) in pictures) at]);
    final kept = ref
        .read(keptSendsProvider)
        .made(
          to,
          from: key,
          beside: box.extra,
          words: words,
          images: [for (final (:image, at: _) in pictures) image],
          chips: box.chips,
        );
    _show(chat, [Staged(token: token, box: box, at: kept.at), ...of(chat)]);
    _moved(key, staged: true, words: words);
    _goes(kept, to, token, draft: draft, whole: whole);
  }

  /// The message [kept] stages by [to], which the last start left on its
  /// way, goes on (A517): it stands on top of its chat's staged ones again,
  /// and comes back into the box, saying why, when the server refuses it or
  /// it's too old to go.
  void goOn(KeptSend kept, ToStage to) {
    final chat = to.chat;
    final sync = ref.read(draftSyncProvider);
    final draft = DraftAsSent(kept.draft, at: kept.at);
    sync.goesOn(sync.keyOf(chat), draft);
    final token = Object();
    final pictures = to.pictures(kept);
    if (pictures.isNotEmpty) _held[(chat, token)] = pictures;
    _show(chat, [
      Staged(token: token, box: to.box(kept), at: kept.at),
      ...of(chat),
    ]);
    _goes(kept, to, token, draft: draft, waited: true);
  }

  /// Gives the stage [kept] to the server by [to] until it answers, known
  /// here by [token] meanwhile; the box's [draft] held its words as they were
  /// staged. An answer lost goes again under its send's id, so that the
  /// server never stages it twice (A509), over a restart too, as one that
  /// [waited] does (A517), each time in a turn of its own, as a message does:
  /// while it waits for the server, nothing you send or write in the chat
  /// after it waits for it.
  void _goes(
    KeptSend kept,
    ToStage to,
    Object token, {
    required DraftAsSent draft,
    Future<BoxTaken> Function()? whole,
    bool waited = false,
  }) {
    final chat = to.chat;
    final sync = ref.read(draftSyncProvider);
    final key = sync.keyOf(chat);
    final backend = ref.read(backendProvider);
    // Nor does it wait for a picture still on its way up: the stage takes its
    // turn once it's there, and what the box holds by then came since, as
    // when it goes again.
    final waits = kept.images.any((image) => image.id == null);
    var went = waited;
    // What goes, read each time it does: each picture that wasn't up as you
    // staged it goes by the id it gets there, from its box, or, since a
    // restart, from none. It never goes without one.
    var send = kept;
    Future<KeptSend> ready() async => send = switch (whole) {
      final whole? => send.withImages([
        for (final (:image, at: _) in (await whole()).pictures) image,
      ]),
      null => await to.putUp(backend, send),
    };
    Future<ChatDraft> stages(bool _) async {
      final again = went || waits;
      went = true;
      if (waits) await ready();
      return sync.change(
        chat,
        () async {
          final draft = await to.go(backend, send, null);
          _staged(chat, token, draft.version, to.pictures(send));
          return draft;
        },
        stages: true,
        again: again,
      );
    }

    // An act of yours, by its token, so that its row says On its way past
    // its wait.
    final going = ref.read(actsProvider.notifier).act(const [], () async {
      final sent = await ref
          .read(keptSendsProvider)
          .until(kept, stages, from: key, draft: draft, waited: waited);
      return sent!.made;
    }, what: token);
    _stages[token] = (
      sendId: kept.sendId,
      done: going.then<void>((_) {}, onError: (Object _) {})
        ..whenComplete(() => _stages.remove(token)),
    );
    unawaited(
      _go(
        chat,
        () => going,
        // What didn't go comes back into the box, unless it was brought
        // back or discarded meanwhile.
        failed: (error) {
          if (!of(chat).any((staged) => staged.token == token)) return;
          _putBack(key, to.box(kept), _held.remove((chat, token)));
          if (error case Refused(:final reason)) {
            ref.read(composerDraftsProvider.notifier).notSent(key, reason);
          }
        },
        // Its box says why.
        reports: !waited,
        doing: 'while staging a message',
      ),
    );
  }

  /// Brings [chat]'s staged message [which] back into its box, the newest
  /// when null, as you left it, its images too, the caret at its end (page
  /// 22, 4). What the box holds, words or a picture, is staged in its
  /// place, so nothing is lost. Nothing, while nothing is staged.
  void bringBack(ChatId chat, [Staged? which]) {
    final staged = which ?? of(chat).firstOrNull;
    if (staged == null) return;
    if (_stages.containsKey(staged.token)) return _takeBack(chat, staged);
    final sync = ref.read(draftSyncProvider);
    final key = sync.keyOf(chat);
    final had = ref.read(composerDraftsProvider)[key] ?? '';
    final hadBox = sync.holds(key);
    final hadWhole = sync.whole(key);
    // As the server tells a box that holds nothing to stage, once the
    // pictures still on their way up are there.
    final swaps = !_isBlank(key, had);
    final token = Object();
    // The server stages its draft in the brought one's place, so what you
    // typed that it doesn't hold goes first, before the box changes, even
    // none. What it stages there is known by its id before anything after
    // it in the chat's turn goes.
    final backend = ref.read(backendProvider);
    // Why the server refused a picture of what the box holds, when it did.
    String? refused;
    Future<BoxTaken> takes() async {
      try {
        return await hadWhole();
      } on Refused catch (error) {
        refused = error.reason;
        rethrow;
      }
    }

    final call = sync.change(chat, () async {
      final draft = await backend.bringBack(chat, _idOf(staged));
      _held.remove((chat, _keyOf(staged)));
      if (swaps && draft.staged.firstOrNull?.id == draft.version) {
        _staged(chat, token, draft.version, (await hadWhole()).pictures);
      }
      return draft;
    }, first: takes);
    if (swaps) _takeOut(chat, key, token, had);
    final field = sync.bringsBack(
      key,
      staged.box,
      pictures: _held[(chat, _keyOf(staged))],
    );
    _show(chat, [
      if (swaps)
        Staged(token: token, box: hadBox, at: ref.read(clockProvider).now()),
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
            ref.read(composerImagesProvider.notifier).take(key, field);
            drafts.take(key, '');
          }
          if (swaps) _putBack(key, hadBox, _held.remove((chat, token)));
          if (refused case final why?) drafts.notSent(key, why);
        },
        doing: 'while bringing back a staged message',
      ),
    );
  }

  /// Whether the box known by [key], whose words are [field], holds nothing
  /// to stage, as it holds nothing to send: no words but spaces, and no
  /// picture, one still on its way up included.
  bool _isBlank(Object? key, String field) =>
      withoutImageMarks(field).trim().isEmpty &&
      ref.read(composerImagesProvider.notifier).waiting(key, field).isEmpty;

  /// What [chat]'s box known by [key] holds, [field], leaves it as the
  /// message staged by [token], its images with it, and what it sets as it
  /// sends.
  void _takeOut(ChatId chat, Object? key, Object token, String field) {
    final (text: _, :images) = draftForm(
      field,
      ref.read(composerImagesProvider)[key] ?? const [],
    );
    if (images.isNotEmpty) _held[(chat, token)] = images;
    ref.read(composerImagesProvider.notifier).take(key, field);
    ref.read(composerDraftsProvider.notifier).sent(key);
    ref.read(boxBesideProvider.notifier).take(key, null);
  }

  /// [box], whose stage didn't go, comes back into the one known by [key],
  /// ahead of what you wrote there since, with its [pictures].
  void _putBack(Object? key, BoxDraft box, List<KeptPicture>? pictures) {
    final drafts = ref.read(composerDraftsProvider.notifier);
    final since = ref.read(composerDraftsProvider)[key] ?? '';
    ref.read(mentionMarksProvider).picked(box.chips);
    if (box.extra != null &&
        ref.read(boxBesideProvider.notifier).extraOf(key) == null) {
      ref.read(boxBesideProvider.notifier).take(key, box.extra);
    }
    final field = ref
        .read(composerImagesProvider.notifier)
        .putBack(key, box.text, pictures ?? picturesOf(box));
    drafts.write(key, since.isEmpty ? field : '$field\n\n$since');
  }

  /// Brings [staged] back into [chat]'s box as [bringBack] does, while the
  /// server hasn't answered its stage, and may hold it or not (A509): what
  /// the box holds is staged by itself, [staged]'s words are the box's as if
  /// you had typed them, and the server lets go of it once it has answered.
  void _takeBack(ChatId chat, Staged staged) {
    final sync = ref.read(draftSyncProvider);
    final key = sync.keyOf(chat);
    stage(chat);
    sync.bringsBack(key, staged.box, pictures: _held[(chat, staged.key)]);
    sync.typed(key);
    discard(chat, staged);
    _moved(key, staged: false);
  }

  /// Discards [chat]'s staged message [staged] (page 22, 3), once the
  /// server has answered its stage.
  void discard(ChatId chat, Staged staged) {
    final sync = ref.read(draftSyncProvider);
    final backend = ref.read(backendProvider);
    final going = _stages[staged.token];
    if (going != null) ref.read(keptSendsProvider).drop(going.sendId);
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
        () => going?.done.then((_) => discards()) ?? discards(),
        doing: 'while discarding a staged message',
      ),
    );
  }

  /// Makes [call], one of [chat]'s changes, and tells [failed] why the
  /// server didn't take it, reported as [doing] while it [reports]: a change
  /// of a message whose stage didn't go isn't, as its stage's failure was.
  /// Once none of the chat's is on its way, the list is the server's.
  Future<void> _go(
    ChatId chat,
    Future<ChatDraft> Function() call, {
    void Function(Object error)? failed,
    bool reports = true,
    required String doing,
  }) async {
    _going[chat] = (_going[chat] ?? 0) + 1;
    try {
      final draft = await call();
      if (!ref.mounted) return;
      _take(chat, draft);
    } catch (error, stack) {
      if (!ref.mounted) return;
      if (reports && error is! _Unstaged) {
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
  /// [pictures] are held by it from now on.
  void _staged(ChatId chat, Object token, int id, List<KeptPicture> pictures) {
    _ids[token] = id;
    _tokens[id] = token;
    if (_held.remove((chat, token)) != null) _held[(chat, id)] = pictures;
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
