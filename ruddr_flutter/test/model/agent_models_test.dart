import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/chat.dart';

// An agent's models, each with the efforts it takes (L274; picker.md,
// *Effort*): a model picked keeps the effort where it takes it, else takes
// the highest it takes below it, else its lowest, and one that takes none
// is picked with none, `''`. Which effort stands below which is the
// agent's own lists' order.

void main() {
  group(
    'Given Codex listing sol at low to max, luna at low to xhigh, and spark at high and max,',
    () {
      const codex = AgentModels(
        agent: AgentKind.codex,
        models: ['luna', 'sol'],
        efforts: ['low', 'medium', 'high', 'xhigh', 'max'],
        listed: [
          ListedModel('luna', ['low', 'medium', 'high', 'xhigh']),
          ListedModel('sol', ['low', 'medium', 'high', 'xhigh', 'max']),
          ListedModel('spark', ['high', 'max']),
        ],
      );

      test('when luna is picked at max, '
          'then it takes xhigh, the highest it takes below max.', () {
        expect(codex.effortWith('luna', 'max'), 'xhigh');
      });

      test('when sol is picked at high, '
          'then it keeps high.', () {
        expect(codex.effortWith('sol', 'high'), 'high');
      });

      test('when spark is picked at low, '
          'then it takes high, its lowest, as it takes none below low.', () {
        expect(codex.effortWith('spark', 'low'), 'high');
      });

      test('when spark is picked at xhigh, '
          'then it takes high, the highest it takes below xhigh.', () {
        expect(codex.effortWith('spark', 'xhigh'), 'high');
      });

      test('when luna is picked with no effort named, '
          'then it names none.', () {
        expect(codex.effortWith('luna', null), isNull);
      });

      test("when luna's effort is read at max, which it doesn't take, "
          "then it runs at none, ''.", () {
        expect(codex.effortAt('luna', 'max'), '');
      });

      test("when sol's effort is read at max, "
          'then it runs at max, which it takes.', () {
        expect(codex.effortAt('sol', 'max'), 'max');
      });

      test(
        "when the effort astra runs at is read at max, astra a model its list doesn't hold, "
        'then it runs at max, as its own list is unknown.',
        () {
          expect(codex.effortAt('astra', 'max'), 'max');
        },
      );

      test(
        "when the effort astra runs at is read with none known, astra a model its list doesn't hold, "
        'then none is known, as its own list is unknown.',
        () {
          expect(codex.effortAt('astra', null), isNull);
        },
      );

      test("when spark's efforts are read, "
          'then they are high and max, its own.', () {
        expect(codex.effortsOf('spark'), ['high', 'max']);
      });

      test("when a model it doesn't list is read, "
          'then its efforts are the tabs\' together, low to max.', () {
        expect(codex.effortsOf('astra'), [
          'low',
          'medium',
          'high',
          'xhigh',
          'max',
        ]);
      });
    },
  );

  group('Given Claude listing Opus at low to max and Haiku 4.5 at none,', () {
    const claude = AgentModels(
      agent: AgentKind.claude,
      models: ['Opus'],
      efforts: ['low', 'medium', 'high', 'xhigh', 'max'],
      listed: [
        ListedModel('Opus', ['low', 'medium', 'high', 'xhigh', 'max']),
        ListedModel('Haiku 4.5', []),
      ],
    );

    test('when Haiku 4.5 is picked at max, '
        "then it takes none, ''.", () {
      expect(claude.effortWith('Haiku 4.5', 'max'), '');
    });

    test('when the effort Haiku 4.5 runs at is read with none known yet, '
        "then it runs at none, ''.", () {
      expect(claude.effortAt('Haiku 4.5', null), '');
    });

    test('when the effort Opus runs at is read with none known yet, '
        "then it runs at none, '', as its own list is known.", () {
      expect(claude.effortAt('Opus', null), '');
    });

    test('when Opus is picked from Haiku 4.5, which runs on no effort, '
        'then it takes low, its lowest.', () {
      expect(claude.effortWith('Opus', ''), 'low');
    });
  });

  group(
    'Given Codex listing gpt-5 at minimal, low, medium and high, its tabs at low to max,',
    () {
      const codex = AgentModels(
        agent: AgentKind.codex,
        models: ['sol'],
        efforts: ['low', 'medium', 'high', 'xhigh', 'max'],
        listed: [
          ListedModel('sol', ['low', 'medium', 'high', 'xhigh', 'max']),
          ListedModel('gpt-5', ['minimal', 'low', 'medium', 'high']),
        ],
      );

      test('when gpt-5 is picked from a model that runs on no effort, '
          'then it takes minimal, its lowest.', () {
        expect(codex.effortWith('gpt-5', ''), 'minimal');
      });

      test('when gpt-5 is picked at max, '
          'then it takes high, the highest it takes below max.', () {
        expect(codex.effortWith('gpt-5', 'max'), 'high');
      });
    },
  );

  test('Given Haiku 4.5 at none, '
      'when what it runs on is said, '
      'then it reads Haiku 4.5 alone.', () {
    expect(const RunsOn('Haiku 4.5', '').label, 'Haiku 4.5');
  });

  test(
    "Given Codex's tabs together at low, high and medium, as the server gathers them model by model, sol listing low and high, luna low, medium and high, and limited low and medium, "
    'when limited is picked at high, '
    'then it takes medium, the highest it takes below high, as luna orders them.',
    () {
      const codex = AgentModels(
        agent: AgentKind.codex,
        models: ['sol', 'luna'],
        efforts: ['low', 'high', 'medium'],
        listed: [
          ListedModel('sol', ['low', 'high']),
          ListedModel('luna', ['low', 'medium', 'high']),
          ListedModel('limited', ['low', 'medium']),
        ],
      );

      expect(codex.effortWith('limited', 'high'), 'medium');
    },
  );
}
