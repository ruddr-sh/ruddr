import 'package:ruddr_server/src/languages/language_server.dart';
import 'package:ruddr_server/src/languages/languages.dart';

/// Language servers each the real one over LSP, with what Files or a
/// review gives each written down in [given], in order, by its call and
/// its document's URI, as it's called: `reading` as its turn is asked
/// for, `keep` and `close`, and `tokens`, `symbols`, `definition` and
/// `hover`, those asked in a reading as those asked outside one. Lifted
/// from Files' world (S148) for the reviews' (S172).
final class NotedServers {
  final given = <({String call, String uri})>[];

  /// A server of [language] serving [folders], as Files makes its own
  /// (`FilesWorld.start`'s `serve`).
  LanguageServer serve(Language language, List<String> folders) => _NotedServer(
    LspLanguageServer(
      language,
      root: folders.first,
      folders: folders.sublist(1),
    ),
    given,
  );
}

final class _NotedServer implements LanguageServer {
  _NotedServer(this._server, this._given);

  final LanguageServer _server;
  final List<({String call, String uri})> _given;

  void _noted(String call, String uri) => _given.add((call: call, uri: uri));

  @override
  int? get pid => _server.pid;

  @override
  List<String> get opened => _server.opened;

  @override
  bool holds(String uri, String text) => _server.holds(uri, text);

  @override
  Future<void> open(String uri, String text) {
    _noted('open', uri);
    return _server.open(uri, text);
  }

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
    _noted('reading', uri);
    return _server.reading(
      uri,
      text,
      read,
      leaving: leaving,
      current: current,
      code: code,
      cancel: cancel,
    );
  }

  @override
  Future<void> keep(String uri, Future<String?> Function() text) {
    _noted('keep', uri);
    return _server.keep(uri, text);
  }

  @override
  Future<void> close(String uri) {
    _noted('close', uri);
    return _server.close(uri);
  }

  @override
  Future<List<CodeToken>> tokensOf(String uri) {
    _noted('tokens', uri);
    return _server.tokensOf(uri);
  }

  @override
  Future<List<CodeSymbol>> symbolsOf(String uri) {
    _noted('symbols', uri);
    return _server.symbolsOf(uri);
  }

  @override
  Set<CodePart> get lacks => _server.lacks;

  @override
  Future<List<CodeHighlight>> placesAt(
    String uri,
    CodePosition position, {
    LspCancel? cancel,
  }) {
    _noted('places', uri);
    return _server.placesAt(uri, position, cancel: cancel);
  }

  @override
  Future<List<CodeFound>> symbolsNamed(String words, {LspCancel? cancel}) =>
      _server.symbolsNamed(words, cancel: cancel);

  @override
  Future<List<CodePlace>> definitionAt(
    String uri,
    CodePosition position, {
    LspCancel? cancel,
  }) {
    _noted('definition', uri);
    return _server.definitionAt(uri, position, cancel: cancel);
  }

  @override
  Future<List<CodePlace>> usagesAt(String uri, CodePosition position) {
    _noted('usages', uri);
    return _server.usagesAt(uri, position);
  }

  @override
  Future<List<CodePlace>> implementationsAt(
    String uri,
    CodePosition position,
  ) {
    _noted('implementations', uri);
    return _server.implementationsAt(uri, position);
  }

  @override
  Future<String?> hoverAt(
    String uri,
    CodePosition position, {
    LspCancel? cancel,
  }) {
    _noted('hover', uri);
    return _server.hoverAt(uri, position, cancel: cancel);
  }

  @override
  Future<void> serveFolder(String folder) => _server.serveFolder(folder);

  @override
  Future<void> leaveFolder(String folder) => _server.leaveFolder(folder);

  @override
  Future<void> stop() => _server.stop();
}
