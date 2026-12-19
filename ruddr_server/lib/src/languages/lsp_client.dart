import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:io' as io show pid;
import 'dart:typed_data';

import '../process_end.dart';

/// A call a language server answered with an error, or one it couldn't
/// answer: it ended, was stopped, or let the call's deadline pass.
final class LspException implements Exception {
  const LspException(this.message, {this.code});

  final String message;

  /// The JSON-RPC error code it answered with, when it answered one.
  final int? code;

  @override
  String toString() => message;
}

/// A server that couldn't start (S198): its command didn't run, or it
/// ended or failed before it was initialized. Who reads a file's code
/// takes it as a language lacking every part of it, for that read.
final class LspUnstarted extends LspException {
  const LspUnstarted(super.message);
}

/// A call given up because its [LspCancel] was cancelled (S172): never
/// made when that came first, else told to the server to cancel, its
/// answer dropped.
final class LspCancelled extends LspException {
  const LspCancelled(super.message);
}

/// What gives up a call (S172), as a newer read-ahead gives up an older
/// one: once [cancel]led, a call not made yet is never made, and one made
/// is cancelled ([LspClient.request]).
final class LspCancel {
  final _cancelled = Completer<void>();

  /// Whether it was cancelled.
  bool get cancelled => _cancelled.isCompleted;

  /// Completes once it's cancelled.
  Future<void> get whenCancelled => _cancelled.future;

  /// Cancels what it gives up; nothing once it did.
  void cancel() {
    if (!_cancelled.isCompleted) _cancelled.complete();
  }
}

/// A language server's process (S116; SPEC §27, D15), spoken to by
/// JSON-RPC 2.0 over its stdin and stdout, each message framed by its
/// `Content-Length` header, as LSP's base protocol says.
///
/// [start] starts it and initializes it: `initialize`, with what a
/// review asks of it, then `initialized`. Each [request] carries an id of
/// its own and a deadline, after which it fails and the server is told
/// to cancel it; a [notify] carries none. What the server asks of Ruddr
/// is answered: its configuration with nothing, so it keeps its own, and
/// its registrations and progress taken; anything else is a method Ruddr
/// doesn't have. Its reports of its work (`$/progress`) are kept, so a
/// document opened is asked of once the analysis it began ended
/// ([settled]); its other notifications, as its logs and diagnostics, are
/// dropped.
///
/// A server that ends, of itself or stopped, ends each call waiting with
/// [LspException], and takes no more: who uses it starts another at its
/// next need ([LanguageServer]). It's stopped by its own pid ([stop]),
/// asked to shut down first.
final class LspClient {
  LspClient._(this._process, this.deadline, this.reportsAnalysis);

  final Process _process;

  /// How long a call waits for its answer, unless it says.
  final Duration deadline;

  /// Whether its server reports its analysis of each document it's given
  /// by `$/progress` (L464), as Dart's does under its `ANALYZING` token,
  /// in place of its `$/analyzerStatus`: [settled] waits for it, however
  /// late it comes.
  final bool reportsAnalysis;

  /// What the server said it can do, as its `initialize` answered.
  Map<String, Object?> capabilities = const {};

  final _pending = <int, _Call>{};
  var _next = 0;

  /// The work the server reported begun and not ended yet (`$/progress`),
  /// by its token, how many it began in all, and who waits for it to end
  /// ([settled]).
  final _working = <Object?>{};
  var _begun = 0;
  final _settling = <Completer<void>>[];

  /// Whether the server reported no work in the time [settled] gave it,
  /// never having reported any: it isn't waited for again.
  var _reportsNone = false;
  var _bytes = Uint8List(0);
  String? _endedBecause;
  final _ended = Completer<void>();

  /// What a review asks of a server, as `initialize` tells it: semantic
  /// tokens of a whole document, its symbols nested, of every kind LSP
  /// names, definitions as links, hovers in Markdown, a symbol's places in
  /// a document and the workspace's symbols by name (S198), positions in
  /// UTF-16 code units.
  static const _asked = {
    'general': {
      'positionEncodings': ['utf-16'],
    },
    'window': {'workDoneProgress': true},
    'workspace': {
      'workspaceFolders': true,
      'symbol': {
        'dynamicRegistration': false,
        'symbolKind': {'valueSet': _symbolKinds},
      },
    },
    'textDocument': {
      'synchronization': {'dynamicRegistration': false},
      'semanticTokens': {
        'dynamicRegistration': false,
        'requests': {'full': true},
        'tokenTypes': [
          'namespace', 'type', 'class', 'enum', 'interface', 'struct', //
          'typeParameter', 'parameter', 'variable', 'property',
          'enumMember', 'event', 'function', 'method', 'macro', 'keyword',
          'modifier', 'comment', 'string', 'number', 'regexp', 'operator',
          'decorator', 'annotation', 'boolean',
        ],
        'tokenModifiers': [
          'declaration', 'definition', 'readonly', 'static', 'deprecated', //
          'abstract', 'async', 'modification', 'documentation',
          'defaultLibrary',
        ],
        'formats': ['relative'],
        'multilineTokenSupport': false,
        'overlappingTokenSupport': false,
      },
      'documentSymbol': {
        'dynamicRegistration': false,
        'hierarchicalDocumentSymbolSupport': true,
        'symbolKind': {'valueSet': _symbolKinds},
      },
      'documentHighlight': {'dynamicRegistration': false},
      'definition': {'dynamicRegistration': false, 'linkSupport': true},
      'references': {'dynamicRegistration': false},
      'implementation': {'dynamicRegistration': false, 'linkSupport': true},
      'hover': {
        'dynamicRegistration': false,
        'contentFormat': ['markdown', 'plaintext'],
      },
    },
  };

  /// Every symbol kind LSP names, from a file (1) to a type parameter
  /// (26): a server told none sends only the first 18.
  static const _symbolKinds = [
    1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, //
    14, 15, 16, 17, 18, 19, 20, 21, 22, 23, 24, 25, 26,
  ];

  /// What the server may ask that Ruddr takes with an empty answer.
  static const _taken = {
    'client/registerCapability',
    'client/unregisterCapability',
    'window/workDoneProgress/create',
    'window/showMessageRequest',
    'workspace/semanticTokens/refresh',
    'workspace/codeLens/refresh',
    'workspace/inlayHint/refresh',
    'workspace/diagnostic/refresh',
  };

  /// Starts [command] in [root], the folder it serves, with [folders] its
  /// workspace's too, [environment] over the server's own variables, and
  /// initializes it with [initializationOptions], then tells it [settings],
  /// when there are any; each call waits for [deadline] unless it says.
  /// With [reportsAnalysis], its server reports its analysis of each
  /// document it's given ([settled]).
  ///
  /// Throws [LspUnstarted] for a command that can't start, or a server
  /// that doesn't initialize.
  static Future<LspClient> start(
    List<String> command, {
    required String root,
    List<String> folders = const [],
    Map<String, String> environment = const {},
    Map<String, Object?> initializationOptions = const {},
    Map<String, Object?> settings = const {},
    Duration deadline = const Duration(seconds: 60),
    bool reportsAnalysis = false,
  }) async {
    final Process process;
    try {
      process = await Process.start(
        command.first,
        command.sublist(1),
        workingDirectory: root,
        environment: environment.isEmpty ? null : environment,
      );
    } on ProcessException catch (error) {
      throw LspUnstarted('${command.first} can\'t start: ${error.message}');
    }
    final client = LspClient._(process, deadline, reportsAnalysis).._listen();
    try {
      final answer = await client.request('initialize', {
        'processId': io.pid,
        'clientInfo': {'name': 'ruddr'},
        'rootUri': Uri.directory(root).toString(),
        'workspaceFolders': [
          for (final folder in [root, ...folders])
            {
              'uri': Uri.directory(folder).toString(),
              'name': folder.substring(folder.lastIndexOf('/') + 1),
            },
        ],
        'capabilities': _asked,
        'initializationOptions': initializationOptions,
      });
      if (answer case {'capabilities': final Map<String, Object?> can}) {
        client.capabilities = can;
      }
      client.notify('initialized', const <String, Object?>{});
      if (settings.isNotEmpty) {
        client.notify('workspace/didChangeConfiguration', {
          'settings': settings,
        });
      }
    } on LspException catch (error) {
      await client.stop();
      throw LspUnstarted('${command.first} didn\'t start: ${error.message}');
    } on Object {
      await client.stop();
      rethrow;
    }
    return client;
  }

  /// Its process's pid.
  int get pid => _process.pid;

  /// Whether it ended, so it takes no more calls.
  bool get ended => _endedBecause != null;

  /// Completes once it ended.
  Future<void> get done => _ended.future;

  /// Asks [method] with [params], and completes with its answer's result,
  /// within [within], else [deadline]. Once [cancel] is cancelled, it's
  /// never asked, or, asked already, the server is told to cancel it and
  /// it fails at once, its answer dropped (S172).
  ///
  /// Throws [LspException] for an error it answered with, a deadline
  /// passed, or a server that ended; [LspCancelled] once [cancel] was.
  Future<Object?> request(
    String method, [
    Object? params,
    Duration? within,
    LspCancel? cancel,
  ]) {
    final why = _endedBecause;
    if (why != null) return Future.error(LspException(why));
    if (cancel?.cancelled ?? false) {
      return Future.error(LspCancelled('$method was cancelled'));
    }
    final id = ++_next;
    final wait = within ?? deadline;
    final answer = Completer<Object?>();
    final timer = Timer(wait, () {
      if (_pending.remove(id) == null) return;
      answer.completeError(
        LspException('$method had no answer within ${_said(wait)}'),
      );
      notify(r'$/cancelRequest', {'id': id});
    });
    _pending[id] = _Call(method, answer, timer);
    if (cancel != null) {
      unawaited(
        cancel.whenCancelled.then((_) {
          final call = _pending.remove(id);
          if (call == null) return;
          call.timer.cancel();
          notify(r'$/cancelRequest', {'id': id});
          call.answer.completeError(LspCancelled('$method was cancelled'));
        }),
      );
    }
    _send({
      'jsonrpc': '2.0',
      'id': id,
      'method': method,
      'params': ?params,
    });
    return answer.future;
  }

  /// Tells it [method] with [params], which it doesn't answer.
  void notify(String method, [Object? params]) =>
      _send({'jsonrpc': '2.0', 'method': method, 'params': ?params});

  /// How many works the server reported begun so far, by `$/progress`.
  int get begun => _begun;

  /// Completes once the work the server reported begun after [since], a
  /// [begun] read before, ended, as its analysis of a document just
  /// opened: a call before it may be answered as though the document had
  /// no project yet, as Dart's answers a definition with none.
  ///
  /// One that [reportsAnalysis] is waited for until its analysis begun
  /// after [since], or under way as it's called, ended, however late it
  /// begins (L464): Dart's stays under way until nothing waits, so its end
  /// comes after the document's. Any other isn't waited for once it
  /// reported no work within [first], nor ever again once it reported
  /// none at all. None is waited for longer than [within].
  Future<void> settled(
    int since, {
    Duration first = const Duration(milliseconds: 500),
    Duration within = const Duration(seconds: 30),
  }) async {
    final waited = Stopwatch()..start();
    final underWay = _working.isNotEmpty;
    while (!ended) {
      final began = _begun > since;
      if (reportsAnalysis) {
        if ((began || underWay) && _working.isEmpty) return;
      } else {
        if (began && _working.isEmpty) return;
        if (!began && (_reportsNone || waited.elapsed >= first)) {
          if (_begun == 0) _reportsNone = true;
          return;
        }
      }
      if (waited.elapsed >= within) return;
      final moved = Completer<void>();
      _settling.add(moved);
      await moved.future.timeout(
        (began || reportsAnalysis ? within : first) - waited.elapsed,
        onTimeout: () {},
      );
    }
  }

  /// Takes the server's report of its work, `$/progress`: its begin, its
  /// end.
  void _progressed(Object? params) {
    if (params case {
      'token': final Object? token,
      'value': {'kind': final String kind},
    }) {
      if (kind == 'begin' && _working.add(token)) _begun++;
      if (kind == 'end') _working.remove(token);
      _settled();
    }
  }

  /// Wakes those waiting in [settled].
  void _settled() {
    final settling = [..._settling];
    _settling.clear();
    for (final moved in settling) {
      if (!moved.isCompleted) moved.complete();
    }
  }

  /// Stops it by its pid ([endProcess]): asked to shut down and exit
  /// first, while it runs, then by its signals. Each call waiting fails.
  Future<void> stop() async {
    await endProcess(
      _process,
      ask: ended
          ? null
          : () async {
              try {
                await request('shutdown', null, const Duration(seconds: 5));
              } on LspException {
                // Deaf to it: the exit, then the signals.
              }
              notify('exit');
            },
    );
    _end('the language server was stopped');
  }

  void _listen() {
    _process.stdout.listen(
      _take,
      onError: (Object error) => _end('the language server ended: $error'),
      onDone: () => _end('the language server ended'),
    );
    unawaited(_process.stderr.drain<void>().catchError((_) {}));
    unawaited(_process.stdin.done.catchError((_) {}));
    unawaited(
      _process.exitCode.then(
        (code) => _end('the language server ended with exit code $code'),
      ),
    );
  }

  /// Takes [chunk] of its output, and handles each message it completes.
  void _take(List<int> chunk) {
    _bytes =
        (BytesBuilder(copy: false)
              ..add(_bytes)
              ..add(chunk))
            .takeBytes();
    while (true) {
      final end = _headerEnd(_bytes);
      if (end < 0) return;
      final length = _lengthIn(
        latin1.decode(Uint8List.sublistView(_bytes, 0, end)),
      );
      if (length == null) {
        _end('the language server wrote a message with no Content-Length');
        unawaited(stop());
        return;
      }
      final start = end + 4;
      if (_bytes.length < start + length) return;
      final body = utf8.decode(
        Uint8List.sublistView(_bytes, start, start + length),
        allowMalformed: true,
      );
      _bytes = Uint8List.fromList(
        Uint8List.sublistView(_bytes, start + length),
      );
      final Object? message;
      try {
        message = jsonDecode(body);
      } on FormatException {
        continue;
      }
      if (message is Map<String, Object?>) _handle(message);
    }
  }

  void _handle(Map<String, Object?> message) {
    final id = message['id'];
    if (message['method'] case final String method) {
      if (id != null) {
        _answer(id, method, message['params']);
      } else if (method == r'$/progress') {
        _progressed(message['params']);
      }
      return;
    }
    if (id is! int) return;
    // Answered after its deadline: dropped.
    final call = _pending.remove(id);
    if (call == null) return;
    call.timer.cancel();
    if (message['error'] case final Map<String, Object?> error) {
      call.answer.completeError(
        LspException(
          '${call.method}: ${error['message']}',
          code: error['code'] as int?,
        ),
      );
    } else {
      call.answer.complete(message['result']);
    }
  }

  /// Answers the server's call [id] of [method].
  void _answer(Object id, String method, Object? params) {
    if (method == 'workspace/configuration') {
      final items = switch (params) {
        {'items': final List<Object?> items} => items,
        _ => const <Object?>[],
      };
      _send({
        'jsonrpc': '2.0',
        'id': id,
        'result': [for (final _ in items) null],
      });
    } else if (_taken.contains(method)) {
      _send({'jsonrpc': '2.0', 'id': id, 'result': null});
    } else {
      _send({
        'jsonrpc': '2.0',
        'id': id,
        'error': {'code': -32601, 'message': 'Ruddr has no $method'},
      });
    }
  }

  void _send(Map<String, Object?> message) {
    if (ended) return;
    final body = utf8.encode(jsonEncode(message));
    try {
      _process.stdin.add(
        (BytesBuilder(copy: false)
              ..add(ascii.encode('Content-Length: ${body.length}\r\n\r\n'))
              ..add(body))
            .takeBytes(),
      );
    } on Object catch (error) {
      _end('the language server can\'t be written to: $error');
    }
  }

  /// Ends it for [why]: each call waiting fails with it.
  void _end(String why) {
    if (_endedBecause != null) return;
    _endedBecause = why;
    for (final call in _pending.values) {
      call.timer.cancel();
      call.answer.completeError(LspException(why));
    }
    _pending.clear();
    _ended.complete();
    _settled();
  }

  /// Where [bytes]' first header ends, before its blank line; -1 before
  /// it came whole.
  static int _headerEnd(Uint8List bytes) {
    for (var at = 0; at + 3 < bytes.length; at++) {
      if (bytes[at] == 13 &&
          bytes[at + 1] == 10 &&
          bytes[at + 2] == 13 &&
          bytes[at + 3] == 10) {
        return at;
      }
    }
    return -1;
  }

  /// The body's length a [header] names; null for none.
  static int? _lengthIn(String header) {
    for (final line in header.split('\r\n')) {
      final colon = line.indexOf(':');
      if (colon < 0) continue;
      if (line.substring(0, colon).trim().toLowerCase() == 'content-length') {
        return int.tryParse(line.substring(colon + 1).trim());
      }
    }
    return null;
  }

  static String _said(Duration wait) => wait.inMilliseconds % 1000 == 0
      ? '${wait.inSeconds} s'
      : '${wait.inMilliseconds} ms';
}

/// A call waiting for its answer.
final class _Call {
  _Call(this.method, this.answer, this.timer);

  final String method;
  final Completer<Object?> answer;
  final Timer timer;
}
