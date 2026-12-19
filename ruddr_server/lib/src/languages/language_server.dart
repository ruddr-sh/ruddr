import 'dart:async';

import 'languages.dart';
import 'lsp_client.dart';

export 'lsp_client.dart'
    show LspCancel, LspCancelled, LspException, LspUnstarted;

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

/// How a symbol is used at one of its places in a document
/// ([LanguageServer.placesAt]), as its server tells it: [text] where it
/// tells none.
enum CodeUse { text, read, write }

/// One of the places of a document's symbol ([LanguageServer.placesAt]):
/// its span, and how the symbol is used there.
typedef CodeHighlight = ({CodeRange range, CodeUse use});

/// A symbol of a server's workspace found by its name
/// ([LanguageServer.symbolsNamed]): its name, its kind as [CodeSymbol]'s,
/// what holds it, as its server names it, and where it's declared.
typedef CodeFound = ({
  String name,
  int kind,
  String? container,
  CodePlace place,
});

/// A part of a document's code a server may lack (S198; other-agents.md,
/// Ten parts), as its `initialize` says: its symbols
/// ([LanguageServer.symbolsOf]) and a symbol's places ([LanguageServer
/// .placesAt]).
enum CodePart { symbols, places }

/// What a review asks of a language (S116; SPEC §27, D15), whichever its
/// server: a document's tokens, its symbols, a position's definition and
/// hover, its symbol's places, and its workspace's symbols by name (S198).
/// A review asks this, never a language's own.
///
/// A document is opened with its text before it's asked of; a call fails
/// with [LspException] when the server can't answer it. A document holds
/// one text at a time, and the server reads every other document through
/// the texts open, so who reads one at a text of their own reads it in
/// [reading], and says what it holds after.
///
/// **One queue** (S172): its opens, readings, keeps and closes, and the
/// folders it serves or leaves, take their turns one at a time, whatever
/// their document, so no document changes while another's ask is
/// answered. They go in the order they came, but an ask, a reading that
/// isn't a code read ([reading]'s `code`), goes before the code reads that
/// haven't begun ahead of it, and only those: never before an earlier ask
/// or change.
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
  /// waits for the turns before it.
  Future<void> open(String uri, String text);

  /// Runs [read] in its turn, once the document at [uri] holds [text],
  /// opened as [open] opens it, and puts no other text in any document
  /// until [read] ends: so what [read] asks of the document is of [text],
  /// and never of a text opened meanwhile, as a review's later head. Then,
  /// before any other turn, the document holds what [leaving] gives, or is
  /// closed for null, when given: so a reader of a text no longer current,
  /// as an older head's, leaves the current one, for the documents that
  /// read it. A document that held [text] already as the turn began is
  /// sent none (S172), and stays as it was after, [leaving] never read.
  ///
  /// When [current] is given, it's asked in [read]'s turn, as [text]
  /// would go in, after all it awaited: no puts nothing there, runs no
  /// [read], and answers null, so a text that went stale while it waited,
  /// as an older head's, never goes in for the documents that read it.
  ///
  /// With [code], it's a code read, a file's tokens and symbols, which
  /// lets the asks after it go first while it hasn't begun, and no
  /// change; without, it's an ask, which goes before the code reads
  /// waiting ahead of it. Once [cancel] is cancelled, it answers null: one
  /// waiting for its turn runs no [read] when it comes, and one under way
  /// runs none if it hasn't yet, its calls given [cancel] failing
  /// ([LspClient.request]). A caller that stops waiting as it's
  /// cancelled waits for [LspCancel.whenCancelled] beside it, as a
  /// review's read-ahead does.
  Future<T?> reading<T>(
    String uri,
    String text,
    Future<T> Function() read, {
    Future<String?> Function()? leaving,
    bool Function()? current,
    bool code = false,
    LspCancel? cancel,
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

  /// The parts of a document's code its server lacks (S198), as its
  /// `initialize` said: asked once a document's turn started it, in a
  /// [reading]; none while no process runs.
  Set<CodePart> get lacks;

  /// The places of the symbol at [position] of the document at [uri]
  /// (S198), in that document, each with how it's used there, in their
  /// order in it; given up once [cancel] is cancelled, failing with
  /// [LspCancelled].
  Future<List<CodeHighlight>> placesAt(
    String uri,
    CodePosition position, {
    LspCancel? cancel,
  });

  /// The symbols of its workspace whose names match [words] (S198), as
  /// its server finds them, in its order, in its turn as an ask: none
  /// while no process runs, which it starts none for. Given up once
  /// [cancel] is cancelled, failing with [LspCancelled].
  Future<List<CodeFound>> symbolsNamed(String words, {LspCancel? cancel});

  /// Where what's at [position] of the document at [uri] is defined;
  /// given up once [cancel] is cancelled, failing with [LspCancelled].
  Future<List<CodePlace>> definitionAt(
    String uri,
    CodePosition position, {
    LspCancel? cancel,
  });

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
  /// [uri], as Markdown; null for nothing. Given up once [cancel] is
  /// cancelled, failing with [LspCancelled].
  Future<String?> hoverAt(
    String uri,
    CodePosition position, {
    LspCancel? cancel,
  });

  /// Serves [folder] too, in its workspace, from now on (S161), as a
  /// review's base once it's exported: told to the server running, and to
  /// each it starts after, in its turn. Nothing for one it serves already.
  Future<void> serveFolder(String folder);

  /// Serves [folder] no more, as a review's base no longer its own, in
  /// its turn.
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

  /// The turns waiting, in the order they came ([LanguageServer]'s one
  /// queue), and whether one is under way.
  final _waiting = <_Turn>[];
  var _turning = false;

  @override
  Future<void> open(String uri, String text) => _inTurn(() => _open(uri, text));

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
    bool code = false,
    LspCancel? cancel,
  }) {
    bool cancelled() => cancel?.cancelled ?? false;
    return _inTurn<T?>(() async {
      if (cancelled()) return null;
      final held = holds(uri, text);
      try {
        if (!await _open(uri, text, current: current, cancel: cancel)) {
          return null;
        }
        if (cancelled()) return null;
        return await read();
      } finally {
        if (leaving != null && !held) await _leave(uri, leaving);
      }
    }, kind: code ? _TurnKind.code : _TurnKind.ask);
  }

  @override
  Future<void> keep(String uri, Future<String?> Function() text) =>
      _inTurn(() => _leave(uri, text));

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

  /// Runs [work] in its turn ([LanguageServer]'s one queue), its own
  /// failing it alone: as [kind], a change unless said, which [_turnNext]
  /// orders by.
  Future<T> _inTurn<T>(
    Future<T> Function() work, {
    _TurnKind kind = _TurnKind.change,
  }) {
    final done = Completer<T>();
    _waiting.add(
      _Turn(kind, () async {
        try {
          done.complete(await work());
        } on Object catch (error, stack) {
          done.completeError(error, stack);
        }
      }),
    );
    _turnNext();
    return done.future;
  }

  /// Starts the next turn, unless one is under way: the first waiting,
  /// but for an ask right after the code reads at the head of the queue,
  /// which goes before them. A change never goes before a code read, as
  /// a close before the read that opens its document again.
  void _turnNext() {
    if (_turning || _waiting.isEmpty) return;
    final after = _waiting.indexWhere(
      (turn) => turn.kind != _TurnKind.code,
    );
    final next = after > 0 && _waiting[after].kind == _TurnKind.ask ? after : 0;
    final turn = _waiting.removeAt(next);
    _turning = true;
    unawaited(
      Future<void>.value().then((_) => turn.run()).whenComplete(() {
        _turning = false;
        _turnNext();
      }),
    );
  }

  /// Gives the document at [uri] [text], opened when it isn't, unless
  /// [current] says no once its server runs: false then, with the
  /// document untouched. Its analysis is waited for until [cancel] is
  /// cancelled.
  Future<bool> _open(
    String uri,
    String text, {
    bool Function()? current,
    LspCancel? cancel,
  }) async {
    final client = await _running();
    if (current != null && !current()) return false;
    final had = _documents[uri];
    if (had?.text == text) {
      await _until(_ready[uri], cancel);
      return true;
    }
    final version = (had?.version ?? 0) + 1;
    _documents[uri] = (text: text, version: version);
    if (had == null) {
      final since = client.begun;
      client.notify('textDocument/didOpen', _opening(uri));
      // A document of a project it had none open of yet is analyzed in
      // the background: a call before it ends may find no project.
      await _until(_ready[uri] = client.settled(since), cancel);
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

  /// [ready], awaited until [cancel] is cancelled.
  static Future<void> _until(Future<void>? ready, LspCancel? cancel) async {
    if (ready == null) return;
    if (cancel == null) return ready;
    await Future.any([ready, cancel.whenCancelled]);
  }

  @override
  Future<void> close(String uri) => _inTurn(() async => _close(uri));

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
  Set<CodePart> get lacks {
    final client = _client;
    if (client == null || client.ended) return const {};
    return {
      if (!_provides(client, 'documentSymbolProvider')) CodePart.symbols,
      if (!_provides(client, 'documentHighlightProvider')) CodePart.places,
    };
  }

  @override
  Future<List<CodeHighlight>> placesAt(
    String uri,
    CodePosition position, {
    LspCancel? cancel,
  }) async {
    final client = await _readyFor(uri);
    if (!_provides(client, 'documentHighlightProvider')) return const [];
    final answer = await client.request(
      'textDocument/documentHighlight',
      _at(uri, position),
      null,
      cancel,
    );
    final places = <CodeHighlight>[
      if (answer is List)
        for (final item in answer)
          if (item case {'range': final Object? range})
            if (_rangeOf(range) case final range?)
              (
                range: range,
                use: switch ((item as Map<String, Object?>)['kind']) {
                  2 => CodeUse.read,
                  3 => CodeUse.write,
                  _ => CodeUse.text,
                },
              ),
    ];
    return places..sort(
      (a, b) =>
          _byPlace((uri: uri, range: a.range), (uri: uri, range: b.range)),
    );
  }

  @override
  Future<List<CodeFound>> symbolsNamed(String words, {LspCancel? cancel}) =>
      _inTurn(() async {
        final client = _client;
        if (_stopped || client == null || client.ended) return const [];
        if (!_provides(client, 'workspaceSymbolProvider')) return const [];
        final answer = await client.request(
          'workspace/symbol',
          {'query': words},
          null,
          cancel,
        );
        return [
          if (answer is List)
            for (final item in answer) ?_foundOf(item),
        ];
      }, kind: _TurnKind.ask);

  @override
  Future<List<CodePlace>> definitionAt(
    String uri,
    CodePosition position, {
    LspCancel? cancel,
  }) async {
    final client = await _readyFor(uri);
    if (!_provides(client, 'definitionProvider')) return const [];
    final answer = await client.request(
      'textDocument/definition',
      _at(uri, position),
      null,
      cancel,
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
  Future<String?> hoverAt(
    String uri,
    CodePosition position, {
    LspCancel? cancel,
  }) async {
    final client = await _readyFor(uri);
    if (!_provides(client, 'hoverProvider')) return null;
    final answer = await client.request(
      'textDocument/hover',
      _at(uri, position),
      null,
      cancel,
    );
    if (answer is! Map<String, Object?>) return null;
    final text = _markdownOf(answer['contents']).trim();
    return text.isEmpty ? null : text;
  }

  @override
  Future<void> serveFolder(String folder) => _inTurn(() async {
    if (folder == root || _folders.contains(folder)) return;
    _folders.add(folder);
    _foldersMoved(_client, added: [folder]);
  });

  @override
  Future<void> leaveFolder(String folder) => _inTurn(() async {
    if (!_folders.remove(folder)) return;
    _foldersMoved(_client, removed: [folder]);
  });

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
      settings: language.settings,
      deadline: deadline,
      reportsAnalysis: language.reportsAnalysis,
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
        switch (item['location']) {
          {'range': final Object? range} => _rangeOf(range),
          _ => null,
        };
    if (range == null) return null;
    return CodeSymbol(
      name: '${item['name'] ?? ''}',
      kind: _kindOf(item['kind']),
      range: range,
      selection: _rangeOf(item['selectionRange']) ?? range,
      children: [
        if (item['children'] case final List<Object?> children)
          for (final child in children) ?_symbolOf(child),
      ],
    );
  }

  /// A `SymbolInformation`, or a `WorkspaceSymbol` whose location has its
  /// range; null for one that names none.
  static CodeFound? _foundOf(Object? item) {
    if (item case {
      'name': final String name,
      'location': final Object? location,
    }) {
      final place = _placeOf(location);
      if (place == null) return null;
      return (
        name: name,
        kind: _kindOf((item as Map<String, Object?>)['kind']),
        container: switch (item['containerName']) {
          final String container when container.isNotEmpty => container,
          _ => null,
        },
        place: place,
      );
    }
    return null;
  }

  /// A symbol's kind, as LSP numbers them; 0 for one that's no number, as
  /// a server may send, so the symbol stays.
  static int _kindOf(Object? kind) => kind is int ? kind : 0;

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

/// A turn of a [LspLanguageServer]'s one queue: its kind, and what it
/// runs, which never fails.
final class _Turn {
  _Turn(this.kind, this.run);

  final _TurnKind kind;
  final Future<void> Function() run;
}

/// What a turn of a [LspLanguageServer]'s one queue is, which orders it.
enum _TurnKind {
  /// A code read: a file's tokens and symbols.
  code,

  /// A reading that isn't a code read: a definition, a hover, usages, a
  /// symbol's places; the workspace's symbols by name (S198).
  ask,

  /// An open, a keep or a close of a document, or a folder served or
  /// left.
  change,
}
