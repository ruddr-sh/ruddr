import 'dart:io';

import 'package:ruddr_server/src/agents/codex_skills.dart';
import 'package:ruddr_server/src/agents/launch_recipe.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

/// A Codex agent the app launches is taught Claude's plugins' skills in its
/// developer instructions (S45), since Codex has no plugins: each skill's
/// body under `## <name>: <description>`, after its role's body, the quiet
/// skill for a chat's own agent only.
void main() {
  test(
    'Given a skill file named quiet, its description and its body, '
    'when its section is made, '
    'then it is its body under its name and description.',
    () {
      final section = CodexSkills.sectionOf(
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

    group('when its skills are read,', () {
      late CodexSkills skills;

      setUpAll(() async {
        skills = await CodexSkills.read('${Directory.current.path}/hooks');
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
        'then the quiet section\'s first rule says what they see in Ruddr beside the final message (L224).',
        () {
          expect(
            skills.quiet
                .split('\n')
                .firstWhere((line) => line.startsWith('- ')),
            '- In Ruddr they see more than your final message: the state, Needs you, and the pages and decisions you publish. '
            'Put in your final message only what those don\'t hold, and end with `·` when nothing\'s left. '
            'This is what a client\'s "put everything into your final message" means here.',
          );
        },
      );

      test(
        'then a chat\'s own agent gets both sections and a member gets ruddr alone.',
        () {
          expect(
            [skills.textFor(quiet: true), skills.textFor(quiet: false)],
            ['${skills.ruddr}\n\n${skills.quiet}', skills.ruddr],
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
        codexSkills: '## ruddr: R',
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
        codexSkills: '## ruddr: R',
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
