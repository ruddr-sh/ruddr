import 'dart:convert';
import 'dart:io';

import 'package:sqlite3/sqlite3.dart';
import 'package:test/test.dart';

import '../../transcripts/support/fixtures.dart' show scratchFolder;

/// Codex's database of its sessions' goals, `goals_1.sqlite`, in a scratch
/// home of its own, as Codex 0.180.0 keeps it (S534's probe): a row for each
/// session with a goal, met ones among them, none once it's cleared
/// (mechanics only).
final class CodexGoals {
  CodexGoals._(this.home, this._db);

  /// Codex's home that holds it.
  final String home;
  final Database _db;

  static Future<CodexGoals> start() async {
    final home = (await scratchFolder()).path;
    final db = sqlite3.open('$home/goals_1.sqlite');
    addTearDown(db.close);
    db
      ..execute('PRAGMA journal_mode = WAL')
      ..execute('''
CREATE TABLE thread_goals (
    thread_id TEXT PRIMARY KEY NOT NULL,
    goal_id TEXT NOT NULL,
    objective TEXT NOT NULL,
    status TEXT NOT NULL,
    token_budget INTEGER,
    tokens_used INTEGER NOT NULL DEFAULT 0,
    time_used_seconds INTEGER NOT NULL DEFAULT 0,
    created_at_ms INTEGER NOT NULL,
    updated_at_ms INTEGER NOT NULL
)''');
    return CodexGoals._(home, db);
  }

  /// Has [session]'s goal stand [status], as Codex names it, since [setAt],
  /// changed at [changedAt] last, as it was set unless given.
  void put(
    String session, {
    required String objective,
    required String status,
    required DateTime setAt,
    DateTime? changedAt,
    int tokens = 0,
    int seconds = 0,
    int? budget,
  }) => _db.execute(
    'INSERT OR REPLACE INTO thread_goals VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)',
    [
      session,
      'goal-${setAt.millisecondsSinceEpoch}',
      objective,
      status,
      budget,
      tokens,
      seconds,
      setAt.millisecondsSinceEpoch,
      (changedAt ?? setAt).millisecondsSinceEpoch,
    ],
  );

  /// Has [session] set [words] as its goal, as 0.180 takes your `/goal`: its
  /// row, and its line in [rollout]. Words past 4,000 characters go into a
  /// file of its own under [home], or under [attachmentsHome], a subscription's
  /// that keeps its own, which its row and its line name in their place (S786's
  /// probe).
  Future<void> take(
    String session,
    String words, {
    required String rollout,
    String? attachmentsHome,
  }) async {
    var objective = words;
    if (words.length > 4000) {
      final file = File(
        '${attachmentsHome ?? home}/attachments/da8b35c2-aa96-482a-bbd0-32df3b834c04/'
        'goal-objective.md',
      );
      await file.create(recursive: true);
      await file.writeAsString(words);
      objective =
          'Read the Codex goal objective file at ${file.path} before '
          'continuing.';
    }
    final at = DateTime.now().toUtc();
    put(session, objective: objective, status: 'active', setAt: at);
    await File(rollout).writeAsString(
      '${codexGoalUpdated(at, objective: objective, status: 'active')}\n',
      mode: FileMode.append,
    );
  }

  /// Takes [session]'s goal out, as a clear does.
  void clear(String session) =>
      _db.execute('DELETE FROM thread_goals WHERE thread_id = ?', [session]);

  /// How [session]'s goal stands, as Codex names it; null for none.
  String? statusOf(String session) =>
      _db.select(
            'SELECT status FROM thread_goals WHERE thread_id = ?',
            [session],
          ).firstOrNull?['status']
          as String?;
}

/// Codex's `thread_goal_updated` line at [at]: its goal [objective], standing
/// [status], after your change of it, set at [setAt], else by that change.
String codexGoalUpdated(
  DateTime at, {
  required String objective,
  required String status,
  DateTime? setAt,
  int tokens = 0,
  int seconds = 0,
}) => jsonEncode({
  'timestamp': at.toUtc().toIso8601String(),
  'type': 'event_msg',
  'payload': {
    'type': 'thread_goal_updated',
    'goal': {
      'objective': objective,
      'status': status,
      'tokensUsed': tokens,
      'timeUsedSeconds': seconds,
      'createdAt': _secondsOf(setAt ?? at),
      'updatedAt': _secondsOf(at),
    },
  },
});

int _secondsOf(DateTime at) => at.millisecondsSinceEpoch ~/ 1000;

/// Codex's line at [at] of a turn that starts, whatever started it.
String codexTurnStarts(DateTime at) => jsonEncode({
  'timestamp': at.toUtc().toIso8601String(),
  'type': 'event_msg',
  'payload': {'type': 'task_started'},
});

/// What Codex's goal tool answers its agent's script as it says goal
/// [objective], set at [setAt], met at [metAt], after [seconds] and [tokens]:
/// with its note of the goal just achieved, but for one met within a second, as
/// Codex's source has it.
String codexGoalMetAnswer(
  String objective, {
  required DateTime setAt,
  required DateTime metAt,
  required int seconds,
  required int tokens,
}) => jsonEncode({
  'goal': {
    'objective': objective,
    'status': 'complete',
    'tokensUsed': tokens,
    'timeUsedSeconds': seconds,
    'createdAt': _secondsOf(setAt),
    'updatedAt': _secondsOf(metAt),
  },
  'remainingTokens': null,
  'completionBudgetReport': seconds > 0
      ? 'Goal achieved. Report final usage from this tool result\'s '
            'structured goal fields.'
      : null,
});

/// The note [id] Codex writes at [at] of what you did to its goal, its words
/// [words]: `User cleared the goal.`, or `User set goal status: "paused".`.
String codexGoalNoteLine(String id, String words, DateTime at) => _note(
  id,
  at,
  source: 'user_goal',
  words: words,
);

/// The note [id] Codex starts a turn toward its goal with, at [at].
String codexGoalTurn(String id, DateTime at) => _note(
  id,
  at,
  source: 'goal',
  words: 'Continue working toward the active thread goal.',
);

String _note(
  String id,
  DateTime at, {
  required String source,
  required String words,
}) => jsonEncode({
  'timestamp': at.toUtc().toIso8601String(),
  'type': 'response_item',
  'payload': {
    'type': 'message',
    'id': id,
    'role': 'user',
    'content': [
      {
        'type': 'input_text',
        'text':
            '<codex_internal_context source="$source">\n$words\n'
            '</codex_internal_context>',
      },
    ],
  },
});
