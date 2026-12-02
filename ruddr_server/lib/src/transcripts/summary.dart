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

  /// When the newest transcript was last written.
  DateTime? latestLineAt;

  /// When the newest item was written, whatever it draws (S152): a turn
  /// under way, after the newest turn's end.
  DateTime? latestItemAt;

  /// The call still running at the end, if its turn has not finished.
  ChatItem? runningCall;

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

  /// When the newest turn ended.
  DateTime? lastTurnEndedAt;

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

  /// The calls whose ends it read, by their ids, and whether it read a
  /// turn's end: what tells a call a read before found running has ended
  /// since (S301).
  final endedCalls = <String>{};
  var turnEndRead = false;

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
/// title and a message, knows what runs, the context, the newest turn's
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
/// ([titleAtStart]).
///
/// The running call is the newest call with no result since the turn's
/// last end, whatever ended after it, but one that runs no command (S58).
/// Every byte read counts against [maxScan], growing windows included: a
/// line that doesn't fit in what's left reads as too large, without its
/// text.
///
/// With [floors], where a read before reached in each transcript by its
/// path, it reads only what was written past there (S301; ChatRowRead),
/// and back from there only while a turn whose end it read may have
/// answered you: what it doesn't find, the read before told.
Future<TranscriptSummary> summarize(
  List<TranscriptFile> files,
  TranscriptAdapter adapter, {
  int maxScan = summaryScan,
  DateTime? answersReadTo,
  bool titled = true,
  String? session,
  Map<String, int> floors = const {},
}) async {
  final summary = TranscriptSummary();
  final ended = <String>{};
  final budget = ReadBudget(maxScan);
  final answered = AnsweredReader(readTo: answersReadTo);
  var turnEnded = false;
  // Whether [session]'s transcript told how it ends, or can't.
  var restRead = session == null || !files.any((file) => file.key == session);
  bool known() =>
      restRead &&
      (!titled || summary.title != null) &&
      summary.latestMessage != null &&
      (summary.runningCall != null || turnEnded) &&
      summary.contextRead &&
      (summary.contextModel != null || summary.contextWindow != null) &&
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
        final entry = inTranscript(adapter.parse(text), file.key);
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
          turnEnded = true;
          summary.turnEndRead = true;
          summary.lastTurnEndedAt ??= at;
        }
        switch (entry) {
          case TitleEntry(:final title) when titled:
            summary.title ??= title;
          case ContextEntry(:final reading):
            summary._read(reading);
          case CallEnded(:final callId):
            ended.add(callId);
            summary.endedCalls.add(callId);
          case ItemEntry(
            :final item,
            :final after,
            :final context,
            :final runsNoCommand,
            :final failure,
          ):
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
            // The calls after its first item, newer than it, the newest
            // first, as Antigravity's after its words (S259).
            for (final call in after.reversed) {
              if (call.kind == ChatItemKind.toolCall &&
                  call.running &&
                  !turnEnded &&
                  summary.runningCall == null &&
                  !ended.contains(call.toolCallId)) {
                summary.runningCall = call;
              }
            }
            switch (item.kind) {
              // A thread's message is its thread's (S94).
              case ChatItemKind.userText || ChatItemKind.assistantText
                  when !item.queued && file.takes(line.offset, entry):
                summary.latestMessage ??= item;
              case ChatItemKind.toolResult when item.toolCallId != null:
                ended.add(item.toolCallId!);
                summary.endedCalls.add(item.toolCallId!);
              case ChatItemKind.toolCall
                  when item.running &&
                      !runsNoCommand &&
                      !turnEnded &&
                      summary.runningCall == null &&
                      !ended.contains(item.toolCallId):
                summary.runningCall = item;
              default:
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
    // Only the newest transcript can still be running a call.
    turnEnded = true;
    answered.transcriptStart();
  }
  return read();
}

/// The title [file], a transcript, tells (S197): the newest [TitleEntry]
/// its end tells, read back up to [maxScan] bytes as [summarize] reads
/// it, else, when that read stopped short of its start, the last its start
/// tells ([titleAtStart]); null for none, or a file that can't be read.
Future<String?> titleOf(
  File file,
  TranscriptAdapter adapter, {
  int maxScan = summaryScan,
}) async {
  final budget = ReadBudget(maxScan);
  final RandomAccessFile raf;
  try {
    raf = await file.open();
  } on FileSystemException {
    return null;
  }
  var start = 0;
  try {
    final end = await FileTail.wholeToOf(file.path, budget: budget) ?? 0;
    start = end;
    await for (final line in linesBefore(raf, end, budget: budget)) {
      start = line.offset;
      final text = line.text;
      if (text == null) continue;
      if (adapter.parse(text) case TitleEntry(:final title)) return title;
    }
  } on FileSystemException {
    return null;
  } finally {
    await raf.close();
  }
  return start > 0 && budget.spent ? titleAtStart(file, adapter) : null;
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
