import 'dart:convert';

import 'package:ruddr_server/src/antigravity/antigravity_adapter.dart';
import 'package:ruddr_server/src/claude/claude_adapter.dart';
import 'package:ruddr_server/src/codex/codex_adapter.dart';
import 'package:ruddr_server/src/decisions/ask_sent.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/grok/grok_adapter.dart';
import 'package:ruddr_server/src/transcripts/adapter.dart';
import 'package:ruddr_server/src/transcripts/entry.dart';
import 'package:ruddr_server/src/transcripts/sent_form.dart';
import 'package:ruddr_server/src/transcripts/thread_routing.dart';
import 'package:test/test.dart';

import '../chats/support/compaction_world.dart'
    show claudeEnqueue, claudeImagePrompt, claudePrompt, codexPrompt;
import '../chats/support/relaunch_fixtures.dart' show antigravityStep;

/// An ask you send an agent from a review's or an issue's sheet reads as
/// your own words alone in its chat, on each agent, and as nothing where you
/// wrote none (S900): the address, your notes and the ask as its box came
/// went with it as a note of the server's. Either way the turn it starts is
/// yours, by that note's tag, where the server's other notes start a turn that
/// is nobody's. A review asked for before S900, all of it plain words, stays
/// as it was drawn.
void main() {
  final at = DateTime.utc(2026, 12, 28, 19);
  const url = 'https://github.com/acme/harbor/pull/11';
  const asItCame =
      'Review #11: read its change, then leave your notes on its lines.';
  const note = 'pr-harbor-11 note n1 on lib/dock.dart:1 · “Too long”';

  /// [ask], as a box that came with [asItCame] held it, sent with PR #11's
  /// address and your note, as the server types it (mechanics only).
  String asked(String ask) {
    final (:yours, :after) = askSent(
      ask,
      boxes: {asItCame},
      rest: [url, note],
    );
    return '$yours$after';
  }

  /// What each of the four agents' readers makes of [text], taken by its
  /// agent: the words it draws as your message, null for nothing, and whether
  /// the turn it starts is yours (mechanics only).
  Map<AgentKind, ({String? draws, bool yours})> readOf(String text) => {
    for (final (kind, entry) in [
      (
        AgentKind.claude,
        const ClaudeAdapter().parse(claudePrompt('p1', text, at)),
      ),
      (
        AgentKind.codex,
        const CodexAdapter().parse(codexPrompt('p1', text, at)),
      ),
      (
        AgentKind.antigravity,
        const AntigravityAdapter().parse(
          antigravityStep(0, 'USER_INPUT', at, content: text),
        ),
      ),
      (
        AgentKind.grok,
        const GrokAdapter().parse(
          jsonEncode({
            'type': 'userText',
            'id': 'turn-1',
            'at': at.toIso8601String(),
            'text': text,
          }),
        ),
      ),
    ])
      kind: (
        draws: switch (entry) {
          ItemEntry(:final item) when item.kind == ChatItemKind.userText =>
            item.text,
          _ => null,
        },
        yours: startsYours(entry),
      ),
  };

  test(
    'Given "Look at the moorings" asked of an agent with a PR\'s address and your note, '
    'when each agent\'s line of it is read, '
    'then it draws "Look at the moorings" alone, and starts a turn of yours.',
    () {
      final read = readOf(asked('Look at the moorings'));

      expect(read, {
        AgentKind.claude: (draws: 'Look at the moorings', yours: true),
        AgentKind.codex: (draws: 'Look at the moorings', yours: true),
        AgentKind.antigravity: (draws: 'Look at the moorings', yours: true),
        AgentKind.grok: (draws: 'Look at the moorings', yours: true),
      });
    },
  );

  test(
    'Given the words a review\'s ask came with, sent with a PR\'s address and your note, '
    'when each agent\'s line of it is read, '
    'then it draws nothing, and starts a turn of yours.',
    () {
      final read = readOf(asked(asItCame));

      expect(read, {
        AgentKind.claude: (draws: null, yours: true),
        AgentKind.codex: (draws: null, yours: true),
        AgentKind.antigravity: (draws: null, yours: true),
        AgentKind.grok: (draws: null, yours: true),
      });
    },
  );

  test(
    'Given a unit\'s step, which Ruddr types with nothing pressed, '
    'when each agent\'s line of it is read, '
    'then it draws nothing, and starts no turn of yours.',
    () {
      final read = readOf(typedNote(['unit S1 is yours']));

      expect(read, {
        AgentKind.claude: (draws: null, yours: false),
        AgentKind.codex: (draws: null, yours: false),
        AgentKind.antigravity: (draws: null, yours: false),
        AgentKind.grok: (draws: null, yours: false),
      });
    },
  );

  test(
    'Given the words a review\'s ask came with, sent to Claude, your note with an image, '
    'when its line is read, the image attached, '
    'then it draws nothing, starts a turn of yours, and proves what was typed.',
    () {
      final typed = asked(asItCame);

      final entry = const ClaudeAdapter().parse(
        claudeImagePrompt('p1', '[Image #1] $typed', at, images: 1),
      );

      expect(
        (
          kind: (entry as ItemEntry).item.kind,
          yours: startsYours(entry),
          proved: noteLinesOf(entry).single.text,
        ),
        (kind: ChatItemKind.yourAsk, yours: true, proved: typed),
      );
    },
  );

  test(
    'Given the words a review\'s ask came with, joined in Claude\'s box to the reviewer\'s mail before it, '
    'when their line is read, '
    'then it starts a turn of yours, and draws the mail.',
    () {
      final entry = const ClaudeAdapter().parse(
        claudePrompt(
          'p1',
          '<hc from="t9 reviewer">The parser is reviewed.</hc>${asked(asItCame)}',
          at,
        ),
      );

      expect(
        (
          yours: startsYours(entry),
          drawn: (entry as ItemEntry).after.single.text,
        ),
        (yours: true, drawn: 'The parser is reviewed.'),
      );
    },
  );

  test(
    'Given an agent at work on your message in a thread, '
    'when a review\'s ask as its box came goes in meanwhile, '
    'then what the agent says next is the chat\'s, no longer the thread\'s.',
    () {
      ChatItem item(ChatItemKind kind, String id, {int? threadId}) => ChatItem(
        id: id,
        kind: kind,
        threadId: threadId,
        truncated: false,
        running: false,
        queued: false,
        at: at,
      );
      final routing = ThreadRouting()
        ..take(item(ChatItemKind.userText, 'p1', threadId: 4), 0);

      routing.take(item(ChatItemKind.yourAsk, 'p2'), 100);
      final said = routing.take(item(ChatItemKind.assistantText, 'r1'), 200);

      expect(said.threadId, isNull);
    },
  );

  test(
    'Given a review asked for before, its ask, its address and your note all in plain words, '
    'when each agent\'s line of it is read, '
    'then it draws them all, as it did, and starts a turn of yours.',
    () {
      const before = 'Look at the moorings\n\n$url\n\n$note';

      final read = readOf(before);

      expect(read, {
        AgentKind.claude: (draws: before, yours: true),
        AgentKind.codex: (draws: before, yours: true),
        AgentKind.antigravity: (draws: before, yours: true),
        AgentKind.grok: (draws: before, yours: true),
      });
    },
  );

  test(
    'Given "Look at the moorings" asked of Claude at work, '
    'when its enqueue is read, '
    'then "Look at the moorings" alone shows queued.',
    () {
      final entry = const ClaudeAdapter().parse(
        claudeEnqueue(asked('Look at the moorings'), at),
      );

      expect(
        entry,
        isA<Enqueued>().having(
          (it) => it.yourWords,
          'what shows',
          'Look at the moorings',
        ),
      );
    },
  );

  test(
    'Given "Look at the moorings" asked of Claude, your note with an image, '
    'when its line is read, the image attached, '
    'then it draws "Look at the moorings" with no image.',
    () {
      final entry = const ClaudeAdapter().parse(
        claudeImagePrompt(
          'p1',
          '[Image #1] ${asked('Look at the moorings')}',
          at,
          images: 1,
        ),
      );

      expect(
        entry,
        isA<ItemEntry>()
            .having((it) => it.item.text, 'its words', 'Look at the moorings')
            .having(
              (it) => it.item.images,
              'its images',
              anyOf(isNull, isEmpty),
            ),
      );
    },
  );

  test(
    'Given "Look at the moorings" asked of an agent with a PR\'s address and your note, '
    'when what was typed is compared with its line, '
    'then both are known by "Look at the moorings".',
    () {
      final typed = asked('Look at the moorings');

      final entry = const CodexAdapter().parse(codexPrompt('p1', typed, at));

      expect(
        (
          typed: lineForm(typedWords(typed)),
          read: lineForm(takenWords((entry as ItemEntry).item)!),
        ),
        (typed: 'Look at the moorings', read: 'Look at the moorings'),
      );
    },
  );
}
