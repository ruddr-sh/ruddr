import 'package:ruddr_server/src/agents/taught_skills.dart';
import 'package:ruddr_server/src/claude/claude_adapter.dart';
import 'package:ruddr_server/src/claude/claude_reads.dart' show BackgroundTasks;
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/adapter.dart'
    show hcMessage, noteLinesOf, routineNote, typedNote;
import 'package:ruddr_server/src/transcripts/entry.dart';
import 'package:test/test.dart';

import '../chats/support/compaction_world.dart'
    show claudeEnqueue, claudePrompt, claudeTakenMidTurn, takenWithImage;
import 'support/fixtures.dart' show scratchFolder, writeLines;

/// Claude's box joins what reaches it before it takes the Enter before: its
/// transcript holds them as one message (S697). Made of whole mails and
/// notes, two or more, pasted or not, it reads as each of them: a mail as
/// its sender's, Ruddr's lines as they read by themselves, and your words
/// among them alone as yours.
void main() {
  const claude = ClaudeAdapter();
  const lineId = '6c1f0a52-0000-4000-8000-000000000697';
  final at = DateTime.utc(2026, 12, 24, 9);

  /// What [entry] draws, in order: its kind, its sender's terminal and its
  /// text (mechanics only).
  List<(ChatItemKind, String?, String?)> drawnBy(TranscriptEntry entry) =>
      switch (entry) {
        ItemEntry(:final item, :final after) => [
          for (final each in [item, ...after])
            (each.kind, each.fromTerminal, each.text),
        ],
        _ => const [],
      };

  test(
    'Given two mails that Claude took as one message, each a paste, the blank line between them shared, '
    'when its line is read, '
    'then each is its sender\'s, in their order.',
    () {
      final entry = claude.parse(
        claudePrompt(
          lineId,
          '\n\n<pasted_content id="7a1e">\n'
          '<hc from="t7 builder">done: U1 ready</hc>\n'
          '</pasted_content id="7a1e">\n\n'
          '<pasted_content id="7a1e">\n'
          '<hc from="t8 reviewer">passed: U2</hc>\n'
          '</pasted_content id="7a1e">\n',
          at,
        ),
      );

      expect(drawnBy(entry), [
        (ChatItemKind.fromAgent, 't7', 'done: U1 ready'),
        (ChatItemKind.fromAgent, 't8', 'passed: U2'),
      ]);
    },
  );

  test(
    'Given two short mails of one agent that Claude took as one message, nothing between them, '
    'when its line is read, '
    'then each is that agent\'s, in their order.',
    () {
      final entry = claude.parse(
        claudePrompt(
          lineId,
          '<hc from="t7 builder">done: U1 ready</hc>'
          '<hc from="t7 builder">done: U2 ready</hc>',
          at,
        ),
      );

      expect(drawnBy(entry), [
        (ChatItemKind.fromAgent, 't7', 'done: U1 ready'),
        (ChatItemKind.fromAgent, 't7', 'done: U2 ready'),
      ]);
    },
  );

  test(
    'Given two mails that Claude took as one message, as the server types them, from the chats you named Docs pass and Plans > next, the second with no terminal, '
    'when its line is read, '
    'then each is its sender\'s, in their order.',
    () {
      final entry = claude.parse(
        claudePrompt(
          lineId,
          hcMessage('The docs are in.', from: 't7', name: 'Docs pass') +
              hcMessage(
                'Plan 2 is next.',
                from: 'chat:8',
                name: 'Plans > next',
              ),
          at,
        ),
      );

      expect(drawnBy(entry), [
        (ChatItemKind.fromAgent, 't7', 'The docs are in.'),
        (ChatItemKind.fromAgent, 'chat:8', 'Plan 2 is next.'),
      ]);
    },
  );

  test(
    'Given a pasted mail and a short one after it that Claude took as one message, '
    'when its line is read, '
    'then each is its sender\'s, in their order.',
    () {
      final entry = claude.parse(
        claudePrompt(
          lineId,
          '\n\n<pasted_content id="7a1e">\n'
          '<hc from="t7 builder">done: U1 ready</hc>\n'
          '</pasted_content id="7a1e">\n\n'
          '<hc from="t8 reviewer">passed: U2</hc>',
          at,
        ),
      );

      expect(drawnBy(entry), [
        (ChatItemKind.fromAgent, 't7', 'done: U1 ready'),
        (ChatItemKind.fromAgent, 't8', 'passed: U2'),
      ]);
    },
  );

  test(
    'Given two mails that Claude took as one message into the turn under way, '
    'when that line is read, '
    'then each is its sender\'s, in their order.',
    () {
      final entry = claude.parse(
        claudeTakenMidTurn(
          'both',
          '<hc from="t7 builder">done: U1 ready</hc>'
              '<hc from="t8 reviewer">passed: U2</hc>',
          at,
        ),
      );

      expect(drawnBy(entry), [
        (ChatItemKind.fromAgent, 't7', 'done: U1 ready'),
        (ChatItemKind.fromAgent, 't8', 'passed: U2'),
      ]);
    },
  );

  test(
    'Given two mails that Claude queued as one message, each a paste, '
    'when its enqueue is read, '
    'then it isn\'t yours, so it never shows queued.',
    () {
      final entry = claude.parse(
        claudeEnqueue(
          '<pasted_content id="7a1e">\n'
          '<hc from="t7 builder">done: U1 ready</hc>\n'
          '</pasted_content id="7a1e">\n\n'
          '<pasted_content id="7a1e">\n'
          '<hc from="t8 reviewer">passed: U2</hc>\n'
          '</pasted_content id="7a1e">',
          at,
        ),
      );

      expect((entry as Enqueued).yours, isFalse);
    },
  );

  test(
    'Given two mails that Claude queued as one message, each a paste, three line breaks between them, '
    'when its enqueue is read, '
    'then none of it is yours, and what it types again is each mail whole (L710).',
    () {
      const built = '<hc from="t7 builder">done: U1 ready</hc>';
      const passed = '<hc from="t8 reviewer">passed: U2</hc>';

      final entry =
          claude.parse(
                claudeEnqueue(
                  '<pasted_content id="7a1e">\n$built\n</pasted_content id="7a1e">'
                  '\n\n\n'
                  '<pasted_content id="7a1e">\n$passed\n</pasted_content id="7a1e">',
                  at,
                ),
              )
              as Enqueued;

      expect(entry.yours, isFalse);
      expect(entry.joined, [built, passed]);
    },
  );

  test(
    'Given two of the server\'s typed notes that Claude queued as one message, '
    'when its enqueue is read, '
    'then it isn\'t yours, so it never shows queued.',
    () {
      final entry = claude.parse(
        claudeEnqueue(
          '<ruddr-watch>\nwake w1 · try 1 passed\n</ruddr-watch>'
          '<ruddr-watch>\nunit U2 · passed, round 1\n</ruddr-watch>',
          at,
        ),
      );

      expect((entry as Enqueued).yours, isFalse);
    },
  );

  test(
    'Given two mails with your "Look" between them that Claude queued as one message, '
    'when its enqueue is read, '
    'then your "Look" alone shows queued.',
    () {
      final entry = claude.parse(
        claudeEnqueue(
          '<hc from="t7 builder">done: U1 ready</hc>'
          'Look'
          '<hc from="t8 reviewer">passed: U2</hc>',
          at,
        ),
      );

      expect(
        ((entry as Enqueued).yours, entry.yourWords),
        (true, 'Look'),
      );
    },
  );

  group(
    'Given two of the server\'s typed notes, a wake and a unit\'s step, that Claude took as one message,',
    () {
      const wake = '<ruddr-watch>\nwake w1 · try 1 passed\n</ruddr-watch>';
      const step = '<ruddr-watch>\nunit U2 · passed, round 1\n</ruddr-watch>';
      late TranscriptEntry entry;

      setUp(() {
        entry = claude.parse(claudePrompt(lineId, '$wake$step', at));
      });

      test('when its line is read, then it draws nothing.', () {
        expect(drawnBy(entry), [(ChatItemKind.quietStart, null, null)]);
      });

      test(
        'when its line is read, '
        'then it holds each note as sent, and when it went in: what proves the turn ask that typed it.',
        () {
          expect(noteLinesOf(entry), [
            (text: wake, at: at),
            (text: step, at: at),
          ]);
        },
      );
    },
  );

  group(
    'Given a mail and the server\'s typed note after it that Claude took as one message,',
    () {
      const wake = '<ruddr-watch>\nwake w1 · try 1 passed\n</ruddr-watch>';
      late TranscriptEntry entry;

      setUp(() {
        entry = claude.parse(
          claudePrompt(
            lineId,
            '<hc from="t7 builder">done: U1 ready</hc>$wake',
            at,
          ),
        );
      });

      test('when its line is read, then it draws the mail alone.', () {
        expect(drawnBy(entry), [
          (ChatItemKind.fromAgent, 't7', 'done: U1 ready'),
        ]);
      });

      test('when its line is read, then it holds the note as sent.', () {
        expect(noteLinesOf(entry), [(text: wake, at: at)]);
      });
    },
  );

  test(
    'Given the server\'s resume and a mail after it that Claude took as one message, '
    'when its line is read, '
    'then it draws the resume\'s line, then the mail as its sender\'s.',
    () {
      final entry = claude.parse(
        claudePrompt(
          lineId,
          '<ruddr-resume>\nContinue where you stopped.\n</ruddr-resume>'
          '<hc from="t7 builder">done: U1 ready</hc>',
          at,
        ),
      );

      expect(drawnBy(entry), [
        (ChatItemKind.notice, null, 'Continue where you stopped.'),
        (ChatItemKind.fromAgent, 't7', 'done: U1 ready'),
      ]);
    },
  );

  test(
    'Given two mails with your words before, between and after them that Claude took as one message, '
    'when its line is read, '
    'then your words alone are yours, and each mail its sender\'s.',
    () {
      final entry = claude.parse(
        claudePrompt(
          lineId,
          'Look at the header.'
          '<hc from="t7 builder">done: U1 ready</hc>'
          'Then the footer.'
          '<hc from="t8 reviewer">passed: U2</hc>'
          'Then stop.',
          at,
        ),
      );

      expect(drawnBy(entry), [
        (
          ChatItemKind.userText,
          null,
          'Look at the header.\n\nThen the footer.\n\nThen stop.',
        ),
        (ChatItemKind.fromAgent, 't7', 'done: U1 ready'),
        (ChatItemKind.fromAgent, 't8', 'passed: U2'),
      ]);
    },
  );

  test(
    'Given your "Look" with an image and two of the server\'s typed notes after it that Claude took as one message, '
    'when that line is read, '
    'then it draws your "Look" with its image alone.',
    () {
      final entry = claude.parse(
        takenWithImage(
          'look',
          '[Image #1]Look'
              '<ruddr-watch>\nwake w1 · try 1 passed\n</ruddr-watch>'
              '<ruddr-watch>\nunit U2 · passed, round 1\n</ruddr-watch>',
          at,
        ),
      );

      expect(drawnBy(entry), [(ChatItemKind.userText, null, 'Look\n[image]')]);
    },
  );

  test(
    'Given one mail that quotes two others whole, '
    'when its line is read, '
    'then it is its sender\'s, the quoted ones in its words.',
    () {
      final entry = claude.parse(
        claudePrompt(
          lineId,
          '<hc from="t7 builder">These two joined: '
          '<hc from="t8 reviewer">passed: U2</hc>'
          '<hc from="t9 designer">done: U3</hc></hc>',
          at,
        ),
      );

      expect(drawnBy(entry), [
        (
          ChatItemKind.fromAgent,
          't7',
          'These two joined: '
              '<hc from="t8 reviewer">passed: U2</hc>'
              '<hc from="t9 designer">done: U3</hc>',
        ),
      ]);
    },
  );

  test(
    'Given one mail that quotes the tag that closes a mail, '
    'when its line is read, '
    'then it is its sender\'s whole, none of its words yours.',
    () {
      final entry = claude.parse(
        claudePrompt(
          lineId,
          '<hc from="t7 builder">It ends at `</hc>`, as hc writes it.</hc>',
          at,
        ),
      );

      expect(drawnBy(entry), [
        (
          ChatItemKind.fromAgent,
          't7',
          'It ends at `</hc>`, as hc writes it.',
        ),
      ]);
    },
  );

  test(
    'Given a wake\'s note and one that says the skill plan changed, that Claude took as one message, '
    'when what its session was told of its skills is read, '
    'then it was told that plan changed.',
    () async {
      final path = '${(await scratchFolder()).path}/skills.jsonl';
      await writeLines(path, [
        claudePrompt(
          lineId,
          '${typedNote(['wake w1 · try 1 passed'])}'
          '${typedNote([TaughtSkills.changedLine('ruddr:plan')])}',
          at,
        ),
      ]);

      final skills = await BackgroundTasks(path).skillsHeld();

      expect(skills.told.keys, ['ruddr:plan']);
    },
  );

  test(
    'Given a mail and a routine\'s run, "Post the numbers.", that Claude took as one message, '
    'when its line is read, '
    'then the mail is its sender\'s, and the run its routine\'s.',
    () {
      final entry = claude.parse(
        claudePrompt(
          lineId,
          '<hc from="t7 builder">done: U1 ready</hc>'
          '${routineNote(name: 'The numbers', instructions: 'Post the numbers.')}',
          at,
        ),
      );

      expect(drawnBy(entry), [
        (ChatItemKind.fromAgent, 't7', 'done: U1 ready'),
        (ChatItemKind.routineRun, null, 'Post the numbers.'),
      ]);
    },
  );
}
