import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

import '../support/held_programs.dart';

/// The calls a text names, as `ruddr <noun> <verb>`.
Set<String> callsIn(String text) => {
  for (final match in RegExp(r'\bruddr ([a-z]+) ([a-z]+)\b').allMatches(text))
    '${match[1]} ${match[2]}',
};

/// The skill Claude's plugin gives every agent the app launches (SPEC §20),
/// `hooks/plugin/skills/ruddr/SKILL.md`, and the other agents' skills text
/// with it, is a core (S122): what the CLI's help can't say, and each unit's calls
/// in full, a member's and a reviewer's. The rest is in
/// `ruddr_client/bin/ruddr.dart`'s help, by group and command.
void main() {
  final client = '${Directory.current.parent.path}/ruddr_client';
  late String cliProgram;

  setUpAll(() async {
    // The CLI, compiled once, as the other tests that run it are (S486).
    cliProgram = await heldProgram(
      '$client/bin/ruddr.dart',
      packages: '$client/.dart_tool/package_config.json',
    );
  });

  group('Given the ruddr skill,', () {
    group('when it is read,', () {
      late String skill;

      setUpAll(() async {
        skill = await File('hooks/plugin/skills/ruddr/SKILL.md').readAsString();
      });

      test(
        'then the calls it names are each unit\'s, a member\'s and a reviewer\'s, and those its rules send to: a mail, a settle, a thread\'s reply, the asks to be woken, at a time too (S297), a routine\'s set (S682), a page\'s open (L227), a kit\'s page (S208), a drawing\'s shot (L663), a review\'s open (L341), a note\'s open on a change the owner asks you to review (S514), a note\'s show for a draft the owner edited (S979) and your housekeeping\'s groups (S358).',
        () {
          expect(callsIn(skill), {
            'unit next',
            'unit done',
            'unit ask',
            'unit findings',
            'unit pass',
            'agent send',
            'decision settle',
            'thread reply',
            'wake land',
            'wake rest',
            'wake at',
            'routine set',
            'page open',
            'page new',
            'page shot',
            'review open',
            'note open',
            'note show',
            'chat ls',
            'project new',
          });
        },
      );

      test(
        'then a member asks its coordinator, never the owner, and opens no decisions or checks.',
        () {
          expect(
            skill,
            allOf(
              contains('A member asks its coordinator, never the owner'),
              contains('A member opens no decisions or checks.'),
            ),
          );
        },
      );

      test(
        'then a choice is a decision, something to do or look at a check, and an answer that ends in a choice ends its turn with `·` alone.',
        () {
          expect(
            skill,
            allOf(
              contains('a choice between ways to go is a decision'),
              contains('something for them to do or look at'),
              contains('Never ask in prose.'),
              contains('end your turn with `·` alone, its code unsaid.'),
            ),
          );
        },
      );

      test(
        'then a note of the owner\'s is answered whole in its thread, and its turn ends with `·` alone (S941).',
        () {
          expect(
            skill.replaceAll('\n  ', ' '),
            contains(
              '- Answer the owner\'s note whole in its thread, what you need from them too, never in your chat: '
              'end that turn with `·` alone.',
            ),
          );
        },
      );

      test(
        'then its description names the moment a pull request is opened, to open its review, or the owner asks for one (L341).',
        () {
          expect(
            skill
                .split('\n')
                .firstWhere((line) => line.startsWith('description: ')),
            contains(
              'when you open a pull request, to open its review, or the owner asks for one;',
            ),
          );
        },
      );

      test(
        'then its description names something asked at a time that comes back (S682).',
        () {
          expect(
            skill
                .split('\n')
                .firstWhere((line) => line.startsWith('description: ')),
            contains(
              'when the owner asks for something at a time that comes back,',
            ),
          );
        },
      );

      test(
        'then its description names a change to review or to show (S514).',
        () {
          expect(
            skill
                .split('\n')
                .firstWhere((line) => line.startsWith('description: ')),
            contains('or the owner asks for one; to review or show a change;'),
          );
        },
      );

      test(
        'then a screen that exists is drawn live from its capture until its shot matches, and a proposal from that drawing (fidelity/p2 D).',
        () {
          expect(
            skill,
            contains(
              'Draw a screen that exists live from its capture until `ruddr page shot` matches; a proposal,\n'
              'from that.',
            ),
          );
        },
      );

      test('then the states of a round are shot in one call (S810).', () {
        expect(skill, contains('Shoot states in one call.'));
      });

      test(
        'then a pull request you open has its review opened in the same turn, a branch\'s with --branch, and a change the owner asks to see or review, or you made for them to see, has its review opened, never a diff in your chat (L341, S514).',
        () {
          expect(
            skill,
            allOf(
              contains(
                'A pull request you open: open its review in the same turn, `ruddr review open <URL>`; a branch\'s,\n'
                '`--branch <name>`.',
              ),
              contains(
                'A change the owner asks to see or review, or you made for them to see, gets its\n'
                'review, never a diff in your chat.',
              ),
            ),
          );
        },
      );

      test(
        'then a change the owner asks you to review has its review opened first, each point a note on its lines, at a commit with --at, what to change and why, a summary or that all is well on the review itself, and your chat says only that it\'s open and how many notes (S514).',
        () {
          expect(
            skill,
            contains(
              'To review it, open its review first, then each point is a note\n'
              'on its lines, what to change and why:\n'
              '`ruddr note open <topic> --on <path>:<first>-<last> [--at <commit>]`; a summary, or that all is\n'
              'well, `--on review`. Your chat says only that it\'s open and how many notes.',
            ),
          );
        },
      );

      test(
        'then a draft the owner edited is read with its note\'s show, never pasted by them (S979).',
        () {
          expect(
            skill,
            contains(
              'A draft the owner edited: read it with `ruddr note show`, never ask them to paste it.\n',
            ),
          );
        },
      );

      test(
        'then your housekeeping\'s calls are for when you ask for it (S358).',
        () {
          expect(
            skill,
            contains(
              '- The owner\'s housekeeping, only when they ask for it: '
              '`ruddr chat ls`, `rename`, `archive`,\n  `delete`; '
              '`ruddr project new`, `rename`, `colour`, `note`, `archive`, `reopen`, `delete`.',
            ),
          );
        },
      );

      test(
        'then a routine whose runs need nothing said before starts fresh, but where a command was left running (S705).',
        () {
          expect(
            skill,
            contains(
              '`ruddr routine set <name> --cron "0 10 * * 0" <<\'MD\'`, with `--fresh`\n'
              '  when a run needs nothing said before; a command left running keeps the session.',
            ),
          );
        },
      );

      test('then the owner\'s answer is settled in that turn.', () {
        expect(
          skill,
          contains('On the owner\'s answer, settle it in that turn'),
        );
      });

      test('then no agent sends through the app\'s own send.', () {
        expect(
          skill,
          contains(
            'Ruddr\'s own send, the app\'s, is the owner\'s voice: never send '
            'through it.',
          ),
        );
      });

      test(
        'then your ask on a pull request or an issue is a message of yours, to answer as one (L734).',
        () {
          expect(
            skill,
            contains('Answer a `<ruddr-ask>` as the owner\'s message.'),
          );
        },
      );

      test(
        'then a thread\'s message comes tagged, and its tag is never written.',
        () {
          expect(
            skill,
            allOf(
              contains('`[thread t4 · <topic>] <their words>`'),
              contains('Never write the tag yourself.'),
            ),
          );
        },
      );

      test(
        'then a done goes on with a unit still in hand, else ends the turn, the next coming as a line, else says nothing waits.',
        () {
          expect(
            skill,
            allOf(
              contains(
                '`go on with S80 · ruddr unit next` for a unit still in hand: go on with it;',
              ),
              contains('else `end your turn: your next comes as a line`;'),
              contains('else that nothing waits.'),
            ),
          );
        },
      );

      test(
        'then it says how a refused call ends, and one written wrong (L702).',
        () {
          expect(
            skill,
            contains(
              'A refused `ruddr` call prints why and exits 1; one written wrong prints its help and exits 2.',
            ),
          );
        },
      );

      test(
        'then a unit can end in a report, handed in with --report, reviewed with no worktree and done as it passes (L702).',
        () {
          expect(
            skill,
            allOf(
              contains('or `--report <file>`'),
              contains('A report may have none.'),
              contains('or a report as done'),
            ),
          );
        },
      );

      test(
        'then a repeat parks a unit for the owner in round 3, and any findings at its coordinator from round 4 (L702).',
        () {
          expect(
            skill,
            contains(
              'In round 3, `--repeats` parks it for\n'
              '  the owner; from round 4, any findings park it at your coordinator.',
            ),
          );
        },
      );

      test('then a member\'s routine is its coordinator\'s to set (L702).', () {
        expect(skill, contains('A member\'s\n  coordinator sets it.'));
      });

      test(
        'then it teaches the here-document alone, naming no other agent and no `--file` (S609).',
        () {
          expect(
            skill,
            allOf(
              contains(
                "Pipe Markdown in with a quoted here-document, `<<'MD'`, so "
                r'`$` and backticks stay as written.',
              ),
              isNot(contains('--file')),
              isNot(contains('Codex')),
              isNot(contains('Grok')),
              isNot(contains('Antigravity')),
            ),
          );
        },
      );

      test('then it ends sending anything else to `ruddr --help`.', () {
        expect(skill.trimRight(), endsWith('Anything else: `ruddr --help`.'));
      });

      test(
        'then it stays a core, under 5 KB with your housekeeping (L227, S358).',
        () {
          expect(utf8.encode(skill).length, lessThan(5120));
        },
      );
    });
  });

  group('Given the top list `ruddr --help` prints,', () {
    late Set<String> listed;

    setUpAll(() async {
      final printed = await Process.run(
        Platform.resolvedExecutable,
        [
          '--packages=$client/.dart_tool/package_config.json',
          cliProgram,
          '--help',
        ],
        environment: {},
        includeParentEnvironment: false,
        stdoutEncoding: utf8,
      );
      listed = {
        for (final line in (printed.stdout as String).split('\n'))
          if (line.startsWith('  ')) line.substring(2, 20).trim(),
      };
    });

    group('when the skill is read,', () {
      late Set<String> taught;

      setUpAll(() async {
        taught = callsIn(
          await File('hooks/plugin/skills/ruddr/SKILL.md').readAsString(),
        );
      });

      test('then each call it names is one the list has.', () {
        expect(listed, containsAll(taught));
      });
    });
  });
}
