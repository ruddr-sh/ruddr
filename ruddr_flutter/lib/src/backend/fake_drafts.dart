import 'dart:async';
import 'dart:typed_data';

import '../model/box_draft.dart';
import '../model/chat.dart' show ChatDraft;
import '../model/thread.dart' show YourImage;
import 'backend.dart' show Refused;

/// Your boxes' drafts and their pictures, as the server keeps them (S748):
/// each box's by its place, all numbered by one count, and each picture by
/// its id.
class FakeDrafts {
  FakeDrafts(this._now);

  final DateTime Function() _now;

  final _held = <DraftPlace, ChatDraft>{};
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
      changes = _told.stream.listen(listener.add);
    }

    final wait = watchesWait;
    if (wait == null) return start();
    unawaited(wait.then((_) => start()));
  });

  /// This device writes [draft] in the box at [place].
  ChatDraft set(DraftPlace place, BoxDraft draft) {
    written.add((place, draft));
    return write(place, draft);
  }

  /// [draft] is written in the box at [place], as from any device: with
  /// nothing of yours in it, and no new chat's settings, it holds none.
  ChatDraft write(DraftPlace place, BoxDraft draft) {
    for (final image in draft.images) {
      if (!pictures.containsKey(image.id)) {
        throw Refused('no picture ${image.id}');
      }
    }
    final holds = draft.holds || draft.newChat != null;
    final stored = ChatDraft.of(
      holds ? draft : BoxDraft.none,
      version: ++_count,
      at: _now(),
    );
    if (holds) {
      _held[place] = stored;
    } else {
      _held.remove(place);
    }
    _told.add(DraftsTold([(place, stored)]));
    return stored;
  }

  /// A message written in [box] was taken, sent under [sendId]: the box
  /// empties, once for each id.
  void emptied(DraftPlace box, String? sendId) {
    sentFrom.add(box);
    if (sendId != null && !_emptiedBy.add((box, sendId))) return;
    if (_held.containsKey(box)) write(box, BoxDraft.none);
  }

  Future<String> putUp(YourImage image) async {
    askedToTake++;
    if (putUpsWait.isNotEmpty) await putUpsWait.removeAt(0);
    if (neverTakes case final why?) throw Refused(why);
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
