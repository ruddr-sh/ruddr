// A language server for the tests (S116), of a toy language, "sled", run
// as `dart fake_language_server.dart [--log <file>]`: LSP over its stdin
// and stdout, framed as LSP's base protocol says, read and written here on
// its own, apart from the server's client.
//
// Sled's lines: `fn <name> {` opens a function, `}` alone at its indent
// ends it; `let`, `return`, `if` and `fn` are keywords, a word before `(`
// a function's, any other word a variable, digits a number, `"…"` a
// string, `//…` a comment.
//
// Beside LSP's calls, for the client's tests: `test/echo` answers its
// params; `test/split` too, written in three parts with a pause between;
// `test/wait` answers `{"waited": ms}` after its `ms`; `test/die` ends the
// server, answering nothing; `test/analyze`, with `--analyzes`, analyzes
// the document its `uri` names as an open does, its begin reported at
// once, before its answer (L464). At `initialize` it asks the client for its
// configuration and answers once the client did. Each answer goes in one
// write with a log notification before it. With `--log`, it writes a line
// to that file for each start, document opened or changed, shutdown and
// exit, and the settings it's told: `start <pid> <root>`,
// `open <pid> <uri> <version>`, `shutdown <pid>`, `exit <pid>`,
// `settings <pid> <json>` (S217); with `--log-closes`, each document
// closed too, `close <pid> <uri>`; with `--log-asks`, each document's
// call, request or notification, as it comes, `asked <pid> <method> <uri>`
// (S160). With `--deaf-to-shutdown`, it never
// answers `shutdown`, and ends only at `exit` or a signal. With
// `--analyzes <ms>`, it analyzes each document it opens in the background,
// as Dart's server does one of a project new to it: its work's begin
// reported by `$/progress` a moment after the open, its end <ms> later,
// and the document's tokens and definitions none until then. With
// `--analysis-gate <file>` too, an analysis ends only once that file is
// there, so a test holds it for as long as it needs. With
// `--begins-after <ms>` too, its begin is reported <ms> after the open, as
// a busy machine's Dart server does, not a moment after (L464). With
// `--one-analysis` too, it's one analysis for every document, as Dart's
// `ANALYZING`: begun as the first document waits for it, joined by each
// opened while it's under way, and ended once none waits.
// With `--tokens-held <text> <gate>`, a document's tokens, asked while it
// holds <text>, are answered only once the file <gate> is there, as they
// were when asked: it writes `held tokens <pid> <uri>` to the log as it
// holds them. With `--hovers-held <word> <gate>`, a hover on <word> is
// answered only once the file <gate> is there: it writes
// `held hover <pid> <uri>` to the log as it holds it (S172). With
// `--log-cancels`, each call the client cancels, `cancel <pid> <id>`.
// With `--highlights`, it marks a word's places in its document
// (`textDocument/documentHighlight`, S198): each place of the word at the
// position asked, a write where `let` names it, else a read; without, it
// says it has none. With `--symbols`, it finds its workspace's symbols by
// name (`workspace/symbol`, S198): each `fn` of the `.sled` files in its
// workspace folders, as open or else as on disk, whose name holds the
// query, case aside, by their paths, then their lines; with `--odd-kind`
// too, the first it finds with its kind a word, not a number. With
// `--fail-symbols`, a document's symbols are an error. With
// `--held <method> <name>`, a call of <method> is held while a file
// <name> stands in its root folder: it writes `held <pid> <method>` to the
// log as it holds it.
//
// A definition is looked for in the workspace folder of the document
// asked, as a real server resolves within its project: the document
// itself first, then the others open there, then the `.sled` files there.
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

late final String? _log;
late final bool _deafToShutdown;
late final bool _logCloses;
late final bool _logAsks;
late final int? _analyzes;
late final String? _analysisGate;
late final int _beginsAfter;
late final bool _oneAnalysis;
late final ({String text, String gate})? _tokensHeld;
late final ({String word, String gate})? _hoversHeld;
late final bool _logCancels;
late final bool _highlights;
late final bool _symbols;
late final bool _oddKind;
late final bool _failSymbols;
late final ({String method, String name})? _held;
final _documents = <String, String>{};

/// The documents opened whose analysis hasn't ended yet.
final _unanalyzed = <String>{};

/// Whether the one analysis (`--one-analysis`) is under way.
var _underWay = false;
var _root = '';

/// The workspace folders, each path ending with `/`: the root's alone
/// when the client named none.
var _folders = <String>[];
Completer<Object?>? _configured;

Future<void> main(List<String> args) async {
  final at = args.indexOf('--log');
  _log = at >= 0 && at + 1 < args.length ? args[at + 1] : null;
  _deafToShutdown = args.contains('--deaf-to-shutdown');
  _logCloses = args.contains('--log-closes');
  _logAsks = args.contains('--log-asks');
  final analyzes = args.indexOf('--analyzes');
  _analyzes = analyzes >= 0 ? int.parse(args[analyzes + 1]) : null;
  final gate = args.indexOf('--analysis-gate');
  _analysisGate = gate >= 0 ? args[gate + 1] : null;
  final begins = args.indexOf('--begins-after');
  _beginsAfter = begins >= 0 ? int.parse(args[begins + 1]) : 20;
  _oneAnalysis = args.contains('--one-analysis');
  final held = args.indexOf('--tokens-held');
  _tokensHeld = held >= 0 ? (text: args[held + 1], gate: args[held + 2]) : null;
  final hovers = args.indexOf('--hovers-held');
  _hoversHeld = hovers >= 0
      ? (word: args[hovers + 1], gate: args[hovers + 2])
      : null;
  _logCancels = args.contains('--log-cancels');
  _highlights = args.contains('--highlights');
  _symbols = args.contains('--symbols');
  _oddKind = args.contains('--odd-kind');
  _failSymbols = args.contains('--fail-symbols');
  final holds = args.indexOf('--held');
  _held = holds >= 0 ? (method: args[holds + 1], name: args[holds + 2]) : null;
  var bytes = Uint8List(0);
  await for (final chunk in stdin) {
    bytes =
        (BytesBuilder(copy: false)
              ..add(bytes)
              ..add(chunk))
            .takeBytes();
    while (true) {
      final text = latin1.decode(bytes);
      final end = text.indexOf('\r\n\r\n');
      if (end < 0) break;
      final length = int.parse(
        RegExp(
          r'Content-Length: (\d+)',
        ).firstMatch(text.substring(0, end))![1]!,
      );
      if (bytes.length < end + 4 + length) break;
      final body = utf8.decode(bytes.sublist(end + 4, end + 4 + length));
      bytes = Uint8List.fromList(bytes.sublist(end + 4 + length));
      unawaited(_handle(jsonDecode(body) as Map<String, Object?>));
    }
  }
  _logged('exit $pid');
  exit(0);
}

void _logged(String line) {
  final log = _log;
  if (log != null) {
    File(log).writeAsStringSync('$line\n', mode: FileMode.append, flush: true);
  }
}

List<int> _framed(Map<String, Object?> message) {
  final body = utf8.encode(jsonEncode(message));
  return [...ascii.encode('Content-Length: ${body.length}\r\n\r\n'), ...body];
}

/// Answers call [id] with [result], a log notification in the same write.
void _answer(Object? id, Object? result) {
  stdout.add([
    ..._framed({
      'jsonrpc': '2.0',
      'method': 'window/logMessage',
      'params': {'type': 4, 'message': 'answering $id'},
    }),
    ..._framed({'jsonrpc': '2.0', 'id': id, 'result': result}),
  ]);
}

Future<void> _handle(Map<String, Object?> message) async {
  final id = message['id'];
  final method = message['method'];
  final params = message['params'] as Map<String, Object?>?;
  if (method == null) {
    // The client's answer to the configuration asked.
    _configured?.complete(message['result']);
    return;
  }
  if (params?['textDocument'] case final Map<String, Object?> document
      when _logAsks && '$method'.startsWith('textDocument/')) {
    _logged('asked $pid $method ${document['uri']}');
  }
  if (_held case (
    method: final held,
    :final name,
  ) when held == method && File('$_root/$name').existsSync()) {
    _logged('held $pid $method');
    while (File('$_root/$name').existsSync()) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
  }
  switch (method) {
    case 'initialize':
      _root = Uri.parse(params!['rootUri'] as String).toFilePath();
      _folders = [
        for (final folder
            in (params['workspaceFolders'] as List<Object?>? ?? const []))
          Uri.parse(
            (folder as Map<String, Object?>)['uri'] as String,
          ).toFilePath(),
      ];
      if (_folders.isEmpty) _folders = [_root];
      _configured = Completer<Object?>();
      stdout.add(
        _framed({
          'jsonrpc': '2.0',
          'id': 'c1',
          'method': 'workspace/configuration',
          'params': {
            'items': [
              {'section': 'sled'},
            ],
          },
        }),
      );
      final configuration = await _configured!.future;
      _logged('start $pid $_root configured ${jsonEncode(configuration)}');
      _answer(id, {
        'capabilities': {
          'textDocumentSync': 1,
          'semanticTokensProvider': {
            'legend': {
              'tokenTypes': [
                'keyword',
                'function',
                'variable',
                'number',
                'string',
                'comment',
              ],
              'tokenModifiers': ['declaration'],
            },
            'full': true,
          },
          'documentSymbolProvider': true,
          'definitionProvider': true,
          'hoverProvider': true,
          if (_highlights) 'documentHighlightProvider': true,
          if (_symbols) 'workspaceSymbolProvider': true,
        },
      });
    case 'workspace/didChangeConfiguration':
      _logged('settings $pid ${jsonEncode(params!['settings'])}');
    case 'shutdown':
      _logged('shutdown $pid');
      if (!_deafToShutdown) _answer(id, null);
    case 'exit':
      _logged('exit $pid');
      exit(0);
    case 'textDocument/didOpen':
      final document = params!['textDocument'] as Map<String, Object?>;
      _documents[document['uri'] as String] = document['text'] as String;
      _logged('open $pid ${document['uri']} ${document['version']}');
      // With SLED_LOG_LANGUAGES=1 in its environment, as a test's wrapper
      // script sets it, the id it's told each document is in too (S149):
      // `language <pid> <uri> <languageId>`.
      if (Platform.environment['SLED_LOG_LANGUAGES'] == '1') {
        _logged('language $pid ${document['uri']} ${document['languageId']}');
      }
      if (_analyzes case final ms?) {
        unawaited(_analyze(document['uri'] as String, ms));
      }
    case 'textDocument/didChange':
      final document = params!['textDocument'] as Map<String, Object?>;
      final changes = params['contentChanges'] as List<Object?>;
      _documents[document['uri'] as String] =
          (changes.last as Map<String, Object?>)['text'] as String;
      _logged('open $pid ${document['uri']} ${document['version']}');
    case 'textDocument/didClose':
      final document = params!['textDocument'] as Map<String, Object?>;
      _documents.remove(document['uri']);
      if (_logCloses) _logged('close $pid ${document['uri']}');
    case 'textDocument/semanticTokens/full':
      final text = _textOf(params!);
      final data = _analyzed(params) ? _tokensOf(text) : <int>[];
      if (_tokensHeld case final held? when text.contains(held.text)) {
        final uri = (params['textDocument'] as Map<String, Object?>)['uri'];
        _logged('held tokens $pid $uri');
        while (!File(held.gate).existsSync()) {
          await Future<void>.delayed(const Duration(milliseconds: 10));
        }
      }
      _answer(id, {'data': data});
    case 'textDocument/documentSymbol':
      if (_failSymbols) {
        stdout.add(
          _framed({
            'jsonrpc': '2.0',
            'id': id,
            'error': {'code': -32603, 'message': 'no symbols here'},
          }),
        );
      } else {
        _answer(id, _symbolsOf(_textOf(params!)));
      }
    case 'workspace/symbol':
      _answer(id, _foundNamed('${params!['query']}'));
    case 'textDocument/documentHighlight':
      _answer(id, _highlightsOf(params!));
    case 'textDocument/definition':
      _answer(id, _analyzed(params!) ? _definitionOf(params) : const []);
    case r'$/cancelRequest':
      if (_logCancels) _logged('cancel $pid ${params!['id']}');
    case 'textDocument/hover':
      final word = _wordAt(params!);
      if (_hoversHeld case final held? when word == held.word) {
        final uri = (params['textDocument'] as Map<String, Object?>)['uri'];
        _logged('held hover $pid $uri');
        while (!File(held.gate).existsSync()) {
          await Future<void>.delayed(const Duration(milliseconds: 10));
        }
      }
      _answer(
        id,
        word == null ||
                _definedIn(
                  word,
                  asked:
                      (params['textDocument'] as Map<String, Object?>)['uri']
                          as String,
                ).isEmpty
            ? null
            : {
                'contents': {
                  'kind': 'markdown',
                  'value': '```sled\nfn $word\n```',
                },
              },
      );
    case 'test/echo':
      _answer(id, params);
    case 'test/split':
      final framed = _framed({'jsonrpc': '2.0', 'id': id, 'result': params});
      final third = framed.length ~/ 3;
      for (final part in [
        framed.sublist(0, third),
        framed.sublist(third, 2 * third),
        framed.sublist(2 * third),
      ]) {
        stdout.add(part);
        await stdout.flush();
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
    case 'test/wait':
      final ms = params!['ms'] as int;
      await Future<void>.delayed(Duration(milliseconds: ms));
      _answer(id, {'waited': ms});
    case 'test/die':
      _logged('died $pid');
      exit(3);
    case 'test/analyze':
      unawaited(_analyze(params!['uri'] as String, _analyzes!, now: true));
      _answer(id, null);
    default:
      if (id != null) {
        stdout.add(
          _framed({
            'jsonrpc': '2.0',
            'id': id,
            'error': {'code': -32601, 'message': 'no $method'},
          }),
        );
      }
  }
}

/// Analyzes the document at [uri] in the background, for [ms], and on
/// until the analysis gate is there when it has one: its work's begin and
/// end reported by `$/progress`, its begin `--begins-after` after, or at
/// once when [now]. With `--one-analysis`, one joining the analysis under
/// way reports no begin, and only the last to end reports the end.
Future<void> _analyze(String uri, int ms, {bool now = false}) async {
  _unanalyzed.add(uri);
  void report(String kind) => stdout.add(
    _framed({
      'jsonrpc': '2.0',
      'method': r'$/progress',
      'params': {
        'token': _oneAnalysis ? 'ANALYZING' : 'analyzing $uri',
        'value': {'kind': kind, if (kind == 'begin') 'title': 'Analyzing'},
      },
    }),
  );
  if (!_oneAnalysis || !_underWay) {
    _underWay = true;
    if (!now) {
      await Future<void>.delayed(Duration(milliseconds: _beginsAfter));
    }
    report('begin');
  }
  await Future<void>.delayed(Duration(milliseconds: ms));
  final gate = _analysisGate;
  while (gate != null && !File(gate).existsSync()) {
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
  _unanalyzed.remove(uri);
  if (!_oneAnalysis) {
    report('end');
  } else if (_unanalyzed.isEmpty) {
    _underWay = false;
    report('end');
  }
}

/// Whether the document [params] name was analyzed.
bool _analyzed(Map<String, Object?> params) => !_unanalyzed.contains(
  (params['textDocument'] as Map<String, Object?>)['uri'],
);

String _textOf(Map<String, Object?> params) =>
    _documents[(params['textDocument'] as Map<String, Object?>)['uri']] ?? '';

final _lexeme = RegExp(r'//.*|"[^"]*"|[0-9]+|[A-Za-z_][A-Za-z_0-9]*');
const _keywords = {'fn', 'let', 'return', 'if'};

/// [text]'s tokens, encoded as LSP's relative five numbers each.
List<int> _tokensOf(String text) {
  final data = <int>[];
  var lastLine = 0;
  var lastStart = 0;
  for (final (number, line) in text.split('\n').indexed) {
    for (final match in _lexeme.allMatches(line)) {
      final word = match[0]!;
      final type = word.startsWith('//')
          ? 5
          : word.startsWith('"')
          ? 4
          : RegExp(r'^[0-9]').hasMatch(word)
          ? 3
          : _keywords.contains(word)
          ? 0
          : line.substring(match.end).startsWith('(') ||
                line.substring(0, match.start).endsWith('fn ')
          ? 1
          : 2;
      data.addAll([
        number - lastLine,
        number == lastLine ? match.start - lastStart : match.start,
        word.length,
        type,
        line.substring(0, match.start).endsWith('fn ') ? 1 : 0,
      ]);
      lastLine = number;
      lastStart = match.start;
    }
  }
  return data;
}

final _opens = RegExp(r'^(\s*)fn ([A-Za-z_][A-Za-z_0-9]*)');

/// [text]'s functions, each with those it holds, as `DocumentSymbol`s.
List<Map<String, Object?>> _symbolsOf(String text) {
  final lines = text.split('\n');
  List<Map<String, Object?>> within(int from, int to, String indent) {
    final symbols = <Map<String, Object?>>[];
    for (var at = from; at < to; at++) {
      final match = _opens.firstMatch(lines[at]);
      if (match == null || match[1] != indent) continue;
      var end = at;
      while (end < to && lines[end] != '$indent}') {
        end++;
      }
      final name = match[2]!;
      final start = lines[at].indexOf(name);
      symbols.add({
        'name': name,
        'kind': 12,
        'range': _range(at, 0, end, indent.length + 1),
        'selectionRange': _range(at, start, at, start + name.length),
        'children': within(at + 1, end, '$indent  '),
      });
      at = end;
    }
    return symbols;
  }

  return within(0, lines.length, '');
}

Map<String, Object?> _range(int line, int start, int endLine, int end) => {
  'start': {'line': line, 'character': start},
  'end': {'line': endLine, 'character': end},
};

/// The functions of the `.sled` files in the workspace folders, as open
/// or else as on disk, whose names hold [query], case aside, as
/// `SymbolInformation`s, by their paths, then their lines: the first with
/// its kind a word under `--odd-kind`.
List<Map<String, Object?>> _foundNamed(String query) {
  final texts = <String, String>{};
  for (final folder in _folders) {
    if (!Directory(folder).existsSync()) continue;
    for (final entry in Directory(folder).listSync(recursive: true)) {
      if (entry is File && entry.path.endsWith('.sled')) {
        final uri = Uri.file(entry.path).toString();
        texts[uri] = _documents[uri] ?? entry.readAsStringSync();
      }
    }
  }
  final found = <Map<String, Object?>>[];
  for (final uri in texts.keys.toList()..sort()) {
    for (final (number, line) in texts[uri]!.split('\n').indexed) {
      final match = _opens.firstMatch(line);
      final name = match?[2];
      if (name == null || !name.toLowerCase().contains(query.toLowerCase())) {
        continue;
      }
      final start = line.indexOf(name);
      found.add({
        'name': name,
        'kind': _oddKind && found.isEmpty ? 'function' : 12,
        'location': {
          'uri': uri,
          'range': _range(number, start, number, start + name.length),
        },
      });
    }
  }
  return found;
}

/// The places of the word at the position [params] ask, in its document:
/// a write (3) where `let` names it, else a read (2).
List<Object?> _highlightsOf(Map<String, Object?> params) {
  final word = _wordAt(params);
  if (word == null) return const [];
  final named = RegExp('\\b${RegExp.escape(word)}\\b');
  return [
    for (final (line, text) in _textOf(params).split('\n').indexed)
      for (final match in named.allMatches(text))
        {
          'range': {
            'start': {'line': line, 'character': match.start},
            'end': {'line': line, 'character': match.end},
          },
          'kind': text.substring(0, match.start).trimRight().endsWith('let')
              ? 3
              : 2,
        },
  ];
}

String? _wordAt(Map<String, Object?> params) {
  final position = params['position'] as Map<String, Object?>;
  final lines = _textOf(params).split('\n');
  final line = position['line'] as int;
  if (line >= lines.length) return null;
  final character = position['character'] as int;
  for (final match in RegExp(
    r'[A-Za-z_][A-Za-z_0-9]*',
  ).allMatches(lines[line])) {
    if (match.start <= character && character < match.end) return match[0];
  }
  return null;
}

/// Where `fn <word>` is, within the workspace folder of the document at
/// [asked]: in that document when it's there, else in the others open in
/// that folder, then in the `.sled` files there.
List<Map<String, Object?>> _definedIn(String word, {required String asked}) {
  final path = Uri.parse(asked).toFilePath();
  var folder = '';
  for (final each in _folders) {
    if (path.startsWith(each) && each.length > folder.length) folder = each;
  }
  bool inFolder(String uri) =>
      folder.isNotEmpty && Uri.parse(uri).toFilePath().startsWith(folder);
  final places = <Map<String, Object?>>[];
  void search(String uri, String text) {
    for (final (number, line) in text.split('\n').indexed) {
      final match = _opens.firstMatch(line);
      if (match == null || match[2] != word) continue;
      final start = line.indexOf(word);
      places.add({
        'uri': uri,
        'range': _range(number, start, number, start + word.length),
      });
    }
  }

  if (_documents[asked] case final text?) {
    search(asked, text);
    if (places.isNotEmpty) return places;
  }
  for (final MapEntry(key: uri, value: text) in _documents.entries) {
    if (uri != asked && inFolder(uri)) search(uri, text);
  }
  if (folder.isNotEmpty && Directory(folder).existsSync()) {
    for (final entry in Directory(folder).listSync(recursive: true)) {
      final uri = Uri.file(entry.path).toString();
      if (entry is File &&
          entry.path.endsWith('.sled') &&
          !_documents.containsKey(uri)) {
        search(uri, entry.readAsStringSync());
      }
    }
  }
  return places;
}

List<Map<String, Object?>> _definitionOf(Map<String, Object?> params) {
  final word = _wordAt(params);
  return word == null
      ? const []
      : _definedIn(
          word,
          asked:
              (params['textDocument'] as Map<String, Object?>)['uri'] as String,
        );
}
