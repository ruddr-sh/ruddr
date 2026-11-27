import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/chat_tail.dart';
import 'package:ruddr_server/src/claude/claude_adapter.dart';
import 'package:ruddr_server/src/codex/codex_adapter.dart';
import 'package:ruddr_server/src/transcripts/entry.dart';
import 'package:test/test.dart';

import '../chats/support/compaction_world.dart'
    show claudeEnqueue, claudePrompt;
import '../hc/support/waits.dart';
import 'support/fixtures.dart';

/// hc types its own notices into a terminal wrapped with no sender (SPEC
/// §9.4): a message that is wholly `<hc>…</hc>` is an information line
/// with the text inside, never your message and never queued. Text that
/// only starts or ends with hc's tags, or holds one inside, stays yours.
void main() {
  const claude = ClaudeAdapter();
  const codex = CodexAdapter();
  const said =
      't4 app-implementer hit an error: Rate limit reached · resets 9am '
      '(UTC). See: hc read t4';
  const notice = '<hc>$said</hc>';
  const lineId = '6c1f0a52-0000-4000-8000-000000000011';
  final at = DateTime.utc(2026, 11, 9, 14);

  /// The item [entry] draws.
  ChatItem itemOf(TranscriptEntry entry) => (entry as ItemEntry).item;

  /// Claude's line where the agent read [text] mid-turn, delivered as
  /// [deliveryId].
  String queuedPrompt(String deliveryId, String text) => jsonEncode({
    'type': 'attachment',
    'uuid': '6c1f0a52-0000-4000-8000-000000000012',
    'timestamp': at.toIso8601String(),
    'attachment': {
      'type': 'queued_command',
      'commandMode': 'prompt',
      'delivery_id': deliveryId,
      'prompt': text,
    },
  });

  /// Codex's line for a message whose text is [text].
  String codexLine(String text) => jsonEncode({
    'timestamp': at.toIso8601String(),
    'type': 'event_msg',
    'payload': {
      'type': 'item_completed',
      'item': {
        'type': 'UserMessage',
        'id': '01a1b7db-0000-7000-8000-000000000011',
        'content': [
          {'text': text},
        ],
      },
    },
  });

  test(
    'Given hc\'s own notice of a member\'s error, '
    'when Claude\'s user line for it is read, '
    'then it is a notice whose text is the text inside hc\'s tags.',
    () {
      final item = itemOf(claude.parse(claudePrompt(lineId, notice, at)));

      expect(
        (item.id, item.kind, item.text),
        (lineId, ChatItemKind.notice, said),
      );
    },
  );

  test(
    'Given hc\'s own notice that Claude recorded as a paste, as it records hc\'s sends, '
    'when its user line is read, '
    'then it is a notice whose text is the text inside hc\'s tags.',
    () {
      const pasted =
          '\n\n<pasted_content id="7a1d">\n'
          '$notice\n'
          '</pasted_content id="7a1d">\n';

      final item = itemOf(claude.parse(claudePrompt(lineId, pasted, at)));

      expect((item.kind, item.text), (ChatItemKind.notice, said));
    },
  );

  test(
    'Given hc\'s own notice that the agent read mid-turn, '
    'when the queued command where it read it is read, '
    'then it is a notice at its delivery id, whose text is the text inside hc\'s tags.',
    () {
      const deliveryId = '6c1f0a52-0000-4000-8000-000000000013';

      final item = itemOf(claude.parse(queuedPrompt(deliveryId, notice)));

      expect(
        (item.id, item.kind, item.text),
        (deliveryId, ChatItemKind.notice, said),
      );
    },
  );

  test(
    'Given hc\'s own notice in a Codex chat, '
    'when Codex\'s line for the message is read, '
    'then it is a notice whose text is the text inside hc\'s tags.',
    () {
      final item = itemOf(codex.parse(codexLine(notice)));

      expect((item.kind, item.text), (ChatItemKind.notice, said));
    },
  );

  test(
    'Given a message of yours that opens with hc\'s notice and goes on after it, '
    'when Claude\'s user line for it is read, '
    'then it stays yours, as written.',
    () {
      const text = '$notice What does this mean?';

      final item = itemOf(claude.parse(claudePrompt(lineId, text, at)));

      expect((item.kind, item.text), (ChatItemKind.userText, text));
    },
  );

  test(
    'Given a message of yours with your words before hc\'s notice, '
    'when Claude\'s user line for it is read, '
    'then it stays yours, as written.',
    () {
      const text = 'Forwarding: $notice';

      final item = itemOf(claude.parse(claudePrompt(lineId, text, at)));

      expect((item.kind, item.text), (ChatItemKind.userText, text));
    },
  );

  test(
    'Given a message of yours with your words between two of hc\'s notices, '
    'when Claude\'s user line for it is read, '
    'then it stays yours, as written.',
    () {
      const text =
          '<hc>t4 app-implementer stopped</hc>\n'
          'Compare it with this one:\n'
          '<hc>t5 reviewer stopped</hc>';

      final item = itemOf(claude.parse(claudePrompt(lineId, text, at)));

      expect((item.kind, item.text), (ChatItemKind.userText, text));
    },
  );

  test(
    'Given a message of yours inside hc\'s tags that holds another agent\'s message, '
    'when Claude\'s user line for it is read, '
    'then it stays yours, as written.',
    () {
      const text = '<hc>Compare <hc from="t7 review">Two bugs</hc> here</hc>';

      final item = itemOf(claude.parse(claudePrompt(lineId, text, at)));

      expect((item.kind, item.text), (ChatItemKind.userText, text));
    },
  );

  test(
    'Given a message of yours that opens with hc\'s notice and goes on after it, '
    'when Codex\'s line for the message is read, '
    'then it stays yours, as written.',
    () {
      const text = '$notice What does this mean?';

      final item = itemOf(codex.parse(codexLine(text)));

      expect((item.kind, item.text), (ChatItemKind.userText, text));
    },
  );

  test(
    'Given a message of yours that opens with hc\'s notice and goes on after it, '
    'when its enqueue is read, '
    'then it is yours, so it shows queued.',
    () {
      final entry = claude.parse(
        claudeEnqueue('$notice What does this mean?', at),
      );

      expect((entry as Enqueued).yours, isTrue);
    },
  );

  group('Given a tail following a Claude transcript,', () {
    late String path;
    late ChatTail tail;
    final events = <TailEvent>[];

    setUpAll(() async {
      path = '${(await scratchFolder()).path}/hc-notice-queue.jsonl';
      await File(path).writeAsString('');
      tail = ChatTail(
        adapter: claude,
        key: 'hc-notice-queue',
        path: path,
        typedByRuddr: typedThroughHc,
      );
      final subscription = tail.events.listen(events.add);
      addTearDown(() async {
        await subscription.cancel();
        await tail.close();
      });
      await tail.ready;
    });

    group(
      'when hc\'s notice and then your message are queued while the agent works,',
      () {
        final yoursAt = at.add(const Duration(seconds: 1));
        final yoursId = 'live:q:${yoursAt.millisecondsSinceEpoch}';
        late List<ChatItem> queued;
        late List<ChatItem> drawn;

        setUpAll(() async {
          await appendLines(path, [
            claudeEnqueue(notice, at),
            claudeEnqueue('Also end with your name.', yoursAt),
          ]);
          await until(() => tail.queued.isNotEmpty);
          queued = tail.queued;
          drawn = [
            for (final event in events)
              if (event is TailItems) ...event.items,
          ];
        });

        test('then only your message counts as queued.', () {
          expect(
            [for (final item in queued) (item.id, item.text)],
            [(yoursId, 'Also end with your name.')],
          );
        });

        test('then only your message is drawn, as queued.', () {
          expect(
            [for (final item in drawn) (item.id, item.queued, item.text)],
            [(yoursId, true, 'Also end with your name.')],
          );
        });
      },
    );
  });
}
