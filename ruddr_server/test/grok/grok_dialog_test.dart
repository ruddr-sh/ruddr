import 'package:ruddr_server/src/agents/agent_programs.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../contract/support/kit.dart';

/// Grok's Allow? is its own dialog's card (S317, S430; other-agents.md,
/// Grok's column), which reads what it asks off its screen, and is
/// answered by the keys its program reads off the options its screen
/// shows: Allow its one-time yes, "Yes, proceed" or "Yes", by its number,
/// Reject its "No, reject", and a reject with your words its own box,
/// opened on that option, the words typed into it after.
void main() {
  group(
    'Given Grok\'s recorded dialog asking to run `printf probe > notes.txt`, "2 (●) Yes, proceed" to "4 (○) Never allow: printf",',
    () {
      late String screen;

      setUpAll(() {
        screen =
            Kit.named('grok').json('screens/permission.json')['text']!
                as String;
      });

      test(
        'when you allow its card, '
        'then it is answered by "2", with no words.',
        () {
          final answer = programOf(AgentKind.grok)!.dialogAnswer(
            allow: true,
            screen: screen,
          );

          expect(
            [answer?.keys, answer?.words],
            [
              ['2'],
              null,
            ],
          );
        },
      );

      test(
        'when you reject its card with no words, '
        'then it is answered by "3", with no words.',
        () {
          final answer = programOf(AgentKind.grok)!.dialogAnswer(
            allow: false,
            screen: screen,
          );

          expect(
            [answer?.keys, answer?.words],
            [
              ['3'],
              null,
            ],
          );
        },
      );

      test(
        'when you reject its card with the words "Leave that file alone.", '
        'then its mark moves down to "No, reject", a key and a backspace open its box empty, and your words go in it.',
        () {
          final answer = programOf(AgentKind.grok)!.dialogAnswer(
            allow: false,
            screen: screen,
            reason: 'Leave that file alone.',
          );

          expect(
            [answer?.keys, answer?.words],
            [
              ['down', 'a', 'backspace'],
              'Leave that file alone.',
            ],
          );
        },
      );
    },
  );

  group(
    'Given Grok 2.0.15\'s recorded dialog asking to run `printf probe > notes.txt` (screens/command.json),',
    () {
      late String screen;

      setUpAll(() {
        screen =
            Kit.named('grok').json('screens/command.json')['text']! as String;
      });

      test(
        'when its card reads what it asks, '
        'then it asks to Run printf probe > notes.txt.',
        () {
          expect(
            programOf(AgentKind.grok)!.dialogAskOn!(screen),
            (tool: 'Run', summary: 'printf probe > notes.txt'),
          );
        },
      );

      test(
        'when you allow its card, '
        'then it is answered by "2", its "Yes, proceed".',
        () {
          expect(
            programOf(
              AgentKind.grok,
            )!.dialogAnswer(allow: true, screen: screen)?.keys,
            ['2'],
          );
        },
      );

      test(
        'when you reject its card with no words, '
        'then it is answered by "3", its "No, reject".',
        () {
          expect(
            programOf(
              AgentKind.grok,
            )!.dialogAnswer(allow: false, screen: screen)?.keys,
            ['3'],
          );
        },
      );
    },
  );

  group(
    'Given Grok 2.0.21\'s dialog asking to delete scratch-note.txt, its head with no "to", "2 (●) Yes" and "3 (○) No, reject" (screens/delete.json; S499\'s probe),',
    () {
      late String screen;

      setUpAll(() {
        screen =
            Kit.named('grok').json('screens/delete.json')['text']! as String;
      });

      test(
        'when its card reads what it asks, '
        'then it asks for Delete on the file, by its whole path, never "?".',
        () {
          expect(
            programOf(AgentKind.grok)!.dialogAskOn!(screen),
            (
              tool: 'Delete',
              summary: '/tmp/claude-1000/s499/work/scratch-note.txt',
            ),
          );
        },
      );

      test(
        'when you allow its card, '
        'then it is answered by "2", its "Yes".',
        () {
          expect(
            programOf(
              AgentKind.grok,
            )!.dialogAnswer(allow: true, screen: screen)?.keys,
            ['2'],
          );
        },
      );
    },
  );

  test(
    'Given hc\'s words for Grok 2.0.21\'s dialog, "Allow Delete /tmp/claude-1000/s499/work/scratch-note.txt?", '
    'when its card reads what they ask, '
    'then they ask for Delete on that file (S499).',
    () {
      expect(
        programOf(AgentKind.grok)!.dialogAskIn(
          'Allow Delete /tmp/claude-1000/s499/work/scratch-note.txt?',
        ),
        (
          tool: 'Delete',
          summary: '/tmp/claude-1000/s499/work/scratch-note.txt',
        ),
      );
    },
  );

  group(
    'Given Grok 2.0.15\'s recorded dialog asking to change fruit.txt, "2 (○) Yes, allow edits in work/ and memory for this session" to "4 (○) No, reject" (screens/edit.json),',
    () {
      late String screen;

      setUpAll(() {
        screen = Kit.named('grok').json('screens/edit.json')['text']! as String;
      });

      test(
        'when its card reads what it asks, '
        'then it asks for Edit on the file, by its whole path.',
        () {
          expect(
            programOf(AgentKind.grok)!.dialogAskOn!(screen),
            (tool: 'Edit', summary: '/tmp/claude-1000/s429/work/fruit.txt'),
          );
        },
      );

      test(
        'when you allow its card, '
        'then it is answered by "3", its one-time "Yes", never the session\'s.',
        () {
          expect(
            programOf(
              AgentKind.grok,
            )!.dialogAnswer(allow: true, screen: screen)?.keys,
            ['3'],
          );
        },
      );

      test(
        'when you reject its card with no words, '
        'then it is answered by "4", its "No, reject".',
        () {
          expect(
            programOf(
              AgentKind.grok,
            )!.dialogAnswer(allow: false, screen: screen)?.keys,
            ['4'],
          );
        },
      );
    },
  );

  test(
    'Given Grok 2.0.15\'s recorded dialog asking to run a command too long for its frame, its `│` line going on in three `┆` lines, a `·` at each wrap (screens/long_command.json), '
    'when its card reads what it asks, '
    'then it asks to Run the command whole, each wrap\'s space in place.',
    () {
      final screen =
          Kit.named('grok').json('screens/long_command.json')['text']!
              as String;

      expect(programOf(AgentKind.grok)!.dialogAskOn!(screen), (
        tool: 'Run',
        summary:
            'printf %s "word01 word02 word03 word04 word05 word06 word07 word08 word09 word10 word11 word12 word13 word14 word15 word16 word17 word18 word19 word20 word21 word22 word23 word24 word25 word26 word27 word28 word29 word30 word31 word32 word33 word34 word35 word36 word37 word38 word39 word40 word41 word42 word43 word44 word45 word46 word47 word48 word49 word50 word51 word52 word53 word54 word55 word56 word57 word58 word59 word60" > long.txt',
      ));
    },
  );

  test(
    'Given Grok 2.0.15\'s recorded dialog asking to run a command of two lines, a `│` line each (screens/two_lines.json), '
    'when its card reads what it asks, '
    'then it asks to Run both lines, each on a line of its own, as they run.',
    () {
      final screen =
          Kit.named('grok').json('screens/two_lines.json')['text']! as String;

      expect(programOf(AgentKind.grok)!.dialogAskOn!(screen), (
        tool: 'Run',
        summary: 'printf one > one.txt\nprintf two >> one.txt',
      ));
    },
  );

  test(
    'Given a Grok screen at rest, its input box and no dialog, '
    'when its card reads what it asks, '
    'then it reads nothing.',
    () {
      expect(
        programOf(AgentKind.grok)!.dialogAskOn!(
          '  ╭────\n  │ ❯\n  ╰────\n  Shift+Tab:mode  │  Ctrl+x:shortcuts\n',
        ),
        isNull,
      );
    },
  );

  test(
    'Given Claude\'s program, whose card reads its words, '
    'when it is asked how its card reads its screen, '
    'then it reads none.',
    () {
      expect(programOf(AgentKind.claude)!.dialogAskOn, isNull);
    },
  );

  test(
    'Given a Grok screen that shows no option of its dialog, '
    'when you allow its card, '
    'then no key answers it.',
    () {
      expect(
        programOf(AgentKind.grok)!.dialogAnswer(
          allow: true,
          screen: '  ┃\n  ┃  ›  Run `ls` with your shell tool.\n  ┃\n',
        ),
        isNull,
      );
    },
  );

  group('Given Grok blocked on its dialog,', () {
    test(
      'when it reports the words "Allow Edit to /work/notes.md?", as it asks to change a file, '
      'then its card asks for Edit on /work/notes.md.',
      () {
        expect(
          programOf(
            AgentKind.grok,
          )!.dialogAskIn('Allow Edit to /work/notes.md?'),
          (tool: 'Edit', summary: '/work/notes.md'),
        );
      },
    );

    test(
      'when it reports the words "Write requested probe file", its own for a command, '
      'then its card names no tool of them.',
      () {
        expect(
          programOf(AgentKind.grok)!.dialogAskIn('Write requested probe file'),
          isNull,
        );
      },
    );
  });
}
