import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:hc_client/hc_client.dart';

import '../agents/agent_programs.dart';
import '../generated/protocol.dart';
import '../machine/disk_writes.dart';
import '../reads_aside.dart';
import '../serial.dart';
import '../server_clock.dart';
import 'lines_read.dart';
import 'session_starts.dart';
import 'transcript_mirror.dart';
import 'transcript_readings.dart' show readLinesOn;

/// The transcripts the server writes itself (S317; grok/p2 B), for each
/// agent whose program has a mirror (AgentProgram.mirror), as Grok's:
/// following hc, it labels each such agent's terminal with the session its
/// command line names (AgentProgram.sessionIn), as a SessionStart hook
/// would (`ruddr.s.<id>`, S268), its transcript a file of its own in
/// [folder]. While its terminal runs, it follows that session's
/// conversation (TranscriptMirror.follow), in its agent's home of
/// [homes], and writes each line that's new or changed to its transcript,
/// which the chats' transcripts read as any agent's. At each rest hc
/// reports, `done`, `idle` or `blocked`, it reads what the agent keeps
/// beside its conversation (TranscriptMirror.read) and appends what it
/// adds (MirrorRests.linesFor) to its transcript, and to the session's rest
/// lines, a file beside it, which a follow takes in where their times fall as
/// it reads the conversation whole. A rest's read waits for its follow to catch
/// up first (MirrorFollow.caughtUp), so its transcript holds each message that
/// went in by then, even one its follow, just started with the server, hadn't
/// read yet; and it goes before the line of a message sent after it, however
/// soon that comes (S880; [_endsBefore]), so a transcript holds each turn's end
/// before the next one's lines. A session's writes go one at a time, its rest
/// reads among them, in the order they came. What its transcript and its rest
/// lines tell is read on from where the rest before read to ([LinesRead];
/// S868): whole only once its follow began, or a file was written anew, and
/// then off the server's loop, by [readAside]. Each rest read is told [onRead],
/// as a live run records it (tool/live/session.dart).
final class TranscriptMirrors {
  TranscriptMirrors({
    required this.gateway,
    required this.folder,
    required this.homes,
    this.readAside = readOnLoop,
    this.onRead,
    DateTime Function()? now,
    void Function(String message)? log,
  }) : _now = now ?? serverNow,
       _log = log ?? ((_) {});

  final HcGateway gateway;

  /// The folder of the mirrors' files, the server's own.
  final String folder;

  /// Each agent's own folder, as the server found it.
  final Map<AgentKind, String> homes;

  /// What makes a long read off the server's loop (S808; `ReadsAside.run`);
  /// on it, without one.
  final ReadAside readAside;

  /// Told each rest of a session's as it was read, with what its agent
  /// kept then, before its lines are written.
  final void Function(String session, MirrorRest rest)? onRead;

  final DateTime Function() _now;
  final void Function(String message) _log;
  StreamSubscription<HcChange>? _changes;

  /// Whether it follows no session more, as the server stops (S930).
  var _closed = false;

  /// Each terminal's state as last seen, with what a block was on and the
  /// turn hc counted then, and when its agent started to work after its
  /// last rest, by its address.
  final _states = <String, ({String? state, String? kind, int turn})>{};
  final _started = <String, DateTime>{};

  /// The terminals whose session's label is being written, by address.
  final _labelling = <String>{};

  /// Each session's follow, by session, with the terminal it follows for and
  /// its mirror.
  final _follows =
      <
        String,
        ({
          String address,
          TranscriptMirror mirror,
          MirrorFollow follow,
          StreamSubscription<void> lines,
        })
      >{};

  /// Each followed session's next failed try for what its reader runs on,
  /// while its follow waits for that (S575; [MirrorWaits]), for a
  /// [caughtUp] to go on without it.
  final _failedTries = <String, Completer<void>>{};

  /// The sessions whose transcript is behind what their agent keeps, their
  /// follow waiting for what its reader runs on, or ended while it waited
  /// (S575; [MirrorWaits]): until a follow, or a [catchUp], brings it there.
  /// Nothing is written to it meanwhile, as the turns that ended meanwhile
  /// go in with their ends, each where its time falls ([_Behind]).
  final _behind = <String, _Behind>{};

  /// Each followed session's transcript as written; and the lines its follow
  /// gave that wait to be written.
  final _given = <String, _Written>{};
  final _pending = <String, List<_Given>>{};

  /// What each followed session's transcript and rest lines told so far, read
  /// on at each rest ([_toldOf]).
  final _told =
      <
        String,
        ({LinesRead<MirrorTold> transcript, LinesRead<MirrorRests> rests})
      >{};

  /// Each followed session's steps that wait for its terminal's next rest
  /// (S541; TranscriptMirror.endedBefore), each with what it stands for
  /// once its process ended first.
  final _toRest =
      <
        String,
        List<({Map<String, Object?> step, Map<String, Object?> ended})>
      >{};

  /// Each session's writes, its transcript's and its rest lines', and its
  /// rest reads, one at a time; and its rest reads in the order they came,
  /// each once its follow caught up.
  final _writes = KeyedSerial<String>('mirrors');
  final _restReads = KeyedSerial<String>('mirror rests');

  /// Each session's rests whose read is still to come, in the order hc told
  /// them ([_read]).
  final _toRead = <String, List<_Rested>>{};

  /// The sessions followed that ran before this server took them, as through a
  /// restart, each since when it's followed, until a message sent after that is
  /// written: the turns before may have ended, however many, with no server
  /// there to be told (S880).
  final _taken =
      <String, ({AgentProgram program, String home, DateTime since})>{};

  /// The states hc reports an agent at rest in.
  static const _rests = {'done', 'idle', 'blocked'};

  /// The sessions whose transcripts couldn't take what their follow gave
  /// ([_failsToWrite]), each with its program and its terminal's address.
  final _unwritten = <String, ({AgentProgram program, String address})>{};

  /// Whether no transcript can be written now, as your PC's disk takes no
  /// writes (S749): set by the server, never without it.
  bool Function() keepsNothing = () => false;

  /// Follows again each session whose transcript couldn't be written, now
  /// that it may be, as your PC's disk takes writes again (S749): a new
  /// follow gives the whole conversation, of which its transcript takes what
  /// it doesn't hold.
  void writeAgain() {
    final again = {..._unwritten};
    _unwritten.clear();
    for (final MapEntry(key: session, value: (:program, :address))
        in again.entries) {
      if (gateway.terminals[address]?.live ?? false) {
        _follow(program, session, address, ran: true);
      }
    }
  }

  /// [session]'s transcript didn't take what its follow gave, which gives
  /// each line once: it's followed no more until [writeAgain], or its
  /// terminal's next change, whichever's first.
  void _failsToWrite(String session, FileSystemException error) {
    DiskWrites.heard(error);
    _log('session $session: ${error.message}, ${error.path}');
    final follow = _follows[session];
    final terminal = gateway.terminals[follow?.address];
    final program = terminal == null ? null : programLabelled(terminal.labels);
    if (follow == null || program == null) return;
    _unwritten[session] = (program: program, address: follow.address);
    _unfollow(session);
  }

  /// The file [session]'s mirror writes, its transcript.
  String fileOf(String session) => '$folder/$session.jsonl';

  /// The file of [session]'s rest lines (MirrorRests.linesFor), which
  /// its follow takes into its transcript.
  String restLinesOf(String session) => '$folder/$session.rests.jsonl';

  /// The file that keeps the version of its mirror's lines
  /// (TranscriptMirror.linesVersion) [catchUp] brought [session]'s
  /// transcript to.
  String versionOf(String session) => '$folder/$session.version';

  /// The version each session's transcript was brought to this run, by
  /// session ([catchUp]).
  final _caughtUp = <String, int>{};

  /// Brings [session]'s transcript, one of [kind]'s, to the lines its
  /// mirror gives now, before its row is read (S348): a session no terminal
  /// follows, whose transcript holds an older version of its mirror's
  /// lines (TranscriptMirror.linesVersion), is read once from what its
  /// agent keeps, each line new or changed since written as a follow
  /// writes it, so a change of what its mirror gives reaches a chat that
  /// stopped before it, as the window a stopped Grok chat's session ran
  /// with. So is one whose follow ended before what its reader runs on came
  /// (S575), the rests that came meanwhile with it. Nothing for a session
  /// followed now, which its follow brings there, but that one that waits
  /// has what it waits for tried for at once; nor for one at that version
  /// already, one with no transcript here, or an agent with no mirror. A
  /// read that fails is logged, and tried again at the next.
  Future<void> catchUp(AgentKind kind, String session) =>
      _catchUp(kind, session);

  /// Brings [session]'s transcript, one of [kind]'s, to what its agent keeps
  /// of it now, as a launch is about to bring it in (S737), or back from a
  /// terminal of yours that took it up: as [catchUp] does, but written from
  /// the first line where there's none yet. Returns
  /// where it ends then, before its agent adds a line; null for a session
  /// nothing could be written of, as while what its reader runs on is yet to
  /// come.
  Future<({String path, int offset})?> comingIn(
    AgentKind kind,
    String session,
  ) async {
    await _catchUp(kind, session, begins: true);
    final file = File(fileOf(session));
    try {
      return (path: file.path, offset: await file.length());
    } on FileSystemException {
      return null;
    }
  }

  /// [catchUp], and with [begins] of a session with no transcript here too,
  /// or one that went on elsewhere since.
  Future<void> _catchUp(
    AgentKind kind,
    String session, {
    bool begins = false,
  }) async {
    final program = programOf(kind);
    final mirror = program?.mirror;
    final home = homes[kind];
    if (program == null || mirror == null || home == null) return;
    final version = mirror.linesVersion;
    bool done() =>
        _follows.containsKey(session) ||
        (!begins && _caughtUp[session] == version);
    if (_follows[session] case (
      :final follow,
      address: _,
      mirror: _,
      lines: _,
    ) when _behind.containsKey(session)) {
      unawaited(follow.caughtUp());
    }
    if (done()) return;
    await _writes.run(session, () async {
      if (done()) return;
      final transcript = File(fileOf(session));
      final marker = File(versionOf(session));
      try {
        if (!begins && !await transcript.exists()) return;
        final held = await marker.exists()
            ? int.tryParse((await marker.readAsString()).trim())
            : null;
        if (!begins && held != null && held >= version) {
          _caughtUp[session] = version;
          return;
        }
        Future<List<Map<String, Object?>>> read() async =>
            await mirror.readOnce(
              home,
              session,
              restLines: restLinesOf(session),
            ) ??
            const [];
        var lines = await read();
        // The end of its last turn too, which a rest hc reports tells else:
        // it rested where it ran, and hc wasn't there to say so (S737). None
        // of one that took no message but those its transcript holds.
        if (begins) {
          final told = await _toldOf(session, mirror).transcript.now();
          final taken = [
            for (final line in lines) ?mirror.sentAt(jsonEncode(line)),
          ];
          if (told.sent.isNotEmpty && taken.length <= told.sent.length) return;
          await _readRest(
            program,
            home,
            session,
            MirrorRest(state: 'idle', at: _now().toUtc(), files: const {}),
            unwritten: lines,
          );
          lines = await read();
        }
        // A follow that started meanwhile gives them as they are now.
        if (_follows.containsKey(session)) return;
        // Read again once the rests that waited are read, their lines among
        // the messages now, before any of it is written.
        final behind = _behind[session];
        while (behind != null && behind.rests.isNotEmpty) {
          await _readBehind(session, behind, lines);
          lines = await read();
          if (_follows.containsKey(session)) return;
        }
        _behind.remove(session)?.caughtUp.complete();
        // Read while no process of the session's runs: what changed
        // changed with none running (S541).
        await _write(session, [
          for (final line in lines) (line: line, by: null, between: true),
        ], mirror);
        await marker.writeAsString('$version', flush: true);
        _caughtUp[session] = version;
      } on MirrorException catch (error) {
        _log('${program.name}\'s session $session: $error');
      } on FileSystemException catch (error) {
        DiskWrites.heard(error);
        _log('session $session: ${error.message}, ${error.path}');
      } on ReadsOver {
        // The server stops: the next one brings it there.
      } finally {
        _letGo(session);
      }
    });
  }

  /// Follows hc. Call it before the gateway starts, so the first snapshot
  /// counts.
  void start() {
    _changes = gateway.changes.listen(_onChange);
  }

  /// Stops following hc and each session, once the reads and writes under
  /// way ended.
  Future<void> close() async {
    _closed = true;
    await _changes?.cancel();
    final follows = [..._follows.values];
    _follows.clear();
    await Future.wait([for (final follow in follows) follow.lines.cancel()]);
    for (final tried in _failedTries.values) {
      tried.complete();
    }
    _failedTries.clear();
    await settled;
  }

  /// Resolves once every read and write given so far ended.
  Future<void> get settled async {
    await _restReads.idle;
    await _writes.idle;
  }

  /// Resolves once the transcript of the session hc terminal [address]
  /// runs holds what its agent keeps of it now (S541): once a read of its
  /// store that started after this asked has given what it read, and its
  /// lines are written, the steps they tell too; at once for a terminal
  /// whose session this follows none of, or once its reader ended, or a try
  /// for what that reader runs on failed ([MirrorWaits]), as a resume never
  /// waits on npm.
  Future<void> caughtUp(String address) async {
    final terminal = gateway.terminals[address];
    if (terminal == null) return;
    final program = programLabelled(terminal.labels);
    if (program == null || program.mirror == null) return;
    final session = program.sessionIn(terminal.argv);
    final follow = session == null ? null : _follows[session.id]?.follow;
    if (session == null || follow == null) return;
    await Future.any([
      follow.caughtUp().then((_) => _behind[session.id]?.caughtUp.future),
      (_failedTries[session.id] ??= Completer()).future,
    ]);
    await _writes.run(session.id, () async {});
  }

  /// Reads the session of hc terminal [address] at once, as a rest at its
  /// state now, for an agent of a mirror that hc tells no rest of, as a
  /// pick typed at its rest (S317's probe); nothing for another.
  void readNow(String address) {
    final terminal = gateway.terminals[address];
    if (terminal == null) return;
    final program = programLabelled(terminal.labels);
    if (program == null || program.mirror == null) return;
    final session = program.sessionIn(terminal.argv);
    final state = terminal.status?.state;
    if (session == null || !_rests.contains(state)) return;
    _read(
      program,
      session.id,
      MirrorRest(
        state: state!,
        kind: _blockedOn(terminal),
        at: _now().toUtc(),
        started: _started[address],
        files: const {},
      ),
    );
  }

  void _onChange(HcChange change) {
    switch (change) {
      case HcResync(:final terminals):
        for (final MapEntry(key: session, value: follow)
            in _follows.entries.toList()) {
          if (terminals[follow.address]?.live != true) _unfollow(session);
        }
        for (final terminal in terminals.values) {
          _take(terminal, snapshot: true);
        }
      case HcAdded(:final terminal) || HcChanged(:final terminal):
        _take(terminal);
      case HcRemoved(:final terminal):
        _states.remove(terminal.address);
        _started.remove(terminal.address);
        for (final MapEntry(key: session, value: follow)
            in _follows.entries.toList()) {
          if (follow.address == terminal.address) _unfollow(session);
        }
    }
  }

  /// Takes [terminal] as hc tells it now: in a [snapshot], the one hc
  /// gives once it's back, a rest the turn it counts moved past too.
  void _take(HcTerminal terminal, {bool snapshot = false}) {
    final program = programLabelled(terminal.labels);
    if (program == null || program.mirror == null) return;
    final session = program.sessionIn(terminal.argv);
    if (session == null) return;
    // Whether it held its session's label as it came: a server that took
    // it before labelled it, so its process ran then (S554).
    final ran = terminal.labels.containsKey('$sessionPrefix${session.id}');
    _label(terminal, session);
    final address = terminal.address;
    if (terminal.live) {
      if (!_unwritten.containsKey(session.id) || !keepsNothing()) {
        _follow(program, session.id, address, ran: ran);
      }
    } else if (_follows[session.id]?.address == address) {
      _unfollow(session.id);
    }
    // A rest is new once its state changed, or what its block is on, as
    // each change of hc's tells: a block on a permission, then on its
    // sign-in, is two; a snapshot after hc came back can show the same
    // state a turn later, its work between unseen. The turn's own change,
    // which follows its status's, is none.
    final state = terminal.status?.state;
    final kind = _blockedOn(terminal);
    final before = _states[address];
    _states[address] = (state: state, kind: kind, turn: terminal.turn);
    if (state == before?.state &&
        kind == before?.kind &&
        (!snapshot || before == null || terminal.turn == before.turn)) {
      return;
    }
    final now = _now().toUtc();
    if (state == 'working') {
      _started[address] = now;
      return;
    }
    if (!_rests.contains(state)) return;
    final started = _started[address];
    if (state != 'blocked') _started.remove(address);
    _read(
      program,
      session.id,
      MirrorRest(
        state: state!,
        kind: kind,
        at: now,
        started: started,
        files: const {},
      ),
    );
  }

  /// What [terminal] is blocked on, as hc says it; null when it isn't.
  static String? _blockedOn(HcTerminal terminal) =>
      terminal.status?.state == 'blocked' ? terminal.status?.kind : null;

  /// Labels [terminal] with [session], unless it holds its label: its
  /// transcript the mirror's file, made empty where there is none yet.
  void _label(HcTerminal terminal, ({String id, bool resumed}) session) {
    final key = '$sessionPrefix${session.id}';
    if (terminal.labels.containsKey(key) ||
        _labelling.contains(terminal.address)) {
      return;
    }
    _labelling.add(terminal.address);
    unawaited(() async {
      try {
        final file = File(fileOf(session.id));
        if (!file.existsSync()) {
          await file.create(recursive: true);
        }
        await gateway.label(terminal.address, {
          key: jsonEncode({
            'session_id': session.id,
            'transcript_path': file.path,
            'source': session.resumed ? 'resume' : 'startup',
          }),
          startedLabel: session.id,
        });
      } on Object catch (error) {
        _log(
          '${terminal.address}: its session ${session.id} waits for its '
          'next change: $error',
        );
      } finally {
        _labelling.remove(terminal.address);
      }
    }());
  }

  /// Follows [session] for hc terminal [address], unless it's followed:
  /// each line its follow gives that its transcript doesn't hold as it is
  /// now goes after what it holds. A follow that fails, or ends, is
  /// followed again at its terminal's next change; one that waits for what
  /// its reader runs on goes on ([MirrorWaits]), each said in the log.
  ///
  /// The first line it gives of each id is its first read's (S541, S554):
  /// a follow gives each line of the conversation as it found it, then only
  /// what's new or changed since, by its id (TranscriptMirror.follow). For
  /// a terminal that held no label of its session as it came, as one a
  /// resume starts, that line holds the conversation as it was left while
  /// no process its terminal runs changed it, however late it comes; one it
  /// gives again is a change it saw as it followed, however early. One
  /// that [ran] before, labelled by a server that took it, as through a
  /// restart, ran as the conversation changed: each of its lines is a
  /// change its process made.
  void _follow(
    AgentProgram program,
    String session,
    String address, {
    required bool ran,
  }) {
    if (_closed || _follows.containsKey(session)) return;
    _unwritten.remove(session);
    final home = homes[program.kind];
    if (home == null) {
      _log('${program.name}\'s session $session: no home to follow it in');
      return;
    }
    final mirror = program.mirror!;
    final follow = mirror.follow(
      home,
      session,
      restLines: restLinesOf(session),
    );
    late final StreamSubscription<void> lines;
    final seen = <String>{};
    lines = follow.lines.listen(
      (line) => _give(
        session,
        line,
        mirror,
        follow,
        between: switch (line['id']) {
          final String id => !ran && seen.add(id),
          _ => false,
        },
      ),
      onError: (Object error) {
        _log('${program.name}\'s session $session: $error');
        if (error case MirrorWaits(:final failed)) {
          if (_fallsBehind(session) &&
              identical(_follows[session]?.follow, follow)) {
            _catchesUp(program, session, follow, ran: ran);
          }
          if (failed) _failedTries.remove(session)?.complete();
          return;
        }
        if (identical(_follows[session]?.lines, lines)) {
          _unfollow(session);
        }
      },
      onDone: () {
        if (identical(_follows[session]?.lines, lines)) {
          _follows.remove(session);
          _forget(session);
        }
      },
    );
    _follows[session] = (
      address: address,
      mirror: mirror,
      follow: follow,
      lines: lines,
    );
    if (ran) {
      _taken[session] = (program: program, home: home, since: _now().toUtc());
    }
    if (_behind.containsKey(session)) {
      _catchesUp(program, session, follow, ran: ran);
    }
  }

  /// Marks [session]'s transcript behind (S575): on the disk too, where the
  /// version a [catchUp] brought it to goes, so a server that stops before
  /// it's caught up has the next one read it. Returns whether it wasn't
  /// marked yet.
  bool _fallsBehind(String session) {
    if (_behind.containsKey(session)) return false;
    _behind[session] = _Behind();
    unawaited(
      _writes.run(session, () async {
        // After a catch-up under way, which may have marked it whole.
        _caughtUp.remove(session);
        try {
          final marker = File(versionOf(session));
          if (await marker.exists()) await marker.delete();
        } on FileSystemException catch (error) {
          DiskWrites.heard(error);
          _log('session $session: ${error.message}, ${error.path}');
        }
      }),
    );
    return true;
  }

  /// Brings [session]'s transcript, one behind, to what its agent keeps once
  /// [follow], its follow, gave that ([_settle]), among its rest reads. A
  /// follow that ended first leaves it behind.
  void _catchesUp(
    AgentProgram program,
    String session,
    MirrorFollow follow, {
    required bool ran,
  }) {
    final read = _behind[session]!.read;
    unawaited(
      follow.caughtUp().then(
        (_) => _restReads.run(
          session,
          () => _writes.run(
            session,
            () => _settle(program, session, follow, read: read, ran: ran),
          ),
        ),
      ),
    );
  }

  /// Writes what [follow] gave of [session], whose transcript is behind, once
  /// the rests that came meanwhile are read, within its writes. A follow
  /// gives each line once: one that started with fewer of those rests [read]
  /// gave their lines after all the messages, or not yet, so the session is
  /// followed anew, which gives each turn's end where its time falls.
  Future<void> _settle(
    AgentProgram program,
    String session,
    MirrorFollow follow, {
    required int read,
    required bool ran,
  }) async {
    bool follows() => identical(_follows[session]?.follow, follow);
    final behind = _behind[session];
    if (behind == null || !follows()) return;
    await _readBehind(session, behind, [
      for (final (:line, by: _, between: _) in behind.lines) line,
    ]);
    if (!follows()) return;
    if (behind.read != read) {
      final (:address, mirror: _, follow: _, :lines) = _follows.remove(
        session,
      )!;
      unawaited(lines.cancel());
      behind.lines.clear();
      _follow(program, session, address, ran: ran);
      return;
    }
    _behind.remove(session);
    try {
      await _write(session, behind.lines, program.mirror!);
    } on FileSystemException catch (error) {
      _failsToWrite(session, error);
    } on ReadsOver {
      // The server stops: the next one's follow gives them.
    }
    // Its process reached the rests read before these lines were written.
    if (behind.read > 0) await _writeRested(session, program.mirror!);
    behind.caughtUp.complete();
  }

  /// Reads the rests that came while [session]'s transcript was [behind], in
  /// order, within its writes: of what the transcript holds and [lines],
  /// what its agent keeps, not written yet.
  Future<void> _readBehind(
    String session,
    _Behind behind,
    List<Map<String, Object?>> lines,
  ) async {
    while (behind.rests.isNotEmpty) {
      final (:program, :home, :rest) = behind.rests.removeAt(0);
      await _readRest(program, home, session, rest, unwritten: lines);
      behind.read++;
    }
  }

  void _unfollow(String session) {
    final follow = _follows.remove(session);
    if (follow != null) unawaited(follow.lines.cancel());
    // The steps that waited for a rest its process never reached stand
    // for what they are once it ended first (S541).
    if (_toRest.remove(session) case final waiting? when follow != null) {
      unawaited(
        _writes.run(
          session,
          () => _writeSteps(session, follow.mirror, [
            for (final it in waiting) it.ended,
          ]),
        ),
      );
    }
    _forget(session);
  }

  /// Lets go of [session]'s transcript as written, and of what its files told,
  /// once the writes given before ended ([_letGo]).
  void _forget(String session) {
    _failedTries.remove(session)?.complete();
    // Given again by what brings it there.
    _behind[session]?.lines.clear();
    unawaited(_writes.run(session, () async => _letGo(session)));
  }

  /// Lets go of [session]'s transcript as written, and of what its files told,
  /// unless it's followed: a follow reads them again from its files.
  void _letGo(String session) {
    if (_follows.containsKey(session)) return;
    _given.remove(session);
    _told.remove(session);
    _taken.remove(session);
  }

  /// What [session]'s transcript, and its rest lines, told so far, as its
  /// [mirror] reads them: read on within its writes.
  ({LinesRead<MirrorTold> transcript, LinesRead<MirrorRests> rests}) _toldOf(
    String session,
    TranscriptMirror mirror,
  ) => _told[session] ??= (
    transcript: LinesRead(
      fileOf(session),
      fresh: () => MirrorTold(mirror),
      aside: _aside,
    ),
    rests: LinesRead(
      restLinesOf(session),
      fresh: mirror.rests,
      aside: _aside,
    ),
  );

  /// What [read] gives, made by [readAside]: what makes it ending midway is a
  /// file that couldn't be read, so its session is followed anew.
  ///
  /// Throws [FileSystemException] then, and [ReadsOver] as the server stops.
  Future<R> _aside<R>(FutureOr<R> Function() read) async {
    try {
      return await readAside(read);
    } on ReadsOver {
      rethrow;
    } on StateError catch (error) {
      throw FileSystemException(error.message, folder);
    }
  }

  /// Takes [line] of [session]'s follow [by], written with those that
  /// came with it, once the writes before them ended: marked its first
  /// read's [between] (S541, S554; [_follow]). One of a transcript behind
  /// waits until it's caught up ([_settle]).
  void _give(
    String session,
    Map<String, Object?> line,
    TranscriptMirror mirror,
    MirrorFollow by, {
    required bool between,
  }) {
    final given = (line: line, by: by, between: between);
    if (_behind[session] case final behind?) {
      behind.lines.add(given);
      return;
    }
    final pending = _pending[session];
    if (pending != null) {
      pending.add(given);
      return;
    }
    _pending[session] = [given];
    unawaited(_writes.run(session, () => _writeGiven(session, mirror)));
  }

  Future<void> _writeGiven(String session, TranscriptMirror mirror) async {
    try {
      await _write(session, _pending.remove(session) ?? const [], mirror);
    } on FileSystemException catch (error) {
      _failsToWrite(session, error);
    } on ReadsOver {
      // The server stops: the next one's follow gives them.
    }
  }

  /// Writes each of [lines] its transcript doesn't hold as it is now after
  /// what it holds, by its id, within [session]'s writes. A line keeps the
  /// type it was first written with (S429): every reader takes each line
  /// of an id, so one given again under another, as a message Grok wrote
  /// itself that its reader gave as yours before S429, would read twice,
  /// and stays as written. One given again changed goes after the steps
  /// its change tells, as its [mirror] reads them (S531;
  /// TranscriptMirror.stepsOver), each written once, by its id; but a step
  /// its agent's end makes as well as you (S541;
  /// TranscriptMirror.endedBefore), which waits for its terminal's next
  /// rest ([_readRest]), and is what it stands for once its process ended
  /// first: at once where the change came while no process of the
  /// session's follow ran, its first read's or a catch-up's, or the follow
  /// that gave it is the session's no more. A message goes after the end of the
  /// turn before it ([_endsBefore]; S880).
  ///
  /// Throws [FileSystemException] when its transcript can't be read or
  /// written, and [ReadsOver] as the server stops.
  Future<void> _write(
    String session,
    List<_Given> lines,
    TranscriptMirror mirror,
  ) async {
    var given = await _givenOf(session, mirror);
    final out = StringBuffer();
    for (final (line: read, :by, :between) in lines) {
      final id = read['id'];
      if (id is! String) continue;
      final held = given.lines[id];
      final line = mirror.placed(read, held: held, sent: given.sent);
      final text = _textOver(held, line);
      if (text == null) continue;
      if (held == null &&
          (_toRead.containsKey(session) || _taken.containsKey(session))) {
        if (mirror.sentAt(text) case final sent?) {
          await _append(session, out);
          out.clear();
          await _endsBefore(session, text, sent);
          given = await _givenOf(session, mirror);
        }
      }
      if (held != null) {
        for (final step in mirror.stepsOver(held, line, _now().toUtc())) {
          final ended = mirror.endedBefore(step);
          final current = _follows[session]?.follow;
          if (ended != null &&
              !between &&
              by != null &&
              identical(by, current)) {
            (_toRest[session] ??= []).add((step: step, ended: ended));
            continue;
          }
          _put(given, out, ended ?? step);
        }
      }
      given.hold(id, text);
      out.writeln(text);
    }
    await _append(session, out);
  }

  /// [line] as it's written after [held], the line of its id its transcript
  /// holds; null for one that adds nothing, or that changes its type, which
  /// stays as it was written (S429).
  static String? _textOver(String? held, Map<String, Object?> line) {
    final text = jsonEncode(line);
    if (held == text) return null;
    if (held != null && _typeOf(held) != line['type']) return null;
    return text;
  }

  /// [session]'s transcript as written, as its [mirror] reads it: read from
  /// its file the first time, off the server's loop ([readAside]).
  Future<_Written> _givenOf(String session, TranscriptMirror mirror) async =>
      _given[session] ??= await _writtenAside(_aside, fileOf(session), mirror);

  /// [_Written.read], made by [aside]: a function of its own, so that nothing
  /// but what it reads with goes there.
  static Future<_Written> _writtenAside(
    ReadAside aside,
    String path,
    TranscriptMirror mirror,
  ) => aside(() => _Written.read(path, mirror));

  /// Puts [step] into [out] to be written, and into [given], unless a line
  /// of its id is there already: each is written once.
  static void _put(
    _Written given,
    StringBuffer out,
    Map<String, Object?> step,
  ) {
    final stepId = step['id'];
    if (stepId is! String || given.lines.containsKey(stepId)) return;
    final stepText = jsonEncode(step);
    given.hold(stepId, stepText);
    out.writeln(stepText);
  }

  /// Appends [out] to [session]'s transcript; nothing for none.
  Future<void> _append(String session, StringBuffer out) async {
    if (out.isEmpty) return;
    final file = File(fileOf(session));
    await file.create(recursive: true);
    // A write a full disk cut short left part of a line: the next starts
    // its own, and no reader takes that part for one.
    final cut = await _endsInALine(file) ? '' : '\n';
    await file.writeAsString('$cut$out', mode: FileMode.append, flush: true);
  }

  static Future<bool> _endsInALine(File file) async {
    final open = await file.open();
    try {
      final length = await open.length();
      if (length == 0) return true;
      await open.setPosition(length - 1);
      return await open.readByte() == 0x0a;
    } finally {
      await open.close();
    }
  }

  /// Writes [steps] into [session]'s transcript, within its writes, each
  /// once (S541).
  Future<void> _writeSteps(
    String session,
    TranscriptMirror mirror,
    List<Map<String, Object?>> steps,
  ) async {
    try {
      final given = await _givenOf(session, mirror);
      final out = StringBuffer();
      for (final step in steps) {
        _put(given, out, step);
      }
      await _append(session, out);
    } on FileSystemException catch (error) {
      DiskWrites.heard(error);
      _log('session $session: ${error.message}, ${error.path}');
    } on ReadsOver {
      // The server stops.
    } finally {
      _letGo(session);
    }
  }

  /// Reads [session] for [rest], once its follow caught up with what its
  /// agent wrote by now, and the writes and reads before it ended; once its
  /// transcript is behind no more, for one whose follow ended before what
  /// its reader runs on came.
  void _read(AgentProgram program, String session, MirrorRest rest) {
    final home = homes[program.kind];
    if (home == null) {
      _log('${program.name}\'s session $session: no home to read it in');
      return;
    }
    // Asked now, so the read it waits for starts after the rest; the lines
    // that read gives are on their way to its transcript once it resolves.
    final caughtUp = _follows[session]?.follow.caughtUp() ?? Future.value();
    final rested = (program: program, home: home, rest: rest);
    (_toRead[session] ??= []).add(rested);
    unawaited(
      _restReads.run(session, () async {
        await caughtUp;
        if (_behind[session] case final behind?) {
          if (_takes(session, rested)) behind.rests.add(rested);
          return;
        }
        await _writes.run(session, () async {
          if (_takes(session, rested)) {
            await _readRest(program, home, session, rest);
          }
          _letGo(session);
        });
      }),
    );
  }

  /// Takes [rested] from [session]'s rests still to be read ([_toRead]):
  /// whether it was among them.
  bool _takes(String session, _Rested rested) {
    final left = _toRead[session];
    final among = left?.remove(rested) ?? false;
    if (left?.isEmpty ?? false) _toRead.remove(session);
    return among;
  }

  /// Writes the end of the turn before [message], the line of one that went in
  /// at [sent], into [session]'s transcript, within its writes, before that line
  /// (S880): each rest hc told by then whose read is still to come; and, of a
  /// session this server took as it ran, the end its agent tells of
  /// (TranscriptMirror.endBefore), which none was there to be told, before each
  /// message until the first one sent since. Without it, the message reads as
  /// one the turn before took while it worked, and its answer as that turn's.
  Future<void> _endsBefore(
    String session,
    String message,
    DateTime sent,
  ) async {
    for (final rested in [...?_toRead[session]]) {
      // An agent dates its messages by the millisecond.
      final at = rested.rest.at.millisecondsSinceEpoch;
      if (at > sent.millisecondsSinceEpoch) break;
      _takes(session, rested);
      await _readRest(rested.program, rested.home, session, rested.rest);
    }
    if (_taken[session] case (:final program, :final home, :final since)) {
      if (sent.isAfter(since)) _taken.remove(session);
      final mirror = program.mirror!;
      final told = await _toldOf(session, mirror).transcript.now();
      final files = await mirror.read(home, session);
      final ended = mirror.endBefore(message, files, sent: told.sent);
      if (ended == null) return;
      final rest = MirrorRest(state: 'idle', at: ended, files: const {});
      await _readRest(program, home, session, rest);
    }
  }

  /// Writes the steps of [session]'s that waited for a rest as they came
  /// (S541): their process reached it, as an end takes those of its own
  /// ([_unfollow]).
  Future<void> _writeRested(String session, TranscriptMirror mirror) async {
    if (_toRest.remove(session) case final waiting?) {
      await _writeSteps(session, mirror, [
        for (final (:step, ended: _) in waiting) step,
      ]);
    }
  }

  /// Reads what [program]'s agent keeps of [session] under [home] for
  /// [rest], and appends the lines it adds to its rest lines, and to its
  /// transcript; for one behind, by its transcript and the lines still
  /// [unwritten] of it, to its rest lines alone, which the read that writes
  /// those takes in among them.
  Future<void> _readRest(
    AgentProgram program,
    String home,
    String session,
    MirrorRest rest, {
    List<Map<String, Object?>>? unwritten,
  }) async {
    final mirror = program.mirror!;
    await _writeRested(session, mirror);
    try {
      final files = await mirror.read(home, session);
      final (:transcript, :rests) = _toldOf(session, mirror);
      final told = await transcript.now();
      // What the lines still unwritten tell, each as it would be written.
      final next = MirrorTold(mirror);
      if (unwritten != null && unwritten.isNotEmpty) {
        final given = await _givenOf(session, mirror);
        final over = <String, String>{};
        for (final line in unwritten) {
          if (line['id'] case final String id) {
            if (_textOver(over[id] ?? given.lines[id], line) case final text?) {
              next.take(over[id] = text);
            }
          }
        }
      }
      final read = MirrorRest(
        state: rest.state,
        kind: rest.kind,
        at: rest.at,
        started: rest.started,
        sent: [...told.sent, ...next.sent],
        runsOn: next.runsOn ?? told.runsOn,
        files: files,
      );
      onRead?.call(session, read);
      final lines = (await rests.now()).linesFor(session, read);
      if (lines.isEmpty) return;
      final file = File(restLinesOf(session));
      await file.create(recursive: true);
      await file.writeAsString(
        lines.map((line) => '$line\n').join(),
        mode: FileMode.append,
        flush: true,
      );
      if (unwritten == null) await _writeTold(session, lines, mirror);
    } on FileSystemException catch (error) {
      DiskWrites.heard(error);
      _log(
        '${program.name}\'s session $session: ${error.message}, '
        '${error.path}',
      );
    } on ReadsOver {
      // The server stops: the next one reads the rest it finds.
    }
  }

  /// Writes [lines], rest lines of [session]'s just written to their file, into
  /// its transcript, within its writes. Its follow gives them again, as their
  /// file grew, and they add nothing then.
  Future<void> _writeTold(
    String session,
    List<String> lines,
    TranscriptMirror mirror,
  ) async {
    try {
      await _write(session, [
        for (final line in lines)
          (
            line: jsonDecode(line) as Map<String, Object?>,
            by: null,
            between: false,
          ),
      ], mirror);
    } on FileSystemException catch (error) {
      _failsToWrite(session, error);
    }
  }

  /// The type [line], as written, names, as `userText`; null for none.
  static Object? _typeOf(String line) {
    try {
      return switch (jsonDecode(line)) {
        {'type': final Object? type} => type,
        _ => null,
      };
    } on FormatException {
      return null;
    }
  }
}

/// A session's transcript as written (S868), as its [mirror] reads it: its
/// lines by their ids, each the last of its id, and how many of them are
/// messages that went in (TranscriptMirror.sentAt).
final class _Written {
  _Written(this.mirror);

  /// The transcript at [path] as it stands; an empty one where there's none.
  static Future<_Written> read(String path, TranscriptMirror mirror) async {
    final written = _Written(mirror);
    final file = File(path);
    if (!await file.exists()) return written;
    await readLinesOn(path, 0, await file.length(), (line) {
      if (_idOf(line) case final id?) written.hold(id, line);
    });
    return written;
  }

  final TranscriptMirror mirror;
  final lines = <String, String>{};
  var sent = 0;

  /// Holds [text] as its line [id], in the place of the one it held.
  void hold(String id, String text) {
    if (lines[id] case final was? when mirror.sentAt(was) != null) sent--;
    if (mirror.sentAt(text) != null) sent++;
    lines[id] = text;
  }

  /// The id [line], one of a transcript's, names; null for none.
  static String? _idOf(String line) {
    try {
      return switch (jsonDecode(line)) {
        {'id': final String id} => id,
        _ => null,
      };
    } on FormatException {
      return null;
    }
  }
}

/// What waits for a session's transcript that is behind what its agent keeps
/// (S575).
final class _Behind {
  /// What its follow gave, in order, not written yet.
  final lines = <_Given>[];

  /// The rests that came, in order, each to be read by what its agent keeps
  /// once that can be read, as its lines come of the messages that went in by
  /// then (MirrorRests.linesFor).
  final rests = <_Rested>[];

  /// How many of [rests] were read so far, their lines in its rest lines.
  var read = 0;

  /// Done once the transcript holds what its agent keeps.
  final caughtUp = Completer<void>();
}

/// A rest of a session's, with its agent's [program] and [home].
typedef _Rested = ({AgentProgram program, String home, MirrorRest rest});

/// A line a session's follow gave, or its catch-up read (S541): the
/// follow that gave it, none for a catch-up's; and whether it came while
/// no process of that follow ran, its first read's or a catch-up's.
typedef _Given = ({Map<String, Object?> line, MirrorFollow? by, bool between});
