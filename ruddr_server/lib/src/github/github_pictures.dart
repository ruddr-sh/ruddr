import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart' show sha256;
import 'package:ruddr_client/pictures.dart' show isSvg, largestPicture, svgHead;
import 'package:ruddr_client/words_on_github.dart';

import '../chats/chat_images.dart' show ChatImages;
import '../chats/pictures.dart' show Pictures;
import '../generated/protocol.dart';
import '../machine/disk_writes.dart';
import '../refusals.dart';
import '../server_clock.dart';
import 'drawn_words.dart';
import 'github_client.dart';

/// A picture of words on GitHub, as it's kept: its file's [path], its [key], what
/// its bytes are known by, and whether it [lasts] ([DrawnWords.lasts]).
typedef KeptPicture = ({String path, String key, bool lasts});

/// The pictures in the words people write on GitHub (S1037; github.md, *GitHub's
/// words*): an issue's, a PR's and a comment's, each read from GitHub as a device
/// first shows it, and kept on this computer.
///
/// **Whose address is asked.** Words name a picture by an address of anybody's. It
/// says which picture is meant, and is never asked itself: GitHub draws those words
/// ([GitHubClient.drawn]) with addresses of its own hosts, and that's where each
/// picture is read, with no token. One question names all the pictures of the same
/// words, for as long as GitHub's addresses last ([DrawnWords.until]).
///
/// **What's kept,** apart from the images that agents are given (ChatImages), as
/// it's nobody's but GitHub's, may be an SVG, and no backup holds it: in
/// [directory], under its repository and the issue or PR it stands in, each named
/// by the address its words have and its key. One put up on GitHub never changes.
/// Another site's may, so it's read again once GitHub says that it holds no more,
/// and stands as it was while GitHub can't be reached.
///
/// **When it goes:** with the copy's issue or PR ([drop]), and else once none was
/// shown for a while ([dropUnshown]).
final class GitHubPictures {
  GitHubPictures({
    required this._directory,
    required this.github,
    DateTime Function()? now,
    void Function(String message)? log,
  }) : _now = now ?? serverNow,
       _log = log ?? ((_) {});

  final String _directory;

  /// GitHub as your gh login; null for a server that reads none.
  final GitHubClient? github;

  final DateTime Function() _now;
  final void Function(String message) _log;

  /// How long one that nobody saw stays.
  static const unshownFor = Duration(days: 30);

  static const _cleanEvery = Duration(hours: 1);
  Timer? _cleaning;

  /// The words GitHub drew last, by their path, the oldest first.
  final _drawn = <String, DrawnWords>{};
  static const _drawnKept = 64;

  /// Each question under way, by the path of its words, and each picture's read,
  /// by where it's kept: as many as ask meanwhile share it.
  final _asking = <String, Future<DrawnWords>>{};
  final _reading = <String, Future<KeptPicture>>{};

  var _coming = 0;

  /// Removes the pictures nobody saw for a while, now and every hour.
  void start() {
    Future<void> look() async {
      try {
        final gone = await dropUnshown();
        if (gone > 0) _log('removed $gone pictures nobody saw for a while');
      } on FileSystemException catch (error) {
        _log('could not look for the pictures nobody sees: $error');
      }
    }

    _cleaning = Timer.periodic(_cleanEvery, (_) => unawaited(look()));
    unawaited(look());
  }

  void close() => _cleaning?.cancel();

  /// The picture at [address] in [words], as those have it: the one kept, else
  /// read from GitHub.
  ///
  /// Throws [AgentException] as `PictureCalls.readGitHub` says.
  Future<KeptPicture> read(GitHubWords words, String address) {
    final name =
        '${_folderOf(words.repository, words.number)}/${_idOf(address)}';
    // What `remove` returns is this very read, which would wait on itself.
    return _reading[name] ??= _read(words, address, name).whenComplete(() {
      _reading.remove(name);
    });
  }

  Future<KeptPicture> _read(
    GitHubWords words,
    String address,
    String name,
  ) async {
    final kept = _keptAs(name, address);
    if (kept != null && !kept.isOld) return _shown(kept.picture);
    try {
      return await _readFrom(words, address, name);
    } on AgentException catch (refusal) {
      return switch (refusal.kind) {
        AgentErrorKind.unavailable ||
        AgentErrorKind.failed when kept != null => _shown(kept.picture),
        _ => throw refusal,
      };
    } on FileSystemException catch (error) {
      final full = DiskWrites.fullIn(error);
      if (full == null) rethrow;
      throw DiskWrites.refusal(full: full);
    }
  }

  /// Reads it where GitHub says it is: asked anew, once, where the words as drawn
  /// before don't hold it, as they were edited since, or where GitHub gives
  /// nothing there, as it answers for an address whose minutes are over.
  Future<KeptPicture> _readFrom(
    GitHubWords words,
    String address,
    String name,
  ) async {
    final before = _drawn[words.path];
    var drawn = await _drawnOf(words);
    while (true) {
      final isNew = !identical(drawn, before);
      final place = drawn.placeOf(address);
      if (place != null) {
        try {
          return await _take(place, address, name);
        } on GitHubException catch (error) {
          if (!_isGone(error)) throw _notSent(error);
          if (isNew) {
            throw refusal(
              AgentErrorKind.gone,
              'GitHub has no picture there any more: ${error.message}',
              says: 'GitHub no longer has this picture.',
            );
          }
        }
      } else if (isNew) {
        throw refusal(
          AgentErrorKind.notFound,
          'the words at ${words.path} hold no such picture',
          says: 'This picture is no longer in these words.',
        );
      }
      drawn = await _drawnOf(words, butNot: before);
    }
  }

  /// [words] as GitHub draws them: as it did last while its addresses last, but
  /// for [butNot].
  Future<DrawnWords> _drawnOf(GitHubWords words, {DrawnWords? butNot}) async {
    final path = words.path;
    final held = _drawn[path];
    if (held != null &&
        !identical(held, butNot) &&
        held.until.isAfter(_now())) {
      return held;
    }
    try {
      return await (_asking[path] ??= _ask(path).whenComplete(() {
        _asking.remove(path);
      }));
    } on GitHubException catch (error) {
      throw _refusalOf(error, words);
    }
  }

  Future<DrawnWords> _ask(String path) async {
    final asked = _now();
    final github = this.github;
    if (github == null) {
      throw const GitHubException(
        GitHubFailure.noLogin,
        'this server reads no GitHub',
      );
    }
    final said = await github.drawn(path);
    final drawn = DrawnWords(said['body_html'] as String? ?? '', at: asked);
    _drawn.remove(path);
    _drawn[path] = drawn;
    while (_drawn.length > _drawnKept) {
      _drawn.remove(_drawn.keys.first);
    }
    return drawn;
  }

  /// Keeps the picture GitHub has at [place], [address] in its words, as [name],
  /// in place of the one that was.
  ///
  /// Throws [AgentException] `invalid` for one too large, or that's none.
  Future<KeptPicture> _take(Uri place, String address, String name) async {
    final (:bytes, :length, :holds) = await github!.picture(place);
    final part = File(
      '${File(name).parent.path}/$_part${_now().millisecondsSinceEpoch}-'
      '${_coming++}',
    );
    try {
      await _write(part, bytes, length);
      final key = await Pictures.keyOf(part.path);
      final lasts = DrawnWords.lasts(address);
      final until = _now().add(holds ?? Duration.zero);
      final path = lasts
          ? '$name-k$key'
          : '$name-k$key-u${until.millisecondsSinceEpoch ~/ 1000}';
      final old = _filesOf(name);
      part.renameSync(path);
      for (final file in old) {
        if (file.path != path) file.deleteSync();
      }
      return _shown((path: path, key: key, lasts: lasts));
    } finally {
      if (part.existsSync()) part.deleteSync();
    }
  }

  /// Writes [bytes], a picture's of [length] where it's said, in [part], and
  /// refuses one over [largestPicture], as soon as that's known, and what's no
  /// picture by its first bytes.
  Future<void> _write(
    File part,
    Stream<List<int>> bytes,
    int? length,
  ) async {
    if (length != null && length > largestPicture) {
      unawaited(bytes.listen((_) {}, onError: (_) {}).cancel());
      throw _tooLarge();
    }
    part.parent.createSync(recursive: true);
    final file = part.openSync(mode: FileMode.write);
    try {
      var at = 0;
      await for (final some in bytes) {
        at += some.length;
        if (at > largestPicture) throw _tooLarge();
        file.writeFromSync(some);
      }
      file.setPositionSync(0);
      if (!_isPicture(file.readSync(svgHead))) {
        throw refusal(
          AgentErrorKind.invalid,
          'what GitHub has there is no PNG, JPEG, GIF, WebP or SVG',
          says: 'This isn\'t a picture Ruddr can show.',
        );
      }
    } finally {
      file.closeSync();
    }
  }

  static AgentException _tooLarge() => refusal(
    AgentErrorKind.invalid,
    'the picture is over 20 MB',
    says: 'This picture is over 20 MB.',
  );

  static bool _isPicture(Uint8List head) {
    try {
      ChatImages.checkFormat('the picture', head);
      return true;
    } on AgentException {
      return isSvg(head);
    }
  }

  /// The one kept as [name], and whether it's old, one GitHub said holds no
  /// longer than that; null for none.
  ({KeptPicture picture, bool isOld})? _keptAs(String name, String address) {
    for (final file in _filesOf(name)) {
      final match = _kept.firstMatch(file.path.substring(name.length));
      if (match == null) continue;
      final until = switch (match[2]) {
        final seconds? => DateTime.fromMillisecondsSinceEpoch(
          int.parse(seconds) * 1000,
        ),
        null => null,
      };
      return (
        picture: (path: file.path, key: match[1]!, lasts: until == null),
        isOld: until != null && !until.isAfter(_now()),
      );
    }
    return null;
  }

  /// The files kept as [name], whatever their keys.
  static List<File> _filesOf(String name) {
    final folder = File(name).parent;
    if (!folder.existsSync()) return const [];
    return [
      for (final file in folder.listSync(followLinks: false))
        if (file is File && file.path.startsWith('$name-')) file,
    ];
  }

  /// Notes that a device sees [picture] now ([unshownFor]).
  KeptPicture _shown(KeptPicture picture) {
    File(picture.path).setLastModifiedSync(_now());
    return picture;
  }

  /// Removes the pictures of [repository]'s issues and PRs [numbers], whose copy
  /// goes, as they closed.
  void drop(String repository, Iterable<int> numbers) {
    for (final number in numbers) {
      final folder = Directory(_folderOf(repository, number));
      try {
        if (folder.existsSync()) folder.deleteSync(recursive: true);
      } on FileSystemException catch (error) {
        // It goes once nobody saw it for a while.
        _log('could not remove the pictures of #$number: $error');
      }
    }
  }

  /// Removes the pictures nobody saw for [unshownFor], and what came of one as
  /// the server stopped, with the folders they leave empty. Returns how many
  /// went.
  Future<int> dropUnshown() async {
    final root = Directory(_directory);
    if (!root.existsSync()) return 0;
    final since = _now().subtract(unshownFor);
    final cut = _now().subtract(_cleanEvery);
    var gone = 0;
    final folders = <Directory>[];
    await for (final entity in root.list(recursive: true, followLinks: false)) {
      if (entity is Directory) folders.add(entity);
      if (entity is! File) continue;
      final isPart = entity.uri.pathSegments.last.startsWith(_part);
      final FileStat(:type, :modified) = await entity.stat();
      if (type == FileSystemEntityType.notFound ||
          modified.isAfter(isPart ? cut : since)) {
        continue;
      }
      entity.deleteSync();
      gone++;
    }
    // Each after those in it.
    for (final folder in folders.reversed) {
      if (folder.existsSync() && folder.listSync().isEmpty) folder.deleteSync();
    }
    return gone;
  }

  /// Where the pictures of [repository]'s issue or PR [number] are.
  String _folderOf(String repository, int number) =>
      '$_directory/${repository.toLowerCase()}/$number';

  /// What a picture is named by, for [address] in its words.
  static String _idOf(String address) =>
      '${sha256.convert(utf8.encode(address))}'.substring(0, 20);

  /// What a picture's name has past its address's: its key, and until when it
  /// holds, in seconds, for one that doesn't last.
  static final _kept = RegExp(r'^-k([0-9a-f]{20})(?:-u(\d+))?$');

  /// How the name of one that's coming begins.
  static const _part = 'coming-';

  /// Whether [error] says GitHub has nothing there.
  static bool _isGone(GitHubException error) =>
      error.status == HttpStatus.notFound || error.status == HttpStatus.gone;

  /// What a device is refused with for [error], GitHub's as it was asked for a
  /// picture, and had one there.
  static AgentException _notSent(GitHubException error) {
    final isReached = error.failure != GitHubFailure.unreachable;
    return refusal(
      isReached ? AgentErrorKind.failed : AgentErrorKind.unavailable,
      'GitHub gave no picture: ${error.message}',
      says: isReached ? 'GitHub didn\'t send this picture.' : error.says,
    );
  }

  /// What a device is refused with for [error], GitHub's as it was asked for
  /// [words].
  static AgentException _refusalOf(GitHubException error, GitHubWords words) {
    if (_isGone(error)) {
      return refusal(
        AgentErrorKind.notFound,
        'GitHub has no words at ${words.path}: ${error.message}',
        says: 'These words are no longer on GitHub.',
      );
    }
    return refusal(
      error.failure == GitHubFailure.unreachable
          ? AgentErrorKind.unavailable
          : AgentErrorKind.failed,
      'GitHub gave no words at ${words.path}: ${error.message}',
      says: error.says,
      at: error.until,
    );
  }
}
