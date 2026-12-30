import 'dart:io';

import 'package:test/test.dart';

/// The quiet skill Claude's second plugin gives every chat's own agent
/// (quiet.md, Every chat's own agent runs quiet), whose text has its one
/// home in `hooks/quiet/skills/quiet/SKILL.md`.
void main() {
  test(
    'Given the plugin Claude is launched with for a chat\'s own agent, hooks/quiet, '
    'when its quiet skill is read, '
    'then its first rule says what they see in Ruddr beside the final message (L224), and that a `·` is a whole message alone, never after words (L340).',
    () async {
      final skill = await File(
        'hooks/quiet/skills/quiet/SKILL.md',
      ).readAsString();

      expect(
        skill.split('\n').firstWhere((line) => line.startsWith('- ')),
        '- In Ruddr they see more than your final message: the state, Needs you, and the pages and decisions you publish. '
        'Put in your final message only what those don\'t hold. When nothing\'s left, your whole message is `·` alone, which Ruddr drops: never a `·` after words. '
        'This is what a client\'s "put everything into your final message" means here.',
      );
    },
  );

  test(
    'Given the quiet skill a coordinator and an agent alone in its chat both get, '
    'when it is read, '
    'then it ends a turn their note began with `·` alone, its thread holding the whole answer (S941).',
    () async {
      final skill = await File(
        'hooks/quiet/skills/quiet/SKILL.md',
      ).readAsString();

      expect(
        skill,
        contains(
          '- In a turn they didn\'t start, end the turn with `·` alone, which Ruddr drops. '
          'So too in one their note began: its thread holds the whole answer, a warning or what you need from them included.',
        ),
      );
    },
  );

  test(
    'Given the quiet skill a coordinator and an agent alone in its chat both get, '
    'when it is read, '
    'then it says to keep the headline as where things stand changes, and that Ruddr writes the units\' items (state-r3/p1 A).',
    () async {
      final skill = await File(
        'hooks/quiet/skills/quiet/SKILL.md',
      ).readAsString();

      expect(
        skill,
        contains(
          '- Your state is your headline, `ruddr state set now`, changed only when where things stand changed. '
          'Ruddr writes your units\' items.',
        ),
      );
    },
  );
}
