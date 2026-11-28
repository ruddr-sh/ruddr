import 'dart:math';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/page_lead.dart';
import 'package:test/test.dart';

/// A page's lead (S74) against entriesOf's own rules (thread.dart), read
/// forward over made-up histories: the lead read back from before a page is
/// what entriesOf holds as it reaches the page's first item, and entriesOf
/// seeded with it reads the page's turns as it does with all before it.
void main() {
  test(
    'Given 3000 made-up histories of a chat\'s items, seeded with 74, some of a chat made partway through, '
    'when each is split into a page of up to 5 items at every item, '
    'then the lead read back from before each page is what entriesOf holds at its first item, '
    'given or not whose turn it is, and seeded with it entriesOf reads the page\'s turns as with all before it.',
    () {
      final random = Random(74);
      for (var history = 0; history < 3000; history++) {
        final items = _history(random);
        final createdAt = random.nextInt(4) == 0
            ? _at(random.nextInt(items.length + 1))
            : null;
        for (var split = 0; split <= items.length; split++) {
          final page = items.sublist(split, min(split + 5, items.length));
          final reason =
              'history $history, split at $split: '
              '${[for (final item in items) _shown(item)].join(', ')}';
          final whole = _Thread(createdAt);
          final before = [
            for (final item in items.take(split)) whole.take(item),
          ];
          final held = before.lastOrNull ?? _Thread(createdAt).now;
          final named = {
            for (final item in page)
              if (item.kind == ChatItemKind.notice &&
                  !item.id.startsWith('live:'))
                ?item.toolCallId,
          };

          final lead = _leadBefore(items, split, page, createdAt);
          final given = _leadBefore(
            items,
            split,
            page,
            createdAt,
            yours: held.yours,
          );

          final expected = {
            'yours': held.yours,
            'turnEnded': held.turnEnded,
            'yourCalls': {
              for (final call in held.yourCalls)
                if (named.contains(call)) call,
            },
          };
          expect(_named(lead), expected, reason: reason);
          expect(_named(given), expected, reason: reason);
          final seeded = _Thread(
            createdAt,
            yours: lead.yours,
            turnEnded: lead.turnEnded,
            yourCalls: lead.yourCalls,
          );
          expect(
            [for (final item in page) seeded.take(item).yours],
            [for (final item in page) whole.take(item).yours],
            reason: reason,
          );
        }
      }
    },
  );
}

/// The lead of [page], which begins at [split] in [items], read back from
/// the item before it, given whose turn it is when [yours] is.
ChatPageLead _leadBefore(
  List<ChatItem> items,
  int split,
  List<ChatItem> page,
  DateTime? createdAt, {
  bool? yours,
}) {
  final reader = LeadReader(page, createdAt: createdAt, yours: yours);
  for (final item in items.take(split).toList().reversed) {
    if (reader.take(item) case final lead?) return lead;
  }
  return reader.atStart();
}

/// [lead] by entriesOf's names.
Map<String, Object> _named(ChatPageLead lead) => {
  'yours': lead.yours,
  'turnEnded': lead.turnEnded,
  'yourCalls': {...lead.yourCalls},
};

/// What entriesOf holds as it reads a chat's items forward from the chat's
/// start (thread.dart, entriesOf), as the app draws each item (wire.dart,
/// itemOf).
final class _Thread {
  _Thread(
    this.createdAt, {
    this.yours = true,
    this.turnEnded = true,
    Iterable<String> yourCalls = const [],
  }) : yourCalls = {...yourCalls};

  final DateTime? createdAt;
  bool yours;
  bool turnEnded;
  final Set<String> yourCalls;

  ({bool yours, bool turnEnded, Set<String> yourCalls}) get now =>
      (yours: yours, turnEnded: turnEnded, yourCalls: {...yourCalls});

  /// Reads [item], and returns what it holds after it.
  ({bool yours, bool turnEnded, Set<String> yourCalls}) take(ChatItem item) {
    switch (item.kind) {
      case ChatItemKind.userText when !item.queued:
        yours = true;
        turnEnded = false;
      case ChatItemKind.assistantText:
        turnEnded = true;
      // Ruddr's resume starts a turn of Ruddr's, never yours (A165).
      case ChatItemKind.notice
          when item.ruddrResume == true && !item.id.startsWith('live:'):
        yours = false;
        turnEnded = false;
      case ChatItemKind.fromAgent:
      case ChatItemKind.notice when !item.id.startsWith('live:'):
      case ChatItemKind.decisionLine
          when item.decisionId != null &&
              (item.entry?.kind == DecisionEntryKind.note ||
                  item.entry?.kind == DecisionEntryKind.answer):
      case ChatItemKind.pageLine
          when item.pageId != null &&
              (item.pageEntry?.kind == PageEntryKind.note ||
                  item.pageEntry?.kind == PageEntryKind.write):
        if (turnEnded) {
          yours =
              (createdAt != null && item.at.isBefore(createdAt!)) ||
              (item.kind == ChatItemKind.notice &&
                  yourCalls.contains(item.toolCallId));
        }
        turnEnded = false;
      case ChatItemKind.toolCall:
        turnEnded = false;
        if (item.toolCallId case final call? when yours) yourCalls.add(call);
      case ChatItemKind.artifact ||
          ChatItemKind.startedAgent ||
          ChatItemKind.toAgent ||
          ChatItemKind.madeWorktree:
        turnEnded = false;
      case ChatItemKind.stateUpdated || ChatItemKind.stateDropped
          when item.stateBlock != null:
        turnEnded = false;
      default:
    }
    return now;
  }
}

/// [minute] minutes past 10:00.
DateTime _at(int minute) => DateTime.utc(2026, 11, 11, 10, minute);

/// A made-up history of up to 30 items, a minute apart: words, calls,
/// messages of yours and of other agents, notices of jobs that name earlier
/// calls, unknown ones or none, Ruddr's resumes, notes and patches on a
/// decision, notes on a page, and what changes no turn.
List<ChatItem> _history(Random random) {
  final items = <ChatItem>[];
  final calls = <String>[];
  final length = 1 + random.nextInt(30);
  for (var i = 0; i < length; i++) {
    final at = _at(i);
    final id = 'item-$i';
    ChatItem item(
      ChatItemKind kind, {
      String? toolCallId,
      bool queued = false,
    }) => ChatItem(
      id: id,
      kind: kind,
      toolCallId: toolCallId,
      truncated: false,
      running: false,
      queued: queued,
      at: at,
    );
    items.add(switch (random.nextInt(20)) {
      0 || 1 => item(ChatItemKind.userText),
      2 => item(ChatItemKind.userText, queued: true),
      3 || 4 || 5 => item(ChatItemKind.assistantText),
      6 || 7 => item(ChatItemKind.fromAgent),
      8 || 9 => item(
        ChatItemKind.notice,
        toolCallId: switch (random.nextInt(5)) {
          0 => null,
          1 => 'call-gone',
          _ when calls.isEmpty => null,
          _ => calls[random.nextInt(calls.length)],
        },
      ),
      10 when random.nextBool() => ChatItem(
        id: 'live:bring:$i',
        kind: ChatItemKind.notice,
        truncated: false,
        running: false,
        queued: false,
        at: at,
      ),
      10 => item(ChatItemKind.notice).copyWith(ruddrResume: true),
      11 => item(ChatItemKind.decisionLine).copyWith(
        decisionId: 7,
        entry: DecisionEntry(
          kind: random.nextBool()
              ? DecisionEntryKind.note
              : DecisionEntryKind.patch,
          at: at,
        ),
      ),
      12 => item(ChatItemKind.pageLine).copyWith(
        pageId: 3,
        pageEntry: PageEntry(
          kind: random.nextBool() ? PageEntryKind.write : PageEntryKind.version,
          at: at,
        ),
      ),
      13 || 14 || 15 => () {
        calls.add('call-$i');
        return item(ChatItemKind.toolCall, toolCallId: 'call-$i');
      }(),
      16 => item(ChatItemKind.startedAgent),
      17 => item(
        ChatItemKind.stateUpdated,
      ).copyWith(stateBlock: random.nextBool() ? 's24' : null),
      _ => item(
        [
          ChatItemKind.thinking,
          ChatItemKind.toolResult,
          ChatItemKind.compaction,
          ChatItemKind.approval,
          ChatItemKind.tooLarge,
        ][random.nextInt(5)],
      ),
    });
  }
  return items;
}

/// [item], short, for a failure's reason.
String _shown(ChatItem item) => switch (item.kind) {
  ChatItemKind.notice when item.ruddrResume == true => 'resume',
  ChatItemKind.notice => 'notice(${item.id}, ${item.toolCallId})',
  ChatItemKind.toolCall => 'call(${item.toolCallId})',
  ChatItemKind.userText => item.queued ? 'queued' : 'yours',
  ChatItemKind.decisionLine => 'decision(${item.entry?.kind.name})',
  ChatItemKind.pageLine => 'page(${item.pageEntry?.kind.name})',
  ChatItemKind.stateUpdated => 'state(${item.stateBlock})',
  final kind => kind.name,
};
