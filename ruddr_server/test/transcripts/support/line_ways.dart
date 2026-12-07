import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/codex/codex_adapter.dart';
import 'package:ruddr_server/src/codex/codex_reads.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/chat_tail.dart';
import 'package:ruddr_server/src/transcripts/line_machine.dart';
import 'package:ruddr_server/src/transcripts/pager.dart';
import 'package:ruddr_server/src/transcripts/thread_routing.dart';
import 'package:test/test.dart';

import '../../hc/support/waits.dart';
import 'fixtures.dart';

/// What names a chat's live line, as a test reads it (S336): its kind, its
/// text, the id of its item and whether that item runs, and its thread.
typedef Named = ({
  ChatStepKind kind,
  String? text,
  String? item,
  bool? running,
  int? thread,
});

/// [step] as a test reads it; null for none.
Named? namedOf(ChatStep? step) => switch (step) {
  null => null,
  ChatStep(:final kind, :final text, :final item, :final threadId) => (
    kind: kind,
    text: text,
    item: item?.id,
    running: item?.running,
    thread: threadId,
  ),
};

/// Its agent's words, [text].
Named words(String text, {int? thread}) => (
  kind: ChatStepKind.words,
  text: text,
  item: null,
  running: null,
  thread: thread,
);

/// The call [item] whose command is [text], running or not.
Named call(String? text, String item, {required bool running, int? thread}) => (
  kind: ChatStepKind.call,
  text: text,
  item: item,
  running: running,
  thread: thread,
);

/// The poll [poll], running or not, waiting on command [text].
Named waits(String text, String poll, {required bool running}) => (
  kind: ChatStepKind.waits,
  text: text,
  item: poll,
  running: running,
  thread: null,
);

/// Thinking or Working, by [kind].
Named before(ChatStepKind kind, {int? thread}) =>
    (kind: kind, text: null, item: null, running: null, thread: thread);

/// A call in a run, as a test reads its marks: its id, whether it runs,
/// whether it is no step, and the command it waits on.
typedef Marks = ({String id, bool running, bool? noStep, String? waitsOn});

Marks _marksOf(ChatItem item) => (
  id: item.id,
  running: item.running,
  noStep: item.noStep,
  waitsOn: item.waitsOn,
);

/// What names the line, each way a server reads a Codex rollout's lines
/// [given] then [then] (S336; chat.md, *One machine decides it*, 1): a tail
/// that follows the rollout from its start, live; one that starts at its
/// end once both are written, reading its open turn back; across a
/// restart, a new server's tail, its own record of the commands left
/// running read anew, that starts at the end of [given] and reads [then]
/// live; and through its newest page, whose lines one machine reads, the
/// record of the commands left running read whole and asked by the ids
/// they hold ([namedFromPage]). Then the calls the live tail leaves in the
/// run, those the restarted tail leaves in the run the newest page of
/// [given] drew as it started, and those the rollout's newest page draws,
/// each with its marks, oldest first, as an app from before reads them.
typedef Ways = ({
  ({Named? live, Named? readBack, Named? restart, Named? page}) named,
  List<Marks> liveRun,
  List<Marks> restartRun,
  List<Marks> page,
});

/// The four ways' [Ways] of a rollout of [given] then [then], read by
/// Codex's adapter (mechanics only), [threadIdOf] marking a message tagged
/// with a thread of the chat's as a server does (S94).
Future<Ways> waysOf(
  List<String> given,
  List<String> then, {
  int? Function(int number)? threadIdOf,
}) async {
  final folder = await scratchFolder();
  const codex = CodexAdapter();
  final adapter = threadIdOf == null ? codex : ThreadsMarked(codex, threadIdOf);

  ChatTail tailOn(String path) {
    final reader = CodexCommands(path);
    final tail = ChatTail(
      adapter: adapter,
      key: 'codex',
      path: path,
      threadIdOf: threadIdOf,
      ledgerOf: (_) => reader.ledger(),
    );
    addTearDown(tail.close);
    return tail;
  }

  // The newest page of the rollout at [path], with its record of the
  // commands left running read whole, as a server reads a page.
  Future<(TranscriptPage, CommandLedger?)> newestPageOf(String path) async {
    final ledger = await CodexCommands(path).ledger();
    final page = await TranscriptPager(adapter: adapter).page(
      [TranscriptFile(key: 'codex', path: path)],
      ledgerOf: (read) async => read == path ? ledger : null,
    );
    return (page, ledger);
  }

  // Live: from the rollout's start, as it's written.
  final livePath = '${folder.path}/live.jsonl';
  await File(livePath).writeAsString('');
  final live = tailOn(livePath);
  final events = tailEventsOf(live);
  await live.ready;
  await appendLines(livePath, [...given, ...then]);
  await until(
    () => events.whereType<TailWrote>().isNotEmpty,
    what: 'the live tail to read its rollout',
  );
  await live.caughtUp();

  // Read back: from its end, once it's all written.
  final backPath = '${folder.path}/back.jsonl';
  await writeLines(backPath, [...given, ...then]);
  final back = tailOn(backPath);
  await back.ready;

  // Across a restart: the next server starts at the end of what the last
  // one read, with a record of its own read anew, its app holding the
  // newest page of what that one read.
  final restartPath = '${folder.path}/restart.jsonl';
  await writeLines(restartPath, given);
  final (reopened, _) = await newestPageOf(restartPath);
  final after = tailOn(restartPath);
  final told = tailEventsOf(after);
  await after.ready;
  await appendLines(restartPath, then);
  if (then.isNotEmpty) {
    await until(
      () => told.whereType<TailWrote>().isNotEmpty,
      what: 'the restarted tail to read on',
    );
  }
  await after.caughtUp();

  // The page: the newest, with the rollout's record of the commands left
  // running read whole.
  final (page, ledger) = await newestPageOf(backPath);
  final fromPage = await namedFromPage(
    backPath,
    from: page.before?.offset ?? 0,
    ledger: ledger,
    threadIdOf: threadIdOf,
  );

  // The run an app holds: [drawn], then what the tail told, in order.
  Iterable<ChatItem> runOf(List<ChatItem> drawn, List<TailEvent> told) {
    final run = {for (final item in drawn) item.id: item};
    for (final event in told.whereType<TailItems>()) {
      for (final item in [...event.items, ...event.ended]) {
        run[item.id] = item;
      }
      event.removedIds.forEach(run.remove);
    }
    return run.values;
  }

  bool isCall(ChatItem item) => item.kind == ChatItemKind.toolCall;
  return (
    named: (
      live: namedOf(live.step),
      readBack: namedOf(back.step),
      restart: namedOf(after.step),
      page: fromPage,
    ),
    liveRun: [
      for (final item in runOf(const [], events))
        if (isCall(item)) _marksOf(item),
    ],
    restartRun: [
      for (final item in runOf(reopened.items, told))
        if (isCall(item)) _marksOf(item),
    ],
    page: [
      for (final item in page.items)
        if (isCall(item)) _marksOf(item),
    ],
  );
}

/// [named], each way alike.
({Named? live, Named? readBack, Named? restart, Named? page}) everyWay(
  Named? named,
) => (live: named, readBack: named, restart: named, page: named);

/// What names the line through a page of the Codex rollout at [path], its
/// lines from offset [from] on (S336; chat.md, *One machine decides it*,
/// 1 and 2): a tail reads those lines alone, each at its place, its
/// [ledger], the rollout's record of the commands left running read whole
/// unless given, asked by the ids they hold, never fed (mechanics only).
Future<Named?> namedFromPage(
  String path, {
  required int from,
  CommandLedger? ledger,
  int? Function(int number)? threadIdOf,
}) async {
  final record = ledger ?? (await CodexCommands(path).ledger())!;
  const codex = CodexAdapter();
  final adapter = threadIdOf == null ? codex : ThreadsMarked(codex, threadIdOf);
  final bytes = await File(path).readAsBytes();
  final pagePath = '${(await scratchFolder()).path}/page.jsonl';
  await File(pagePath).writeAsString('');
  final tail = ChatTail(
    adapter: adapter,
    key: 'codex',
    path: pagePath,
    threadIdOf: threadIdOf,
    ledgerOf: (_) async => record,
  );
  addTearDown(tail.close);
  final events = tailEventsOf(tail);
  await tail.ready;
  // What comes before the page, a blank line as long, keeps each of its
  // lines at its place in the rollout.
  await File(pagePath).writeAsBytes([
    if (from > 0) ...[...List.filled(from - 1, 0x20), 0x0a],
    ...bytes.sublist(from),
  ], mode: FileMode.append);
  await until(
    () => events.whereType<TailWrote>().isNotEmpty,
    what: 'the page\'s tail to read its lines',
  );
  await tail.caughtUp();
  return namedOf(tail.step);
}

/// A scratch Codex rollout of [lines], and where each line starts in it.
Future<({String path, List<int> starts})> rolloutOf(List<String> lines) async {
  final path = '${(await scratchFolder()).path}/rollout.jsonl';
  await writeLines(path, lines);
  final starts = <int>[];
  var at = 0;
  for (final line in lines) {
    starts.add(at);
    at += utf8.encode(line).length + 1;
  }
  return (path: path, starts: starts);
}

/// The items of the newest page of the Codex rollout at [path], its lines
/// from [from] to [to] alone, read in windows of [window] bytes and
/// [lookAhead] bytes past its end, with its record of the commands left
/// running read whole, as a server reads a page (mechanics only).
Future<List<ChatItem>> pageAt(
  String path, {
  int from = 0,
  int? to,
  int window = 1024 * 1024,
  int lookAhead = 256 * 1024,
}) async {
  final ledger = await CodexCommands(path).ledger();
  final pager = TranscriptPager(
    adapter: const CodexAdapter(),
    window: window,
    firstWindow: window,
    lookAhead: lookAhead,
  );
  final page = await pager.page(
    [TranscriptFile(key: 'codex', path: path, from: from, to: to)],
    ledgerOf: (read) async => read == path ? ledger : null,
  );
  return page.items;
}
