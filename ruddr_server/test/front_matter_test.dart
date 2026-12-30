import 'package:ruddr_server/src/agents/taught_skills.dart';
import 'package:test/test.dart';

/// A skill's front matter reads as a role's does, whatever ends its lines
/// (L721).
void main() {
  group(
    "Given a skill's file whose lines end as Windows ends them, named dock, for \"Moor a boat\", its body \"Tie it.\",",
    () {
      const skill =
          '---\r\nname: dock\r\ndescription: Moor a boat\r\n---\r\n\r\n'
          'Tie it.\r\n';

      test(
        'when an agent is taught it, '
        'then its section has its name, what it\'s for and its body.',
        () {
          final section = TaughtSkills.sectionOf(skill);

          expect(section, '## dock: Moor a boat\n\nTie it.');
        },
      );

      test(
        'when its body is read, '
        'then nothing of its front matter is in it.',
        () {
          final body = TaughtSkills.bodyOf(skill);

          expect(body, 'Tie it.');
        },
      );
    },
  );

  test(
    'Given a skill\'s file whose front matter nothing closes, '
    'when its body is read, '
    'then it is the whole file.',
    () {
      final body = TaughtSkills.bodyOf('---\nname: dock\n');

      expect(body, '---\nname: dock');
    },
  );
}
