import 'package:ruddr_server/src/agents/effort_slugs.dart';
import 'package:test/test.dart';

/// Antigravity's slugs name a model and its effort in one, as its list
/// gives them (S259): Ruddr keeps them apart and joins them for its
/// launches.
void main() {
  test(
    'Given Flash at its low effort, '
    'when its slug is made, '
    'then it is the effort after the model, as Antigravity lists it.',
    () {
      expect(
        EffortSlugs.slugOf('gemini-3.8-flash', 'low'),
        'gemini-3.8-flash-low',
      );
    },
  );

  test(
    'Given Flash with no effort, '
    'when its slug is made with none, '
    'then it is the model alone.',
    () {
      expect(EffortSlugs.slugOf('gemini-3.8-flash', null), 'gemini-3.8-flash');
    },
  );

  test(
    'Given the slug gemini-4-hydrogen-xhigh, '
    'when it is split, '
    'then its hydrogen stays the model\'s, and xhigh is its effort.',
    () {
      expect(EffortSlugs.split('gemini-4-hydrogen-xhigh'), (
        model: 'gemini-4-hydrogen',
        effort: 'xhigh',
      ));
    },
  );

  test(
    'Given the slug gemini-3.8-flash, whose last part names no effort, '
    'when it is split, '
    'then it is the model whole, with none.',
    () {
      expect(EffortSlugs.split('gemini-3.8-flash'), (
        model: 'gemini-3.8-flash',
        effort: null,
      ));
    },
  );
}
