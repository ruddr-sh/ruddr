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

  /// The options of [blocks] as (id, title, recommended, address).
  List<(String, String?, bool, String?)> addressed(
    List<DecisionBlock> blocks,
  ) => [
    for (final block in blocks.skip(2))
      (block.id, block.title, block.recommended, block.address),
  ];

  /// What reading [markdown] as [kind] threw, with [addresses] and as
  /// [written] now when given.
  Object? refusalOf(
    String markdown,
    DecisionKind kind, {
    bool addresses = false,
    bool written = false,
  }) {
    try {
      decisionBlocks(
        markdown,
        kind,
        addresses: addresses,
        written: written,
      );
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

  test(
    'Given a decision written from S181 on whose option A, recommended, names #a-dropdown after {rec}, B names #b-tabs, and C, "Not now", names none, '
    'when it is read as one choice with addresses, '
    'then A is recommended at #a-dropdown, B is at #b-tabs and C has no address, each title without its marks.',
    () {
      final blocks = decisionBlocks(
        '# The model: a dropdown or tabs?\n'
        '## A. A dropdown in every card {rec} {#a-dropdown}\n'
        '## B. Tabs up to five {#b-tabs}\n'
        '## C. Not now',
        DecisionKind.one,
        addresses: true,
      );

      expect(addressed(blocks), [
        ('A', 'A dropdown in every card', true, '#a-dropdown'),
        ('B', 'Tabs up to five', false, '#b-tabs'),
        ('C', 'Not now', false, null),
      ]);
    },
  );

  test(
    'Given a decision written from S181 on whose option 1 names #s-captures before {rec}, '
    'when it is read as several choices with addresses, '
    'then 1 is recommended at #s-captures.',
    () {
      final blocks = decisionBlocks(
        '# Which next steps start now?\n'
        '## 1. Captures in the app {#s-captures} {rec}',
        DecisionKind.several,
        addresses: true,
      );

      expect(addressed(blocks), [
        ('1', 'Captures in the app', true, '#s-captures'),
      ]);
    },
  );

  test(
    'Given a decision whose option B names both #b-tabs and #b-list, '
    'when it is written now as one choice with addresses, '
    'then it is refused as invalid: an option names the one state it is drawn in.',
    () {
      expect(
        refusalOf(
          '# The model?\n## A. A dropdown\n## B. Tabs {#b-tabs} {#b-list}',
          DecisionKind.one,
          addresses: true,
          written: true,
        ),
        agentError(
          AgentErrorKind.invalid,
          'option "B" names 2 states, #b-tabs and #b-list: an option names '
          'the one it\'s drawn in, as {#a-optb}',
        ),
      );
    },
  );

  test(
    'Given a stored version with addresses whose option B, recommended, names both #b-tabs and #b-list, '
    'when it is read as one choice, '
    'then B keeps both in its title, recommended, and names no state, so the read never fails.',
    () {
      final blocks = decisionBlocks(
        '# The model?\n## A. A dropdown\n## B. Tabs {#b-tabs} {rec} {#b-list}',
        DecisionKind.one,
        addresses: true,
      );

      expect(addressed(blocks), [
        ('A', 'A dropdown', false, null),
        ('B', 'Tabs {#b-tabs} {#b-list}', true, null),
      ]);
    },
  );

  test(
    'Given a decision stored before S181 whose option A is headed "Explicit heading {#overview}" and B "Show {#overview} {rec} {#details}", '
    'when it is read as one choice without addresses, '
    'then each is titled as written, B not recommended, and neither names a state, as before S181.',
    () {
      final blocks = decisionBlocks(
        '# Which documentation example?\n'
        '## A. Explicit heading {#overview}\n'
        '## B. Show {#overview} {rec} {#details}',
        DecisionKind.one,
      );

      expect(addressed(blocks), [
        ('A', 'Explicit heading {#overview}', false, null),
        ('B', 'Show {#overview} {rec} {#details}', false, null),
      ]);
    },
  );

  test(
    'Given a decision written from S181 on whose version has A at #a-dropdown and B at #b-tabs, '
    'when B is patched with addresses to name #b-list, '
    'then B is at #b-list and A keeps #a-dropdown.',
    () {
      final patched = patchedDecision(
        '# The model?\n'
            '## A. A dropdown {#a-dropdown}\n'
            '## B. Tabs {#b-tabs}',
        DecisionKind.one,
        'B',
        '## B. Tabs {#b-list}',
        addresses: true,
      );

      expect(
        addressed(decisionBlocks(patched, DecisionKind.one, addresses: true)),
        [
          ('A', 'A dropdown', false, '#a-dropdown'),
          ('B', 'Tabs', false, '#b-list'),
        ],
      );
    },
  );

  test(
    'Given a decision written from S181 on whose version has B at #b-tabs, '
    'when B is patched with addresses to name both #b-list and #b-grid, '
    'then it is refused as invalid: an option names the one state it is drawn in.',
    () {
      Object? refusal;
      try {
        patchedDecision(
          '# The model?\n## A. A dropdown\n## B. Tabs {#b-tabs}',
          DecisionKind.one,
          'B',
          '## B. Tabs {#b-list} {#b-grid}',
          addresses: true,
        );
      } on Object catch (error) {
        refusal = error;
      }

      expect(
        refusal,
        agentError(
          AgentErrorKind.invalid,
          'option "B" names 2 states, #b-list and #b-grid: an option names '
          'the one it\'s drawn in, as {#a-optb}',
        ),
      );
    },
  );

  test(
    'Given a decision written from S181 on whose lines end in a carriage return and a line feed, as a file written on Windows, '
    'when it is read as one choice with addresses, '
    'then its question and options read as with line feeds, B at #b-tabs.',
    () {
      final blocks = decisionBlocks(
        '# The model?\r\n'
        'Two ways.\r\n'
        '## A. A dropdown {rec}\r\n'
        'One list.\r\n'
        '## B. Tabs {#b-tabs}\r\n',
        DecisionKind.one,
        addresses: true,
      );

      expect(
        [
          [blocks[0].text, blocks[1].text],
          addressed(blocks),
        ],
        [
          ['The model?', 'Two ways.'],
          [
            ('A', 'A dropdown', true, null),
            ('B', 'Tabs', false, '#b-tabs'),
          ],
        ],
      );
    },
  );
}
