import 'dart:async';
import 'dart:convert' show jsonEncode;
import 'dart:math' as math;
import 'dart:ui' show AppExitResponse;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' show AppLifecycleListener;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../backend/backend.dart';
import '../backend/keyed_reads.dart';
import '../backend/reach.dart' show Reach;
import '../model/box_draft.dart';
import '../model/chat.dart';
import '../model/thread.dart';
import '../model/shortcuts.dart';
import 'composer.dart';
import 'composer_images.dart';
import 'image_marks.dart';
import 'kept_boxes.dart';
import 'kept_box_draft.dart';
import 'kept_sends.dart';
import 'kept_words.dart' show chipToJson;
import 'mentions.dart' show mentionMarksProvider;
import 'new_chat.dart';
import 'send_to.dart' show KeptSend;
import 'sent_once.dart' show sendsAgainProvider;
import 'time.dart' show clockProvider;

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

/// Whether [sendId] is one this window made.
bool sentFromHere(String sendId) => sendId.startsWith('$_window-');

/// What you're writing in each chat, kept on the server for every device
/// (SPEC §6), and the order this device's writes and sends to each chat go
/// in: a send after the writes before it, a write after everything before
/// it.
final draftSyncProvider = Provider<DraftSync>((ref) {
  final sync = DraftSync(ref);
  ref.onDispose(sync._dispose);
  return sync;
});

/// Writes what a box holds, its words, its pictures, its chips and its title,
/// to the server after a pause in what you type, never a draft it took, and
/// takes the drafts the server's streams bring into it when they are newer
/// than what this device wrote and nothing of yours is waiting (SPEC §6;
/// S748): a chat's composer's and every other box's ([KeptBox]) alike, each
/// by its key. What you typed that the server doesn't have, as while it
/// can't be reached, this device keeps ([KeepsSends.keepBox]), through a
/// quit too, until the server does.
class DraftSync {
  DraftSync(this._ref);

  final Ref _ref;

  /// What the last start left typed in each box, by its place, until the
  /// box takes it ([_takeLeft]).
  final _left = <DraftPlace, KeptBoxDraft>{};

  /// Where each composer stands, by the key its chat is drawn with: what
  /// this device wrote and typed in it, and what goes to its chat.
  final _composers = <Object?, _Writes>{};

  /// The server's reach, heard from the first box known on.
  Reach? _reach;

  /// Hears each gap in reaching the server end, from now on, however short:
  /// as it's back, nothing waits for what went from here before ([_isBack]).
  void _hearsReach() {
    final reach = _ref.read(backendProvider).reach;
    if (identical(reach, _reach)) return;
    _reach?.gaps.removeListener(_isBack);
    _reach = reach..gaps.addListener(_isBack);
  }

  /// The server is heard again after a gap: each box lets go of what it has on
  /// its way from before ([_Writes.back]), whose call went into the dropped
  /// connection and can hang there for Serverpod's 20 s, as your answer
  /// waited behind what you had just typed (A568). A draft's write is as one
  /// that failed, so what the box holds is written again as the server next
  /// tells of it ([heardIn]). A send is let go of where it goes again beside
  /// its call, as the server takes each id once ([sendsAgainProvider]).
  void _isBack() {
    final again = _ref.read(sendsAgainProvider);
    for (final MapEntry(:key, value: writes) in [..._composers.entries]) {
      if (!writes.back(sends: again) || writes.writing > 0) continue;
      writes.typed = true;
      writes.slow?.cancel();
      _keepsHere(key, writes);
    }
  }

  /// Each write, change and send that went to a chat, by the key its
  /// composer is drawn with (SPEC §12.5): only the last that went settles
  /// the composer as it answers ([_settle]).
  final _turns = KeyedReads<Object?>();

  /// You typed in the composer known by [key]: what it holds goes to its
  /// chat after [draftPause], once you stop.
  void typed(Object? key) {
    if (key case final KeptBox box) box.typed(_ref);
    final writes = _writesOf(key);
    writes.typedAt = _ref.read(clockProvider).now();
    _writesSoon(key, writes);
    _putsUp(key);
  }

  /// What the box known by [key] keeps beside its words changed, or what its
  /// new chat is set to: it goes with them, while the box holds any or its
  /// new chat's settings stand alone.
  void moved(Object? key) {
    final held = holds(key);
    if (held.holds || held.newChat != null) typed(key);
  }

  /// [key]'s box is written once [draftPause] ends.
  void _writesSoon(Object? key, _Writes writes) {
    writes.typed = true;
    writes.pause?.cancel();
    writes.pause = Timer(draftPause, () => _write(key, writes));
  }

  /// What the box known by [key] holds now, as its draft keeps it: each of
  /// its pictures the server keeps, by its id.
  BoxDraft holds(Object? key) {
    final words = _ref.read(composerDraftsProvider)[key] ?? '';
    final (:text, :images) = _formOf(key);
    return BoxDraft(
      text: text,
      images: keptOf(images),
      chips: _ref.read(mentionMarksProvider).chipsIn(words),
      title: _ref.read(boxTitlesProvider)[key] ?? '',
      newChat: newChatDraftOf(_ref.read, key),
      extra: _ref.read(boxBesideProvider.notifier).extraOf(key),
    );
  }

  /// The words of the box known by [key], and its pictures in their places.
  ({String text, List<KeptPicture> images}) _formOf(Object? key) => draftForm(
    _ref.read(composerDraftsProvider)[key] ?? '',
    _ref.read(composerImagesProvider)[key] ?? const [],
  );

  /// The pictures waiting in the box known by [key], in their order there.
  List<MarkedImage> _waitingIn(Object? key) => _ref
      .read(composerImagesProvider.notifier)
      .waiting(key, _ref.read(composerDraftsProvider)[key] ?? '');

  /// What the box known by [key] holds now, once each of its pictures still
  /// on its way up is there: what takes its words out of it, as a stage
  /// does, holds them all then, on every device. One that doesn't make it
  /// stays this device's alone.
  Future<BoxTaken> whole(Object? key) {
    final box = holds(key);
    final pictures = _formOf(key).images;
    final ids = <FutureOr<String?>>[
      for (final picture in _waitingIn(key))
        // One the server refused isn't there, and stays this device's.
        picture.image.id ??
            (picture.image.refused == null ? _putUp(key, picture) : null),
    ];
    return () async {
      final kept = <KeptPicture>[];
      for (final (index, (:image, :at)) in pictures.indexed) {
        final id = await ids[index];
        final made = image.id == null && id != null;
        kept.add((image: made ? image.withId(id) : image, at: at));
      }
      return (box: box.withImages(keptOf(kept)), pictures: kept);
    }();
  }

  /// The pictures on their way up, by their marks, each with the id it gets,
  /// none for one that doesn't make it, and those whose way up failed, which
  /// go again as the server next tells of its box.
  final _puttingUp = <String, Future<String?>>{};
  final _notPutUp = <String>{};

  /// Puts up each picture waiting in the box known by [key] that the server
  /// doesn't keep, whose id its draft then names (S748). One that doesn't
  /// make it stays with its box, on this device, and goes up with its
  /// message; one the server never takes stands there with why, and isn't
  /// put up again by itself (A585).
  void _putsUp(Object? key) {
    for (final picture in _waitingIn(key)) {
      final YourImage(:id, :refused) = picture.image;
      if (id != null || refused != null || _notPutUp.contains(picture.mark)) {
        continue;
      }
      unawaited(_putUp(key, picture));
    }
  }

  /// Puts [picture] up, once however often it's asked for on its way, and
  /// names it in the box known by [key] while that holds it; its id, or none
  /// where it doesn't make it, or the server takes it only in what it goes
  /// with.
  Future<String?> _putUp(Object? key, MarkedImage picture) {
    final MarkedImage(:mark, :image) = picture;
    return _puttingUp[mark] ??= () async {
      try {
        final id = await _ref.read(backendProvider).putUpImage(image);
        if (id == null) {
          _notPutUp.add(mark);
          return null;
        }
        _notPutUp.remove(mark);
        if (_ref.mounted &&
            _ref.read(composerImagesProvider.notifier).keptAs(key, mark, id)) {
          _writesSoon(key, _writesOf(key));
        }
        return id;
      } catch (error, stack) {
        if (error case Refused(:final reason, passes: false)) {
          if (_ref.mounted &&
              _ref
                  .read(composerImagesProvider.notifier)
                  .refusedFor(key, mark, reason)) {
            // With why, as this device keeps its box.
            _writesSoon(key, _writesOf(key));
          }
          return null;
        }
        _notPutUp.add(mark);
        _failed(error, stack, 'while putting up a picture');
        return null;
      } finally {
        unawaited(_puttingUp.remove(mark));
      }
    }();
  }

  /// Reports [error], but with no connection: what you typed is this
  /// device's until the server is back.
  void _failed(Object error, StackTrace stack, String doing) {
    if (_ref.mounted && _ref.read(backendProvider).reach.value.lost) return;
    FlutterError.reportError(
      FlutterErrorDetails(
        exception: error,
        stack: stack,
        library: 'ruddr',
        context: ErrorDescription(doing),
      ),
    );
  }

  /// What you typed in the composer known by [key] goes as a message: it
  /// isn't written as a draft, since the server clears the draft as it
  /// takes the message. What the server holds of it by now, written here or
  /// on another device, is the message's own words, which the box doesn't take
  /// back as it's told them again. This device keeps what it kept of it until
  /// it went ([went]).
  void sent(Object? key) {
    final writes = _composers[key];
    if (writes == null) return;
    writes.pause?.cancel();
    writes.pause = null;
    writes.typed = false;
    writes.content = null;
    if (writes.known case final known?) {
      writes.written = math.max(writes.written ?? -1, known);
    }
  }

  /// What the box known by [key] held, [words], is kept elsewhere now, as a
  /// review keeps its ask, or went by a call that empties no box: it holds
  /// nothing, on any device, unless you wrote in it since.
  void empties(Object? key, String words) {
    if (!_ref.mounted) return;
    final drafts = _ref.read(composerDraftsProvider.notifier);
    if (drafts.wordsIn(key) != words) return;
    drafts
      ..write(key, '')
      ..take(key, '');
  }

  /// What was in the box known by [key] went, so that this device keeps no
  /// more of it, but for what you typed there since.
  void went(Object? key) {
    final writes = _composers[key];
    if (writes != null && (writes.typed || writes.writing > 0)) return;
    _letGo(key);
  }

  /// What goes from the box known by [key] now, as [BoxSends] says; one the
  /// last start left [waited] for the server, by the draft it first went by,
  /// and one that [wentBefore], by a press of yours, as one going again.
  BoxSends sending(
    Object? key, {
    DraftAsSent? waited,
    bool wentBefore = false,
  }) => BoxSends._(
    this,
    key,
    waited ?? asSent(key),
    waited != null || wentBefore,
  );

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
  }) async {
    final backend = _ref.read(backendProvider);
    final key = keyOf(chat);
    await sendFrom(
      key,
      () => backend.send(
        chat,
        text,
        images: images,
        keepsDraft: keepsDraft,
        chips: chips,
        sendId: sendId,
      ),
      sendId: sendId,
    );
    if (!keepsDraft) went(key);
  }

  /// Sends what the box known by [key] held with [go], once what this device
  /// wrote of it before has gone, as [send] does a message. The send
  /// [sendId] doesn't go once you took it back meanwhile, as Cancel does
  /// ([KeepsSends.drop]).
  Future<T> sendFrom<T>(
    Object? key,
    Future<T> Function() go, {
    String? sendId,
  }) {
    // Nothing on its way before it puts back in the box what it sends.
    _turns.begin(key);
    final keeps = _ref.read(keptSendsProvider);
    return _writesOf(key).send(
      () => keeps.dropped(sendId) ? Future.error(const TakenBack()) : go(),
    );
  }

  /// The draft of the box known by [key] as what's in it goes now, once what
  /// this device wrote of it before has gone.
  DraftAsSent asSent(Object? key) {
    final writes = _writesOf(key);
    final draft = DraftAsSent(writes.known, writing: writes.unanswered);
    if (writes.writing > 0) {
      unawaited(
        writes.writesGone.then(
          (_) => draft
            ..version = writes.known
            ..writing = writes.unanswered,
        ),
      );
    }
    return draft;
  }

  /// A message to [chat] that waited for the server went, leaving the
  /// chat's draft as it was: one still from before it, [draft], is its own
  /// words, and goes, as an ordinary send clears it. One written since, on
  /// any device, stays, so the chat's stream says first what the server
  /// holds now.
  void wentLate(ChatId chat, DraftAsSent draft) =>
      _wentLateFrom(keyOf(chat), draft);

  /// The same for the box known by [key], any other than a chat's: once the
  /// server told what each box holds now, which the drafts' stream may not
  /// have yet, as at a start or after a gap.
  Future<void> _wentLateFromBox(Object? key, DraftAsSent draft) async {
    final version = draft.version;
    if (version == null || (_writesOf(key).known ?? -1) > version) return;
    final told = await _toldWhole();
    // A server that keeps no box has none to let go of.
    if (told == null || !_ref.mounted) return;
    toldBoxes(told);
    _wentLateFrom(key, draft);
  }

  /// What each box holds, as the server first tells it now; null from one
  /// that keeps none. It waits for no more than that: a stream's end can
  /// hang in a connection that dropped.
  Future<DraftsTold?> _toldWhole() {
    final whole = Completer<DraftsTold?>();
    void tell(DraftsTold? told) {
      if (!whole.isCompleted) whole.complete(told);
    }

    final heard = _ref
        .read(backendProvider)
        .watchDrafts()
        .listen(
          (told) {
            if (told.whole != null) tell(told);
          },
          onError: (Object _) => tell(null),
          onDone: () => tell(null),
        );
    return whole.future.whenComplete(() => unawaited(heard.cancel()));
  }

  void _wentLateFrom(Object? key, DraftAsSent draft) {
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

  /// A message from the box known by [key] the last start left goes on, by
  /// the [draft] it first went by: that draft is its own words, so the box
  /// holds none of it, unless you typed there since. Nor does it take the
  /// write of it that wasn't answered then, should the server have it
  /// ([_Writes.leftLate]).
  void goesOn(Object? key, DraftAsSent draft) {
    final DraftAsSent(:version, :writing) = draft;
    if (version == null && writing == null) return;
    final writes = _writesOf(key);
    if (!writes.leftSettled) writes.left = writing ?? writes.left;
    if (version == null) return;
    writes.written = math.max(writes.written ?? -1, version);
    if (writes.typed ||
        writes.pause != null ||
        writes.writing > 0 ||
        (writes.known ?? -1) > version) {
      return;
    }
    _take(key, BoxDraft.none);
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
  /// brought meanwhile, if any (L157). A bring back first writes what the
  /// box holds as it goes, [first], even none, in the same turn as the
  /// change, so that the server stages those words in its place, whether a
  /// write before it went or failed; when that write fails, the change
  /// doesn't go, and fails with it, and the box keeps what you wrote. One
  /// that [stages] took what the box held with it, so the draft the server
  /// holds until it goes is its own words, which the box doesn't take back;
  /// [again], as its answer was lost, it empties only the server's draft:
  /// what the box holds by then came since, so it stays, and is written
  /// again ([_keepsBox]).
  Future<ChatDraft> change(
    ChatId chat,
    Future<ChatDraft> Function() go, {
    Future<BoxTaken>? first,
    bool stages = false,
    bool again = false,
  }) {
    final key = keyOf(chat);
    final writes = _writesOf(key);
    if (first != null) {
      writes.pause?.cancel();
      writes.pause = null;
      writes.typed = false;
    }
    final call = _Call();
    final turn = _turns.begin(key);
    final backend = _ref.read(backendProvider);
    return writes.write(call, () async {
      final ChatDraft stored;
      try {
        if (first != null) {
          try {
            final held = (await first).box;
            writes.written = (await _keeps(backend, chat, held)).version;
          } catch (_) {
            // What you wrote stays yours, written again at your next
            // keystroke or the next draft the chat's stream brings.
            writes.typed = true;
            rethrow;
          }
        }
        final had = writes.known ?? -1;
        try {
          stored = await go();
        } catch (_) {
          if (stages) writes.written = math.max(writes.written ?? -1, had);
          _settle(key, writes, turn, null);
          rethrow;
        }
        if (call.letGo) {
          _cameLate(key, writes, stored);
        } else {
          writes.written = math.max(writes.written ?? -1, stored.version);
          if (stages && again) {
            _settle(key, writes, turn, null);
            _keepsBox(key, writes, stored);
          } else {
            _settle(key, writes, turn, stored);
          }
        }
      } finally {
        writes.ended(call);
      }
      // Once it's counted out: this device lets go of nothing while anything
      // is on its way.
      if (!writes.typed && writes.writing == 0) _reached(key, writes);
      return stored;
    });
  }

  /// A stage that went again was answered with [stored]: what the box known
  /// by [key] holds is written after it, unless its own pause does, or the
  /// server holds a newer draft than [stored], as where the stage had gone
  /// the first time.
  void _keepsBox(Object? key, _Writes writes, ChatDraft stored) {
    if (writes.pause != null) return;
    final emptied = stored.version >= writes.known! && holds(key) != stored.box;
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
  /// What you typed that the server doesn't have stands against one written
  /// on another device by when each was typed: the last wins, as when two
  /// devices write at once (chat.md, *Your draft follows you*). Why its
  /// words didn't go stands with them ([ComposerNotSent.heard]).
  void heardIn(Object? key, ChatDraft draft) {
    _hears(key, draft);
    _ref.read(composerNotSentProvider.notifier).heard(key);
  }

  void _hears(Object? key, ChatDraft draft) {
    _takeLeft(key);
    final writes = _writesOf(key);
    final known = writes.known;
    final had = writes.content ?? BoxDraft.none;
    writes._knows(draft.version);
    _putsUpAgain(key);
    if (writes.leftLate(draft.box) && _cameLate(key, writes, draft)) return;
    // Another came after it, if it came at all.
    if (draft.version > (writes.written ?? -1)) writes.settlesLeft();
    if (_isLater(draft, than: writes, known: known)) {
      writes.typed = false;
      _letGo(key);
    } else if (_writesUnwritten(key)) {
      return;
    }
    if (draft.version <= (writes.written ?? -1)) return;
    if (writes.writing > 0) {
      // Kept for when what's on its way answers, which may be older.
      if (draft.version > (writes.missed?.version ?? -1)) {
        writes.missed = draft;
      }
      return;
    }
    if (writes.typed) return;
    writes.missed = null;
    writes.content = draft.box;
    if (draft.box != had) {
      _take(key, draft.box, at: draft.at);
    } else if (draft.box.holds) {
      // The same words, which another device wrote again: they stand as they
      // are, its box told, as an issue's moved to its other side is.
      if (key case final KeptBox box) box.took(_ref);
    }
  }

  /// What went from the box known by [key] before the server was back
  /// reached it after all, and left [stored] there, as its answer or the
  /// stream says: what the box holds by now is written over it, another
  /// device's words it took meanwhile too. Whether that's what the server
  /// holds: it does nothing where something newer is there.
  bool _cameLate(Object? key, _Writes writes, ChatDraft stored) {
    if (!_ref.mounted ||
        stored.version <= (writes.written ?? -1) ||
        stored.version < (writes.known ?? -1)) {
      return false;
    }
    writes.written = stored.version;
    writes.content = stored.box;
    writes.settlesLeft();
    if (writes.pause == null) _write(key, writes);
    return true;
  }

  /// Whether [draft] was written on another device after you typed what
  /// [than] holds unwritten here, past the last the server [known] told: one
  /// that holds nothing replaces nothing.
  bool _isLater(ChatDraft draft, {required _Writes than, int? known}) =>
      than.typed &&
      than.pause == null &&
      than.writing == 0 &&
      draft.box.holds &&
      draft.version > (known ?? -1) &&
      draft.version > (than.written ?? -1) &&
      switch ((draft.at, than.typedAt)) {
        (final written?, final typed?) => written.isAfter(typed),
        _ => false,
      };

  /// Your boxes as the server tells them (S748's drafts.watch): each of
  /// [told]'s, and, told whole, each it doesn't name, which holds nothing. A
  /// new chat's whose first message went is its chat's own from then on.
  void toldBoxes(DraftsTold told) {
    final named = <Object?>{};
    void hear(PlaceBox box, ChatDraft draft) {
      if (!startsFrom(_ref.read, box)) heardIn(box, draft);
    }

    for (final (place, draft) in told.drafts) {
      final box = PlaceBox(place);
      named.add(box);
      hear(box, draft);
    }
    if (told.whole case final version?) {
      for (final box in {
        ..._composers.keys.whereType<PlaceBox>(),
        ..._left.keys.map(PlaceBox.new),
        for (final place in _ref.read(keptSendsProvider).whysAt)
          if (keyAt(place) case final PlaceBox box) box,
      }) {
        if (!named.contains(box)) {
          hear(box, ChatDraft(text: '', version: version));
        }
      }
      _ref.read(boxesToldProvider.notifier).whole();
    }
  }

  /// The pictures of [key]'s box that the server doesn't have, as those
  /// whose way up failed or that the last start left, go again.
  void _putsUpAgain(Object? key) {
    for (final picture in _waitingIn(key)) {
      _notPutUp.remove(picture.mark);
    }
    _putsUp(key);
  }

  /// The box known by [key] takes [draft], another device's or what this
  /// one kept: its words, with each picture in its place, its chips, its
  /// title and what it keeps beside them. Its box is told too, as another
  /// device may have moved the same words to its other side, as an issue's
  /// from Comment to Note (S591), which its own writes' answers never are
  /// ([_settle]). The words, as the box holds them.
  String _take(
    Object? key,
    BoxDraft draft, {
    List<KeptPicture>? pictures,
    DateTime? at,
  }) {
    final before = _ref.read(composerDraftsProvider)[key] ?? '';
    if (key case final KeptBox box
        when before.isNotEmpty || draft.text.isNotEmpty) {
      box.took(_ref);
    }
    _ref.read(mentionMarksProvider).picked(draft.chips);
    _ref.read(boxTitlesProvider.notifier).take(key, draft.title);
    _ref.read(boxBesideProvider.notifier).take(key, draft.extra);
    if (key case PlaceBox(
      place: DraftPlace(kind: DraftPlaceKind.newChat),
    ) when !startsFrom(_ref.read, key)) {
      _ref.read(newChatDraftsProvider.notifier).told(key, draft, at: at);
    }
    final field = _ref
        .read(composerImagesProvider.notifier)
        .lay(
          key,
          before: before,
          text: draft.text,
          images: pictures ?? picturesOf(draft),
        );
    _ref.read(composerDraftsProvider.notifier).take(key, field);
    return field;
  }

  /// The box known by [key] holds [draft] again, a staged message of its,
  /// with its [pictures] where this device has them, which the server puts
  /// in it by itself ([change]); the words, as the box holds them.
  String bringsBack(
    Object? key,
    BoxDraft draft, {
    List<KeptPicture>? pictures,
  }) => _take(key, draft, pictures: pictures);

  /// The box known by [key] takes what the last start left typed in it that
  /// the server didn't have, if anything, to be written as it's next told of.
  void _takeLeft(Object? key) {
    final left = _left.remove(placeOf(key));
    if (left == null) return;
    final writes = _writesOf(key)
      ..typed = true
      ..typedAt = left.at
      ..here = left.place;
    if (left.over case final over?) writes._knows(over);
    if (writes.pause != null || writes.writing > 0) return;
    _take(key, left.draft, pictures: left.pictures, at: left.at);
  }

  /// Each box of a chat's or of a place's takes what the last start left in
  /// it through [pairing], this app's ([boxDraftsProvider]).
  void takesLeft(String pairing) {
    final kept = _ref.read(keptSendsProvider);
    // A send's own words are never its box's again, the server telling them
    // before the send goes on (A517). A new chat's row says them meanwhile.
    for (final (place, draft) in kept.draftsLeft(pairing)) {
      if (place.kind == DraftPlaceKind.newChat) continue;
      if (keyAt(place) case final key?) goesOn(key, draft);
    }
    for (final left in kept.boxesLeft(pairing)) {
      _left[left.place] = left;
    }
    for (final place in [..._left.keys]) {
      // An issue's takes its own as the issue is next read.
      if (keyAt(place) case final key?) {
        _takeLeft(key);
        _ref.read(composerNotSentProvider.notifier).heard(key);
      }
    }
    _ref.read(boxesToldProvider.notifier).left();
  }

  /// What the box at [place] is known by, as [placeOf] says where it stands;
  /// null for an issue's, which its issue knows ([IssueReplyBox]).
  Object? keyAt(DraftPlace place) => switch (place) {
    DraftPlace(kind: DraftPlaceKind.chat, key: '') => keyOf(ChatId(place.id)),
    DraftPlace(kind: DraftPlaceKind.project, :final key)
        when key.startsWith(issueBoxKey) =>
      null,
    _ => PlaceBox(place),
  };

  /// Where the box known by [key] stands, as this device keeps it: a chat's
  /// composer by its chat, a new chat's until it starts by its own place.
  DraftPlace? placeOf(Object? key) => switch (_chatOf(key)) {
    final chat? => DraftPlace.chat(chat, ''),
    null => switch (key) {
      KeptBox(:final place) => place,
      _ => null,
    },
  };

  /// This device keeps what the box known by [key] holds, as the server
  /// doesn't have it yet.
  void _keepsHere(Object? key, _Writes writes) {
    final place = placeOf(key);
    if (place == null) return;
    _ref
        .read(keptSendsProvider)
        .keepBox(
          KeptBoxDraft(
            place: place,
            at: writes.typedAt ?? _ref.read(clockProvider).now(),
            over: writes.known,
            draft: holds(key),
            pictures: _formOf(key).images,
          ),
        );
    // Kept by another place before its chat started.
    if (writes.here case final was? when was != place) _letGo(key);
    writes.here = place;
  }

  /// The server has what the box known by [key] holds: this device keeps
  /// none of it, but while a picture of it isn't there.
  void _reached(Object? key, _Writes writes) =>
      _awaitsPicture(key) ? _keepsHere(key, writes) : _letGo(key);

  /// Whether the box known by [key] holds a picture the server doesn't.
  bool _awaitsPicture(Object? key) =>
      _waitingIn(key).any((picture) => picture.image.id == null);

  /// This device keeps nothing of the box known by [key]: the server has it,
  /// or it went.
  void _letGo(Object? key) {
    final writes = _composers[key];
    final here = writes?.here;
    if (writes == null || here == null) return;
    writes.here = null;
    _ref.read(keptSendsProvider).letBoxGo(here);
  }

  /// How long the app's end waits for this device to keep it at the most.
  static const _endWaits = Duration(seconds: 2);

  /// The app is put away, or ends: what you typed that the server doesn't
  /// have goes to it now, and this device keeps it meanwhile, so that
  /// nothing is lost should it end before the server answers. Once this
  /// device keeps it.
  Future<void> putDown() async {
    for (final MapEntry(:key, value: writes) in [..._composers.entries]) {
      if (!writes.typed && writes.writing == 0 && !_awaitsPicture(key)) {
        continue;
      }
      _keepsHere(key, writes);
      if (writes.pause case final pause?) {
        pause.cancel();
        _write(key, writes);
      }
    }
    await _ref
        .read(keptSendsFileProvider)
        ?.written
        .timeout(_endWaits, onTimeout: () {});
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
    ChatDraft? stored, {
    BoxDraft? wrote,
  }) {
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
    writes.content = newest.box;
    // What it wrote, it holds; a picture still on its way up aside.
    if (identical(newest, stored) && _reads(newest.box, wrote)) return;
    if (!_reads(newest.box, holds(key))) {
      _take(key, newest.box, at: newest.at);
    }
  }

  /// Whether [one] and [other] read the same in a box: their words, their
  /// pictures and their title.
  static bool _reads(BoxDraft one, BoxDraft? other) =>
      other != null &&
      one.text == other.text &&
      one.title == other.title &&
      listEquals(one.images, other.images);

  /// Whether a box holds something you began that waits on this start: what
  /// the server hasn't got yet, a picture too; words it has nowhere to keep
  /// for now, as those you write in a new chat while its first message starts
  /// it; or a call let go of as the server was back, which can still land
  /// over what you wrote since, for this start to write that again
  /// ([_cameLate]). What the server has, the next start opens with.
  bool get holdsYours {
    final drafts = _ref.read(composerDraftsProvider);
    final images = _ref.read(composerImagesProvider);
    return {...drafts.keys, ...images.keys, ..._composers.keys}.any((key) {
      if (_awaitsPicture(key)) return true;
      if (_keeperOf(key) == null) return (drafts[key] ?? '').trim().isNotEmpty;
      final writes = _composers[key];
      return writes != null &&
          (writes.typed ||
              writes.pause != null ||
              writes.writing > 0 ||
              writes.awaitsLate);
    });
  }

  /// Writes what the composer known by [key] holds now, after what went to
  /// its chat before it. A new chat's waits for its agent to start.
  void _write(Object? key, _Writes writes) {
    writes.pause = null;
    final keep = _keeperOf(key);
    if (keep == null) return;
    _ref.read(composerNotSentProvider.notifier).wrote(key);
    final held = holds(key).kept;
    // What the server has already, or a box no one wrote in, which it knows
    // nothing of.
    if (writes.writing == 0 &&
        (held == writes.content ||
            (held == BoxDraft.none && writes.known == null))) {
      writes.typed = false;
      return _reached(key, writes);
    }
    writes.typed = false;
    final call = _Call(held);
    final turn = _turns.begin(key);
    // While the server can't be reached, or is slow to answer, this device
    // keeps it.
    final reach = _ref.read(backendProvider).reach;
    if (reach.value.lost) _keepsHere(key, writes);
    writes.slow?.cancel();
    final slow = writes.slow = Timer(keptAfter, () => _keepsHere(key, writes));
    unawaited(
      writes.write(call, () async {
        writes.unanswered = _Writes.readsAs(held);
        try {
          final stored = await keep(held);
          writes.unanswered = null;
          if (call.letGo) {
            _cameLate(key, writes, stored);
            return;
          }
          writes.written = math.max(writes.written ?? -1, stored.version);
          _settle(key, writes, turn, stored, wrote: held);
          slow.cancel();
          if (!writes.typed) _reached(key, writes);
        } catch (error, stack) {
          if (call.letGo) return;
          // What you wrote stays yours, for no draft to take its place
          // until it is written again: at your next keystroke, or at the
          // next draft the server's stream brings, once it is back.
          writes.typed = true;
          slow.cancel();
          if (_ref.mounted) _keepsHere(key, writes);
          _failed(error, stack, 'while saving a draft');
        } finally {
          writes.ended(call);
        }
      }),
    );
  }

  _Writes _writesOf(Object? key) {
    _hearsReach();
    return _composers.putIfAbsent(key, _Writes.new);
  }

  /// What keeps what the composer known by [key] holds on the server: its
  /// chat's draft, or a [KeptBox]'s own; none for a new chat's while its
  /// first message starts its agent, whose chat keeps it from then on.
  Future<ChatDraft> Function(BoxDraft draft)? _keeperOf(Object? key) {
    if (_chatOf(key) case final chat?) {
      final backend = _ref.read(backendProvider);
      return (draft) => _keeps(backend, chat, draft);
    }
    if (startsFrom(_ref.read, key)) return null;
    return switch (key) {
      final KeptBox box => box.keeper(_ref),
      _ => null,
    };
  }

  /// [draft] as [chat]'s own.
  static Future<ChatDraft> _keeps(
    Backend backend,
    ChatId chat,
    BoxDraft draft,
  ) => backend.setDraft(
    chat,
    draft.text,
    images: draft.images,
    chips: draft.chips,
    // Empty for none, which takes away what stood there.
    extra: draft.extra ?? '',
  );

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
    _reach?.gaps.removeListener(_isBack);
    for (final writes in _composers.values) {
      writes.pause?.cancel();
      writes.slow?.cancel();
    }
    _composers.clear();
    _turns.dropAll();
  }
}

/// Your boxes' drafts as the server tells them, heard while the window runs,
/// as the app's root listens to it (S748): each box takes its own, and
/// first, once this app is paired, what the last start left typed in it that
/// the server didn't have. Put away or closed, the window leaves nothing of
/// what you typed unkept ([DraftSync.putDown]).
final boxDraftsProvider = Provider<void>((ref) {
  final life = AppLifecycleListener(
    onHide: () => unawaited(ref.read(draftSyncProvider).putDown()),
    onExitRequested: () async {
      await ref.read(draftSyncProvider).putDown();
      return AppExitResponse.exit;
    },
  );
  ref.onDispose(life.dispose);
  if (ref.watch(pairingNameProvider) case final pairing?) {
    // A provider changes no other while it's built.
    scheduleMicrotask(() {
      if (ref.mounted) ref.read(draftSyncProvider).takesLeft(pairing);
    });
  }
  final told = ref
      .watch(backendProvider)
      .watchDrafts()
      .listen(
        (told) => ref.read(draftSyncProvider).toldBoxes(told),
        // The stream comes back by itself; a server from before it has none,
        // which leaves what you type to this device.
        onError: (Object _) {},
      );
  ref.onDispose(told.cancel);
});

/// What a box held as something took its words out of it
/// ([DraftSync.whole]): its draft, and its pictures in their places, those
/// this device alone has too.
typedef BoxTaken = ({BoxDraft box, List<KeptPicture> pictures});

/// One send of yours from the box known by its key, however often it goes
/// (S748): each time once what this device wrote of the box before has gone,
/// naming the place the server empties as it takes it ([call]). One that
/// goes again may come after words you wrote there since, on any device: it
/// names none, and leaves the draft, which goes once it went if it's still
/// its own words ([DraftSync.wentLate]'s rule).
class BoxSends {
  BoxSends._(this._sync, this._key, this._draft, this._again);

  final DraftSync _sync;
  final Object? _key;

  /// Its box's draft as it first went.
  DraftAsSent get draft => _draft;
  final DraftAsSent _draft;

  /// Whether it went before.
  bool _again;

  /// Sends with [go], given the box's place, none where the server keeps it
  /// by none, nor for one that's [late], having waited for its turn, for the
  /// server or for its pictures to be up, since you may have written in the
  /// box meanwhile. The send [sendId] doesn't go once you took it back
  /// ([DraftSync.sendFrom]).
  Future<T> call<T>(
    Future<T> Function(DraftPlace? box) go, {
    String? sendId,
    bool late = false,
  }) async {
    final again = _again || late;
    _again = true;
    final box = switch (_key) {
      PlaceBox(:final place) when !again => place,
      _ => null,
    };
    final made = await _sync.sendFrom(_key, () => go(box), sendId: sendId);
    _sync.went(_key);
    if (again && _sync._ref.mounted) {
      unawaited(_sync._wentLateFromBox(_key, _draft));
    }
    return made;
  }
}

/// A chat's draft as you sent a message of yours to it, by the number the
/// server gave it (A515): what the message's words were written in.
class DraftAsSent {
  DraftAsSent(this.version, {this.writing});

  /// As [send], which this device kept, first went.
  DraftAsSent.kept(KeptSend send) : this(send.draft, writing: send.writing);

  /// Its number; null with none told.
  int? version;

  /// The write of it not answered by then, by what it reads as
  /// ([_Writes.readsAs]): the server may have it, by a number this device
  /// doesn't know. Null with none.
  String? writing;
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

  /// How many of its writes haven't been answered yet, but for those from
  /// before the server was back ([back]).
  int get writing => _writes.length;

  /// Whether it holds what you typed that the server doesn't: typed since
  /// its last write went out, or in that write, which failed.
  var typed = false;

  /// What the server has of it, as it last answered or told, where nothing
  /// went from it since.
  BoxDraft? content;

  /// When you last typed in it.
  DateTime? typedAt;

  /// The place this device keeps it by, as the server doesn't have it
  /// ([DraftSync._keepsHere]); null while it keeps none.
  DraftPlace? here;

  /// The wait for its last write's answer, past which this device keeps it.
  Timer? slow;

  /// The pause after what you typed, at whose end it is written.
  Timer? pause;

  /// The newest draft the chat's stream brought while a write or a change
  /// of this device's was on its way, which the composer takes once that
  /// answers, if it's newer than the answer.
  ChatDraft? missed;

  /// Its writes, its changes among them, and its sends, on their way or
  /// waiting to go: the next write waits for them all, and the next send for
  /// the writes.
  final _writes = <_Call>[], _sends = <_Call>[];

  /// Those from before the server was back that haven't ended yet ([back]).
  final _late = <_Call>[];

  /// The write of its draft not answered as a message from it that the last
  /// start left first went ([DraftAsSent.writing]), until the server tells of
  /// it or of one after it.
  String? left;

  /// Whether the server told which draft stands after that one, so that
  /// nothing told later is taken for it.
  var leftSettled = false;

  void settlesLeft() {
    left = null;
    leftSettled = true;
  }

  /// Its last write of its draft, by what it reads as, until the server
  /// answers it: one on its way, or whose answer was lost.
  String? unanswered;

  /// What [box] reads as, its words, its pictures, its title, its chips and
  /// what it keeps beside them, in a digest, as this device keeps no words
  /// but those that wait.
  static String readsAs(BoxDraft box) => KeptWhy.digestOf(
    jsonEncode([
      box.text,
      box.title,
      box.extra ?? '',
      [
        for (final image in box.images) [image.id, image.at],
      ],
      [for (final chip in box.chips) chipToJson(chip)],
    ]),
  );

  /// Whether one of them can still land.
  bool get awaitsLate => _late.isNotEmpty;

  /// Writes [call] with [go] once what went to the chat before it, written
  /// or sent, has gone: at once when nothing is on its way.
  Future<T> write<T>(_Call call, Future<T> Function() go) =>
      _goes(call, go, _writes, after: [..._writes, ..._sends]);

  /// Sends with [go] once the writes before it have gone: at once when
  /// none is on its way. Sends don't wait for one another, as they didn't
  /// before drafts (not_sent_test.dart, *both go straight*).
  Future<T> send<T>(Future<T> Function() go) =>
      _goes(_Call(), go, _sends, after: [..._writes]);

  Future<T> _goes<T>(
    _Call call,
    Future<T> Function() go,
    List<_Call> among, {
    required List<_Call> after,
  }) {
    among.add(call);
    Future<T> goes() {
      call.goes = true;
      return go();
    }

    final done = after.isEmpty
        ? Future.sync(goes)
        : Future.wait([
            for (final each in after) each.gone,
          ]).then((_) => goes());
    done
        .then<void>((_) {}, onError: (Object _) {})
        .whenComplete(() => ended(call));
    return done;
  }

  /// [call] has gone, whether it went through or not: nothing waits for it.
  void ended(_Call call) {
    for (final among in [_writes, _sends, _late]) {
      among.remove(call);
    }
    if (!call._gone.isCompleted) call._gone.complete();
  }

  /// Once its writes on their way now have gone.
  Future<void> get writesGone =>
      Future.wait([for (final each in _writes) each.gone]);

  /// The server is back after it was lost: nothing waits any more for the
  /// writes on their way since before, nor for the [sends], and what the
  /// server tells of the box is the box's again. One still waiting to go
  /// goes in its turn. Whether it let go of a write of its draft.
  bool back({required bool sends}) {
    final before = [
      for (final call in [..._writes, if (sends) ..._sends])
        if (call.goes) call,
    ];
    for (final call in before) {
      call.letGo = true;
      ended(call);
    }
    _late.addAll(before);
    if (_writes.isEmpty) missed = null;
    return before.any((call) => call.writes != null);
  }

  /// Whether [box], which the server tells of, reads as what one of its
  /// calls from before the server was back leaves there: a draft's own
  /// words, the last start's too ([left]), or, after a send or a change of
  /// what's staged, nothing.
  bool leftLate(BoxDraft box) =>
      (left != null && readsAs(box) == left) ||
      _late.any(
        (call) => switch (call.writes) {
          final wrote? => DraftSync._reads(box, wrote),
          null => !box.holds,
        },
      );
}

/// One call of a box's to the server: a write of its draft, a change of
/// what's staged from it, or a send.
class _Call {
  _Call([this.writes]);

  /// What a draft's write writes; null for a change or a send.
  final BoxDraft? writes;

  /// Whether it went to the server, what it waited for gone.
  var goes = false;

  /// Whether the box let go of it, as the server was back while it was on its
  /// way ([_Writes.back]).
  var letGo = false;

  /// Once nothing waits for it any more: it ended, or was let go of.
  Future<void> get gone => _gone.future;
  final _gone = Completer<void>();
}
