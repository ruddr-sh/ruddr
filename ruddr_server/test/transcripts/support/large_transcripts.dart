import 'dart:convert';
import 'dart:io';

/// Writes a Claude transcript of about [mib] MiB at [path], as long as the
/// owner's are (S91: up to 1.3 GiB, 2.5 to 9.4 KiB a line): turns of a
/// prompt, the agent's words, six Bash calls with their output, its reply
/// and the turn's end, in Claude Code's shapes, of neutral filler. Every
/// turn ended, the last [endedAgo] ago, and every call has its result; with
/// [leftRunning], the first turn's first call ran in the background as the
/// command it describes, and its task never reported back, so it runs on.
Future<void> writeLargeTranscript(
  String path, {
  required int mib,
  String? leftRunning,
  Duration endedAgo = const Duration(minutes: 5),
}) async {
  final turns = (mib * 1024 * 1024 / _turn(2, DateTime.now()).length).ceil();
  final first = DateTime.now().toUtc().subtract(
    endedAgo + _turnLength * turns,
  );
  final sink = File(path).openWrite();
  final chunk = StringBuffer();
  for (var n = 1; n <= turns; n++) {
    chunk.write(
      _turn(
        n,
        first.add(_turnLength * (n - 1)),
        leftRunning: n == 1 ? leftRunning : null,
      ),
    );
    if (chunk.length > 1024 * 1024) {
      sink.write(chunk);
      chunk.clear();
    }
  }
  sink.write(chunk);
  await sink.close();
}

/// Turn [n]'s lines, its first at [start], each timed line [_step] after
/// the one before; with [leftRunning], its first call runs in the
/// background as that command.
String _turn(int n, DateTime start, {String? leftRunning}) {
  var at = start.toUtc();
  String stamp() {
    final stamped = at.toIso8601String();
    at = at.add(_step);
    return stamped;
  }

  final turn = StringBuffer()
    ..writeln('{"type":"permission-mode","permissionMode":"default"}')
    ..writeln(
      '{"isSidechain":false,"type":"user","message":{"role":"user",'
      '"content":"Look at part $n of the plan."},"uuid":"u-$n",'
      '"timestamp":"${stamp()}"}',
    )
    ..writeln(_assistant('a-$n', stamp(), '{"type":"text","text":"$_words"}'));
  for (var call = 0; call < 6; call++) {
    final id = 'toolu_${n}_$call';
    if (call == 0 && leftRunning != null) {
      turn
        ..writeln(
          _assistant(
            'c-${n}_$call',
            stamp(),
            jsonEncode({
              'type': 'tool_use',
              'id': id,
              'name': 'Bash',
              'input': {
                'command': 'tail -f part$n.log',
                'description': leftRunning,
                'run_in_background': true,
              },
            }),
          ),
        )
        ..writeln(
          '{"isSidechain":false,"type":"user","message":{"role":"user",'
          '"content":[{"tool_use_id":"$id","type":"tool_result",'
          '"content":"Command running in background with ID: left-$n."}]},'
          '"uuid":"r-${n}_$call","timestamp":"${stamp()}",'
          '"toolUseResult":{"stdout":"","stderr":"","interrupted":false,'
          '"backgroundTaskId":"left-$n"}}',
        );
      continue;
    }
    turn
      ..writeln(
        _assistant(
          'c-${n}_$call',
          stamp(),
          '{"type":"tool_use","id":"$id","name":"Bash",'
              '"input":{"command":"ls part$n/$call","description":"List it"}}',
        ),
      )
      ..writeln(
        '{"isSidechain":false,"type":"user","message":{"role":"user",'
        '"content":[{"tool_use_id":"$id","type":"tool_result",'
        '"content":"$_output"}]},"uuid":"r-${n}_$call",'
        '"timestamp":"${stamp()}","toolUseResult":{"stdout":"$_words",'
        '"stderr":"","interrupted":false}}',
      );
  }
  turn
    ..writeln(_assistant('e-$n', stamp(), '{"type":"text","text":"$_words"}'))
    ..writeln(
      '{"isSidechain":false,"type":"system","subtype":"turn_duration",'
      '"durationMs":40000,"timestamp":"${stamp()}","uuid":"d-$n",'
      '"isMeta":false}',
    );
  if (n % 20 == 1) {
    turn.writeln('{"type":"ai-title","aiTitle":"Part $n of the plan"}');
  }
  return turn.toString();
}

/// One of the agent's lines, holding [block], with its context's usage.
String _assistant(String id, String at, String block) =>
    '{"isSidechain":false,"message":{"id":"msg_$id","role":"assistant",'
    '"model":"claude-opus-5-5","content":[$block],"usage":{"input_tokens":4,'
    '"cache_creation_input_tokens":900,"cache_read_input_tokens":120000,'
    '"output_tokens":400}},"type":"assistant","uuid":"$id",'
    '"timestamp":"$at"}';

/// Neutral filler, a line's worth.
final _words = List.filled(
  40,
  'the tide rises over a quiet shore and falls back',
).join(' ');

/// A call's output: lines of filler.
final _output = List.filled(4, _words).join(r'\n');

/// A turn's timed lines are 16, [_step] apart.
const _step = Duration(milliseconds: 2500);
const _turnLength = Duration(seconds: 40);
