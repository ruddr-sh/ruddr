import 'dart:io';

import 'package:sqlite3/sqlite3.dart';

import '../generated/protocol.dart';
import '../transcripts/adapter.dart';
import '../transcripts/entry.dart';
import '../transcripts/goal_book.dart';
import 'codex_homes.dart';

// Codex's goal (S534; its probes of 0.169 and 0.180), which its session's
// rollout and its own database tell between them:
//
//   your `/goal …`, pause, resume or clear
//     1. a `user_goal` note, before its row changes   when, and that it's you
//     2. its row in `goals_1.sqlite`                  where it stands
//     3. `thread_goal_updated`, but for a clear       its words whole
//   each turn it starts toward it by itself
//        a `goal` note                                the turn's start
//   its agent's goal tools
//        their output, the goal as JSON               that it's met
//
// Its row alone tells every change, its tokens and its time as they count,
// and a stop Codex makes itself, as at its budget; no line need come with
// one. So the strip reads its row, again as it changes while the goal goes on
// (ChatGoals), and the thread its lines. That tool's output is a line only
// where its agent's script prints it: once its turn is over, a goal met that
// none said is told from its row too (GoalBook.standOver).

/// The file Codex keeps a long goal's words in ([_wordsOf]), by its name.
const codexGoalFile = 'goal-objective.md';

/// The words Codex's `/goal` takes for itself rather than an objective.
const codexGoalWords = {'clear', 'edit', 'pause', 'resume'};

/// Where a goal of [status], as Codex names it, stands: null for one that's
/// met. Out of usage it's stalled, as a blocked one is, and resumes as one.
ChatGoalState? _stateOf(String status) => switch (status) {
  'active' => ChatGoalState.working,
  'paused' => ChatGoalState.paused,
  'blocked' || 'usage_limited' => ChatGoalState.blocked,
  'budget_limited' => ChatGoalState.overBudget,
  'complete' => null,
  _ => ChatGoalState.unknown,
};

/// The words of a goal Codex keeps as [objective]: itself, but for one past
/// its 4,000 characters, whose words it keeps in a file of its own under the
/// home it runs in, naming that file in their place (S786; 0.180's
/// `goal_files.rs`). That home is Main's, [home], or a subscription's in
/// [logins], its login folders: one whose Codex made its `attachments` before
/// Main had any keeps them there ([CodexHomes.link]).
///
/// An objective is anyone's words, its agent's too, so it only picks which of
/// those homes' own goal files is read ([CodexHomes.isHome]), whatever links
/// lead to it; any other it names is never opened. Then, or with that file
/// gone, it reads as Codex has it.
String _wordsOf(
  String objective, {
  required String? home,
  required String? logins,
}) {
  final named = _inFile.firstMatch(objective);
  if (named == null) return objective;
  final own = '/attachments/${named[2]}/$codexGoalFile';
  try {
    final file = File(named[1]!).resolveSymbolicLinksSync();
    if (!file.endsWith(own)) return objective;
    final root = file.substring(0, file.length - own.length);
    return CodexHomes.isHome(root, main: home, logins: logins)
        ? File(file).readAsStringSync()
        : objective;
  } on FileSystemException {
    return objective;
  }
}

final _inFile = RegExp(
  r'^Read the Codex goal objective file at '
  '(/.*/attachments/([0-9a-f-]{36})/${RegExp.escape(codexGoalFile)}) '
  r'before continuing\.$',
);

/// Whether Codex asks `Resume paused goal?` as it resumes a session whose
/// goal stands [state] (0.180's screens and source): never of one it goes on
/// with by itself, nor of one that's over.
bool codexAsksToResume(ChatGoalState state) =>
    state == ChatGoalState.paused || state == ChatGoalState.blocked;

/// The goal of session [session] as its row in [home]'s database holds it
/// now, its words from their file where they stand in one ([_wordsOf]); one with
/// a null state for none there, or one that's met. Null where the database
/// can't tell.
GoalStands? codexGoalHeld(String home, String session, {String? logins}) {
  final path = '$home/goals_1.sqlite';
  if (!File(path).existsSync()) return null;
  try {
    final db = sqlite3.open(path, mode: OpenMode.readOnly);
    try {
      // Its journal lets it be read as Codex writes: only a repair of it
      // holds a read back.
      db.execute('PRAGMA busy_timeout = 100');
      final row = db.select(
        'SELECT objective, status, token_budget, tokens_used, '
        'time_used_seconds, created_at_ms, updated_at_ms '
        'FROM thread_goals WHERE thread_id = ?',
        [session],
      ).firstOrNull;
      if (row == null) {
        return GoalStands(_epoch, objective: '', state: null);
      }
      final status = row['status'] as String;
      return GoalStands(
        _atMs(row['updated_at_ms'] as int),
        objective: _wordsOf(
          row['objective'] as String,
          home: home,
          logins: logins,
        ),
        state: _stateOf(status),
        outOfUsage: status == 'usage_limited',
        met: status == 'complete',
        since: _atMs(row['created_at_ms'] as int),
        workedMs: (row['time_used_seconds'] as int) * 1000,
        tokens: row['tokens_used'] as int,
        budget: row['token_budget'] as int?,
      );
    } finally {
      db.close();
    }
  } on Object {
    return null;
  }
}

/// When the goal of each of [sessions] that isn't over last changed, by its
/// session, as [home]'s database holds them now, in one read of it (S868);
/// none for a session with none there, nor where the database can't tell.
Map<String, DateTime> codexGoalsHeldAt(String home, List<String> sessions) {
  final path = '$home/goals_1.sqlite';
  if (!File(path).existsSync()) return const {};
  try {
    final db = sqlite3.open(path, mode: OpenMode.readOnly);
    try {
      db.execute('PRAGMA busy_timeout = 100');
      final rows = db.select(
        'SELECT thread_id, status, updated_at_ms FROM thread_goals '
        'WHERE thread_id IN (${List.filled(sessions.length, '?').join(', ')})',
        sessions,
      );
      return {
        for (final row in rows)
          if (_stateOf(row['status'] as String) != null)
            row['thread_id'] as String: _atMs(row['updated_at_ms'] as int),
      };
    } finally {
      db.close();
    }
  } on Object {
    return const {};
  }
}

final _epoch = DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);

DateTime _atMs(int ms) => DateTime.fromMillisecondsSinceEpoch(ms, isUtc: true);

/// The goal of a `thread_goal_updated` line's or a goal tool's [goal], at
/// [at], its line drawing that it's met with [drawn], and its words from its
/// file where they stand in one ([_wordsOf]); null for one that isn't as Codex
/// writes it.
GoalStands? _standsIn(
  Object? goal,
  DateTime at, {
  GoalActor? pausedBy,
  bool drawn = false,
  String? home,
  String? logins,
}) {
  if (goal case {
    'objective': final String objective,
    'status': final String status,
  }) {
    int? count(String key) => switch (goal[key]) {
      final int count when count >= 0 => count,
      _ => null,
    };
    final state = _stateOf(status);
    return GoalStands(
      at,
      objective: _wordsOf(objective, home: home, logins: logins),
      state: state,
      since: switch (count('createdAt')) {
        final seconds? => _atMs(seconds * 1000),
        null => null,
      },
      pausedBy: state == ChatGoalState.paused ? pausedBy : null,
      workedMs: switch (count('timeUsedSeconds')) {
        final seconds? => seconds * 1000,
        null => null,
      },
      tokens: count('tokensUsed'),
      budget: count('tokenBudget'),
      met: status == 'complete',
      drawn: drawn,
    );
  }
  return null;
}

/// What a line of Codex's rollout tells of its goal: your change of it, what
/// its agent's goal tools answered, and its turns' starts and ends.
List<GoalFact> codexGoalFacts(String line) {
  if (!_needles.any(line.contains)) return const [];
  final json = jsonObject(line);
  final payload = json?['payload'];
  if (json == null || payload is! Map) return const [];
  final at = entryTime(json['timestamp']);
  return [
    ?switch (payload['type']) {
      'thread_goal_updated' => _standsIn(
        payload['goal'],
        at,
        pausedBy: GoalActor.you,
      ),
      'message' when _stepIn(payload) == GoalStep.cleared => GoalCleared(at),
      'custom_tool_call_output' ||
      'function_call_output' => _toldIn(payload['output'], at),
      'task_started' => StoredTurn(at),
      'task_complete' || 'turn_aborted' => StoredTurn(at, ended: true),
      _ => null,
    },
  ];
}

/// The goal a goal tool's [output], written [at], tells; null for any other.
GoalStands? _toldIn(Object? output, DateTime at) {
  final answer = _answerIn(output);
  return _standsIn(answer?['goal'], at, drawn: _saysMet(answer));
}

/// Whether a goal tool's [answer] says the goal was just met: a note goes with
/// one alone, `completionBudgetReport`, which one read later has none of, nor
/// one met within a second.
bool _saysMet(Map<String, Object?>? answer) =>
    answer?['completionBudgetReport'] is String;

const _needles = [
  '"thread_goal_updated"',
  'codex_internal_context',
  'completionBudgetReport',
  '"task_started"',
  '"task_complete"',
  '"turn_aborted"',
];

/// Your goal, as the `thread_goal_updated` line [payload] of [id], written
/// [at], sets it: your message, its words the goal's, which went in and
/// proves the `/goal` typed. Null for a change of one set before, as its times
/// tell, whatever it has counted, which its `user_goal` note draws
/// ([codexGoalNote]).
///
/// Its note tells its words only while they're short, so your message comes
/// from here, a long one's from its file ([_wordsOf]).
ItemEntry? codexGoalSet(
  Map<dynamic, dynamic> payload, {
  required String id,
  required DateTime at,
  String? home,
  String? logins,
}) {
  final justSet = switch (payload['goal']) {
    {'createdAt': final int set, 'updatedAt': final int changed} =>
      set == changed,
    _ => false,
  };
  final goal = _standsIn(
    payload['goal'],
    at,
    home: home,
    logins: logins,
  );
  if (!justSet || goal == null || goal.state != ChatGoalState.working) {
    return null;
  }
  return ItemEntry(
    chatItem(
      id: id,
      kind: ChatItemKind.userText,
      at: at,
      text: goal.objective,
    ).copyWith(
      goalLine: GoalLine(
        step: GoalStep.started,
        loop: false,
        typedAs: '/goal ${goal.objective}',
      ),
    ),
    typedIn: true,
  );
}

/// The line of a note Codex writes of its goal, a [payload] `message` of
/// [id], written [at]: your pause, your resume or your clear, each proving
/// its command typed; or a turn Codex starts toward it, which it opens. Null
/// for your goal set, drawn as your message ([codexGoalSet]), for what a turn
/// under way is told, as that its budget is spent, and for any other message.
ItemEntry? codexGoalNote(
  Map<dynamic, dynamic> payload, {
  required String id,
  required DateTime at,
}) {
  final step = _stepIn(payload);
  if (step == null) return null;
  return ItemEntry(
    goalNotice(
      id: id,
      at: at,
      line: step == GoalStep.goalTurn
          ? GoalLine(step: step, loop: false)
          : GoalLine(
              step: step,
              loop: false,
              by: GoalActor.you,
              typedAs: switch (step) {
                GoalStep.paused => '/goal pause',
                GoalStep.resumed => '/goal resume',
                _ => goalClearCommand,
              },
            ),
    ),
    startsTurn: step == GoalStep.goalTurn,
  );
}

/// The line of the goal met, by its agent, that [output], a goal tool's
/// written [at], tells ([_saysMet]), with its time and its tokens; null for any
/// other output.
ChatItem? codexGoalMet(
  Object? output, {
  required String id,
  required DateTime at,
}) {
  final goal = _toldIn(output, at);
  return goal == null || !goal.drawn || !goal.met
      ? null
      : goalNotice(id: id, at: at, line: goalMetLine(goal));
}

/// The answer of a goal tool in a call's [output], its JSON as the tool gave
/// it, or as a script printed it whole, a part of its own; null for none.
Map<String, Object?>? _answerIn(Object? output) {
  final texts = switch (output) {
    final String text => [text],
    final List<Object?> parts => [
      for (final part in parts)
        if (part case {'text': final String text}) text,
    ],
    _ => const <String>[],
  };
  for (final text in texts) {
    if (!text.contains('"completionBudgetReport"')) continue;
    if (jsonObject(text) case final answer?) return answer;
  }
  return null;
}

/// The step a note Codex writes of its goal, a [payload] `message`, tells;
/// null for one that tells none of these, and for any other message.
GoalStep? _stepIn(Map<dynamic, dynamic> payload) {
  if (payload case {
    'role': 'user',
    'content': [{'text': final String text}],
  }) {
    final note = _note.firstMatch(text);
    // Its objective, which holds words of yours, is one line of its own.
    return switch ((note?[1], note?[2]?.trim().split('\n').first)) {
      ('goal', final first?) when first.startsWith('Continue working') =>
        GoalStep.goalTurn,
      ('user_goal', 'User cleared the goal.') => GoalStep.cleared,
      ('user_goal', 'User set goal status: "paused".') => GoalStep.paused,
      ('user_goal', 'User set goal status: "active".') => GoalStep.resumed,
      _ => null,
    };
  }
  return null;
}

final _note = RegExp(
  r'^<codex_internal_context source="(user_goal|goal)">\n([\s\S]*)'
  r'</codex_internal_context>',
);
