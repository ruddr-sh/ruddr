import 'dart:async';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';
import 'dart:ui' show Size;

import 'package:clock/clock.dart';
import 'package:ruddr_client/pictures.dart';

import '../model/picture.dart';
import 'phone_copy.dart' show Seal;

/// The pictures this device has (A585): those you put in a box here, and
/// those it read, whole or as large as they were drawn. Each is kept by what
/// it holds ([pictureKeyOf]), so that it's the same one in a box, in a
/// message and in a note, on this start and the next, and never crosses your
/// connection twice.
///
/// They rest in [folder], where the system keeps what an app can read again:
/// no backup holds it, and a system short of room may empty it. Over [most]
/// bytes, those not shown for longest go first. A phone's are sealed there
/// ([seal]; A619). With no folder, or while it can't be written, it has
/// those of this run alone.
class DevicePictures {
  DevicePictures({
    this.folder,
    this.most = 256 * 1024 * 1024,
    this.mostHeld = 32 * 1024 * 1024,
    this.seal,
    Clock? clock,
  }) : _clock = clock ?? const Clock();

  final Directory? folder;

  /// What seals each file, as the phone's do; none where they rest as they
  /// are.
  final Future<Seal> Function()? seal;

  /// How many bytes it keeps in its folder at most.
  final int most;

  /// How many it holds in memory at most, to show at once what was just
  /// shown, as a picture in a box as its message goes, or a page's small one
  /// as you scroll back to it ([drawn]).
  final int mostHeld;

  final Clock _clock;

  /// Those held in memory, by the name of each one's file, the last shown
  /// last.
  final _held = <String, Picture>{};

  /// Those whose files say that this run looked at them, by name: once each,
  /// however often it's looked at.
  final _looked = <String>{};

  /// How many bytes its folder holds, at the most: null until it was gone
  /// through in this run, as the first is kept.
  int? _written;

  /// What it's writing, or taking away, one after another.
  Future<void> _writing = Future.value();

  /// Once all it kept or let go so far is so on the disk.
  Future<void> get written => _writing;

  /// The picture [id], large enough for [room], or whole with none: at once
  /// where this run holds it, null where the device doesn't have it.
  FutureOr<Picture?> read(String id, {PictureRoom? room}) {
    final names = [_nameOf(id), if (room != null) _nameOf(id, room)];
    for (final name in names) {
      if (_held.remove(name) case final held?) {
        _lookedAt(name);
        return _held[name] = held;
      }
    }
    final folder = this.folder;
    return folder == null ? null : _readFrom(folder, names);
  }

  Future<Picture?> _readFrom(Directory folder, List<String> names) async {
    for (final name in names) {
      final file = File('${folder.path}/$name');
      try {
        final kept = await file.readAsBytes();
        final picture = switch (await seal?.call()) {
          final seal? => switch (await _apart(seal.opens, kept, name)) {
            final opened? => _pictureIn(opened),
            null => null,
          },
          null => _pictureIn(kept),
        };
        if (picture == null) continue;
        _hold(name, picture);
        _lookedAt(name);
        return picture;
      } on Exception {
        // It isn't here, or the keychain doesn't open.
      }
    }
    return null;
  }

  /// What [act] makes of [bytes], [name]'s, off the interface's isolate, as
  /// a picture is some work to seal or to open.
  static Future<T> _apart<T>(
    Future<T> Function(Uint8List bytes, {required String name}) act,
    Uint8List bytes,
    String name,
  ) => Isolate.run(() => act(bytes, name: name));

  /// The picture in the file [name] is looked at: as the one last shown, it
  /// goes last.
  void _lookedAt(String name) {
    final folder = this.folder;
    if (folder == null || !_looked.add(name)) return;
    final now = _clock.now();
    _next(() => File('${folder.path}/$name').setLastModified(now));
  }

  /// Keeps [picture], [id]'s, as read for [room], or whole with none; in memory
  /// alone where it doesn't [rests] here, as one that may be another at its
  /// address on GitHub by the next start (A813).
  void keep(
    String id,
    Picture picture, {
    PictureRoom? room,
    bool rests = true,
  }) {
    final name = _nameOf(id, room);
    _hold(name, picture);
    final folder = this.folder;
    if (folder == null || !rests) return;
    final now = _clock.now();
    _next(() async {
      await folder.create(recursive: true);
      final file = File('${folder.path}/$name');
      final beside = File('${file.path}.new');
      final clear = _fileOf(picture);
      final bytes = switch (await seal?.call()) {
        final seal? => await _apart(seal.seals, clear, name),
        null => clear,
      };
      await beside.writeAsBytes(bytes, flush: true);
      await beside.setLastModified(now);
      await beside.rename(file.path);
      // One written over counts twice until they're gone through again.
      _written = (_written ?? most) + bytes.length;
      if (_written! > most) await _makeRoom(folder, besides: file.path);
    });
  }

  /// Lets go of all of them, as this device's pairing ends.
  void forget() {
    _forgotten++;
    _held.clear();
    _looked.clear();
    if (folder case final folder?) {
      _next(() => folder.delete(recursive: true));
    }
  }

  void _next(Future<void> Function() act) =>
      _writing = _writing.then((_) => _quietly(act));

  /// Does [act]; a disk that can't be written keeps none.
  static Future<void> _quietly(Future<void> Function() act) async {
    try {
      await act();
    } on Exception {
      // As with no folder, or with a keychain that doesn't open.
    }
  }

  /// How often it let go of them all ([forget]).
  var _forgotten = 0;

  /// The small picture the server draws of [name], as a page's version or an
  /// artifact: at once where this run holds it, else as [ask] brings it, null
  /// where the server draws none. Whoever shows it has it for as long, and says
  /// as it no longer does ([left]): from then on it's held in memory as yours
  /// are, within [mostHeld], those left longest ago going first (A729). None of
  /// these is written to the device.
  ({FutureOr<Uint8List?> bytes, void Function() left}) drawn(
    String name,
    Future<Uint8List?> Function() ask,
  ) {
    final held = 'drawn $name';
    final pairing = _forgotten;
    var bytes = _held[held]?.bytes;
    var shows = true;
    void hold() {
      if (bytes case final bytes? when pairing == _forgotten) {
        _hold(held, (bytes: bytes, whole: null));
      }
    }

    return (
      bytes:
          bytes ??
          ask().then((came) {
            bytes = came;
            if (!shows) hold();
            return came;
          }),
      left: () {
        shows = false;
        hold();
      },
    );
  }

  void _hold(String name, Picture picture) {
    _held
      ..remove(name)
      ..[name] = picture;
    var bytes = _held.values.fold(0, (sum, each) => sum + each.bytes.length);
    while (bytes > mostHeld) {
      final oldest = _held.keys.first;
      bytes -= _held.remove(oldest)!.bytes.length;
    }
  }

  /// Takes away those not shown for longest until the rest fit in [most],
  /// but the one just kept, at [besides].
  Future<void> _makeRoom(Directory folder, {required String besides}) async {
    final files = [
      await for (final each in folder.list())
        if (each is File) (file: each, stat: await each.stat()),
    ];
    var bytes = files.fold(0, (sum, each) => sum + each.stat.size);
    files.sort((a, b) => a.stat.modified.compareTo(b.stat.modified));
    for (final (:file, :stat) in files) {
      if (bytes <= most) break;
      if (file.path == besides) continue;
      await file.delete();
      bytes -= stat.size;
    }
    _written = bytes;
  }

  /// The name of the file [id]'s picture is in, as large as [room], or whole:
  /// by its bytes' key, else by a key of its id, which names the bytes of one
  /// from before keys.
  static String _nameOf(String id, [PictureRoom? room]) {
    final key = pictureKeyOf(id) ?? 'i${pictureKey(id.codeUnits)}';
    return room == null ? key : '$key-${room.width}x${room.height}';
  }

  /// [picture] as its file has it: how wide and how high the whole one is,
  /// four bytes each, none told as 0, then its bytes.
  static Uint8List _fileOf(Picture picture) {
    final file = Uint8List(8 + picture.bytes.length)..setAll(8, picture.bytes);
    ByteData.sublistView(file)
      ..setUint32(0, picture.whole?.width.toInt() ?? 0)
      ..setUint32(4, picture.whole?.height.toInt() ?? 0);
    return file;
  }

  static Picture? _pictureIn(Uint8List file) {
    if (file.length <= 8) return null;
    final head = ByteData.sublistView(file, 0, 8);
    final (width, height) = (head.getUint32(0), head.getUint32(4));
    return (
      bytes: Uint8List.sublistView(file, 8),
      whole: width == 0 || height == 0
          ? null
          : Size(width.toDouble(), height.toDouble()),
    );
  }
}
