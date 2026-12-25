import 'dart:async';
import 'dart:io';

import 'package:ruddr_server/src/chats/chat_images.dart';
import 'package:ruddr_server/src/files/files_service.dart';
import 'package:ruddr_server/src/languages/language_server.dart';
import 'package:ruddr_server/src/languages/language_servers.dart';
import 'package:ruddr_server/src/languages/languages.dart';
import 'package:ruddr_server/src/pages/save_lines.dart';
import 'package:ruddr_server/src/projects/project_service.dart';
import 'package:ruddr_server/src/reviews/review_git.dart';
import 'package:ruddr_server/src/threads/thread_service.dart';
import 'package:test/test.dart';

import '../../agents/support/fleet_shows.dart';
import '../../chats/support/chat_world.dart';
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
    this.saves,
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

  /// The lines your saves of a Markdown file owe the chats working where
  /// it is (S408).
  final SaveLines saves;

  /// What Files logged.
  final logLines = <String>[];

  /// Starts the services on a new fake core, a file read in [languages],
  /// its servers made by [serve] when given, on a server in WSL's distro
  /// [wslDistro], or outside WSL without one; Files runs [git], with
  /// [gitEnvironment] beside the scratch configuration, as a test's held
  /// git; its server's home [home], which a leading `~` names; its chats
  /// made at [now]'s time when given; what it can't watch read every
  /// [unwatchedEvery].
  static Future<FilesWorld> start(
    TestSessionBuilder sessionBuilder, {
    Languages languages = Languages.none,
    LanguageServer Function(Language language, List<String> folders)? serve,
    String? wslDistro,
    String git = 'git',
    Map<String, String> gitEnvironment = const {},
    String? home,
    DateTime Function()? now,
    Duration unwatchedEvery = const Duration(seconds: 10),
  }) async {
    final projects = ProjectService(
      withSession: <T>(action) => action(sessionBuilder.build()),
      environment: scratchGit,
      home: home,
    );
    final directory = await Directory.systemTemp.createTemp('data.');
    addTearDown(() => directory.delete(recursive: true));
    ThreadService? threads;
    final images = '${directory.path}/images';
    final chats = await ChatWorld.start(
      sessionBuilder,
      projects: projects,
      home: home,
      now: now,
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
    final saves = SaveLines(
      withSession: chats.withSession,
      agents: chats.agents,
    );
    await saves.start();
    unawaited(saves.follow());
    addTearDown(saves.close);
    late final FilesWorld world;
    final files = FilesService(
      projects: projects,
      agents: chats.agents,
      threads: threads!,
      languages: languages,
      servers: servers,
      chatWork: chats.transcripts.work,
      wslDistro: wslDistro,
      saves: saves,
      git: ReviewGit(
        git: git,
        environment: {...scratchGit, ...gitEnvironment},
      ),
      timer: timers.create,
      unwatchedEvery: unwatchedEvery,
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
      saves,
    );
  }

  /// A chat started in [cwd], in its folder's project, its agent idle.
  Future<Teammate> chatIn(String cwd) async {
    final chat = await coordinatorIn(chats, cwd: cwd);
    await statusShown(chats.agents, chats.terminals, chat.agent.id, 'idle');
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
