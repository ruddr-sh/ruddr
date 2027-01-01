import 'adapter.dart';
import 'entry.dart';
import 'file_tail.dart';
import 'packed_transcript.dart';
import 'pager.dart';
import 'subagent_runs.dart' show SubagentRecord;

/// Whether a subagent's newest turn is over, as the end of its own transcript
/// tells (S1016): when it was, null for one at work or that told none; and
/// where its whole lines ended as it was read.
typedef TurnOver = ({DateTime? at, WholeLines lines});

/// What the transcript of [record] tells of its newest turn ([TurnOver]), its
/// lines read by [adapter], made for a subagent's: back from its end, as far as
/// the line that tells it, never from its start, as one of Codex's begins with a
/// copy of its agent's history and may be gigabytes. Null for one that isn't
/// there.
///
/// A line tells it's over, or that a turn is under way: the message that began
/// it, or a call it made, which most turns at work have near their end. No other
/// does: a command left running lands its record after its turn's end.
///
/// Given what it [told] before, one written on since is read back to where it
/// ended then alone, and with no such line there tells what it told.
Future<TurnOver?> turnOverOf(
  SubagentRecord record,
  TranscriptAdapter adapter, {
  TurnOver? told,
}) async {
  final path = record.path;
  final lines = await FileTail.linesOf(path);
  if (lines == null) return null;
  final before = told != null && told.lines.writing == lines.writing
      ? told
      : null;
  if (before?.lines.to == lines.to) return before;
  final raf = await transcriptAt(path).open();
  try {
    await for (final (offset: _, :text) in linesBefore(
      raf,
      lines.to,
      window: _window,
      floor: before?.lines.to ?? 0,
    )) {
      if (text == null) continue;
      final entry = adapter.parse(text);
      if (endingOf(entry) case TurnEnding(:final at)) {
        return (at: at, lines: lines);
      }
      if (_isUnderWay(entry)) return (at: null, lines: lines);
      // Its agent's history: none of its own turns is over.
      if (entry is Skipped && _isCopied(text, record)) break;
    }
  } finally {
    await raf.close();
  }
  return (at: before?.at, lines: lines);
}

/// How much of it is read at a time.
const _window = 64 * 1024;

bool _isUnderWay(TranscriptEntry entry) =>
    turnStartOf(entry) != null ||
    switch (entry) {
      ItemEntry(:final item, transient: true) => RunningCalls.runs(item),
      _ => false,
    };

/// Whether [line] is of the copy of its agent's history that [record]'s
/// transcript begins with ([SubagentRecord.ownFrom]).
bool _isCopied(String line, SubagentRecord record) =>
    switch ((record.ownFrom, jsonObject(line)?['ordinal'])) {
      (final from?, final int at) => at < from,
      _ => false,
    };
