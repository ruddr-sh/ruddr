import '../../decisions/support/decision_world.dart';
import '../../integration/test_tools/serverpod_test_tools.dart';
import '../../team/support/team_support.dart';
import 'review_repos.dart';

/// The review of [repository]'s branch checked out, opened on a world of
/// its own by a coordinator there, that world reading git through a git
/// noting each call: the world, the review's page's id and topic, its chat's
/// coordinator, and that git.
Future<
  ({DecisionWorld world, int pageId, String topic, Teammate chat, HeldGit git})
>
tracedReviewOn(TestSessionBuilder sessionBuilder, String repository) async {
  final git = await HeldGit.make();
  final world = await DecisionWorld.start(
    sessionBuilder,
    git: git.git,
    gitEnvironment: git.environment,
  );
  final chat = await world.coordinatorInRepository(repository);
  final page = await world.reviews.openForChat(chat.chatId);
  return (
    world: world,
    pageId: page.id!,
    topic: page.topic,
    chat: chat,
    git: git,
  );
}

/// The files the git [calls] blamed, each by its path as git was given it,
/// in the order they were blamed.
List<String> blamedIn(Iterable<String> calls) => [
  for (final call in calls)
    if (call.split(' ') case final words when words.contains('blame'))
      words.last,
];
