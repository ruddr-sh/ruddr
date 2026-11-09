import 'package:ruddr_server/src/decisions/decision_markdown.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../team/support/team_support.dart' show agentError;

/// A decision's Markdown in blocks (decisions.md, The decision's format):
/// `q` is the `#` line, `ctx` everything up to the first `##`, and each
/// option its letter, or its number with several choices.
void main() {
  /// [blocks] as (id, title, text, recommended).
  List<List<Object?>> shown(List<DecisionBlock> blocks) => [
    for (final block in blocks)
      [block.id, block.title, block.text, block.recommended],
  ];

  /// What reading [markdown] as [kind] threw.
  Object? refusalOf(String markdown, DecisionKind kind) {
    try {
      decisionBlocks(markdown, kind);
    } on Object catch (error) {
      return error;
    }
    return null;
  }

  test(
    'Given a question with its context and options A and B, the first marked {rec}, '
    'when it is read as one choice, '
    'then its blocks are q, ctx, A, the recommendation, and B.',
    () {
      final blocks = decisionBlocks(
        "# Where does the live app's window go?\n"
        "It's a frameless WebView2 with its own title bar.\n"
        '\n'
        '## A. Docked, with Pop out {rec}\n'
        'In the side panel, scaled to fit.\n'
        '## B. Always its own window\n'
        'Real size every time, snapped beside the app.',
        DecisionKind.one,
      );

      expect(shown(blocks), [
        ['q', null, "Where does the live app's window go?", false],
        [
          'ctx',
          null,
          "It's a frameless WebView2 with its own title bar.",
          false,
        ],
        [
          'A',
          'Docked, with Pop out',
          'In the side panel, scaled to fit.',
          true,
        ],
        [
          'B',
          'Always its own window',
          'Real size every time, snapped beside the app.',
          false,
        ],
      ]);
    },
  );

  test(
    'Given a question with options 1 and 2, both marked {rec}, '
    'when it is read as several choices, '
    'then its blocks are q, an empty ctx, and options 1 and 2, both recommended.',
    () {
      final blocks = decisionBlocks(
        '# Which next steps start now?\n'
        '## 1. Captures and the live view in the app {rec}\n'
        '## 2. The B harness {rec}',
        DecisionKind.several,
      );

      expect(shown(blocks), [
        ['q', null, 'Which next steps start now?', false],
        ['ctx', null, '', false],
        ['1', 'Captures and the live view in the app', '', true],
        ['2', 'The B harness', '', true],
      ]);
    },
  );

  test(
    'Given a check, "Close Ruddr on Windows" over one line, '
    'when it is read as a check, '
    'then its blocks are q and ctx.',
    () {
      final blocks = decisionBlocks(
        '# Close Ruddr on Windows\n'
        'The new build goes in the moment it closes.',
        DecisionKind.check,
      );

      expect(shown(blocks), [
        ['q', null, 'Close Ruddr on Windows', false],
        ['ctx', null, 'The new build goes in the moment it closes.', false],
      ]);
    },
  );

  test(
    'Given a context holding a fenced code block with a "## " line, then option A, '
    'when it is read as one choice, '
    'then the code block stays in ctx, and A is the one option.',
    () {
      final blocks = decisionBlocks(
        '# Which heading does the README keep?\n'
        '```markdown\n'
        '## Install\n'
        '```\n'
        '## A. Keep it',
        DecisionKind.one,
      );

      expect(shown(blocks), [
        ['q', null, 'Which heading does the README keep?', false],
        ['ctx', null, '```markdown\n## Install\n```', false],
        ['A', 'Keep it', '', false],
      ]);
    },
  );

  test(
    'Given Markdown whose first line is no "# " line, '
    'when it is read as one choice, '
    'then it is refused as invalid: it starts with its question.',
    () {
      expect(
        refusalOf('Where does the window go?\n## A. Docked', DecisionKind.one),
        agentError(
          AgentErrorKind.invalid,
          'a decision starts with its question, a "# " line',
        ),
      );
    },
  );

  test(
    'Given a question with no options, '
    'when it is read as one choice, '
    'then it is refused as invalid: one with none is a check.',
    () {
      expect(
        refusalOf('# Where does the window go?\nDocked.', DecisionKind.one),
        agentError(
          AgentErrorKind.invalid,
          'a decision needs its options, "## A. <title>" and on; one with '
          'none is a check (--check)',
        ),
      );
    },
  );

  test(
    'Given a check with option A, '
    'when it is read as a check, '
    'then it is refused as invalid: a check has no options.',
    () {
      expect(
        refusalOf('# Close Ruddr\n## A. Now', DecisionKind.check),
        agentError(
          AgentErrorKind.invalid,
          'a check has no options: its one answer is Done',
        ),
      );
    },
  );

  test(
    'Given options 1 and 2, '
    'when they are read as one choice, '
    'then they are refused as invalid: options are lettered.',
    () {
      expect(
        refusalOf(
          '# Which first?\n## 1. Parser\n## 2. Lexer',
          DecisionKind.one,
        ),
        agentError(
          AgentErrorKind.invalid,
          'option "1" where "A" goes: options are lettered A, B, C… in '
          'order, or numbered with --several',
        ),
      );
    },
  );

  test(
    'Given options A and B, '
    'when they are read as several choices, '
    'then they are refused as invalid: with --several, options are numbered.',
    () {
      expect(
        refusalOf(
          '# Which first?\n## A. Parser\n## B. Lexer',
          DecisionKind.several,
        ),
        agentError(
          AgentErrorKind.invalid,
          'option "A" where "1" goes: with --several, options are numbered '
          '1, 2, 3… in order',
        ),
      );
    },
  );

  test(
    'Given options A and C, '
    'when they are read as one choice, '
    'then they are refused as invalid: C stands where B goes.',
    () {
      expect(
        refusalOf(
          '# Which first?\n## A. Parser\n## C. Lexer',
          DecisionKind.one,
        ),
        agentError(
          AgentErrorKind.invalid,
          'option "C" where "B" goes: options are lettered A, B, C… in '
          'order, or numbered with --several',
        ),
      );
    },
  );

  test(
    'Given a "## Notes" heading after option A, '
    'when it is read as one choice, '
    'then it is refused as invalid: it is no option.',
    () {
      expect(
        refusalOf('# Which first?\n## A. Parser\n## Notes', DecisionKind.one),
        agentError(
          AgentErrorKind.invalid,
          '"## Notes" is no option: an option\'s heading is "## A. <title>"',
        ),
      );
    },
  );
}
