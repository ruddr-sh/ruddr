import 'dart:convert';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/claude_adapter.dart';
import 'package:ruddr_server/src/transcripts/entry.dart';
import 'package:test/test.dart';

import 'support/fixtures.dart';

/// A message another Claude session sends with its SendMessage tool reads
/// as a message from that agent, never yours, at rest or taken while the
/// agent worked (S88), and this agent's own send as a message to it, in
/// place of its tool's card (S49; peer.md, S49's answers), in the probe
/// sessions of fixtures/README.md.
void main() {
  const claude = ClaudeAdapter();

  /// The entries among [entries] that draw an item of [kind].
  List<ItemEntry> drawing(List<TranscriptEntry> entries, ChatItemKind kind) => [
    for (final entry in entries)
      if (entry is ItemEntry && entry.item.kind == kind) entry,
  ];

  group(
    'Given the receiver\'s probe session: s49-sender\'s message, then its answer to s49-sender\'s socket,',
    () {
      late List<String> lines;

      setUpAll(() {
        lines = fixtureLines('claude/peer_receiver.jsonl');
      });

      group('when the Claude adapter reads it,', () {
        late List<TranscriptEntry> entries;

        setUpAll(() {
          entries = lines.map(claude.parse).toList();
        });

        test(
          'then s49-sender\'s message is a message from another agent, its name and its text.',
          () {
            expect(
              [
                for (final entry in drawing(entries, ChatItemKind.fromAgent))
                  [entry.item.fromName, entry.item.text],
              ],
              [
                [
                  's49-sender',
                  'Probe ping. Please answer s49-sender with your SendMessage '
                      'tool, saying exactly: probe pong.',
                ],
              ],
            );
          },
        );

        test(
          'then that message names its session, its process and socket, for the server to find its chat.',
          () {
            expect(drawing(entries, ChatItemKind.fromAgent).single.peer, (
              pid: 1803501,
              socket: 'uds:/dev/shm/hc.ki7ou8o3/cc-socks/1803501.sock',
            ));
          },
        );

        test('then nothing reads as yours, its enqueue included.', () {
          expect(
            [
              ...drawing(entries, ChatItemKind.userText),
              for (final entry in entries)
                if (entry is Enqueued && entry.yours) entry,
            ],
            isEmpty,
          );
        });

        test(
          'then its answer is a message to the session at that socket, its name yet to find.',
          () {
            final sent = drawing(entries, ChatItemKind.toAgent).single;

            expect(
              [sent.item.toolName, sent.item.text, sent.item.toName, sent.peer],
              [
                'SendMessage',
                'probe pong',
                null,
                (
                  pid: 1803501,
                  socket: 'uds:/dev/shm/hc.ki7ou8o3/cc-socks/1803501.sock',
                ),
              ],
            );
          },
        );

        test('then no tool card stands for the send.', () {
          expect(
            [
              for (final entry in drawing(entries, ChatItemKind.toolCall))
                if (entry.item.toolName == 'SendMessage') entry.item.id,
            ],
            isEmpty,
          );
        });
      });
    },
  );

  group(
    'Given the receiver\'s probe session at work: l78-sender\'s message, taken while it worked,',
    () {
      late List<String> lines;

      setUpAll(() {
        lines = fixtureLines('claude/peer_midturn_receiver.jsonl');
      });

      group('when the Claude adapter reads it,', () {
        late List<TranscriptEntry> entries;

        setUpAll(() {
          entries = lines.map(claude.parse).toList();
        });

        test(
          'then l78-sender\'s message is a message from another agent, its name and its text.',
          () {
            expect(
              [
                for (final entry in drawing(entries, ChatItemKind.fromAgent))
                  [entry.item.fromName, entry.item.text],
              ],
              [
                ['l78-sender', 'Probe ping from the sender. No answer needed.'],
              ],
            );
          },
        );

        test(
          'then that message has its delivery\'s id, and names its process and socket, for the server to find its chat.',
          () {
            final from = drawing(entries, ChatItemKind.fromAgent).single;

            expect(
              [from.item.id, from.peer],
              [
                '218088bb-bf9a-432f-b827-228a35f0e54f',
                (pid: 3925329, socket: 'uds:/tmp/cc-socks-1000/3925329.sock'),
              ],
            );
          },
        );

        test('then nothing reads as yours, its enqueue included.', () {
          expect(
            [
              ...drawing(entries, ChatItemKind.userText),
              for (final entry in entries)
                if (entry is Enqueued && entry.yours) entry,
            ],
            isEmpty,
          );
        });
      });
    },
  );

  group(
    'Given the sender\'s probe session: its message to s49-receiver by name, then s49-receiver\'s answer,',
    () {
      late List<String> lines;

      setUpAll(() {
        lines = fixtureLines('claude/peer_sender.jsonl');
      });

      group('when the Claude adapter reads it,', () {
        late List<TranscriptEntry> entries;

        setUpAll(() {
          entries = lines.map(claude.parse).toList();
        });

        test(
          'then its send is a message to s49-receiver, as it named it, with its text.',
          () {
            final sent = drawing(entries, ChatItemKind.toAgent).single;

            expect(
              [sent.item.toName, sent.item.text, sent.peer],
              [
                's49-receiver',
                'Probe ping. Please answer s49-sender with your SendMessage '
                    'tool, saying exactly: probe pong.',
                null,
              ],
            );
          },
        );

        test(
          'then s49-receiver\'s answer is a message from it, "probe pong", from its process.',
          () {
            final from = drawing(entries, ChatItemKind.fromAgent).single;

            expect(
              [from.item.fromName, from.item.text, from.peer?.pid],
              ['s49-receiver', 'probe pong', 1799204],
            );
          },
        );
      });
    },
  );

  test(
    'Given a SendMessage to no session, '
    'when the Claude adapter reads its result, '
    'then it reads as not sent, with the first line of why.',
    () {
      final entry = claude.parse(
        jsonEncode({
          'type': 'user',
          'uuid': 'nobody-result',
          'timestamp': '2026-11-10T04:40:00.000Z',
          'message': {
            'content': [
              {
                'type': 'tool_result',
                'tool_use_id': 'toolu_nobody',
                'content': [
                  {
                    'type': 'text',
                    'text':
                        '{"success":false,"message":"No agent named '
                        "'s49-nobody' is reachable.\\nUse ListAgents to see "
                        'everyone you can message."}',
                  },
                ],
              },
            ],
          },
          'toolUseResult': {
            'success': false,
            'message':
                "No agent named 's49-nobody' is reachable.\n"
                'Use ListAgents to see everyone you can message.',
            'display': "Not sent — no agent named 's49-nobody' is reachable.",
          },
        }),
      );

      expect(
        [
          (entry as ItemEntry).item.kind,
          entry.item.toolCallId,
          entry.item.text,
        ],
        [
          ChatItemKind.toolResult,
          'toolu_nobody',
          "not sent: No agent named 's49-nobody' is reachable.",
        ],
      );
    },
  );
}
