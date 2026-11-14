import 'dart:convert';

/// Claude's call [callId] of its tool [name] on [input], as it writes it.
String claudeToolUse(
  String callId,
  String name,
  Map<String, Object?> input,
  DateTime at,
) => jsonEncode({
  'type': 'assistant',
  'uuid': '$callId-call',
  'timestamp': at.toUtc().toIso8601String(),
  'message': {
    'id': 'msg_$callId',
    'content': [
      {'type': 'tool_use', 'id': callId, 'name': name, 'input': input},
    ],
  },
});

/// Codex's command [command], ended, having printed [output], as its
/// CommandExecution item tells it.
String codexCommand(
  String id,
  String command,
  String output,
  DateTime at,
) => jsonEncode({
  'timestamp': at.toUtc().toIso8601String(),
  'type': 'event_msg',
  'payload': {
    'type': 'item_completed',
    'item': {
      'id': id,
      'type': 'CommandExecution',
      'command': command,
      'aggregated_output': output,
      'exit_code': 0,
    },
  },
});

/// The output [output] of Claude's call [callId], as it writes its result.
String claudeOutput(
  String id,
  String callId,
  String output,
  DateTime at,
) => jsonEncode({
  'type': 'user',
  'uuid': id,
  'timestamp': at.toUtc().toIso8601String(),
  'message': {
    'content': [
      {
        'type': 'tool_result',
        'tool_use_id': callId,
        'content': output,
        'is_error': false,
      },
    ],
  },
});

/// Claude's publish of the file at [path] as the artifact at [url], titled
/// [title], its [seq]th publish there: the Artifact tool's call, then its
/// result, as Claude writes them (S103's probe: the result's `url`,
/// `title`, `path`, `seq`, and an id of its own as `version`).
List<String> claudePublish(
  String callId, {
  required String url,
  required String title,
  required String path,
  required int seq,
  required DateTime at,
}) => [
  jsonEncode({
    'type': 'assistant',
    'uuid': '$callId-call',
    'timestamp': at.toUtc().toIso8601String(),
    'message': {
      'id': 'msg_$callId',
      'content': [
        {
          'type': 'tool_use',
          'id': callId,
          'name': 'Artifact',
          'input': {'action': 'publish', 'file_path': path},
        },
      ],
    },
  }),
  jsonEncode({
    'type': 'user',
    'uuid': '$callId-result',
    'timestamp': at.toUtc().toIso8601String(),
    'message': {
      'content': [
        {
          'type': 'tool_result',
          'tool_use_id': callId,
          'content': 'Published $url',
          'is_error': false,
        },
      ],
    },
    'toolUseResult': {
      'url': url,
      'title': title,
      'path': path,
      'seq': seq,
      'version': 'v-made-up-$seq',
    },
  }),
];

/// Claude's frame-link of the artifact at [url], titled [title], published
/// from [path], the [count]th artifact of session [session], as Claude
/// writes one during each publish, between its call and its result, with
/// no uuid (S105). Its keys are those the owner's records show, counted
/// alone; every value is made up.
String claudeFrameLink({
  required String url,
  required String title,
  required String path,
  required int count,
  required String session,
  required DateTime at,
}) => jsonEncode({
  'type': 'frame-link',
  'frameUrl': url,
  'title': title,
  'path': path,
  'artifactCount': count,
  'sessionId': session,
  'timestamp': at.toUtc().toIso8601String(),
});

/// Claude's frame-link with no address, its count of session [session]'s
/// artifacts, [count], alone, as it writes most of them (S105). Its keys
/// are those the owner's records show; every value is made up.
String claudeArtifactCount({
  required int count,
  required String session,
  required DateTime at,
}) => jsonEncode({
  'type': 'frame-link',
  'artifactCount': count,
  'sessionId': session,
  'timestamp': at.toUtc().toIso8601String(),
});
