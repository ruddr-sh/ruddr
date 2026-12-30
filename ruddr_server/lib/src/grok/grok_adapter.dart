import '../generated/protocol.dart';
import '../one_line.dart';
import '../transcripts/adapter.dart';
import '../transcripts/entry.dart';
import '../transcripts/goal_book.dart';
import '../transcripts/launch_reads.dart' show VersionNamed;
import '../transcripts/state_calls.dart';
import '../transcripts/team_calls.dart';
import 'grok_reads.dart' show grokWrites;

/// Grok's transcript (S317; SPEC §9.4), the one the server writes as it
/// follows its session's store ([GrokMirror]; grok/p2 B), a line each, by
/// its id, a step that grew given again by its id, as it is now:
///
/// - the reader's lines (`grok/transcript_lines.mjs`), each by its `type`:
///   `title`, its session's title; `userText`, what went in, as any
///   agent's message, but for a message Grok wrote itself that a
///   transcript written before S429 holds as one, wholly Grok's own
///   blocks, which reads as the notice its reader writes now, with no
///   call (S432; [_writtenByGrok]); `notice`, a message Grok wrote itself,
///   never yours (S429), a notice worded by its kind, each beginning its
///   own turn;
///   `assistantText`, its words, a progress note
///   when a later call of its turn follows them (`note`), a line of the run
///   (other-agents.md, part 3), else its turn's reply; `thinking`, its
///   thought, when it says one; `toolCall`, a call of a tool's, its
///   shell's by its command, Ruddr's own calls as their lines, any other
///   by its tool and what it names, the file it names, its `path`,
///   leading its line (L277), but an await that saw a loop's command end,
///   `stopsLoop`, which is that loop's stop line (S541; [grokStopLine]),
///   and `goalStep`, its goal's step, its mirror's (S531; [_goalStep]).
///   Its store writes a call once it ended, so a call is drawn ended as
///   it comes; its result the reader leaves out, as the contract asks for
///   words, notes and calls. What its session runs
///   on, `runsOn`, tells the context window it runs with from there, its
///   model's `context` setting, `272k` for 272,000 tokens, none where it
///   names none (S348; [WindowEntry]); its turns' ends read as none;
/// - the server's own lines (`grok`), from its session's files at each
///   rest: `turn`, its turn's end; `context`, its context at a turn's end
///   where its `usage.json` tells it, with the model it ran on;
///   `compaction`, a compaction its session lists, which marks no
///   trigger; `runs_on`, what its session runs on from there, a pick's
///   too; `stop`, its turn stopped by what its `cause` names, `login`, its
///   login refused, as hc's sign-in block tells it.
///
/// Nothing names its version: its terminal's label does (S147).
final class GrokAdapter implements TranscriptAdapter {
  const GrokAdapter({this.unread});

  /// Hears the names its lines hold that it doesn't know (S848), its reader's
  /// `unread` lines' among them: a step or a turn of its store's that none of
  /// transcript_lines.mjs's lines is of.
  final OnUnread? unread;

  /// The lines of its reader's it leaves out, and why.
  static const _linesLeftOut = {
    'thinking': 'a thought with no words',
    'turnEnded': "a turn's end, told by its mirror's `turn`",
  };

  /// It takes a message into the running turn: no queue to rebuild.
  @override
  List<String> get queueHints => const [];

  /// What went in, yours or Grok's own, its words, or its turn's end.
  @override
  bool mayTellAnswer(String line) =>
      line.contains('"userText"') ||
      line.contains('"notice"') ||
      line.contains('"assistantText"') ||
      line.contains('"grok":"turn"');

  /// What went in, its words, or a call that writes to another agent
  /// ([mayWrite]).
  @override
  bool maySay(String line) =>
      line.contains('"userText"') ||
      line.contains('"assistantText"') ||
      mayWrite(line);

  /// Its id, as its line writes it.
  @override
  String lineMarkOf(String itemId) => itemId;

  @override
  VersionNamed? versionOf(String line) => null;

  @override
  List<ChatItem> settle(List<ChatItem> items) => items;

  @override
  TranscriptEntry parse(String line) {
    final json = jsonObject(line);
    if (json == null) return const Skipped();
    return switch (json['grok']) {
      final String kind => _rested(kind, json),
      _ => _read(json),
    };
  }

  /// A line of its reader's, from its session's store.
  TranscriptEntry _read(Map<String, Object?> json) {
    final id = stringOf(json['id']);
    if (id == null) return passedOver(unread, UnreadIn.lineWithout, 'id');
    final at = entryTime(json['at']);
    final text = stringOf(json['text']) ?? '';
    return switch (json['type']) {
      'title' => switch (stringOf(json['title'])?.trim()) {
        final title? when title.isNotEmpty => TitleEntry(title),
        _ => const Skipped(),
      },
      'userText' => switch (_writtenByGrok(text)) {
        final kind? => _notice(id, at, kind),
        null =>
          grokGoalEntry(text, id: id, at: at) ??
              messageEntry(id: id, at: at, text: _asYouTyped(text)),
      },
      'notice' => _notice(id, at, json),
      // Its goal as its store holds it, which its chat's goal reads
      // (S531): no line of the thread's.
      'goal' => const Skipped(),
      'goalStep' => _goalStep(id, at, json),
      'assistantText' when text.trim().isEmpty => const Skipped(),
      'assistantText' => switch (agentWords(text)) {
        null => ItemEntry(
          chatItem(id: id, kind: ChatItemKind.quietEnd, at: at),
        ),
        final words when json['note'] == true => ItemEntry(
          chatItem(
            id: id,
            kind: ChatItemKind.progressNote,
            at: at,
            text: words,
          ),
        ),
        final words => ItemEntry(
          chatItem(
            id: id,
            kind: ChatItemKind.assistantText,
            at: at,
            text: words,
            messageId: id,
          ),
        ),
      },
      'thinking' when text.trim().isNotEmpty => ItemEntry(
        chatItem(id: id, kind: ChatItemKind.thinking, at: at, text: text),
      ),
      'toolCall' when json['stopsLoop'] == true => ItemEntry(
        grokStopLine(id: id, at: at),
      ),
      'toolCall' => ItemEntry(
        _call(id, json, at),
        leaves: [
          if (json['wakes'] case final List<Object?> wakes)
            for (final wake in wakes) ?stringOf(wake),
        ],
      ),
      'runsOn' => WindowEntry(_windowOf(json['context'])),
      'unread' => passedOver(
        unread,
        json['reader'] == 'turn' ? UnreadIn.turn : UnreadIn.turnStep,
        json['name'],
      ),
      final type => passedOver(unread, UnreadIn.line, type, _linesLeftOut),
    };
  }

  /// Its goal paused, resumed or met, which its mirror writes as its
  /// store's goal changes (S531; GrokMirror.stepsOver), but the pause its
  /// process's end made, which draws none (S541; GrokMirror.endedBefore):
  /// a line of its own,
  /// by you, by Grok itself or by its agent, standing for your `/goal
  /// pause` or `/goal resume`, which it proves typed (S529, D2), where it's
  /// yours; met with its time active and its tokens. Grok checks nothing:
  /// its goal turns are lines of their own.
  static TranscriptEntry _goalStep(
    String id,
    DateTime at,
    Map<String, Object?> json,
  ) {
    final step = switch (json['step']) {
      'paused' => GoalStep.paused,
      'resumed' => GoalStep.resumed,
      'met' => GoalStep.met,
      _ => null,
    };
    if (step == null) return const Skipped();
    final by = switch (json['by']) {
      'you' => GoalActor.you,
      'program' => GoalActor.program,
      'agent' => GoalActor.agent,
      _ => null,
    };
    int? count(String key) => switch (json[key]) {
      final int count when count >= 0 => count,
      _ => null,
    };
    return ItemEntry(
      goalNotice(
        id: id,
        at: at,
        line: GoalLine(
          step: step,
          loop: false,
          by: by,
          durationMs: step == GoalStep.met ? count('activeMs') : null,
          tokens: step == GoalStep.met ? count('tokens') : null,
          typedAs: switch ((by, step)) {
            (GoalActor.you, GoalStep.paused) => '/goal pause',
            (GoalActor.you, GoalStep.resumed) => '/goal resume',
            _ => null,
          },
        ),
      ),
    );
  }

  /// A message Grok wrote itself (S429), never yours: a notice, which
  /// begins a turn of its own, as Claude's notice does, tied to its task's
  /// call where its reader names one, and worded by its kind
  /// ([_noticeText]).
  ///
  /// Its goal's turn and its loop's firing each mark the line as theirs
  /// (S531; GoalLine): a firing with the loop's words, where its reader
  /// gives them. The end of a loop's command that ended that loop is the
  /// loop's stop line, by its agent, in its turn's place (S541;
  /// [grokStopLine]).
  static TranscriptEntry _notice(
    String id,
    DateTime at,
    Map<String, Object?> json,
  ) {
    final item = chatItem(
      id: id,
      kind: ChatItemKind.notice,
      at: at,
      text: _noticeText(json),
      toolCallId: stringOf(json['call']),
    );
    return ItemEntry(
      switch (json) {
        // A loop's command whose end ended the loop, its stop (S541).
        {'stopsLoop': true} => grokStopLine(id: id, at: at),
        {'reason': 'GOAL_CONTINUATION'} => item.copyWith(
          goalLine: GoalLine(step: GoalStep.goalTurn, loop: false),
        ),
        {'loop': true} => item.copyWith(
          text: switch (stringOf(json['prompt'])?.trim()) {
            final prompt? when prompt.isNotEmpty => prompt,
            _ => item.text,
          },
          goalLine: GoalLine(step: GoalStep.fired, loop: true),
        ),
        _ => item,
      },
      startsTurn: true,
    );
  }

  /// What a message Grok wrote itself reads, as its reader's line, [json],
  /// tells its kind, named by its task's title where it gives one: a
  /// background task's end as Claude's line for the same end reads
  /// ([_endedText]); a match of a command's output as Claude's monitor
  /// event, `Monitor event: "…"`; a worker's message, or one that needs
  /// you, and another agent's of its project, by the reason its task
  /// gives; its goal's and its plan's own next steps by theirs; and any
  /// other as Claude's plain notice reads, `A background task ended`.
  static String _noticeText(Map<String, Object?> json) {
    final title = switch (stringOf(json['title'])?.trim()) {
      final title? when title.isNotEmpty => title,
      _ => null,
    };
    String named(String what, String how) =>
        title == null ? '$what $how' : '$what "$title" $how';
    return switch (json) {
      {'ended': final Map<String, Object?> ended} => _endedText(ended, title),
      {'event': true} =>
        title == null ? 'Monitor event' : 'Monitor event: "$title"',
      {'taskReason': 'worker_message'} => named(
        'Background agent',
        'sent a message',
      ),
      {'taskReason': 'worker_needs_attention'} => named(
        'Background agent',
        'needs you',
      ),
      {'taskReason': 'project_session_message'} =>
        'Another agent of the project sent a message',
      {'reason': 'GOAL_CONTINUATION'} => 'Grok continues toward its goal',
      {'reason': 'PLAN_EXECUTION'} => 'Grok carries out its plan',
      _ => 'A background task ended',
    };
  }

  /// What a background task's end reads, its task [title]'s, as [ended],
  /// its reader's line's, tells it: a command's as Claude's reads,
  /// `Background command "…" completed (exit code 0)` or `… failed with
  /// exit code 1`, `completed` or `failed` alone by its status where no
  /// exit code is told, and `was stopped`; a subagent's `Background agent
  /// "…" completed` or `failed`.
  static String _endedText(Map<String, Object?> ended, String? title) {
    final status = stringOf(ended['status']);
    final code = ended['exitCode'];
    final (what, how) = switch (stringOf(ended['kind'])) {
      'subagent' => (
        'Background agent',
        status == 'success' ? 'completed' : 'failed',
      ),
      final kind => (
        kind == 'shell' ? 'Background command' : 'Background task',
        switch ((code, status)) {
          (0, _) => 'completed (exit code 0)',
          (final int code, _) => 'failed with exit code $code',
          (_, 'success' || 'completed') => 'completed',
          (_, 'aborted') => 'was stopped',
          (_, 'error') => 'failed',
          _ => 'ended',
        },
      ),
    };
    return title == null || title.trim().isEmpty
        ? '$what $how'
        : '$what "${title.trim()}" $how';
  }

  /// [text], a message of yours as Grok writes it, as you typed it: a command
  /// of its own is a skill it keeps, `/builtin:<name>`, as its `/loop` is
  /// (S530's probe; S752).
  static String _asYouTyped(String text) =>
      text.replaceFirst(RegExp(r'^/builtin:'), '/');

  /// What a `userText` line's [text] tells of a message Grok wrote itself,
  /// as a transcript written before S429 holds one (S432): its kind, as a
  /// `notice` line of its reader's tells it, its title where it names one,
  /// and no call, which its words never name as its line's. Null for any
  /// other text, yours.
  ///
  /// A message is Grok's when its whole text is one of Grok's own blocks,
  /// by their tags, as a Claude message that's wholly one
  /// `<task-notification>` is a notice (SPEC §9.4), and Grok's
  /// acknowledgement after it, if any ([_acknowledged]); words of yours
  /// before, between or after them keep it yours, whole. Grok's blocks are
  /// (S429's probe of Grok 2.0.15):
  ///
  /// - a command's end: a `<system-reminder>` whose first line reads
  ///   `Background task "<id>" completed (exit code: <n>).`, its title on
  ///   its `Description: <title> | Duration: <time>` line ([_reminded]);
  /// - a task's end, or a match of a command's output: a
  ///   `<system_notification>` holding a `<task>` that begins with its
  ///   `kind:` and `status:` lines, then a `reason:` line for what isn't
  ///   an end, its title on its `title:` line; a match's `task_id:` holds
  ///   `:task_progress:` ([_notified]). A `<timestamp>` comes before it,
  ///   unless Grok's options for a carried task's end leave it out.
  static Map<String, Object?>? _writtenByGrok(String text) {
    final whole = text.trim();
    if (_reminder.firstMatch(whole) case final reminder?
        when _acknowledged(reminder[2])) {
      return _reminded(reminder[1]!);
    }
    if (_notification.firstMatch(whole) case final notification?
        when _acknowledged(notification[2])) {
      return _notified(notification[1]!);
    }
    return null;
  }

  /// A message that's wholly one `<system-reminder>`, its body (1), and
  /// Grok's acknowledgement after it (2), if any.
  static final _reminder = RegExp(
    r'^<system-reminder>\n'
    r'((?:(?!</?system-reminder>)[\s\S])*)'
    r'\n</system-reminder>'
    '$_acknowledgement\$',
  );

  /// A message that's wholly one `<system_notification>`, after its
  /// `<timestamp>`, if any: its body (1), up to its close, which Grok keeps
  /// out of a task's detail, and Grok's acknowledgement after it (2), if
  /// any.
  static final _notification = RegExp(
    r'^(?:<timestamp>[^<\n]*</timestamp>\s*)?'
    r'<system_notification>\n'
    r'((?:(?!</system_notification>)[\s\S])*)'
    r'\n</system_notification>'
    '$_acknowledgement\$',
  );

  /// Grok's `<user_query>` after a block of its own, its text (2), if any.
  static const _acknowledgement =
      r'(?:\s*<user_query>((?:(?!</?user_query>)[\s\S])*)</user_query>)?';

  /// Whether [query], the text of a `<user_query>` after a block of Grok's,
  /// is Grok's own acknowledgement, or there is none: it begins with one
  /// of the leads Grok's host reads its own by ([_acknowledgementLeads]),
  /// once trimmed, as its `isSyntheticUserQuery` does.
  static bool _acknowledged(String? query) =>
      query == null || _acknowledgementLeads.any(query.trim().startsWith);

  /// The leads Grok's host tells the acknowledgements it writes after a
  /// notice of its own by, its `SYNTHETIC_ACKNOWLEDGEMENT_USER_QUERY_PREFIXES`
  /// that `isSyntheticUserQuery` checks a `<user_query>`'s text against
  /// (Grok 2.0.15's `xai-grok-agent-host.cjs`), those written as they are:
  /// a command's (`SHELL_NOTIFICATION_ACKNOWLEDGEMENT_USER_QUERY_BASE`), a
  /// subagent's (`SUBAGENT_NOTIFICATION_VISIBLE_SUMMARY_LEAD` and
  /// `…_HIDDEN_SUMMARY_LEAD`), a worker's finished turn
  /// (`HISTORICAL_VISIBLE_FINISHED_TURN_LEADS`), a project's child
  /// (`USER_DRIVEN_INTERACTIVE_CHILD_LEAD`), a worker's message
  /// (`WORKER_MESSAGE_LEAD`), one that needs you
  /// (`WORKER_NEEDS_ATTENTION_LEAD`), and a teammate's agent's
  /// (`PROJECT_SESSION_MESSAGE_LEAD`). Its consolidated wakes' leads, which
  /// its host renders from parts, aren't among them.
  static const _acknowledgementLeads = [
    'Briefly inform the user about the task result and perform any '
        'follow-up actions (if needed).',
    'The beginning of the above subagent result is already visible to the '
        'user.',
    'A worker finished its turn, and the beginning of its result is already '
        "visible to the user, so don't repeat it unless asked.",
    'Workers finished their turns, and the beginning of each result is '
        "already visible to the user, so don't repeat them unless asked.",
    'Perform any necessary follow-up actions in response to the subagent '
        'completion above.',
    'The user is actively driving this Project child.',
    'A worker agent sent you a message mid-turn.',
    'A worker agent is paused waiting for the user to respond.',
    "A teammate's agent sent you a message from their own chat.",
  ];

  /// What a `<system-reminder>`'s [body] tells of a command's end, as
  /// Grok's reader reads it (`kindOf`, S429): its status, and its exit
  /// code where its first line tells one an int holds; its title, its
  /// `Description:` line's up to its duration. Null for a reminder of
  /// anything else.
  static Map<String, Object?>? _reminded(String body) {
    final end = _commandEnd.firstMatch(body);
    if (end == null) return null;
    final code = _exitCode.firstMatch(end[2] ?? '');
    final described = _described.firstMatch(body)?[1];
    final cut = described?.lastIndexOf(' | Duration: ') ?? -1;
    return {
      'title': ?(cut < 0 ? described : described!.substring(0, cut)),
      'ended': {
        'kind': 'shell',
        'status': end[1],
        'exitCode': ?int.tryParse(code?[1] ?? ''),
      },
    };
  }

  /// A command's end, a reminder's first line: its status (1) and what
  /// it tells after it (2), if anything, as `exit code: 0`.
  static final _commandEnd = RegExp(
    r'^Background task "[^"\n]*" ([a-z]+)(?: \(([^)\n]*)\))?\.(?:\n|$)',
  );

  static final _exitCode = RegExp(r'^exit code: (-?\d+)$');

  static final _described = RegExp(r'^Description: (.*)$', multiLine: true);

  /// What a `<system_notification>`'s [body] tells of its first task, as
  /// Grok's reader reads it (`kindOf`, S429): a match of a command's
  /// output (`event`) where its `task_id:` says so; else a message that
  /// isn't an end by its `reason:` (`taskReason`); else its end, by its
  /// `kind:` and `status:` (`ended`); and its title, its `title:` line's
  /// as Grok wrote it before it escaped it ([_unescaped]), as its store's
  /// metadata keeps it. Null for one holding no task.
  static Map<String, Object?>? _notified(String body) {
    final task = _task.firstMatch(body);
    if (task == null) return null;
    String? line(String name) => RegExp(
      '^$name: (.*)\$',
      multiLine: true,
    ).firstMatch(task[4]!)?[1];
    return {
      'title': ?switch (line('title')) {
        final title? => _unescaped(title),
        null => null,
      },
      if (line('task_id')?.contains(':task_progress:') ?? false)
        'event': true
      else if (task[3] case final reason?)
        'taskReason': reason
      else
        'ended': {'kind': task[1], 'status': task[2]},
    };
  }

  /// [text] as it was before Grok escaped it for its model, as its
  /// `escapePromptXmlText` escapes a task's title in a `<task>` (Grok
  /// 2.0.15's `BackgroundCompletionsPrompt`): `&`, `<` and `>` as `&amp;`,
  /// `&lt;` and `&gt;`, each entity read back once, so a title's own
  /// `&lt;`, written `&amp;lt;`, stays `&lt;`.
  static String _unescaped(String text) => text.replaceAllMapped(
    _entity,
    (entity) => switch (entity[1]) {
      'lt' => '<',
      'gt' => '>',
      _ => '&',
    },
  );

  static final _entity = RegExp('&(amp|lt|gt);');

  /// A notification's first `<task>`: its `kind:` (1), its `status:` (2),
  /// its `reason:` (3), if any, and its lines after them (4), up to its
  /// close, which Grok keeps out of its detail.
  static final _task = RegExp(
    r'<task>\nkind: ([^\n]*)\nstatus: ([^\n]*)\n'
    r'(?:reason: ([^\n]*)\n)?'
    r'((?:(?!</task>)[\s\S])*)</task>',
  );

  /// The window, in tokens, [context] names, as Grok's `context` setting
  /// writes it: thousands, `272k`, or millions, `1m`, of them (S348's
  /// probe: `gpt-6-luna[context=272k]`, whose model cache gives 272,000);
  /// null for none, or one past what any model takes.
  static int? _windowOf(Object? context) => switch (_window.firstMatch(
    '${context ?? ''}',
  )) {
    final match? => int.parse(match[1]!) * (match[2] == 'k' ? 1000 : 1000000),
    null => null,
  };

  /// A window as Grok's `context` setting writes it, of nine digits at
  /// most.
  static final _window = RegExp(r'^([1-9][0-9]{0,8})([km])$');

  /// A line of the server's own, from its session's files at a rest.
  TranscriptEntry _rested(String kind, Map<String, Object?> json) {
    final at = switch (stringOf(json['at'])) {
      final at? => DateTime.tryParse(at)?.toUtc(),
      null => null,
    };
    if (at == null) return const Skipped();
    return switch ((kind, stringOf(json['id']))) {
      ('turn', _) => TurnFinished(
        at: at,
        before: switch (json['before']) {
          final int before => before,
          _ => 0,
        },
      ),
      ('context', _) => switch (json['tokens']) {
        final int tokens when tokens > 0 => ContextEntry(
          ContextReading(
            tokens: tokens,
            at: at,
            model: stringOf(json['model']),
          ),
        ),
        _ => const Skipped(),
      },
      ('compaction', final id?) => ItemEntry(
        chatItem(id: id, kind: ChatItemKind.compaction, at: at),
      ),
      ('stop', _?) => switch (json['cause']) {
        'login' => TurnFinished(
          at: at,
          failure: TurnFailure(at: at, cause: InterruptionCause.login),
        ),
        _ => const Skipped(),
      },
      ('runs_on', _) => switch ((json['model'], json['effort'])) {
        (final String model, final String effort) => RunsOnEntry(
          model: model,
          effort: effort,
        ),
        _ => const Skipped(),
      },
      // One of these with no id is a line cut short, not a new name.
      ('compaction' || 'stop', _) => const Skipped(),
      _ => passedOver(unread, UnreadIn.restLine, kind),
    };
  }

  /// A call's line, [json]: its tool, as Grok names it, its arguments, and
  /// the file its `path` names, trimmed, null for none (L277; S387's work
  /// reads them too). A search's `path` is where it looked, never its file
  /// (L388): a search has none.
  static ({String tool, Map<dynamic, dynamic> args, String? file}) callOf(
    Map<String, Object?> json,
  ) {
    final args = switch (json['args']) {
      final Map<dynamic, dynamic> args => args,
      _ => const <dynamic, dynamic>{},
    };
    final tool = stringOf(json['tool']) ?? 'tool';
    return (
      tool: tool,
      args: args,
      file: switch (stringOf(args['path'])?.trim()) {
        final path? when path.isNotEmpty && !_searches(tool) => path,
        _ => null,
      },
    );
  }

  /// Whether [tool] is a search's ([grokToolKind]), whose `path` names the
  /// folder it looked in.
  static bool _searches(String tool) => grokToolKind(tool) == ToolKind.search;

  /// A tool it called: its shell's (`shellToolCall`) by the command it
  /// ran, code (S426), Ruddr's own calls as their lines, as Codex's
  /// commands read; any other by its tool, `readToolCall` as `read`, and
  /// its words: a search's query, `grepToolCall`'s `pattern` and
  /// `globToolCall`'s `globPattern`, as Claude's Grep and Glob read (L388),
  /// the pattern code as Glob's is (S426); else the file its `path` names
  /// (L277), or the first text its arguments hold, words.
  /// Drawn ended: its store writes a call once it ended.
  static ChatItem _call(String id, Map<String, Object?> json, DateTime at) {
    final (:tool, :args, :file) = callOf(json);
    if (tool == 'shellToolCall') {
      final command = stringOf(args['command']) ?? '';
      if (teamCallOf(command) case final team?) {
        return chatItem(
          id: id,
          kind: team.kind,
          at: at,
          toolName: 'command',
          toolCallId: id,
          text: team.text,
          toName: team.toName,
        );
      }
      if (stateCallOf(command) case final state?) {
        return chatItem(
          id: id,
          kind: state.kind,
          at: at,
          toolName: 'command',
          toolCallId: id,
          text: state.line,
          stateBlock: state.block,
        );
      }
      return chatItem(
        id: id,
        kind: ChatItemKind.toolCall,
        at: at,
        toolName: 'command',
        toolKind: grokToolKind(tool),
        toolAsCalled: tool,
        toolCallId: id,
        toolSummary: oneLine(command),
        toolSummaryCode: true,
      );
    }
    return chatItem(
      id: id,
      kind: ChatItemKind.toolCall,
      at: at,
      toolName: tool.endsWith('ToolCall')
          ? tool.substring(0, tool.length - 'ToolCall'.length)
          : tool,
      toolKind: grokToolKind(tool),
      toolAsCalled: tool,
      toolCallId: id,
      toolSummary: switch (tool) {
        'grepToolCall' => stringOf(args['pattern']),
        'globToolCall' => stringOf(args['globPattern']),
        _ => file ?? firstStringOf(args),
      },
      toolSummaryCode: tool == 'globToolCall',
      toolFiles: file == null ? null : [file],
    );
  }
}

/// The line of a stop of a loop's (S541): Grok's await, by its line's
/// [id], written [at], that saw the task of a loop standing end, its
/// reader's `stopsLoop` (transcript_lines.mjs), as its agent awaits the
/// loop's command it ended, told or of its own, drawn in that call's place:
/// the loop's one stop line, by its agent, or by you where it's in the
/// turn a Stop of yours opened (SendOnce.withSendId), as Claude's
/// CronDelete is (claudeStopLine).
ChatItem grokStopLine({required String id, required DateTime at}) => goalNotice(
  id: id,
  at: at,
  line: GoalLine(step: GoalStep.stopped, loop: true, by: GoalActor.agent),
);

/// A Grok call's kind, by its tool as its reader's line names it, as
/// Grok's cell of the contract's row names it (S424; other-agents.md, *A
/// call's kind*): Run `shellToolCall`; Read `readToolCall`; Edit each call
/// that writes a file ([grokWrites]), `editToolCall` and `deleteToolCall`;
/// Search `grepToolCall`, for words in files, and `globToolCall`, for
/// files by name (S424's probe on Grok 2.0.15). Any other is Other, by its
/// name, `McpToolCall` and `getMcpToolsToolCall` among them.
ToolKind grokToolKind(String tool) => switch (tool) {
  'shellToolCall' => ToolKind.run,
  'readToolCall' => ToolKind.read,
  _ when grokWrites.contains(tool) => ToolKind.edit,
  'grepToolCall' || 'globToolCall' => ToolKind.search,
  _ => ToolKind.other,
};

/// Your goal or your loop, as Grok's `userText` [text] holds what you
/// typed (S531; S530's probe): `/goal` and its objective, as typed, or
/// `/loop` and its arguments, which its TUI writes `/builtin:loop` and
/// them ([typedGoalOf]). Your message, its words without the command,
/// marked with its kind and a loop's interval, which went in, and proves
/// the command typed (S529, D2). Null for any other text: `/goal` with no
/// objective, or one of its own words, which Grok writes no line of, stays
/// as it is.
ItemEntry? grokGoalEntry(
  String text, {
  required String id,
  required DateTime at,
}) {
  final typed = typedGoalOf(text, ownWords: grokGoalWords);
  if (typed == null) return null;
  return ItemEntry(
    chatItem(
      id: id,
      kind: ChatItemKind.userText,
      at: at,
      text: typed.words,
    ).copyWith(goalLine: typed.line),
    typedIn: true,
  );
}

/// The words Grok's `/goal` takes for itself rather than an objective
/// (S530).
const grokGoalWords = {'pause', 'resume', 'status', 'clear'};
