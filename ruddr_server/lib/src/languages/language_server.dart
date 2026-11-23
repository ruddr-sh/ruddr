import 'dart:async';

import 'languages.dart';
import 'lsp_client.dart';

export 'lsp_client.dart' show LspException;

/// A position in a document: its line and its character, both from 0, the
/// character in UTF-16 code units, as LSP and Dart's strings count them.
typedef CodePosition = ({int line, int character});

/// A span of a document, from its [start] up to its end.
typedef CodeRange = ({CodePosition start, CodePosition end});

/// Where a definition is: its document's URI and its name's span.
typedef CodePlace = ({String uri, CodeRange range});

/// A token of a document's code ([LanguageServer.tokensOf]): its line,
/// where it starts on it and how long it is, and its type and modifiers by
/// their names in its server's legend, as `keyword` or `class`.
final class CodeToken {
  const CodeToken({
    required this.line,
    required this.start,
    required this.length,
    required this.type,
    this.modifiers = const [],
  });

  final int line;
  final int start;
  final int length;
  final String type;
  final List<String> modifiers;
}

/// A symbol a document declares ([LanguageServer.symbolsOf]): its name,
/// its kind as LSP numbers them (5 a class, 6 a method, 12 a function…),
/// its whole span and its name's, and the symbols it holds.
final class CodeSymbol {
  const CodeSymbol({
    required this.name,
    required this.kind,
    required this.range,
    required this.selection,
    this.children = const [],
  });

  final String name;
  final int kind;
  final CodeRange range;
  final CodeRange selection;
  final List<CodeSymbol> children;
}

/// What a review asks of a language (S116; SPEC §27, D15), whichever its
/// server: a document's tokens, its symbols, and a position's definition
/// and hover. A review asks this, never a language's own.
///
/// A document is opened with its text before it's asked of; a call fails
/// with [LspException] when the server can't answer it. A document holds
/// one text at a time, and the server reads every other document through
/// the texts open, so who reads one at a text of their own reads it in
/// [reading], and says what it holds after.
abstract interface class LanguageServer {
  /// The pid of its process while one runs: null before its first need,
  /// and once it ended.
  int? get pid;

  /// The URIs of the documents open in it.
  List<String> get opened;

  /// Whether the document at [uri] is open in it holding [text] now, as
  /// its last open, reading or keep gave it, not one still waiting for its
  /// turn: what's asked of it now is of that text. One stopped holds none,
  /// and neither does one whose process ended on its own or hasn't
  /// started: its next open starts one, which opens what it keeps.
  bool holds(String uri, String text);

  /// Opens the document at [uri] holding [text], or gives an open one
  /// [text] in its place; a server is started for it when none runs. It
  /// waits for the document's readings before it ([reading]).
  Future<void> open(String uri, String text);

  /// Runs [read] once the document at [uri] holds [text], opened as
  /// [open] opens it, and puts no other text there until [read] ends: so
  /// what [read] asks of the document is of [text], and never of a text
  /// opened meanwhile, as a review's later head. Then, before any other
  /// turn, the document holds what [leaving] gives, or is closed for
  /// null, when given: so a reader of a text no longer current, as an
  /// older head's, leaves the current one, for the documents that read
  /// it. A document's opens, readings, keeps and close take their turns
  /// in the order they came.
  ///
  /// When [current] is given, it's asked in [read]'s turn, as [text]
  /// would go in, after all it awaited: no puts nothing there, runs no
  /// [read], and answers null, so a text that went stale while it waited,
  /// as an older head's, never goes in for the documents that read it.
  Future<T?> reading<T>(
    String uri,
    String text,
    Future<T> Function() read, {
    Future<String?> Function()? leaving,
    bool Function()? current,
  });

  /// In its turn, gives the document at [uri] the text [text] gives then,
  /// or closes it for null; nothing for one not open.
  Future<void> keep(String uri, Future<String?> Function() text);

  /// Closes the document at [uri], once its readings before it ended;
  /// nothing for one not open.
  Future<void> close(String uri);

  /// The tokens of the document at [uri], by their names in its server's
  /// legend.
  Future<List<CodeToken>> tokensOf(String uri);

  /// The symbols the document at [uri] declares, each with those it holds.
  Future<List<CodeSymbol>> symbolsOf(String uri);

  /// Where what's at [position] of the document at [uri] is defined.
  Future<List<CodePlace>> definitionAt(String uri, CodePosition position);

  /// Where what's at [position] of the document at [uri] is used (S162),
  /// its declaration left out: by their documents' URIs, then their lines
  /// and columns.
  Future<List<CodePlace>> usagesAt(String uri, CodePosition position);

  /// Where what's at [position] of the document at [uri], a class or a
  /// method, is implemented (S162), in [usagesAt]'s order.
  Future<List<CodePlace>> implementationsAt(
    String uri,
    CodePosition position,
  );

  /// What its server says of what's at [position] of the document at
  /// [uri], as Markdown; null for nothing.
  Future<String?> hoverAt(String uri, CodePosition position);

  /// Serves [folder] too, in its workspace, from now on (S161), as a
  /// review's base once it's exported: told to the server running, and to
  /// each it starts after. Nothing for one it serves already.
  Future<void> serveFolder(String folder);

  /// Serves [folder] no more, as a review's base no longer its own.
  Future<void> leaveFolder(String folder);

  /// Stops it, by its pid; every call after fails.
  Future<void> stop();
}

/// A [LanguageServer] that is [language]'s own over LSP ([LspClient]),
/// serving the folder [root], and [folders] in its workspace too, as a
/// review's base.
///
/// Its process starts at its first need, and a process that ends of
/// itself, its calls waiting failed, starts again at the next one, the
/// documents open in it opened again. Each call waits for [deadline].
final class LspLanguageServer implements LanguageServer {
  LspLanguageServer(
    this.language, {
    required this.root,
    List<String> folders = const [],
    this.deadline = const Duration(seconds: 60),
  }) : _folders = [...folders];

  final Language language;
  final String root;
  final Duration deadline;

  /// The other folders it serves, in its workspace beside [root].
  List<String> get folders => [..._folders];
  final List<String> _folders;

  LspClient? _client;
  Future<LspClient>? _starting;
  var _stopped = false;

  /// The documents open, by URI, with their texts and versions.
  final _documents = <String, ({String text, int version})>{};

  /// When each document open is ready to be asked of, by URI: once the
  /// analysis its open began ended ([LspClient.settled]). Every reader
  /// waits for it, not only the one that opened it.
  final _ready = <String, Future<void>>{};

  /// The legend of the server's tokens: their types' and modifiers' names.
  var _types = const <String>[];
  var _modifiers = const <String>[];

  @override
  int? get pid {
    final client = _client;
    return client == null || client.ended ? null : client.pid;
  }

  /// Each document's last turn, by URI: its opens, readings and close take
  /// theirs one after another, in the order they came ([reading]).
  final _turns = <String, Future<void>>{};

  @override
  Future<void> open(String uri, String text) =>
      _inTurn(uri, () => _open(uri, text));

  @override
  List<String> get opened => [..._documents.keys];

  @override
  bool holds(String uri, String text) =>
      !_stopped && !(_client?.ended ?? true) && _documents[uri]?.text == text;

  @override
  Future<T?> reading<T>(
    String uri,
    String text,
    Future<T> Function() read, {
    Future<String?> Function()? leaving,
    bool Function()? current,
  }) => _inTurn(uri, () async {
    try {
      if (!await _open(uri, text, current: current)) return null;
      return await read();
    } finally {
      if (leaving != null) await _leave(uri, leaving);
    }
  });

  @override
  Future<void> keep(String uri, Future<String?> Function() text) =>
      _inTurn(uri, () => _leave(uri, text));

  /// Gives the document at [uri], when open, the text [text] gives, or
  /// closes it for null.
  Future<void> _leave(String uri, Future<String?> Function() text) async {
    if (!_documents.containsKey(uri)) return;
    final now = await text();
    if (now == null) {
      _close(uri);
    } else {
      await _open(uri, now);
    }
  }

  /// Runs [work] once the document at [uri]'s turns before it ended, its
  /// own failing it alone.
  Future<T> _inTurn<T>(String uri, Future<T> Function() work) {
    final done = (_turns[uri] ?? Future<void>.value()).then((_) => work());
    final ended = done.then<void>((_) {}, onError: (Object _) {});
    _turns[uri] = ended;
    unawaited(
      ended.then((_) {
        if (_turns[uri] == ended) _turns.remove(uri);
      }),
    );
    return done;
  }

  /// Gives the document at [uri] [text], opened when it isn't, unless
  /// [current] says no once its server runs: false then, with the
  /// document untouched.
  Future<bool> _open(
    String uri,
    String text, {
    bool Function()? current,
  }) async {
    final client = await _running();
    if (current != null && !current()) return false;
    final had = _documents[uri];
    if (had?.text == text) {
      await _ready[uri];
      return true;
    }
    final version = (had?.version ?? 0) + 1;
    _documents[uri] = (text: text, version: version);
    if (had == null) {
      final since = client.begun;
      client.notify('textDocument/didOpen', _opening(uri));
      // A document of a project it had none open of yet is analyzed in
      // the background: a call before it ends may find no project.
      await (_ready[uri] = client.settled(since));
    } else {
      client.notify('textDocument/didChange', {
        'textDocument': {'uri': uri, 'version': version},
        'contentChanges': [
          {'text': text},
        ],
      });
    }
    return true;
  }

  @override
  Future<void> close(String uri) => _inTurn(uri, () async => _close(uri));

  void _close(String uri) {
    _ready.remove(uri)?.ignore();
    if (_documents.remove(uri) == null) return;
    final client = _client;
    if (client == null || client.ended) return;
    client.notify('textDocument/didClose', {
      'textDocument': {'uri': uri},
    });
  }

  @override
  Future<List<CodeToken>> tokensOf(String uri) async {
    final client = await _readyFor(uri);
    if (!_provides(client, 'semanticTokensProvider')) return const [];
    final answer = await client.request('textDocument/semanticTokens/full', {
      'textDocument': {'uri': uri},
    });
    final data = switch (answer) {
      {'data': final List<Object?> data} => data.cast<int>(),
      _ => const <int>[],
    };
    final tokens = <CodeToken>[];
    var line = 0;
    var start = 0;
    // Each token is five numbers: its line after the last's, its start
    // after the last's on the same line, its length, its type and its
    // modifiers' bits, by the legend.
    for (var at = 0; at + 4 < data.length; at += 5) {
      line += data[at];
      start = data[at] == 0 ? start + data[at + 1] : data[at + 1];
      final type = data[at + 3];
      final bits = data[at + 4];
      tokens.add(
        CodeToken(
          line: line,
          start: start,
          length: data[at + 2],
          type: type < _types.length ? _types[type] : '',
          modifiers: [
            for (final (bit, name) in _modifiers.indexed)
              if (bits & (1 << bit) != 0) name,
          ],
        ),
      );
    }
    return tokens;
  }

  @override
  Future<List<CodeSymbol>> symbolsOf(String uri) async {
    final client = await _readyFor(uri);
    if (!_provides(client, 'documentSymbolProvider')) return const [];
    final answer = await client.request('textDocument/documentSymbol', {
      'textDocument': {'uri': uri},
    });
    return [
      if (answer is List)
        for (final item in answer) ?_symbolOf(item),
    ];
  }

  @override
  Future<List<CodePlace>> definitionAt(
    String uri,
    CodePosition position,
  ) async {
    final client = await _readyFor(uri);
    if (!_provides(client, 'definitionProvider')) return const [];
    final answer = await client.request(
      'textDocument/definition',
      _at(uri, position),
    );
    return _placesIn(answer);
  }

  @override
  Future<List<CodePlace>> usagesAt(String uri, CodePosition position) async {
    final client = await _readyFor(uri);
    if (!_provides(client, 'referencesProvider')) return const [];
    final answer = await client.request('textDocument/references', {
      ..._at(uri, position),
      'context': {'includeDeclaration': false},
    });
    return _placesIn(answer)..sort(_byPlace);
  }

  @override
  Future<List<CodePlace>> implementationsAt(
    String uri,
    CodePosition position,
  ) async {
    final client = await _readyFor(uri);
    if (!_provides(client, 'implementationProvider')) return const [];
    final answer = await client.request(
      'textDocument/implementation',
      _at(uri, position),
    );
    return _placesIn(answer)..sort(_byPlace);
  }

  @override
  Future<String?> hoverAt(String uri, CodePosition position) async {
    final client = await _readyFor(uri);
    if (!_provides(client, 'hoverProvider')) return null;
    final answer = await client.request(
      'textDocument/hover',
      _at(uri, position),
    );
    if (answer is! Map<String, Object?>) return null;
    final text = _markdownOf(answer['contents']).trim();
    return text.isEmpty ? null : text;
  }

  @override
  Future<void> serveFolder(String folder) async {
    if (folder == root || _folders.contains(folder)) return;
    _folders.add(folder);
    _foldersMoved(_client, added: [folder]);
  }

  @override
  Future<void> leaveFolder(String folder) async {
    if (!_folders.remove(folder)) return;
    _foldersMoved(_client, removed: [folder]);
  }

  /// Tells [client], its server when one runs, that its workspace's
  /// folders moved.
  void _foldersMoved(
    LspClient? client, {
    List<String> added = const [],
    List<String> removed = const [],
  }) {
    if (client == null || client.ended) return;
    if (added.isEmpty && removed.isEmpty) return;
    Map<String, Object?> named(String folder) => {
      'uri': Uri.directory(folder).toString(),
      'name': folder.substring(folder.lastIndexOf('/') + 1),
    };
    client.notify('workspace/didChangeWorkspaceFolders', {
      'event': {
        'added': [for (final folder in added) named(folder)],
        'removed': [for (final folder in removed) named(folder)],
      },
    });
  }

  @override
  Future<void> stop() async {
    _stopped = true;
    final starting = _starting;
    if (starting != null) {
      // One it was starting stops itself as it comes ([_start]).
      await starting.then((_) {}, onError: (Object _) {});
    }
    await _client?.stop();
    _client = null;
  }

  /// Its server, started when none runs.
  Future<LspClient> _running() {
    if (_stopped) {
      return Future.error(
        LspException('${language.id}\'s language server was stopped'),
      );
    }
    final client = _client;
    if (client != null && !client.ended) return Future.value(client);
    return _starting ??= _start().whenComplete(() => _starting = null);
  }

  /// Starts its server, and opens in it each document open.
  Future<LspClient> _start() async {
    final served = [..._folders];
    final client = await LspClient.start(
      language.command,
      root: root,
      folders: served,
      environment: language.environment,
      initializationOptions: language.initializationOptions,
      deadline: deadline,
    );
    if (_stopped) {
      await client.stop();
      throw LspException('${language.id}\'s language server was stopped');
    }
    final legend = switch (client.capabilities['semanticTokensProvider']) {
      {'legend': final Map<String, Object?> legend} => legend,
      _ => const <String, Object?>{},
    };
    _types = [...?(legend['tokenTypes'] as List?)?.cast<String>()];
    _modifiers = [...?(legend['tokenModifiers'] as List?)?.cast<String>()];
    // Folders served or left while it started.
    _foldersMoved(
      client,
      added: [
        for (final folder in _folders)
          if (!served.contains(folder)) folder,
      ],
      removed: [
        for (final folder in served)
          if (!_folders.contains(folder)) folder,
      ],
    );
    final since = client.begun;
    for (final uri in _documents.keys) {
      client.notify('textDocument/didOpen', _opening(uri));
    }
    if (_documents.isNotEmpty) {
      final ready = client.settled(since);
      for (final uri in _documents.keys) {
        _ready[uri] = ready;
      }
      await ready;
    }
    return _client = client;
  }

  /// Its server, started when none runs, once the document at [uri] is
  /// ready to be asked of.
  Future<LspClient> _readyFor(String uri) async {
    final client = await _running();
    await _ready[uri];
    return client;
  }

  Map<String, Object?> _opening(String uri) {
    final document = _documents[uri]!;
    return {
      'textDocument': {
        'uri': uri,
        'languageId': language.documentIdOf(uri),
        'version': document.version,
        'text': document.text,
      },
    };
  }

  static Map<String, Object?> _at(String uri, CodePosition position) => {
    'textDocument': {'uri': uri},
    'position': {'line': position.line, 'character': position.character},
  };

  /// Whether [client]'s server said it has [capability].
  static bool _provides(LspClient client, String capability) =>
      switch (client.capabilities[capability]) {
        null || false => false,
        _ => true,
      };

  static CodeRange? _rangeOf(Object? range) => switch (range) {
    {
      'start': {'line': final int line, 'character': final int character},
      'end': {'line': final int endLine, 'character': final int endCharacter},
    } =>
      (
        start: (line: line, character: character),
        end: (line: endLine, character: endCharacter),
      ),
    _ => null,
  };

  /// A `DocumentSymbol`, or a `SymbolInformation` with no children.
  static CodeSymbol? _symbolOf(Object? item) {
    if (item is! Map<String, Object?>) return null;
    final range =
        _rangeOf(item['range']) ??
        _rangeOf((item['location'] as Map<String, Object?>?)?['range']);
    if (range == null) return null;
    return CodeSymbol(
      name: '${item['name'] ?? ''}',
      kind: item['kind'] as int? ?? 0,
      range: range,
      selection: _rangeOf(item['selectionRange']) ?? range,
      children: [
        if (item['children'] case final List<Object?> children)
          for (final child in children) ?_symbolOf(child),
      ],
    );
  }

  /// The places of an answer of `Location`s or `LocationLink`s, one of
  /// them alone, or none.
  static List<CodePlace> _placesIn(Object? answer) => [
    for (final item in answer is List ? answer : [answer]) ?_placeOf(item),
  ];

  /// [a] before [b] by their documents' URIs, then their lines and
  /// columns.
  static int _byPlace(CodePlace a, CodePlace b) {
    final byUri = a.uri.compareTo(b.uri);
    if (byUri != 0) return byUri;
    final (start: at, end: _) = a.range;
    final (start: other, end: _) = b.range;
    final byLine = at.line.compareTo(other.line);
    return byLine != 0 ? byLine : at.character.compareTo(other.character);
  }

  /// A `Location`, or a `LocationLink` by its name's span.
  static CodePlace? _placeOf(Object? item) {
    if (item is! Map<String, Object?>) return null;
    final uri = item['targetUri'] ?? item['uri'];
    final range = _rangeOf(item['targetSelectionRange'] ?? item['range']);
    if (uri is! String || range == null) return null;
    return (uri: uri, range: range);
  }

  /// A hover's contents as Markdown: `MarkupContent`, a `MarkedString`,
  /// or a list of them.
  static String _markdownOf(Object? contents) => switch (contents) {
    final String text => text,
    {'language': final String language, 'value': final String value} =>
      '```$language\n$value\n```',
    {'value': final String value} => value,
    final List<Object?> items => [
      for (final item in items) _markdownOf(item),
    ].where((text) => text.isNotEmpty).join('\n\n'),
    _ => '',
  };
}
