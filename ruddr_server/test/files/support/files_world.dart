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

export '../../languages/support/noted_servers.dart' show NotedServers;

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
  /// [wslDistro], or outside WSL without one; Files runs [git], with
  /// [gitEnvironment] beside the scratch configuration, as a test's held
  /// git.
  static Future<FilesWorld> start(
    TestSessionBuilder sessionBuilder, {
    Languages languages = Languages.none,
    LanguageServer Function(Language language, List<String> folders)? serve,
    String? wslDistro,
    String git = 'git',
    Map<String, String> gitEnvironment = const {},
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
      git: ReviewGit(
        git: git,
        environment: {...scratchGit, ...gitEnvironment},
      ),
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
