import 'dart:io';

import 'package:ruddr_server/src/chats/chat_images.dart';
import 'package:ruddr_server/src/files/files_service.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/languages/language_server.dart';
import 'package:ruddr_server/src/languages/language_servers.dart';
import 'package:ruddr_server/src/languages/languages.dart';
import 'package:ruddr_server/src/projects/project_service.dart';
import 'package:ruddr_server/src/reviews/review_git.dart';
import 'package:ruddr_server/src/threads/thread_service.dart';
import 'package:test/test.dart';

import '../../chats/support/chat_world.dart';
import '../../hc/support/waits.dart';
import '../../integration/test_tools/serverpod_test_tools.dart';
import '../../team/support/team_support.dart';
import '../../units/support/unit_world.dart' show HeldTimers;

/// The chat services of a [ChatWorld] in projects, with the chats' threads
/// and Files (S132), as `run` wires them: who works in a worktree from the
/// chats' transcripts (S130), its notes threads of its chats, their images
/// kept in [images], each saved at 10:00 UTC on 2026-11-20. Files' quiet
/// timers, and its language servers' (S161), are held until the test fires
/// them. Stopped after the test or group that started it.
final class FilesWorld {
  FilesWorld._(
    this.chats,
    this.threads,
    this.files,
    this.timers,
    this.serverTimers,
    this.images,
  );

  final ChatWorld chats;
  final ThreadService threads;
  final FilesService files;

  /// Files' timers: each worktree's quiet.
  final HeldTimers timers;

  /// Its language servers' timers: each server's quiet (S161).
  final HeldTimers serverTimers;

  /// The folder your messages' images are kept in.
  final String images;

  /// What Files logged.
  final logLines = <String>[];

  /// Starts the services on a new fake core, a file read in [languages],
  /// its servers made by [serve] when given, on a server in WSL's distro
  /// [wslDistro], or outside WSL without one.
  static Future<FilesWorld> start(
    TestSessionBuilder sessionBuilder, {
    Languages languages = Languages.none,
    LanguageServer Function(Language language, List<String> folders)? serve,
    String? wslDistro,
  }) async {
    final projects = ProjectService(
      withSession: <T>(action) => action(sessionBuilder.build()),
      environment: scratchGit,
    );
    final directory = await Directory.systemTemp.createTemp('data.');
    addTearDown(() => directory.delete(recursive: true));
    ThreadService? threads;
    final images = '${directory.path}/images';
    final chats = await ChatWorld.start(
      sessionBuilder,
      projects: projects,
      images: ChatImages(
        directory: images,
        now: () => DateTime.utc(2026, 11, 20, 10),
      ),
      recordedLines: (chatId) => threads?.chatLinesOf(chatId) ?? const [],
      beforeRows: (world) async {
        threads = ThreadService(
          directory: directory.path,
          withSession: world.withSession,
          agents: world.agents,
          transcripts: world.transcripts,
          team: world.team,
          list: world.list,
        );
        await threads!.start();
      },
    );
    addTearDown(() => threads!.close());
    final timers = HeldTimers();
    final serverTimers = HeldTimers();
    // Files' and the reviews' one pool, stopped after Files.
    final servers = LanguageServers(
      languages: languages,
      timer: serverTimers.create,
      serve: serve == null ? null : (language, root) => serve(language, [root]),
    );
    addTearDown(servers.close);
    late final FilesWorld world;
    final files = FilesService(
      withSession: chats.withSession,
      agents: chats.agents,
      threads: threads!,
      languages: languages,
      servers: servers,
      chatWork: chats.transcripts.work,
      wslDistro: wslDistro,
      git: ReviewGit(environment: scratchGit),
      timer: timers.create,
      log: (line) => world.logLines.add(line),
    );
    addTearDown(files.close);
    return world = FilesWorld._(
      chats,
      threads!,
      files,
      timers,
      serverTimers,
      images,
    );
  }

  /// A chat started in [cwd], in its folder's project, its agent idle.
  Future<Teammate> chatIn(String cwd) async {
    final chat = await coordinatorIn(chats, cwd: cwd);
    chats.terminals.status(chat.agent.id, 'idle');
    await until(
      () =>
          chats.agents.agents[chat.agent.id]?.status?.state == AgentState.idle,
    );
    return chat;
  }

  /// [chat]'s project.
  int projectOf(Teammate chat) => chats.agents.chat(chat.chatId)!.projectId!;

  /// What the server typed into [chat]'s agent, in order.
  List<String> typedInto(Teammate chat) => [
    for (final (terminal, text, _) in sends(chats.core))
      if (terminal == chat.agent.id) text! as String,
  ];
}

/// Files' language servers ([FilesWorld.start]'s `serve`), each the real
/// one over LSP, with what Files gives each written down in [given], in
/// order, by its call and its document's URI: `reading`, `keep` and
/// `close`, and `tokens`, `symbols`, `definition` and `hover`, those
/// asked in a reading as those asked outside one.
final class NotedServers {
  final given = <({String call, String uri})>[];

  /// A server of [language] serving [folders], as Files makes its own.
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
  }) {
    _noted('reading', uri);
    return _server.reading(uri, text, read, leaving: leaving, current: current);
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
  Future<List<CodePlace>> definitionAt(String uri, CodePosition position) {
    _noted('definition', uri);
    return _server.definitionAt(uri, position);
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
  Future<String?> hoverAt(String uri, CodePosition position) {
    _noted('hover', uri);
    return _server.hoverAt(uri, position);
  }

  @override
  Future<void> serveFolder(String folder) => _server.serveFolder(folder);

  @override
  Future<void> leaveFolder(String folder) => _server.leaveFolder(folder);

  @override
  Future<void> stop() => _server.stop();
}
