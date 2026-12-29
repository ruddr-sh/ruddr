import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:hc_client/hc_client.dart' show HcFrame, HcFrameKind;
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/claude/claude_sessions.dart';
import 'package:ruddr_server/src/agents/outside_sessions.dart';

import '../../hc/support/fake_core.dart';

/// Terminals on a [FakeHcCore]: `terminal.run`, `send`, `interrupt`, `kill`,
/// `rm`, `get`, `label`, `read` and `keys` act on them and push the events a
/// core would; `wait` for a print is the test's to answer ([waits]).
final class FakeTerminals {
  FakeTerminals(this.core, {this.outside, DateTime Function()? now})
    : _now = now ?? DateTime.now {
    core
      ..onCall = _onCall
      ..onTyped = _onTyped;
  }

  final FakeHcCore core;

  /// The clock a terminal's creation is dated by, as hc tells it: the
  /// test's own when given, so its agents' lines and its terminals share
  /// one.
  final DateTime Function() _now;

  /// The homes the agents it runs keep their sessions in, as the server
  /// reads them. With them, an agent resuming a session loads it as the
  /// real ones show it (SPEC §8.5, In only once loaded): Claude's
  /// SessionStart hook labels its terminal with the session, and
  /// Antigravity's status line with its conversation; Codex and Grok run
  /// as this process, which holds the thread's writer lock or the
  /// session's lease open until its terminal ends (S388's probe), where
  /// their homes are given.
  /// Without them, a resume loads nothing. Set once known, as a started
  /// server's scratch home is.
  OutsideSessions? outside;

  /// When hc made each terminal it runs from now on, as hc tells it: its
  /// clock's now when null. A test whose agent's transcript is a probe's,
  /// dated before, sets it before them, so its process wrote them (S239).
  DateTime? createdAt;

  /// Whether the agent of the next resume loads its session, once: a
  /// failed resume's agent runs on without it, and holds nothing.
  bool nextLoads = true;

  final records = <String, Map<String, Object?>>{};

  /// The stream channel each `terminal.attach` answers with (S142): the
  /// frames its viewer gets are the core's `afterReply['terminal.attach']`.
  static const attachChannel = 7;

  /// The stream channel a sizing `terminal.attach` answers with (S228),
  /// beside a watching one's.
  static const sizingChannel = 8;

  /// The stream channels typists attach on (S661), each its own from here
  /// on, by the terminal each types into.
  final _typists = <int, String>{};
  var _nextTypist = 100;

  /// What a typist types, in order, as its terminal and `paste <words>`,
  /// the paste's marks aside, or `enter`: `t1 paste Fix it.`.
  final typed = <String>[];

  /// The words in each terminal's box, pasted and not entered, by terminal.
  final box = <String, String>{};

  /// The text each terminal's last send that only an idle one takes was
  /// asked to type, as hc refused it at work: what its typist pastes next.
  final _asked = <String, String>{};

  /// Whether it takes a typist's words, as hc does from 0.1.18 on.
  bool takesTypists = true;

  /// Runs as a typist attaches, before it types a word, with its terminal: a
  /// permission its agent asks for then.
  void Function(String terminal)? onTypist;

  /// Runs as a typist's paste is in its terminal's box, its Enter to come,
  /// with the terminal and the words: a permission its agent asks for then.
  void Function(String terminal, String words)? onPaste;

  /// The locks the Codex and Grok agents hold, by terminal.
  final _locks = <String, ({String path, RandomAccessFile file})>{};
  var _next = 1;

  /// The error kind `terminal.send` answers with, such as `blocked`.
  String? refuseSend;

  /// The error kind `terminal.run` answers with, such as `spawn_failed`.
  String? refuseRun;

  /// The process the next `terminal.run` gives its terminal, once; else
  /// the record's own.
  int? nextPid;

  /// What `server.status` answers, as hc tells its core's and holders'
  /// processes (S143); with none, it isn't a method this core knows.
  Map<String, Object?>? serverStatus;

  /// Runs after the created event and before `terminal.run` answers.
  void Function(String terminal)? onRun;

  /// Runs before `terminal.send` answers.
  void Function()? onSend;

  /// Runs before `terminal.send` answers, after [onSend], with what it
  /// typed; its answer waits for what this returns.
  FutureOr<void> Function(String terminal, String text)? answeringSend;

  /// Runs as `terminal.keys` presses its keys, before it answers, with
  /// them; its answer waits for what this returns.
  FutureOr<void> Function(String terminal, List<String> keys)? onKeys;

  /// Runs as `terminal.read` reads a screen, before it answers.
  void Function(String terminal)? onRead;

  /// Runs as `terminal.read` reads a screen, after [onRead]; its answer,
  /// the screen as it was as the read came, waits for what this returns.
  FutureOr<void> Function(String terminal)? answeringRead;

  /// What `terminal.interrupt` answers, as its outcome, once it completes:
  /// `stopped` at once without it.
  Future<String> Function(String terminal)? answeringInterrupt;

  /// Whether a terminal's program goes on past hc's end of it, as one that
  /// is slow to stop.
  var killsHang = false;

  /// What a terminal's program does as hc ends it, before hc tells its end,
  /// as an agent that writes what it was at.
  void Function(String terminal)? onKill;

  /// Runs after `terminal.interrupt` answers.
  void Function(String terminal)? onInterrupt;

  /// Runs after `terminal.label` set its labels, before it answers, with
  /// the labels it was asked to set.
  void Function(String terminal, Map<String, String> labels)? onLabel;

  /// What `terminal.read` answers, by terminal.
  final screens = <String, String>{};

  /// The terminals whose agent draws its screen again and again, as one at
  /// work does, by terminal: how many seconds its spinner counts, one more
  /// at each `terminal.read`, over what [screens] holds.
  final drawing = <String, int>{};

  /// hc's `terminal.wait`s for a terminal's next print (S393), each held
  /// until the test answers it.
  final waits = PrintWaits();

  /// The keys `terminal.keys` pressed, in order, as their terminal and
  /// names: `t1 enter`.
  final pressed = <String>[];

  /// The seq of the next event this fake pushes.
  int get seq => core.seq;

  /// Pushes an event for [terminal] at the next seq.
  void push(String terminal, String type, Object? data) {
    core.seq++;
    core.push(event(core.seq, type, terminal, data));
  }

  /// Pushes a status event saying [state] for [terminal], with its [kind]
  /// and [msg]. With [turn], a `turn` event first, as hc's counter moves
  /// when the status leaves `working`. hc dates a word that changed now,
  /// or at [since], as the moment it changed.
  void status(
    String terminal,
    String state, {
    String? kind,
    String? msg,
    int? turn,
    DateTime? since,
  }) {
    final record = records[terminal]!;
    if (turn != null) {
      record['turn'] = turn;
      push(terminal, 'turn', {'turn': turn, 'state': state});
    }
    final status = {'state': state, 'kind': ?kind, 'msg': ?msg};
    if (since != null || (record['status'] as Map?)?['state'] != state) {
      record['status_ms'] = (since ?? DateTime.now()).millisecondsSinceEpoch;
    }
    record['status'] = status;
    record['reported'] = true;
    push(terminal, 'status', {
      'status': status,
      'records': <String, Object?>{},
      'reported': true,
    });
  }

  /// Has hc's answers say [state] of [terminal], with its [kind], its event
  /// still to come: hc's mirror may hear of a change after an answer that came
  /// after it ([status] tells it).
  void statusUntold(String terminal, String state, {String? kind}) {
    records[terminal]!
      ..['status'] = {'state': state, 'kind': ?kind}
      ..['status_ms'] = DateTime.now().millisecondsSinceEpoch;
  }

  /// Pushes a status event for [terminal] whose program reported a record
  /// of its own by [id], [state] with its [kind], and no status, as Codex
  /// 0.179 does at each question it starts with, `startup/trust` its folder's
  /// (S604's probe, hc 0.1.18).
  void record(
    String terminal,
    String id,
    String state, {
    required String kind,
  }) {
    final records = {
      id: {'state': state, 'kind': kind},
    };
    this.records[terminal]!
      ..['records'] = records
      ..['reported'] = true;
    push(terminal, 'status', {
      'status': null,
      'records': records,
      'reported': true,
    });
  }

  /// Pushes a status event for [terminal] whose program took back every record
  /// of its own, and gave no status yet, as Codex does once a question it
  /// starts with is answered.
  void recordsGone(String terminal) {
    records[terminal]!['records'] = <String, Object?>{};
    push(terminal, 'status', {
      'status': null,
      'records': <String, Object?>{},
      'reported': true,
    });
  }

  /// Sets [labels] on [terminal] as `hc label` does, an empty value removing
  /// one, and pushes the `labels` event.
  void label(String terminal, Map<String, String> labels) {
    final record = records[terminal]!;
    final now = {...(record['labels'] as Map).cast<String, String>()};
    for (final MapEntry(:key, :value) in labels.entries) {
      if (value.isEmpty) {
        now.remove(key);
      } else {
        now[key] = value;
      }
    }
    record['labels'] = now;
    push(terminal, 'labels', {'labels': now});
  }

  /// Ends [terminal]'s program with [exitCode], as hc reports one that
  /// exited.
  void exit(String terminal, {int exitCode = 1}) {
    final finished = DateTime.now().millisecondsSinceEpoch;
    records[terminal]!
      ..['state'] = 'finished'
      ..['reason'] = 'exited'
      ..['exit_code'] = exitCode
      ..['finished_ms'] = finished;
    core.terminals = records.values.toList();
    _letGo(terminal);
    push(terminal, 'finished', {
      'exit_code': exitCode,
      'finished_ms': finished,
      'reason': 'exited',
      'signal': null,
    });
  }

  /// Ends [terminal]'s program for [reason] with no exit code, as hc
  /// reports one its holder lost (`holder_lost`), and pushes the
  /// `finished` event.
  void finish(String terminal, {required String reason}) {
    final finished = DateTime.now().millisecondsSinceEpoch;
    records[terminal]!
      ..['state'] = 'finished'
      ..['reason'] = reason
      ..['finished_ms'] = finished;
    core.terminals = records.values.toList();
    _letGo(terminal);
    push(terminal, 'finished', {
      'exit_code': null,
      'finished_ms': finished,
      'reason': reason,
      'signal': null,
    });
  }

  /// Takes [terminal] out of hc's list and pushes its `removed` event, as
  /// `terminal.rm` does.
  void remove(String terminal) {
    _letGo(terminal);
    records.remove(terminal);
    core.terminals = records.values.toList();
    push(terminal, 'removed', <String, Object?>{});
  }

  /// Keeps [terminal] finished for [reason] while no server listens, as a
  /// core started again keeps one nothing runs any more
  /// (`stopped_by_restart`): its record alone, with no event.
  void finishedAway(String terminal, {required String reason}) {
    records[terminal]!
      ..['state'] = 'finished'
      ..['reason'] = reason
      ..['status'] = null
      ..['finished_ms'] = DateTime.now().millisecondsSinceEpoch;
    core.terminals = records.values.toList();
    _letGo(terminal);
  }

  /// Ends every terminal that runs, as this PC's restart does, for a server
  /// that starts after it ([finishedAway]; S700).
  void restartedPc() {
    for (final MapEntry(key: terminal, value: record)
        in records.entries.toList()) {
      if (record['state'] == 'finished') continue;
      finishedAway(terminal, reason: 'stopped_by_restart');
    }
  }

  /// Ends [terminal] while the server listens, as a core started again
  /// does: [finishedAway], and hc's event of it.
  void stoppedByRestart(String terminal) {
    finishedAway(terminal, reason: 'stopped_by_restart');
    push(terminal, 'finished', {
      'exit_code': null,
      'finished_ms': records[terminal]!['finished_ms'],
      'reason': 'stopped_by_restart',
      'signal': null,
    });
  }

  /// The session [argv] resumes, with its agent's kind, or null.
  static ({AgentKind agent, String session})? _resumeIn(List<Object?> argv) {
    final args = argv.whereType<String>().toList();
    String? after(String word) => switch (args.indexOf(word)) {
      final at when at >= 0 && at + 1 < args.length => args[at + 1],
      _ => null,
    };
    final (agent, session) = args.contains('grok')
        ? (AgentKind.grok, after('--resume'))
        : args.contains('agy')
        ? (AgentKind.antigravity, after('--conversation'))
        : args.contains('codex')
        ? (AgentKind.codex, after('resume'))
        : (AgentKind.claude, after('--resume'));
    return session == null ? null : (agent: agent, session: session);
  }

  /// The lock [resumed]'s agent holds open while it has its session open,
  /// under its home in [outside], as each keeps it, by which the server
  /// tells it loaded it: Codex's writer lock and Grok's lease; null for
  /// Claude and Antigravity, which label their terminals instead, and for
  /// an agent whose home isn't given.
  static String? _lockOf(
    ({AgentKind agent, String session}) resumed,
    OutsideSessions outside,
  ) {
    final (:agent, :session) = resumed;
    final home = outside.homes[agent];
    return switch (agent) {
      _ when home == null => null,
      AgentKind.codex => '$home/thread-writer-locks/$session.lock',
      AgentKind.grok => '$home/agent-host/session-leases/$session.lock',
      _ => null,
    };
  }

  /// [terminal]'s agent loads the session it was started to resume, late,
  /// where [nextLoads] had it wait: as an agent does that asks something of
  /// its own before its session starts.
  void loadLate(String terminal) {
    final record = records[terminal]!;
    _load(
      terminal,
      _resumeIn(record['argv'] as List)!,
      record['cwd'] as String,
      outside!,
    );
  }

  /// [terminal]'s agent loads [resumed], run in [cwd], from [outside]'s
  /// homes, as [outside] tells.
  void _load(
    String terminal,
    ({AgentKind agent, String session}) resumed,
    String cwd,
    OutsideSessions outside,
  ) {
    final session = resumed.session;
    if (_lockOf(resumed, outside) case final path?) {
      final file = (File(path)..createSync(recursive: true)).openSync(
        mode: FileMode.append,
      );
      _locks[terminal] = (path: path, file: file);
      return;
    }
    if (resumed.agent == AgentKind.antigravity) {
      // As its status line labels it (hooks/antigravity/statusline.sh).
      label(terminal, {
        'ruddr.s.$session': jsonEncode({
          'session_id': session,
          'transcript_path':
              '${outside.homes[AgentKind.antigravity]}/brain/$session/'
              '.system_generated/logs/transcript_full.jsonl',
          'source': 'resume',
        }),
        'ruddr.started': session,
      });
      return;
    }
    if (resumed.agent != AgentKind.claude) return;
    // As the SessionStart hook labels it (hooks/on-session-start.sh).
    final transcript =
        '${outside.homes[AgentKind.claude]}/projects/'
        '${ClaudeSessions.projectOf(cwd)}/$session.jsonl';
    label(terminal, {
      'ruddr.s.$session': jsonEncode({
        'path': transcript,
        'source': 'resume',
        'at': DateTime.now().millisecondsSinceEpoch,
      }),
    });
  }

  /// [terminal]'s Codex or Grok lets its session go, as its process ends:
  /// its lock closed and removed.
  void _letGo(String terminal) {
    final lock = _locks.remove(terminal);
    if (lock == null) return;
    lock.file.closeSync();
    final file = File(lock.path);
    if (file.existsSync()) file.deleteSync();
  }

  /// hc's answer to words typed into [terminal] now, as it tells it once it
  /// watched for a turn to begin on them: the turn and the state they went
  /// in at, and whether its agent works or its turn moved on by the answer;
  /// null for one that never reported.
  Map<String, Object?> Function() _asSent(String terminal) {
    final record = records[terminal]!;
    String? state() => (record['status'] as Map?)?['state'] as String?;
    final (turn, status) = (record['turn'] as int, state());
    return () => {
      'turn': turn,
      'status': status,
      'started': record['reported'] == true
          ? state() == 'working' || (record['turn'] as int) > turn
          : null,
    };
  }

  /// Takes what a typist typed on [channel], as hc hands it to the program:
  /// words into its terminal's box, or the Enter that sends what's there,
  /// told as `terminal.send` tells what it typed. An Enter on an empty box
  /// is one pressed alone, told as `terminal.keys` tells it, among the
  /// core's calls too, so a test reads what the server pressed in one place.
  FutureOr<void> _onTyped(int channel, List<int> bytes) {
    final terminal = _typists[channel]!;
    if (bytes case [0x0d]) {
      typed.add('$terminal enter');
      final words = box.remove(terminal);
      if (words == null) {
        core.calls.add((
          'terminal.keys',
          {
            'terminal': terminal,
            'keys': const ['enter'],
          },
        ));
        pressed.add('$terminal enter');
        return onKeys?.call(terminal, const ['enter']);
      }
      onSend?.call();
      return answeringSend?.call(terminal, _asked.remove(terminal) ?? words);
    }
    final words = utf8
        .decode(bytes)
        .replaceAll('\x1b[200~', '')
        .replaceAll('\x1b[201~', '');
    typed.add('$terminal paste $words');
    box[terminal] = '${box[terminal] ?? ''}$words';
    onPaste?.call(terminal, words);
  }

  Object? _onCall(String method, Map<String, Object?> params) {
    final terminal = params['terminal'] as String?;
    switch (method) {
      case 'terminal.run':
        if (refuseRun != null) throw FakeHcError(refuseRun!, 'refused');
        final address = 't${_next++}';
        final resumed = _resumeIn(params['argv'] as List);
        final loads = outside != null && resumed != null && nextLoads;
        if (resumed != null) nextLoads = true;
        final record = {
          ...terminalRecord(
            address,
            labels: (params['labels'] as Map).cast<String, String>(),
          ),
          'name': params['name'],
          'argv': params['argv'],
          'cwd': params['cwd'],
          'created_ms': (createdAt ?? _now()).millisecondsSinceEpoch,
          'pid':
              ?(nextPid ??
              (loads && _lockOf(resumed, outside!) != null ? pid : null)),
        };
        nextPid = null;
        records[address] = record;
        core.terminals = records.values.toList();
        push(address, 'created', record);
        if (loads) _load(address, resumed, params['cwd'] as String, outside!);
        onRun?.call(address);
        return record;
      case 'terminal.send':
        if (refuseSend != null) {
          throw FakeHcError(refuseSend!, 'refused: $refuseSend');
        }
        if (params['if'] case final String wanted) {
          final state =
              (records[terminal]?['status'] as Map?)?['state'] as String?;
          if (state != wanted) {
            _asked[terminal!] = params['text'] as String;
            throw FakeHcError(
              state == 'blocked' ? 'blocked' : 'status_mismatch',
              '$terminal is $state, not $wanted',
            );
          }
        }
        onSend?.call();
        final sent = _asSent(terminal!);
        if (answeringSend?.call(terminal, params['text'] as String)
            case final Future<void> answering) {
          return answering.then((_) => sent());
        }
        return sent();
      case 'terminal.interrupt':
        if (answeringInterrupt?.call(terminal!) case final answering?) {
          return answering.then(
            (outcome) => {'key': 'esc', 'outcome': outcome},
          );
        }
        Future<void>.delayed(Duration.zero, () => onInterrupt?.call(terminal!));
        return {'key': 'esc', 'outcome': 'stopped'};
      case 'terminal.kill':
        // One gone already isn't hc's, as two ends of one terminal find.
        if (records[terminal] == null) {
          throw FakeHcError('not_found', 'no $terminal');
        }
        if (killsHang) return records[terminal];
        final record = records[terminal]!
          ..['state'] = 'finished'
          ..['reason'] = 'killed'
          ..['signal'] = 1;
        onKill?.call(terminal!);
        _letGo(terminal!);
        push(terminal, 'finished', {
          'exit_code': null,
          'finished_ms': DateTime.now().millisecondsSinceEpoch,
          'reason': 'killed',
          'signal': 1,
        });
        return record;
      case 'terminal.rm':
        remove(terminal!);
        return {'removed': terminal};
      case 'terminal.get':
        final record = records[terminal];
        if (record == null) throw FakeHcError('not_found', 'no $terminal');
        return record;
      case 'terminal.attach':
        final record = records[terminal];
        if (record == null) throw FakeHcError('not_found', 'no $terminal');
        if (record['state'] != 'live') {
          throw FakeHcError('finished', '$terminal has finished');
        }
        if (params['resumed'] == true) {
          if (!takesTypists) return {'channel': _nextTypist++};
          final channel = _nextTypist++;
          _typists[channel] = terminal!;
          onTypist?.call(terminal);
          return FakeHcReply(
            {
              'channel': channel,
              'terminal': record,
              'automatic_input': true,
            },
            after: [
              HcFrame(
                channel,
                HcFrameKind.data,
                utf8.encode('\x18\x1b[?2004h\x1b[?9001l'),
              ),
            ],
          );
        }
        return {
          'channel': params['observe'] == false ? sizingChannel : attachChannel,
          'terminal': record,
          'resize_notifications': true,
        };
      case 'terminal.label':
        if (!records.containsKey(terminal)) {
          throw FakeHcError('not_found', 'no $terminal');
        }
        final labels = (params['labels'] as Map).cast<String, String>();
        label(terminal!, labels);
        onLabel?.call(terminal, labels);
        return records[terminal];
      case 'terminal.read':
        if (!records.containsKey(terminal)) {
          throw FakeHcError('not_found', 'no $terminal');
        }
        onRead?.call(terminal!);
        final read = {
          'text': [
            if (drawing[terminal] case final seconds?)
              '✻ Wandering… (${drawing[terminal!] = seconds + 1}s)',
            screens[terminal] ?? '',
          ].join('\n'),
          'complete': true,
          'how': 'screen',
        };
        if (answeringRead?.call(terminal!) case final Future<void> answering) {
          return answering.then((_) => read);
        }
        return read;
      case 'terminal.keys':
        final record = records[terminal];
        if (record == null) throw FakeHcError('not_found', 'no $terminal');
        final keys = (params['keys'] as List).cast<String>();
        final answer = {
          'turn': record['turn'],
          'status': (record['status'] as Map?)?['state'],
        };
        // With none, hc waits for a person's keys to pause, and presses none.
        if (keys.isEmpty) return answer;
        pressed.add([terminal!, ...keys].join(' '));
        if (onKeys?.call(terminal, keys) case final Future<void> pressing) {
          return pressing.then((_) => answer);
        }
        return answer;
      case 'server.status' when serverStatus != null:
        return serverStatus;
      case 'terminal.wait':
        return waits._take(params);
    }
    throw FakeHcError('unknown_method', method);
  }
}

/// hc's side of `terminal.wait` for a terminal's next print (S393), as
/// hc_client's own tests of its output watch answer it: each wait held
/// until the test answers it, one terminal's apart from another's.
final class PrintWaits {
  final _waiting = <String, List<PrintWait>>{};
  final _arrivals = <String, Completer<void>>{};

  /// Every wait hc was asked for, in order, answered or not.
  final asked = <PrintWait>[];

  Future<Object?> _take(Map<String, Object?> params) {
    final wait = PrintWait._(params);
    asked.add(wait);
    (_waiting[wait.terminal] ??= []).add(wait);
    _arrivals.remove(wait.terminal)?.complete();
    return wait._reply.future;
  }

  /// The next wait asked for [terminal]'s print that no call of this took
  /// yet, within [within].
  Future<PrintWait> next(
    String terminal, {
    Duration within = const Duration(seconds: 5),
  }) async {
    while (_waiting[terminal]?.isNotEmpty != true) {
      await (_arrivals[terminal] ??= Completer<void>()).future.timeout(
        within,
        onTimeout: () => throw TimeoutException(
          'waited for a terminal.wait on $terminal',
          within,
        ),
      );
    }
    return _waiting[terminal]!.removeAt(0);
  }

  /// Has [terminal] print: hc answers each wait it holds for its print, all
  /// at once, but those a call of [next] took.
  void print(String terminal) {
    for (final wait in _waiting.remove(terminal) ?? const <PrintWait>[]) {
      wait.answer('output');
    }
  }

  /// The waits hc holds for [terminal]'s print now, but those a call of
  /// [next] took.
  List<PrintWait> holding(String terminal) => [...?_waiting[terminal]];

  /// The waits hc was asked for of [terminal]'s print, answered or not.
  List<PrintWait> of(String terminal) => [
    for (final wait in asked)
      if (wait.terminal == terminal) wait,
  ];
}

/// One `terminal.wait` for a terminal's next print, held until answered.
final class PrintWait {
  PrintWait._(this.params);

  final Map<String, Object?> params;
  final _reply = Completer<Object?>();

  /// When hc was asked it.
  final arrivedAt = DateTime.now();

  /// The terminal it waits on.
  String get terminal => params['terminal']! as String;

  /// How long hc is asked to hold it.
  Duration get heldFor => Duration(
    microseconds: ((params['timeout']! as num) * Duration.microsecondsPerSecond)
        .round(),
  );

  /// Answers it as hc does, ending for [reason]: `output` for a print,
  /// `timeout` for none in the time it was held, `exit` for its program's
  /// end.
  void answer(String reason) => _reply.complete({
    'children': <Object?>[],
    'ended': reason != 'timeout',
    'exit_code': null,
    'reason': reason,
    'signal': null,
    'status': null,
    'terminal': terminal,
    'turn': 0,
  });
}
