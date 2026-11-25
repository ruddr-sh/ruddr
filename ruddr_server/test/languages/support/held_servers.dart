import 'dart:async';

import 'package:ruddr_server/src/languages/language_server.dart';
import 'package:ruddr_server/src/languages/languages.dart';

/// Language servers in the test's hands (S161), for the pool's rules: each
/// one made is listed, by the folder it serves, with the folders added to
/// its workspace; its asks run as the test's own; and its stop ends as the
/// test says, at once unless [stopHeld] holds it.
final class HeldServers {
  /// Every server made, in order.
  final made = <HeldServer>[];

  /// Holds each stop until it completes, when given.
  Completer<void>? stopHeld;

  HeldServer serve(Language language, String root) {
    final server = HeldServer(root, this);
    made.add(server);
    return server;
  }

  /// The folders of the servers made, in order.
  List<String> get roots => [for (final server in made) server.root];

  /// The folders of the servers running: made, and not stopped.
  List<String> get running => [
    for (final server in made)
      if (!server.stopped) server.root,
  ];
}

/// A server of [root] in the test's hands ([HeldServers]).
final class HeldServer implements LanguageServer {
  HeldServer(this.root, this._servers);

  final String root;
  final HeldServers _servers;

  /// The folders added to its workspace, as they are now.
  final folders = <String>[];

  /// Whether it was told to stop, and whether its stop ended.
  var stopped = false;
  var ended = false;

  /// What each read of a document's code read, by its URI, in order.
  final reads = <String>[];

  /// Its pid while it runs: its place among the servers made, from 1.
  @override
  int? get pid => stopped ? null : _servers.made.indexOf(this) + 1;

  @override
  List<String> get opened => const [];

  @override
  bool holds(String uri, String text) => false;

  @override
  Future<void> open(String uri, String text) async => _live();

  @override
  Future<T?> reading<T>(
    String uri,
    String text,
    Future<T> Function() read, {
    Future<String?> Function()? leaving,
    bool Function()? current,
    bool code = false,
    LspCancel? cancel,
  }) async {
    _live();
    if (current != null && !current()) return null;
    reads.add(uri);
    return read();
  }

  @override
  Future<void> keep(String uri, Future<String?> Function() text) async {}

  @override
  Future<void> close(String uri) async {}

  @override
  Future<List<CodeToken>> tokensOf(String uri) async {
    _live();
    return [CodeToken(line: 0, start: 0, length: 1, type: 'keyword')];
  }

  @override
  Future<List<CodeSymbol>> symbolsOf(String uri) async => const [];

  @override
  Set<CodePart> get lacks => const {};

  @override
  Future<List<CodeHighlight>> placesAt(
    String uri,
    CodePosition position, {
    LspCancel? cancel,
  }) async => const [];

  @override
  Future<List<CodeFound>> symbolsNamed(
    String words, {
    LspCancel? cancel,
  }) async => const [];

  @override
  Future<List<CodePlace>> definitionAt(
    String uri,
    CodePosition position, {
    LspCancel? cancel,
  }) async => const [];

  @override
  Future<List<CodePlace>> usagesAt(
    String uri,
    CodePosition position,
  ) async => const [];

  @override
  Future<List<CodePlace>> implementationsAt(
    String uri,
    CodePosition position,
  ) async => const [];

  @override
  Future<String?> hoverAt(
    String uri,
    CodePosition position, {
    LspCancel? cancel,
  }) async => null;

  @override
  Future<void> serveFolder(String folder) async {
    if (!folders.contains(folder)) folders.add(folder);
  }

  @override
  Future<void> leaveFolder(String folder) async => folders.remove(folder);

  @override
  Future<void> stop() async {
    stopped = true;
    await _servers.stopHeld?.future;
    ended = true;
  }

  void _live() {
    if (stopped) throw LspException('the language server was stopped');
  }
}
