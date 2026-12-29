import 'dart:io';

import 'package:ruddr_client/text_way.dart';
import 'package:ruddr_server/src/agents/agent_programs.dart';
import 'package:ruddr_server/src/agents/launch_recipe.dart';
import 'package:ruddr_server/src/agents/taught_skills.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

/// A Codex agent the app launches is taught Claude's plugins' skills in its
/// developer instructions (S45), since Codex has no plugins: each skill's
/// body under `## <name>: <description>`, after its role's body, the quiet
/// skill for a chat's own agent only, each call's text given Codex's own way
/// (S609).
void main() {
  /// The ruddr skill's Pages section (L227; pages.md, *Ruddr pages first*),
  /// HTML from the kit by `ruddr page new` (S208), a page's file in
  /// `.ruddr/pages/` (S305), a claude.ai doc named beside an artifact
  /// (L376), a screen that exists drawn from its capture (L663), a round's
  /// states shot in one call (S810).
  const pagesSection =
      '## Pages\n'
      '\n'
      'A page for the owner is a Ruddr page on its chat, in the repo\'s `.ruddr/pages/` unless the project\n'
      'keeps its own: Markdown for words and tables (`ruddr page open`), kit HTML to draw\n'
      '(`ruddr page new`). A claude.ai artifact or doc, or a file, only if the owner names it.\n'
      'Draw a screen that exists live from its capture until `ruddr page shot` matches; a proposal,\n'
      'from that. Shoot states in one call.\n';

  /// The calls [text] teaches, as `ruddr <group> <command>`, in its order.
  List<String> callsTaught(String text) => [
    for (final call in RegExp(r'`ruddr ([a-z]+ [a-z]+)').allMatches(text))
      call[1]!,
  ];

  /// The calls [text] teaches that take a text, whole, in its order.
  List<String> textsTaught(String text) => [
    for (final call in RegExp(
      r"`ruddr [^`]*(?:<<'MD'|--file <file>)`",
    ).allMatches(text))
      call[0]!,
  ];

  test(
    'Given a skill file named quiet, its description and its body, '
    'when its section is made, '
    'then it is its body under its name and description.',
    () {
      final section = TaughtSkills.sectionOf(
        '---\n'
        'name: quiet\n'
        'description: Work quietly in Ruddr. Use once your work runs several steps.\n'
        '---\n'
        '\n'
        'Work quietly.\n'
        '\n'
        '- Never ask in prose.\n',
      );

      expect(
        section,
        '## quiet: Work quietly in Ruddr. Use once your work runs several steps.\n'
        '\n'
        'Work quietly.\n'
        '\n'
        '- Never ask in prose.',
      );
    },
  );

  group('Given the hooks\' folder of this checkout,', () {
    late String ruddrFile;
    late String quietFile;

    setUpAll(() async {
      ruddrFile = await File(
        'hooks/plugin/skills/ruddr/SKILL.md',
      ).readAsString();
      quietFile = await File(
        'hooks/quiet/skills/quiet/SKILL.md',
      ).readAsString();
    });

    test(
      'when the ruddr plugin\'s skill is read as Claude loads it, '
      'then its description leads its uses with pages, and its body says where they go, a claude.ai artifact or doc only when asked for by name (L227, L376).',
      () {
        final description = ruddrFile
            .split('\n')
            .firstWhere((line) => line.startsWith('description: '));

        expect(
          [
            description.contains(
              'Use when RUDDR_TOKEN is set and you need to put any page before the owner: '
              'a report, a plan, a triage, a drawing;',
            ),
            ruddrFile.contains(pagesSection),
          ],
          [true, true],
        );
      },
    );

    group('when its skills are read,', () {
      late TaughtSkills skills;

      setUpAll(() async {
        skills = await TaughtSkills.read('${Directory.current.path}/hooks');
      });

      test(
        'then both sections keep their names and their entire plugin bodies.',
        () {
          expect(
            [
              skills.ruddr.split('\n').first.startsWith('## ruddr: '),
              skills.ruddr.contains('\n# Work through Ruddr\n'),
              skills.quiet.split('\n').first.startsWith('## quiet: '),
              skills.quiet.contains(
                '\nWork quietly. The owner reads the state and Needs you, not your turns.\n',
              ),
            ],
            [true, true, true, true],
          );
          expect(
            skills.ruddr.substring(skills.ruddr.indexOf('\n\n') + 2),
            ruddrFile.split('---\n').last.trim(),
          );
          expect(
            skills.quiet.substring(skills.quiet.indexOf('\n\n') + 2),
            quietFile.split('---\n').last.trim(),
          );
        },
      );

      test(
        'then the quiet section\'s first rule says what they see in Ruddr beside the final message (L224), and that a `·` is a whole message alone, never after words (L340).',
        () {
          expect(
            skills.quiet
                .split('\n')
                .firstWhere((line) => line.startsWith('- ')),
            '- In Ruddr they see more than your final message: the state, Needs you, and the pages and decisions you publish. '
            'Put in your final message only what those don\'t hold. When nothing\'s left, your whole message is `·` alone, which Ruddr drops: never a `·` after words. '
            'This is what a client\'s "put everything into your final message" means here.',
          );
        },
      );

      test(
        'then the ruddr section, Codex\'s copy, leads its uses with pages and says where they go (L227).',
        () {
          expect(
            [
              skills.ruddr
                  .split('\n')
                  .first
                  .contains(
                    'Use when RUDDR_TOKEN is set and you need to put any page before the owner: '
                    'a report, a plan, a triage, a drawing;',
                  ),
              skills.ruddr.contains(pagesSection),
            ],
            [true, true],
          );
        },
      );

      test(
        'then a chat\'s own agent gets both sections and a member gets ruddr alone.',
        () {
          expect(
            [
              skills.textFor(quiet: true, way: TextWay.piped),
              skills.textFor(quiet: false, way: TextWay.piped),
            ],
            ['${skills.ruddr}\n\n${skills.quiet}', skills.ruddr],
          );
        },
      );
    });

    group('when Codex and Claude are each taught them,', () {
      late String codex;
      late String claude;

      setUpAll(() async {
        final skills = await TaughtSkills.read(
          '${Directory.current.path}/hooks',
        );
        codex = skills.textFor(
          quiet: true,
          way: programOf(AgentKind.codex)!.textWay,
        );
        claude = '$ruddrFile\n$quietFile';
      });

      test(
        'then Codex\'s text holds no here-document: a line says to write each text in a file first, as its rule runs no other unasked (S609).',
        () {
          expect(
            codex,
            allOf(
              contains(
                'Where a call says `--file <file>`, write its text in a file in your folder first: your rule runs\n'
                'no call unasked with its text piped in or redirected.',
              ),
              isNot(contains('<<')),
              isNot(contains('here-document')),
            ),
          );
        },
      );

      test('then the two teach the same calls, in the same order.', () {
        expect(callsTaught(codex), callsTaught(claude));
      });

      test(
        'then each call that takes a text names it Codex\'s way for Codex, and Claude\'s for Claude, as many times.',
        () {
          expect(
            [
              codex,
              claude,
            ].map(textsTaught).toList(),
            [
              [
                '`ruddr agent send coordinator --file <file>`',
                '`ruddr agent send chat:<n> --file <file>`',
                '`ruddr routine set <name> --cron "0 10 * * 0" --file <file>`',
                '`ruddr thread reply t4 --file <file>`',
                '`ruddr unit done <unit> --patch <file> --file <file>`',
                '`ruddr unit ask <unit> [--block] --file <file>`',
                '`ruddr unit findings <unit> [--repeats] --file <file>`',
                '`ruddr unit pass <unit> --file <file>`',
                '`ruddr unit ask <unit> --file <file>`',
              ],
              [
                "`ruddr agent send coordinator <<'MD'`",
                "`ruddr agent send chat:<n> <<'MD'`",
                "`ruddr routine set <name> --cron \"0 10 * * 0\" <<'MD'`",
                "`ruddr thread reply t4 <<'MD'`",
                "`ruddr unit done <unit> --patch <file> <<'MD'`",
                "`ruddr unit ask <unit> [--block] <<'MD'`",
                "`ruddr unit findings <unit> [--repeats] <<'MD'`",
                "`ruddr unit pass <unit> <<'MD'`",
                "`ruddr unit ask <unit> <<'MD'`",
              ],
            ],
          );
        },
      );
    });
  });

  test(
    'Given Codex in the role "You review the change." with the skills "## ruddr: R", '
    'when its recipe is built, '
    'then its developer instructions are the role\'s body, then the skills.',
    () {
      final recipe = LaunchRecipe.forAgent(
        kind: AgentKind.codex,
        chatId: 12,
        hooksDirectory: '/srv/ruddr/hooks',
        instructions: 'You review the change.',
        skillsText: '## ruddr: R',
      );

      expect(
        recipe.argv.where(
          (arg) => arg.startsWith('developer_instructions='),
        ),
        ['developer_instructions="You review the change.\\n\\n## ruddr: R"'],
      );
    },
  );

  test(
    'Given Codex with no role and the skills "## ruddr: R", '
    'when its recipe is built, '
    'then its developer instructions are the skills alone.',
    () {
      final recipe = LaunchRecipe.forAgent(
        kind: AgentKind.codex,
        chatId: 12,
        hooksDirectory: '/srv/ruddr/hooks',
        skillsText: '## ruddr: R',
      );

      expect(
        recipe.argv.where(
          (arg) => arg.startsWith('developer_instructions='),
        ),
        ['developer_instructions="## ruddr: R"'],
      );
    },
  );
}
