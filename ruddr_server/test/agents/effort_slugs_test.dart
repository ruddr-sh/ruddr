import 'package:ruddr_server/src/agents/effort_slugs.dart';
import 'package:test/test.dart';

/// Cursor's and Antigravity's slugs name a model and its effort in one, as
/// their lists give them (S187, S259): Ruddr keeps them apart and joins
/// them for their launches.
void main() {
  test(
    'Given Luna at its low effort, '
    'when its slug is made, '
    'then it is the effort after the model, as Cursor lists it.',
    () {
      expect(EffortSlugs.slugOf('gpt-5.6-luna', 'low'), 'gpt-5.6-luna-low');
    },
  );

  test(
    'Given the fast Luna at its high effort, '
    'when its slug is made, '
    'then the effort goes before the fast one\'s suffix.',
    () {
      expect(
        EffortSlugs.slugOf('gpt-5.6-luna-fast', 'high'),
        'gpt-5.6-luna-high-fast',
      );
    },
  );

  test(
    'Given Composer, a model with no effort, '
    'when its slug is made with none, '
    'then it is the model alone.',
    () {
      expect(EffortSlugs.slugOf('composer-2.5', null), 'composer-2.5');
    },
  );

  test(
    'Given the slug gpt-5.6-sol-xhigh-fast, '
    'when it is split, '
    'then it names the fast Sol at its xhigh effort.',
    () {
      expect(EffortSlugs.split('gpt-5.6-sol-xhigh-fast'), (
        model: 'gpt-5.6-sol-fast',
        effort: 'xhigh',
      ));
    },
  );

  test(
    'Given the slug claude-opus-5-thinking-max, '
    'when it is split, '
    'then its thinking stays the model\'s, and max is its effort.',
    () {
      expect(EffortSlugs.split('claude-opus-5-thinking-max'), (
        model: 'claude-opus-5-thinking',
        effort: 'max',
      ));
    },
  );

  test(
    'Given the slug composer-2.5, whose last part names no effort, '
    'when it is split, '
    'then it is the model whole, with none.',
    () {
      expect(EffortSlugs.split('composer-2.5'), (
        model: 'composer-2.5',
        effort: null,
      ));
    },
  );
}
