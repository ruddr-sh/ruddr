import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';
import 'package:ruddr_client/call_connections.dart'
    show CallConnections, CallCut;
import 'package:ruddr_client/pictures.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_client/server_lacks.dart';

import '../model/picture.dart';
import '../model/picture_size.dart';
import '../model/thread.dart';
import 'device_pictures.dart';
import 'reach.dart';
import 'server_api.dart';
import 'wire.dart' show RefusedByServer;

/// Your pictures' way to the server and back (A585): each goes up once,
/// whichever box, message or note asks for it, and comes down only where
/// this [device] doesn't have it.
///
/// One whose connection is cut goes on from what's there by itself ([_whole]).
class PictureWays {
  PictureWays(this._api, this._reach, this.device) {
    // The server may be a newer one by now, which takes pictures ahead.
    _reach.heardAgain.addListener(() => _onlyWithin = false);
  }

  final ServerApi _api;
  final Reach _reach;
  final DevicePictures device;

  /// Those on their way up, by what they hold, each with the id it gets:
  /// null from a server that takes them only in what they go with.
  final _goingUp = <String, Future<String?>>{};

  /// Those on their way down, by what each holds, or its id where that
  /// doesn't say, and the room it's read for.
  final _coming = <(String, PictureRoom?), Future<Picture>>{};

  /// The id each that went up in this run got, by what it holds and its
  /// name, which it goes by from then on.
  final _there = <(String, String), String>{};

  /// Why the server never takes each it refused so, by what it holds: none
  /// of these crosses again.
  final _never = <String, RefusedByServer>{};

  /// When each of GitHub's that may change at its address, as a badge does, was
  /// read, by its name: this device has it for [_holdsFor] from then.
  final _changes = <String, DateTime>{};
  static const _holdsFor = Duration(minutes: 5);

  /// Whether the server takes pictures only in what they go with, as one from
  /// before a box's went up ahead (S748): so it said, on this connection.
  var _onlyWithin = false;

  /// How many pairings ended: what one brings back late isn't kept.
  var _forgotten = 0;

  /// What each picture put up holds ([pictureKey]), read once.
  final _keys = Expando<Future<String>>();

  /// How many bytes are read here at the most, where the window draws: more
  /// takes longer than a frame.
  static const _readHere = 256 * 1024;

  Future<String> _keyOf(Uint8List bytes) =>
      _keys[bytes] ??= bytes.length <= _readHere
      ? Future.value(pictureKey(bytes))
      : compute(pictureKey, bytes);

  /// Puts [image] up, once while it's on its way: its id, null from a server
  /// from before a box's pictures went up ahead (S748).
  ///
  /// Throws what the server says of one it doesn't take, `invalid` where it
  /// never does, and what cut it, to go on from there as it's asked for
  /// again.
  Future<String?> putUp(YourImage image) async {
    final key = await _keyOf(image.bytes);
    if (_never[key] case final why?) throw why;
    if (_there[(key, image.name)] case final id?) return id;
    if (_onlyWithin) return null;
    final going = _goingUp[key];
    if (going != null) return going;
    late final Future<String?> goes;
    goes = _up(image, key).whenComplete(() {
      if (identical(_goingUp[key], goes)) unawaited(_goingUp.remove(key));
    });
    return _goingUp[key] = goes;
  }

  Future<String?> _up(YourImage image, String key) async {
    final pairing = _forgotten;
    final String id;
    try {
      id = await _whole(image, key);
    } on ServerLacks {
      if (pairing == _forgotten) _onlyWithin = true;
      return null;
    } on RefusedByServer catch (refused) {
      if (refused.kind == wire.AgentErrorKind.invalid) _never[key] = refused;
      rethrow;
    }
    if (pairing == _forgotten) _there[(key, image.name)] = id;
    // Shown from here on, in its message, its note and a box again.
    _keep(pairing, id, (bytes: image.bytes, whole: imageSizeOf(image.bytes)));
    return id;
  }

  /// Puts [image] up whole, whose connection may be cut on its way, as on a
  /// slow line or from one network to the next: it goes on from what's there,
  /// once the server is reached again where it isn't by then ([_untilBack]).
  /// But for a server that wasn't reached at all, one that has no more of it
  /// than as the try before began, or a pairing that ended since. One whose
  /// connection was left, the server heard on another, goes on there at once.
  Future<String> _whole(YourImage image, String key) async {
    final pairing = _forgotten;
    int? before;
    // Whether the last try didn't reach the server, which it then waited for.
    var waited = false;
    while (true) {
      // How far it was as this try began, by the first it's told.
      int? there;
      try {
        return await CallConnections.goesAgain(
          () => _api.putUpPicture(
            image.name,
            image.bytes,
            key: key,
            onSent: (now) => there ??= now,
          ),
        );
      } on wire.ServerpodClientNetworkException catch (error) {
        if (pairing != _forgotten) rethrow;
        if (error is CallCut && error.cause == null) {
          before = there ?? before;
          continue;
        }
        if (there == null) {
          if (before == null || waited && !_reach.value.lost) rethrow;
          waited = true;
          await _untilBack();
          if (pairing != _forgotten) rethrow;
          continue;
        }
        waited = false;
        if (there == before) rethrow;
        before = there;
      }
    }
  }

  /// Until the server is heard again, or, while it isn't lost, a while passed;
  /// or until this device's pairing ends.
  Future<void> _untilBack() async {
    final back = Completer<void>();
    void done() {
      if (!back.isCompleted) back.complete();
    }

    final pause = _reach.value.lost
        ? null
        : Timer(const Duration(seconds: 4), done);
    final hears = [_reach.gaps, _reach.heardAgain];
    for (final each in hears) {
      each.addListener(done);
    }
    _waiting.add(done);
    await back.future;
    pause?.cancel();
    _waiting.remove(done);
    for (final each in hears) {
      each.removeListener(done);
    }
  }

  /// What ends each wait of [_untilBack].
  final _waiting = <void Function()>{};

  void _keep(
    int pairing,
    String id,
    Picture picture, {
    PictureRoom? room,
    bool rests = true,
  }) {
    if (pairing != _forgotten) return;
    device.keep(id, picture, room: room, rests: rests);
  }

  /// This device's pairing ended: its pictures go with it, and none on its
  /// way is kept.
  void forget() {
    _forgotten++;
    _onlyWithin = false;
    _goingUp.clear();
    _coming.clear();
    _changes.clear();
    _there.clear();
    _never.clear();
    for (final done in [..._waiting]) {
      done();
    }
    device.forget();
  }

  /// Gives [call] the pictures [images] as it names them to the server, each
  /// by its id once all of it is there, or with its bytes for a server that
  /// takes them only so; and what it gives.
  Future<T> sent<T>(
    List<YourImage> images,
    Future<T> Function(List<wire.ChatImage> images) call,
  ) {
    // With none, in the turn it was asked for, as any call.
    if (images.isEmpty) return call(const []);
    return () async {
      final named = [
        for (final image in images)
          switch (image.id ?? await putUp(image)) {
            final id? => wire.ChatImage(
              name: image.name,
              bytes: ByteData(0),
              id: id,
            ),
            null => wire.ChatImage(
              name: image.name,
              bytes: ByteData.sublistView(image.bytes),
            ),
          },
      ];
      return naming(() => call(named), of: images);
    }();
  }

  /// What [call] gives, one that names pictures by their ids. One that the
  /// server keeps no more, as of a message that waited for longer than a day,
  /// goes up again, from [of] or as this device has it, and [call] again
  /// after it: the same id names it then, by what it holds.
  Future<T> naming<T>(
    Future<T> Function() call, {
    List<YourImage> of = const [],
  }) async {
    final putBack = <String>{};
    while (true) {
      try {
        return await call();
      } on RefusedByServer catch (refused) {
        final gone = refused.kind == wire.AgentErrorKind.notFound
            ? pictureGoneIn(refused.answer.message)
            : null;
        if (gone == null || !putBack.add(gone)) rethrow;
        _there.removeWhere((_, id) => pictureKeyOf(id) == pictureKeyOf(gone));
        final bytes = await _bytesOf(gone, of);
        if (bytes == null) rethrow;
        await putUp(YourImage(name: pictureNameOf(gone), bytes: bytes));
      }
    }
  }

  Future<Uint8List?> _bytesOf(String id, List<YourImage> images) async =>
      images.where((each) => each.id == id && each.read).firstOrNull?.bytes ??
      (await device.read(id))?.bytes;

  /// The picture [id] that is [at] a place, large enough for [room], or
  /// whole: at once where the device holds it, else as the server gives it,
  /// once however many ask, by any of the ids it goes by, which the device
  /// keeps.
  ///
  /// One on GitHub is known by its address, [id] ([InGitHubWords.nameOf]).
  FutureOr<Picture> read(String id, PictureAt at, {PictureRoom? room}) {
    final name = at is InGitHubWords ? at.nameOf(id) : id;
    final read = _changes[name];
    final here = read != null && clock.now().difference(read) >= _holdsFor
        ? null
        : device.read(name, room: room);
    if (here is Picture) return here;
    final asked = (pictureKeyOf(name) ?? name, room);
    final coming = _coming[asked];
    if (coming != null) return coming;
    late final Future<Picture> comes;
    comes = _comes(id, name, at, here, room).whenComplete(() {
      if (identical(_coming[asked], comes)) unawaited(_coming.remove(asked));
    });
    return _coming[asked] = comes;
  }

  Future<Picture> _comes(
    String id,
    String name,
    PictureAt at,
    FutureOr<Picture?> here,
    PictureRoom? room,
  ) async {
    final pairing = _forgotten;
    if (await here case final kept?) return kept;
    final (picture: read, :lasts) = switch (at) {
      final PictureOfYours yours => (
        picture: await _api.readPicture(id, yours, room: room),
        lasts: true,
      ),
      final InGitHubWords words => await _api.readGitHubPicture(
        id,
        words,
        room: room,
      ),
    };
    // One no larger than the room comes whole, and so does each from a
    // server that draws none smaller.
    final size = imageSizeOf(read.bytes);
    final whole = read.whole == null || read.whole == size;
    final picture = (bytes: read.bytes, whole: read.whole ?? size);
    _keep(pairing, name, picture, room: whole ? null : room, rests: lasts);
    if (!lasts && pairing == _forgotten) _changes[name] = clock.now();
    return picture;
  }
}
