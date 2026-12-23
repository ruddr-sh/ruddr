import 'dart:io';

import '../../team/support/team_support.dart' show Teammate;
import 'land_gates.dart';
import 'unit_world.dart';

/// [world]'s coordinator, its implementer and its reviewer, in a team whose
/// settings' projects are [projects], and [name] passed in [round], its
/// patch adding the named unit and round to notes.txt (mechanics only).
Future<({Teammate coordinator, Teammate implementer, Teammate reviewer})>
passedUnit(
  UnitWorld world,
  String name, {
  required int round,
  required String projects,
}) async {
  final coordinator = await world.coordinator();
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
  await File(world.teamYaml).writeAsString('$quietTeam\n$projects');
  await world.inReview(coordinator, implementer, reviewer, name, round: round);
  await world.units.pass(reviewer.token, name);
  await world.endTurn(reviewer);
  return (
    coordinator: coordinator,
    implementer: implementer,
    reviewer: reviewer,
  );
}

/// The settings' `projects:` for a project app landing on main, checked
/// by [gatedCheck] in [scripts] for a land whose patches add [unit]'s line
/// to notes.txt, and passing at once for any other (mechanics only).
String gatedFor(
  String scripts, {
  required String unit,
  required String passingWord,
  required int failureExit,
}) =>
    '''
projects:
  app:
    branch: main
    check: 'git diff --cached HEAD -- notes.txt | grep -q "^+$unit round" || exit 0; ${gatedCheck(scripts, passingWord: passingWord, failureExit: failureExit)}'
''';
