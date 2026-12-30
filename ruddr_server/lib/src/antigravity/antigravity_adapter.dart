import '../agents/effort_slugs.dart';
import '../generated/protocol.dart';
import '../one_line.dart';
import '../transcripts/adapter.dart';
import '../transcripts/entry.dart';
import '../transcripts/launch_reads.dart' show VersionNamed;
import '../transcripts/state_calls.dart';
import '../transcripts/team_calls.dart';
import 'antigravity_stops.dart';

/// Antigravity's transcript (S259; SPEC §9.4), the steps its CLI writes for
/// a conversation, `brain/<id>/.system_generated/logs/transcript_full.jsonl`,
/// one JSON object a line, each by its `step_index` and `created_at`, as
/// agy 1.5.15 writes them (S259's probe):
///
/// - `USER_INPUT` is what went in, its words between `<USER_REQUEST>` and
///   `</USER_REQUEST>`, the metadata agy adds after them left out.
/// - `PLANNER_RESPONSE` is a step of its model's: its `content`, its words;
///   its `tool_calls`, each by its tool's name and arguments; its `model`,
///   by its slug, the effort a suffix ([EffortSlugs]); and the tokens its
///   request read. Words on a step that calls a tool are a progress note.
///   A step that calls none is its executor's normal end: its words are
///   its reply, and the step ends its turn as it draws them
///   ([ItemEntry.endsTurn]), with no line of its own for the end; one with
///   no words ends it alone.
/// - `GENERIC` is a call's result, which names no call: its step follows
///   the step that called it, a call's result for each of its calls in
///   their order, so a call's id is its result's step, in its transcript
///   ([ItemEntry.callsInTranscript]). A call is drawn running until its
///   result, a result item of its call's id, as every agent's ends its
///   call, which draws nothing of its own: the step holds no output. A
///   call you deny on its dialog gets no result, nor does its turn get an
///   end: the next turn's end ends it in a page, and agy's rest on the
///   chat's row ([AgentProgram.transcriptEndsEveryCall]).
///   One still running once its call's wait is over goes on as a task of
///   agy's, its result's step `RUNNING` (S732; [AntigravityTasks]).
/// - `CHECKPOINT` is a compaction, which marks no trigger.
/// - A step cut short, by your Esc or as its terminal ended, is written
///   `CANCELED`, the same for either (S732's probe, on 1.6.4): its model's
///   with the words it had written, none as it thought, and a call's
///   result with none of its output ([ItemEntry.callCut]). Neither ends its
///   turn: after your Esc hc's rest does
///   ([AgentProgram.transcriptEndsEveryCall]), and one its terminal's end
///   cut goes on as it's back.
/// - `ERROR_MESSAGE` is one of its own tries that failed, in its turn
///   (S359; [antigravityCauseOf]): agy's words of it, a notice of its own,
///   never its words to you, marked with the cause they tell, so a lost
///   connection's or capacity's line stands for each (S244). It ends no
///   turn, nor is it a failure each: agy tries again itself, and hc's
///   error ends its turn ([antigravityStopAt]).
///
/// Its `SYSTEM_MESSAGE` steps, what agy tells its model, draw nothing, but
/// one that tells a task's end sets it to work again, a turn of its own
/// (S732); nor does its `thinking`, as no reader takes a step's items after its words.
/// No line names its version, nor what it runs on apart from a step of its
/// model's, which its choices' reader reads ([AntigravityChoices]).
final class AntigravityAdapter implements TranscriptAdapter {
  const AntigravityAdapter({this.unread});

  /// Hears the names its steps hold that it doesn't know (S848).
  final OnUnread? unread;

  /// How far a step came, as it says: one cut short ends no turn (S732).
  static const _statuses = {
    'CANCELED': 'read',
    'DONE': 'its end',
    'ERROR': 'its end, whose own step says why',
    'RUNNING': 'read by antigravity_reads.dart',
  };

  /// The steps it leaves out, and why.
  static const _stepsLeftOut = {
    'SYSTEM_MESSAGE': "the model's context, but a task's end",
  };

  /// A message typed in its turn waits on its screen alone, and goes in as
  /// that turn is over (S732's probe): its transcript tells no queue.
  @override
  List<String> get queueHints => const [];

  /// A message that went in, or a step of its model's: its words, and the
  /// end of its turn.
  @override
  bool mayTellAnswer(String line) =>
      line.contains('"USER_INPUT"') || line.contains('"PLANNER_RESPONSE"');

  /// A message that went in, or a step of its model's: its words, and the
  /// calls it makes.
  @override
  bool maySay(String line) => mayTellAnswer(line);

  /// The time of the step its id names ([idOf]), as its line writes it,
  /// `"created_at":"…"`: its index alone, a number, matches too many.
  @override
  String lineMarkOf(String itemId) => switch (_ids.firstMatch(itemId)) {
    final id? => id[1]!,
    null => itemId,
  };

  /// No line names agy's version: its terminal's label does (S147).
  @override
  VersionNamed? versionOf(String line) => null;

  @override
  List<ChatItem> settle(List<ChatItem> items) => items;

  @override
  TranscriptEntry parse(String line) {
    final json = jsonObject(line);
    final step = json?['step_index'];
    final created = stringOf(json?['created_at']);
    if (json == null) return const Skipped();
    if (step is! int || created == null) {
      return passedOver(
        unread,
        UnreadIn.stepWithout,
        step is int ? 'created_at' : 'step_index',
      );
    }
    final at = entryTime(created);
    final id = idOf(created, step);
    if (json['status'] case final status?) {
      passedOver(unread, UnreadIn.stepStatus, status, _statuses);
    }
    return switch (json['type']) {
      'USER_INPUT' => switch (_askedIn(json)) {
        final asked? => messageEntry(id: id, at: at, text: asked),
        null => const Skipped(),
      },
      'PLANNER_RESPONSE' => _planned(json, id, step, at),
      'GENERIC' => ItemEntry(
        chatItem(
          id: id,
          kind: ChatItemKind.toolResult,
          at: at,
          toolCallId: callIdOf(step),
        ),
        callsInTranscript: true,
        callCut: _cut(json),
        leaves: [
          if (json['status'] == 'RUNNING')
            ?antigravityTaskLeft(stringOf(json['content']) ?? '')?.task,
          ...wakesSetIn(stringOf(json['content']) ?? ''),
        ],
      ),
      'SYSTEM_MESSAGE' => switch (antigravityTaskEnds(
        stringOf(json['content']) ?? '',
      ).where((end) => end.finished).firstOrNull) {
        (:final task, finished: _, exitCode: _) => ItemEntry(
          chatItem(id: id, kind: ChatItemKind.quietStart, at: at),
          typedIn: true,
          ends: [task],
        ),
        null => passedOver(
          unread,
          UnreadIn.step,
          'SYSTEM_MESSAGE',
          _stepsLeftOut,
        ),
      },
      'CHECKPOINT' => ItemEntry(
        chatItem(id: id, kind: ChatItemKind.compaction, at: at),
      ),
      'ERROR_MESSAGE' => switch (stringOf(json['error'])) {
        final error? when error.trim().isNotEmpty => ItemEntry(
          chatItem(
            id: id,
            kind: ChatItemKind.notice,
            at: at,
            text: error,
          ).copyWith(failureCause: antigravityCauseOf(error)),
        ),
        _ => const Skipped(),
      },
      final type => passedOver(unread, UnreadIn.step, type, _stepsLeftOut),
    };
  }

  /// The message a `USER_INPUT` step, [json], holds.
  static String? _askedIn(Map<String, Object?> json) =>
      _request.firstMatch(stringOf(json['content']) ?? '')?[1];

  /// The words of a message that went in, as agy wraps them, the metadata
  /// it adds after them left out.
  static final _request = RegExp(
    r'^<USER_REQUEST>\n([\s\S]*)\n</USER_REQUEST>(?:\n<ADDITIONAL_METADATA>[\s\S]*)?$',
  );

  /// The id of step [step], made at [created], as its line writes that
  /// time: its line names no id of its own, and a conversation's indices
  /// start again at each conversation, so its time keeps it apart. A call
  /// it makes takes it, then `:call:` and the call's place.
  static String idOf(String created, int step) => 'agy:$created:$step';

  /// A step's id ([idOf]), or a call's of it: the time it was made, then
  /// its index, then a call's place.
  static final _ids = RegExp(r'^agy:(.*?):\d+(?::call:\d+)?$');

  /// The id of the call whose result is step [step], its conversation's
  /// alone: a reader gives it its transcript's key
  /// ([ItemEntry.callsInTranscript]), as each conversation counts its
  /// steps from the first.
  static String callIdOf(int step) => 'agy-call:$step';

  /// Whether a step, [json], was cut short (S732).
  static bool _cut(Map<String, Object?> json) => json['status'] == 'CANCELED';

  /// A step of its model's, step [step]: its words, a progress note ahead
  /// of the calls it makes, each after it; else its reply, which ends its
  /// turn, or the turn's end alone for a step with neither. One cut short
  /// ends none (S732).
  static TranscriptEntry _planned(
    Map<String, Object?> json,
    String id,
    int step,
    DateTime at,
  ) {
    final calls = [
      for (final (:index, :tool, :args) in callsOf(json))
        _call(tool, args, '$id:call:$index', callIdOf(step + 1 + index), at),
    ];
    final said = agentWords(stringOf(json['content']) ?? '');
    final words = said == null || said.trim().isEmpty ? null : said;
    final context = _contextOf(json, at);
    if (calls.isEmpty) {
      if (words == null) {
        if (_cut(json)) return const Skipped();
        // Its lone `·`, which ends its turn with nothing to you (S966).
        return said == null
            ? ItemEntry(
                chatItem(id: id, kind: ChatItemKind.quietEnd, at: at),
                context: context,
                endsTurn: true,
              )
            : TurnFinished(at: at);
      }
      return ItemEntry(
        chatItem(
          id: id,
          kind: ChatItemKind.assistantText,
          at: at,
          text: words,
          messageId: id,
        ),
        context: context,
        endsTurn: !_cut(json),
      );
    }
    final drawn = [
      if (words != null)
        chatItem(id: id, kind: ChatItemKind.progressNote, at: at, text: words),
      ...calls,
    ];
    return ItemEntry(
      drawn.first,
      after: drawn.sublist(1),
      context: context,
      callsInTranscript: true,
    );
  }

  /// The calls a step of its model's, [json], makes, in their order: each
  /// its place among them, its tool, as agy names it, and its arguments,
  /// none for none (S290; S387's work reads them too).
  static List<({int index, String tool, Map<dynamic, dynamic> args})> callsOf(
    Map<String, Object?> json,
  ) => [
    if (json['tool_calls'] case final List calls)
      for (final (index, call) in calls.indexed)
        if (call case final Map<dynamic, dynamic> call)
          (
            index: index,
            tool: stringOf(call['name']) ?? 'tool',
            args: switch (call['args']) {
              final Map<dynamic, dynamic> args => args,
              _ => const <dynamic, dynamic>{},
            },
          ),
  ];

  /// What a PLANNER_RESPONSE step [json] tells of its request's tokens
  /// (S357): those it sent, those its cache gave included, and those it
  /// wrote; null for a step that names none.
  static RequestUsage? usageOf(Map<String, Object?> json) {
    final input = json['input_tokens'];
    if (input is! int) return null;
    int count(String field) => switch (json[field]) {
      final int count => count,
      _ => 0,
    };
    return (
      input: input + count('cache_read_tokens'),
      output: count('output_tokens'),
    );
  }

  /// What its request read: the tokens it sent, those its cache gave
  /// included, on its model; none for a step that names none.
  static ContextReading? _contextOf(Map<String, Object?> json, DateTime at) {
    final usage = usageOf(json);
    if (usage == null || usage.input <= 0) return null;
    return ContextReading(
      tokens: usage.input,
      at: at,
      model: switch (stringOf(json['model'])) {
        final slug? => EffortSlugs.split(slug).model,
        null => null,
      },
    );
  }

  /// A tool it called: its shell's, `run_command`, by the command it ran,
  /// code (S426), Ruddr's own calls as their lines; `read_file` as `read`;
  /// any other by its tool, each by the summary agy gives it, words, else
  /// the first text its arguments hold, with the files it names
  /// ([filesOf]), which lead its line, as Claude's and Codex's do (L272).
  /// A tool's call runs until its result, as Claude's do; Ruddr's own
  /// calls are their lines.
  static ChatItem _call(
    String tool,
    Map<dynamic, dynamic> args,
    String id,
    String callId,
    DateTime at,
  ) {
    if (tool == 'run_command') {
      final script = stringOf(args['CommandLine']) ?? '';
      if (teamCallOf(script) case final team?) {
        return chatItem(
          id: id,
          kind: team.kind,
          at: at,
          toolName: 'command',
          toolCallId: callId,
          text: team.text,
          toName: team.toName,
        );
      }
      if (stateCallOf(script) case final state?) {
        return chatItem(
          id: id,
          kind: state.kind,
          at: at,
          toolName: 'command',
          toolCallId: callId,
          text: state.line,
          stateBlock: state.block,
        );
      }
      return chatItem(
        id: id,
        kind: ChatItemKind.toolCall,
        at: at,
        toolName: 'command',
        toolKind: antigravityToolKind(tool),
        toolAsCalled: tool,
        toolCallId: callId,
        toolSummary: oneLine(script),
        toolSummaryCode: true,
        running: true,
      );
    }
    return chatItem(
      id: id,
      kind: ChatItemKind.toolCall,
      at: at,
      toolName: tool == 'read_file' ? 'read' : tool,
      toolKind: antigravityToolKind(tool),
      toolAsCalled: tool,
      toolCallId: callId,
      toolSummary: switch (stringOf(args['toolSummary'])) {
        final summary? when summary.trim().isNotEmpty => oneLine(summary),
        _ => firstStringOf(args),
      },
      toolFiles: filesOf(tool, args),
      running: true,
    );
  }

  /// The files an agy tool call names by their paths (S290; chat.md, *A
  /// file's line leads with its name*): `read_file`'s and those of its
  /// calls that write one ([antigravityWrites]), each its `Path` (L327),
  /// the tools of agy's recordings that name one. Null for any other.
  static List<String>? filesOf(String tool, Map<dynamic, dynamic> args) =>
      switch (args['Path']) {
        final String path
            when (tool == 'read_file' || antigravityWrites.contains(tool)) &&
                path.trim().isNotEmpty =>
          [path],
        _ => null,
      };
}

/// An agy call's kind, by its tool's name, as Antigravity's cell of the
/// contract's row names it (S424; other-agents.md, *A call's kind*): Run
/// `run_command`; Read `read_file`; Edit each call that writes a file
/// ([antigravityWrites]), `write_file` and `edit_file`; Agent
/// `invoke_subagent`. Any other is Other, by its name, `run_workflow`
/// among them.
ToolKind antigravityToolKind(String tool) => switch (tool) {
  'run_command' => ToolKind.run,
  'read_file' => ToolKind.read,
  _ when antigravityWrites.contains(tool) => ToolKind.edit,
  'invoke_subagent' => ToolKind.agent,
  _ => ToolKind.other,
};

/// The message [line] gave Antigravity, whole, as its screen draws it; null
/// for a line that is none (S732; AgentProgram.askedOnScreen).
String? antigravityAsked(String line) {
  if (!line.contains('"USER_INPUT"')) return null;
  final json = jsonObject(line);
  return json?['type'] == 'USER_INPUT'
      ? AntigravityAdapter._askedIn(json!)
      : null;
}

/// The task that a command still running once its call's wait was over goes on
/// as, by its result's [content], with that command (S732's probe), and the
/// file its logs go to, null where it names none; null for a result of any
/// other.
({String task, String command, String? log})? antigravityTaskLeft(
  String content,
) => switch (_taskLeft.firstMatch(content)) {
  final left? => (
    task: left[1]!,
    command: left[2]!,
    log: switch (Uri.tryParse(left[3]!.trim())) {
      final uri? when uri.isScheme('file') && uri.host.isEmpty =>
        uri.toFilePath(windows: false),
      _ => null,
    },
  ),
  null => null,
};

final _taskLeft = RegExp(
  r'^Tool is running as a background task with task id: (\S+)\n'
  r'Task Description: ([\s\S]*?)\nTask logs are available at: (.*)$',
  multiLine: true,
);

/// The tasks whose end a `SYSTEM_MESSAGE` of agy's, [content], tells its
/// model (S732's probe): "finished with result:" for one that ran to its
/// end, which sets its agent to work again, or "was canceled with result:"
/// for one its terminal's end took, told once its session is back. With the
/// code its command exited with, where its result says.
Iterable<({String task, bool finished, int? exitCode})> antigravityTaskEnds(
  String content,
) sync* {
  final ends = _taskEnds.allMatches(content).toList();
  for (final (index, end) in ends.indexed) {
    final result = content.substring(
      end.end,
      index + 1 < ends.length ? ends[index + 1].start : content.length,
    );
    yield (
      task: end[1]!,
      finished: end[2] == 'finished',
      exitCode: int.tryParse(_exitedWith.firstMatch(result)?[1] ?? ''),
    );
  }
}

final _exitedWith = RegExp(
  r'^Command exited with code (-?\d+)',
  multiLine: true,
);

final _taskEnds = RegExp(
  r'^\[Message\] .*? content=Task id "([^"]+)" (finished|was canceled) '
  r'with result:$',
  multiLine: true,
);

/// The calls of agy's that write a file, by their names, each naming it by
/// its `Path` (L274's probe on agy 1.5.22): `write_file`, which wrote a new
/// one, and `edit_file`, which edited it. It has none that deletes.
const antigravityWrites = {'write_file', 'edit_file'};
