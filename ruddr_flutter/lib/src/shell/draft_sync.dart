import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show AppExitResponse;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' show AppLifecycleListener;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ruddr_client/call_connections.dart'
    show CallConnections, CallCut;

import '../backend/backend.dart';
import '../backend/keyed_reads.dart';
import '../backend/server_api.dart' show isUnreached;
import '../model/box_draft.dart';
import '../model/chat.dart';
import '../model/thread.dart';
import '../model/shortcuts.dart';
import '../widgets/reported.dart';
import 'composer.dart';
import 'composer_images.dart';
import 'image_marks.dart';
import 'issue_glance.dart' show IssueReplyBox;
import 'kept_boxes.dart';
import 'kept_box_draft.dart';
import 'kept_sends.dart';
import 'kept_words.dart' show BoxWrite, draftDigest;
import 'mentions.dart' show mentionMarksProvider;
import 'new_chat.dart';
import 'note_boxes.dart' show NoteBox;
import 'send_to.dart' show KeptSend;
import 'sent_once.dart' show serverKeepsUpProvider;
import 'time.dart' show clockProvider;
import 'write_count.dart';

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

  /// Where each composer stands, by the key its chat is drawn with: what
  /// this device wrote and typed in it, and what goes to its chat.
  final _composers = <Object?, _Writes>{};

  /// This device's count of its writes, by which the server tells which of two
  /// it made later, whichever came last (S832).
  WriteCount get _counts => _ref.read(writeCountProvider);

  /// Each write, change and send that went to a chat, by the key its
  /// composer is drawn with (SPEC §12.5): only the last that went settles
  /// the composer as it answers ([_settle]).
  final _turns = KeyedReads<Object?>();

  /// You typed in the composer known by [key]: what it holds goes to its
  /// chat after [draftPause], once you stop.
  void typed(Object? key) {
    if (key case final KeptBox box) box.typed(_ref);
    final writes = _writesOf(key)
      ..acted(
        _ref.read(clockProvider).now(),
        held: _ref.read(backendProvider).reach.value.lost,
      );
    if (writes.early) _letGo(key);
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

  /// What the box known by [key] holds now, for what takes it out of there,
  /// as a stage does, to read each time it goes: whole, on every device, once
  /// each of its pictures is up, one that didn't make it put up again. It
  /// never goes without one: it fails while one can't get there, and as the
  /// server refuses one, by why.
  Future<BoxTaken> Function() whole(Object? key) {
    final box = holds(key);
    final pictures = _formOf(key).images;
    final waiting = _waitingIn(key);
    return () async {
      await Future.wait([
        for (final (index, picture) in waiting.indexed)
          if (pictures[index] case (
            :final image,
            :final at,
          ) when image.id == null)
            _isUp(
              key,
              picture,
            ).then((id) => pictures[index] = (image: image.withId(id), at: at)),
      ]);
      return (box: box.withImages(keptOf(pictures)), pictures: pictures);
    };
  }

  /// [picture]'s id, of the box known by [key], once it's up; it fails as the
  /// server never takes it, or takes it only in what it goes with (S748).
  Future<String> _isUp(Object? key, MarkedImage picture) async {
    if (picture.image.refused case final why?) throw Refused(why);
    return await _putUp(key, picture) ??
        (throw StateError('The server takes no picture ahead of its message.'));
  }

  /// The pictures on their way up, by their marks, each with the id it gets,
  /// and those whose way up failed, which go again as the server next tells of
  /// its box.
  final _puttingUp = <String, Future<String?>>{};
  final _notPutUp = <String>{};

  /// Puts up each picture waiting in the box known by [key] that the server
  /// doesn't keep, whose id its draft then names (S748). One that doesn't
  /// make it stays with its box, on this device, and goes up with its
  /// message; one the server never takes stands there with why, and isn't
  /// put up again by itself (A585).
  void _putsUp(Object? key) {
    if (key case KeptBox(sendsPictures: true)) return;
    for (final picture in _waitingIn(key)) {
      final YourImage(:id, :refused) = picture.image;
      if (id != null || refused != null || _notPutUp.contains(picture.mark)) {
        continue;
      }
      _putUp(key, picture).then<void>(
        (_) {},
        onError: (Object error, StackTrace stack) {
          // Its box says why of one the server never takes.
          if (error case Refused(passes: false)) return;
          _failed(error, stack, 'while putting up a picture');
        },
      );
    }
  }

  /// Puts [picture] up, once however often it's asked for on its way, and
  /// names it in the box known by [key] while that holds it; its id, or none
  /// from a server that takes it only in what it goes with (S748). It fails
  /// where it doesn't make it; one the server never takes stands in its box
  /// with why too (A585).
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
      } catch (error) {
        switch (error) {
          case Refused(:final reason, passes: false):
            if (_ref.mounted &&
                _ref
                    .read(composerImagesProvider.notifier)
                    .refusedFor(key, mark, reason)) {
              // With why, as this device keeps its box.
              _writesSoon(key, _writesOf(key));
            }
          default:
            _notPutUp.add(mark);
        }
        _notPutUp.add(mark);
        rethrow;
      } finally {
        unawaited(_puttingUp.remove(mark));
      }
    }();
  }

  /// Reports [error], but with no connection, or as one took it along: what you
  /// typed is this device's until the server is back.
  void _failed(Object error, StackTrace stack, String doing) {
    if (error is CallCut) return;
    if (_ref.mounted && _ref.read(backendProvider).reach.value.lost) return;
    reportError(error, stack, doing);
  }

  /// What you typed in the composer known by [key] goes as a message: it
  /// isn't written as a draft, since the server clears the draft as it
  /// takes the message. The draft it was made from is the message's own words,
  /// which the box doesn't take back as it's told them again; one written since
  /// on another device, which the box hadn't shown, isn't. This device keeps
  /// what it kept of it until it went ([went]).
  void sent(Object? key) {
    final writes = _composers[key];
    if (writes == null) return;
    writes.pause?.cancel();
    writes.pause = null;
    writes.typed = false;
    writes.content = null;
    writes.sent(_ref.read(clockProvider).now());
  }

  /// A save wrote what the box known by [key] holds, by a call of its own that empties
  /// no box, as that of your changes to a page is: the box empties of the draft whose
  /// words it held, by its number ([_Writes.shown]), and what of it has yet to go never
  /// does. One written there since, on any device, has another number, and stands
  /// ([_Writes.went]): one told as you typed too, which the box shows next.
  void saved(Object? key) {
    final writes = _composers[key];
    if (writes == null) return;
    writes.pause?.cancel();
    writes
      ..pause = null
      ..typed = writes.held = false
      ..content = null
      ..went = writes.shown ?? 0;
    _ref.read(composerDraftsProvider.notifier).take(key, '');
    _write(key, writes);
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
  /// more of it, but for what you typed there since. What it kept ahead of the
  /// pause ([_Writes.early]) is none of that: typing lets go of it.
  void went(Object? key) {
    final writes = _composers[key];
    if (writes != null &&
        !writes.early &&
        (writes.typed || writes.writing > 0)) {
      return;
    }
    _letGo(key);
  }

  /// A send or a stage of yours emptied the box known by [key], where a write of
  /// it from before can still land, its answer lost ([mayLand]). This device
  /// counts no send, so what the box holds now, none as a rule, is written after
  /// it, for the server to know that one as the older, and nothing written there
  /// since goes with it ([_Writes.went]). Unless you typed there since, which is
  /// written by itself.
  void _outlasts(Object? key) {
    final writes = _composers[key];
    if (writes == null ||
        writes.lost == null ||
        writes.typed ||
        writes.pause != null ||
        writes.writing > 0) {
      return;
    }
    writes.went = writes.over ?? 0;
    _write(key, writes);
  }

  /// A message from the box known by [key] took the draft it was made from
  /// alone: what another device wrote there since, told while the box couldn't
  /// take it, stands in it now, as on the server, and what it holds outlasts an
  /// older write ([_outlasts]).
  void _keepsTheirs(Object? key) {
    final writes = _composers[key];
    final missed = writes?.missed;
    if (missed != null && missed.version > (writes!.over ?? -1)) {
      heardIn(key, missed);
    }
    _outlasts(key);
  }

  /// Whether a write of the box known by [key] can still land on the server, as
  /// one whose answer was lost, over what it's told since.
  bool mayLand(Object? key) => _composers[key]?.lost != null;

  /// What goes from the box known by [key] now, as [BoxSends] says; one the
  /// last start left [waited] for the server, by the draft it first went by,
  /// and one that [wentBefore], by a press of yours, as one going again. It
  /// goes once the server has [first], what goes with it that it keeps by
  /// another call, and fails as that does.
  BoxSends sending(
    Object? key, {
    DraftAsSent? waited,
    bool wentBefore = false,
    Future<void>? first,
  }) => BoxSends._(
    this,
    key,
    waited ?? asSent(key),
    waited != null || wentBefore,
    first,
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
    if (keepsDraft) return;
    went(key);
    if (_ref.mounted) _outlasts(key);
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
    final writes = _writesOf(key);
    return writes.send(
      () => keeps.dropped(sendId)
          ? Future.error(const TakenBack())
          : _empties(writes, go),
    );
  }

  /// Makes [go], a call that empties the box of [writes] as the server takes
  /// it, as a send and a stage do. Its answer lost, the server reached as it
  /// went, it may have emptied it all the same, after what you typed there
  /// since ([_Writes.maybeEmptied]).
  Future<T> _empties<T>(_Writes writes, Future<T> Function() go) async {
    final reached = !_ref.read(backendProvider).reach.value.lost;
    try {
      return await go();
    } on Refused {
      rethrow;
    } catch (_) {
      if (reached) writes.maybeEmptied = true;
      rethrow;
    }
  }

  /// The draft of the box known by [key] that what's in it was made from as it
  /// goes now: the one its words stand over ([_Writes.over]), or this device's
  /// own of them, once what it wrote of the box before has gone. Never one
  /// another device wrote since, however soon this one hears of it.
  DraftAsSent asSent(Object? key) {
    final writes = _writesOf(key);
    final draft = DraftAsSent(writes.over, writing: writes.unanswered);
    if (writes.writing > 0) {
      final before = [...writes._writes];
      unawaited(
        writes.writesGone.then((_) {
          for (final call in before) {
            draft.version = _Writes.newest(draft.version, call.stored);
          }
          draft.writing = writes.unanswered;
        }),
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
    if (version == null || (_writesOf(key).known ?? -1) > version) {
      return _keepsTheirs(key);
    }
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
    if (version == null || (writes.known ?? -1) > version) {
      return _keepsTheirs(key);
    }
    if (writes.typed || writes.pause != null || writes.writing > 0) return;
    writes.went = version;
    if (holds(key).holds) _take(key, BoxDraft.none);
    _write(key, writes);
  }

  /// A message from the box known by [key] the last start left goes on, by
  /// the [draft] it first went by: that draft is its own words, so the box
  /// holds none of it, unless you typed there since. Nor does it take a write
  /// of it that wasn't answered then, should the server have it
  /// ([_Writes.lost]). It may have emptied the box the first time
  /// ([_Writes.maybeEmptied]).
  void goesOn(Object? key, DraftAsSent draft) {
    final DraftAsSent(:version, :writing) = draft;
    final writes = _writesOf(key)..maybeEmptied = true;
    if (writing != null) writes.loses(writing);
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
  /// write before it went or failed; when that write fails, or a picture of
  /// it doesn't get there, the change
  /// doesn't go, and fails with it, and the box keeps what you wrote. One
  /// that [stages] took what the box held with it, so the draft the server
  /// holds until it goes is its own words, which the box doesn't take back;
  /// [again], as its answer was lost, it empties only the server's draft:
  /// what the box holds by then came since, so it stays, and is written
  /// again ([_keepsBox]).
  Future<ChatDraft> change(
    ChatId chat,
    Future<ChatDraft> Function() go, {
    Future<BoxTaken> Function()? first,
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
    return writes.write(call, () async {
      final ChatDraft stored;
      final back = _back;
      Object? cut;
      try {
        if (first != null) {
          try {
            final held = (await first()).box;
            call.stored = (await _firstKeeps(writes, chat, held)).version;
            writes.written = call.stored;
          } catch (error) {
            // What you wrote stays yours, written again at your next
            // keystroke, the next draft the chat's stream brings, or as the
            // server is back.
            writes.holdsOn();
            cut = error;
            rethrow;
          }
        }
        final had = writes.known ?? -1;
        try {
          stored = await _empties(writes, go);
        } catch (_) {
          if (stages) writes.written = math.max(writes.written ?? -1, had);
          _settle(key, writes, turn, null);
          rethrow;
        }
        call.stored = stored.version;
        writes.written = math.max(writes.written ?? -1, stored.version);
        if (stages && again) {
          _settle(key, writes, turn, null);
          _keepsBox(key, writes, stored);
        } else {
          _settle(key, writes, turn, stored);
        }
      } finally {
        writes.ended(call);
        if (cut case final cut? when _ref.mounted) {
          _wasCut(key, writes, cut, back);
        }
      }
      // Once it's counted out: this device lets go of nothing while anything
      // is on its way.
      if (!writes.typed && writes.writing == 0) {
        _reached(key, writes);
        _outlasts(key);
      }
      return stored;
    });
  }

  /// Writes [held], what the box of [writes] holds, as [chat]'s, for a change of
  /// what's staged that goes after it.
  Future<ChatDraft> _firstKeeps(
    _Writes writes,
    ChatId chat,
    BoxDraft held,
  ) async {
    final backend = _ref.read(backendProvider);
    final counts = _counts;
    final count = counts.next();
    final wrote = (count: count, reads: draftDigest(held));
    if (counts.keeping case final keeping?) await keeping;
    try {
      final stored = await CallConnections.goesAgain(
        () => _keeps(
          backend,
          chat,
          held,
          typed: (ago: null, over: null, write: counts.write(count)),
        ),
      );
      writes.answered(count);
      return stored;
    } catch (error) {
      if (error is! Refused) writes.loses(wrote, error);
      rethrow;
    }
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
  /// or cleared on another device by when each was typed: the last wins, as
  /// when two devices write at once (chat.md, *Your draft follows you*). The
  /// server says which that is, as it's written there now ([_serverSays]).
  /// Why its words didn't go stands with them ([ComposerNotSent.heard]).
  void heardIn(Object? key, ChatDraft draft) {
    _hears(key, draft);
    _ref.read(composerNotSentProvider.notifier).heard(key);
  }

  /// How many times the server was back ([isBack]).
  var _back = 0;

  /// The server is heard again after a gap: each box whose write was cut is
  /// saved again ([_savesCut]), but for one whose write hasn't ended yet, which
  /// goes once it does ([_wasCut]).
  void isBack() {
    _back++;
    for (final MapEntry(:key, value: writes) in [..._composers.entries]) {
      writes.toldSince = false;
      _savesCut(key);
    }
  }

  /// A write of the box known by [key], [writes]', has ended with [error], begun
  /// as the server had been [back] so many times. Cut, the box is saved again:
  /// now, where the server is there, since it was back meanwhile, or its
  /// connection alone was left or broke, the latter once; else as it's back
  /// ([isBack]).
  void _wasCut(Object? key, _Writes writes, Object error, int back) {
    if (!isUnreached(error)) return;
    writes.cut = true;
    if (_ref.read(backendProvider).reach.value.lost) return;
    final there =
        back != _back ||
        error is CallCut && (error.cause == null || !writes.wentAgain);
    if (!there) return;
    writes.wentAgain = true;
    _savesCut(key);
  }

  /// The box known by [key] is saved again, where a write of it was cut and
  /// nothing of it is on its way or waits to go, whatever box it is. What the
  /// server holds that's newer stands, as the server says. To one from before it
  /// could ([_serverSays]) nothing goes until the box is told what it holds,
  /// which it may have been since the server was back.
  void _savesCut(Object? key) {
    final writes = _composers[key];
    if (writes == null ||
        !writes.cut ||
        !writes.typed ||
        writes.pause != null ||
        writes.writing > 0) {
      return;
    }
    if (!_serverSays(writes)) {
      if (writes.missed case final missed? when writes.toldSince) {
        writes.missed = null;
        _hears(key, missed, known: writes.knew ?? -1);
        _ref.read(composerNotSentProvider.notifier).heard(key);
        return;
      }
      if (!_goesUntold(key)) return;
    }
    _writesUnwritten(key);
  }

  /// Whether what's unwritten in the box known by [key] goes with the box told
  /// nothing ([KeptBox.goesUntold]): only to a server that can say what was typed
  /// last, since another device may have written there meanwhile (A638).
  bool _goesUntold(Object? key) =>
      key is KeptBox &&
      key.goesUntold &&
      (_ref.read(serverKeepsUpProvider) ?? false);

  void _hears(Object? key, ChatDraft draft, {int? known}) {
    final writes = _writesOf(key);
    if (_waitsForBuild(writes)) {
      writes.misses(draft);
      return;
    }
    known ??= writes.known;
    final had = writes.content ?? BoxDraft.none;
    writes._knows(draft.version);
    _putsUpAgain(key);
    writes.hears(draft, _counts.of(draft.write));
    final late = switch (draft.write) {
      null => writes.lostReads(draft.box),
      final write => switch ((_counts.of(write), writes.lost)) {
        (final ours?, final lost?) => ours <= lost.count,
        _ => false,
      },
    };
    if ((late || writes.emptiedLate(draft.box)) &&
        _cameLate(key, writes, draft)) {
      return;
    }
    if (!_serverSays(writes) && _isLater(draft, than: writes, known: known)) {
      writes.typed = false;
      _letGo(key);
    } else if (_writesUnwritten(key)) {
      return;
    }
    // What you typed is written over it, unless it goes as a message first. One
    // this device wrote before says that the server is heard, for what it wrote
    // since on a connection left behind ([_savesCut]).
    if (writes.writing > 0 || writes.typed) {
      writes.misses(draft, known: known);
      return;
    }
    if (draft.version <= (writes.written ?? -1)) return;
    writes.missed = null;
    writes.takes(draft);
    if (draft.box != had) {
      _take(key, draft.box, at: draft.at);
    } else if (draft.box.holds) {
      // The same words, which another device wrote again: they stand as they
      // are, its box told, as an issue's moved to its other side is.
      if (key case final KeptBox box) box.took(_ref);
    }
  }

  /// What went from the box known by [key] on a connection that took it along
  /// reached the server after all, and left [stored] there, as the stream
  /// says: what the box holds by now is written over it, another
  /// device's words it took meanwhile too. Whether that's what the server
  /// holds: it does nothing where something newer is there.
  bool _cameLate(Object? key, _Writes writes, ChatDraft stored) {
    if (!_ref.mounted ||
        stored.version <= (writes.written ?? -1) ||
        stored.version < (writes.known ?? -1)) {
      return false;
    }
    writes.written = writes.shown = stored.version;
    if (_counts.of(stored.write) case final ours?) writes.answered(ours);
    writes
      ..content = stored.box
      ..side = null;
    if (writes.pause == null) _write(key, writes);
    return true;
  }

  /// Whether the server tells what this device held unwritten in the box of
  /// [writes] from what another wrote there since, by when each was typed
  /// ([DraftTyped]): one whose build is the app's own or later
  /// ([serverKeepsUpProvider]), but where a message of yours may have emptied the
  /// box itself, which reads as another device's clear. Else this device
  /// tells them apart ([_isLater]).
  bool _serverSays(_Writes writes) =>
      !writes.maybeEmptied && (_ref.read(serverKeepsUpProvider) ?? false);

  /// A restarted app can hear a draft before the server says whether it can
  /// settle the order itself. Keep both versions until it answers.
  bool _waitsForBuild(_Writes writes) =>
      writes.held &&
      !writes.maybeEmptied &&
      _ref.read(serverKeepsUpProvider) == null;

  void _heardBuild() {
    for (final MapEntry(:key, value: writes) in [..._composers.entries]) {
      if (writes.missed case final missed? when writes.held) {
        writes.missed = null;
        heardIn(key, missed);
      } else if (_goesUntold(key)) {
        _writesUnwritten(key);
      } else {
        _savesCut(key);
      }
    }
  }

  /// Whether [draft] was written on another device, never this one, after you
  /// typed what [than] holds unwritten here, past the last the server [known]
  /// told, by this device's clock against the server's: one that holds nothing
  /// replaces nothing, as nothing says it's a clear of yours.
  bool _isLater(ChatDraft draft, {required _Writes than, int? known}) =>
      than.typed &&
      than.pause == null &&
      than.writing == 0 &&
      draft.box.holds &&
      _counts.of(draft.write) == null &&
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
        for (final place in _ref.read(keptSendsProvider).whysAt)
          if (keyAt(place) case final PlaceBox box) box,
      }) {
        if (!named.contains(box)) {
          hear(box, ChatDraft(text: '', version: version));
        }
      }
      for (final box in [..._composers.keys.whereType<KeptBox>()]) {
        if (_goesUntold(box)) _writesUnwritten(box);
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
          images: switch (key) {
            final KeptBox box => box.lays(_ref, draft, pictures),
            _ => pictures ?? picturesOf(draft),
          },
        );
    _ref.read(composerDraftsProvider.notifier).take(key, field);
    if (field == before && draft.chips.isNotEmpty) {
      _ref.read(boxPicksComeProvider.notifier).came(key);
    }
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

  /// What the box known by [from] holds goes into the one known by [box],
  /// which holds nothing: its words, its pictures, up already or not, its chips
  /// and its title, on every device (A704), and the lines its suggestion was put
  /// in on ([suggestedOn]). What else each keeps beside its words stays its own.
  void movesInto(Object box, {required Object from}) {
    final beside = _ref.read(boxBesideProvider.notifier);
    beside
      ..put(box, suggestedOn, beside.of(from, suggestedOn))
      ..put(from, suggestedOn, null);
    final held = holds(from);
    final pictures = _formOf(from).images;
    bringsBack(
      box,
      BoxDraft(
        text: held.text,
        images: held.images,
        chips: held.chips,
        title: held.title,
        extra: beside.extraOf(box),
      ),
      pictures: pictures,
    );
    typed(box);
    // Those not up yet too, which a draft from elsewhere would leave waiting.
    _ref
        .read(composerImagesProvider.notifier)
        .take(from, _ref.read(composerDraftsProvider)[from] ?? '');
    _take(from, BoxDraft(extra: beside.extraOf(from)));
    typed(from);
  }

  /// The box known by [key] takes what the last start [left] typed in it that
  /// the server didn't have, to be written as it's next told of.
  void _takeLeft(Object? key, KeptBoxDraft left) {
    final writes = _writesOf(key)..here = left.place;
    if (left.over case final over?) writes._knows(over);
    // You typed there since.
    if (writes.pause != null || writes.writing > 0) return;
    writes
      ..holdsOn()
      ..typedAt = left.at
      ..over = left.over
      ..shown = _Writes.newest(writes.shown, left.over)
      ..went = left.went;
    _take(key, left.draft, pictures: left.pictures, at: left.at);
    if (key case final KeptBox box) box.tookKept(_ref, left.side);
  }

  /// The box where [left] stands takes it, as another file of this device's kept it
  /// through a restart: as what the last start left typed there ([takesLeft]), but
  /// where that's as late.
  void takesBack(KeptBoxDraft left) {
    final key = keyAt(left.place);
    if (_composers[key]?.typedAt case final at? when !left.at.isAfter(at)) {
      return;
    }
    _takeLeft(key, left);
  }

  /// Each box takes what the last start left in it through [pairing], this
  /// app's ([boxDraftsProvider]).
  void takesLeft(String pairing) {
    final kept = _ref.read(keptSendsProvider);
    // A send's own words are never its box's again, the server telling them
    // before the send goes on (A517). A new chat's row says them meanwhile.
    for (final (place, draft) in kept.draftsLeft(pairing)) {
      if (place.kind == DraftPlaceKind.newChat) continue;
      goesOn(keyAt(place), draft);
    }
    for (final left in kept.boxesLeft(pairing)) {
      final key = keyAt(left.place);
      _takeLeft(key, left);
      _ref.read(composerNotSentProvider.notifier).heard(key);
    }
    _ref.read(boxesToldProvider.notifier).left();
  }

  /// What the box at [place] is known by, as [placeOf] says where it stands.
  Object? keyAt(DraftPlace place) => switch (place) {
    DraftPlace(kind: DraftPlaceKind.chat, key: '') => keyOf(ChatId(place.id)),
    _ => IssueReplyBox.at(place) ?? NoteBox.at(place) ?? PlaceBox(place),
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
    final box = key is KeptBox ? key : null;
    if (!(box?.keepsHere(_ref) ?? true)) return _letGo(key);
    final sends = box?.sendsPictures ?? false;
    _ref
        .read(keptSendsProvider)
        .keepBox(
          KeptBoxDraft(
            place: place,
            at: writes.typedAt ?? _ref.read(clockProvider).now(),
            over: writes.over,
            went: writes.went,
            draft: holds(key),
            pictures: [
              for (final (:image, :at) in _formOf(key).images)
                // Its own send keeps its bytes, but of one that never goes.
                sends && image.refused == null
                    ? (image: image.named, at: at)
                    : (image: image, at: at),
            ],
            side: box?.keptSide(_ref),
          ),
        );
    // Kept by another place before its chat started.
    if (writes.here case final was? when was != place) _letGo(key);
    writes
      ..here = place
      ..early = false;
  }

  /// The server has what the box known by [key] holds: this device keeps
  /// none of it, but while a picture of it isn't there.
  void _reached(Object? key, _Writes writes) =>
      _awaitsPicture(key) ? _keepsHere(key, writes) : _letGo(key);

  /// Whether the box known by [key] holds a picture the server doesn't, which
  /// no send of its own keeps.
  bool _awaitsPicture(Object? key) {
    final sends = key is KeptBox && key.sendsPictures;
    return _waitingIn(key).any(
      (picture) =>
          picture.image.id == null && (!sends || picture.image.refused != null),
    );
  }

  /// This device keeps nothing of the box known by [key]: the server has it,
  /// or it went.
  void _letGo(Object? key) {
    final writes = _composers[key];
    final here = writes?.here;
    if (writes == null || here == null) return;
    writes
      ..here = null
      ..early = false;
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

  /// This device keeps what the box known by [key] holds from now on, where the
  /// server doesn't have it, with no wait for its pause: Ruddr may end within
  /// it, as by a crash. As you type there, or it goes, that's let go of at once,
  /// for older words never to come back in the place of what you did since; but
  /// where this device kept the box before, it goes on as it did.
  void keepsNow(Object? key) {
    if (_composers[key] case final writes? when writes.typed) {
      final early = writes.early || writes.here == null;
      _keepsHere(key, writes);
      writes.early = early && writes.here != null;
    }
  }

  /// What you typed in the box known by [key] that the server doesn't have
  /// goes now, its pause cut short.
  void writesNow(Object? key) {
    final writes = _composers[key];
    if (writes?.pause case final pause?) {
      pause.cancel();
      _write(key, writes!);
    } else {
      _writesUnwritten(key);
    }
  }

  /// What the box known by [key] holds goes in a while, changed by more than
  /// what you type, as a picture's place.
  void goesSoon(Object? key) => _writesSoon(key, _writesOf(key));

  /// Whether the box known by [key] holds what you typed that no write on its
  /// way holds.
  bool unwritten(Object? key) => switch (_composers[key]) {
    final writes? => writes.typed || writes.pause != null,
    null => false,
  };

  /// Once what's on its way from the box known by [key] has gone, whether it
  /// got there or not; null with nothing on its way.
  Future<void>? going(Object? key) => switch (_composers[key]) {
    final writes? when writes.writing > 0 => writes.writesGone,
    _ => null,
  };

  /// [box] stands where it says now, as a new note's does once you move it to
  /// another project, and so does what this device keeps of it.
  void stands(KeptBox box) {
    final writes = _composers.remove(box);
    if (writes == null) return;
    _composers[box] = writes;
    if (writes.here != null) _keepsHere(box, writes);
  }

  /// The box known by [key] holds [draft], what the server has, whatever you
  /// typed there, as by Undo of a note you emptied.
  void restores(Object? key, ChatDraft draft) {
    final writes = _writesOf(key);
    writes.pause?.cancel();
    writes
      ..pause = null
      ..typed = false
      ..held = false
      ..written = math.max(writes.written ?? -1, draft.version)
      ..takes(draft);
    _letGo(key);
    _take(key, draft.box, at: draft.at);
  }

  /// What the box known by [from] holds goes to the one known by [into], the
  /// same box by the name it goes by now (A724), over what that holds, each
  /// picture where it stood in its words ([putsBack]), and why they didn't go, as
  /// words that came back say ([composerNotSentProvider]). Another device of yours
  /// may have moved the words there already: then only the pictures they lack
  /// go, each to its place in them.
  void moves(Object? from, Object? into) {
    final begun = holds(from);
    final (:text, :images) = _formOf(from);
    if (text.isEmpty && images.isEmpty) return;
    final there = _formOf(into);
    final lacks = [
      for (final picture in images)
        if (picture.image.id == null ||
            !there.images.any((each) => each.image.id == picture.image.id))
          picture,
    ];
    final moved = text.isEmpty
        ? lacks.isEmpty
        : there.text == text || there.text.startsWith('$text\n\n');
    if (!moved) {
      putsBack(into, begun, images);
    } else if (lacks.isNotEmpty) {
      final end = there.text.length + 1;
      _take(
        into,
        holds(into),
        pictures: [...there.images, ...lacks]
          ..sort((a, b) => (a.at ?? end).compareTo(b.at ?? end)),
      );
    }
    final notSent = _ref.read(composerNotSentProvider.notifier);
    if (_ref.read(composerNotSentProvider)[from] case final why?) {
      notSent.say(into, why);
    }
    if (!moved || lacks.isNotEmpty) typed(into);
    final drafts = _ref.read(composerDraftsProvider.notifier);
    _ref.read(composerImagesProvider.notifier).take(from, drafts.wordsIn(from));
    drafts.take(from, '');
    typed(from);
    notSent.sent(from);
  }

  /// [box] comes back into the one known by [key], ahead of what that holds,
  /// as one whose stage didn't go does, with its [pictures], each where it
  /// stood in its words.
  void putsBack(Object? key, BoxDraft box, List<KeptPicture>? pictures) {
    final drafts = _ref.read(composerDraftsProvider.notifier);
    final since = drafts.wordsIn(key);
    _ref.read(mentionMarksProvider).picked(box.chips);
    final beside = _ref.read(boxBesideProvider.notifier);
    if (box.extra != null && beside.extraOf(key) == null) {
      beside.take(key, box.extra);
    }
    final field = _ref
        .read(composerImagesProvider.notifier)
        .putBack(key, box.text, pictures ?? picturesOf(box));
    drafts.write(key, since.isEmpty ? field : '$field\n\n$since');
  }

  /// What the box known by [key] stood in went, as a note that was deleted: it
  /// holds nothing, and nothing of it is kept or goes.
  void forgets(Object? key) {
    if (_composers[key] case final writes?) {
      writes.pause?.cancel();
      writes.slow?.cancel();
      writes.forgotten = true;
      _letGo(key);
      _composers.remove(key);
      _turns.drop(key);
    }
    _ref.read(composerDraftsProvider.notifier).take(key, '');
    _ref.read(composerImagesProvider.notifier).take(key, '');
    _ref.read(boxBesideProvider.notifier).take(key, null);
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
    String? side,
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
    writes.takes(newest);
    // What it wrote, it holds; a picture still on its way up aside.
    if (identical(newest, stored) && _reads(newest.box, wrote)) {
      writes.side = side;
      return;
    }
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
  /// it; or a call whose connection took it along, which can still land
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
  /// its chat before it. After a message of yours, it takes the place only of
  /// what the box held as that went ([_Writes.went]). A new chat's waits for its
  /// agent to start.
  void _write(Object? key, _Writes writes) {
    writes.pause = null;
    final keep = _keeperOf(key);
    if (keep == null) {
      // A new chat's, as its stream first answers.
      if (writes.went != null) writes.holdsOn();
      return;
    }
    _ref.read(composerNotSentProvider.notifier).wrote(key);
    if (_waitsForBuild(writes)) {
      _keepsHere(key, writes);
      return;
    }
    final went = writes.went;
    final held = holds(key).kept;
    final side = key is KeptBox ? key.keptSide(_ref) : null;
    final clock = _ref.read(clockProvider);
    final typedAt = writes.typedAt;
    final at = went == null && writes.held && _serverSays(writes)
        ? typedAt
        : null;
    final over = went ?? writes.over;
    // What the server has already, or a box no one wrote in, which it knows
    // nothing of; but where another device wrote there since, which the
    // server tells apart, or where a write of this one's can still land over it.
    if (writes.writing == 0 &&
        writes.lost == null &&
        (at == null && went == null || (writes.known ?? -1) <= (over ?? -1)) &&
        (held == writes.content &&
                (!held.holds || side == null || side == writes.side) ||
            (held == BoxDraft.none && writes.known == null))) {
      writes
        ..typed = false
        ..went = null;
      return _reached(key, writes);
    }
    writes.typed = writes.held = writes.cut = false;
    // As you made it, whenever its turn comes.
    final counts = _counts;
    final count = counts.next();
    final wrote = (count: count, reads: draftDigest(held));
    final call = _Call(wrote);
    final turn = _turns.begin(key);
    // While the server can't be reached, or is slow to answer, this device
    // keeps it.
    final reach = _ref.read(backendProvider).reach;
    if (reach.value.lost) _keepsHere(key, writes);
    writes.slow?.cancel();
    final slow = writes.slow = Timer(keptAfter, () => _keepsHere(key, writes));
    unawaited(
      writes.write(call, () async {
        final back = _back;
        try {
          if (counts.keeping case final keeping?) await keeping;
          // Ruddr closed as it waited its turn: this device keeps it.
          if (!_ref.mounted) return;
          final write = counts.write(count);
          final typed = switch ((went, at)) {
            // Over that draft alone, whenever others were typed.
            (_?, _) => (ago: null, over: over, write: write),
            // As its turn comes, which a stage of yours may go before.
            (null, final at?) => (
              ago: clock.now().difference(at),
              over: _Writes.newest(over, writes.written),
              write: write,
            ),
            (null, null) => (ago: null, over: null, write: write),
          };
          final stored = await CallConnections.goesAgain(
            () => keep(held, typed),
          );
          if (writes.forgotten || !_ref.mounted) return;
          writes.answered(count);
          final theirs =
              (at != null || went != null) && !_reads(stored.box, held);
          // Unless a later one got there before it, of this device's or of
          // another. A server from before counts tells no write.
          final landed = switch (stored.write) {
            null => _reads(stored.box, held),
            final stands => stands == write,
          };
          if (landed) call.stored = writes.shown = stored.version;
          if (landed || !writes.sends) {
            writes.written = math.max(writes.written ?? -1, stored.version);
          } else {
            // Not the message's own words, which wait for this answer: the box
            // takes it once they went ([_keepsTheirs]).
            writes.misses(stored);
          }
          writes
            ..went = null
            ..maybeEmptied = false;
          if (theirs && writes.typedAt == typedAt) {
            // Theirs is typed last: a picture of yours that got there since
            // isn't your typing.
            writes.pause?.cancel();
            writes.pause = null;
            writes.typed = false;
          }
          _settle(key, writes, turn, stored, wrote: held, side: side);
          slow.cancel();
          if (!writes.typed) _reached(key, writes);
        } catch (error, stack) {
          // Nor does its answer reach what Ruddr closed on: a note's reads what
          // this device had.
          if (!_ref.mounted) return;
          if (error is! Refused) writes.loses(wrote, error);
          if (writes.forgotten) return;
          // What you wrote stays yours, for no draft to take its place
          // until it is written again: at your next keystroke, or once the
          // server is back, but one typed after it on another device.
          writes.holdsOn();
          slow.cancel();
          _keepsHere(key, writes);
          _failed(error, stack, 'while saving a draft');
          writes.ended(call);
          _wasCut(key, writes, error, back);
        } finally {
          writes.ended(call);
        }
      }),
    );
  }

  _Writes _writesOf(Object? key) => _composers.putIfAbsent(
    key,
    () => _Writes(() => _ref.read(clockProvider).now()),
  );

  /// What keeps what the composer known by [key] holds on the server: its
  /// chat's draft, or a [KeptBox]'s own; none for a new chat's while its
  /// first message starts its agent, whose chat keeps it from then on.
  KeepsDraft? _keeperOf(Object? key) {
    if (_chatOf(key) case final chat?) {
      final backend = _ref.read(backendProvider);
      return (draft, typed) => _keeps(backend, chat, draft, typed: typed);
    }
    if (startsFrom(_ref.read, key)) return null;
    return switch (key) {
      final KeptBox box => box.keeper(_ref),
      _ => null,
    };
  }

  /// [draft] as [chat]'s own, [typed] before now where this device held it.
  static Future<ChatDraft> _keeps(
    Backend backend,
    ChatId chat,
    BoxDraft draft, {
    DraftTyped? typed,
  }) => backend.setDraft(
    chat,
    draft.text,
    images: draft.images,
    chips: draft.chips,
    // Empty for none, which takes away what stood there.
    extra: draft.extra ?? '',
    typed: typed,
  );

  /// The chat whose composer is known by [key]: a chat's own id, or the key
  /// its new chat had once its agent started; none for a new chat.
  ChatId? _chatOf(Object? key) => switch (key) {
    final ChatId chat => chat,
    _ => _ref.read(chatKeysProvider.notifier).chatOf(key),
  };

  /// What [chat]'s composer is known by: the chat's id, or the key its new
  /// chat had, once its agent started.
  Object? keyOf(ChatId chat) => _ref.read(chatKeysProvider)[chat] ?? chat;

  void _dispose() {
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
  ref.listen(serverKeepsUpProvider, (before, now) {
    if (before != null || now == null) return;
    // Once all that goes by the build has it ([sendsAgainProvider]), which may
    // be told of it after this.
    scheduleMicrotask(() {
      if (ref.mounted) ref.read(draftSyncProvider)._heardBuild();
    });
  });
  if (ref.watch(pairingNameProvider) case final pairing?) {
    // A provider changes no other while it's built.
    scheduleMicrotask(() {
      if (ref.mounted) ref.read(draftSyncProvider).takesLeft(pairing);
    });
  }
  final backend = ref.watch(backendProvider);
  final gaps = backend.reach.gaps;
  void isBack() => ref.read(draftSyncProvider).isBack();
  gaps.addListener(isBack);
  ref.onDispose(() => gaps.removeListener(isBack));
  final told = backend.watchDrafts().listen(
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
/// its own words ([DraftSync.wentLate]'s rule). An issue's is named alike,
/// though its own calls empty it.
class BoxSends {
  BoxSends._(this._sync, this._key, this._draft, this._again, this._first);

  final DraftSync _sync;
  final Object? _key;

  /// Its box's draft as it first went.
  DraftAsSent get draft => _draft;
  final DraftAsSent _draft;

  /// Whether it went before.
  bool _again;

  /// What the server has before it; null for none.
  final Future<void>? _first;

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
      PlaceBox(:final place) ||
      IssueReplyBox(:final place) when !again => place,
      _ => null,
    };
    final made = await _sync.sendFrom(
      _key,
      // Once what this device wrote of the box before has gone.
      () async {
        if (_first case final first?) await first;
        return go(box?.taking(_draft.version ?? 0));
      },
      sendId: sendId,
    );
    _sync.went(_key);
    if (_sync._ref.mounted) {
      again
          ? unawaited(_sync._wentLateFromBox(_key, _draft))
          : _sync._keepsTheirs(_key);
    }
    return made;
  }
}

/// A box's draft that a message of yours was made from as you sent it, by the
/// number the server gave it (A515): what the message's words were written in.
class DraftAsSent {
  DraftAsSent(this.version, {this.writing});

  /// As [send], which this device kept, first went.
  DraftAsSent.kept(KeptSend send) : this(send.draft, writing: send.writing);

  /// Its number; null with none told.
  int? version;

  /// The last write of it not answered by then: the server may have it, or one
  /// before it, by a number this device doesn't know. Null with none.
  BoxWrite? writing;
}

/// What this device wrote and typed in one composer, and what it sends to
/// its chat.
class _Writes {
  _Writes(this._now);

  final DateTime Function() _now;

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
  int get writing => _writes.length;

  /// Whether it holds what you typed that the server doesn't: typed since
  /// its last write went out, or in that write, which failed.
  var typed = false;

  /// What the server has of it, as it last answered or told, where nothing
  /// went from it since.
  BoxDraft? content;

  /// The side of a box of two its words went to the server on, as this device
  /// last wrote them there ([KeptBox.keptSide]): the same words on the other
  /// side are yet to go. Null where the server told them.
  String? side;

  /// Which of its drafts a message of yours took, until the server has let go
  /// of it ([DraftSync._wentLateFrom]) or of an older write that can still land
  /// ([DraftSync._outlasts]): what the box writes till then takes the place of
  /// that draft alone, by its number, tried again or after a restart too. Null
  /// for none, and once you type there or send from it.
  int? went;

  /// When you last typed in it, or what it held went.
  DateTime? typedAt;

  /// Which of its drafts what it holds stands over, by its number: the
  /// newest this device knew as you typed it, or the one it took, and its own
  /// last write. One past it was written since, on another device or by a
  /// call of this one's whose answer was lost.
  int? get over => newest(_over, _written);
  int? _over;
  set over(int? version) => _over = version;

  /// The draft whose words it last took, or wrote, by its number: never one it was told
  /// as you typed and [misses], which [over] can be. Null for none.
  int? shown;

  /// The later of two drafts, by their numbers, null for none.
  static int? newest(int? one, int? other) => switch ((one, other)) {
    (final one?, final other?) => math.max(one, other),
    _ => one ?? other,
  };

  /// Whether it has held what you typed with the server away, since a write
  /// failed, or across a restart. Another device may have typed meanwhile.
  var held = false;

  /// Whether its last write was cut, or never got there, to go again once the
  /// server is there ([DraftSync._savesCut]).
  var cut = false;

  /// Whether one whose connection broke with the server there went again at
  /// once, with none answered since.
  var wentAgain = false;

  /// Whether what the box stood in went ([DraftSync.forgets]).
  var forgotten = false;

  /// Whether a message or a stage of yours may have emptied the box on the
  /// server, its answer lost, as this device wrote nothing there since
  /// ([DraftSync._empties]).
  var maybeEmptied = false;

  /// You typed in it, or sent what it held, at [now].
  void acted(DateTime now, {bool held = false}) {
    typedAt = now;
    over = known;
    went = null;
    this.held = held;
  }

  /// What it held went in a message at [now]: the draft that was made from is
  /// that message's ([over]).
  void sent(DateTime now) {
    typedAt = now;
    went = null;
    held = false;
    if (over case final over?) written = over;
  }

  /// It holds what you typed, for a write that goes once the server is
  /// heard again.
  void holdsOn() => typed = held = true;

  /// It holds what [draft] does.
  void takes(ChatDraft draft) {
    content = draft.box;
    side = null;
    over = shown = draft.version;
    went = null;
    if (!content!.holds) maybeEmptied = false;
  }

  /// The place this device keeps it by, as the server doesn't have it
  /// ([DraftSync._keepsHere]); null while it keeps none.
  DraftPlace? here;

  /// Whether this device keeps it ahead of the pause after what you typed, as it
  /// stood then ([DraftSync.keepsNow]).
  var early = false;

  /// The wait for its last write's answer, past which this device keeps it.
  Timer? slow;

  /// The pause after what you typed, at whose end it is written.
  Timer? pause;

  /// The newest draft it was told while it waited for the server's build, or
  /// for a write or change to answer, or held what you typed.
  ChatDraft? missed;

  /// The newest it knew of ahead of the first it [misses].
  int? knew;

  /// Whether it was told since the server was last back ([DraftSync.isBack]).
  var toldSince = true;

  void misses(ChatDraft draft, {int? known}) {
    toldSince = true;
    if (missed == null) knew = known;
    if (draft.version > (missed?.version ?? -1)) missed = draft;
  }

  /// Its writes, its changes among them, and its sends, on their way or
  /// waiting to go: the next write waits for them all, and the next send for
  /// the writes.
  final _writes = <_Call>[], _sends = <_Call>[];

  /// What a connection took along ([CallCut]), a write of its draft, or null for
  /// a change or a send, for as long as a call may take: until then the server
  /// can have one yet, a server that doesn't tell which of two writes is the
  /// later too, whatever was answered since.
  Iterable<BoxWrite?> get _late {
    final now = _now();
    _cut.removeWhere(
      (cut) => now.difference(cut.at) > CallConnections.callWithin,
    );
    return _cut.map((cut) => cut.wrote);
  }

  final _cut = <({BoxWrite? wrote, DateTime at})>[];

  /// A call that carried [wrote], or none, ended with [error].
  void _endedWith(Object? error, BoxWrite? wrote) {
    if (error is CallCut) _cut.add((wrote: wrote, at: _now()));
  }

  /// The last of its writes whose answer was lost, by this device's count: the
  /// server may have it, or one before it, or have it yet to come. One of the
  /// last start's too, as a message from the box that it left went
  /// ([DraftAsSent.writing]). Null with none, as once a later one was answered:
  /// from then on the server takes none of those.
  BoxWrite? get lost => _last(_lost);
  final _lost = <BoxWrite>[];
  int? _answered;

  static BoxWrite? _last(Iterable<BoxWrite> writes) => writes.fold(
    null,
    (last, each) => each.count > (last?.count ?? -1) ? each : last,
  );

  /// The answer of [write] was lost, its call ended with [error], or by the last
  /// start's end.
  void loses(BoxWrite write, [Object? error]) {
    _endedWith(error, write);
    if (write.count > (_answered ?? -1)) _lost.add(write);
  }

  /// Whether [box], told by a server that says no draft's write, reads as one
  /// whose answer was lost, or that can still land.
  bool lostReads(BoxDraft box) {
    final lost = [..._lost, ..._late.nonNulls];
    if (lost.isEmpty) return false;
    final reads = draftDigest(box);
    return lost.any((write) => write.reads == reads);
  }

  /// The server took the write counted [count], or told that it stands.
  void answered(int count) {
    wentAgain = false;
    _answered = newest(_answered, count);
    _lost.removeWhere((lost) => lost.count <= count);
  }

  /// The last of its writes the server hasn't answered, one on its way too;
  /// null with none.
  BoxWrite? get unanswered => _last([
    ..._lost,
    for (final call in _writes)
      if (call.goes) ?call.wrote,
  ]);

  /// The server told of [draft], of this device's writes the one it counted
  /// [ours], or none: one on its way, whose answer is yet to come, has it.
  void hears(ChatDraft draft, int? ours) {
    for (final call in _writes) {
      if (call case _Call(goes: true, :final wrote?)
          when ours == wrote.count ||
              draft.write == null && wrote.reads == draftDigest(draft.box)) {
        call.stored = draft.version;
        written = newest(written, draft.version);
      }
    }
  }

  /// Whether a message from it is on its way, or waits for its writes.
  bool get sends => _sends.isNotEmpty;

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
        .then<void>((_) {}, onError: (Object error) => _endedWith(error, null))
        .whenComplete(() => ended(call));
    return done;
  }

  /// [call] has gone, whether it went through or not: nothing waits for it.
  void ended(_Call call) {
    for (final among in [_writes, _sends]) {
      among.remove(call);
    }
    if (!call._gone.isCompleted) call._gone.complete();
  }

  /// Once its writes on their way now have gone.
  Future<void> get writesGone =>
      Future.wait([for (final each in _writes) each.gone]);

  /// Whether [box], which the server tells of, is what a send or a change of
  /// what's staged that a connection took along leaves there: nothing.
  bool emptiedLate(BoxDraft box) => !box.holds && _late.contains(null);
}

/// One call of a box's to the server: a write of its draft, a change of
/// what's staged from it, or a send.
class _Call {
  _Call([this.wrote]);

  /// A draft's write; null for a change or a send.
  final BoxWrite? wrote;

  /// The number the server gave the draft it left there; null while it's yet
  /// to tell, or where another device's stands.
  int? stored;

  /// Whether it went to the server, what it waited for gone.
  var goes = false;

  /// Once nothing waits for it any more, as it ended.
  Future<void> get gone => _gone.future;
  final _gone = Completer<void>();
}
