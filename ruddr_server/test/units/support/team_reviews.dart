import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/languages/languages.dart';
import 'package:test/test.dart';

import '../../chats/support/noting_git.dart';
import '../../hc/support/waits.dart';
import '../../integration/test_tools/serverpod_test_tools.dart';
import '../../languages/support/fake_languages.dart';
import '../../reviews/support/review_repos.dart' show HeldGit, commitChanges;
import '../../team/support/team_support.dart' show Teammate;
import 'unit_world.dart';

/// A team's review's worlds and reads (S131), for its tests in turn
/// (S459: lifted from unit_team_review_test.dart, so a review a unit
/// scopes builds on the same team).

/// A world of its own with [settings] as team.yaml, its coordinator in
/// app named [name], with its server-implementer and server-reviewer;
/// its decisions running [git], or [noting], when given, reading a review's
/// code in [languages], none unless given, and telling the time by [now]
/// when given.
Future<
  ({
    UnitWorld world,
    Teammate coordinator,
    Teammate implementer,
    Teammate reviewer,
  })
>
teamNamed(
  TestSessionBuilder sessionBuilder,
  String name, {
  required String settings,
  HeldGit? git,
  NotingGit? noting,
  Languages languages = Languages.none,
  DateTime Function()? now,
}) async {
  final world = await UnitWorld.start(
    sessionBuilder,
    team: settings,
    git: noting?.path ?? git?.git ?? 'git',
    gitEnvironment: git?.environment ?? const {},
    languages: languages,
    now: now,
  );
  final coordinator = await world.coordinator();
  await world.chats.agents.rename(coordinator.chatId, name);
  final implementer = await world.member(
    coordinator,
    'implementer',
    name: 'server-implementer',
  );
  final reviewer = await world.member(
    coordinator,
    'reviewer',
    name: 'server-reviewer',
  );
  return (
    world: world,
    coordinator: coordinator,
    implementer: implementer,
    reviewer: reviewer,
  );
}

/// Hands [unit] in for [implementer] with [patch], its turn ended.
Future<void> handIn(
  UnitWorld world,
  Teammate implementer,
  String unit,
  String patch,
) async {
  await world.units.done(implementer.token, unit, patch, '');
  await world.endTurn(implementer);
}

/// Follows review [pageId] as a device does until the test or group
/// ends, its snapshot waited for: what it was told, its state's moves when
/// it [readsMoves], and its view's when it [readsViewMoves].
Future<List<ReviewEvent>> following(
  UnitWorld world,
  int pageId, {
  bool readsMoves = false,
  bool readsViewMoves = false,
}) async {
  final events = <ReviewEvent>[];
  final subscription = world.decisions.reviews
      .get(pageId, readsMoves: readsMoves, readsViewMoves: readsViewMoves)
      .listen(events.add);
  addTearDown(subscription.cancel);
  await until(() => events.isNotEmpty);
  return events;
}

/// The latest view [events] told.
ReviewView viewOf(List<ReviewEvent> events) =>
    events.lastWhere((event) => event.view != null).view!;

/// The units of the latest view [events] told, by name and round.
List<(String, int)> unitsOf(List<ReviewEvent> events) => [
  for (final unit in viewOf(events).units ?? const <ReviewUnitView>[])
    (unit.name, unit.round),
];

/// Payments's team landing on projects, whose head has [head]'s files
/// over main's, with [main]'s first when given, and [units] added for
/// its server-implementer, each handed in in turn
/// with a patch writing its patch's files, then reviewed in turn: given
/// its findings back, or passed for none; their review opened and
/// followed, sled served by the fake server, finding symbols by name with
/// [symbols], the time told by [now] and its decisions running [noting]
/// when given (mechanics only): its world, its coordinator and implementer,
/// its repository, its review's page and what its device was told.
Future<
  ({
    UnitWorld world,
    Teammate coordinator,
    Teammate implementer,
    String repository,
    Page page,
    List<ReviewEvent> events,
  })
>
sledTeam(
  TestSessionBuilder sessionBuilder, {
  Map<String, String> main = const {},
  required Map<String, String> head,
  required List<
    ({String unit, String title, Map<String, String> patch, String? findings})
  >
  units,
  bool symbols = false,
  DateTime Function()? now,
  NotingGit? noting,
}) async {
  final scratch = await Directory.systemTemp.createTemp('sled.');
  addTearDown(() => scratch.delete(recursive: true));
  final team = await teamNamed(
    sessionBuilder,
    'Payments',
    settings:
        '$quietTeam\n'
        'projects:\n'
        '  app:\n'
        '    branch: projects\n',
    languages: Languages([
      sledLanguage('${scratch.path}/server.log', symbols: symbols),
    ]),
    now: now,
    noting: noting,
  );
  final (:world, :coordinator, :implementer, :reviewer) = team;
  final repository = world.repositoryOf(coordinator);
  if (main.isNotEmpty) {
    await commitChanges(
      repository,
      'chore: Lay the brakes out',
      branch: 'main',
      at: '2026-11-15T07:00:00Z',
      files: main,
    );
  }
  await commitChanges(
    repository,
    'chore: Lay the sled out',
    branch: 'projects',
    at: '2026-11-15T08:00:00Z',
    files: head,
  );
  for (final (:unit, :title, patch: _, findings: _) in units) {
    await world.units.add(
      coordinator.token,
      member: 'server-implementer',
      brief: briefOf(unit, title),
    );
  }
  for (final (:unit, title: _, :patch, findings: _) in units) {
    await world.watchWith(implementer, 'unit $unit is yours');
    await handIn(
      world,
      implementer,
      unit,
      await world.patchWriting(coordinator, patch),
    );
  }
  for (final (:unit, title: _, patch: _, :findings) in units) {
    await world.watchWith(reviewer, 'unit $unit to review, round 1');
    if (findings == null) {
      await world.units.pass(reviewer.token, unit);
    } else {
      await world.units.findings(reviewer.token, unit, findings);
    }
    if (unit != units.last.unit) await world.endTurn(reviewer);
  }
  final page = await world.decisions.reviews.openForChat(coordinator.chatId);
  final events = await following(world, page.id!);
  await until(() => unitsOf(events).length == units.length);
  return (
    world: world,
    coordinator: coordinator,
    implementer: implementer,
    repository: repository,
    page: page,
    events: events,
  );
}
