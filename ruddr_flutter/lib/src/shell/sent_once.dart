import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderListenable;
import 'package:ruddr_client/call_connections.dart'
    show CallConnections, CallCut;
import 'package:ruddr_client/server_lacks.dart';

import '../backend/acts.dart' show Acts;
import '../backend/backend.dart';
import '../backend/reach.dart';
import '../backend/server_api.dart' show isUnreached;
import '../model/shortcuts.dart' show MessageChip;
import '../model/thread.dart';
import 'changes_state.dart' show changesProvider, installedBuildNumberProvider;
import 'composer.dart' show composerDraftsProvider;
import 'composer_images.dart' show composerImagesProvider;
import 'draft_sync.dart' show BoxSends, draftSyncProvider, newSendId;
import 'image_marks.dart' show sentForm;
import 'kept_boxes.dart' show KeptBox, boxBesideProvider;
import 'kept_sends.dart';
import 'machine_state.dart' show machineCalledProvider;
import 'mentions.dart' show mentionMarksProvider;
import 'older_ruddr.dart';
import 'pc_press.dart' show pcPressProvider;
import 'send_to.dart';
import 'time.dart' show clockProvider;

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
/// once the server answered. The server's refusal throws, as [Refused], and
/// so does its answer that it lacks the call, being older than the app
/// (A642), which it would give again each time.
Future<({Object error, StackTrace stack})?> _lostIn(
  Future<void> Function() call,
) async {
  try {
    await call();
    return null;
  } on Refused {
    rethrow;
  } on ServerLacks {
    throw Refused(olderRuddr);
  } catch (error, stack) {
    return (error: error, stack: stack);
  }
}

/// Whether a send whose answer was lost goes again under its id (A338):
/// only to a server that takes each id once (S491), one as new as the app
/// ([serverKeepsUpProvider]), as S491 landed before the app's sender. To
/// another, a lost answer reads as one the server didn't take, so that nothing
/// goes to it twice. Until the server says what it runs, as on a phone that
/// opened on the chats it kept (A619), one lost waits for that word
/// ([_sendOnce]).
final sendsAgainProvider = Provider<bool>(
  (ref) => ref.watch(serverKeepsUpProvider) ?? true,
);

/// Whether the server's build, as it said last (S282), is the app's own or
/// later, so that it does all this app knows of; not for one that said no
/// build, or from a build of the app's with no number, nor until it answers
/// ([serverKeepsUpProvider]).
final serverAsNewProvider = Provider<bool>(
  (ref) => ref.watch(serverKeepsUpProvider) ?? false,
);

/// Whether the server's build is the app's own or later; null until it
/// answers, where the app's has a number to tell by. What waits for its answer
/// goes by this alone, so that it never goes on with the answer before it.
final serverKeepsUpProvider = Provider<bool?>((ref) {
  final ours = ref.watch(installedBuildNumberProvider);
  if (ours == null) return false;
  return ref.watch(
    changesProvider.select(
      (known) =>
          known.answered ? (known.serverBuildNumber ?? -1) >= ours : null,
    ),
  );
});

/// Gives [call] to the server until it answers, and answers what it made.
/// An answer lost on its way ([answerLost]) goes again at once; lost again,
/// or while the server can't be reached, it goes again once the server is
/// back, at once where that came while it was on its way: [reach] reached
/// after it was lost, or a stream that dropped heard again
/// ([Reach.heardAgain]), as after a gap too short to be a loss, or a
/// restart the server said it makes. With the server reached all along, no
/// such word may come, so it goes again after a pause too ([_pauseAfter];
/// A517). The server's refusal throws, as
/// [Refused]. What it gives must be made once however often it goes, as
/// the server answers a project of a folder it holds (L243); a send's id
/// does that for the rest ([sendInTurn]). [waits] is told each time it
/// begins to wait for the server.
Future<T> sendOnce<T>(
  Reach reach,
  Future<T> Function() call, {
  void Function()? waits,
}) async => (await _sendOnce(
  reach,
  call,
  Completer<void>().future,
  waits: waits,
))!.made;

/// How long one whose answer was lost again, the server reached all along,
/// waits to go again, after [pauses] such waits: 5 s, doubling to a minute,
/// where it stays.
Duration _pauseAfter(int pauses) => switch (pauses) {
  < 4 => const Duration(seconds: 5) * (1 << pauses),
  _ => const Duration(minutes: 1),
};

/// [sendOnce], until [ended] comes, as where the send went already holds
/// what it made: then it stops at once, a call still on its way included,
/// whose answer no one waits for, and answers nothing. With [again], an
/// answer lost goes again only while it says so, and else throws what lost
/// it; while [told] gives what completes once the server says whether [again]
/// holds, one lost waits for that first (A785). A call that a dropped
/// connection took with it ends as the gap does, and one on its way as the
/// server is found nearer ends then ([CallCut]; A568, A638): either goes again
/// at once. A server's
/// [Unconfirmed] goes again at once while [again] says so, as its answer says
/// whether anything went; one again, or one that can't go again, is the
/// refusal it carries. With a [turn], it goes each time only once those before
/// it that wait have gone; and [waits] is told each time it begins to wait,
/// for them or for the server, and as the server is lost while its answer is
/// still to come.
Future<({T made})?> _sendOnce<T>(
  Reach reach,
  Future<T> Function() call,
  Future<void> ended, {
  bool Function()? again,
  Future<void>? Function()? told,
  SendTurn? turn,
  void Function()? waits,
}) async {
  var ends = false;
  unawaited(ended.then((_) => ends = true));
  // Each time the server is back, counted, and what the next one completes.
  var timesBack = 0;
  var next = Completer<void>();
  void back() {
    timesBack++;
    final was = next;
    next = Completer<void>();
    was.complete();
  }

  void heard() {
    if (reach.value.lost) waits?.call();
  }

  // Once those before it that wait have gone: whether it still goes.
  Future<bool> inTurn() async {
    for (var ahead = turn?.ahead; ahead != null; ahead = turn?.ahead) {
      waits?.call();
      await Future.any([ahead, ended]);
      if (ends) return false;
    }
    return true;
  }

  reach.addListener(heard);
  reach.gaps.addListener(back);
  reach.heardAgain.addListener(back);
  try {
    var wentAgain = false;
    var unconfirmed = false;
    var pauses = 0;
    heard();
    while (!ends) {
      if (turn?.ahead != null && !await inTurn()) return null;
      final from = timesBack;
      late final T answer;
      final goesAgain = again == null || again();
      final heard = await Future.any<Object?>([
        _lostIn(
          () async => answer = await (goesAgain
              ? CallConnections.goesAgain(call)
              : call()),
        ),
        ended.then((_) => #ended),
      ]);
      if (heard is ({Object error, StackTrace stack}) &&
          (again?.call() ?? false)) {
        if (told?.call() case final said?) {
          waits?.call();
          await Future.any([said, ended]);
          if (ends) return null;
        }
      }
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
          atOnce = error is CallCut && error.cause == null;
        default:
          return (made: answer);
      }
      // Back while it was on its way, and reached now: it goes again at
      // once.
      final cameBack = timesBack > from && !reach.value.lost;
      if (((wentAgain && !atOnce) || reach.value.lost) && !cameBack && !ends) {
        waits?.call();
        final paused = Completer<void>();
        final pause = reach.value.lost
            ? null
            : Timer(_pauseAfter(pauses++), paused.complete);
        await Future.any([next.future, ended, paused.future]);
        pause?.cancel();
      }
      wentAgain = true;
    }
    return null;
  } finally {
    reach.removeListener(heard);
    reach.gaps.removeListener(back);
    reach.heardAgain.removeListener(back);
  }
}

/// Gives [ask], which the server may be asked twice, to it until it answers
/// ([_sendOnce]), or until [ended] comes: one the connection lost goes again
/// once the server is back, while [again] says so. Any other failure is its
/// answer, as asking again would bring it again.
Future<void> askUntilAnswered(
  Reach reach,
  Future<void> Function() ask, {
  required Future<void> ended,
  required bool Function() again,
}) => _sendOnce(
  reach,
  () async {
    try {
      await ask();
    } catch (error) {
      if (isUnreached(error)) rethrow;
    }
  },
  ended,
  again: again,
);

/// Gives [press], which the server counts once however often it goes, as an
/// Allow, to it until it answers ([_sendOnce]), or until [ended] comes, as the
/// window closes. One the connection lost goes again once the server is back,
/// and so does one it can't take yet ([Refused.passes]), as while it starts and
/// hc hasn't told it its agents: "not yet" is no answer. Any other failure
/// throws, as going again would bring it again.
Future<void> pressUntilAnswered(
  Reach reach,
  Future<void> Function() press, {
  required Future<void> ended,
  required void Function() waits,
}) async {
  final sent = await _sendOnce<({Object error, StackTrace stack})?>(
    reach,
    () async {
      try {
        await press();
        return null;
      } catch (error, stack) {
        if (error is Refused && error.passes) throw _NotYet(error);
        if (error is Refused || isUnreached(error)) rethrow;
        return (error: error, stack: stack);
      }
    },
    ended,
    waits: waits,
  );
  if (sent case (made: (:final error, :final stack))) {
    Error.throwWithStackTrace(error, stack);
  }
}

/// The server's answer that it can't take a press yet, which goes again as
/// one whose answer was lost does ([pressUntilAnswered]).
final class _NotYet implements Exception {
  const _NotYet(this.refused);

  final Refused refused;

  @override
  String toString() => 'Not yet: ${refused.reason}';
}

/// Why what GitHub gets at once is back in its box as [pc]'s answer to it was
/// lost.
String postUnanswered(String pc) =>
    "$pc didn't answer, so it may have posted it.";

/// The one way a new note's words go ([PostsOnce.send]), so that GitHub gets
/// a review's Add single comment by your press alone, and once; and the way of
/// an ask you give an agent and of an answer you report ([PostsOnce.press]).
final postsOnceProvider = Provider<PostsOnce>(PostsOnce.new);

class PostsOnce {
  PostsOnce(this._ref);

  final Ref _ref;

  /// What a box keeps beside its words once they went by your press with no
  /// answer: the id they went under, where to, and what they were. It goes
  /// with them wherever they go, over a restart and to your other devices.
  static const _went = 'went';

  /// Where [to] goes, by which the same press again is known.
  static Map<String, Object?> _where(SendTo to) => switch (to) {
    ToNewNote(:final path, :final address) => {
      'path': path,
      'address': address,
    },
    ToPress(:final what) => {'what': what},
    _ => const {},
  };

  /// The id [words] went from [box] to [to] under, with no answer since; null
  /// for none, as once you changed them.
  String? _idOf(KeptBox box, SendTo to, String words) =>
      switch (_ref.read(boxBesideProvider.notifier).of(box, _went)) {
        {'sendId': final String sendId, 'words': final went} &&
                final Map<Object?, Object?> kept
            when went == words &&
                _where(
                  to,
                ).entries.every((where) => kept[where.key] == where.value) =>
          sendId,
        _ => null,
      };

  /// [words] went from [box] to [to] under [sendId], with no answer: your
  /// next press sends them under that. This device keeps it at once, as nothing
  /// else holds the id once its send is let go of.
  void wentAs(KeptBox box, SendTo to, String words, String sendId) {
    _ref.read(boxBesideProvider.notifier).put(box, _went, {
      'sendId': sendId,
      ..._where(to),
      'words': words,
    });
    _ref.read(draftSyncProvider).keepsNow(box);
  }

  /// What went from [box] under [sendId] was answered.
  void _answered(KeptBox box, String sendId) {
    final beside = _ref.read(boxBesideProvider.notifier);
    if (beside.of(box, _went) case {'sendId': final went} when went == sendId) {
      beside.put(box, _went, null);
    }
  }

  /// GitHub has what went from [box] under [sendId], as its page says, though
  /// the answer came to no send of this window's, as Ruddr had closed on it.
  void took(KeptBox box, String sendId) => _answered(box, sendId);

  /// Sends [words], those [box] holds, by your press, which does [what] with
  /// them ([ToPress]), with [go]: under the id they went under before, while
  /// nothing answered that, else a new one, so that the server takes them once
  /// however often you press (A509), over a restart and from another device
  /// too (A646). [go] is given what goes from its box, which empties it. An
  /// answer lost throws, for the sheet to say, and nothing goes again by
  /// itself. This device keeps them while they're on their way, so that
  /// they're back in the box, which says so, once Ruddr closed on them. With
  /// their answer lost they're the box's own again, their id beside them, so
  /// that what you write there since, or clear, is what stands after a
  /// restart; with no words, the send itself keeps the id. They go once the
  /// server has [first] ([DraftSync.sending]).
  Future<T> press<T>(
    KeptBox box, {
    required String what,
    required String words,
    Future<void>? first,
    required Future<T> Function(BoxSends sends, String sendId) go,
  }) async {
    final keeps = _ref.read(keptSendsProvider);
    final to = ToPress(what);
    final sent = sentForm(
      words,
      _ref.read(composerImagesProvider)[box] ?? const [],
    );
    final now = _ref.read(clockProvider).now();
    final waiting = keeps.pressedIn(box.place);
    final kept = waiting
        .where(
          (send) =>
              (send.to as ToPress).what == what &&
              send.words == sent.text &&
              now.difference(send.at) < KeptSend.lasts,
        )
        .lastOrNull;
    final before = kept?.sendId ?? _idOf(box, to, sent.text);
    // What you pressed there before with other words is another.
    for (final other in waiting) {
      if (other.sendId != before && !keeps.isGoing(other.sendId)) {
        keeps.letGo(other.sendId);
      }
    }
    final send =
        kept ??
        keeps.made(
          to,
          from: box,
          words: sent.text,
          images: sent.images,
          chips: _ref.read(mentionMarksProvider).chipsIn(sent.text),
          sendId: before,
        );
    final sends = _ref
        .read(draftSyncProvider)
        .sending(box, wentBefore: before != null, first: first);
    try {
      final made = (await keeps.until(
        send,
        (_) => go(sends, send.sendId),
        from: box,
        draft: sends.draft,
        stays: sent.text.isEmpty,
      ))!.made;
      _answered(box, send.sendId);
      return made;
    } on Refused {
      _answered(box, send.sendId);
      rethrow;
    } catch (_) {
      // Words its sheet starts from, which you never typed, are its box's
      // too now, for the id to go with them to your other devices.
      if ((_ref.read(composerDraftsProvider)[box] ?? '').isEmpty) {
        _ref.read(composerDraftsProvider.notifier).write(box, words);
      }
      wentAs(box, to, sent.text, send.sendId);
      rethrow;
    }
  }

  /// Whether [words], as [box] holds them, went from it with no answer since:
  /// they stay there, with the id they went under, until your next press. The
  /// window gone, as you quit, holds none.
  bool waitsIn(KeptBox box, String words) =>
      _ref.mounted &&
      switch (_ref.read(boxBesideProvider.notifier).of(box, _went)) {
        {'words': final went} => went == words,
        _ => false,
      };

  /// Sends [words], written in [box], to [to] with [send]. What GitHub gets
  /// at once ([SendTo.goesByItself]) goes under the id it went under before
  /// while no answer to that came, so that GitHub gets it once however often
  /// you press, over a restart and from another device too. With the PC out
  /// of reach, or its answer lost, it doesn't go again by itself: that
  /// throws, as [Refused], for its box to say. Add review comment on those
  /// words goes under that id too: the server's draft of them stands in your
  /// review by then, which is why the card says it in Add single comment's
  /// place, and is what it asks for.
  Future<T> send<T>(
    KeptBox box,
    ToNewNote to,
    String words,
    Future<T> Function({String? sendId, bool wentBefore}) send,
  ) async {
    final forGitHub = !to.goesByItself || to.via == NewNoteVia.comment;
    final before = forGitHub ? _idOf(box, to, words) : null;
    if (to.goesByItself && before == null) return send();
    final press = _ref.read(pcPressProvider);
    if (press.why case final why? when !to.goesByItself) throw Refused(why);
    final sendId = before ?? newSendId();
    try {
      final made = await send(sendId: sendId, wentBefore: before != null);
      _answered(box, sendId);
      return made;
    } on Refused {
      _answered(box, sendId);
      rethrow;
    } catch (error) {
      wentAs(box, to, words, sendId);
      if (to.goesByItself) rethrow;
      throw Refused(switch (error) {
        OutOfReach() => press.whyFailed(error)!,
        _ => postUnanswered(_ref.read(machineCalledProvider)),
      });
    }
  }
}

/// Gives [call], a send of yours, to the server until it answers
/// ([sendOnce]), in its [turn] among those you sent there, if any (A515;
/// chat.md, *Your message shows as you send it*), telling [waits] each time
/// it waits for them or for the server, and answers what it made; nothing
/// once it [ended], as you took it back, a call still on its way included.
Future<({T made})?> sendInTurn<T>(
  Reach reach,
  Future<T> Function() call, {
  required SendTurn? turn,
  required Future<void> ended,
  required bool Function() again,
  Future<void>? Function()? told,
  required void Function() waits,
}) async {
  try {
    return await _sendOnce(
      reach,
      call,
      ended,
      again: again,
      told: told,
      turn: turn,
      waits: waits,
    );
  } finally {
    turn?.end();
  }
}

/// Your sends on their way to each place, a chat, a decision or a page, in
/// the order you made them (A515, A517): one that waits for the server
/// holds those after it there, so that they reach the agent in that order,
/// and none elsewhere; with none waiting, each goes at once.
final sendTurnsProvider = Provider<SendTurns>((_) => SendTurns._());

class SendTurns {
  SendTurns._();

  final _of = <Object, List<SendTurn>>{};

  /// The next turn in [place], as a chat's, which [waits] from the start
  /// when what's sent waited for the server already.
  SendTurn take(Object place, {bool waits = false}) {
    final turn = SendTurn._(this, place)..waits = waits;
    (_of[place] ??= []).add(turn);
    return turn;
  }
}

/// One send's turn among those on their way to its place ([SendTurns]).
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
/// they went with, when, and, a decision's note, what it's pinned to, or an
/// answer's options.
@immutable
final class Going {
  const Going({
    required this.sendId,
    required this.at,
    this.words = '',
    this.images = const [],
    this.chips = const [],
    this.pin,
    this.options,
    this.late = false,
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

  /// What your answer to a decision picks, none for `none` or a check's
  /// Done; null for words that answer none (A568).
  final List<String>? options;

  /// Whether they've been on their way past [Acts.wait], or wait for the
  /// server, whatever the connection did since: until the server answers
  /// them, no agent has them, and where they went says so (A568).
  final bool late;

  Going _standing({required bool late}) => Going(
    sendId: sendId,
    at: at,
    words: words,
    images: images,
    chips: chips,
    pin: pin,
    options: options,
    late: late,
  );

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
  /// The wait past which each on its way is late, by its send's id.
  final _waits = <String, Timer>{};

  @override
  Map<Object, List<Going>> build() {
    ref.onDispose(() {
      for (final waiting in _waits.values) {
        waiting.cancel();
      }
      _waits.clear();
    });
    return const {};
  }

  /// Sends [words], and the [images] and the [chips] they carry, to [to],
  /// a decision's note with its [pin], under [sendId], made as you acted, or
  /// a send's id of their own, once [after] when it's given, until the
  /// server answers ([KeepsSends.goUntil]), and answers what it made. With
  /// [picks], those of their chips that their agent takes go, once they're
  /// known. They were written in the box known by [from], with what it keeps
  /// [beside] them, or did as you sent them. They stand on their way under
  /// [box] until where they went holds the entry they made, which takes
  /// their place there, or until the server refuses them, which throws, as
  /// [Refused], and they leave, as they do with what lost their answer where
  /// they can't go again ([sendsAgainProvider]). [landed] reads that entry
  /// there: the one carrying their id, or, once the server answered it
  /// [made], the one with its id, as a server before S491 carries no send's
  /// id. Held there before the server's answer comes, it's what the send
  /// made, and the send ends. Past [Acts.wait], or once an answer of theirs
  /// was lost or they wait for the server, they're late until it answers
  /// them ([Going.late]), as [waits] is told. [wentBefore] is what
  /// [KeepsSends.goUntil] says of it.
  Future<T> send<T>(
    Object box,
    SendCall<T> to, {
    required ProviderListenable<T?> Function(String sendId, {T? made}) landed,
    required Object? from,
    String? beside,
    String words = '',
    List<YourImage> images = const [],
    List<MessageChip> chips = const [],
    String? pin,
    Future<void>? after,
    FutureOr<List<MessageChip>>? picks,
    void Function()? waits,
    String? sendId,
    bool wentBefore = false,
  }) => goOn(
    box,
    ref
        .read(keptSendsProvider)
        .made(
          to,
          from: from,
          beside: beside,
          words: words,
          images: images,
          chips: picks is List<MessageChip> ? picks : chips,
          sendId: sendId,
        ),
    to,
    landed: landed,
    from: from,
    pin: pin,
    after: after,
    picks: picks,
    waits: waits,
    wentBefore: wentBefore,
  );

  /// The same for [kept], under the id it has: one the last start left
  /// [waited] for the server already (A517), late from the start.
  Future<T> goOn<T>(
    Object box,
    KeptSend kept,
    SendCall<T> to, {
    required ProviderListenable<T?> Function(String sendId, {T? made}) landed,
    required Object? from,
    String? pin,
    Future<void>? after,
    FutureOr<List<MessageChip>>? picks,
    void Function()? waits,
    bool waited = false,
    bool wentBefore = false,
  }) async {
    final KeptSend(:sendId) = kept;
    _put(
      box,
      Going(
        sendId: sendId,
        at: kept.at,
        words: kept.words,
        images: kept.images,
        chips: kept.chips,
        pin: pin,
        options: switch (to) {
          ToAnswer(:final options) => [for (final option in options) option.id],
          _ => null,
        },
      ),
    );
    _waits[sendId] = Timer(Acts.wait, () => _lately(box, sendId, late: true));
    void waiting() {
      _lately(box, sendId, late: true);
      waits?.call();
    }

    if (waited) waiting();
    final held = Completer<T>();
    var heard = _onceHeld(landed(sendId), (entry) {
      _take(box, sendId);
      held.complete(entry);
    });
    final ({T made})? sent;
    try {
      sent = await ref
          .read(keptSendsProvider)
          .goUntil(
            kept,
            to,
            from: from,
            after: after,
            picks: picks,
            ended: held.future.then<void>((_) {}, onError: (_) {}),
            waited: waited,
            wentBefore: wentBefore,
            waits: waiting,
          );
    } catch (_) {
      // Refused, or lost where it can't go again: what the server took
      // meanwhile, held already, stands.
      if (held.isCompleted) return held.future;
      heard.close();
      _take(box, sendId);
      rethrow;
    }
    if (sent == null) return held.future;
    final made = sent.made;
    if (!held.isCompleted) {
      _lately(box, sendId, late: false);
      heard.close();
      heard = _onceHeld(landed(sendId, made: made), (_) => _take(box, sendId));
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

  /// The one [sendId] names, from [box], is [late] from now on, or no more,
  /// as the server answered it.
  void _lately(Object box, String sendId, {required bool late}) {
    _waits.remove(sendId)?.cancel();
    if (!ref.mounted ||
        !(state[box]?.any((it) => it.sendId == sendId && it.late != late) ??
            false)) {
      return;
    }
    state = {
      ...state,
      box: [
        for (final each in state[box]!)
          each.sendId == sendId ? each._standing(late: late) : each,
      ],
    };
  }

  void _take(Object box, String sendId) {
    _waits.remove(sendId)?.cancel();
    final left = [
      for (final each in state[box] ?? const <Going>[])
        if (each.sendId != sendId) each,
    ];
    state = {
      for (final MapEntry(:key, :value) in state.entries)
        if (key != box) key: value,
      if (left.isNotEmpty) box: left,
    };
  }
}
