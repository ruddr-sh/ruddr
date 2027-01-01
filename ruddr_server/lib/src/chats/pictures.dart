import 'dart:async';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:pool/pool.dart';
import 'package:ruddr_client/pictures.dart';

import '../generated/protocol.dart';
import '../server_clock.dart';
import 'chat_images.dart';
import 'picture_drawing.dart';

/// The pictures you send, on their way up and down (S795; SPEC §12.2): each
/// goes up once and as it is, known by its bytes, and comes down no bigger
/// than it's drawn. [ChatImages] keeps them.
///
/// **Up.** [begin] says what the server has of one before any of it goes:
/// all of it, wherever it's held, or what came before its connection was
/// cut, which waits in [_coming] under its key, a day at most
/// ([dropComing]). [take] takes the rest, and once it's whole, its bytes
/// what its key says, it's among your drafts' pictures.
///
/// **Down.** [read] gives one whole, or drawn for the room it stands in
/// ([PictureDrawing]). Nothing drawn is kept: each device keeps what it
/// read, by the picture's key.
final class Pictures {
  Pictures(this._images, {DateTime Function()? now}) : _now = now ?? serverNow;

  final ChatImages _images;
  final DateTime Function() _now;

  /// How long what came of a picture stays, for the rest of it.
  static const unfinishedFor = Duration(days: 1);

  /// How long a connection may bring nothing of a picture before it counts
  /// as cut, with what came: longer than the app waits, so it's the app that
  /// ends a live one. No picture has a time for the whole of it: a slow
  /// connection brings it in minutes.
  static const silentFor = Duration(minutes: 1);

  /// The call that takes each picture's bytes now, by its key: one that
  /// begins again takes over from one whose connection is dead.
  final _taking = <String, Object>{};

  /// One picture is drawn at a time: a photo's pixels take some 100 MB, and
  /// a device that opens a chat asks for several at once.
  final _drawing = Pool(1);

  /// Where the pictures not whole yet are, each under its key.
  String get _coming => '${_images.directory}/coming';

  File _partOf(String key) => File('$_coming/$key');

  /// What the server has of the picture with [key], of [size] bytes, that
  /// you put up as [name]: its id, or how much of it came.
  ///
  /// Throws [AgentException] `invalid` for one over the limit, or a [key]
  /// that isn't one.
  PictureUp begin(String name, String key, int size) {
    if (!isPictureKey(key) || size <= 0) {
      throw AgentException(
        kind: AgentErrorKind.invalid,
        message: 'image $name has no key or no bytes',
      );
    }
    ChatImages.checkSize(name, size);
    if (_images.heldAs(name, key: key, size: size) case final id?) {
      return PictureUp(id: id, got: size);
    }
    final part = _partOf(key);
    final got = part.existsSync() ? part.lengthSync() : 0;
    // A whole one whose end was never told is taken again.
    return PictureUp(got: got < size ? got : 0);
  }

  /// Takes [bytes], the picture's from its byte [from] on, as they come, and
  /// answers as [begin] does, once they end, or nothing of them came for
  /// [silentFor]: its id when it's whole, else how much is there. It hears
  /// all of [bytes] whatever it says, as a caller still sending reads no
  /// answer.
  ///
  /// Throws [AgentException] `invalid` as [begin] does, and for one that
  /// isn't a picture the agents read, told by its first bytes; `failed` for
  /// one whose bytes aren't what [key] says.
  Future<PictureUp> take(
    String name,
    String key,
    int size,
    int from,
    Stream<List<int>> bytes,
  ) async {
    final parts = StreamIterator(bytes.timeout(silentFor));
    try {
      return await _take(name, key, size, from, parts);
    } finally {
      await _hear(parts);
    }
  }

  Future<PictureUp> _take(
    String name,
    String key,
    int size,
    int from,
    StreamIterator<List<int>> parts,
  ) async {
    final up = begin(name, key, size);
    if (up.id != null || from < 0 || from > up.got) return up;
    final turn = _taking[key] = Object();
    bool takes() => identical(_taking[key], turn);
    final part = _partOf(key);
    try {
      final at = await _write(part, name, size, from, parts, takes);
      final whole = at == size && takes() && await keyOf(part.path) == key;
      if (takes()) {
        if (whole) {
          return PictureUp(
            id: _images.takeUp(part.path, name: name, key: key),
            got: size,
          );
        }
        if (at == size) throw _notItself(name);
      }
    } on Exception {
      if (takes() && part.existsSync()) part.deleteSync();
      rethrow;
    } finally {
      if (takes()) _taking.remove(key);
    }
    // Cut, or begun again on another connection meanwhile.
    await _hear(parts);
    return begin(name, key, size);
  }

  /// Writes [parts] in [part], after its first [from] bytes, while this call
  /// [takes] them: how much of the picture is there then. A connection
  /// that's cut leaves what came.
  Future<int> _write(
    File part,
    String name,
    int size,
    int from,
    StreamIterator<List<int>> parts,
    bool Function() takes,
  ) async {
    part.parent.createSync(recursive: true);
    final file = part.openSync(mode: FileMode.append);
    var at = from;
    var told = from >= ChatImages.tellingBytes;
    try {
      file
        ..truncateSync(from)
        ..setPositionSync(from);
      while (await _next(parts) && takes()) {
        final some = parts.current;
        if (at + some.length > size) throw _notItself(name);
        file.writeFromSync(some);
        at += some.length;
        if (told || at < ChatImages.tellingBytes && at < size) continue;
        ChatImages.checkFormat(name, _headOf(part));
        told = true;
      }
      if (takes()) file.flushSync();
    } finally {
      file.closeSync();
    }
    if (takes()) part.setLastModifiedSync(_now());
    return at;
  }

  static Uint8List _headOf(File file) {
    final head = file.openSync();
    try {
      return head.readSync(ChatImages.tellingBytes);
    } finally {
      head.closeSync();
    }
  }

  /// Whether more of [parts] came: none once their connection is cut, or
  /// brought nothing for [silentFor].
  static Future<bool> _next(StreamIterator<List<int>> parts) async {
    try {
      return await parts.moveNext();
    } on IOException {
      return false;
    } on TimeoutException {
      return false;
    }
  }

  static Future<void> _hear(StreamIterator<List<int>> parts) async {
    while (await _next(parts)) {}
  }

  /// The key of the file at [path], read aside.
  static Future<String> keyOf(String path) =>
      Isolate.run(() => pictureKey(File(path).readAsBytesSync()));

  static AgentException _notItself(String name) => AgentException(
    kind: AgentErrorKind.failed,
    message: 'image $name didn\'t come as it was sent',
  );

  /// The picture [id] of [folder], or wherever it's held ([ChatImages.findIn]):
  /// its file as it is, or no bigger than what covers [width] by [height],
  /// in pixels.
  ///
  /// Throws [AgentException] `notFound`.
  Future<PictureDrawing> read(
    ImageFolder folder,
    String id, {
    int? width,
    int? height,
  }) async {
    final path = await _images.findIn(folder, id);
    try {
      return await _drawing.withResource(
        () => PictureDrawing.of(path, width: width, height: height),
      );
    } on PathNotFoundException {
      throw AgentException(
        kind: AgentErrorKind.notFound,
        message: pictureGone(id),
      );
    }
  }

  /// The picture at [path], which another keeps, as those of words on GitHub
  /// (S1037; GitHubPictures): as it is, or no bigger than what fits inside
  /// [width] by [height], in pixels, in the same turn as [read]'s.
  ///
  /// Throws [PathNotFoundException] for one that's gone.
  Future<PictureDrawing> within(String path, {int? width, int? height}) =>
      _drawing.withResource(
        () => PictureDrawing.of(
          path,
          width: width,
          height: height,
          inside: true,
        ),
      );

  /// Removes what came of the pictures whose rest hasn't for a day
  /// ([unfinishedFor]). Returns how many went.
  int dropComing() {
    final folder = Directory(_coming);
    if (!folder.existsSync()) return 0;
    final since = _now().subtract(unfinishedFor);
    var gone = 0;
    for (final file in folder.listSync(followLinks: false)) {
      if (file is! File || file.lastModifiedSync().isAfter(since)) continue;
      file.deleteSync();
      gone++;
    }
    return gone;
  }
}
