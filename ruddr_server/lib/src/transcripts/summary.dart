import 'dart:io';

import '../generated/protocol.dart';
import 'adapter.dart';
import 'answered.dart';
import 'entry.dart';
import 'file_tail.dart';
import 'pager.dart';

/// What the rail shows of a chat, read from its transcripts' end (SPEC
/// §12.3).
final class TranscriptSummary {
  /// The agent's latest title.
  String? title;

  /// The transcript the read stopped in short of its start, its budget
  /// spent: one whose start was never read, for a title it may tell there
  /// ([titleAtStart]); null for a read that reached every start it needed.
  String? stoppedIn;

  /// The latest message, yours or the agent's.
  ChatItem? latestMessage;

  /// The latest words, yours or the agent's, never a failure's (S380;
  /// [ChatItem.failureCause]): what the chat's row names as its line,
  /// unless a newer line of Ruddr's or its headline does.
  ChatItem? latestWords;

  /// When the newest transcript was last written.
  DateTime? latestLineAt;

  /// When the newest item was written, whatever it draws (S152): a turn
  /// under way, after the newest turn's end.
  DateTime? latestItemAt;

  /// The agent's context at the end (SPEC §22): the newest reading's, or
  /// what a compaction after it left, none when it doesn't tell; and when.
  int? contextTokens;
  DateTime? contextAt;

  /// Whether the newest reading or compaction was read.
  bool contextRead = false;

  /// The model the newest reading names (Claude's), and the window it
  /// gives (Codex's).
  String? contextModel;
  int? contextWindow;

  /// The window the session runs with, as the newest line that tells it
  /// apart from its readings says it (Grok's `runsOn`; S348): none where
  /// it names none, once read ([runsWithRead]).
  int? runsWith;
  bool runsWithRead = false;

  /// When the newest turn ended.
  DateTime? lastTurnEndedAt;

  /// The newest line read that ends a turn, and how it ended (S346;
  /// [endingOf]): its end, unfailed or failed, a failure's line, or an
  /// interrupt, which [lastTurnEndedAt] leaves out.
  TurnEnding? lastTurnEnding;

  /// Whether the session's transcript, read back from its end, ends at
  /// rest (S233; [summarize]'s `session`): its newest line that starts or
  /// ends a turn ([turnStartOf], [endsTurn]), by its place in the file,
  /// ends one, a turn's end or an interrupt. False when it starts one, or
  /// is a failure's line, which ends its turn short; null with no such
  /// line in what was read of it, or no transcript of it.
  bool? sessionAtRest;

  /// When the newest line read that ends its turn short says so: Claude's
  /// API error line, its turn over with no end of its own (S146), read back
  /// as far as the newest end (S207).
  DateTime? lastTurnFailedAt;

  /// What that line says of its failure: its cause, and a usage limit's
  /// window and reset (S219), as the tail would have told it.
  TurnFailure? lastTurnFailure;

  /// When the agent last answered you (S82; AnsweredReader): the end of
  /// the latest turn that holds a message of yours with its words after
  /// it, of those that ended after the turns read before.
  DateTime? answeredAt;

  /// The end of the newest turn, once every turn after the turns read
  /// before was read for whether it answered you (S82): the answer found,
  /// those turns reached, or the files read to their start. Null while
  /// the bytes it reads ran out first, or for no turn end.
  DateTime? answersReadTo;

  /// Where the read reached in each transcript, by its path: the offset of
  /// its last whole line's end, as it read back from there (S301).
  final readTo = <String, int>{};

  void _read(ContextReading reading) {
    if (!contextRead) {
      contextTokens = reading.tokens;
      contextAt = reading.at;
      contextRead = true;
    }
    contextModel ??= reading.model;
    contextWindow ??= reading.window;
  }
}

/// The most bytes [summarize] reads back from a chat's transcripts' end.
const summaryScan = 4 * 1024 * 1024;

/// The most bytes a title is sought in from a transcript's start, once its
/// end told none in what was read of it (S197).
const titleHeadScan = 1024 * 1024;

/// Reads [files], newest last, backwards from their end until it has a
/// title, a message and words no failure's, the context, the newest turn's
/// end and when the agent last answered you, or has read [maxScan] bytes.
/// The answer is sought in the turns that ended after [answersReadTo], the
/// end of the latest turn read before, as the chat's row keeps it (S82).
/// With [session], the key of the transcript a lost terminal ran, it reads
/// that one back to the newest line that starts or ends a turn, whether
/// it ends at rest ([TranscriptSummary.sessionAtRest], S233).
///
/// The title is the newest its transcripts tell in what it reads, Claude's
/// `ai-title`, the last winning (S197); with [titled] false, as for an
/// agent that keeps its titles beside its transcripts (SessionTitles),
/// none is sought. A read that stops short of a transcript's start says
/// which ([TranscriptSummary.stoppedIn]), for a title its start tells
/// ([titleAtStart]). With [windowApart], as for an agent whose transcript
/// tells its context window on a line apart from its readings (S348;
/// AgentProgram.windowApart), it reads back to the newest such line too.
///
/// Every byte read counts against [maxScan], growing windows included: a
/// line that doesn't fit in what's left reads as too large, without its
/// text.
///
/// With [floors], where a read before reached in each transcript by its
/// path, it reads only what was written past there (S301; ChatRowRead),
/// and back from there only while a turn whose end it read may have
/// answered you: what it doesn't find, the read before told.
///
/// Given [adapterOf], each transcript that names its agent is read by that
/// agent's adapter (S648), any other by [adapter].
Future<TranscriptSummary> summarize(
  List<TranscriptFile> files,
  TranscriptAdapter adapter, {
  AdapterOf? adapterOf,
  int maxScan = summaryScan,
  DateTime? answersReadTo,
  bool titled = true,
  bool windowApart = false,
  String? session,
  Map<String, int> floors = const {},
}) async {
  final summary = TranscriptSummary();
  final budget = ReadBudget(maxScan);
  final answered = AnsweredReader(readTo: answersReadTo);
  // Whether [session]'s transcript told how it ends, or can't.
  var restRead = session == null || !files.any((file) => file.key == session);
  bool known() =>
      restRead &&
      (!titled || summary.title != null) &&
      summary.latestMessage != null &&
      summary.latestWords != null &&
      summary.contextRead &&
      (summary.contextModel != null || summary.contextWindow != null) &&
      (!windowApart || summary.runsWithRead) &&
      summary.lastTurnEndedAt != null &&
      answered.done;
  // Every turn after those read before was read: the newest's end marks
  // them.
  TranscriptSummary read() {
    if (answered.done || !budget.spent) {
      summary.answersReadTo = summary.lastTurnEndedAt;
    }
    return summary;
  }

  for (final file in files.reversed) {
    if (budget.spent) break;
    final source = File(file.path);
    if (!await source.exists()) continue;
    final reader = file.readBy(adapter, adapterOf);
    summary.latestLineAt ??= (await source.lastModified()).toUtc();
    final raf = await source.open();
    try {
      final floor = floors[file.path] ?? 0;
      final end =
          await FileTail.wholeToOf(file.path, budget: budget, floor: floor) ??
          0;
      summary.readTo[file.path] = end;
      var start = end;
      // Takes [line], older than those taken; whether all it reads is known.
      bool take(({int offset, String? text}) line) {
        start = line.offset;
        final text = line.text;
        if (text == null) return false;
        final entry = inTranscript(reader.parse(text), file.key);
        answered.take(entry);
        summary.answeredAt = answered.answeredAt;
        if (!restRead && file.key == session) {
          if (turnStartOf(entry) != null) {
            summary.sessionAtRest = false;
            restRead = true;
          } else if (endsTurn(entry)) {
            summary.sessionAtRest = switch (entry) {
              ItemEntry(failure: _?) => false,
              _ => true,
            };
            restRead = true;
          }
        }
        // Its end first, as it reads from the newest: a line that ends its
        // turn as it draws its item ends it after that item.
        if (turnEndIn(entry) case TurnFinished(:final at)) {
          summary.lastTurnEndedAt ??= at;
        }
        summary.lastTurnEnding ??= endingOf(entry);
        switch (entry) {
          case TitleEntry(:final title) when titled:
            summary.title ??= title;
          case ContextEntry(:final reading):
            summary._read(reading);
          case WindowEntry(:final window) when !summary.runsWithRead:
            summary
              ..runsWith = window
              ..runsWithRead = true;
          case ItemEntry(:final item, :final context, :final failure):
            summary.latestItemAt ??= item.at;
            if (failure != null && summary.lastTurnFailure == null) {
              summary
                ..lastTurnFailure = failure
                ..lastTurnFailedAt = failure.at;
            }
            if (item.kind == ChatItemKind.compaction && !summary.contextRead) {
              summary.contextTokens = item.contextAfter;
              summary.contextAt = item.at;
              summary.contextRead = true;
            }
            if (context != null) summary._read(context);
            // A thread's message is its thread's (S94).
            if (item.kind
                case ChatItemKind.userText || ChatItemKind.assistantText
                when !item.queued && file.takes(line.offset, entry)) {
              summary.latestMessage ??= item;
              if (isRowWords(item)) summary.latestWords ??= item;
            }
          default:
        }
        return known();
      }

      // What it gained since a read before, which read the rest.
      await for (final line in linesBefore(
        raf,
        end,
        budget: budget,
        floor: floor,
      )) {
        if (take(line)) return read();
      }
      // Back from there, only while a turn it took the end of may have
      // answered you: its start lies there.
      if (floor > 0 && answered.inTurn) {
        await for (final line in linesBefore(raf, floor, budget: budget)) {
          if (take(line)) return read();
          if (!answered.inTurn) break;
        }
      }
      if (start > 0 && budget.spent) summary.stoppedIn = file.path;
      // Read as far as it goes: an older one tells nothing of it.
      if (file.key == session) restRead = true;
    } finally {
      await raf.close();
    }
    answered.transcriptStart();
  }
  return read();
}

/// The title a transcript told ([titleOf]), null for none, and where its
/// whole lines ended as it was read, null when that wasn't found.
typedef TitleRead = ({String? title, WholeLines? lines});

/// The title [file], a transcript, tells (S197): the newest [TitleEntry]
/// its end tells, read back up to [maxScan] bytes as [summarize] reads
/// it, else, when that read stopped short of its start, the last its start
/// tells ([titleAtStart]); null for none, or a file that can't be read.
///
/// Given what it [told] before, a transcript written on since
/// ([FileTail.linesOf]) is read back only to where it ended then, and with
/// no title there tells the one it told (L594).
Future<TitleRead> titleOf(
  File file,
  TranscriptAdapter adapter, {
  int maxScan = summaryScan,
  TitleRead? told,
}) async {
  const none = (title: null, lines: null);
  final budget = ReadBudget(maxScan);
  final RandomAccessFile raf;
  try {
    raf = await file.open();
  } on FileSystemException {
    return none;
  }
  var start = 0;
  WholeLines? lines;
  try {
    lines = await FileTail.linesOf(file.path, budget: budget);
    final before = told?.lines;
    final wentOn = before != null && before.writing == lines?.writing;
    final end = start = lines?.to ?? 0;
    await for (final line in linesBefore(
      raf,
      end,
      budget: budget,
      floor: wentOn ? before.to : 0,
    )) {
      start = line.offset;
      final text = line.text;
      if (text == null) continue;
      if (adapter.parse(text) case TitleEntry(:final title)) {
        return (title: title, lines: lines);
      }
    }
    if (wentOn) return (title: told?.title, lines: lines);
  } on FileSystemException {
    return none;
  } finally {
    await raf.close();
  }
  return (
    title: start > 0 && budget.spent ? await titleAtStart(file, adapter) : null,
    lines: lines,
  );
}

/// The last title the start of [file], a transcript, tells, in its first
/// [maxScan] bytes (S197): a long transcript's, whose end tells none in
/// what's read back of it. Null for none, or a file that can't be read.
Future<String?> titleAtStart(
  File file,
  TranscriptAdapter adapter, {
  int maxScan = titleHeadScan,
}) async {
  String? title;
  try {
    final raf = await file.open();
    try {
      await for (final line in linesFrom(
        raf,
        0,
        budget: ReadBudget(maxScan),
      )) {
        final text = line.text;
        if (text == null) continue;
        if (adapter.parse(text) case TitleEntry(title: final told)) {
          title = told;
        }
      }
    } finally {
      await raf.close();
    }
  } on FileSystemException {
    return null;
  }
  return title;
}

/// When the session of [files], newest last, began (S95): the first time
/// the newest tells, the `timestamp` Claude's and Codex's lines both carry,
/// a line the chat doesn't show included, as Codex's session metadata;
/// read from its start, no more than [maxScan] bytes; null for none.
Future<DateTime?> sessionStart(
  List<TranscriptFile> files, {
  int maxScan = 256 * 1024,
}) async {
  if (files.isEmpty) return null;
  final source = File(files.last.path);
  if (!await source.exists()) return null;
  final raf = await source.open();
  try {
    await for (final line in linesFrom(
      raf,
      0,
      budget: ReadBudget(maxScan),
    )) {
      final text = line.text;
      if (text == null) continue;
      if (jsonObject(text)?['timestamp'] case final String timestamp) {
        if (DateTime.tryParse(timestamp) case final at?) return at.toUtc();
      }
    }
  } finally {
    await raf.close();
  }
  return null;
}
