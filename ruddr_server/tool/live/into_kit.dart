// A live run's raw recordings into a kit's (S183; S179's conversions, made
// the live tier's): each through the repository's sanitizers, with what's
// of the owner's hidden by stand-ins, into the paths its kit keeps them at
// (test/contract/kits/README.md). Nothing raw leaves the run's scratch
// folder.
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:ruddr_server/src/agents/agent_programs.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/grok/grok_reader.dart';

import '../../test/contract/support/kit.dart';
import '../sanitize_recording.dart' as recording;
import '../sanitize_transcript.dart' as transcript;
import 'bring_sdk.dart';
import 'hooks.dart';

/// The phases of a session whose transcripts a kit keeps, in the order
/// they run, each cut where the one before it ended.
const sessionPhases = [
  'launch',
  'role',
  'turn',
  'image',
  'pick-1',
  'pick-2',
  'pick-3',
  'resume',
];

/// Writes [text] as [kit]'s recording [path], stamped in its `kit.yaml` by
/// [installed], the CLI version that recorded it, and its SHA-256, as a
/// live run stamps its own, for a run that records one alone (S203): the
/// stamps kept in order, an older one of its path replaced.
Future<void> intoKitAlone(
  Kit kit,
  String path,
  String text, {
  required String installed,
}) async {
  final into = File('${kit.folder}/$path');
  await into.parent.create(recursive: true);
  await into.writeAsString(text);
  final sha = sha256.convert(await into.readAsBytes());
  final yaml = File('${kit.folder}/kit.yaml');
  final lines = (await yaml.readAsLines())
    ..removeWhere((line) => line.startsWith('  $path: '));
  final at = lines.indexOf('recordings:');
  final stamps = [
    ...lines.sublist(at + 1),
    '  $path: {cli: $installed, sha256: $sha}',
  ]..sort();
  await yaml.writeAsString(
    [...lines.sublist(0, at + 1), ...stamps, ''].join('\n'),
  );
}

/// The run's [raw] recordings of [kind]'s agent, sanitized with [hides]
/// into [run] at their kit's paths; those paths.
Future<List<String>> intoKit(
  AgentKind kind,
  String raw,
  String run,
  Map<String, String> hides,
) async {
  final written = <String>[];
  Future<void> write(String path, String text) async {
    final file = File('$run/$path');
    await file.parent.create(recursive: true);
    await file.writeAsString(text);
    written.add(path);
  }

  String json(String text) => '${recording.hidden(text.trim(), hides)}\n';
  String lines(List<String> lines) => [
    for (final line in lines)
      if (line.isNotEmpty)
        '${transcript.sanitizeLine(kind, recording.hidden(line, hides))}\n',
  ].join();

  // The session: its command lines and pick, hc's events by phase, its
  // transcript cut where each phase ended, its screens, hooks and keys.
  final session = '$raw/session';
  if (Directory(session).existsSync()) {
    for (final name in ['launch', 'resume', 'pick']) {
      await write(
        '$name.json',
        json(await File('$session/$name.json').readAsString()),
      );
    }
    final phases = <String, List<String>>{};
    for (final line in await File('$session/events.jsonl').readAsLines()) {
      if (line.isEmpty) continue;
      final event = jsonDecode(line) as Map<String, Object?>;
      final phase = event['phase']! as String;
      if (phase == 'end' || phase == 'done' || phase == 'switch') continue;
      (phases[phase] ??= []).add(
        recording.hidden(
          recording.event(
            jsonEncode({'type': event['type'], 'data': event['data']}),
          ),
          hides,
        ),
      );
    }
    for (final MapEntry(key: phase, value: events) in phases.entries) {
      await write(
        'events/$phase.jsonl',
        [for (final e in events) '$e\n'].join(),
      );
    }
    final all = await File(
      (await File('$session/transcript.txt').readAsString()).trim(),
    ).readAsLines();
    final marks =
        (jsonDecode(
                  await File('$session/marks.json').readAsString(),
                )
                as Map)
            .cast<String, int>();
    var start = 0;
    for (final phase in sessionPhases) {
      final end = marks[phase];
      if (end == null) continue;
      if (end > start) {
        await write(
          'transcripts/$phase.jsonl',
          lines(all.sublist(start, end)),
        );
      }
      start = end;
    }
    for (final (from, to) in const [
      ('screen-permission', 'screens/permission'),
      ('screen-deny', 'screens/deny'),
      ('screen-question', 'screens/question'),
      ('screen-switch-model', 'screens/switch_model'),
      ('permission_keys', 'keys/permission'),
      ('deny_keys', 'keys/deny'),
    ]) {
      final file = File('$session/$from.json');
      if (file.existsSync()) {
        await write('$to.json', json(file.readAsStringSync()));
      }
    }
    final kept = keptHooks('$session/hooks');
    // Allow?'s asks to run a command, the one you allow, then the one you
    // deny: a question asks Allow? of its tool too.
    final commands = [
      for (final hook in kept)
        if (hook.name == 'on-permission' &&
            !hook.input.contains('"AskUserQuestion"'))
          hook,
    ];
    for (final (index, to) in const [
      (0, 'hooks/permission.json'),
      (1, 'hooks/deny.json'),
    ]) {
      if (index < commands.length) {
        await write(to, _hook(commands[index].input, hides));
      }
    }
    final question = kept.where((hook) => hook.name == 'on-ask').firstOrNull;
    if (question != null) {
      await write('hooks/question.json', _hook(question.input, hides));
    }
    // Allow?'s session, whole: what it ran, and what it was told.
    final asked = File('$session/permission-transcript.txt');
    if (asked.existsSync()) {
      await write(
        'transcripts/permission.jsonl',
        lines(await File(asked.readAsStringSync().trim()).readAsLines()),
      );
    }
    // What an agent whose transcript the server writes kept of its
    // sessions beside their conversations at each rest the server read
    // (TranscriptMirrors), in order.
    final rests = File('$session/rests.jsonl');
    if (rests.existsSync()) {
      await write(
        'rests.jsonl',
        [
          for (final line in await rests.readAsLines())
            if (line.isNotEmpty)
              '${recording.rest(recording.hidden(line, hides))}\n',
        ].join(),
      );
    }
    // Its session's store at each phase's end, for an agent whose store
    // the server follows (LiveAgent.history): each made a kit's by its
    // reader's own kit_store.mjs, only the blobs its turns need, each
    // hidden text a stand-in of its length.
    final history = Directory('$session/history');
    if (history.existsSync()) {
      for (final store in history.listSync(recursive: true)) {
        if (store is! File || !store.path.endsWith('/session.sqlite')) {
          continue;
        }
        final from = store.parent.path;
        final path = from.substring(session.length + 1);
        await _kitStore(kind, from, '$run/$path', hides);
        written.addAll(['$path/session.sqlite', '$path/meta.json']);
      }
    }
  }

  // Its work session (tool/live/work.dart), its transcript cut where each step
  // ended, and where its goal stood then.
  final work = '$raw/work';
  if (File('$work/marks.json').existsSync()) {
    final all = await File('$work/transcript.jsonl').readAsLines();
    final marks = jsonDecode(await File('$work/marks.json').readAsString());
    for (final mark in (marks as List).cast<Map<String, Object?>>()) {
      final step = mark['step']! as String;
      final (from, to) = (mark['from']! as int, mark['to']! as int);
      await write('work/$step.jsonl', lines(all.sublist(from, to)));
      final goal = File('$work/$step.goal.json');
      if (goal.existsSync()) {
        await write('work/$step.goal.json', json(goal.readAsStringSync()));
      }
    }
  }

  // The terminals, byte for byte, with where each hook ran.
  final terminals = Directory('$raw/terminal');
  if (terminals.existsSync()) {
    for (final folder in terminals.listSync().whereType<Directory>()) {
      final name = folder.uri.pathSegments.where((s) => s.isNotEmpty).last;
      await write(
        'terminal/$name.jsonl',
        recording.terminal(_terminal(folder.path, hides), hides),
      );
    }
  }

  // The account's answers and its models list.
  for (final (from, to) in const [
    ('usage_logged_in', 'usage/logged_in.jsonl'),
    ('usage_logged_out', 'usage/logged_out.jsonl'),
    ('login_logged_in', 'login/logged_in.jsonl'),
    ('login_logged_out', 'login/logged_out.jsonl'),
    ('usage_token_refused', 'usage/token_refused.jsonl'),
    ('usage_token_taken', 'usage/token_taken.jsonl'),
    ('models', 'models.jsonl'),
    ('shortcuts', 'shortcuts.jsonl'),
  ]) {
    final file = File('$raw/accounts/$from.jsonl');
    if (file.existsSync()) {
      await write(
        to,
        recording.conversation(
          file.readAsStringSync(),
          hides,
          // A models list its program prints as text keeps each line
          // (L274): its reader reads them.
          printed:
              from == 'models' &&
              !(programOf(kind)?.models?.speaksJson ?? true),
        ),
      );
    }
  }

  // What its models read read in its home besides its answer
  // (ModelPart.readsInHome), by its path there, as its reader reads it:
  // Grok's model cache.
  final kept = Directory('$raw/accounts/models');
  if (kept.existsSync()) {
    for (final file in kept.listSync(recursive: true).whereType<File>()) {
      await write(
        'models/${file.path.substring(kept.path.length + 1)}',
        recording.modelsKept(file.readAsStringSync()),
      );
    }
  }

  // Its own trust dialog: its screen, and the keys that answered it each
  // way.
  for (final (from, to) in const [
    ('screen', 'screens/trust'),
    ('allow', 'keys/trust_allow'),
    ('deny', 'keys/trust_deny'),
  ]) {
    final file = File('$raw/trust/$from.json');
    if (file.existsSync()) {
      await write('$to.json', json(file.readAsStringSync()));
    }
  }

  // The stops made on purpose.
  for (final name in ['login', 'connection']) {
    final file = File('$raw/stops/$name.jsonl');
    if (file.existsSync()) {
      await write('transcripts/$name.jsonl', lines(file.readAsLinesSync()));
    }
  }
  return written;
}

/// A hook's [input] as a kit keeps it.
String _hook(String input, Map<String, String> hides) =>
    '${jsonEncode(recording.hook(jsonDecode(recording.hidden(input, hides))))}\n';

/// The terminal `script` logged in [folder], as a kit's lines: its output
/// and input as they came, with each hook's run and end where they came
/// among them.
String _terminal(String folder, Map<String, String> hides) {
  final io = File('$folder/io.log').readAsBytesSync();
  // `script`'s own line, first.
  final data = io.sublist(io.indexOf(0x0a) + 1);
  final start = int.parse(File('$folder/start').readAsStringSync().trim());
  final marks = <(double, Map<String, Object?>)>[
    for (final hook in keptHooks('$folder/hooks')) ...[
      (
        (hook.at - start) / 1e9,
        {
          'hook': hookEvents[hook.name],
          'stdin': _hook(hook.input, hides).trim(),
        },
      ),
      if (hook.end case final end?)
        ((end - start) / 1e9, {'hookEnded': hookEvents[hook.name]}),
    ],
  ]..sort((a, b) => a.$1.compareTo(b.$1));
  final events = <Map<String, Object?>>[];
  var at = 0.0;
  var offset = 0;
  var next = 0;
  for (final line in File('$folder/timing.log').readAsLinesSync()) {
    final parts = line.split(' ');
    if (parts.length < 3 || (parts[0] != 'O' && parts[0] != 'I')) continue;
    at += double.parse(parts[1]);
    while (next < marks.length && marks[next].$1 <= at) {
      events.add(marks[next++].$2);
    }
    final count = int.parse(parts[2]);
    events.add({
      parts[0] == 'O' ? 'out' : 'in': base64.encode(
        data.sublist(offset, offset + count),
      ),
    });
    offset += count;
  }
  while (next < marks.length) {
    events.add(marks[next++].$2);
  }
  return [for (final event in events) '${jsonEncode(event)}\n'].join();
}

/// The store a run kept in [from] made a kit's in [into], by the reader's
/// own `kit_store.mjs` beside it, on its agent's own Node, as the reader
/// runs: Grok's, of your Grok's home ([GrokReader.nodeOf]), on Cursor's SDK
/// from your caches, fetched first when it isn't there ([bringGrokSdk]).
///
/// Throws [StateError] when there's no Node to run it on, or it fails, and
/// what [bringGrokSdk] throws when the SDK doesn't come.
Future<void> _kitStore(
  AgentKind kind,
  String from,
  String into,
  Map<String, String> hides,
) async {
  if (kind != AgentKind.grok) {
    throw StateError('no kit store of ${kind.name}\'s history');
  }
  final node = GrokReader.nodeOf('${Platform.environment['HOME']}/.grok');
  if (node == null) {
    throw StateError('Grok\'s own Node isn\'t in ~/.grok/runtime');
  }
  final script = '${File(GrokReader.scriptHere()).parent.path}/kit_store.mjs';
  final ran = await Process.run(node, [
    '--no-warnings',
    script,
    from,
    into,
    jsonEncode(recording.sameLength(hides)),
    ...['--sdk', await bringGrokSdk(stderr.writeln)],
  ]);
  if (ran.exitCode != 0) {
    throw StateError('kit_store.mjs $from: ${ran.stderr}'.trim());
  }
}
