import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/languages/languages.dart';
import 'package:ruddr_server/src/starts/starts.dart';

import '../../decisions/support/decision_world.dart';
import '../../github/support/fake_github.dart';
import '../../github/support/pull_shapes.dart';
import '../../hc/support/waits.dart';
import '../../integration/test_tools/serverpod_test_tools.dart';
import 'review_repos.dart';

/// The PR [number] of acme/brakes, yours, as GitHub tells it, from
/// [repository]'s branch "pads" onto its main, opened as a review in Ruddr's own
/// clone of the repository, read in [languages], a device following it, its
/// code's folder and its packages there: its world and its page's id.
Future<(DecisionWorld, int)> openPull(
  TestSessionBuilder sessionBuilder,
  String repository, {
  required int number,
  Languages languages = Languages.none,
}) async {
  final bare = await bareRepository();
  await pushTo(repository, bare, 'main', 'refs/heads/main');
  await pushTo(repository, bare, 'pads', 'refs/pull/$number/head');
  Future<String> tipOf(String branch) async => (await Starts.here.run(
    'git',
    ['rev-parse', branch],
    workingDirectory: repository,
  )).stdout.toString().trim();
  final gh = await FakeGh.make(token: 'gho_reviews');
  final github = await FakeGitHub.start(token: 'gho_reviews', login: 'you');
  github
    ..put('/repos/acme/brakes/pulls/$number', {
      'number': number,
      'title': 'Fit softer pads',
      'user': gitHubUser('you'),
      'head': {
        'sha': await tipOf('pads'),
        'ref': 'pads',
        'repo': {'clone_url': bare},
      },
      'base': {
        'sha': await tipOf('main'),
        'ref': 'main',
        'repo': {'clone_url': bare},
      },
    }, modified: DateTime.utc(2026, 11, 22, 9))
    ..putList(
      '/repos/acme/brakes/pulls/$number/commits',
      [],
      modified: DateTime.utc(2026, 11, 22, 9),
    );
  final world = await DecisionWorld.start(
    sessionBuilder,
    github: clientOf(github, gh, now: DateTime.now, log: <String>[]),
    languages: languages,
  );
  final coordinator = await world.coordinatorOf('desk');
  await world.reviews.openFor(
    coordinator.token,
    'https://github.com/acme/brakes/pull/$number',
  );
  final pageId = (await world.pageRowsOf(coordinator)).single.id!;
  final events = await world.reviewViewing(pageId, readsSteps: true);
  await until(
    () => events.any((event) => event.coming?.step == ReviewComingStep.ready),
    what: 'the review\'s packages',
  );
  return (world, pageId);
}
