import 'dart:convert';
import 'dart:io';

import 'package:hc_client/testing.dart' show ScratchCore;
import 'package:ruddr_server/src/transcripts/session_starts.dart';

import '../../agents/support/fake_terminals.dart';
import '../../support/executables.dart' show writeExecutable;
import '../../support/held_programs.dart';
import 'kit.dart';

/// The one player every agent's recordings play through (S179;
/// other-agents.md, Contract tests): it hands each recording, byte for
/// byte as recorded, to what the server reads it from, and the server's
/// real readers do the rest. Only what tells one terminal from another is
/// normalized: the terminal hc gave the live run, and its identity labels,
/// become the replay's.
///
/// - hc's events for a terminal ([events]) go out on the fake core, as hc
///   sent them;
/// - a screen hc read ([screen]) is what the fake core's `terminal.read`
///   answers;
/// - a transcript ([transcript]) is written where the server follows it;
/// - a program's conversation is replayed by `play_process.dart`, which
///   runs in the program's place ([program]);
/// - an agent's terminal is replayed by `play_terminal.dart`, which runs
///   in the agent's CLI's place on a scratch core ([onPath]), and keeps
///   the arguments it was given ([argsIn]), the environment it started in
///   ([environmentIn]) and what was typed into it ([typedIn]).
final class Player {
  Player(this.kit);

  final Kit kit;

  /// The program that plays a program's recording, play_process.dart, and the
  /// one that plays a terminal's, play_terminal.dart, compiled ahead
  /// ([heldProgramNow]): the server waits for a program's answer against a
  /// clock, which its compiling would take from (L716, L717).
  static String get processProgram =>
      heldProgramNow('test/contract/support/play_process.dart');
  static String get terminalProgram =>
      heldProgramNow('test/contract/support/play_terminal.dart');

  /// The labels that tell which chat, agent and launch a terminal is
  /// Ruddr's: the replay's own, never the recording's.
  static const identity = {'app', 'ruddr.agent', 'ruddr.chat', 'ruddr.launch'};

  /// The events hc's terminal sent: status, turn, labels and title, as
  /// recorded; a terminal's creation and its program are the replay's own.
  static const played = {'status', 'turn', 'labels', 'title'};

  /// The label that names where an agent writes its transcript.
  static const transcriptLabel = 'ruddr.transcript';

  /// The label that names the session an agent runs, and the start of the
  /// one that says when its session started (`ruddr.s.<session>`).
  static const sessionLabel = 'ruddr.session';
  static const sessionAt = 'ruddr.s.';

  /// The label a session-start hook names the session that started last
  /// by (S268).
  static const startedLabel = 'ruddr.started';

  /// [labels] as the server takes them from hc (S268; SessionStarts): a
  /// session-start hook's `ruddr.s.<session>`, its input as it came, put in
  /// the server's form, with the terminal's `ruddr.session`,
  /// `ruddr.transcript` and `ruddr.source` from the session `ruddr.started`
  /// names ([sessionStartLabels]); labels in the server's form already, as
  /// an older recording's, as they are. A replay's world runs no
  /// SessionStarts of its own, which follows hc's changes.
  static Map<String, Object?> _asTaken(Map<String, Object?> labels) {
    final told = toldSessions({
      for (final MapEntry(:key, :value) in labels.entries)
        if (value is String) key: value,
    });
    if (told.isEmpty) return labels;
    return {
      ...labels,
      ...sessionStartLabels(
        told,
        DateTime.now(),
        started: labels[startedLabel] as String?,
      ),
    };
  }

  /// [told], a session-start hook's `ruddr.s.<session>` (S268), naming the
  /// replay's [session] and its [transcript] in place of the recorded ones,
  /// as its hook would have told them; any other value as it is.
  static Object? _told(Object? told, String? transcript, String session) {
    if (told is! String) return told;
    final Object? input;
    try {
      input = jsonDecode(told);
    } on FormatException {
      return told;
    }
    if (input is! Map<String, Object?>) return told;
    return jsonEncode({
      ...input,
      if (input.containsKey('session_id')) 'session_id': session,
      if (transcript != null && input.containsKey('transcript_path'))
        'transcript_path': transcript,
      if (transcript != null && input.containsKey('path')) 'path': transcript,
    });
  }

  /// Plays [recording], hc's events for one terminal, on [terminal] of
  /// [terminals], in order, through the first that [through] holds of when
  /// given, or, given [after], those after the first it holds of, and
  /// keeps their labels, status and turn as [terminal]'s, as hc keeps what it
  /// sent. With [transcript] and [session], the replay's own, the
  /// labels naming where the agent wrote its transcript and which session
  /// it ran name those instead.
  void events(
    FakeTerminals terminals,
    String terminal,
    String recording, {
    bool Function(Map<String, Object?> event)? through,
    bool Function(Map<String, Object?> event)? after,
    String? transcript,
    String? session,
  }) {
    var playing = after == null;
    final own = {
      for (final MapEntry(:key, :value)
          in ((terminals.records[terminal]!['labels'] as Map?) ?? const {})
              .entries)
        if (identity.contains(key)) '$key': '$value',
    };
    for (final line in kit.lines(recording)) {
      final event = jsonDecode(line) as Map<String, Object?>;
      if (!playing) {
        playing = after!(event);
        continue;
      }
      final type = event['type'] as String;
      if (!played.contains(type)) continue;
      final data = switch ((type, event['data'])) {
        ('labels', {'labels': final Map labels}) => {
          'labels': _asTaken({
            for (final MapEntry(:key, :value) in labels.entries)
              if (!identity.contains(key))
                if (session != null && '$key'.startsWith(sessionAt))
                  '$sessionAt$session': _told(value, transcript, session)
                else if (session != null && key == startedLabel)
                  startedLabel: session
                else
                  '$key': value,
            ...own,
            if (transcript != null && labels.containsKey(transcriptLabel))
              transcriptLabel: transcript,
            if (session != null && labels.containsKey(sessionLabel))
              sessionLabel: session,
          }),
        },
        (_, final data) => data,
      };
      final record = terminals.records[terminal]!;
      switch ((type, data)) {
        case ('labels', {'labels': final Map labels}):
          record['labels'] = labels;
        case ('status', {'status': final Map status}):
          record['status'] = status;
          record['reported'] = true;
        case ('turn', {'turn': final int turn}):
          record['turn'] = turn;
      }
      terminals.push(terminal, type, data);
      if (through?.call(event) ?? false) return;
    }
  }

  /// Has [terminals]' `terminal.read` of [terminal] answer the screen hc
  /// read in [recording].
  void screen(FakeTerminals terminals, String terminal, String recording) {
    final read = jsonDecode(utf8.decode(kit.bytes(recording))) as Map;
    terminals.screens[terminal] = read['text'] as String;
  }

  /// Appends the transcript [recording] to the one at [path], byte for
  /// byte, as its agent wrote it; with [through], only its lines up to the
  /// first [through] holds for, as the agent had written them by then;
  /// with [later], each of its times, a whole JSON string in ISO 8601 UTC,
  /// that much later, as its agent writes it once the server typed what
  /// it answers, which the server knows by its time (S207).
  Future<void> transcript(
    String recording,
    String path, {
    bool Function(String line)? through,
    Duration? later,
  }) async {
    final bytes = kit.bytes(recording);
    if (through == null && later == null) {
      await File(path).writeAsBytes(bytes, mode: FileMode.append);
      return;
    }
    final lines = [
      for (final line in const LineSplitter().convert(utf8.decode(bytes)))
        later == null ? line : _later(line, later),
    ];
    if (through == null) {
      await File(path).writeAsString(
        [for (final line in lines) '$line\n'].join(),
        mode: FileMode.append,
      );
      return;
    }
    final last = lines.indexWhere(through);
    if (last < 0) {
      throw KitException('${kit.folder}/$recording holds no such line');
    }
    await File(path).writeAsString(
      [for (final line in lines.take(last + 1)) '$line\n'].join(),
      mode: FileMode.append,
    );
  }

  /// The first time the transcript [recording] names, a whole JSON string
  /// in ISO 8601 UTC, as [transcript] moves them; null for none.
  DateTime? firstAt(String recording) {
    for (final line in kit.lines(recording)) {
      if (_time.firstMatch(line) case final match?) {
        return DateTime.parse(match[1]!);
      }
    }
    return null;
  }

  /// The command line of a program that answers as the program
  /// [recording] holds the conversation of did, line for line; with
  /// [notes], one that first writes there where it runs, one run's notes
  /// whole, though others write there at once (play_process.dart).
  List<String> program(String recording, {String? notes}) => [
    Platform.resolvedExecutable,
    processProgram,
    kit.path(recording),
    ?notes,
  ];

  /// [program] of [recording] as the start of a command line the server
  /// adds its flags to, as it asks an agent's lists after its CLI (S230;
  /// ShortcutLists): those flags are kept, one a line, in [flagsTo], and the
  /// player plays only for the flags the recording was made with; with
  /// [runs], each run adds a line there.
  List<String> programTaking(
    String recording, {
    String flagsTo = '/dev/null',
    String runs = '/dev/null',
  }) => [
    '/bin/sh',
    '-c',
    'runs="\$1"; shift; printf "%s\\n" "\$@" > "\$0"; echo run >> "\$runs"; '
        'exec ${[for (final word in program(recording)) "'$word'"].join(' ')} '
        '--argv "\$@"',
    flagsTo,
    runs,
  ];

  /// [program] of [recording], played only in a process whose environment
  /// holds [variable] as [value]: any other ends at once, answering
  /// nothing, as a check run without what it was given can't tell.
  List<String> programUnder(
    String recording, {
    required String variable,
    required String value,
  }) => [
    '/bin/sh',
    '-c',
    '[ "\${$variable-}" = "\$0" ] && exec "\$@"; exit 1',
    value,
    ...program(recording),
  ];

  /// The texts the terminal [recording] was given as pastes, in order: what
  /// was typed into its agent.
  List<String> pasted(String recording) => [
    for (final line in kit.lines(recording))
      if (jsonDecode(line) case {'in': final String bytes})
        if (utf8.decode(base64.decode(bytes), allowMalformed: true)
            case final text when text.startsWith('\x1b[200~'))
          text.substring(6, text.indexOf('\x1b[201~')),
  ];

  /// The agent's CLI [name] in [folder], played from the terminal
  /// [recording] (play_terminal.dart): a script that runs the player's
  /// terminal with the arguments the agent is launched with.
  Future<String> terminalScript(
    String folder,
    String name,
    String recording,
  ) async {
    return writeExecutable(
      '$folder/$name',
      '#!/bin/sh\n'
          'exec \'${Platform.resolvedExecutable}\' '
          '\'$terminalProgram\' '
          '\'${kit.path(recording)}\' "\$@"\n',
    ).path;
  }

  /// [program] as a program of its own in [folder], named [name], for a
  /// server that runs its programs by their path: a script that runs it.
  Future<String> script(
    String folder,
    String name,
    String recording, {
    String? notes,
  }) async {
    return writeExecutable(
      '$folder/$name',
      '#!/bin/sh\n'
          'exec ${[for (final word in program(recording, notes: notes)) "'$word'"].join(' ')}\n',
    ).path;
  }

  /// The agent's CLI [name] on [core]'s login shells' PATH, played from
  /// the terminal [recording]: `$HOME/bin` first, as the owner's profile
  /// puts `~/.local/bin` (D12), then hc's own; [exports] exported.
  Future<void> onPath(
    ScratchCore core,
    String name,
    String recording, {
    Map<String, String> exports = const {},
  }) async {
    final bin = await Directory('${core.home}/bin').create();
    await terminalScript(bin.path, name, recording);
    await File('${core.home}/.profile').writeAsString(
      [
        'PATH="\$HOME/bin:${File(core.hcBinary).parent.path}:\$PATH"',
        for (final MapEntry(:key, :value) in exports.entries)
          'export $key=$value',
        '',
      ].join('\n'),
    );
  }

  /// The input the agent gave its hook for [event] in the terminal
  /// [recording], as recorded: the first.
  Map<String, Object?> hookInput(String recording, String event) => [
    for (final line in kit.lines(recording))
      if (jsonDecode(line) case {
        'hook': final String name,
        'stdin': final String stdin,
      } when name == event)
        (jsonDecode(stdin) as Map).cast<String, Object?>(),
  ].first;

  /// The environment the player's terminal in [home] was started in.
  static Map<String, String> environmentIn(String home) {
    final file = File('$home/environment');
    if (!file.existsSync()) return const {};
    return (jsonDecode(file.readAsStringSync()) as Map).cast();
  }

  /// The arguments the player's terminal in [home] was given.
  static List<String> argsIn(String home) {
    final file = File('$home/args');
    if (!file.existsSync()) return const [];
    return file.readAsStringSync().split('\x00')..removeLast();
  }

  /// What was typed into the player's terminal in [home], byte for byte,
  /// from its [from]-th read on.
  static String typedIn(String home, {int from = 0}) {
    final file = File('$home/typed');
    if (!file.existsSync()) return '';
    final reads = file.readAsLinesSync();
    return latin1.decode([
      for (final read in reads.skip(from))
        for (var i = 0; i + 1 < read.length; i += 2)
          int.parse(read.substring(i, i + 2), radix: 16),
    ]);
  }

  /// How many reads the player's terminal in [home] made so far.
  static int readsIn(String home) {
    final file = File('$home/typed');
    return file.existsSync() ? file.readAsLinesSync().length : 0;
  }
}

/// A time a transcript's line names, a whole JSON string in ISO 8601 UTC.
final _time = RegExp(r'"(\d{4}-\d\d-\d\dT\d\d:\d\d:\d\d(?:\.\d+)?Z)"');

/// [line] with each time it names ([_time]) [later], to the millisecond,
/// as a transcript writes it, and nothing else of it changed.
String _later(String line, Duration later) {
  final by = Duration(milliseconds: later.inMilliseconds);
  return line.replaceAllMapped(
    _time,
    (match) =>
        '"${DateTime.parse(match[1]!).add(by).toUtc().toIso8601String()}"',
  );
}
