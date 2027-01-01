import 'dart:async';
import 'dart:typed_data';

import 'package:ruddr_client/pictures.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_client/server_lacks.dart';
import 'package:ruddr_flutter/src/backend/wire.dart' show asRefused;
import 'package:ruddr_flutter/src/model/picture.dart';
import 'package:ruddr_flutter/src/model/picture_size.dart';

import 'fake_api.dart';

/// A server that keeps your pictures as Ruddr's does (S795), each by what it
/// holds, whichever device put it up, and counts the bytes of theirs that
/// cross to it, [up], and from it, [down].
class PictureServer extends FakeApi {
  /// The pictures it keeps, by their keys, and what it has of one cut on its
  /// way.
  final kept = <String, Uint8List>{};
  final _began = <String, int>{};

  int up = 0;
  int down = 0;

  /// Each message it got: its words, and its pictures as its agent has them.
  final got = <({String text, List<Uint8List> pictures})>[];

  /// What the next pictures wait for on their way up, and on their way down,
  /// one each in order.
  final upsWait = <Future<void>>[];
  final downsWait = <Future<void>>[];

  /// The one it never takes, by its name, and why, once it's all there.
  ({String name, String why})? never;

  /// How many more bytes of a picture get there before the connection of each
  /// next try is cut, in order.
  final cutsAfter = <int>[];

  /// Whether it takes pictures only in what they go with, as one from before
  /// S748: asked for one ahead, it says so, before any of it crosses.
  bool onlyWithin = false;

  /// Whether it's out of reach from the next cut on, and whether it is.
  bool goesWithNextCut = false;
  bool away = false;

  /// How many times a picture was begun, on its way up.
  int begun = 0;

  /// The picture it draws of one for a room smaller than it.
  Uint8List? drawn;

  @override
  Future<String> putUpPicture(
    String name,
    Uint8List bytes, {
    required String key,
    void Function(int there)? onSent,
  }) async {
    if (away) {
      throw const wire.ServerpodClientNetworkException('It is out of reach');
    }
    begun++;
    if (onlyWithin) throw const ServerLacks('pictures.begin');
    onSent?.call(_began[key] ?? 0);
    if (upsWait.isNotEmpty) await connections.apart(() => upsWait.removeAt(0));
    if (!kept.containsKey(key)) {
      final from = _began[key] ?? 0;
      if (cutsAfter.isNotEmpty) {
        final after = cutsAfter.removeAt(0);
        up += after;
        _began[key] = from + after;
        away = goesWithNextCut;
        throw const wire.ServerpodClientNetworkException('It was cut');
      }
      up += bytes.length - from;
      _began.remove(key);
      if (never case (name: final refused, :final why) when refused == name) {
        throw asRefused(
          wire.AgentException(kind: wire.AgentErrorKind.invalid, message: why),
        );
      }
      kept[key] = bytes;
    }
    return '20261226T150000.000Z-k$key-$name';
  }

  /// The picture [id] names, as it keeps it; refused, as Ruddr's server does,
  /// where it keeps it no more.
  Uint8List _named(String id) =>
      kept[pictureKeyOf(id)] ??
      (throw asRefused(
        wire.AgentException(
          kind: wire.AgentErrorKind.notFound,
          message: pictureGone(id),
        ),
      ));

  @override
  Future<Picture> readPicture(
    String id,
    PictureOfYours at, {
    PictureRoom? room,
  }) async {
    final whole = _named(id);
    if (downsWait.isNotEmpty) await downsWait.removeAt(0);
    final size = imageSizeOf(whole);
    final smaller =
        room != null &&
        size != null &&
        size.width > room.width &&
        size.height > room.height;
    final bytes = smaller ? drawn! : whole;
    down += bytes.length;
    return (bytes: bytes, whole: size);
  }

  @override
  Future<bool> sendToChat(
    int chatId,
    String text, {
    List<wire.ChatImage> images = const [],
    bool keepsDraft = false,
    List<wire.MessageChip>? chips,
    String? sendId,
    bool stopsLoop = false,
  }) async {
    final pictures = [
      for (final image in images)
        switch (image.id) {
          final id? => _named(id),
          null => Uint8List.sublistView(image.bytes),
        },
    ];
    for (final image in images) {
      up += image.bytes.lengthInBytes;
    }
    got.add((text: text, pictures: pictures));
    return false;
  }
}
