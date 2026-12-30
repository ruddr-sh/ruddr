import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/adapter.dart';
import 'package:ruddr_server/src/transcripts/chat_tail.dart';
import 'package:ruddr_server/src/transcripts/page_lead.dart'
    show FoldStep, ThreadFold;
import 'package:ruddr_server/src/transcripts/pager.dart';
import 'package:ruddr_server/src/transcripts/whose_turns.dart' show jobsLeftAt;
import 'package:test/test.dart';

import '../../integration/test_tools/serverpod_test_tools.dart';
import 'agent_moves.dart';
import 'fixtures.dart';

/// When the chats of these tests are made: before any line of theirs.
final _madeAt = DateTime.utc(2026, 12);

/// A chat of [agent]'s whose one transcript is [lines], [recorded] Ruddr's own
/// lines among them, its pages of two items at least, its map kept in the folder
/// [maps] when given.
Future<AgentMoves> chatHolding(
  TestSessionBuilder sessionBuilder,
  AgentKind agent,
  List<String> lines, {
  List<ChatItem> recorded = const [],
  String? maps,
}) async {
  final moves = await AgentMoves.start(
    sessionBuilder,
    agent: agent,
    createdAt: _madeAt,
    maps: maps,
    recordedLines: (_) => recorded,
    pager: (adapter) =>
        TranscriptPager(adapter: adapter, window: 512, minItems: 2),
  );
  await moves.writes('s-1', lines);
  await moves.labels(
    agent,
    's-1',
    source: 'startup',
    at: _madeAt.add(const Duration(days: 1)),
  );
  return moves;
}

/// The bubbles the thread draws of [moves]' chat, oldest first, by their words:
/// each page of its history folded from where it says the turns stand, by its
/// map's pieces where [pieces].
Future<List<String?>> bubblesOf(
  AgentMoves moves, {
  required bool pieces,
}) async {
  final bubbles = <String?>[];
  String? before;
  do {
    final page = await moves.service.page(
      moves.chat.id!,
      before: before,
      pieces: pieces,
    );
    final fold = ThreadFold.at(
      page.lead,
      fromStart: page.before == null,
      createdAt: _madeAt,
    );
    bubbles.insertAll(0, _bubblesIn(fold, page.items));
    before = page.before;
  } while (before != null);
  return bubbles;
}

/// The bubbles the thread draws of [lines] as their chat's tail tells them, once
/// they're written after those it [held] as it started, oldest first, by their
/// words.
Future<List<String?>> bubblesTold(
  TranscriptAdapter adapter,
  List<String> lines, {
  List<String> held = const [],
}) async {
  final path = '${(await scratchFolder()).path}/told.jsonl';
  await writeLines(path, held);
  final tail = ChatTail(
    adapter: adapter,
    key: 'told',
    path: path,
    typedByRuddr: typedThroughHc,
    jobsLeft: (path, start, {required ended}) =>
        jobsLeftAt(path, start, adapter, since: _madeAt, ended: ended),
  );
  final told = await itemsToldBy(tail);
  await appendLines(path, lines);
  await tail.caughtUp();
  return _bubblesIn(ThreadFold(createdAt: _madeAt), told.values);
}

/// The item [id] as a server that starts now on [moves]' chat tells it, once
/// [lines] are written after those the chat holds; the oldest wake its agent waits
/// for then was asked for at [waitsSince], null for none.
Future<ChatItem?> toldByNextStart(
  AgentMoves moves,
  List<String> lines, {
  required String id,
  required DateTime? waitsSince,
}) async {
  final started = moves.startedNow()..wakesSince = (_) => waitsSince;
  final tail = (await started.follow(moves.chat.id!))!;
  final told = await itemsToldBy(tail);
  await moves.writes('s-1', lines);
  await tail.caughtUp();
  return told[id];
}

/// The items [tail] tells, each as it told it last, by their ids, once it's ready;
/// it closes after the test or group (mechanics only).
Future<Map<String, ChatItem>> itemsToldBy(ChatTail tail) async {
  final told = <String, ChatItem>{};
  final subscription = tail.events.listen((event) {
    if (event case TailItems(:final items)) {
      for (final item in items) {
        told[item.id] = item;
      }
    }
  });
  addTearDown(() async {
    await subscription.cancel();
    await tail.close();
  });
  await tail.ready;
  return told;
}

/// How many messages [moves]' chat's map counts, read now.
Future<int> messagesIn(AgentMoves moves) async =>
    countedIn(await moves.service.map(moves.chat.id!));

/// How many messages [map] counts.
int countedIn(ChatMap map) =>
    map.stretches.fold<int>(0, (sum, each) => sum + each.messages);

List<String?> _bubblesIn(ThreadFold fold, Iterable<ChatItem> items) => [
  for (final item in items)
    if (fold.take(item) == FoldStep.bubble) item.text,
];
