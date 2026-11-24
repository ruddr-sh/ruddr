import 'dart:convert';

import 'package:ruddr_server/src/decisions/asked_questions.dart';
import 'package:ruddr_server/src/decisions/decision_markdown.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../team/support/team_support.dart' show agentError;

/// Claude's AskUserQuestion call as decisions (S66; quiet.md, Nothing in
/// the state calls you): one per question, its `#` line the question, each
/// option `## A. <label>` with its description and a preview as a code
/// block under it, `## 1.` and on when it's multiSelect, in the topic its
/// header gives, else `asks`.
void main() {
  /// [decisions] as (topic, kind, Markdown).
  List<List<Object>> shown(List<AskedDecision> decisions) => [
    for (final decision in decisions)
      [decision.topic, decision.kind, decision.markdown],
  ];

  /// What reading [input] threw.
  Object? refusalOf(String input) {
    try {
      askedDecisions(input);
    } on Object catch (error) {
      return error;
    }
    return null;
  }

  test(
    'Given a call asking "Should the button be red or blue?", headed "Button color", '
    'its options Red and Blue each with a description and a preview, '
    'when its decisions are made, '
    'then it is one decision in topic button-color, for one option, '
    'its options lettered with their descriptions, and each preview a code block under its own.',
    () {
      final input = jsonEncode({
        'questions': [
          {
            'question': 'Should the button be red or blue?',
            'header': 'Button color',
            'options': [
              {
                'label': 'Red',
                'description': 'Warm, and it stands out.',
                'preview': '+-----+\n| Red |\n+-----+',
              },
              {
                'label': 'Blue',
                'description': 'Calm, and it reads as trustworthy.',
                'preview': '+------+\n| Blue |\n+------+',
              },
            ],
            'multiSelect': false,
          },
        ],
      });

      final decisions = askedDecisions(input);

      expect(shown(decisions), [
        [
          'button-color',
          DecisionKind.one,
          '# Should the button be red or blue?\n'
              '## A. Red\n'
              'Warm, and it stands out.\n'
              '\n'
              '```\n'
              '+-----+\n'
              '| Red |\n'
              '+-----+\n'
              '```\n'
              '## B. Blue\n'
              'Calm, and it reads as trustworthy.\n'
              '\n'
              '```\n'
              '+------+\n'
              '| Blue |\n'
              '+------+\n'
              '```',
        ],
      ]);
    },
  );

  test(
    'Given a multiSelect call asking "Which checks run?", headed "Checks", '
    'its options Lint and Tests with descriptions and no previews, '
    'when its decisions are made, '
    'then it is one decision in topic checks, any of whose options can be chosen, numbered.',
    () {
      final input = jsonEncode({
        'questions': [
          {
            'question': 'Which checks run?',
            'header': 'Checks',
            'options': [
              {'label': 'Lint', 'description': 'The analyzer, at once.'},
              {'label': 'Tests', 'description': 'The unit\'s tests.'},
            ],
            'multiSelect': true,
          },
        ],
      });

      final decisions = askedDecisions(input);

      expect(shown(decisions), [
        [
          'checks',
          DecisionKind.several,
          '# Which checks run?\n'
              '## 1. Lint\n'
              'The analyzer, at once.\n'
              '## 2. Tests\n'
              'The unit\'s tests.',
        ],
      ]);
    },
  );

  test(
    'Given a call of two questions, "Which library?" headed "Library" and '
    '"Which checks run?" headed "Checks", multiSelect, '
    'when its decisions are made, '
    'then they are two decisions, in its order, each of its own question in its own topic.',
    () {
      final input = jsonEncode({
        'questions': [
          {
            'question': 'Which library?',
            'header': 'Library',
            'options': [
              {'label': 'textf', 'description': 'Its own reading.'},
              {'label': 'markdown', 'description': 'A parse of our own.'},
            ],
            'multiSelect': false,
          },
          {
            'question': 'Which checks run?',
            'header': 'Checks',
            'options': [
              {'label': 'Lint', 'description': 'The analyzer.'},
              {'label': 'Tests', 'description': 'The tests.'},
            ],
            'multiSelect': true,
          },
        ],
      });

      final decisions = askedDecisions(input);

      expect(shown(decisions), [
        [
          'library',
          DecisionKind.one,
          '# Which library?\n'
              '## A. textf\n'
              'Its own reading.\n'
              '## B. markdown\n'
              'A parse of our own.',
        ],
        [
          'checks',
          DecisionKind.several,
          '# Which checks run?\n'
              '## 1. Lint\n'
              'The analyzer.\n'
              '## 2. Tests\n'
              'The tests.',
        ],
      ]);
    },
  );

  test(
    'Given a call whose option\'s preview holds a fenced code block of its own, '
    'when its decisions are made, '
    'then the preview\'s fence is longer than any run of backticks in it, '
    'so it stays the option\'s text whole.',
    () {
      final input = jsonEncode({
        'questions': [
          {
            'question': 'Which config?',
            'header': 'Config',
            'options': [
              {
                'label': 'YAML',
                'description': 'As the server reads it.',
                'preview': '```yaml\nport: 8740\n```',
              },
              {'label': 'None', 'description': 'The defaults.'},
            ],
            'multiSelect': false,
          },
        ],
      });

      final decisions = askedDecisions(input);

      expect(
        decisions.single.markdown,
        '# Which config?\n'
        '## A. YAML\n'
        'As the server reads it.\n'
        '\n'
        '````\n'
        '```yaml\n'
        'port: 8740\n'
        '```\n'
        '````\n'
        '## B. None\n'
        'The defaults.',
      );
    },
  );

  test(
    'Given a call whose first option Claude labels "Red (Recommended)", as its tool has it name its pick, '
    'when its decisions are made, '
    'then that option is the decision\'s recommendation, titled "Red".',
    () {
      final input = jsonEncode({
        'questions': [
          {
            'question': 'Should the button be red or blue?',
            'header': 'Button color',
            'options': [
              {
                'label': 'Red (Recommended)',
                'description': 'Warm, and it stands out.',
              },
              {'label': 'Blue', 'description': 'Calm.'},
            ],
            'multiSelect': false,
          },
        ],
      });

      final decision = askedDecisions(input).single;

      expect(
        decision.markdown,
        '# Should the button be red or blue?\n'
        '## A. Red {rec}\n'
        'Warm, and it stands out.\n'
        '## B. Blue\n'
        'Calm.',
      );
      expect(
        [
          for (final block in decisionBlocks(decision.markdown, decision.kind))
            [block.id, block.title, block.recommended],
        ],
        [
          ['q', null, false],
          ['ctx', null, false],
          ['A', 'Red', true],
          ['B', 'Blue', false],
        ],
      );
    },
  );

  test(
    'Given the header "Ação", in Portuguese, '
    'when it is made a topic, '
    'then it is acao: its accents folded to their letters.',
    () {
      final topic = askedTopic('Ação');

      expect(topic, 'acao');
    },
  );

  test(
    'Given the header "Auth: method 2", '
    'when it is made a topic, '
    'then it is auth-method-2: lowercase, each run of other characters a -.',
    () {
      final topic = askedTopic('Auth: method 2');

      expect(topic, 'auth-method-2');
    },
  );

  test(
    'Given the header "—", with no letter or digit, '
    'when it is made a topic, '
    'then it is asks.',
    () {
      final topic = askedTopic('—');

      expect(topic, 'asks');
    },
  );

  test(
    'Given no header, '
    'when it is made a topic, '
    'then it is asks.',
    () {
      final topic = askedTopic(null);

      expect(topic, 'asks');
    },
  );

  test(
    'Given a call asking "Where does it go?" with no header, '
    'when its decisions are made, '
    'then its decision is in topic asks.',
    () {
      final input = jsonEncode({
        'questions': [
          {
            'question': 'Where does it go?',
            'options': [
              {'label': 'Here', 'description': 'Beside the chat.'},
              {'label': 'There', 'description': 'In a window.'},
            ],
          },
        ],
      });

      final decisions = askedDecisions(input);

      expect(decisions.single.topic, 'asks');
    },
  );

  test(
    'Given an input that isn\'t JSON, '
    'when its decisions are made, '
    'then it is refused as invalid: it asks no question.',
    () {
      final refusal = refusalOf('Should the button be red?');

      expect(
        refusal,
        agentError(
          AgentErrorKind.invalid,
          'no question to ask: the input is an AskUserQuestion call\'s, '
          '{"questions": [{"question", "header", "options", "multiSelect"}]}',
        ),
      );
    },
  );

  test(
    'Given a call of no questions, '
    'when its decisions are made, '
    'then it is refused as invalid: it asks no question.',
    () {
      final refusal = refusalOf(jsonEncode({'questions': <Object>[]}));

      expect(
        refusal,
        agentError(
          AgentErrorKind.invalid,
          'no question to ask: the input is an AskUserQuestion call\'s, '
          '{"questions": [{"question", "header", "options", "multiSelect"}]}',
        ),
      );
    },
  );

  test(
    'Given a call asking "Which library?" with no options, '
    'when its decisions are made, '
    'then it is refused as invalid, as a decision of none is.',
    () {
      final refusal = refusalOf(
        jsonEncode({
          'questions': [
            {
              'question': 'Which library?',
              'header': 'Library',
              'options': <Object>[],
              'multiSelect': false,
            },
          ],
        }),
      );

      expect(
        refusal,
        agentError(
          AgentErrorKind.invalid,
          'a decision needs its options, "## A. <title>" and on; one with '
          'none is a check (--check)',
        ),
      );
    },
  );

  test(
    'Given a call asking "Which library?" whose second option has no label, '
    'when its decisions are made, '
    'then it is refused as invalid, naming the question.',
    () {
      final refusal = refusalOf(
        jsonEncode({
          'questions': [
            {
              'question': 'Which library?',
              'header': 'Library',
              'options': [
                {'label': 'textf', 'description': 'Its own reading.'},
                {'description': 'A parse of our own.'},
              ],
              'multiSelect': false,
            },
          ],
        }),
      );

      expect(
        refusal,
        agentError(
          AgentErrorKind.invalid,
          'an option of "Which library?" has no label',
        ),
      );
    },
  );

  test(
    'Given the one decision button-color/p1 a call opened, '
    'when the hook\'s words for it are made, '
    'then they name it, say its answer comes typed into its chat, and that the agent asks nothing again.',
    () {
      final reason = askedReason(['button-color/p1']);

      expect(
        reason,
        'The owner answers in Ruddr: your question is the decision '
        'button-color/p1, waiting in Needs you. Its answer comes typed into '
        'your chat, a line of a `<ruddr-watch>` message. Ask nothing again, '
        'neither in prose nor with AskUserQuestion.',
      );
    },
  );

  test(
    'Given the three decisions library/p1, checks/p1 and asks/p4 a call opened, '
    'when the hook\'s words for them are made, '
    'then they name all three, in order, and say their answers come typed into its chat.',
    () {
      final reason = askedReason(['library/p1', 'checks/p1', 'asks/p4']);

      expect(
        reason,
        'The owner answers in Ruddr: your questions are the decisions '
        'library/p1, checks/p1 and asks/p4, waiting in Needs you. Their '
        'answers come typed into your chat, as lines of a `<ruddr-watch>` '
        'message. Ask nothing again, neither in prose nor with '
        'AskUserQuestion.',
      );
    },
  );

  test(
    'Given a call whose options Claude labels "Explicit heading {#overview}" and "Use \\{#overview}", '
    'when its decisions are made, '
    'then each option is titled with its label as written, naming no state.',
    () {
      final input = jsonEncode({
        'questions': [
          {
            'question': 'Which heading syntax?',
            'options': [
              {'label': 'Explicit heading {#overview}'},
              {'label': r'Use \{#overview}'},
            ],
          },
        ],
      });

      final decision = askedDecisions(input).single;

      expect(
        [
          for (final block in decisionBlocks(
            decision.markdown,
            decision.kind,
          ).skip(2))
            (block.title, block.address),
        ],
        [('Explicit heading {#overview}', null), (r'Use \{#overview}', null)],
      );
    },
  );
}
