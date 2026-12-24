import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:archive/archive.dart' show ArchiveException, TarDecoder;
import 'package:crypto/crypto.dart' show sha256, sha512;
import 'package:http/http.dart' as http;

import '../machine/copy_tree.dart';
import '../serial.dart';
import 'grok_reader.dart';

/// Cursor's SDK, which Grok's reader runs on (GrokReader; other-agents.md,
/// grok/p2 B), fetched from npm on the machine that has Grok (S575). Its
/// licence lets nobody else hand out copies, so no build of Ruddr carries
/// it: npm is how its maker gives it out.
///
/// It's the packages [lock] names, npm's lock beside the reader, but the
/// optional ones, which hold the SDK's native programs, none of them the
/// reader's. Each comes from the address the lock names, is checked against
/// the lock's `integrity` before anything of it is unpacked, and goes into
/// `<folder>/<the lock's SHA-256>/`, beside a module of Ruddr's own,
/// [entryName], that gives the SDK to the reader. That folder goes in whole
/// or not at all. Nothing in a package runs, and neither npm nor a Node
/// takes part.
///
/// The server's goes in its data folder, beside `grok/`, which an install or
/// an update of Ruddr replaces whole: the same lock finds its SDK there, and
/// another fetches its own ([clearsOld]). The first update to a server that
/// fetches it keeps the one the server before it came with
/// ([keepInstalled]). The tests', the CI's and the live
/// tools' goes in your caches ([GrokSdk.inCaches]), once for all your
/// checkouts.
///
/// One fetch runs at a time, however many ask ([get]), another process's on
/// the same [folder] included. One that failed is tried again by itself,
/// after a [_pause] that grows, and at once when a Grok chat is read.
final class GrokSdk {
  GrokSdk({
    required this.lock,
    required this.folder,
    this.clearsOld = false,
    this.answersWithin = const Duration(seconds: 30),
    Duration Function(int failures)? pause,
    Timer Function(Duration after, void Function() then)? timer,
    void Function(String message)? log,
  }) : _pause = pause ?? pauseAfter,
       _timer = timer ?? Timer.new,
       _log = log ?? ((_) {});

  /// The one of the reader beside this server's sources, in your caches, as
  /// build_iroh.sh keeps iroh's library: `ruddr/grok-sdk/`.
  factory GrokSdk.inCaches({void Function(String message)? log}) {
    final environment = Platform.environment;
    final caches = switch (environment['XDG_CACHE_HOME']) {
      _ when Platform.isMacOS => '${environment['HOME']}/Library/Caches',
      final named? when named.isNotEmpty => named,
      _ => '${environment['HOME']}/.cache',
    };
    return GrokSdk(
      lock: lockHere(),
      folder: '$caches/ruddr/grok-sdk',
      log: log,
    );
  }

  /// Keeps the SDK a server from before S575 came with, which npm had put
  /// beside the reader in [dataFolder]'s `grok/`, by the lock there: copied
  /// to where that lock's is looked for, before an update replaces `grok/`
  /// whole, so Grok's chats are read on with nothing fetched. Nothing where
  /// `grok/` holds none. One that can't be kept whole is left, said in
  /// [log], and comes from npm.
  static Future<void> keepInstalled(
    String dataFolder, {
    void Function(String message)? log,
  }) async {
    final installed = '$dataFolder/grok';
    if (!await Directory('$installed/node_modules').exists()) return;
    final sdk = GrokSdk(
      lock: '$installed/package-lock.json',
      folder: '$dataFolder/grok-sdk',
      log: log,
    );
    try {
      await sdk._changes.run(() => sdk._alone(() => sdk._keep(installed)));
    } on Object catch (error) {
      sdk._log(
        'Cursor\'s SDK stays with the server before this one, and comes from '
        'npm: ${_saying(error)}',
      );
    } finally {
      await sdk.close();
    }
  }

  /// This process's, which each reader runs on unless it's given another:
  /// the server's, set as it starts, or a test's; none before.
  static GrokSdk? here;

  /// The lock beside the reader of this server's sources.
  static String lockHere() =>
      '${File(GrokReader.scriptHere()).parent.path}/package-lock.json';

  /// The module of Ruddr's own in the SDK's folder, by which the reader
  /// takes the SDK as Node finds it from there (`grok/sdk.mjs`).
  static const entryName = 'sdk.mjs';

  /// npm's lock of the packages, `grok/package-lock.json`, read afresh each
  /// time, as an update of Ruddr replaces it.
  final String lock;

  /// The folder of each lock's SDK, by its hash.
  final String folder;

  /// Whether the SDK of another lock goes from [folder] once this lock's is
  /// here and nothing reads from it ([reading]): the server's own folder,
  /// never the caches, which your checkouts share.
  final bool clearsOld;

  /// How long the registry may take to answer, or to go on with an answer.
  final Duration answersWithin;

  final Duration Function(int failures) _pause;
  final Timer Function(Duration after, void Function() then) _timer;
  final void Function(String message) _log;

  /// The pause after the [failures]th failure in a row: a minute, doubled
  /// at each, an hour at most.
  static Duration pauseAfter(int failures) =>
      Duration(minutes: failures > 6 ? 60 : 1 << (failures - 1));

  /// Whether this machine needs it: Grok is on it ([start]), or a Grok chat
  /// was read.
  bool get wanted => _wanted;
  var _wanted = false;
  var _closed = false;

  /// The try under way, why the last one failed, and the one to come by
  /// itself, with how many of those failed in a row.
  Future<String>? _trying;
  GrokSdkException? _failure;
  Timer? _again;
  var _failures = 0;
  var _nextTry = Completer<void>();
  http.Client? _client;

  /// The changes of [folder], one at a time.
  final _changes = Serial('Cursor SDK folder');

  /// How many readers run from each SDK's folder.
  final _readers = <String, int>{};

  /// Each time a try brought it: what was read of no Grok chat meanwhile
  /// can be read now.
  Stream<void> get came => _came.stream;
  final _came = StreamController<void>.broadcast();

  /// Why the last try failed; null before one did, and once it came.
  GrokSdkException? get failure => _failure;

  /// The folder of the SDK [lock] names; null while it isn't here.
  String? get ready {
    final List<int> bytes;
    try {
      bytes = File(lock).readAsBytesSync();
    } on FileSystemException {
      return null;
    }
    final at = _folderOf(bytes);
    return Directory(at).existsSync() ? at : null;
  }

  String _folderOf(List<int> lock) => '$folder/${sha256.convert(lock)}';

  /// Fetches it by itself from now on, as Grok is on this machine
  /// (GrokSdkHere.follow): at once when it isn't here, then after each
  /// [_pause] until it is.
  void start() {
    if (_wanted || _closed) return;
    _wanted = true;
    if (ready == null) {
      get().ignore();
    } else {
      _clear();
    }
  }

  /// The SDK's folder, fetched first when it isn't here: at once, by the try
  /// under way when there is one.
  ///
  /// Throws [GrokSdkException] when that try fails.
  Future<String> get() {
    if (ready case final at?) return Future.value(at);
    _wanted = true;
    return _trying ??= _try().whenComplete(() => _trying = null);
  }

  /// Once the next try begins, by itself or for a read: after one that
  /// failed.
  Future<void> get nextTry => _nextTry.future;

  /// Marks a reader running from the SDK in [at], so it stays there until
  /// the call it returns.
  void Function() reading(String at) {
    _readers.update(at, (count) => count + 1, ifAbsent: () => 1);
    var ended = false;
    return () {
      if (ended) return;
      ended = true;
      if (_readers.update(at, (count) => count - 1) > 0) return;
      _readers.remove(at);
      if (at != ready) _clear();
    };
  }

  /// Stops the try under way, which leaves nothing of it, and those to come.
  Future<void> close() async {
    _closed = true;
    _again?.cancel();
    _client?.close();
    await _changes.idle;
    await _came.close();
  }

  Future<String> _try() async {
    final begins = _nextTry;
    _nextTry = Completer();
    begins.complete();
    try {
      final at = await _changes.run(() => _alone(_fetch));
      _failure = null;
      _failures = 0;
      _again?.cancel();
      _again = null;
      _clear();
      if (!_closed) _came.add(null);
      return at;
    } on Object catch (error) {
      final failed = _saying(error);
      if (!_closed && '$failed' != '$_failure') {
        _log('Cursor\'s SDK didn\'t come: $failed');
      }
      _failure = failed;
      _tryLater();
      throw failed;
    }
  }

  /// The next try by itself. One a read asked for meanwhile leaves it when
  /// it was.
  void _tryLater() {
    if (_closed || _again != null) return;
    _again = _timer(_pause(++_failures), () {
      _again = null;
      get().ignore();
    });
  }

  /// [change] of [folder], with no other process's beside it, as each test
  /// file's is another.
  Future<T> _alone<T>(Future<T> Function() change) async {
    await Directory(folder).create(recursive: true);
    final held = await File('$folder/.lock').open(mode: FileMode.append);
    try {
      while (true) {
        if (_closed) throw const GrokSdkException('the server stops');
        try {
          await held.lock(FileLock.exclusive);
          break;
        } on FileSystemException catch (error) {
          // EAGAIN, Linux's and macOS's, and EACCES: another holds it.
          if (!const {11, 13, 35}.contains(error.osError?.errorCode)) rethrow;
          await Future<void>.delayed(const Duration(milliseconds: 100));
        }
      }
      return await change();
    } finally {
      await held.close();
    }
  }

  Future<String> _fetch() async {
    final bytes = await File(lock).readAsBytes();
    final at = _folderOf(bytes);
    // Another process's came meanwhile.
    if (await Directory(at).exists()) return at;
    final packages = _packagesIn(utf8.decode(bytes));
    _log(
      'fetching Cursor\'s SDK, which reads Grok\'s chats: ${packages.length} '
      'packages from ${{for (final it in packages) it.from.authority}.join(', ')}',
    );
    final client = _client = http.Client();
    try {
      await _whole(at, (part) async {
        for (final package in packages) {
          final tarball = '$part/package.tgz';
          await _download(client, package, tarball);
          await _unpackApart(
            package.name,
            tarball,
            integrity: package.integrity,
            into: '$part/${package.place}',
          );
          await File(tarball).delete();
        }
      });
    } finally {
      _client = null;
      client.close();
    }
    _log('Cursor\'s SDK is in $at');
    return at;
  }

  /// Copies the packages npm put in [installed], by [lock], to where this
  /// lock's SDK is looked for, unless it's there.
  Future<void> _keep(String installed) async {
    final bytes = await File(lock).readAsBytes();
    final at = _folderOf(bytes);
    if (await Directory(at).exists()) return;
    for (final package in _packagesIn(utf8.decode(bytes))) {
      if (!await File('$installed/${package.place}/package.json').exists()) {
        throw GrokSdkException('it lacks ${package.name}');
      }
    }
    await _whole(
      at,
      (part) => copyTree(
        Directory('$installed/node_modules'),
        Directory('$part/node_modules'),
      ),
    );
    _log('Cursor\'s SDK, which the server before this one held, is in $at');
  }

  /// Makes the SDK's folder [at]: what [fill] puts in the folder it's
  /// given, and Ruddr's own module beside it, in whole or not at all.
  Future<void> _whole(
    String at,
    Future<void> Function(String part) fill,
  ) async {
    await _dropParts();
    final part = Directory('$at$_partEnding');
    try {
      await part.create();
      await fill(part.path);
      await File(
        '${part.path}/$entryName',
      ).writeAsString('export * from \'@cursor/sdk\';\n', flush: true);
      if (_closed) throw const GrokSdkException('the server stops');
      await part.rename(at);
    } finally {
      if (await part.exists()) await part.delete(recursive: true);
    }
  }

  /// Downloads [package] to [tarball].
  Future<void> _download(
    http.Client client,
    _Package package,
    String tarball,
  ) async {
    if (_closed) throw const GrokSdkException('the server stops');
    final registry = package.from.authority;
    final silent = GrokSdkException(
      '$registry didn\'t answer for ${package.name} within '
      '${_said(answersWithin)}',
    );
    final file = await File(tarball).open(mode: FileMode.writeOnly);
    try {
      final answer = await client
          .send(http.Request('GET', package.from))
          .timeout(answersWithin, onTimeout: () => throw silent);
      if (answer.statusCode != HttpStatus.ok) {
        throw GrokSdkException(
          '$registry answered ${answer.statusCode} for ${package.name}',
        );
      }
      await for (final chunk in answer.stream.timeout(
        answersWithin,
        onTimeout: (body) => body
          ..addError(silent)
          ..close(),
      )) {
        await file.writeFrom(chunk);
      }
    } on SocketException catch (error) {
      throw GrokSdkException(
        '$registry couldn\'t be reached: '
        '${error.osError?.message ?? error.message}',
      );
    } on TlsException catch (error) {
      throw GrokSdkException(
        '$registry couldn\'t be reached: '
        '${error.osError?.message ?? error.message}',
      );
    } on http.ClientException catch (error) {
      throw GrokSdkException(
        '${package.name} didn\'t come whole from $registry: ${error.message}',
      );
    } finally {
      await file.close();
    }
  }

  /// [_unpack] off the server's own isolate, as a package takes it a while.
  static Future<void> _unpackApart(
    String name,
    String tarball, {
    required String integrity,
    required String into,
  }) => Isolate.run(
    () => _unpack(name, tarball, integrity: integrity, into: into),
  );

  /// Unpacks package [name]'s [tarball] into the folder [into], once its
  /// bytes are those [integrity] names, and each file it holds goes in that
  /// folder: else it writes nothing.
  static void _unpack(
    String name,
    String tarball, {
    required String integrity,
    required String into,
  }) {
    final bytes = File(tarball).readAsBytesSync();
    if (!integrity
        .split(' ')
        .contains('sha512-${base64.encode(sha512.convert(bytes).bytes)}')) {
      throw GrokSdkException(
        '$name\'s bytes aren\'t those its integrity in the lock names',
      );
    }
    final decoder = TarDecoder()..decodeBytes(gzip.decode(bytes), verify: true);
    final files = <(String, List<int>)>[];
    for (final entry in decoder.files) {
      final path = entry.filename;
      final segments = _segmentsIn(path);
      if (segments == null) {
        throw GrokSdkException('$name names a path outside its folder, $path');
      }
      switch (entry.typeFlag) {
        case '5':
          break;
        case '0' || '' || '\u0000':
          // npm's packages hold their files in one folder, `package`, whose
          // name says nothing.
          if (segments.length < 2 || path.endsWith('/')) break;
          files.add((
            segments.skip(1).join('/'),
            entry.contentBytes ?? const [],
          ));
        default:
          throw GrokSdkException('$name holds a link or a device, $path');
      }
    }
    Directory(into).createSync(recursive: true);
    for (final (path, content) in files) {
      // On the disk before the whole is named by its lock, so a machine that
      // goes down then never finds half of a file there.
      File('$into/$path')
        ..parent.createSync(recursive: true)
        ..writeAsBytesSync(content, flush: true);
    }
  }

  /// The segments of [path], one inside a folder; null for one that may lead
  /// out of it.
  static List<String>? _segmentsIn(String path) {
    if (path.startsWith('/') || path.contains(r'\')) return null;
    final segments = [
      for (final segment in path.split('/'))
        if (segment.isNotEmpty && segment != '.') segment,
    ];
    return segments.contains('..') ? null : segments;
  }

  /// The packages npm's lock [text] names, but its optional ones and those
  /// only its own development takes, as `npm ci --omit=optional` leaves them
  /// out of a package's install.
  static List<_Package> _packagesIn(String text) {
    final packages = <_Package>[];
    if (jsonDecode(text) case {
      'packages': final Map<String, Object?> entries,
    }) {
      for (final MapEntry(key: place, value: entry) in entries.entries) {
        if (place.isEmpty) continue;
        if (entry case {'optional': true} || {'dev': true}) continue;
        if (entry case {
          'resolved': final String resolved,
          'integrity': final String integrity,
        } when _segmentsIn(place) != null) {
          packages.add((
            name: place.substring(
              place.lastIndexOf('node_modules/') + 'node_modules/'.length,
            ),
            place: place,
            from: Uri.parse(resolved),
            integrity: integrity,
          ));
        } else {
          throw GrokSdkException(
            'its lock names no address and integrity for $place',
          );
        }
      }
    }
    if (packages.isEmpty) {
      throw const GrokSdkException('its lock names no package');
    }
    return packages;
  }

  /// The end of a folder's name while it's made or going.
  static const _partEnding = '.part';

  /// Clears [folder] of what a try cut short left, and of each other lock's
  /// SDK nothing reads from, for the server's own ([clearsOld]).
  void _clear() {
    if (!clearsOld || _closed) return;
    unawaited(
      _changes.run(() => _alone(_dropOthers)).onError((error, _) {
        _log(
          'an earlier SDK of Cursor\'s stays in $folder: ${_saying(error!)}',
        );
      }),
    );
  }

  Future<void> _dropOthers() async {
    await _dropParts();
    final current = ready;
    if (current == null) return;
    await for (final entry in Directory(folder).list()) {
      if (entry is! Directory ||
          entry.path == current ||
          _readers.containsKey(entry.path)) {
        continue;
      }
      // Renamed first: half of one never stands under a lock's hash.
      final going = await entry.rename('${entry.path}$_partEnding');
      await going.delete(recursive: true);
    }
  }

  Future<void> _dropParts() async {
    await for (final entry in Directory(folder).list()) {
      if (entry is Directory && entry.path.endsWith(_partEnding)) {
        await entry.delete(recursive: true);
      }
    }
  }

  /// Why [error] stopped a try, in words.
  static GrokSdkException _saying(Object error) => switch (error) {
    final GrokSdkException said => said,
    FileSystemException(:final path, :final message, :final osError) =>
      GrokSdkException('$path: ${osError?.message ?? message}'),
    ArchiveException(:final message) || FormatException(:final message) =>
      GrokSdkException('a package or its lock can\'t be read: $message'),
    _ => GrokSdkException('$error'),
  };

  static String _said(Duration time) =>
      time.inSeconds > 0 ? '${time.inSeconds} s' : '${time.inMilliseconds} ms';
}

/// A package a lock names: its name, its place in the SDK's folder, such as
/// `node_modules/@cursor/sdk`, the address it comes from, and what its bytes
/// are checked against.
typedef _Package = ({String name, String place, Uri from, String integrity});

/// Why Cursor's SDK didn't come ([GrokSdk.get]), in words.
final class GrokSdkException implements Exception {
  const GrokSdkException(this.message);

  final String message;

  @override
  String toString() => message;
}
