import 'package:command_server/src/generated/protocol.dart';
import 'package:command_server/src/transcripts/claude_adapter.dart';
import 'package:command_server/src/transcripts/codex_adapter.dart';
import 'package:command_server/src/transcripts/entry.dart';
import 'package:test/test.dart';

import 'support/fixtures.dart';

/// What another agent sends through hc, wrapped as `<hc from="…">…</hc>`,
/// reads as a message from that agent, never yours (SPEC §9.4), in the
/// probe sessions of fixtures/README.md.
void main() {
  /// The item among [items] whose text holds [word].
  ChatItem itemWith(List<ChatItem> items, String word) =>
      items.singleWhere((item) => item.text?.contains(word) ?? false);

  /// [item] as a message from another agent reads.
  (ChatItemKind, String?, String?, String?) sender(ChatItem item) =>
      (item.kind, item.fromTerminal, item.fromName, item.text);

  group('Given Claude\'s probe session of messages from other terminals,', () {
    late List<String> lines;

    setUpAll(() {
      lines = fixtureLines('claude/from_agents.jsonl');
    });

    group('when its transcript is read,', () {
      late List<TranscriptEntry> entries;
      late List<ChatItem> items;

      setUpAll(() {
        entries = lines.map(const ClaudeAdapter().parse).toList();
        items = itemsOf(entries);
      });

      test(
        'then the named terminal\'s message has its terminal, name and text.',
        () {
          expect(sender(itemWith(items, 'alpha.')), (
            ChatItemKind.fromAgent,
            't1',
            'probe-lead',
            'Reply with one word: alpha.',
          ));
        },
      );

      test(
        'then the unnamed terminal\'s message has its terminal only.',
        () {
          expect(sender(itemWith(items, 'beta.')), (
            ChatItemKind.fromAgent,
            't2',
            null,
            'Reply with one word: beta.',
          ));
        },
      );

      test(
        'then the message taken at the turn\'s end has its user-line id and is not queued.',
        () {
          final gamma = itemWith(items, 'gamma.');

          expect(
            (sender(gamma), gamma.id, gamma.queued),
            (
              (
                ChatItemKind.fromAgent,
                't2',
                null,
                'Also end your reply with the word gamma.',
              ),
              '194e4733-c955-41fe-8803-98d97d25cb6f',
              false,
            ),
          );
        },
      );

      test(
        'then the message taken mid-turn has its delivery id.',
        () {
          final delta = itemWith(items, 'delta.');

          expect(
            (sender(delta), delta.id),
            (
              (
                ChatItemKind.fromAgent,
                't1',
                'probe-lead',
                'Also end your reply with the word delta.',
              ),
              '3e1f2906-d1a2-454f-b5ee-4a7312e85cf3',
            ),
          );
        },
      );

      test(
        'then the long message has the text inside the recorded wrappers.',
        () {
          final epsilon = itemWith(items, 'epsilon.');
          final tides = List.filled(60, 'tide').join(' ');

          expect(sender(epsilon), (
            ChatItemKind.fromAgent,
            't2',
            null,
            'Reply with one word: epsilon. $tides $tides $tides $tides',
          ));
        },
      );

      test(
        'then the message on two lines keeps both.',
        () {
          expect(
            itemWith(items, 'zeta.').text,
            'Reply with one word:\nzeta.',
          );
        },
      );

      test(
        'then the message from a terminal with no status stays yours.',
        () {
          expect(
            sender(itemWith(items, 'plain.')),
            (ChatItemKind.userText, null, null, 'Reply with one word: plain.'),
          );
        },
      );

      test(
        'then both enqueued agent messages are identified as such.',
        () {
          expect(
            [
              for (final entry in entries.whereType<Enqueued>())
                (entry.text, entry.fromAgent),
            ],
            [
              (
                '<hc from="t2">Also end your reply with the word gamma.</hc>',
                true,
              ),
              (
                '<hc from="t1 probe-lead">Also end your reply with the word '
                    'delta.</hc>',
                true,
              ),
            ],
          );
        },
      );
    });
  });

  group('Given Codex\'s probe session of messages from other terminals,', () {
    late List<String> lines;

    setUpAll(() {
      lines = fixtureLines('codex/from_agents.jsonl');
    });

    group('when its transcript is read,', () {
      late List<ChatItem> items;

      setUpAll(() {
        items = itemsOf(
          lines.map(const CodexAdapter().parse).toList(),
        );
      });

      test(
        'then the named terminal\'s message has its terminal, name and text.',
        () {
          expect(sender(itemWith(items, 'alpha.')), (
            ChatItemKind.fromAgent,
            't1',
            'probe-lead',
            'Reply with one word: alpha.',
          ));
        },
      );

      test(
        'then the unnamed terminal\'s message has its terminal only.',
        () {
          expect(sender(itemWith(items, 'beta.')), (
            ChatItemKind.fromAgent,
            't2',
            null,
            'Reply with one word: beta.',
          ));
        },
      );

      test(
        'then both messages taken mid-turn have their item ids.',
        () {
          final gamma = itemWith(items, 'gamma.');
          final delta = itemWith(items, 'delta.');

          expect(
            [(sender(gamma), gamma.id), (sender(delta), delta.id)],
            [
              (
                (
                  ChatItemKind.fromAgent,
                  't2',
                  null,
                  'Also end your reply with the word gamma.',
                ),
                '01a1b7da-b0ca-77d2-9abf-5e7efddbebea',
              ),
              (
                (
                  ChatItemKind.fromAgent,
                  't1',
                  'probe-lead',
                  'Also end your reply with the word delta.',
                ),
                '01a1b7da-f72f-73c2-acb8-87743ce7dd7a',
              ),
            ],
          );
        },
      );

      test(
        'then the long message has the text inside the recorded wrappers.',
        () {
          final tides = List.filled(60, 'tide').join(' ');

          expect(sender(itemWith(items, 'epsilon.')), (
            ChatItemKind.fromAgent,
            't2',
            null,
            'Reply with one word: epsilon. $tides $tides $tides $tides',
          ));
        },
      );

      test(
        'then the message on two lines keeps both.',
        () {
          expect(
            itemWith(items, 'zeta.').text,
            'Reply with one word:\nzeta.',
          );
        },
      );

      test(
        'then the message from a terminal with no status stays yours.',
        () {
          expect(
            sender(itemWith(items, 'plain.')),
            (ChatItemKind.userText, null, null, 'Reply with one word: plain.'),
          );
        },
      );
    });
  });
}
