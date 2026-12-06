import 'dart:async';
import 'dart:collection';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:math';
import 'dart:typed_data';

import '../generated/protocol.dart';
import '../agents/agent_programs.dart';
import 'line_machine.dart';
import 'pager.dart';

/// The model, effort and permission mode an agent ran with, as its
/// transcript names them; null for one it names none of.
typedef LaunchChoices = ({
  String? model,
  String? effort,
  String? permissionMode,
});

/// The choices the transcript at [path], of a [kind] agent, names its agent
/// last ran with, read back from its end (SPEC §8.5; S48's probe on Claude
/// Code 2.1.322 and Codex 0.167), by its program's [ChoicesReader] (S180).
/// Nones for a file that names none, and for a kind the server doesn't
/// know.
///
/// Given [from], where the transcript ended as the agent's launch resumed
/// it, only a line from there on names them (L274): a chat runs on what
/// its launch picked until a line written after that launch says
/// otherwise, as a resumed conversation's earlier lines name what it ran
/// on before a pick relaunched it.
Future<LaunchChoices> launchNamedIn(
  AgentKind kind,
  String path, {
  int from = 0,
}) async {
  const none = (model: null, effort: null, permissionMode: null);
  final file = File(path);
  final reader = programOf(kind)?.choicesReader();
  if (reader == null || !await file.exists()) return none;
  final raf = await file.open();
  try {
    await for (final (:offset, :text) in linesBefore(
      raf,
      await raf.length(),
    )) {
      if (offset < from) break;
      if (text == null) continue;
      if (reader.take(text) case final named?) return named;
    }
    return reader.named;
  } finally {
    await raf.close();
  }
}

/// What an agent's transcript names of the choices it ran with (S180;
/// launchNamedIn), read from its end a line at a time.
abstract interface class ChoicesReader {
  /// Reads [line], the newest not read yet: the choices the lines read
  /// name, once they're known, else null to read on.
  LaunchChoices? take(String line);

  /// The choices the lines read name, once the transcript's start is
  /// reached.
  LaunchChoices get named;
}

/// The version of its program an agent's transcript names, and the time
/// of the line that names it (S147).
typedef VersionNamed = ({String version, DateTime? at});

/// The version of its program the transcript at [path], of a [kind] agent,
/// names its agent ran on last (S147; SPEC §25's notes on transcripts),
/// and when that line was written, as its adapter reads it
/// (TranscriptAdapter.versionOf): read back from its end for an agent
/// whose every line names it, as nearly all of Claude's do, else from its
/// start, where Codex's session names it once, in a line a resume doesn't
/// write again (S147's probe). Either within [scan] bytes, so a transcript
/// that names none isn't read whole. Null for a file that names none
/// there, and for a kind the server doesn't know.
Future<VersionNamed?> versionNamedIn(
  AgentKind kind,
  String path, {
  int scan = 1024 * 1024,
}) async {
  final file = File(path);
  final program = programOf(kind);
  if (program == null || !await file.exists()) return null;
  final adapter = program.adapter();
  final raf = await file.open();
  try {
    final lines = program.versionOnEveryLine
        ? linesBefore(raf, await raf.length(), budget: ReadBudget(scan))
        : linesFrom(raf, 0, budget: ReadBudget(scan));
    await for (final (offset: _, :text) in lines) {
      if (text == null) continue;
      if (adapter.versionOf(text) case final named?) return named;
    }
    return null;
  } finally {
    await raf.close();
  }
}

/// The `timestamp` an agent's [json] line carries, in UTC; null for none.
DateTime? jsonTimeOf(Map<String, Object?>? json) =>
    switch (json?['timestamp']) {
      final String stamp => DateTime.tryParse(stamp)?.toUtc(),
      _ => null,
    };

/// A command an agent left running in the background that hasn't reported
/// back (S58): its call's summary, as a running call shows it, and when the
/// call was made. Its command is null for one a script built, as through
/// a variable, which nothing names until its record does (S336).
typedef BackgroundCommand = ({String? command, DateTime since});

/// The skills an agent's session holds as it loaded them, and the lines
/// that told it they changed since, as its transcript tells (S289):
/// [held], each skill's folder, with the hash of its body
/// (TaughtSkills.hashOf) and the place of the newest line that put that
/// copy in the session's context, its load or a compaction's put back
/// (L348); [told], each skill the server's typed note told it
/// changed (TaughtSkills.changedLine), by its name, with the place of the
/// newest such line. A later line has a higher place.
typedef SkillsHeld = ({
  Map<String, ({String hash, int at})> held,
  Map<String, int> told,
});

/// The commands an agent left running in the background, as its transcript
/// at [path] tells, by its program's reader (S180): Claude's background
/// tasks, Codex's commands that outlived their exec call; and, in the same
/// read, the skills its session holds, Claude's (S289). Read as the file
/// grows, each read going on from where the last stopped,
/// a line still being written read whole the next time; reads run one at a
/// time.
///
/// The first read of a chat's transcript reads it whole, which the owner's
/// hold up to 1.3 GiB of (S91): a stretch longer than [inlineBytes] is read
/// apart ([readApart]), so the server's loop answers meanwhile, and only
/// the lines whose bytes hold what the reader looks for are decoded.
abstract base class BackgroundReader {
  BackgroundReader(this.path, this._scan);

  /// The reader of a [kind] agent's transcript at [path], its program's;
  /// null for a kind the server doesn't know.
  static BackgroundReader? of(AgentKind kind, String path) =>
      programOf(kind)?.backgroundReaderOf(path);

  final String path;

  /// What the lines read so far told, and where the next read starts.
  TranscriptScan _scan;
  Future<void> _reading = Future.value();

  /// The ones running now, oldest first, by the transcript as it is now.
  Future<List<BackgroundCommand>> running() =>
      _readNow().then((_) => List.unmodifiable(_scan.commands));

  /// Its transcript's one record of the commands its agent left running,
  /// by the transcript as it is now (S336; TranscriptScan.ledger): the one
  /// its tail feeds on as it reads on, and its pages ask. Null for an agent
  /// whose transcript keeps none, at once: its tail and its pages never
  /// wait on a read that keeps nothing for them, as of Claude's.
  Future<CommandLedger?> ledger() async {
    if (_scan.ledger == null) return null;
    await _readNow();
    return _scan.ledger;
  }

  /// The skills the agent's session holds, and the lines that told it they
  /// changed, by the transcript as it is now (S289; TranscriptScan
  /// .skillsHeld).
  Future<SkillsHeld> skillsHeld() => _readNow().then((_) {
    final (:held, :told) = _scan.skillsHeld;
    return (
      held: Map<String, ({String hash, int at})>.unmodifiable(held),
      told: Map<String, int>.unmodifiable(told),
    );
  });

  /// Reads on, after the reads before it.
  Future<void> _readNow() {
    final read = _reading.then((_) => _readOn());
    _reading = read.then<void>((_) {}, onError: (Object _) {});
    return read;
  }

  Future<void> _readOn() async {
    final file = File(path);
    if (!await file.exists()) return;
    final end = await file.length();
    final scan = _scan;
    if (end <= scan.offset) return;
    if (end - scan.offset > inlineBytes) {
      _scan = (await _readApart(scan, path, end))..tookOver(scan, path);
      return;
    }
    final raf = await file.open();
    try {
      await raf.setPosition(scan.offset);
      scan.take(await raf.read(end - scan.offset));
    } finally {
      await raf.close();
    }
  }

  /// [scan] once it has read [path] up to [end], apart: a copy goes there,
  /// and comes back.
  static Future<TranscriptScan> _readApart(
    TranscriptScan scan,
    String path,
    int end,
  ) => readApart(() => scan.readTo(path, end));
}

/// The longest stretch of a transcript read on the server's own loop
/// (S91): about 6 ms of it. A longer one is read apart ([readApart]).
const inlineBytes = 1024 * 1024;

/// The reads [readApart] makes at once, at most, whoever reads: each holds
/// a core while it lasts, and more would take those the server's loop and
/// the agents need (S91's probe: twelve at once on four cores held a page
/// 2.4 s).
const readsApart = 2;
var _apart = 0;
final _waiting = Queue<Completer<void>>();

/// What [read] gives, run in an isolate of its own after the reads apart
/// before it, [readsApart] at once at most (S91): what it reads with goes
/// there as a copy, and what it gives comes back. A transcript's background
/// commands read so (S58), and its links and artifacts (S103, S113).
Future<T> readApart<T>(FutureOr<T> Function() read) async {
  if (_apart < readsApart) {
    _apart++;
  } else {
    final turn = Completer<void>();
    _waiting.add(turn);
    await turn.future;
  }
  try {
    return await Isolate.run(read);
  } finally {
    if (_waiting.isEmpty) {
      _apart--;
    } else {
      _waiting.removeFirst().complete();
    }
  }
}

/// The commands an agent left running in the background, for an agent
/// whose transcript doesn't say which of its shell's calls went on past
/// their turn: none, read from no line (S259), Antigravity's.
final class NoBackground extends BackgroundReader {
  NoBackground(String path) : super(path, _NoCommands());
}

final class _NoCommands extends TranscriptScan {
  static final _needles = ScanNeedles(['\u0000']);

  @override
  Iterable<BackgroundCommand> get commands => const [];

  @override
  ScanNeedles get needles => _needles;

  @override
  void read(String line) {}
}

/// What a [BackgroundReader] has read of its transcript: where its next
/// read starts, the start of a line, and what the lines before told. Plain
/// data, so that an isolate can read on with a copy and hand it back.
abstract base class TranscriptScan {
  /// Where the next read starts: a line's start, as a line still being
  /// written is read again, whole, the next time.
  var offset = 0;

  /// The ones running, oldest first.
  Iterable<BackgroundCommand> get commands;

  /// The one record of the commands its agent left running, as the lines
  /// read so far tell (S336); null for an agent whose transcript keeps
  /// none, as Claude's background tasks name no call of the line's.
  CommandLedger? get ledger => null;

  /// Where the line [read] reads now starts.
  var lineAt = 0;

  /// The skills the agent's session holds, and the lines that told it they
  /// changed (S289), as the lines read so far tell; none for an agent whose
  /// transcript tells none, as Ruddr types its skills to Codex (S45).
  SkillsHeld get skillsHeld => (held: const {}, told: const {});

  /// What a line holds when it may tell [read] anything: none of the
  /// others is read.
  ScanNeedles get needles;

  /// Reads one whole [line] of the transcript.
  void read(String line);

  /// Takes the place of [before], the scan it copied to read on apart
  /// from it, at the transcript at [path], keeping what others hold of it:
  /// its record of the commands left running, a tail's (S336; [ledger]).
  void tookOver(TranscriptScan before, String path) {}

  /// Reads the whole lines of [bytes], which start at [offset], and moves
  /// [offset] past the last of them.
  void take(Uint8List bytes) {
    final needles = this.needles;
    var start = 0;
    while (true) {
      final end = bytes.indexOf(0x0a, start);
      if (end < 0) break;
      if (needles.inBytes(bytes, start, end)) {
        lineAt = offset + start;
        read(
          utf8.decode(
            Uint8List.sublistView(bytes, start, end),
            allowMalformed: true,
          ),
        );
      }
      start = end + 1;
    }
    offset += start;
  }

  /// This scan once it has read the transcript at [path] from [offset] up
  /// to [end], a megabyte at a time.
  TranscriptScan readTo(String path, int end) {
    final raf = File(path).openSync();
    try {
      raf.setPositionSync(offset);
      // The bytes read past [offset]: a line not ended yet.
      final pending = BytesBuilder(copy: false);
      var position = offset;
      while (position < end) {
        final chunk = raf.readSync(min(1024 * 1024, end - position));
        if (chunk.isEmpty) break;
        position += chunk.length;
        pending.add(chunk);
        // A line longer than a chunk waits for its end.
        if (chunk.lastIndexOf(0x0a) < 0) continue;
        final bytes = pending.takeBytes();
        final from = offset;
        take(bytes);
        pending.add(Uint8List.sublistView(bytes, offset - from));
      }
      return this;
    } finally {
      raf.closeSync();
    }
  }
}

/// The ASCII texts a reader looks for in a line, as bytes: a line's UTF-8
/// holds one exactly when its text does.
final class ScanNeedles {
  ScanNeedles(List<String> texts)
    : _needles = [for (final text in texts) ascii.encode(text)] {
    for (final needle in _needles) {
      _first[needle.first] = 1;
    }
  }

  final List<Uint8List> _needles;

  /// Whether a byte is one of the needles' first.
  final _first = Uint8List(256);

  /// Whether `bytes[from, to)` holds one of the needles.
  bool inBytes(Uint8List bytes, int from, int to) {
    for (var i = from; i < to; i++) {
      final byte = bytes[i];
      if (_first[byte] == 0) continue;
      for (final needle in _needles) {
        if (needle[0] != byte || i + needle.length > to) continue;
        var j = 1;
        while (j < needle.length && bytes[i + j] == needle[j]) {
          j++;
        }
        if (j == needle.length) return true;
      }
    }
    return false;
  }
}
