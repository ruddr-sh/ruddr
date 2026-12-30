import 'dart:async';
import 'dart:typed_data';

import '../model/box_draft.dart';
import '../model/chat.dart' show ChatDraft;
import '../model/thread.dart' show YourImage;
import 'backend.dart' show Refused;

/// When what a box takes was typed, by the server's clock, which reads [now]:
/// then, or as long ago as [typed] says; null where what [stands], typed or
/// cleared at its time and at that version, was after it on another device, and
/// stays, as the server has it. Over an earlier write of its own device's, it's
/// then. One that says over which draft it is, and not when, takes the place of
/// that one alone, or of its own device's, and keeps its time.
DateTime? typedWhen(BoxClock? stands, DraftTyped? typed, DateTime now) {
  if (typed == null) return now;
  final (:ago, :over, :write) = typed;
  if (ago == null && over == null) return now;
  final isOurs = write != null && stands?.write?.device == write.device;
  final isPast = !isOurs && (stands?.version ?? 0) > (over ?? 0);
  if (ago == null) return isPast ? null : stands?.at ?? now;
  final then = now.subtract(ago);
  if (stands == null || !stands.at.isAfter(then)) return then;
  if (isOurs) return then;
  return isPast ? null : stands.at;
}

/// When what a box holds was typed or cleared, its version, and the write of a
/// device's it is, if one.
typedef BoxClock = ({int version, DateTime at, DraftWrite? write});

/// [held]'s; null for none, or one that doesn't say when.
BoxClock? clockOf(ChatDraft? held) => switch (held) {
  ChatDraft(:final version, :final at?, :final write) => (
    version: version,
    at: at,
    write: write,
  ),
  _ => null,
};

/// The last write each device made of each box, as the server knows them
/// (S832).
class LastWrites {
  final _last = <(Object, String), int>{};

  /// Whether the device that made [write] made a later one of [box]; else it's
  /// its last.
  bool isOld(Object box, DraftWrite? write) {
    if (write == null) return false;
    final last = _last[(box, write.device)];
    if (last != null && last > write.count) return true;
    _last[(box, write.device)] = write.count;
    return false;
  }
}

/// Your boxes' drafts and their pictures, as the server keeps them (S748):
/// each box's by its place, all numbered by one count, and each picture by
/// its id.
class FakeDrafts {
  FakeDrafts(this._now);

  final DateTime Function() _now;

  final _held = <DraftPlace, ChatDraft>{};
  final _made = LastWrites();

  /// Each box emptied, as it was left: its number, and when.
  final _emptied = <DraftPlace, ChatDraft>{};
  final _told = StreamController<DraftsTold>.broadcast(sync: true);
  var _count = 0;

  /// Each message that emptied a box, by the box and its send's id: one
  /// sent again empties nothing it holds since.
  final _emptiedBy = <(DraftPlace, String)>{};

  /// Each draft written, in order: its place and what it holds.
  final written = <(DraftPlace, BoxDraft)>[];

  /// The place each message that named its box was written in, in order.
  final sentFrom = <DraftPlace>[];

  /// The pictures put up, by their ids.
  final pictures = <String, YourImage>{};

  /// What the next drafts this device writes wait for before they reach the
  /// server, one each in order, as over a connection that hangs; none once
  /// spent.
  final setsWait = <Future<void>>[];

  /// What the next pictures wait for before the server keeps them, and
  /// before it gives them, one each in order; none once spent.
  final putUpsWait = <Future<void>>[];
  final readsWait = <Future<void>>[];

  /// Why the server never takes a picture, if it doesn't, and how many it
  /// was asked to take.
  String? neverTakes;
  int askedToTake = 0;

  /// Why the server takes no picture of a name, by that name, and the names
  /// of those lost on their way once, each let through from then on.
  final putUpsRefused = <String, String>{};
  final putUpsLost = <String>{};

  /// What the box at [place] holds; none for one that's empty.
  ChatDraft? heldAt(DraftPlace place) => _held[place];

  /// The boxes that hold something, by their places.
  Map<DraftPlace, ChatDraft> get held => Map.unmodifiable(_held);

  DraftsTold get _whole => DraftsTold([
    for (final MapEntry(:key, :value) in _held.entries) (key, value),
  ], whole: _count);

  /// Tells every box again, as the stream starts anew once the connection
  /// is back.
  void tellAgain() => _told.add(_whole);

  /// What each change waits for before the watches tell it, as over a connection that
  /// hangs; none unless set.
  Future<void>? changesWait;

  /// What each watch waits for before it tells what the boxes hold, as one
  /// still opening; none unless set.
  Future<void>? watchesWait;

  Stream<DraftsTold> watch() => Stream.multi((listener) {
    StreamSubscription<DraftsTold>? changes;
    var canceled = false;
    listener.onCancel = () {
      canceled = true;
      return changes?.cancel();
    };
    void start() {
      if (canceled) return;
      listener.add(_whole);
      changes = _told.stream.listen((told) {
        final wait = changesWait;
        if (wait == null) return listener.add(told);
        unawaited(
          wait.then((_) {
            if (!canceled) listener.add(told);
          }),
        );
      });
    }

    final wait = watchesWait;
    if (wait == null) return start();
    unawaited(wait.then((_) => start()));
  });

  /// This device writes [draft] in the box at [place], [typed] before now
  /// where it held it for a while.
  ChatDraft set(DraftPlace place, BoxDraft draft, {DraftTyped? typed}) {
    written.add((place, draft));
    return write(place, draft, typed: typed);
  }

  /// [draft] is written in the box at [place], as from any device: with
  /// nothing of yours in it, and no new chat's settings, it holds none.
  ChatDraft write(DraftPlace place, BoxDraft draft, {DraftTyped? typed}) {
    for (final image in draft.images) {
      if (!pictures.containsKey(image.id)) {
        throw Refused('no picture ${image.id}');
      }
    }
    final stands = _held[place] ?? _emptied[place];
    if (_made.isOld(place, typed?.write)) {
      return stands ?? ChatDraft(text: '', version: _count);
    }
    final at = typedWhen(clockOf(stands), typed, _now());
    if (at == null) return stands!;
    final holds = draft.holds || draft.newChat != null;
    final stored = ChatDraft.of(
      holds ? draft : BoxDraft.none,
      version: ++_count,
      at: at,
      write: typed?.write,
    );
    if (holds) {
      _held[place] = stored;
      _emptied.remove(place);
    } else {
      _held.remove(place);
      _emptied[place] = stored;
    }
    _told.add(DraftsTold([(place, stored)]));
    return stored;
  }

  /// A message written in [box] was taken, sent under [sendId]: the box
  /// empties of the draft it took, once for each id.
  void emptied(DraftPlace box, String? sendId) {
    sentFrom.add(box);
    if (sendId != null && !_emptiedBy.add((box, sendId))) return;
    if (_held[box] case final held?
        when held.version == (box.draft ?? held.version)) {
      write(box, BoxDraft.none);
    }
  }

  Future<String> putUp(YourImage image) async {
    askedToTake++;
    if (putUpsWait.isNotEmpty) await putUpsWait.removeAt(0);
    if (neverTakes case final why?) throw Refused(why);
    if (putUpsRefused[image.name] case final why?) throw Refused(why);
    if (putUpsLost.remove(image.name)) {
      throw StateError('The connection closed.');
    }
    final id = 'picture-${pictures.length + 1}';
    pictures[id] = YourImage(name: image.name, bytes: image.bytes, id: id);
    return id;
  }

  Future<Uint8List> image(String id) async {
    if (readsWait.isNotEmpty) await readsWait.removeAt(0);
    return switch (pictures[id]) {
      final picture? => picture.bytes,
      null => throw Refused('no picture $id'),
    };
  }

  /// [image]'s bytes: its own, or, of one that goes by its id, those put up
  /// for it.
  Uint8List bytesOf(YourImage image) => switch (image.id) {
    final id? => switch (pictures[id]) {
      final picture? => picture.bytes,
      null => throw Refused('no picture $id'),
    },
    null => image.bytes,
  };
}
