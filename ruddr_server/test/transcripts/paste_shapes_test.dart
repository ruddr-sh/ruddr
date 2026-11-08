import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/claude_adapter.dart';
import 'package:ruddr_server/src/transcripts/entry.dart';
import 'package:test/test.dart';

import 'support/fixtures.dart';

/// Claude Code 2.1.319 records each long paste between paste marks, with or
/// without the blank lines around them, in every shape the probe of
/// fixtures/README.md found (SPEC §9.4): the chat reads each message as it
/// was typed and pasted, and from another agent only when hc's wrapper is
/// the whole of it.
void main() {
  /// The 200 words of each paste, and the four lines of 50 of the second
  /// paste of a message with two.
  final tides = List.filled(200, 'tide').join(' ');
  final lines = List.filled(4, List.filled(50, 'tide').join(' ')).join('\n');

  group('Given Claude\'s probe session of long pastes,', () {
    late List<String> transcript;

    setUpAll(() {
      transcript = fixtureLines('claude/pastes.jsonl');
    });

    group('when its transcript is read,', () {
      late List<TranscriptEntry> entries;
      late List<ChatItem> messages;

      setUpAll(() {
        entries = transcript.map(const ClaudeAdapter().parse).toList();
        messages = [
          for (final item in itemsOf(entries))
            if (item.kind == ChatItemKind.userText ||
                item.kind == ChatItemKind.fromAgent)
              item,
        ];
      });

      /// The message in whose text [words] are.
      ChatItem message(String words) =>
          messages.singleWhere((item) => item.text!.contains(words));

      test(
        'then another agent\'s paste, queued while it worked and taken at the turn\'s end, is from that agent, at its user line.',
        () {
          final epsilon = message('word epsilon.');

          expect(
            (
              epsilon.kind,
              epsilon.fromTerminal,
              epsilon.fromName,
              epsilon.text,
              epsilon.id,
            ),
            (
              ChatItemKind.fromAgent,
              't1',
              'probe-lead',
              'Also end your reply with the word epsilon. $tides',
              '5d38be77-9c13-43b4-b556-f4ce9c6b65aa',
            ),
          );
        },
      );

      test(
        'then another agent\'s paste, queued while it worked and read mid-turn, is from that agent, at its delivery id.',
        () {
          final zeta = message('word zeta.');

          expect(
            (zeta.kind, zeta.fromTerminal, zeta.fromName, zeta.text, zeta.id),
            (
              ChatItemKind.fromAgent,
              't1',
              'probe-lead',
              'Also end your reply with the word zeta. $tides',
              'd365a151-a938-4cf8-96f4-3b7771c3c563',
            ),
          );
        },
      );

      test(
        'then each queued paste holds what was sent, and only hc\'s whole wrapper is from another agent.',
        () {
          expect(
            [
              for (final entry in entries.whereType<Enqueued>())
                (entry.fromAgent, entry.text),
            ],
            [
              (
                true,
                '<hc from="t1 probe-lead">'
                    'Also end your reply with the word epsilon. $tides</hc>',
              ),
              (
                true,
                '<hc from="t1 probe-lead">'
                    'Also end your reply with the word zeta. $tides</hc>',
              ),
              (false, 'Also: $tides End your reply with the word eta.'),
              (false, 'Also: $tides End your reply with the word theta.'),
            ],
          );
        },
      );

      test(
        'then your words around a paste are yours, with the pasted text in place of its marks.',
        () {
          final gamma = message('word: gamma.');

          expect(
            (gamma.kind, gamma.text),
            (
              ChatItemKind.userText,
              'Count the words in this: $tides Then reply with one word: gamma.',
            ),
          );
        },
      );

      test(
        'then your two pastes in one message each give their text in place.',
        () {
          final delta = message('word: delta.');

          expect(
            (delta.kind, delta.text),
            (
              ChatItemKind.userText,
              'First: $tides Second: $lines Reply with one word: delta.',
            ),
          );
        },
      );

      test(
        'then your words around a paste queued while it worked are yours, as you wrote them, at the turn\'s end and mid-turn.',
        () {
          expect(
            [
              for (final words in ['word eta.', 'word theta.'])
                (message(words).kind, message(words).text),
            ],
            [
              (
                ChatItemKind.userText,
                'Also: $tides End your reply with the word eta.',
              ),
              (
                ChatItemKind.userText,
                'Also: $tides End your reply with the word theta.',
              ),
            ],
          );
        },
      );
    });
  });
}
