import 'dart:io';

import 'package:ruddr_server/src/units/migration_remake.dart';

import '../../integration/test_tools/serverpod_test_tools.dart';
import 'generated_pool.dart';
import 'harbor.dart';
import 'land_pool.dart';

/// The team, S80, writing [s80], landed, and S81, writing [s81],
/// handed in as made before S80 landed: its reviewer's line, and
/// what's generated in its review's worktree.
Future<({LandPool pool, String line, Map<String, String> reviewed})> handedIn(
  TestSessionBuilder sessionBuilder, {
  required Harbor harbor,
  required MigrationRemakes remakes,
  required Map<String, String> s80,
  required Map<String, String> s81,
}) async {
  final pool = await LandPool.start(
    sessionBuilder,
    remakes: remakes,
    projects: (_) => serverpodSettings,
    committed: harbor.committed,
    passed: {'S80': s80},
  );
  final patch = await pool.world.patchWriting(pool.coordinator, s81);
  await landed(pool, 'S80');
  await starts(pool, 'S81');
  final (:line, :reviewed, registry: _) = await reviewedOf(
    pool,
    patch,
  );
  return (pool: pool, line: line, reviewed: reviewed);
}

/// The settings of project app, which lands on main, and whose generator is
/// Serverpod's (mechanics only).
final serverpodSettings =
    'projects:\n'
    '  app:\n'
    '    branch: main\n'
    '    generators:\n'
    '      serverpod:\n'
    '        paths: [${Harbor.generated.map((each) => '$each/').join(', ')}]\n'
    '        run: ${Harbor.generates}\n';

/// S81 handed in with [patch]: its reviewer's line, and what's generated in
/// its review's worktree and the migrations its registry lists (mechanics
/// only).
Future<({String line, Map<String, String> reviewed, List<String> registry})>
reviewedOf(LandPool pool, String patch) async {
  await pool.world.units.done(pool.implementer.token, 'S81', patch, '');
  await pool.world.endTurn(pool.implementer);
  final line = await pool.world.lineIn(
    pool.reviewer,
    'unit S81 to review, round 1',
  );
  final review = await pool.world.units.worktrees.pathOf(
    pool.repository,
    'S81',
  );
  return (
    line: line.single,
    reviewed: await generatedIn(review),
    registry: registryIn(
      await File(
        '$review/harbor_server/migrations/migration_registry.txt',
      ).readAsString(),
    ),
  );
}

/// An endpoint with a call that counts.
const countsEndpoint =
    "import 'package:serverpod/serverpod.dart';\n\n"
    'class CountsEndpoint extends Endpoint {\n'
    '  Future<int> count(Session session) async => 3;\n'
    '}\n';

/// An endpoint with a call that names.
const namesEndpoint =
    "import 'package:serverpod/serverpod.dart';\n\n"
    'class NamesEndpoint extends Endpoint {\n'
    "  Future<String> nameOf(Session session) async => 'pier';\n"
    '}\n';
