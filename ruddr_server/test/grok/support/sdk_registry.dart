import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart' show sha512;
import 'package:sqlite3/sqlite3.dart' show sqlite3;
import 'package:test/test.dart';

/// npm's registry, a stand-in on loopback in the test's own process (S575):
/// it gives each package put in it ([gives]) at an address of its own, as a
/// lock names it ([locks]), and counts what it's asked ([asked]). It closes
/// as the test or the group that started it ends.
final class SdkRegistry {
  SdkRegistry._(this._server);

  static Future<SdkRegistry> start() async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    final registry = SdkRegistry._(server);
    addTearDown(() => server.close(force: true));
    server.listen(registry._answer);
    return registry;
  }

  final HttpServer _server;
  final _packages = <String, List<int>>{};
  final _instead = <String, List<Future<void> Function(HttpRequest)>>{};
  final _refused = <String, int>{};

  /// What it was asked for, in order: each package by its name.
  final asked = <String>[];

  /// Its host and port, as an answer that fails names it.
  String get authority => '127.0.0.1:${_server.port}';

  /// Gives [tarball] for package [name].
  void gives(String name, List<int> tarball) => _packages[name] = tarball;

  /// Answers the next ask for package [name] with [answer], in place of the
  /// package; one after another, as many as were given.
  void once(String name, Future<void> Function(HttpRequest request) answer) =>
      (_instead[name] ??= []).add(answer);

  /// Answers the next ask for package [name] with the status [code].
  void refusesOnce(String name, int code) => once(name, (request) async {
    request.response.statusCode = code;
    await request.response.close();
  });

  /// Answers each ask for package [name] with the status [code], however many
  /// come, until the call it returns.
  void Function() refusesUntil(String name, int code) {
    _refused[name] = code;
    return () => _refused.remove(name);
  }

  /// Gives half of package [name] at the next ask, then drops the
  /// connection.
  void cutsOnce(String name) => once(name, (request) async {
    final tarball = _packages[name]!;
    final socket = await request.response.detachSocket(writeHeaders: false);
    socket.add([
      ...ascii.encode(
        'HTTP/1.1 200 OK\r\ncontent-length: ${tarball.length}\r\n\r\n',
      ),
      ...tarball.take(tarball.length ~/ 2),
    ]);
    await socket.flush();
    await socket.close();
  });

  /// Holds the next ask for package [name] until the call it returns lets
  /// it go: with the package, or refused with a status it's given.
  void Function({int? refused}) holdsOnce(String name) {
    final let = Completer<int?>();
    once(name, (request) async {
      if (await let.future case final code?) {
        request.response.statusCode = code;
        await request.response.close();
      } else {
        await _give(request, name);
      }
    });
    return ({refused}) => let.isCompleted ? null : let.complete(refused);
  }

  /// npm's lock of [packages], each at this registry's address, its
  /// integrity that of its tarball, or of [others]' where it's named there;
  /// those in [optional] marked so.
  String locks(
    Map<String, List<int>> packages, {
    Set<String> optional = const {},
  }) => jsonEncode({
    'name': 'grok-reader',
    'lockfileVersion': 3,
    'packages': {
      '': {'name': 'grok-reader'},
      for (final MapEntry(key: name, value: tarball) in packages.entries)
        'node_modules/$name': {
          'version': '1.0.0',
          'resolved': 'http://$authority/$name',
          'integrity': 'sha512-${base64.encode(sha512.convert(tarball).bytes)}',
          if (optional.contains(name)) 'optional': true,
        },
    },
  });

  Future<void> _answer(HttpRequest request) async {
    final name = request.uri.pathSegments.join('/');
    asked.add(name);
    final instead = _instead[name];
    try {
      if (_refused[name] case final code?) {
        request.response.statusCode = code;
        await request.response.close();
      } else if (instead != null && instead.isNotEmpty) {
        await instead.removeAt(0)(request);
      } else {
        await _give(request, name);
      }
    } on Object {
      // The test's reader went, as one that's closed.
    }
  }

  Future<void> _give(HttpRequest request, String name) async {
    final tarball = _packages[name];
    if (tarball == null) {
      request.response.statusCode = HttpStatus.notFound;
    } else {
      request.response.contentLength = tarball.length;
      request.response.add(tarball);
    }
    await request.response.close();
  }
}

/// A package's tarball as npm packs it: each of [files], by its path in the
/// package, in the folder `package`, then [also], entries as they are but
/// for their time. Every entry has one fixed time, as npm gives its own, so
/// the same files pack to the same bytes whenever they're packed (S646).
List<int> packed(
  Map<String, String> files, {
  List<ArchiveFile> also = const [],
}) {
  final archive = Archive();
  for (final MapEntry(key: path, value: text) in files.entries) {
    archive.addFile(ArchiveFile.string('package/$path', text));
  }
  also.forEach(archive.addFile);
  for (final entry in archive) {
    entry.lastModTime = 0;
  }
  return gzip.encode(TarEncoder().encodeBytes(archive));
}

/// A stand-in for `@cursor/sdk` as npm gives it, for a test of how the SDK
/// comes and what is read once it does, which asks npm for nothing: Grok's
/// reader reads by it the turns a session's store holds as [storesTurns]
/// writes them. Grok's own store is read by the real one, in the reader's
/// tests.
List<int> packedSdk() => packed({
  'package.json':
      '{"name": "@cursor/sdk", "type": "module", "exports": "./index.js"}',
  'index.js': '''
export const composeLocalAgentStore = (store) => store;
export const Agent = {
  messages: {
    list: async (agentId, { store }) => {
      const agent = await store.agents.get({ agentId });
      const root = await store.checkpoints.get({
        blobId: agent.latestCheckpoint.rootBlobId,
      });
      return JSON.parse(Buffer.from(root).toString('utf8'));
    },
  },
};
''',
});

/// A message of yours to Grok, when it went in, and its reply, none yet for
/// null.
typedef StoredTurn = ({String asked, DateTime at, String? reply});

/// Writes [turns] as all session [id]'s store in [sessions], Grok's folder
/// of them, holds, for the reader on [packedSdk]: a turn's message and its
/// reply are lines of the ids `turn-1` and `turn-1:0`, for the first. In one
/// transaction, as Grok writes it.
Future<void> storesTurns(
  String sessions,
  String id,
  List<StoredTurn> turns,
) async {
  await Directory('$sessions/$id').create(recursive: true);
  final store = sqlite3.open('$sessions/$id/session.sqlite');
  try {
    store.execute('BEGIN');
    for (final table in ['ItemTable', 'cursorDiskKV']) {
      store.execute(
        'CREATE TABLE IF NOT EXISTS $table (key TEXT PRIMARY KEY, value BLOB)',
      );
    }
    store
      ..execute('INSERT OR REPLACE INTO ItemTable VALUES (?, ?)', [
        'agentHost:sessionManifest',
        jsonEncode({
          'sessionId': id,
          'createdAtMs': 0,
          'latestRootBlobIdHex': 'root',
        }),
      ])
      ..execute('INSERT OR REPLACE INTO cursorDiskKV VALUES (?, ?)', [
        'agentKv:blob:root',
        jsonEncode([
          for (final (index, turn) in turns.indexed)
            {
              'message': {
                'agentConversationTurn': {
                  'userMessage': {
                    'messageId': 'turn-${index + 1}',
                    'startedAtMs': '${turn.at.millisecondsSinceEpoch}',
                    'text': turn.asked,
                  },
                  'steps': [
                    if (turn.reply case final reply?)
                      {
                        'assistantMessage': {
                          'startedAtMs': '${turn.at.millisecondsSinceEpoch}',
                          'text': reply,
                        },
                      },
                  ],
                },
              },
            },
        ]),
      ])
      ..execute('COMMIT');
  } finally {
    store.close();
  }
}

/// What the SDK's folder [folder] holds, each file by its path in it with
/// what it says, but the lock of the fetches ([GrokSdk]'s); empty where
/// there's none.
Map<String, String> sdkFilesIn(String folder) => {
  if (Directory(folder).existsSync())
    for (final entry in Directory(folder).listSync(recursive: true))
      if (entry is File && !entry.path.endsWith('/.lock'))
        entry.path.substring(folder.length + 1): entry.readAsStringSync(),
};

/// The failure of [call], as it says it; null when it went through.
Future<String?> failureOf(Future<Object?> Function() call) =>
    call().then<String?>((_) => null, onError: (Object error) => '$error');
