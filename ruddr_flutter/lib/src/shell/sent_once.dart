import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderListenable;

import '../backend/backend.dart';
import '../backend/reach.dart';
import '../model/shortcuts.dart' show MessageChip;
import '../model/thread.dart';
import 'changes_state.dart' show changesProvider, installedBuildNumberProvider;
import 'draft_sync.dart' show newSendId;
import 'time.dart';

// The one way a send of yours goes to the server (A338; startup.md, *A
// message is on its way until a caught-up server confirms or refuses it*):
// only the server's refusal says it wasn't sent; an answer lost on the way,
// as one past the app's wait, leaves it on its way, since the server may
// have taken it, and the server takes each send's id once (S301, S491).

/// Gives [call] to the server, and answers whether its answer was lost: the
/// server's refusal throws, as [Refused]; anything else that failed it is
/// an answer lost on its way, as the server may have taken it. Every send
/// goes again under its id ([sendOnce]); to a server that may take one
/// twice, a chat's message waits for its copy and asks what became of it
/// (S307).
Future<bool> answerLost(Future<void> Function() call) async =>
    await _lostIn(call) != null;

/// What lost [call]'s answer on its way ([answerLost]), and where; null
/// once the server answered. The server's refusal throws, as [Refused].
Future<({Object error, StackTrace stack})?> _lostIn(
  Future<void> Function() call,
) async {
  try {
    await call();
    return null;
  } on Refused {
    rethrow;
  } catch (error, stack) {
    return (error: error, stack: stack);
  }
}

/// Whether a send whose answer was lost goes again under its id (A338):
/// only to a server that takes each id once (S491), one whose build, as it
/// said last (S282), is the app's own or later, as S491 landed before the
/// app's sender. To an older one, one that said no build, or from a build
/// of the app's with no number, a lost answer reads as one the server
/// didn't take, so that nothing goes to it twice.
final sendsAgainProvider = Provider<bool>((ref) {
  final ours = ref.watch(installedBuildNumberProvider);
  final theirs = ref.watch(
    changesProvider.select((known) => known.serverBuildNumber),
  );
  return ours != null && theirs != null && theirs >= ours;
});

/// Gives [call] to the server until it answers, and answers what it made.
/// An answer lost on its way ([answerLost]) goes again at once; lost again,
/// or while the server can't be reached, it goes again once the server is
/// back, at once where that came while it was on its way: [reach] reached
/// after it was lost, or a stream that dropped heard again
/// ([Reach.heardAgain]), as after a gap too short to be a loss, or a
/// restart the server said it makes. The server's refusal throws, as
/// [Refused]. What it gives must be made once however often it goes, as
/// the server answers a project of a folder it holds (L243); a send's id
/// does that for the rest ([sendUnderId]).
Future<T> sendOnce<T>(Reach reach, Future<T> Function() call) async =>
    (await _sendOnce(reach, call, Completer<void>().future))!.made;

/// [sendOnce], until [ended] comes, as where the send went already holds
/// what it made: then it stops at once, a call still on its way included,
/// whose answer no one waits for, and answers nothing. With [again], an
/// answer lost goes again only while it says so, and else throws what lost
/// it. A server's [Unconfirmed] goes again at once while [again] says so,
/// as its answer says whether anything went; one again, or one that can't
/// go again, is the refusal it carries. With a [turn], it goes each time
/// only once those before it that wait have gone; and [waits] is told each
/// time it begins to wait, for them or for the server, and as the server
/// is lost while its answer is still to come.
Future<({T made})?> _sendOnce<T>(
  Reach reach,
  Future<T> Function() call,
  Future<void> ended, {
  bool Function()? again,
  SendTurn? turn,
  void Function()? waits,
}) async {
  var ends = false;
  unawaited(ended.then((_) => ends = true));
  // Each time the server is back, counted, and what the next one completes.
  var lost = reach.value.lost;
  var timesBack = 0;
  var next = Completer<void>();
  void back() {
    timesBack++;
    final was = next;
    next = Completer<void>();
    was.complete();
  }

  void heard() {
    if (reach.value.lost) {
      lost = true;
      waits?.call();
    } else if (lost) {
      lost = false;
      back();
    }
  }

  reach.addListener(heard);
  reach.heardAgain.addListener(back);
  try {
    var wentAgain = false;
    var unconfirmed = false;
    if (lost) waits?.call();
    while (!ends) {
      for (var ahead = turn?.ahead; ahead != null; ahead = turn?.ahead) {
        waits?.call();
        await Future.any([ahead, ended]);
        if (ends) return null;
      }
      final from = timesBack;
      late T answer;
      final heard = await Future.any<Object?>([
        _lostIn(() async => answer = await call()),
        ended.then((_) => #ended),
      ]);
      var atOnce = false;
      switch (heard) {
        case #ended:
          return null;
        case (error: Unconfirmed(:final refused), stack: final StackTrace stack)
            when unconfirmed || again == null || !again():
          Error.throwWithStackTrace(refused, stack);
        case (error: Unconfirmed(), stack: _):
          unconfirmed = atOnce = true;
        case (error: final Object error, stack: final StackTrace stack):
          if (again != null && !again()) {
            Error.throwWithStackTrace(error, stack);
          }
        default:
          return (made: answer);
      }
      // Back while it was on its way, and reached now: it goes again at
      // once.
      final cameBack = timesBack > from && !reach.value.lost;
      if (((wentAgain && !atOnce) || reach.value.lost) && !cameBack && !ends) {
        waits?.call();
        await Future.any([next.future, ended]);
      }
      wentAgain = true;
    }
    return null;
  } finally {
    reach.removeListener(heard);
    reach.heardAgain.removeListener(back);
  }
}

/// Gives [call] a send's id of its own, the same each time, until the
/// server answers, and answers what it made ([sendOnce]): the server takes
/// the id once (S491), so a call again is answered with what the first
/// made. An answer lost goes again only while [again] says the server
/// takes ids once ([sendsAgainProvider]), and else throws what lost it.
/// The id is [sendId] when given, one made as you acted, by which what the
/// server tells of the send before it answers is known (A445).
Future<T> sendUnderId<T>(
  Reach reach,
  Future<T> Function(String sendId) call, {
  required bool Function() again,
  String? sendId,
}) async {
  final id = sendId ?? newSendId();
  return (await _sendOnce(
    reach,
    () => call(id),
    Completer<void>().future,
    again: again,
  ))!.made;
}

/// The sends of yours whose answer was lost, each to go again under its own
/// id by your next press alone (A509), for as long as the window stands,
/// whichever sheet or form it went from has gone since.
final unansweredProvider = Provider<Unanswered>((_) => Unanswered._());

class Unanswered {
  Unanswered._();

  /// The id each went under, by what it is.
  final _ids = <Object, String>{};

  /// Gives [call] the id [what] goes under: the one it went under before,
  /// while no answer to it came, else a new one. [what] is where it goes and
  /// all it says, so that one you changed since is another. An answer lets go
  /// of its id, the server's refusal too, as [Refused].
  Future<T> send<T>(Object what, Future<T> Function(String sendId) call) async {
    final sendId = _ids[what] ??= newSendId();
    final T made;
    try {
      made = await call(sendId);
    } on Refused {
      _ids.remove(what);
      rethrow;
    }
    _ids.remove(what);
    return made;
  }
}

/// Gives [call], a message of yours to a chat, to the server until it
/// answers ([sendUnderId]), in its [turn] among those you wrote there
/// (A515; chat.md, *Your message shows as you send it*), telling [waits]
/// each time it waits for them or for the server. Whether the server
/// answered; false once you took it back ([back]), a call still on its way
/// included.
Future<bool> sendInTurn(
  Reach reach,
  Future<void> Function() call, {
  required SendTurn turn,
  required Future<void> back,
  required bool Function() again,
  required void Function() waits,
}) async {
  try {
    return await _sendOnce(
          reach,
          call,
          back,
          again: again,
          turn: turn,
          waits: waits,
        ) !=
        null;
  } finally {
    turn.end();
  }
}

/// Your messages on their way to each chat, in the order you wrote them
/// (A515): one that waits for the server holds those after it, so that
/// they reach the agent in that order; with none waiting, each goes at
/// once.
final sendTurnsProvider = Provider<SendTurns>((_) => SendTurns._());

class SendTurns {
  SendTurns._();

  final _of = <Object, List<SendTurn>>{};

  /// The next turn in [place], as a chat, which [waits] from the start
  /// when what's sent waited for the server already.
  SendTurn take(Object place, {bool waits = false}) {
    final turn = SendTurn._(this, place)..waits = waits;
    (_of[place] ??= []).add(turn);
    return turn;
  }
}

/// One message's turn among those on their way to its chat ([SendTurns]).
class SendTurn {
  SendTurn._(this._turns, this._place);

  final SendTurns _turns;
  final Object _place;
  final _ended = Completer<void>();

  /// Whether it waits for the server, which those after it then wait for.
  var waits = false;

  /// Once the first before it that waits has gone; null with none.
  Future<void>? get ahead {
    for (final each in _turns._of[_place] ?? const <SendTurn>[]) {
      if (identical(each, this)) return null;
      if (each.waits) return each._ended.future;
    }
    return null;
  }

  /// It went, or won't: those after it go on.
  void end() {
    if (_ended.isCompleted) return;
    _ended.complete();
    final left = _turns._of[_place]?..remove(this);
    if (left?.isEmpty ?? false) _turns._of.remove(_place);
  }
}

/// Words of yours on their way to the server from the box they were written
/// in (A338), until the server's entry they made takes their place, where
/// they stand (chat.md, *Your message shows once*): what went, with the id
/// they went with, when, and, a decision's note, what it's pinned to.
@immutable
final class Going {
  const Going({
    required this.sendId,
    required this.at,
    this.words = '',
    this.images = const [],
    this.chips = const [],
    this.pin,
  });

  /// The id they went with, which the server takes once (S491), and which
  /// the entry they made carries.
  final String sendId;

  /// When you sent them.
  final DateTime at;

  /// Your words as they went, the images they carry, each where its token
  /// stands in them, and the chips you picked in them (A175).
  final String words;
  final List<YourImage> images;
  final List<MessageChip> chips;

  /// A decision's note's pin: `q`, an option's id, or a capture's name;
  /// null for any other.
  final String? pin;

  /// Them as a message of yours on its way, [text] as their agent gets
  /// them, which a thread draws as the chat draws one: dimmed, with the
  /// images they carry (chat.md, *Your message shows as you send it*).
  YourMessage message(String text) => YourMessage(
    id: 'going:$sendId',
    at: at,
    text: text,
    sending: Sending(
      behind: false,
      images: images,
      words: words,
      chips: chips,
      sendId: sendId,
    ),
  );
}

/// What words of yours on their way from [box] are known by in the one
/// sender where nothing draws them as they go (A347): an edit of a note
/// that waits, its box open and empty meanwhile, an edit of a GitHub
/// draft, or a GitHub thread's Comment, its box empty; apart from what
/// [box]'s own Send's are.
Object unshownGoing(Object box) => ('unshown going', box);

/// What's on its way from each box, by the key the box keeps its words by
/// ([Goings.send]), in the order it went.
final goingProvider = NotifierProvider<Goings, Map<Object, List<Going>>>(
  Goings.new,
);

/// The words of yours on their way from [box], in the order they went,
/// as its thread draws them ([goingProvider]).
List<Going> goingFrom(WidgetRef ref, Object box) =>
    ref.watch(goingProvider.select((all) => all[box])) ?? const [];

/// What's on its way from each box. It keeps each while the window runs,
/// whichever card, pane or page that sent it has gone since.
class Goings extends Notifier<Map<Object, List<Going>>> {
  @override
  Map<Object, List<Going>> build() => const {};

  /// Sends [words], written in the box [box], with the [images] and the
  /// [chips] they carry, and a decision's note's [pin], through [call],
  /// under a send's id of their own, until the server answers
  /// ([sendUnderId]), and answers what it made. They stand on their way
  /// under [box] until where they went holds the entry they made, which
  /// takes their place there, or until the server refuses them, which
  /// throws, as [Refused], and they leave, as they do with what lost their
  /// answer where they can't go again ([sendsAgainProvider]). [landed] reads that entry there: the one carrying
  /// their id, or, once the server answered it [made], the one with its id,
  /// as a server before S491 carries no send's id. Held there before the
  /// server's answer comes, it's what the send made, and the send ends.
  Future<T> send<T>(
    Object box,
    Future<T> Function(String sendId) call, {
    required ProviderListenable<T?> Function(String sendId, {T? made}) landed,
    String words = '',
    List<YourImage> images = const [],
    List<MessageChip> chips = const [],
    String? pin,
  }) async {
    final going = Going(
      sendId: newSendId(),
      at: ref.read(clockProvider).now(),
      words: words,
      images: images,
      chips: chips,
      pin: pin,
    );
    _put(box, going);
    final held = Completer<T>();
    var heard = _onceHeld(landed(going.sendId), (entry) {
      _take(box, going);
      held.complete(entry);
    });
    final ({T made})? sent;
    try {
      sent = await _sendOnce(
        ref.read(backendProvider).reach,
        () => call(going.sendId),
        held.future,
        again: () => ref.read(sendsAgainProvider),
      );
    } catch (_) {
      // Refused, or lost where it can't go again: what the server took
      // meanwhile, held already, stands.
      if (held.isCompleted) return held.future;
      heard.close();
      _take(box, going);
      rethrow;
    }
    if (sent == null) return held.future;
    final made = sent.made;
    if (!held.isCompleted) {
      heard.close();
      heard = _onceHeld(
        landed(going.sendId, made: made),
        (_) => _take(box, going),
      );
    }
    return made;
  }

  /// Calls [then] once with what [entry] reads, once it holds one, now if
  /// it does.
  ProviderSubscription<T?> _onceHeld<T>(
    ProviderListenable<T?> entry,
    void Function(T entry) then,
  ) {
    var done = false;
    ProviderSubscription<T?>? heard;
    final listening = ref.listen(entry, (_, now) {
      if (now == null || done) return;
      done = true;
      then(now);
      heard?.close();
    }, fireImmediately: true);
    // Held at once, before it could be closed.
    if (done) listening.close();
    return heard = listening;
  }

  void _put(Object box, Going going) => state = {
    ...state,
    box: [...?state[box], going],
  };

  void _take(Object box, Going going) {
    final left = [
      for (final each in state[box] ?? const <Going>[])
        if (each != going) each,
    ];
    state = {
      for (final MapEntry(:key, :value) in state.entries)
        if (key != box) key: value,
      if (left.isNotEmpty) box: left,
    };
  }
}
