import 'dart:io';
import 'dart:math' show min;

import '../agents/taught_skills.dart' show TaughtSkills;
import '../generated/protocol.dart' show ChatItemKind;
import 'adapter.dart';
import 'entry.dart';
import 'file_tail.dart';
import 'packed_transcript.dart';
import 'pager.dart';
import 'summary.dart' show summaryScan;

/// What a line that went into an agent gives it to do (S782; startup.md,
/// *The agents after a restart*).
enum TurnOpener {
  /// Work: a message of yours or another agent's, a routine's run, a line of
  /// a unit, a wake or a note, or its own, as its background job's notice.
  work,

  /// The server's "Continue where you stopped.": the turn it goes on with,
  /// whatever began that one.
  resume,

  /// What Ruddr had for it, which asks nothing of it: its role, its skills,
  /// or that one of them changed.
  ruddr,
}

/// What [entry]'s line gives its agent to do; null for one that went into
/// no agent.
TurnOpener? openerOf(TranscriptEntry entry) {
  final notes = [for (final (:text, at: _) in noteLinesOf(entry)) text];
  final items = switch (entry) {
    ItemEntry(:final item, :final after) => [item, ...after],
    _ => const [],
  };
  final starts = turnStartOf(entry) != null;
  if (notes.any((note) => !_tellsChanged(note)) ||
      items.any((item) => _work.contains(item.kind) && !item.queued)) {
    return TurnOpener.work;
  }
  if (items.any((item) => item.ruddrResume == true)) return TurnOpener.resume;
  if (notes.isNotEmpty ||
      items.any((item) => item.text == roleLine || item.text == skillsLine)) {
    return starts ? TurnOpener.ruddr : null;
  }
  return starts ? TurnOpener.work : null;
}

const _work = {
  ChatItemKind.userText,
  ChatItemKind.fromAgent,
  ChatItemKind.routineRun,
};

/// Whether [note], a typed note of the server's, says only which of its
/// agent's skills changed.
bool _tellsChanged(String note) => TaughtSkills.isChanged(
  note.replaceFirst('<ruddr-watch>\n', '').replaceFirst('\n</ruddr-watch>', ''),
);

/// Who began a transcript's newest turn, of those that neither got through
/// nor were interrupted, as its lines tell it ([TurnLines]).
enum BegunBy {
  /// Somebody asked something of its agent there: you, another agent, a
  /// line of Ruddr's that gives it work, or its own job.
  asked,

  /// What Ruddr had for its agent is all that began it: nobody asked
  /// anything there, so nothing of it is resumed.
  ruddr,

  /// None of its lines says who, or there's no such turn.
  untold,

  /// It begins before the lines read, or one of its lines couldn't be read.
  unknown,
}

/// What a run of a transcript's lines tells of its newest turn (S854): who
/// began it, and whether it's over. The one reading of it: what comes adds
/// its lines at the end ([then]), and who looks back adds them at the front,
/// so a turn read live, at a restart or for a resume tells the same.
///
/// - **A turn begins past the last that got through, or that you
///   interrupted.** One a failure cut short goes on with what's typed after
///   it, as "Continue where you stopped." does: work in it stands.
/// - **An end read late** ends the turn before the messages it comes before
///   ([TurnFinished.before]; S674).
/// - **A line that couldn't be read** may hold work.
final class TurnLines {
  const TurnLines._({
    this._begins = false,
    this._late = 0,
    this._over,
    this._turns = const [_Told.nothing],
  });

  /// No line, or one that tells nothing.
  static const none = TurnLines._();

  /// A transcript's start, which no line stands before.
  static const start = TurnLines._(begins: true);

  /// A line that couldn't be read, as one too large.
  static const unread = TurnLines._(turns: [_Told.unread]);

  static const _ended = TurnLines._(begins: true, over: true);

  /// What [entry]'s line tells.
  factory TurnLines.of(TranscriptEntry entry) {
    final ends = endsTurn(entry);
    final failed = ends && endingOf(entry)?.kind == TurnEndKind.failed;
    if (ends && !failed) {
      return switch (turnEndIn(entry)?.before ?? 0) {
        0 => _ended,
        final before => TurnLines._(late: before),
      };
    }
    final opener = openerOf(entry);
    final told = switch (opener) {
      TurnOpener.work => _Told.work,
      TurnOpener.ruddr => _Told.ruddr,
      TurnOpener.resume || null => _Told.nothing,
    };
    final starts = turnStartOf(entry) != null;
    if (!starts && !failed && opener == null) return none;
    return TurnLines._(
      over: switch (turnEndIn(entry)) {
        // An end of its own ends it, failed or not; a failure's line leaves
        // it to go on with.
        TurnFinished(before: 0) => true,
        TurnFinished() => null,
        null when failed || starts || opener == TurnOpener.resume => false,
        null => null,
      },
      turns: starts ? [_Told.nothing, told] : [told],
    );
  }

  /// Whether nothing before these lines tells more of the turn: the last
  /// one's end stands among them, or the transcript's start.
  final bool _begins;

  /// How many messages before these lines an end read late stands; 0 for
  /// none.
  final int _late;

  /// Whether the newest line that starts or ends a turn ends one; null
  /// while none was read.
  final bool? _over;

  /// What its lines tell, in order: those before its first message, then
  /// each message's, to the next one.
  final List<_Told> _turns;

  /// These lines, then [newer], which stand right after them.
  TurnLines then(TurnLines newer) {
    if (newer._begins || identical(this, none)) return newer;
    if (identical(newer, none)) return this;
    final messages = _turns.length - 1;
    final turns = [
      ..._turns.take(messages),
      _Told.most(_turns.last, newer._turns.first),
      ...newer._turns.skip(1),
    ];
    final over = newer._over ?? _over;
    if (newer._late > 0 && newer._late <= messages) {
      return TurnLines._(
        begins: true,
        over: over,
        turns: [_Told.nothing, ...turns.skip(messages + 1 - newer._late)],
      );
    }
    // Of two ends read late, the one that stands nearer to now.
    final late = [
      if (newer._late > 0) newer._late - messages,
      if (_late > 0) _late,
    ];
    return TurnLines._(
      begins: _begins,
      late: _begins || late.isEmpty ? 0 : late.reduce(min),
      over: over,
      turns: turns,
    );
  }

  /// Who began its newest turn.
  BegunBy get begunBy {
    final told = _turns.reduce(_Told.most);
    if (told == _Told.work) return BegunBy.asked;
    if (!_begins || told == _Told.unread) return BegunBy.unknown;
    return told == _Told.ruddr ? BegunBy.ruddr : BegunBy.untold;
  }

  /// Whether an end read late stands above these lines, by the messages it
  /// comes before: what began there after it isn't told yet.
  bool get endsAbove => _late > 0;

  /// Whether no line before these can change who began it.
  bool get settled => _begins || begunBy == BegunBy.asked;

  /// Whether its session rests at its end (S233): its newest turn is over,
  /// or nobody asked anything of its agent in it (S782), so a restart that
  /// cuts it cuts nothing to go on with. Null while no line told; false for
  /// one open or cut short that somebody asked for, or that these lines
  /// don't tell who began.
  bool? get atRest => switch (_over) {
    false => begunBy == BegunBy.ruddr,
    final over => over,
  };

  /// Whether no line before these can change whether it's at rest.
  bool get restSettled => switch (_over) {
    null => false,
    final over => over || settled,
  };
}

/// What a line tells of who began its turn, what weighs most last.
enum _Told {
  nothing,
  ruddr,
  unread,
  work;

  static _Told most(_Told one, _Told other) =>
      one.index > other.index ? one : other;
}

/// Who began the newest turn of [file], a transcript, which [adapter] reads,
/// open or cut short: read back from its end to where that turn begins, at
/// most [maxScan] bytes, past which it's [BegunBy.unknown] (S782).
Future<BegunBy> whoBegan(
  TranscriptFile file,
  TranscriptAdapter adapter, {
  int maxScan = summaryScan,
}) async {
  final budget = ReadBudget(maxScan);
  final RandomAccessFile raf;
  try {
    raf = await transcriptAt(file.path).open();
  } on FileSystemException {
    return BegunBy.unknown;
  }
  try {
    final end = await FileTail.wholeToOf(file.path, budget: budget) ?? 0;
    var lines = TurnLines.none;
    var from = end;
    await for (final (:offset, :text) in linesBefore(
      raf,
      end,
      budget: budget,
    )) {
      from = offset;
      lines =
          (text == null ? TurnLines.unread : TurnLines.of(adapter.parse(text)))
              .then(lines);
      if (lines.settled) return lines.begunBy;
    }
    return (from == 0 ? TurnLines.start.then(lines) : lines).begunBy;
  } on FileSystemException {
    return BegunBy.unknown;
  } finally {
    await raf.close();
  }
}
