import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:ruddr_server/src/transcripts/launch_reads.dart';
import 'package:test/test.dart';

import 'fixtures.dart';

/// Takes the reads the server makes apart at once ([readsApart]), as reads
/// elsewhere do, until the function it gives ends them: the server's reads
/// apart wait behind them meanwhile (S91, S253). Each waits on a pipe of
/// its own (mechanics only). Ended after the test or group that took them,
/// if not before.
Future<Future<void> Function()> holdReadsApart() async {
  final ends = await holdEachReadApart();
  return () => Future.wait([for (final end in ends) end()]);
}

/// [holdReadsApart], each read ended by a function of its own.
Future<List<Future<void> Function()>> holdEachReadApart() async {
  final folder = (await scratchFolder()).path;
  final pipes = [for (var n = 0; n < readsApart; n++) '$folder/held-$n'];
  final made = await Process.run('mkfifo', pipes);
  if (made.exitCode != 0) throw StateError('mkfifo: ${made.stderr}');
  return [
    for (final pipe in pipes)
      if (_heldOn(pipe) case final held) _endOf(pipe, held),
  ];
}

/// What ends [held], the read that waits on [pipe], once.
Future<void> Function() _endOf(String pipe, Future<void> held) {
  Future<void>? ended;
  Future<void> end() => ended ??= () async {
    // Its read waits for the pipe's writer: one that writes nothing lets it
    // end.
    await (await File(pipe).open(mode: FileMode.writeOnly)).close();
    await held;
  }();
  addTearDown(end);
  return end;
}

/// A read apart that lasts until [pipe] is written, and closed.
Future<Uint8List> _heldOn(String pipe) =>
    readApart(() => File(pipe).readAsBytesSync());

/// Writes a Claude transcript of about [mib] MiB at [path], as long as the
/// owner's are (S91: up to 1.3 GiB, 2.5 to 9.4 KiB a line): turns of a
/// prompt, the agent's words, six Bash calls with their output, its reply
/// and the turn's end, in Claude Code's shapes, of neutral filler. Every
/// turn ended, the last [endedAgo] ago, and every call has its result; with
/// [leftRunning], the first turn's first call ran in the background as the
/// command it describes, and its task never reported back, so it runs on.
/// With [afterMib], they go after the lines of a transcript of that many that
/// this wrote there, as its session's next turns.
Future<void> writeLargeTranscript(
  String path, {
  required int mib,
  int afterMib = 0,
  String? leftRunning,
  Duration endedAgo = const Duration(minutes: 5),
}) => writeTurns(
  path,
  turns: _turnsIn(mib),
  after: _turnsIn(afterMib),
  leftRunning: leftRunning,
  endedAgo: endedAgo,
);

/// How many turns a transcript of about [mib] MiB holds.
int _turnsIn(int mib) =>
    (mib * 1024 * 1024 / _turn(2, DateTime.now()).length).ceil();

/// Writes a Claude transcript of [turns] turns at [path], each as
/// [writeLargeTranscript]'s, every one ended, the last [endedAgo] ago; after
/// the [after] turns it holds, when given.
Future<void> writeTurns(
  String path, {
  required int turns,
  int after = 0,
  String? leftRunning,
  Duration endedAgo = const Duration(minutes: 5),
}) async {
  final first = DateTime.now().toUtc().subtract(
    endedAgo + _turnLength * turns,
  );
  final sink = File(
    path,
  ).openWrite(mode: after == 0 ? FileMode.write : FileMode.append);
  final chunk = StringBuffer();
  for (var n = 1; n <= turns; n++) {
    chunk.write(
      _turn(
        after + n,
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

/// Appends to the Claude transcript at [path] a turn still running: its
/// prompt, the agent's words and [calls] Bash calls, each with its output,
/// in the shapes of [writeLargeTranscript]'s turns, its first line at
/// [startedAt], each after it [_step] later (L451's probe's long turn).
Future<void> appendRunningTurn(
  String path, {
  required int calls,
  required DateTime startedAt,
}) async {
  var at = startedAt.toUtc();
  String stamp() {
    final stamped = at.toIso8601String();
    at = at.add(_step);
    return stamped;
  }

  final sink = File(path).openWrite(mode: FileMode.append)
    ..writeln(
      '{"isSidechain":false,"type":"user","message":{"role":"user",'
      '"content":"Work through every part of the plan."},"uuid":"u-long",'
      '"timestamp":"${stamp()}"}',
    )
    ..writeln(
      _assistant('a-long', stamp(), '{"type":"text","text":"$_words"}'),
    );
  for (var call = 0; call < calls; call++) {
    final id = 'toolu_long_$call';
    sink
      ..writeln(
        _assistant(
          'c-long_$call',
          stamp(),
          '{"type":"tool_use","id":"$id","name":"Bash",'
              '"input":{"command":"ls step$call","description":"List it"}}',
        ),
      )
      ..writeln(
        '{"isSidechain":false,"type":"user","message":{"role":"user",'
        '"content":[{"tool_use_id":"$id","type":"tool_result",'
        '"content":"$_output"}]},"uuid":"r-long_$call",'
        '"timestamp":"${stamp()}","toolUseResult":{"stdout":"$_words",'
        '"stderr":"","interrupted":false}}',
      );
  }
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
