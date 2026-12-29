import 'dart:async';
import 'dart:io';

import '../kept_by_size.dart';
import '../tells_in_order.dart';
import 'language_server.dart';
import 'languages.dart';

/// A document's code as its language's server reads it: its tokens, the
/// symbols it declares, and the parts of it the server lacks (S198).
typedef CodeRead = ({
  List<CodeToken> tokens,
  List<CodeSymbol> symbols,
  Set<CodePart> lacks,
});

/// The code of the document at [uri] as [server] reads it now, a code
/// read's (S148, S161, S198): its tokens, the symbols it declares, unless
/// [symbols] is false, and the parts it lacks. Symbols its server fails
/// to give are none, [failed] told why, so the tokens it gave stay; it
/// fails as [LanguageServer.tokensOf] does, and once cancelled.
Future<CodeRead> readCode(
  LanguageServer server,
  String uri, {
  bool symbols = true,
  void Function(LspException error)? failed,
}) async {
  final tokens = await server.tokensOf(uri);
  var declared = const <CodeSymbol>[];
  if (symbols) {
    try {
      declared = await server.symbolsOf(uri);
    } on LspCancelled {
      rethrow;
    } on LspException catch (error) {
      failed?.call(error);
    }
  }
  return (tokens: tokens, symbols: declared, lacks: server.lacks);
}

/// The language servers Files and the reviews ask, one pool of them
/// (S161; review-speed/p1, 5; SPEC §27, D15): one for each language and
/// folder it serves, a worktree's top, or the root its language starts it
/// at in it, as each of Serverpod's server packages (L395;
/// [Language.rootIn]), whoever asks, made at its first need. A review's
/// base joins its worktree's server as a folder of its workspace
/// ([asking]'s `also`).
///
/// **Admission.** At most [most] run. A new one starts at once while
/// there's room, or in place of the least recently used with nothing
/// asked of it now, which stops beside it, never waited for. With every
/// one busy, the pool goes one over, and no further: an ask beyond that
/// waits for the first to go idle, which then goes for it.
///
/// **What keeps one.** It stops once nothing was asked of it for [quiet],
/// whatever holds it. Its holders are who asked it, as a chat's review or
/// Files: none stops it by leaving, but a chat's pause stops at once each
/// one only that chat holds ([pause]), and Pause all stops them all, none
/// starting until its hold ends ([pauseAll], [resumeAll]), as the chats it
/// holds say (Pauses.allMoves): meanwhile every ask answers nothing. Each
/// is stopped by its own pid.
///
/// **Code.** A document's tokens and symbols are kept per folder, its
/// generation ([generationOf]), path and version ([codeOf]), so a file
/// read again in a folder that didn't move since is read from memory: the
/// least recently asked go once those read are worth more than [mostRead]
/// characters ([worthOf]), as the review's texts are bounded (S195,
/// [KeptBySize]).
final class LanguageServers {
  LanguageServers({
    required this.languages,
    this.most = 4,
    this.quiet = const Duration(minutes: 10),
    this.mostRead = 32 << 20,
    LanguageServer Function(Language language, String root)? serve,
    Timer Function(Duration after, void Function() then)? timer,
  }) : _serve =
           serve ??
           ((language, root) => LspLanguageServer(language, root: root)),
       _timer = timer ?? Timer.new;

  final Languages languages;

  /// The most servers run at once, but one over while every one is busy.
  final int most;

  /// How long a server runs with nothing asked of it.
  final Duration quiet;

  /// The most documents' code kept, in characters' worth ([worthOf]).
  final int mostRead;

  final LanguageServer Function(Language language, String root) _serve;
  final Timer Function(Duration after, void Function() then) _timer;

  /// The servers held, by their language's id and the root each is
  /// started at ([Language.rootIn]), the least recently used first.
  final _held = <(String, String), _Held>{};

  /// The stops of the servers no longer held, until each ended.
  final _stopping = <Future<void>>{};

  /// Each time a server goes idle, for an ask waiting for room.
  final _idled = TellsInOrder<void>();

  /// Each folder's moves told ([moved]), by its path.
  final _moves = <String, int>{};

  /// The code kept, read and being read, counted by its worth.
  late final _codes = KeptBySize<_CodeKey, _SharedCode>(most: mostRead);

  var _pausedAll = false;
  var _closed = false;

  /// What [ask] asks of the server of [path]'s language serving [folder],
  /// held from then on by [holder], with [also] in its workspace too: the
  /// one running, else one started, admitted as the class says. Its quiet
  /// starts again once the ask ends. Null for a file of no language, while
  /// Pause all holds, or once [close]d.
  ///
  /// Throws what [ask] throws, as [LspException] once its server stopped.
  Future<T?> asking<T>(
    String folder,
    String path,
    Future<T> Function(LanguageServer server) ask, {
    required String holder,
    List<String> also = const [],
  }) async {
    final language = languages.of(path);
    if (language == null) return null;
    final held = await _take(language, folder, path);
    if (held == null) return null;
    try {
      held.holders.add(holder);
      for (final folder in also) {
        await held.server.serveFolder(folder);
      }
      return await ask(held.server);
    } finally {
      _rest(held);
    }
  }

  /// The symbols whose names match [words] (S198; Go to) in the
  /// workspaces of the servers serving [folder] whose process runs, held
  /// from then on by [holder], each server's in its order, a server
  /// asked after another: none is started for it, so a language none of
  /// whose files was asked of finds none. A server that can't answer
  /// gives none, and [failed] is told why. None while Pause all holds, or
  /// once [close]d; given up once [cancel] is cancelled, failing with
  /// [LspCancelled].
  Future<List<CodeFound>> symbolsNamed(
    String folder,
    String words, {
    required String holder,
    LspCancel? cancel,
    void Function(LspException error)? failed,
  }) async {
    final found = <CodeFound>[];
    for (final MapEntry(:key, value: held) in [..._held.entries]) {
      if (_closed || _pausedAll) return const [];
      if (held.folder != folder || held.server.pid == null) continue;
      if (!identical(_held[key], held)) continue;
      // The most recently used now.
      _held
        ..remove(key)
        ..[key] = held;
      held.take();
      try {
        held.holders.add(holder);
        found.addAll(await held.server.symbolsNamed(words, cancel: cancel));
      } on LspCancelled {
        rethrow;
      } on LspException catch (error) {
        failed?.call(error);
      } finally {
        _rest(held);
      }
    }
    return found;
  }

  /// The servers held whose process runs, by its pid: the folder each
  /// serves (S163; machine.md, Server and hc's parts).
  Map<int, String> get running => {
    for (final held in _held.values) ?held.server.pid: held.folder,
  };

  /// The servers serving [folder] now, none started for it.
  List<LanguageServer> serving(String folder) => [
    for (final held in _held.values)
      if (held.folder == folder) held.server,
  ];

  /// No server serves [folder] any more, as a review's base going: each
  /// document open in it closes, and it leaves each workspace it joined
  /// ([asking]'s `also`).
  Future<void> leave(String folder) async {
    for (final held in [..._held.values]) {
      final server = held.server;
      for (final uri in [...server.opened]) {
        if (Uri.parse(uri).toFilePath().startsWith('$folder/')) {
          await server.close(uri);
        }
      }
      await server.leaveFolder(folder);
    }
  }

  /// Whether Pause all holds ([pauseAll]): every ask answers nothing.
  bool get pausedAll => _pausedAll;

  /// [folder] moved, as a head moving or a file written there: the code
  /// kept of its documents is read again at its next need.
  void moved(String folder) => _moves[folder] = (_moves[folder] ?? 0) + 1;

  /// The generation of the file at [path] in [folder]: its moves told,
  /// and when each of its language's configuration files in the file's
  /// folder or one above it, up to [folder], was last written, so one
  /// moving reads the code kept again.
  String generationOf(String folder, String path) {
    final language = languages.of(path);
    final stamps = <String>[];
    if (language != null && language.configuration.isNotEmpty) {
      var dir = path.contains('/')
          ? path.substring(0, path.lastIndexOf('/'))
          : '';
      while (true) {
        final at = dir.isEmpty ? folder : '$folder/$dir';
        for (final name in language.configuration) {
          final stat = FileStat.statSync('$at/$name');
          if (stat.type != FileSystemEntityType.notFound) {
            stamps.add('$dir/$name@${stat.modified.microsecondsSinceEpoch}');
          }
        }
        if (dir.isEmpty) break;
        dir = dir.contains('/') ? dir.substring(0, dir.lastIndexOf('/')) : '';
      }
    }
    return [_moves[folder] ?? 0, ...stamps].join(' ');
  }

  /// The code of the file at [path] in [folder] whose version is
  /// [version] (its blob, or Files' hash), its symbols too with [symbols]:
  /// kept while [folder]'s generation for it stays ([generationOf]), else
  /// what [read] reads now, as a document's turn in its server, kept for
  /// the next need. None is kept for a read that answers null or throws,
  /// read again next time.
  ///
  /// A read under way is every asker's of the same code, each [current]
  /// to its own: it's current, as [read] is told, while any of them is,
  /// so an asker whose own moved on never takes it from one that's
  /// current (S185). An asker with none is always current.
  Future<CodeRead?> codeOf(
    String folder,
    String path,
    String version, {
    bool symbols = true,
    bool Function()? current,
    required Future<CodeRead?> Function(bool Function() current) read,
  }) {
    final key = (
      folder: folder,
      generation: generationOf(folder, path),
      path: path,
      version: version,
      symbols: symbols,
    );
    final asker = current ?? () => true;
    if (_codes.asked(key) case final kept?) {
      kept.askers?.add(asker);
      return kept.code;
    }
    final shared = _SharedCode([asker]);
    final reading = shared.code = read(shared.current);
    // Its askers are let go once it's read, however it ends.
    final ended = reading.whenComplete(() => shared.askers = null);
    _codes.keep(
      key,
      shared,
      ended.then((code) => code == null ? null : worthOf(code)),
    );
    return reading;
  }

  /// What [code] holds in memory, in characters' worth, as the review's
  /// texts are counted ([BlobTexts]): [readWorth] for its read, kept by
  /// its key, [tokenWorth] for each token, and [symbolWorth] for each
  /// symbol, its children's too, beside its name's characters. A read of
  /// no tokens and no symbols weighs [readWorth].
  static int worthOf(CodeRead code) {
    var worth = readWorth + code.tokens.length * tokenWorth;
    void add(List<CodeSymbol> symbols) {
      for (final symbol in symbols) {
        worth += symbolWorth + symbol.name.length;
        add(symbol.children);
      }
    }

    add(code.symbols);
    return worth;
  }

  /// What a read holds beside its tokens and symbols: its key's four
  /// strings (its folder, generation, path and blob), its record, its
  /// read, its lists and its places in the pool, at about 512 bytes on the
  /// 64-bit VM.
  static const readWorth = 512;

  /// What a token holds, with its modifiers and its place in its list, as
  /// S188's heap snapshot weighed 367k of them: 102 bytes each, and 8 for
  /// its place.
  static const tokenWorth = 112;

  /// What a symbol holds beside its name, its spans and its list of
  /// children, as the same snapshot weighed 6.8k of them: 284 bytes each.
  static const symbolWorth = 288;

  /// [holder] holds no server now (S161; review.md: pausing the chat gives
  /// back the memory), as a chat that paused: each it alone held stops at
  /// once, what's asked of it failing.
  Future<void> pause(String holder) => Future.wait([
    for (final held in [..._held.values])
      if (held.holders.remove(holder) && held.holders.isEmpty) _evict(held),
  ]);

  /// [holder] holds no server now, as Files left: none stops for it.
  void release(String holder) {
    for (final held in _held.values) {
      held.holders.remove(holder);
    }
  }

  /// Pause all holds: every server stops at once, one starting as soon as
  /// it's up, and none starts until [resumeAll]; meanwhile every ask
  /// answers nothing.
  Future<void> pauseAll() async {
    _pausedAll = true;
    final all = [..._held.values];
    // Those waiting for room give up.
    if (!_idled.isClosed) _idled.add(null);
    await Future.wait([for (final held in all) _evict(held)]);
  }

  /// Pause all's hold ended, by Resume all or the last chat it held
  /// resuming on its own: the next ask starts its server as usual.
  void resumeAll() => _pausedAll = false;

  /// Stops every server, those stopping already waited for, as the server
  /// stops.
  Future<void> close() async {
    _closed = true;
    if (!_idled.isClosed) _idled.add(null);
    await Future.wait([
      for (final held in [..._held.values]) _evict(held),
    ]);
    await Future.wait([..._stopping]);
    if (!_idled.isClosed) await _idled.close();
  }

  /// The server of [language] serving [folder] at its root for [path]
  /// ([Language.rootIn]), as Serverpod's at the package holding the file,
  /// held for an ask, which [_rest] lets go of: as the class's admission
  /// says.
  Future<_Held?> _take(Language language, String folder, String path) async {
    final root = language.rootIn(folder, path);
    final key = (language.id, root);
    while (true) {
      if (_closed || _pausedAll) return null;
      if (_held.remove(key) case final held?) {
        // The most recently used now.
        _held[key] = held;
        return held..take();
      }
      if (_held.length >= most) {
        for (final idle in [
          for (final held in _held.values)
            if (held.busy == 0) held,
        ]) {
          if (_held.length < most) break;
          unawaited(_evict(idle));
        }
      }
      // Room, or every one busy and the pool not over yet: one over.
      if (_held.length <= most) {
        final held = _held[key] = _Held(key, folder, _serve(language, root));
        return held..take();
      }
      await _idled.stream.first;
    }
  }

  /// [held]'s ask ended: once none is under way, its quiet starts, and an
  /// ask waiting for room is told.
  void _rest(_Held held) {
    if (--held.busy > 0) return;
    if (identical(_held[held.key], held)) {
      held.quiet = _timer(quiet, () {
        if (held.busy == 0 && identical(_held[held.key], held)) {
          unawaited(_evict(held));
        }
      });
    }
    if (!_idled.isClosed) _idled.add(null);
  }

  /// Stops [held]'s server, no longer held, by its pid, kept among those
  /// [_stopping] until it ended.
  Future<void> _evict(_Held held) {
    if (identical(_held[held.key], held)) _held.remove(held.key);
    held.quiet?.cancel();
    final stopped = held.server.stop().catchError((Object _) {});
    _stopping.add(stopped);
    unawaited(stopped.whenComplete(() => _stopping.remove(stopped)));
    return stopped;
  }
}

/// A server the pool holds: who held it, and how many asks it has under
/// way, its quiet waiting while none has.
final class _Held {
  _Held(this.key, this.folder, this.server);

  final (String, String) key;

  /// The folder it serves, a worktree's top, its root at or under it.
  final String folder;
  final LanguageServer server;
  final holders = <String>{};
  var busy = 0;
  Timer? quiet;

  void take() {
    busy++;
    quiet?.cancel();
    quiet = null;
  }
}

/// What a document's code is kept by.
/// A read of code [LanguageServers.codeOf] shares among its askers, and
/// keeps once read.
final class _SharedCode {
  _SharedCode(this.askers);

  /// Whether each asker is current still, while it's read; none once it
  /// was.
  List<bool Function()>? askers;

  /// Its read, under way or done.
  late final Future<CodeRead?> code;

  /// Whether any of its askers is current, as its server takes its text.
  bool current() => askers?.any((current) => current()) ?? true;
}

typedef _CodeKey = ({
  String folder,
  String generation,
  String path,
  String version,
  bool symbols,
});
