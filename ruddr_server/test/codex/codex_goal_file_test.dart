import 'dart:io';

import 'package:ruddr_server/src/codex/codex_adapter.dart';
import 'package:ruddr_server/src/codex/codex_goals.dart' show codexGoalHeld;
import 'package:ruddr_server/src/transcripts/entry.dart';
import 'package:test/test.dart';

import '../transcripts/support/fixtures.dart' show scratchFolder;
import 'support/codex_goals.dart';

/// The words of a goal past Codex's 4,000 characters, which its row and its
/// line name by a file (S786). An objective is anyone's words, so only Codex's
/// own goal file, in its own home, is ever read for them.
void main() {
  const file = 'attachments/da8b35c2-aa96-482a-bbd0-32df3b834c04';
  final at = DateTime.utc(2026, 12, 26, 15);
  late CodexGoals goals;

  setUp(() async => goals = await CodexGoals.start());

  /// The objective as Codex writes it for the goal file at [path].
  String naming(String path) =>
      'Read the Codex goal objective file at $path before continuing.';

  /// A file at [path] holding [words] (mechanics only).
  Future<void> write(String path, String words) async {
    await File(path).create(recursive: true);
    await File(path).writeAsString(words);
  }

  /// The words your goal's line draws in the thread, its objective
  /// [objective]'s, with Codex's subscriptions' homes in [logins] (mechanics
  /// only).
  String? drawnOf(String objective, {String? logins}) =>
      switch (CodexAdapter(home: goals.home, logins: logins).parse(
        codexGoalUpdated(at, objective: objective, status: 'active'),
      )) {
        ItemEntry(:final item) => item.text,
        _ => null,
      };

  test(
    'Given a goal whose words, "The build is green", are in a goal file of Codex\'s home, '
    'when its line and its row are read, '
    'then both tell those words.',
    () async {
      final path = '${goals.home}/$file/goal-objective.md';
      await write(path, 'The build is green');
      final objective = naming(path);
      goals.put('s1', objective: objective, status: 'active', setAt: at);

      final drawn = drawnOf(objective);
      final held = codexGoalHeld(goals.home, 's1');

      expect(
        (drawn, held?.objective),
        ('The build is green', 'The build is green'),
      );
    },
  );

  test(
    'Given a goal whose words, "The build is green", are in a goal file of a subscription\'s own home, '
    'when its line and its row are read, '
    'then both tell those words.',
    () async {
      final logins = (await scratchFolder()).path;
      final path = '$logins/5ec0d5ec0d5ec0d5/$file/goal-objective.md';
      await write(path, 'The build is green');
      final objective = naming(path);
      goals.put('s1', objective: objective, status: 'active', setAt: at);

      final drawn = drawnOf(objective, logins: logins);
      final held = codexGoalHeld(goals.home, 's1', logins: logins);

      expect(
        (drawn, held?.objective),
        ('The build is green', 'The build is green'),
      );
    },
  );

  test(
    'Given a goal whose words name a goal file outside Codex\'s home, '
    'when its line and its row are read, '
    'then both tell the goal as Codex has it, with nothing of that file.',
    () async {
      final other = await scratchFolder();
      final path = '${other.path}/$file/goal-objective.md';
      await write(path, 'A note of another folder');
      final objective = naming(path);
      goals.put('s1', objective: objective, status: 'active', setAt: at);

      final drawn = drawnOf(objective);
      final held = codexGoalHeld(goals.home, 's1');

      expect((drawn, held?.objective), (objective, objective));
    },
  );

  test(
    'Given a goal whose goal file in Codex\'s home is a link to a file outside it, '
    'when its line and its row are read, '
    'then both tell the goal as Codex has it, with nothing of that file.',
    () async {
      final other = await scratchFolder();
      await write('${other.path}/note.txt', 'A note of another folder');
      final path = '${goals.home}/$file/goal-objective.md';
      await Link(path).create('${other.path}/note.txt', recursive: true);
      final objective = naming(path);
      goals.put('s1', objective: objective, status: 'active', setAt: at);

      final drawn = drawnOf(objective);
      final held = codexGoalHeld(goals.home, 's1');

      expect((drawn, held?.objective), (objective, objective));
    },
  );
}
