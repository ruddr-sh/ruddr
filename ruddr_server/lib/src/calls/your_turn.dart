import '../transcripts/adapter.dart';
import '../transcripts/entry.dart';
import '../transcripts/file_tail.dart';
import '../transcripts/packed_transcript.dart';
import '../transcripts/pager.dart';

/// Whether the turn that ended at [end] in [files], newest last, was yours
/// (S51's calls; quiet.md, Whose turn it is): one you started, or wrote
/// into while it worked. Its lines are those after the turn end before it;
/// a message of yours among them, or an ask you sent as its box came
/// ([isYours]; S900), as the agent took it or as its queue took it while it
/// worked, makes it yours. Another agent's message, hc's notes, a job's
/// notification and your notes the server typed in aren't yours;
/// Ruddr's resume goes on with the turn it cut short, whoever's it was
/// (team/p29 A), so the lines before it are that turn's too, back past the
/// end a failure gave it, as Codex's failed task does.
/// A queued one is yours only as the line it went in as says a person typed
/// it (S220), as the chat's tail reads it: its enqueue names no origin, so
/// Claude's own, as its `/rate-limit-options`, never is.
///
/// Reads backwards from the end, at most [maxScan] bytes, across the
/// transcripts; false when it doesn't find that end. Given [adapterOf],
/// each transcript that names its agent is read by that agent's adapter
/// (S648), any other by [adapter].
Future<bool> yourTurnEndingAt(
  List<TranscriptFile> files,
  TranscriptAdapter adapter,
  DateTime end, {
  AdapterOf? adapterOf,
  int maxScan = 4 * 1024 * 1024,
}) async {
  final budget = ReadBudget(maxScan);
  var inTurn = false;
  // Whether Ruddr's resume came in the turn, since its last end.
  var resumed = false;
  // The lines of messages a person typed, read so far, from the newest: what
  // each went in as in the agent's queue.
  final typed = <SentAs>[];
  // The ends read late, until where each stands is reached.
  final late = LateEnds();
  for (final file in files.reversed) {
    if (budget.spent) break;
    late.clear();
    final source = transcriptAt(file.path);
    if (!await source.exists()) continue;
    final reader = file.readBy(adapter, adapterOf);
    final raf = await source.open();
    try {
      final last = await FileTail.wholeToOf(file.path, budget: budget) ?? 0;
      await for (final line in linesBefore(raf, last, budget: budget)) {
        final text = line.text;
        if (text == null) continue;
        final entry = reader.parse(text);
        // Its end first, as it reads from the newest: a line that ends its
        // turn as it draws its item ends it after that item.
        switch (turnEndIn(entry)) {
          // A failure's end before Ruddr's resume ends no turn.
          case TurnFinished(failure: _?) when inTurn && resumed:
            resumed = false;
          // The end before it starts it; one after it is a newer turn's.
          case TurnFinished(:final at):
            if (inTurn) return false;
            if (!at.isAfter(end)) inTurn = true;
          case null:
        }
        // What the line holds, of the turn it's in, before an earlier one's
        // end that stands right above it.
        switch (entry) {
          case ItemEntry(:final item) when item.ruddrResume == true:
            resumed = inTurn;
          case ItemEntry(:final item) when isYours(item) && !item.queued:
            if (inTurn) return true;
            // Taken after its end, a message queued in it goes in after.
            if (sentAsOf(entry) case final sent?) typed.add(sent);
          case Enqueued(text: final queued)
              when inTurn && typed.any((sent) => sent.takes(queued)):
            return true;
          default:
        }
        for (final earlier in late.take(entry)) {
          if (inTurn) return false;
          if (!earlier.at.isAfter(end)) inTurn = true;
        }
      }
    } finally {
      await raf.close();
    }
  }
  return false;
}
