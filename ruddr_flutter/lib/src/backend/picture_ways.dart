import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:ruddr_client/pictures.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_client/server_lacks.dart';

import '../model/picture.dart';
import '../model/picture_size.dart';
import '../model/thread.dart';
import 'device_pictures.dart';
import 'reach.dart';
import 'server_api.dart';

/// Your pictures' way to the server and back (A585): each goes up once,
/// whichever box, message or note asks for it, and comes down only where
/// this [device] doesn't have it.
///
/// It hears [reach] before any send that waits on it does, as it's made with
/// it: what a send asks for again once the server is back goes anew
/// ([_heard]).
class PictureWays {
  PictureWays(this._api, this._reach, this.device) : _lost = _reach.value.lost {
    _reach.addListener(_heard);
  }

  final ServerApi _api;
  final Reach _reach;
  final DevicePictures device;

  /// Whether the server was lost as it was last heard.
  bool _lost;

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
  final _never = <String, wire.AgentException>{};

  /// Whether the server takes pictures only in what they go with, as one from
  /// before a box's went up ahead (S748): so it said, on this connection.
  var _onlyWithin = false;

  /// How many pairings ended: what one brings back late isn't kept.
  var _forgotten = 0;

  /// How many times what was on its way was let go of: none of it goes on.
  var _begun = 0;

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
    final begun = _begun;
    final String id;
    try {
      id = await _whole(image, key);
    } on ServerLacks {
      if (begun == _begun) _onlyWithin = true;
      return null;
    } on wire.AgentException catch (error) {
      if (error.kind == wire.AgentErrorKind.invalid) _never[key] = error;
      rethrow;
    }
    if (pairing == _forgotten) _there[(key, image.name)] = id;
    // Shown from here on, in its message, its note and a box again.
    _keep(pairing, id, (bytes: image.bytes, whole: imageSizeOf(image.bytes)));
    return id;
  }

  /// Puts [image] up whole, whose connection may be cut on its way, as on a
  /// slow line or from one network to the next: it goes on from what's there,
  /// but for a server that isn't reached, one that has no more of it than as
  /// the try before began, or one let go of since ([_heard]).
  Future<String> _whole(YourImage image, String key) async {
    final begun = _begun;
    int? before;
    while (true) {
      // How far it was as this try began, by the first it's told.
      int? there;
      try {
        return await _api.putUpPicture(
          image.name,
          image.bytes,
          key: key,
          onSent: (now) => there ??= now,
        );
      } on wire.ServerpodClientNetworkException {
        if (there == null || there == before || begun != _begun) rethrow;
        before = there;
      }
    }
  }

  void _keep(int pairing, String id, Picture picture, {PictureRoom? room}) {
    if (pairing == _forgotten) device.keep(id, picture, room: room);
  }

  /// The server is back after it was lost: what was on its way went into the
  /// dropped connection, and can hang there until its silence is told
  /// (A568), so the next to ask for it goes beside it. It may be a newer one,
  /// which takes pictures ahead.
  void _heard() {
    final lost = _reach.value.lost;
    if (_lost && !lost) {
      _begun++;
      _onlyWithin = false;
      _goingUp.clear();
      _coming.clear();
    }
    _lost = lost;
  }

  /// This device's pairing ended: its pictures go with it, and none on its
  /// way is kept.
  void forget() {
    _forgotten++;
    _begun++;
    _onlyWithin = false;
    _goingUp.clear();
    _coming.clear();
    _there.clear();
    _never.clear();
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
      } on wire.AgentException catch (error) {
        final gone = error.kind == wire.AgentErrorKind.notFound
            ? pictureGoneIn(error.message)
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
  FutureOr<Picture> read(String id, PictureAt at, {PictureRoom? room}) {
    final here = device.read(id, room: room);
    if (here is Picture) return here;
    final asked = (pictureKeyOf(id) ?? id, room);
    final coming = _coming[asked];
    if (coming != null) return coming;
    late final Future<Picture> comes;
    comes = _comes(id, at, here, room).whenComplete(() {
      if (identical(_coming[asked], comes)) unawaited(_coming.remove(asked));
    });
    return _coming[asked] = comes;
  }

  Future<Picture> _comes(
    String id,
    PictureAt at,
    FutureOr<Picture?> here,
    PictureRoom? room,
  ) async {
    final pairing = _forgotten;
    if (await here case final kept?) return kept;
    final read = await _api.readPicture(id, at, room: room);
    // One no larger than the room comes whole, and so does each from a
    // server that draws none smaller.
    final size = imageSizeOf(read.bytes);
    final whole = read.whole == null || read.whole == size;
    final picture = (bytes: read.bytes, whole: read.whole ?? size);
    _keep(pairing, id, picture, room: whole ? null : room);
    return picture;
  }
}
