import '../transcripts/adapter.dart';
import '../transcripts/entry.dart';
import '../transcripts/file_tail.dart';
import '../transcripts/packed_transcript.dart';
import '../transcripts/pager.dart';
import '../transcripts/whose_turns.dart';

/// Whether the turn that ended at [end] in [files], newest last, was yours
/// (S51's calls; quiet.md, Whose turn it is): one you started, or wrote
/// into while it worked. Its lines are those after the turn end before it;
/// a message of yours among them, or an ask you sent as its box came
/// ([isYours]; S900), as the agent took it or as its queue took it while it
/// worked, makes it yours. So does a note of yours the server typed in, or an
/// answer ([Whose.noted]; S941): the words it ends with are to you. One that a
/// job's end began is yours as the turn that job was left in is, read on back to.
/// Another agent's message, hc's notes, any other job's notification and the
/// server's other lines aren't yours; Ruddr's resume goes on with the turn it cut
/// short, whoever's it was (team/p29 A), so the lines before it are that turn's
/// too, back past the end a failure gave it, as Codex's failed task does.
/// A queued one is yours only as the line it went in as says a person typed
/// it (S220), as the chat's tail reads it: its enqueue names no origin, so
/// Claude's own, as its `/rate-limit-options`, never is.
///
/// With [notesAlone], as for a member, whose launch's task reads as yours, only
/// such a note makes it yours, or a job left in a turn of one.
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
  bool notesAlone = false,
  int maxScan = 4 * 1024 * 1024,
}) async {
  final budget = ReadBudget(maxScan);
  // Whose the turn is that ended there, asked from its end back.
  final whose = WhoseTurns(notesAlone: notesAlone);
  const turn = 'turn';
  var ended = false;
  void endsAt(DateTime at) {
    if (ended || at.isAfter(end)) return;
    ended = true;
    whose.claim(turn);
  }

  // The lines of messages a person typed, read so far, from the newest: what
  // each went in as in the agent's queue.
  final typed = <SentAs>[];
  // The ends read late, until where each stands is reached.
  final late = LateEnds();
  for (final file in files.reversed) {
    if (budget.spent) break;
    late.clear();
    whose.transcriptStarts(goesOn: true);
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
        whose.take(entry);
        switch (whose.of(turn)) {
          case Whose.yours || Whose.noted:
            return true;
          case Whose.another:
            return false;
          case null:
        }
        // Its end first, as it reads from the newest: a line that ends its
        // turn as it draws its item ends it after that item.
        if (turnEndIn(entry) case TurnFinished(:final at)) endsAt(at);
        switch (entry) {
          case ItemEntry(:final item)
              when !notesAlone && isYours(item) && !item.queued:
            // Taken after its end, a message queued in it goes in after.
            if (sentAsOf(entry) case final sent?) typed.add(sent);
          case Enqueued(text: final queued)
              when whose.isHere(turn) &&
                  typed.any((sent) => sent.takes(queued)):
            return true;
          default:
        }
        // An earlier one's end, read late, stands right above the message it
        // comes before.
        for (final TurnFinished(:at) in late.take(entry)) {
          endsAt(at);
        }
      }
    } finally {
      await raf.close();
    }
  }
  return false;
}
