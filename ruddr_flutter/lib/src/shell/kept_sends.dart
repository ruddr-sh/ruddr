import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;

import '../backend/backend.dart';
import '../backend/token_keep.dart' show pairingNameOf;
import '../model/box_draft.dart';
import '../model/chat.dart' show ChatId;
import '../model/pairing.dart' show AppPairing;
import '../model/project.dart' show ProjectId;
import '../model/shortcuts.dart' show MessageChip;
import '../model/thread.dart' show YourImage;
import 'draft_sync.dart' show DraftAsSent, draftSyncProvider, newSendId;
import 'kept_box_draft.dart';
import 'kept_boxes.dart' show boxBesideProvider;
import 'machine_state.dart' show machineCalledProvider;
import 'pairing_state.dart' show appPairingProvider;
import 'send_to.dart';
import 'sent_once.dart';
import 'time.dart';
import 'window_place.dart';

// What you sent stays yours until the server has it (A515; chat.md, *Your
// message shows as you send it*): while one waits for the server, this
// device keeps it, so that a window closed, or a phone's app its system
// ended, sends it at its next start, under the same id. What you typed in a
// box that the server doesn't have is kept beside them (A533), until it
// does, and so is why what's back in one didn't go, while it stands there
// (A592). Only what waits is in the file, it goes with its pairing, and no
// backup of the phone holds it: your chats themselves rest beside it on a
// phone, sealed (phone_copy.dart; A619).

/// How long a message of yours, or what you typed in a box, is on its way
/// before this device keeps it, whether or not the server was lost
/// meanwhile: an ordinary one, answered long before, is never written.
const keptAfter = Duration(seconds: 1);

/// What this device keeps of what waits for the server: the [sends], in the
/// order they were kept, what you typed in each of the [boxes] that the
/// server doesn't have (A533), the [whys] of what stands Not sent in a box
/// (A592), and the [pairing] with it they go through.
@immutable
final class KeptSends {
  const KeptSends(
    this.pairing,
    this.sends, {
    this.boxes = const [],
    this.whys = const [],
  });

  /// Nothing waits.
  static const none = KeptSends(null, []);

  final String? pairing;
  final List<KeptSend> sends;
  final List<KeptBoxDraft> boxes;
  final List<KeptWhy> whys;

  bool get isEmpty => sends.isEmpty && boxes.isEmpty && whys.isEmpty;
}

/// Why what waited for [pc] over a restart is back in its box, where [pc] may
/// take one twice: it says to check where [to] would stand first, an issue, a
/// note or a file where there's no chat. An ask or a report has nothing to
/// check, since the same words count once ([ToPress]; A646); but your
/// [firstNote] on an issue has, as the issue has its chat once [pc] took it,
/// and the same words then go to that chat as another note.
String closedFirst(String pc, SendTo to, {bool firstNote = false}) {
  final closed = 'Ruddr closed before $pc answered.';
  if (to is ToPress && !firstNote) {
    return '$closed You can send it again: it counts once.';
  }
  final where = switch (to) {
    ToIssueReply(onPull: true) => 'pull request',
    ToIssueReply() || ToIssue() || ToPress() => 'issue',
    ToNote() || ToNewIssue() => 'note',
    ToFileLines(drawnIn: null) => 'file',
    _ => 'chat',
  };
  return '$closed Check the $where before you send it again.';
}

/// The file this device keeps what waits for the server in: there only
/// while something does. Its folder is in no backup of a phone's.
class KeptSendsFile with KeptWhole<KeptSends> {
  KeptSendsFile(this.file);

  final File file;

  /// `unsent/sends.json` where the app keeps its files on this device. None
  /// without a folder for it.
  static KeptSendsFile? here() => switch (keptFileHere('unsent/sends.json')) {
    final file? => KeptSendsFile(file),
    null => null,
  };

  /// Lets go of all it keeps, as the pairing it was sent through ends.
  void forget() => keep(KeptSends.none);

  @override
  Future<KeptSends> read() async {
    try {
      return decode(await file.readAsString());
    } on FileSystemException {
      // Nothing waits.
      return KeptSends.none;
    }
  }

  @override
  Future<void> write(KeptSends kept) async {
    if (!kept.isEmpty) return writeWhole(file, encode(kept));
    if (file.existsSync()) await file.delete();
  }

  /// [kept] as what waits; none for what can't be read as it.
  static KeptSends decode(String kept) {
    try {
      final json = jsonDecode(kept);
      if (json case {
        'pairing': final String pairing,
        'sends': final List<Object?> sends,
      }) {
        return KeptSends(
          pairing,
          [for (final send in sends) ?KeptSend.fromJson(send)],
          // None from a build before them.
          boxes: [
            if (json['boxes'] case final List<Object?> boxes)
              for (final box in boxes) ?KeptBoxDraft.fromJson(box),
          ],
          whys: [
            if (json['whys'] case final List<Object?> whys)
              for (final why in whys) ?KeptWhy.fromJson(why),
          ],
        );
      }
    } on FormatException {
      // Not what waits.
    }
    return KeptSends.none;
  }

  static String encode(KeptSends kept) => jsonEncode({
    'pairing': kept.pairing,
    'sends': [for (final send in kept.sends) send.toJson()],
    if (kept.boxes.isNotEmpty)
      'boxes': [for (final box in kept.boxes) box.toJson()],
    if (kept.whys.isNotEmpty)
      'whys': [for (final why in kept.whys) why.toJson()],
  });
}

/// Where this device keeps what waits for the server, which `main` sets;
/// none in tests, unless one gives it.
final keptSendsFileProvider = Provider<KeptSendsFile?>((ref) => null);

/// What it kept as the window started, which `main` sets. Null while the Ruddr
/// whose place this one takes is there still, which goes on keeping there what
/// you write and send in it until it ends (A665; [keptSendsOnce]).
final keptSendsAtStartProvider = Provider<KeptSends?>((ref) => KeptSends.none);

/// [keptSendsAtStartProvider], as [read] gives it once [gone]: the Ruddr whose
/// place this one takes has ended.
Override keptSendsOnce(Future<void> gone, Future<KeptSends> Function() read) {
  final left = ValueNotifier<KeptSends?>(null);
  unawaited(gone.then((_) async => left.value = await read()));
  return keptSendsAtStartProvider.overrideWith((ref) {
    left.addListener(ref.invalidateSelf);
    ref.onDispose(() => left.removeListener(ref.invalidateSelf));
    return left.value;
  });
}

/// What names this app's pairing with its server, which what waits is tied
/// to: never its token. None while it isn't paired, nor while another Ruddr
/// keeps what waits ([keptSendsAtStartProvider]): one alone sends it, and
/// writes to its file.
final pairingNameProvider = Provider<String?>((ref) {
  if (ref.watch(keptSendsAtStartProvider) == null) return null;
  if (ref.watch(appPairingProvider) != AppPairing.paired) return null;
  return switch (ref.read(backendProvider).pairedToken) {
    final token? => pairingNameOf(token),
    null => null,
  };
});

/// What waits for the server now, kept on this device.
final keptSendsProvider = Provider<KeepsSends>(KeepsSends.new);

/// A message you took back before the server answered it (A515), with
/// Cancel here or on another device: it ends as one refused does, its row
/// in its chat's threads as it was, and nothing says why.
class TakenBack extends Refused {
  const TakenBack() : super('you took it back');
}

/// Keeps each send of yours that waits for the server, from when it begins
/// to until the server answers it or you take it back, and what you typed in
/// each box that the server doesn't have, until it does. An app that isn't
/// paired keeps none.
class KeepsSends {
  KeepsSends(this._ref) {
    _ref.onDispose(() {
      for (final soon in _soon) {
        soon.cancel();
      }
      _closed.complete();
    });
  }

  final Ref _ref;

  /// Whether it has what the last start left, as it does once this app's
  /// pairing is known.
  var _hasStarted = false;

  /// What of it is this pairing's, until it goes on ([left]).
  var _left = const <KeptSend>[];
  var _boxesLeft = const <KeptBoxDraft>[];

  /// Once the app closes: nothing of what waits goes on here any more, and
  /// the next start sends it.
  final _closed = Completer<void>();

  /// When each on its way that nothing answered yet is kept ([until]).
  final _soon = <Timer>{};

  final _sends = <String, KeptSend>{};

  /// Those on their way from here now ([until]), by their ids, each with its
  /// end.
  final _going = <String, ({KeptSend send, Future<void> ends})>{};

  /// The ids of those you took back while they go ([drop]).
  final _dropped = <String>{};
  final _boxes = <DraftPlace, KeptBoxDraft>{};
  final _whys = <DraftPlace, KeptWhy>{};
  String? _pairing;

  /// What the last start left waiting through [pairing], this app's, in
  /// the order you sent it, given once.
  List<KeptSend> left(String pairing) {
    _paired(pairing);
    final left = _left;
    _left = const [];
    return left;
  }

  /// The box each of them was written in, with the draft of it they went by.
  List<(DraftPlace, DraftAsSent)> draftsLeft(String pairing) {
    _paired(pairing);
    return [
      for (final send in _left)
        if (send.box case final box?) (box, DraftAsSent.kept(send)),
    ];
  }

  /// What the last start left typed in your boxes through [pairing], this
  /// app's, given once.
  List<KeptBoxDraft> boxesLeft(String pairing) {
    _paired(pairing);
    final left = _boxesLeft;
    _boxesLeft = const [];
    return left;
  }

  /// Keeps [box], in place of what it kept of it.
  void keepBox(KeptBoxDraft box) {
    if (_ref.read(pairingNameProvider) case final pairing?) _paired(pairing);
    if (_pairing == null) return;
    _boxes[box.place] = box;
    _write();
  }

  /// Keeps [why], in place of what it kept of its box's.
  void keepWhy(KeptWhy why) {
    if (_ref.read(pairingNameProvider) case final pairing?) _paired(pairing);
    if (_pairing == null) return;
    if (_whys[why.place] case final had?
        when had.digest == why.digest && had.why == why.why) {
      return;
    }
    _whys[why.place] = why;
    _write();
  }

  /// What stood Not sent in the box at [place] went, or you cleared it.
  void letWhyGo(DraftPlace place) {
    if (_whys.remove(place) != null) _write();
  }

  /// Why [words], in the box at [place], didn't go; null for none, or for
  /// others than those it kept it of, which lets go of it.
  String? whyOf(DraftPlace place, String words) {
    final kept = _whys[place];
    if (kept == null) return null;
    if (kept.digest == KeptWhy.digestOf(words)) return kept.why;
    letWhyGo(place);
    return null;
  }

  /// The boxes it keeps one of, by their places.
  Iterable<DraftPlace> get whysAt => _whys.keys;

  /// The box at [place] is the server's, or went.
  void letBoxGo(DraftPlace place) {
    if (_boxes.remove(place) != null) _write();
  }

  /// Your [words], with the [images] and the [chips] they carry, as they go
  /// to [to] now, under [sendId], made as you acted, or an id of their own:
  /// written in the box known by [from], if in one, with what it keeps
  /// [beside] them, or did as you sent them.
  KeptSend made(
    SendTo to, {
    Object? from,
    String? beside,
    String words = '',
    List<YourImage> images = const [],
    List<MessageChip> chips = const [],
    String? sendId,
  }) => KeptSend(
    sendId: sendId ?? newSendId(),
    at: _ref.read(clockProvider).now(),
    to: to,
    words: words,
    images: images,
    chips: chips,
    box: _ref.read(draftSyncProvider).placeOf(from),
    beside: beside ?? _ref.read(boxBesideProvider.notifier).extraOf(from),
  );

  /// The issues you posted of note [note] that nothing answered, each its own
  /// words, in the order you posted them (A640).
  List<KeptSend> issuesOf(String note) => [
    for (final send in _sends.values)
      if (send.to case ToNewIssue(note: final posted) when posted == note) send,
  ]..sort((a, b) => a.at.compareTo(b.at));

  /// What you pressed in the box at [place] that nothing answered (A646), in
  /// the order you pressed it.
  List<KeptSend> pressedIn(DraftPlace? place) => [
    for (final send in _sends.values)
      if (send.to is ToPress && place != null && send.box == place) send,
  ]..sort((a, b) => a.at.compareTo(b.at));

  /// What of [project]'s notes you posted as issues goes with each of them the
  /// server no longer holds, as [holds] says, as an issue made after all does.
  /// Those notes, by their ids.
  Set<String> issuesIn(ProjectId project, bool Function(String note) holds) {
    final gone = [
      for (final KeptSend(:to, :sendId) in _sends.values)
        if (to case ToNewIssue(
          project: final its,
          :final note,
        ) when its == project && !holds(note))
          (sendId: sendId, note: note),
    ];
    for (final (:sendId, note: _) in gone) {
      letGo(sendId);
    }
    return {for (final (sendId: _, :note) in gone) note};
  }

  /// Whether the send [sendId] is on its way from here now.
  bool isGoing(String sendId) => _going.containsKey(sendId);

  /// The issue you posted of note [note] that's on its way from here now, as it
  /// went, and its end, once GitHub has it, failing as its Post does (A702);
  /// null for none.
  ({String title, String text, Future<void> ends})? issueGoing(String note) => [
    for (final (:send, :ends) in _going.values)
      if (send.to case ToNewIssue(
        note: final posted,
        :final title,
      ) when posted == note)
        (title: title, text: send.words, ends: ends),
  ].lastOrNull;

  /// Gives [send], by [call], told whether it waited before, to the server
  /// until it answers, and answers what it made (A515, A517): an answer
  /// lost goes again by itself under its id once the server is back, and has
  /// said that it takes one once ([_serverSaid]), after those you sent to the
  /// same place before it ([sendInTurn]). While it
  /// waits, which [waits] is told, this device keeps it, as it does one a
  /// second on its way, so that an app closed on it sends it at its next
  /// start; one that [waited] so goes on. Kept, it holds the words of the
  /// box known by [from], which this device lets go of, and the [draft] of
  /// it they went by. It goes for a day ([KeptSend.lasts]). Nothing once it
  /// [ended]. The server's refusal throws, and so does a lost answer where
  /// the server may take one twice ([sendsAgainProvider]): one that [waited]
  /// over a restart doesn't go to such a server at all, and one that [stays]
  /// is kept still, until its sender lets go of it (A592). It never ends
  /// once the app closed on it, so that nothing goes on from it there. One
  /// this device never [keeps] is the server's to keep. One that never
  /// [SendTo.goesByItself] goes once, waiting for none before it, and a lost
  /// answer throws: this device keeps it only for its words to be back in
  /// their box, should the app close on it. One whose pictures go up first,
  /// [goesUp], holds those after it from the start, and waits once it's been
  /// on its way that long (A585).
  Future<({T made})?> until<T>(
    KeptSend send,
    Future<T> Function(bool late) call, {
    Object? from,
    DraftAsSent? draft,
    Future<void>? ended,
    bool waited = false,
    bool goesUp = false,
    bool keeps = true,
    bool stays = false,
    void Function()? waits,
  }) {
    final never = Completer<({T made})?>();
    final sent =
        _until<T>(
          send,
          call,
          from: from,
          draft: draft,
          ended: Future.any([?ended, _closed.future]),
          waited: waited,
          goesUp: goesUp,
          kept: keeps,
          stays: stays,
          waits: waits,
        ).then<({T made})?>(
          (sent) => _ref.mounted ? sent : never.future,
          onError: (Object error, StackTrace stack) => _ref.mounted
              ? Error.throwWithStackTrace(error, stack)
              : never.future,
        );
    // Heard first, so that it goes no more by the time its sender hears it.
    _going[send.sendId] = (send: send, ends: sent);
    sent.whenComplete(() {
      if (identical(_going[send.sendId]?.ends, sent)) {
        _going.remove(send.sendId);
      }
    }).ignore();
    return sent;
  }

  Future<({T made})?> _until<T>(
    KeptSend send,
    Future<T> Function(bool late) call, {
    required Object? from,
    required DraftAsSent? draft,
    required Future<void> ended,
    required bool waited,
    required bool goesUp,
    required bool kept,
    required bool stays,
    required void Function()? waits,
  }) async {
    bool takesOnce() => _ref.mounted && _ref.read(sendsAgainProvider);
    bool again() => send.to.goesByItself && takesOnce();
    if (waited && !takesOnce()) {
      letGo(send.sendId);
      throw Refused(closedFirst(_ref.read(machineCalledProvider), send.to));
    }
    void keeps() {
      if (!kept || !_ref.mounted) return;
      keep(send.wroteAs(draft?.version, writing: draft?.writing));
      // Its words are the send's to keep now.
      if (from != null) _ref.read(draftSyncProvider).went(from);
    }

    var late = waited;
    final turn = send.to.goesByItself
        ? _ref
              .read(sendTurnsProvider)
              .take(send.to.place, waits: waited || goesUp)
        : null;
    late final Timer soon;
    void waitsNow() {
      waits?.call();
      if (turn == null || !again()) return;
      if (!turn.waits || soon.isActive) keeps();
      soon.cancel();
      late = turn.waits = true;
    }

    soon = Timer(keptAfter, () {
      keeps();
      if (goesUp) waitsNow();
    });
    _soon.add(soon);
    try {
      final sent = await sendInTurn<T>(
        _ref.read(backendProvider).reach,
        () async {
          if (_ref.mounted &&
              _ref.read(clockProvider).now().difference(send.at) >
                  KeptSend.lasts) {
            throw const Refused(KeptSend.tooOld);
          }
          return call(late);
        },
        turn: turn,
        ended: ended,
        again: again,
        told: _serverSaid,
        waits: waitsNow,
      );
      letGo(send.sendId);
      return sent;
    } on Refused {
      letGo(send.sendId);
      rethrow;
    } catch (_) {
      // Lost, where it goes no more by itself.
      stays ? keeps() : letGo(send.sendId);
      rethrow;
    } finally {
      soon.cancel();
      _soon.remove(soon);
    }
  }

  /// Completes once the server says what it runs, by which it takes each
  /// send's id once or doesn't ([sendsAgainProvider]); null where it has.
  Future<void>? _serverSaid() {
    if (!_ref.mounted || _ref.read(serverKeepsUpProvider) != null) return null;
    final said = Completer<void>();
    final hears = _ref.listen(serverKeepsUpProvider, (_, keepsUp) {
      if (keepsUp != null && !said.isCompleted) said.complete();
    });
    return said.future.whenComplete(hears.close);
  }

  /// Sends what [made] makes of them to [to] ([go]).
  Future<T> send<T>(
    SendCall<T> to, {
    Object? from,
    String? beside,
    String words = '',
    List<YourImage> images = const [],
    List<MessageChip> chips = const [],
    String? sendId,
  }) => go(
    made(
      to,
      from: from,
      beside: beside,
      words: words,
      images: images,
      chips: chips,
      sendId: sendId,
    ),
    to,
    from: from,
  );

  /// Gives [send] to the server by its own call ([SendCall.go]) until it
  /// answers, as [until] does, and answers what it made.
  Future<T> go<T>(
    KeptSend send,
    SendCall<T> to, {
    Object? from,
    bool waited = false,
  }) async => (await goUntil(send, to, from: from, waited: waited))!.made;

  /// [go], each time once [after], until it [ended]. Written in the box
  /// known by [from], it goes with that box's draft ([BoxSends]), which is
  /// its own words where it [waited] over a restart. With [picks], what of
  /// its chips its agent takes, it goes with those, once they're known.
  /// [waits] is told as it waits for the server, and as an answer of its is
  /// lost. One that [wentBefore] under its id, by a press of yours, may have
  /// emptied its box on the server then, which does that once for an id, so
  /// this device empties it, as for one that waited.
  Future<({T made})?> goUntil<T>(
    KeptSend send,
    SendCall<T> to, {
    Object? from,
    bool waited = false,
    Future<void>? after,
    FutureOr<List<MessageChip>>? picks,
    Future<void>? ended,
    void Function()? waits,
    bool wentBefore = false,
  }) {
    final sync = _ref.read(draftSyncProvider);
    final sends = from == null
        ? null
        : sync.sending(
            from,
            waited: waited ? DraftAsSent.kept(send) : null,
            wentBefore: wentBefore,
          );
    if (sends != null && waited) sync.goesOn(from, sends.draft);
    // Pressed for that moment alone, it doesn't go once the server was away,
    // as behind a draft's write that hung meanwhile.
    final reach = _ref.read(backendProvider).reach;
    final gaps = reach.gaps.value;
    Future<T> goes(Backend backend, KeptSend going, DraftPlace? box) =>
        to.goesByItself || !reach.value.lost && reach.gaps.value == gaps
        ? to.go(backend, going, box)
        : Future.error(const OutOfReach());
    return until(
      send,
      (late) async {
        if (after != null) await after;
        final going = picks == null ? send : send.withChips(await picks);
        final backend = _ref.read(backendProvider);
        try {
          return await (sends == null
              ? goes(backend, going, null)
              : sends(
                  (box) => goes(backend, going, box),
                  sendId: send.sendId,
                  late: late,
                ));
        } on Refused {
          rethrow;
        } catch (_) {
          waits?.call();
          rethrow;
        }
      },
      from: from,
      draft: sends?.draft,
      ended: ended,
      waited: waited,
      waits: waits,
    );
  }

  /// Keeps [send] while it waits.
  void keep(KeptSend send) {
    if (_dropped.contains(send.sendId)) return;
    if (_ref.read(pairingNameProvider) case final pairing?) _paired(pairing);
    if (_pairing == null) return;
    _sends[send.sendId] = send;
    _write();
  }

  /// [send] stands Not sent, by the draft it went by, if this device kept it
  /// as it went, until you send it again or take it back.
  void keepNotSent(KeptSend send) =>
      keep((_sends[send.sendId] ?? send).standingNotSent());

  /// What stands Not sent goes with its chat, in its thread and in its boxes,
  /// once the server has deleted it: [stands] says of a chat whether it's
  /// there.
  void keepsIn(bool Function(ChatId chat) stands) {
    final gone = [
      for (final send in _sends.values)
        if (send case KeptSend(
          notSent: true,
          to: ToChat(:final chat),
        ) when !stands(chat))
          send.sendId,
    ];
    gone.forEach(letGo);
    final boxes = [
      for (final place in _whys.keys)
        if (place.kind == DraftPlaceKind.chat && !stands(ChatId(place.id)))
          place,
    ];
    boxes.forEach(letWhyGo);
  }

  /// The send [sendId] waits no more.
  void letGo(String sendId) {
    if (_sends.remove(sendId) != null) _write();
  }

  /// You took the send [sendId] back while it goes: the next start sends
  /// nothing of it, and what's held of it here until then doesn't go
  /// ([DraftSync.sendFrom]).
  void drop(String sendId) {
    _dropped.add(sendId);
    letGo(sendId);
  }

  /// Whether you took the send [sendId] back ([drop]).
  bool dropped(String? sendId) => _dropped.contains(sendId);

  /// This app is paired, by [pairing]: what the last start left through it
  /// is kept on, and what it left through another goes.
  void _paired(String pairing) {
    _pairing = pairing;
    if (_hasStarted) return;
    _hasStarted = true;
    final started = _ref.read(keptSendsAtStartProvider)!;
    if (started.isEmpty) return;
    if (started.pairing != pairing) return _write();
    _left = [...started.sends]..sort((a, b) => a.at.compareTo(b.at));
    for (final send in _left) {
      _sends[send.sendId] = send;
    }
    // One whose words a send of it holds went in it, a quit between the two.
    _boxesLeft = [
      for (final box in started.boxes)
        if (!_left.any(
          (send) => send.box == box.place && !box.at.isAfter(send.at),
        ))
          box,
    ];
    for (final box in _boxesLeft) {
      _boxes[box.place] = box;
    }
    for (final why in started.whys) {
      _whys[why.place] = why;
    }
  }

  void _write() {
    if (!_ref.mounted) return;
    _ref
        .read(keptSendsFileProvider)
        ?.keep(
          KeptSends(
            _pairing,
            List.unmodifiable(_sends.values),
            boxes: List.unmodifiable(_boxes.values),
            whys: List.unmodifiable(_whys.values),
          ),
        );
  }
}
