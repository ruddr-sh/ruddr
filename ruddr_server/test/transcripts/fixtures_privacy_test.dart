import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

import '../../tool/contract_live.dart' show machineZone;
import '../contract/support/kit.dart';

/// The committed fixtures, every agent kit's recorded transcripts, hold
/// probe sessions only, and only what the chat uses of them (AGENTS.md,
/// Sensitive content; test/contract/kits/README.md): this fails when one
/// holds what a session loaded or who ran it. A subagent's own transcript, in
/// the folder of the session it's of, is one of them (S975).
void main() {
  group('Given every committed transcript fixture,', () {
    late Map<String, List<Map<String, Object?>>> fixtures;

    setUpAll(() {
      fixtures = {
        for (final file in Directory(
          Kit.kits,
        ).listSync(recursive: true).whereType<File>().where(_isTranscript))
          file.path: [
            for (final line in file.readAsLinesSync())
              if (line.isNotEmpty) jsonDecode(line) as Map<String, Object?>,
          ],
      };
    });

    /// The fixture lines that break [rule], as `path:line`.
    List<String> breaking(bool Function(Map<String, Object?> line) rule) => [
      for (final MapEntry(key: path, value: lines) in fixtures.entries)
        for (var i = 0; i < lines.length; i++)
          if (rule(lines[i])) '$path:${i + 1}',
    ];

    test('when they are listed, '
        'then there are one hundred and fifteen of them.', () {
      expect(fixtures.length, 115);
    });

    test(
      'when their attachments are read, '
      "then each but a queued message or a goal's status holds its type only: no body, no prompt snapshot.",
      () {
        expect(
          breaking(
            (line) => switch (line['attachment']) {
              final Map<String, Object?> attachment =>
                attachment['type'] != 'queued_command' &&
                    attachment['type'] != 'goal_status' &&
                    attachment.keys.any((key) => key != 'type'),
              _ => false,
            },
          ),
          isEmpty,
        );
      },
    );

    test(
      'when their session-owner and cost lines are read, '
      'then they hold their kind only.',
      () {
        expect(
          breaking(
            (line) =>
                (line['type'] == 'session-owner' ||
                    line['type'] == 'cost-state') &&
                line.keys.any(
                  (key) => !const {'type', 'uuid', 'timestamp'}.contains(key),
                ),
          ),
          isEmpty,
        );
      },
    );

    test(
      'when every key in them is read, '
      'then none names an account, an organisation or an email.',
      () {
        bool named(Object? value) => switch (value) {
          final Map<String, Object?> map => map.entries.any(
            (entry) =>
                RegExp(
                  'account|organi[sz]ation|e-?mail',
                  caseSensitive: false,
                ).hasMatch(entry.key) ||
                named(entry.value),
          ),
          final List<Object?> list => list.any(named),
          _ => false,
        };

        expect(breaking(named), isEmpty);
      },
    );

    test(
      'when every field in them is read, '
      'then each is one the adapters read to classify or draw a line, or one that tells a background task, a command, a subagent, a goal or a loop.',
      () {
        // Paths: `.` between keys, `[]` for a list's elements, `.*` for
        // anything below (a tool call's input, which its card reads).
        const claude = {
          'type',
          'uuid',
          'timestamp',
          'subtype',
          'operation',
          'isSidechain',
          'isMeta',
          'isCompactSummary',
          'turnCompanion',
          'promptId',
          'aiTitle',
          'durationMs',
          'frameUrl',
          'title',
          'content',
          'message.id',
          'message.model',
          // Why the API stopped a message: a call's, a progress note's (L233).
          'message.stop_reason',
          'message.usage.input_tokens',
          'message.usage.cache_creation_input_tokens',
          'message.usage.cache_read_input_tokens',
          'message.content',
          'message.content[].type',
          'message.content[].text',
          'message.content[].thinking',
          'message.content[].name',
          'message.content[].id',
          'message.content[].tool_use_id',
          'message.content[].input.*',
          'message.content[].content',
          'message.content[].content[].type',
          'message.content[].content[].text',
          // Whether a call's result is an error, as a command you denied
          // has, which tells it never ran (S189, S246).
          'message.content[].is_error',
          'toolUseResult.url',
          'toolUseResult.title',
          'toolUseResult.success',
          'toolUseResult.message',
          'toolUseResult.backgroundTaskId',
          // The file a command left running prints to (S976).
          'toolUseResult.backgroundOutputPath',
          'toolUseResult.task_id',
          // A subagent's start in the background, its id and its model, and
          // one a message started again (S975).
          'toolUseResult.isAsync',
          'toolUseResult.status',
          'toolUseResult.agentId',
          // Its kind, its tokens and its time, as a turn that waited for it
          // gets them (S976).
          'toolUseResult.agentType',
          'toolUseResult.totalTokens',
          'toolUseResult.totalDurationMs',
          'toolUseResult.resolvedModel',
          'toolUseResult.resumedAgentId',
          'attachment.type',
          'attachment.commandMode',
          'attachment.delivery_id',
          'attachment.prompt',
          'attachment.prompt[].type',
          'attachment.prompt[].text',
          'attachment.origin.kind',
          'attachment.origin.name',
          'attachment.origin.from',
          'attachment.origin.verifiedPeerPid',
          'attachment.origin.body',
          'attachment.met',
          'attachment.sentinel',
          'attachment.condition',
          'attachment.reason',
          'attachment.iterations',
          'attachment.durationMs',
          'attachment.tokens',
          'compactMetadata.trigger',
          'compactMetadata.preTokens',
          'compactMetadata.postTokens',
          'origin.kind',
          'origin.name',
          'origin.from',
          'origin.verifiedPeerPid',
          'origin.body',
          // A background task's notice Claude only wrote down as it
          // resumed, which starts no turn (S683).
          'queueTranscriptOnly',
          // A loop's (L461): a scheduled task's firing, its task, cron and
          // kind; the turn it starts, its task and what woke it; and a
          // CronCreate, CronList or ScheduleWakeup result, each task, its
          // schedule and its next firing, or that the loop stopped.
          'taskId',
          'cron',
          'taskKind',
          'cronKind',
          'scheduledTaskId',
          'wakeupSource',
          'turnOrigin',
          'toolUseResult.id',
          'toolUseResult.humanSchedule',
          'toolUseResult.recurring',
          'toolUseResult.nextFireAt',
          'toolUseResult.maxAgeMs',
          'toolUseResult.jobs[].id',
          'toolUseResult.jobs[].cron',
          'toolUseResult.jobs[].recurring',
          'toolUseResult.jobs[].nextFireAt',
          'toolUseResult.scheduledFor',
          'toolUseResult.clampedDelaySeconds',
          'toolUseResult.wasClamped',
          'toolUseResult.stopped',
          // Why a turn ended short (S146).
          'isApiErrorMessage',
          'error',
          'apiError',
          'apiErrorParams.rate_limit_info.resetsAt',
        };
        const codex = {
          'timestamp',
          'type',
          'payload',
          'payload.type',
          'payload.duration_ms',
          'payload.call_id',
          'payload.name',
          'payload.input',
          'payload.arguments',
          'payload.item.type',
          'payload.item.id',
          'payload.item.content',
          'payload.item.content[]',
          'payload.item.content[].type',
          'payload.item.content[].text',
          'payload.item.content[].path',
          'payload.item.summary_text',
          'payload.item.summary_text[]',
          'payload.item.summary_text[].text',
          'payload.item.raw_content',
          'payload.item.raw_content[]',
          'payload.item.raw_content[].text',
          'payload.item.command',
          'payload.item.command[]',
          'payload.item.aggregated_output',
          'payload.item.process_id',
          'payload.item.exit_code',
          'payload.output',
          'payload.output[].type',
          'payload.output[].text',
          'payload.info.last_token_usage.input_tokens',
          'payload.info.model_context_window',
          'payload.goal.objective',
          'payload.goal.status',
          'payload.goal.tokenBudget',
          'payload.goal.tokensUsed',
          'payload.goal.timeUsedSeconds',
          'payload.goal.createdAt',
          'payload.goal.updatedAt',
          // The notes Codex keeps of its goal (S534), which the rule of its
          // response messages, below, holds to those alone.
          'payload.id',
          'payload.role',
          'payload.content',
          'payload.content[]',
          'payload.content[].type',
          'payload.content[].text',
          'payload.turn_attribution.turn_trigger',
          // Why a turn ended short (S146).
          'payload.error.codex_error_info.*',
          // What the session runs on from here (S85, S179).
          'payload.thread_settings.model',
          'payload.thread_settings.reasoning_effort',
          // A progress note's label, an MCP call's app, server, tool and
          // arguments, and each file a patch changes, by its kind of
          // change, never what it wrote (L220).
          'payload.item.phase',
          'payload.item.appName',
          'payload.item.server',
          'payload.item.tool',
          'payload.item.arguments.*',
          'payload.item.changes{}.type',
          // Where a patch moved a file, and whether it went in, which its
          // line and the chat's work read (S369; codexWork).
          'payload.item.changes{}.move_path',
          'payload.item.status',
          // What a subagent came to, by its thread and its path; and its own
          // rollout's start, whose thread it is and where its own lines begin,
          // each by its place there (S975).
          'payload.item.kind',
          'payload.item.agent_thread_id',
          'payload.item.agent_path',
          'payload.item.model',
          'ordinal',
          'payload.parent_thread_id',
          'payload.thread_source',
          'payload.agent_path',
          'payload.agent_role',
          'payload.subagent_history_start_ordinal',
        };
        // Antigravity's steps (S259): its words, its calls, what its
        // request read, and its own failed tries' words (S359); none of a
        // call's result, which is what a command printed, nor a
        // compaction's summary.
        const antigravity = {
          'step_index',
          'source',
          'type',
          'status',
          'created_at',
          'model',
          'input_tokens',
          'cache_read_tokens',
          'output_tokens',
          'tool_calls[].name',
          'tool_calls[].args.*',
          'content',
          'error',
        };
        // Grok's (S317): its reader's lines, from its store, what draws
        // them, its words, its calls and its title, none of a call's
        // result, and a notice's task's title, its call's line and what
        // it is (S429): what ended, a match of a command's output, or the
        // reason its task or its store gives, none of Grok's words to its
        // model; the ids of the tasks a call's result left running or saw
        // end (S453); and the server's own, each turn's end, with its
        // tokens and model calls, and its context, its compactions, what it
        // runs on, and a stop's cause, its login's (S318); a loop's firing's
        // mark and the loop's words, its goal as its store holds it, and its
        // goal's step, paused or resumed, and who took it (S531); and the
        // mark of an await that ends a loop standing, its stop (S541).
        const grok = {
          'type',
          'id',
          'at',
          'title',
          'text',
          'note',
          'tool',
          'args.*',
          'call',
          'ended.*',
          'event',
          'taskReason',
          'reason',
          'background',
          'ends[]',
          'grok',
          'turn',
          'sent',
          'model',
          'context',
          'effort',
          'tokens',
          'calls',
          'cause',
          'loop',
          'prompt',
          'goalId',
          'objective',
          'status',
          'idleRounds',
          'activeMs',
          'continuations',
          'step',
          'by',
          'stopsLoop',
        };
        // The maps whose keys are values, as a patch's paths: each key
        // reads as `{}`.
        const keyed = {'payload.item.changes'};
        Iterable<String> fields(Object? value, String path) sync* {
          switch (value) {
            case final Map<String, Object?> map when map.isNotEmpty:
              for (final MapEntry(:key, value: child) in map.entries) {
                yield* fields(
                  child,
                  keyed.contains(path)
                      ? '$path{}'
                      : path.isEmpty
                      ? key
                      : '$path.$key',
                );
              }
            case final List<Object?> list when list.isNotEmpty:
              for (final element in list) {
                yield* fields(element, '$path[]');
              }
            default:
              yield path;
          }
        }

        // What the sanitizer keeps whole: a path named with `.*` and all
        // below it, such as a call's empty input, `{}` (L176's Yield).
        bool allowed(Set<String> set, String path) =>
            set.contains(path) ||
            set.any(
              (pattern) =>
                  pattern.endsWith('.*') &&
                  (path == pattern.substring(0, pattern.length - 2) ||
                      path.startsWith(
                        pattern.substring(0, pattern.length - 1),
                      )),
            );

        expect(
          [
            for (final MapEntry(key: file, value: lines) in fixtures.entries)
              for (var i = 0; i < lines.length; i++)
                for (final path in fields(lines[i], ''))
                  if (!allowed(
                    file.contains('/codex/')
                        ? codex
                        : file.contains('/antigravity/')
                        ? antigravity
                        : file.contains('/grok/')
                        ? grok
                        : claude,
                    path,
                  ))
                    '$file:${i + 1} $path',
          ],
          isEmpty,
        );
      },
    );

    test(
      'when their text is read, '
      'then it holds no email address.',
      () {
        final email = RegExp(r'[\w.+-]+@[\w-]+\.[\w.-]+');

        expect(breaking((line) => email.hasMatch(jsonEncode(line))), isEmpty);
      },
    );

    test(
      'when a compaction\'s summary is read, '
      'then its text is the sanitizer\'s placeholder.',
      () {
        final summaries = [
          for (final lines in fixtures.values)
            for (final line in lines)
              if (line['isCompactSummary'] == true)
                (line['message'] as Map)['content'],
        ];

        expect(summaries, [
          '[summary removed by the sanitizer]',
          '[summary removed by the sanitizer]',
          '[summary removed by the sanitizer]',
        ]);
      },
    );

    test(
      'when Codex\'s session, turn context and response messages are read, '
      "then they hold their type only, but for the notes Codex keeps of its goal and whose a subagent's session is.",
      () {
        /// Whether [payload] is a note Codex keeps of its goal, in its own
        /// words and the goal's (S534).
        bool notesGoal(Map<Object?, Object?> payload) => switch (payload) {
          {
            'type': 'message',
            'role': 'user',
            'content': [{'text': final String text}],
          } =>
            text.startsWith('<codex_internal_context source="goal">') ||
                text.startsWith('<codex_internal_context source="user_goal">'),
          _ => false,
        };

        /// Whether [payload] is a subagent's session's, its thread, its
        /// agent's and where its own lines begin alone (S975).
        bool startsSubagent(Map<Object?, Object?> payload) =>
            payload['thread_source'] == 'subagent' &&
            payload.keys.every(
              const {
                'id',
                'parent_thread_id',
                'thread_source',
                'agent_path',
                'agent_role',
                'subagent_history_start_ordinal',
              }.contains,
            );

        expect(
          breaking((line) {
            final payload = line['payload'];
            if (payload is! Map ||
                notesGoal(payload) ||
                startsSubagent(payload)) {
              return false;
            }
            final cut =
                const {
                  'session_meta',
                  'turn_context',
                  'world_state',
                }.contains(line['type']) ||
                (line['type'] == 'response_item' &&
                    const {
                      'message',
                      'reasoning',
                      'additional_tools',
                    }.contains(payload['type']));
            return cut && payload.keys.any((key) => key != 'type');
          }),
          isEmpty,
        );
      },
    );
  });

  group(
    'Given every committed recording of the kits but their transcripts,',
    () {
      late Map<String, String> recordings;

      setUpAll(() {
        recordings = {
          for (final file
              in Directory(Kit.kits)
                  .listSync(recursive: true)
                  .whereType<File>()
                  .where(
                    (file) =>
                        !_isTranscript(file) &&
                        (file.path.endsWith('.jsonl') ||
                            file.path.endsWith('.json') ||
                            file.path.endsWith('.sqlite')),
                  ))
            file.path: _readable(file),
        };
      });

      test('when they are listed, '
          'then there are some.', () {
        expect(recordings, isNotEmpty);
      });

      test(
        'when every word in them is read, '
        'then none is an email.',
        () {
          expect(
            [
              for (final MapEntry(key: path, value: text) in recordings.entries)
                if (RegExp(
                  r'[\w.+-]+@[\w-]+\.[a-z]{2,}',
                  caseSensitive: false,
                ).hasMatch(text))
                  path,
            ],
            isEmpty,
          );
        },
      );

      test(
        'when every word in them is read, '
        'then none names a plan of Claude\'s, as its banner shows yours.',
        () {
          const plans = [
            'Claude Pro',
            'Claude Max',
            'Claude Team',
            'Claude Enterprise',
            'Claude Ultra',
          ];
          expect(
            [
              for (final MapEntry(key: path, value: text) in recordings.entries)
                for (final plan in plans)
                  if (text.contains(plan)) '$path: $plan',
            ],
            isEmpty,
          );
        },
      );

      test(
        'when every key in them is read, '
        'then none names an account, an organisation, a plan or a machine.',
        () {
          const named = [
            '"email"',
            '"accountId"',
            '"account"',
            '"organization"',
            '"organization_uuid"',
            '"installationId"',
            '"serverName"',
            '"planType"',
            '"subscription_type"',
          ];
          expect(
            [
              for (final MapEntry(key: path, value: text) in recordings.entries)
                for (final key in named)
                  if (text.contains(key)) '$path: $key',
            ],
            isEmpty,
          );
        },
      );

      test(
        'when every project folder of Claude\'s in them is read, '
        'then each is in the stand-in\'s home, never in who ran it\'s.',
        () {
          expect(
            {
              for (final text in recordings.values)
                for (final match in RegExp(
                  r'-home-([A-Za-z0-9]+)-',
                ).allMatches(text))
                  match.group(1),
            },
            everyElement('someone'),
          );
        },
      );

      test(
        'when every home folder in them is read, '
        'then each is the stand-in\'s, never who ran it.',
        () {
          expect(
            {
              for (final text in recordings.values)
                for (final match in RegExp(
                  r'/home/([^/"\s\\]+)',
                ).allMatches(text))
                  match.group(1),
            },
            everyElement('someone'),
          );
        },
      );
    },
  );

  group(
    "Given this machine's time zone and every committed file of the kits,",
    () {
      late String? zone;
      late Map<String, String> files;

      setUpAll(() {
        zone = machineZone();
        files = {
          for (final file in Directory(
            Kit.kits,
          ).listSync(recursive: true).whereType<File>())
            file.path: _readable(file),
        };
      });

      test(
        'when every word in them is read, '
        'then none names that zone, which would say where who ran them lives.',
        () {
          final named = zone;
          if (named == null) {
            markTestSkipped('this machine names no time zone');
            return;
          }

          expect(
            [
              for (final MapEntry(key: path, value: text) in files.entries)
                if (text.contains(named)) path,
            ],
            isEmpty,
          );
        },
      );
    },
  );
}

/// [file]'s text, and a terminal recording's bytes as text too: its
/// output and its input, which a kit keeps in base64, each way as one
/// stream, so a word two chunks split reads whole; and a store's bytes,
/// as a kit may keep its CLI's, each a character, so the text its blobs
/// hold reads as it is.
String _readable(File file) {
  if (file.path.endsWith('.sqlite')) {
    return latin1.decode(file.readAsBytesSync());
  }
  final text = file.readAsStringSync();
  if (!file.parent.path.endsWith('/terminal')) return text;
  final streams = {'out': <int>[], 'in': <int>[]};
  final rest = <String>[];
  for (final line in const LineSplitter().convert(text)) {
    if (line.isEmpty) continue;
    for (final MapEntry(:key, :value)
        in (jsonDecode(line) as Map<String, Object?>).entries) {
      switch ((key, value)) {
        case ('in' || 'out', final String bytes):
          streams[key]!.addAll(base64.decode(bytes));
        case (_, final value):
          rest.add('$value');
      }
    }
  }
  return [
    for (final stream in streams.values)
      utf8.decode(stream, allowMalformed: true),
    ...rest,
  ].join('\n');
}

/// Whether [file] is a transcript of a kit's: a session's, or a subagent's of
/// one, in the folder named after it.
bool _isTranscript(File file) =>
    file.path.contains('/transcripts/') && file.path.endsWith('.jsonl');
