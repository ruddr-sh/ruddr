import 'package:ruddr_server/src/agents/send_once.dart';
import 'package:ruddr_server/src/chats/chat_images.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/github/github_client.dart';
import 'package:ruddr_server/src/projects/project_service.dart';

import '../../chats/support/chat_world.dart' show scratchGit;
import '../../github/support/fake_github.dart'
    show FakeGh, FakeGitHub, clientOf;
import '../../integration/test_tools/serverpod_test_tools.dart';
import '../../reviews/support/review_repos.dart' show gitIn;

/// The projects on [builder]'s database, started, git run with a scratch
/// config, reading and writing [gitHub] when given, the ids of its Posts
/// kept in the database, on the clock [now]
/// when given; each read and write waits for [session] first, and each
/// write of a project for [projectWrite], when given, [home] is your home folder, when given, and the notes'
/// pictures are kept in [images], when given (mechanics only).
Future<ProjectService> projectsOn(
  TestSessionBuilder builder, {
  GitHubClient? gitHub,
  DateTime Function()? now,
  Future<void> Function()? session,
  Future<void> Function()? projectWrite,
  String? home,
  ChatImages? images,
}) async {
  final projects = ProjectService(
    withSession: <T>(action) async {
      await session?.call();
      if (T == Project) await projectWrite?.call();
      return action(builder.build());
    },
    environment: scratchGit,
    gitHub: gitHub,
    now: now,
    home: home,
    images: images,
  );
  projects.sendOnce = SendOnce(
    withSession: <T>(action) => action(builder.build()),
    now: now ?? DateTime.now,
  );
  await projects.start();
  return projects;
}

/// A fake GitHub signed in as [login], and the client that reads it as
/// gh's login, both gone after the test or group (mechanics only).
Future<({FakeGitHub github, GitHubClient client})> gitHubAs(
  String login,
) async {
  final github = await FakeGitHub.start(token: 'gho_$login', login: login);
  final gh = await FakeGh.make(token: 'gho_$login');
  return (
    github: github,
    client: clientOf(github, gh, now: DateTime.now, log: <String>[]),
  );
}

/// Adds [remotes] to [repository], each name's on github.com, as
/// `owner/name` (mechanics only).
Future<void> addRemotes(String repository, Map<String, String> remotes) async {
  for (final MapEntry(key: name, value: onGitHub) in remotes.entries) {
    await gitIn(repository, [
      'remote',
      'add',
      name,
      'https://github.com/$onGitHub.git',
    ]);
  }
}
