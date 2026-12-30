import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../chats/support/compaction_world.dart'
    show claudePrompt, claudeReply, codexPrompt;
import '../chats/support/relaunch_fixtures.dart' show antigravityStep;
import '../integration/test_tools/serverpod_test_tools.dart';
import '../reviews/support/work_records.dart' show claudeWrite;
import 'support/agent_moves.dart';
import 'support/counted_reads.dart';

/// When a chat began (S1001): with its first session's first line, one
/// brought in too, begun before its chat was made; else as it was made.
void main() {
  withServerpod('When a chat began', (sessionBuilder, _) {
    /// When each chat here was made: noon on 20 December.
    final made = DateTime.utc(2026, 12, 20, 12);

    /// 09:00 on 1 November, when the sessions brought in began.
    final began = DateTime.utc(2026, 11, 1, 9);

    /// A chat of [agent]'s made at [made], holding the session "old", brought
    /// in, whose transcript has [lines] (mechanics only).
    Future<AgentMoves> broughtIn(AgentKind agent, List<String> lines) async {
      final moves = await AgentMoves.start(
        sessionBuilder,
        agent: agent,
        createdAt: made,
      );
      await moves.writes('old', lines);
      await moves.labels(agent, 'old', source: 'resume', at: made);
      return moves;
    }

    test(
      'Given a chat that a Claude session was brought into, its first line with no time and its second of 1 November, '
      'when it\'s asked when the chat began, '
      'then it was on 1 November.',
      () async {
        final moves = await broughtIn(AgentKind.claude, [
          jsonEncode({'type': 'summary', 'summary': 'The tides'}),
          claudePrompt('p1', 'Plan the tides.', began),
        ]);

        final at = await moves.service.beganAt(moves.chat.id!);

        expect(at, began);
      },
    );

    test(
      'Given a chat that a Codex session was brought into, begun on 1 November, '
      'when it\'s asked when the chat began, '
      'then it was on 1 November.',
      () async {
        final moves = await broughtIn(AgentKind.codex, [
          codexPrompt('p1', 'Plan the tides.', began),
        ]);

        final at = await moves.service.beganAt(moves.chat.id!);

        expect(at, began);
      },
    );

    test(
      'Given a chat that a Grok session was brought into, begun on 1 November, '
      'when it\'s asked when the chat began, '
      'then it was on 1 November.',
      () async {
        final moves = await broughtIn(AgentKind.grok, [
          jsonEncode({
            'type': 'userText',
            'at': began.toIso8601String(),
            'text': 'Plan the tides.',
          }),
        ]);

        final at = await moves.service.beganAt(moves.chat.id!);

        expect(at, began);
      },
    );

    test(
      'Given a chat that an Antigravity session was brought into, begun on 1 November, '
      'when it\'s asked when the chat began, '
      'then it was on 1 November.',
      () async {
        final moves = await broughtIn(AgentKind.antigravity, [
          antigravityStep(0, 'USER_INPUT', began, content: 'Plan the tides.'),
        ]);

        final at = await moves.service.beganAt(moves.chat.id!);

        expect(at, began);
      },
    );

    test(
      'Given a chat that waited its turn, its session begun ten minutes after it was made, '
      'when it\'s asked when the chat began, '
      'then it was as its session did.',
      () async {
        final moves = await broughtIn(AgentKind.claude, [
          claudePrompt(
            'p1',
            'Plan the tides.',
            made.add(const Duration(minutes: 10)),
          ),
        ]);

        final at = await moves.service.beganAt(moves.chat.id!);

        expect(at, made.add(const Duration(minutes: 10)));
      },
    );

    test(
      'Given a chat that waits its turn, with no session yet, '
      'when it\'s asked when the chat began, '
      'then it was as it was made.',
      () async {
        final moves = await AgentMoves.start(
          sessionBuilder,
          agent: AgentKind.claude,
          createdAt: made,
        );

        final at = await moves.service.beganAt(moves.chat.id!);

        expect(at, made);
      },
    );

    test(
      'Given a chat whose first session\'s transcript is gone, nothing known of its work, and a fresh one begun ten minutes after the chat was made, '
      'when it\'s asked when the chat began, '
      'then it was as it was made.',
      () async {
        final moves = await broughtIn(AgentKind.claude, [
          claudePrompt('p1', 'Plan the tides.', made),
        ]);
        final later = made.add(const Duration(minutes: 10));
        await moves.writes('fresh', [claudePrompt('p2', 'Go on.', later)]);
        await moves.labels(
          AgentKind.claude,
          'fresh',
          source: 'clear',
          at: later,
        );
        await File(moves.pathOf('old')).delete();

        final at = await moves.service.beganAt(moves.chat.id!);

        expect(at, made);
      },
    );

    test(
      'Given a chat that a session was brought into, whose agent wrote a file on 1 November, its work read, and its transcript gone since, '
      'when it\'s asked when the chat began, '
      'then it was on 1 November.',
      () async {
        final moves = await broughtIn(AgentKind.claude, [
          claudeWrite('/work/atlas/tide.md', cwd: '/work/atlas', at: began),
        ]);
        await moves.service.work(moves.chat.id!);
        await File(moves.pathOf('old')).delete();

        final at = await moves.service.beganAt(moves.chat.id!);

        expect(at, began);
      },
    );

    test(
      'Given a chat whose session\'s transcript holds a megabyte, '
      'when it\'s asked when the chat began, '
      'then no more than the transcript\'s first lines are read.',
      () async {
        final moves = await broughtIn(AgentKind.claude, [
          claudePrompt('p1', 'Plan the tides.', began),
          for (var n = 0; n < 1024; n++)
            claudeReply('r$n', 'a' * 1024, began, tokens: 1000),
        ]);
        final length = await File(moves.pathOf('old')).length();
        final reads = CountedReads(only: (path) => path.endsWith('.jsonl'));

        await reads.run(() => moves.service.beganAt(moves.chat.id!));

        expect(reads.bytes, lessThan(length ~/ 10));
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
