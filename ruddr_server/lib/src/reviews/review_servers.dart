import 'dart:async';

import '../languages/language_server.dart';
import '../languages/languages.dart';

/// The language servers the reviews ask (S116; SPEC §27, D15): one for
/// each review, language and folder its head is read in, as a chat's
/// work reads several (S130), made the first time the review needs it,
/// serving the folder of its head and its base's. At most [most] run at
/// once: the least recently used is stopped first, and a new one is given
/// only once every server stopping ended. A review's are stopped as its
/// chat pauses, the app closes it or its agent drops it ([stop]). Each is
/// stopped by its own pid ([LanguageServer.stop]).
final class ReviewServers {
  ReviewServers({
    required this.languages,
    this.most = 3,
    LanguageServer Function(Language language, List<String> folders)? serve,
  }) : _serve =
           serve ??
           ((language, folders) => LspLanguageServer(
             language,
             root: folders.first,
             folders: folders.sublist(1),
           ));

  final Languages languages;

  /// The most servers run at once.
  final int most;

  final LanguageServer Function(Language language, List<String> folders) _serve;

  /// The servers held, by review, language and the folder of its head,
  /// the least recently used first, with the folders each serves.
  final _held =
      <
        (int, String, String),
        ({List<String> folders, LanguageServer server})
      >{};

  /// The stops of the servers no longer held, until each ended.
  final _stopping = <Future<void>>{};

  /// The last [of]'s turn: each takes its turn after the one before.
  Future<void> _turn = Future.value();

  var _closed = false;

  /// The server of the language of the file at [path] for review [review],
  /// serving [root], its head's folder, and [also], as its base's: the
  /// one it has, used now, else a new one, which stops the least recently
  /// used when more than [most] would be held, and is given once every
  /// server stopping ended, so no more than [most] ever run. One serving
  /// other folders, as a review whose base moved, is stopped and made
  /// again. Null for a file of no language, or once [close]d.
  Future<LanguageServer?> of(
    int review,
    String path, {
    required String root,
    List<String> also = const [],
  }) {
    final language = languages.of(path);
    if (language == null || _closed) return Future.value();
    final taken = _turn.then((_) => _take(review, language, [root, ...also]));
    _turn = taken.then<void>((_) {}, onError: (Object _) {});
    return taken;
  }

  Future<LanguageServer?> _take(
    int review,
    Language language,
    List<String> folders,
  ) async {
    if (_closed) return null;
    final key = (review, language.id, folders.first);
    var held = _held.remove(key);
    if (held != null && !_same(held.folders, folders)) {
      unawaited(_stop(held.server));
      held = null;
    }
    if (held != null) {
      _held[key] = held;
    } else {
      held = _held[key] = (folders: folders, server: _serve(language, folders));
      while (_held.length > most) {
        unawaited(_stop(_held.remove(_held.keys.first)!.server));
      }
    }
    // Never more than [most] at once: a server starts at its first call,
    // so it's given once those stopping ended.
    await Future.wait([..._stopping]);
    return _closed ? null : held.server;
  }

  /// The servers review [review] holds now, none made for it.
  List<LanguageServer> heldOf(int review) => [
    for (final MapEntry(key: (held, _, _), :value) in _held.entries)
      if (held == review) value.server,
  ];

  /// Stops review [review]'s servers.
  Future<void> stop(int review) async {
    final keys = [
      for (final key in _held.keys)
        if (key.$1 == review) key,
    ];
    await Future.wait([
      for (final key in keys) _stop(_held.remove(key)!.server),
    ]);
  }

  /// Stops every server, those stopping already waited for, as the server
  /// stops.
  Future<void> close() async {
    _closed = true;
    final held = [..._held.values];
    _held.clear();
    for (final one in held) {
      unawaited(_stop(one.server));
    }
    await Future.wait([..._stopping]);
    await _turn;
  }

  /// Stops [server], kept among those [_stopping] until it ended.
  Future<void> _stop(LanguageServer server) {
    final stopped = server.stop().catchError((Object _) {});
    _stopping.add(stopped);
    unawaited(stopped.whenComplete(() => _stopping.remove(stopped)));
    return stopped;
  }

  static bool _same(List<String> a, List<String> b) {
    if (a.length != b.length) return false;
    for (var at = 0; at < a.length; at++) {
      if (a[at] != b[at]) return false;
    }
    return true;
  }
}
