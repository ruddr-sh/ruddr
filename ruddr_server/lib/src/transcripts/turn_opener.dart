import 'dart:io';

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

/// Who began a transcript's newest turn, as its lines come, oldest first
/// (S782): one a failure cut short goes on with what's typed after it, as
/// "Continue where you stopped." does, so work in it stands until a turn gets
/// through, or you interrupt one.
final class TurnBeginnings {
  TurnOpener? _by;

  /// Whether what Ruddr had for its agent is all that began the turn it's
  /// in, or the one cut short last: nobody asked anything of its agent there.
  bool get unasked => _by == TurnOpener.ruddr;

  void take(TranscriptEntry entry) {
    switch (openerOf(entry)) {
      case TurnOpener.work:
        _by = TurnOpener.work;
      case TurnOpener.ruddr:
        _by ??= TurnOpener.ruddr;
      case TurnOpener.resume || null:
        break;
    }
    if (endingOf(entry)?.kind
        case TurnEndKind.through || TurnEndKind.interrupted
        when !endsEarlier(entry)) {
      _by = null;
    }
  }
}

/// Whether a session rests at the end of its transcript, whose lines come
/// from there back (S233): its newest turn is over, unless a failure cut it
/// short, or nobody asked anything of its agent in it (S782), so a restart
/// that cuts it cuts nothing to go on with.
final class RestReader {
  /// Null while no line told.
  bool? get atRest => _atRest;
  bool? _atRest;

  /// Whether every line that tells was taken.
  bool get done => _done;
  var _done = false;

  var _asked = false;

  /// Whether Ruddr's resume of the turn it reads back was taken.
  var _goesOn = false;

  void take(TranscriptEntry entry) {
    if (_done) return;
    final opener = openerOf(entry);
    if (opener == TurnOpener.work) _asked = true;
    if (opener == TurnOpener.resume) {
      // It goes on with the turn cut short before it, whose first line says
      // who began it; with none there, it's a turn of its own.
      _atRest = false;
      _goesOn = true;
    } else if (turnStartOf(entry) != null) {
      _atRest = opener == TurnOpener.ruddr && !_asked;
      _done = true;
    } else if (endsTurn(entry) && !endsEarlier(entry)) {
      if (entry is ItemEntry && entry.failure != null ||
          _goesOn && turnEndIn(entry)?.failure != null) {
        // Who began it, its first line says.
        _atRest = false;
      } else {
        _atRest ??= true;
        _done = true;
      }
    }
  }
}

/// Whether what Ruddr had for its agent is all that began the newest turn of
/// [file], a transcript, which [adapter] reads, open or cut short ([to], where
/// the line that cut it stands, or the transcript's end): nobody asked
/// anything of its agent there, so nothing of it is resumed (S782). It's read
/// back from there to the last turn that got through, as [TurnBeginnings]
/// takes those since. False for a turn that got through, one with work in it,
/// one none of its lines says who began, and one that begins further back
/// than [maxScan] bytes.
Future<bool> begunByRuddrAlone(
  TranscriptFile file,
  TranscriptAdapter adapter, {
  int? to,
  int maxScan = summaryScan,
}) async {
  final budget = ReadBudget(maxScan);
  final RandomAccessFile raf;
  try {
    raf = await transcriptAt(file.path).open();
  } on FileSystemException {
    return false;
  }
  try {
    final end = to ?? await FileTail.wholeToOf(file.path, budget: budget) ?? 0;
    var ruddr = false;
    var from = end;
    await for (final (:offset, :text) in linesBefore(
      raf,
      end,
      budget: budget,
    )) {
      if (text == null) return false;
      from = offset;
      final entry = adapter.parse(text);
      if (endingOf(entry)?.kind
          case TurnEndKind.through || TurnEndKind.interrupted
          when !endsEarlier(entry)) {
        return ruddr;
      }
      switch (openerOf(entry)) {
        case TurnOpener.work:
          return false;
        case TurnOpener.ruddr:
          ruddr = true;
        case TurnOpener.resume || null:
          break;
      }
    }
    return ruddr && from == 0;
  } on FileSystemException {
    return false;
  } finally {
    await raf.close();
  }
}
