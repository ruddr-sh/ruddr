import 'package:ruddr_server/src/agents/agent_programs.dart';
import 'package:ruddr_server/src/agents/command_apart.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import 'support/agent_boxes.dart';
import 'support/pull_world.dart' show claudeScreen;

/// Which text goes into an agent's box with a command's name in a paste of its
/// own (S786): a command whose words the box may fold, and nothing else. And
/// that command is known in its box, its words folded there, as each agent
/// folds them (its probe of 2026-12-26).
void main() {
  final claude = programOf(AgentKind.claude)!;

  test(
    'Given "/goal The build is green", '
    'when it\'s asked what goes in apart, '
    'then nothing does: no box folds so short a line.',
    () {
      expect(commandApart('/goal The build is green', claude), isNull);
    },
  );

  test(
    'Given a /goal whose words are one line of 900 characters, '
    'when it\'s asked what goes in apart, '
    'then "/goal " does.',
    () {
      final text = '/goal ${'The build is green.'.padRight(900, '!')}';

      expect(commandApart(text, claude), '/goal ');
    },
  );

  test(
    'Given the skill "/tide:review" with two short lines of words, '
    'when it\'s asked what goes in apart, '
    'then "/tide:review " does.',
    () {
      expect(
        commandApart(
          '/tide:review Look at the parser.\nThen at its tests.',
          claude,
        ),
        '/tide:review ',
      );
    },
  );

  test(
    'Given a /goal whose words come after three blank lines, '
    'when it\'s asked what goes in apart, '
    'then "/goal " alone does, with none of those lines.',
    () {
      expect(commandApart('/goal \n\n\nThe build is green.', claude), '/goal ');
    },
  );

  test(
    'Given a message of two lines that starts with the path /srv/atlas/notes.txt, '
    'when it\'s asked what goes in apart, '
    'then nothing does.',
    () {
      expect(
        commandApart(
          '/srv/atlas/notes.txt is out of date.\nMend it.',
          claude,
        ),
        isNull,
      );
    },
  );

  test(
    'Given a message of two lines that names /goal in its first, '
    'when it\'s asked what goes in apart, '
    'then nothing does.',
    () {
      expect(
        commandApart('Set it with /goal first.\nThen go on.', claude),
        isNull,
      );
    },
  );

  /// "/goal", its words of six lines and 1,100 characters.
  final goal =
      '/goal The build is green.\n\n- The tests pass.\n\nThen stop.\n'
      '${'Go on.'.padRight(1100, '!')}';

  test(
    'Given a /goal of six lines in Claude\'s box, its words folded as "[Pasted text #1 +5 lines]", '
    'when its box is asked whether it holds that goal, '
    'then it does.',
    () {
      final screen = claudeScreen('/goal [Pasted text #1 +5 lines]');

      expect(
        programOf(
          AgentKind.claude,
        )!.lostEnter!.heldIn(screen, goal, command: '/goal '),
        isTrue,
      );
    },
  );

  test(
    'Given a /goal of 1,170 characters in Codex\'s box, its words folded as "[Pasted Content 1164 chars]", '
    'when its box is asked whether it holds that goal, '
    'then it does.',
    () {
      final screen = codexScreen('/goal [Pasted Content 1164 chars]');

      expect(
        programOf(
          AgentKind.codex,
        )!.lostEnter!.heldIn(screen, goal, command: '/goal '),
        isTrue,
      );
    },
  );

  test(
    'Given a /goal of 1,170 characters in Antigravity\'s box, its words folded as "[Pasted text #1 1164 chars]", '
    'when its box is asked whether it holds that goal, '
    'then it does.',
    () {
      final screen = antigravityScreen('/goal [Pasted text #1 1164 chars]');

      expect(
        programOf(
          AgentKind.antigravity,
        )!.lostEnter!.heldIn(screen, goal, command: '/goal '),
        isTrue,
      );
    },
  );

  test(
    'Given a /goal of six lines in Grok\'s box, its words folded as "[Pasted: 6 lines]", '
    'when its box is asked whether it holds that goal, '
    'then it does.',
    () {
      final screen = grokScreen('/goal [Pasted: 6 lines]');

      expect(
        programOf(
          AgentKind.grok,
        )!.lostEnter!.heldIn(screen, goal, command: '/goal '),
        isTrue,
      );
    },
  );

  test(
    'Given "/plan" with folded words in Codex\'s box, '
    'when its box is asked whether it holds a /goal of yours, '
    'then it does not.',
    () {
      final screen = codexScreen('/plan [Pasted Content 1164 chars]');

      expect(
        programOf(
          AgentKind.codex,
        )!.lostEnter!.heldIn(screen, goal, command: '/goal '),
        isFalse,
      );
    },
  );

  test(
    'Given the skill /harbor with a picture in Claude\'s box, as "/harbor [Image #1] Look at it", '
    'when its box is asked whether it holds that message, '
    'then it does.',
    () {
      final screen = claudeScreen('/harbor [Image #1] Look at it');

      expect(
        claude.lostEnter!.heldIn(
          screen,
          '/harbor Look at it',
          images: 1,
          command: '/harbor ',
        ),
        isTrue,
      );
    },
  );

  test(
    'Given the skill /harbor with a picture in Claude\'s box, as a server before typed it, "[Image #1] /harbor Look at it", '
    'when its box is asked whether it holds that message, '
    'then it does.',
    () {
      final screen = claudeScreen('[Image #1] /harbor Look at it');

      expect(
        claude.lostEnter!.heldIn(
          screen,
          '/harbor Look at it',
          images: 1,
          command: '/harbor ',
        ),
        isTrue,
      );
    },
  );
}
