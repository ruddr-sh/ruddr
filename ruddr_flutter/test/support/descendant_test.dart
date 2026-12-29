import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'descendant.dart';

// L410: [descendant] finds what `find.descendant` finds, the same elements
// in the same order, faster where one nests another.

/// The outer part.
const _outer = Key('outer');

/// A part within the outer one.
const _inner = Key('inner');

/// Shows `one` and `two` in the outer part, `two` again and `three` in the
/// inner part within it, `hidden` offstage in the outer part, and `one` and
/// `three` again outside both.
Future<void> showParts(WidgetTester tester) => tester.pumpWidget(
  const Directionality(
    textDirection: TextDirection.ltr,
    child: Column(
      children: [
        KeyedSubtree(
          key: _outer,
          child: Column(
            children: [
              Text('one'),
              Text('two'),
              Offstage(child: Text('hidden')),
              KeyedSubtree(
                key: _inner,
                child: Column(children: [Text('two'), Text('three')]),
              ),
            ],
          ),
        ),
        Text('one'),
        Text('three'),
      ],
    ),
  ),
);

/// Whether [ours] and [theirs] find the same elements in the same order,
/// and how many [ours] finds.
({bool same, int found}) compared(Finder ours, Finder theirs) {
  final mine = ours.evaluate().toList();
  return (
    same: listEquals(mine, theirs.evaluate().toList()),
    found: mine.length,
  );
}

void main() {
  testWidgets(
    'Given texts in an outer part, two of them in an inner part within it, and others outside both, '
    "when the outer part's texts are found, "
    'then descendant finds the four find.descendant finds, in its order.',
    (tester) async {
      await showParts(tester);

      expect(
        compared(
          descendant(of: find.byKey(_outer), matching: find.byType(Text)),
          find.descendant(of: find.byKey(_outer), matching: find.byType(Text)),
        ),
        (same: true, found: 4),
      );
    },
  );

  testWidgets(
    'Given texts in an outer part, two of them in an inner part within it, and others outside both, '
    "when the outer part's texts reading four are found, "
    'then descendant finds none, as find.descendant does.',
    (tester) async {
      await showParts(tester);

      expect(
        compared(
          descendant(of: find.byKey(_outer), matching: find.text('four')),
          find.descendant(of: find.byKey(_outer), matching: find.text('four')),
        ),
        (same: true, found: 0),
      );
    },
  );

  testWidgets(
    'Given texts in an outer part, two of them in an inner part within it, and others outside both, '
    "when the outer part's texts reading two within the inner part are found, a descendant in a descendant, "
    'then descendant finds the one find.descendant finds.',
    (tester) async {
      await showParts(tester);

      expect(
        compared(
          descendant(
            of: find.byKey(_outer),
            matching: descendant(
              of: find.byKey(_inner),
              matching: find.text('two'),
            ),
          ),
          find.descendant(
            of: find.byKey(_outer),
            matching: find.descendant(
              of: find.byKey(_inner),
              matching: find.text('two'),
            ),
          ),
        ),
        (same: true, found: 1),
      );
    },
  );

  testWidgets(
    'Given texts in an outer part, two of them in an inner part within it, and others outside both, '
    "when the outer part's texts reading one within the inner part are found, a descendant in a descendant, "
    'then descendant finds none, as find.descendant does.',
    (tester) async {
      await showParts(tester);

      expect(
        compared(
          descendant(
            of: find.byKey(_outer),
            matching: descendant(
              of: find.byKey(_inner),
              matching: find.text('one'),
            ),
          ),
          find.descendant(
            of: find.byKey(_outer),
            matching: find.descendant(
              of: find.byKey(_inner),
              matching: find.text('one'),
            ),
          ),
        ),
        (same: true, found: 0),
      );
    },
  );

  testWidgets(
    'Given texts in an outer part, two of them in an inner part within it, and others outside both, '
    "when the outer part's text reading hidden, offstage, is found, "
    'then descendant finds none, as find.descendant does.',
    (tester) async {
      await showParts(tester);

      expect(
        compared(
          descendant(
            of: find.byKey(_outer),
            matching: find.text('hidden', skipOffstage: false),
          ),
          find.descendant(
            of: find.byKey(_outer),
            matching: find.text('hidden', skipOffstage: false),
          ),
        ),
        (same: true, found: 0),
      );
    },
  );

  testWidgets(
    'Given texts in an outer part, two of them in an inner part within it, and others outside both, '
    "when the outer part's text reading hidden, offstage, is found with what's offstage, "
    'then descendant finds the one find.descendant finds.',
    (tester) async {
      await showParts(tester);

      expect(
        compared(
          descendant(
            of: find.byKey(_outer),
            matching: find.text('hidden', skipOffstage: false),
            skipOffstage: false,
          ),
          find.descendant(
            of: find.byKey(_outer),
            matching: find.text('hidden', skipOffstage: false),
            skipOffstage: false,
          ),
        ),
        (same: true, found: 1),
      );
    },
  );

  testWidgets(
    'Given texts in an outer part, two of them in an inner part within it, and others outside both, '
    'when the inner part is found within itself, its root matching, '
    'then descendant finds the inner part, as find.descendant does.',
    (tester) async {
      await showParts(tester);

      expect(
        compared(
          descendant(
            of: find.byKey(_inner),
            matching: find.byKey(_inner),
            matchRoot: true,
          ),
          find.descendant(
            of: find.byKey(_inner),
            matching: find.byKey(_inner),
            matchRoot: true,
          ),
        ),
        (same: true, found: 1),
      );
    },
  );

  testWidgets(
    'Given texts in an outer part, two of them in an inner part within it, and others outside both, '
    "when the outer part's texts are found and counted, and then the parts are taken away, "
    'then what descendant found still counts the four, as what find.descendant found does (A581).',
    (tester) async {
      await showParts(tester);

      final ours = descendant(
        of: find.byKey(_outer),
        matching: find.byType(Text),
      ).evaluate();
      final theirs = find
          .descendant(of: find.byKey(_outer), matching: find.byType(Text))
          .evaluate();
      final counted = (ours: ours.length, theirs: theirs.length);
      await tester.pumpWidget(const SizedBox());

      expect(
        (counted, (ours: ours.length, theirs: theirs.length)),
        ((ours: 4, theirs: 4), (ours: 4, theirs: 4)),
      );
    },
  );

  testWidgets(
    'Given a text offstage in a part, '
    'when it is found within what holds it offstage, that itself found offstage, '
    'then descendant finds none, as find.descendant does (A581).',
    (tester) async {
      await showParts(tester);

      expect(
        compared(
          descendant(
            of: find.byType(Offstage, skipOffstage: false),
            matching: find.text('hidden'),
            skipOffstage: false,
          ),
          find.descendant(
            of: find.byType(Offstage, skipOffstage: false),
            matching: find.text('hidden'),
            skipOffstage: false,
          ),
        ),
        (same: true, found: 0),
      );
    },
  );

  testWidgets('Given a text offstage in a part, '
      'when it is found within that part, what is offstage looked through too, '
      'then descendant finds it, as find.descendant does (A581).', (
    tester,
  ) async {
    await showParts(tester);

    expect(
      compared(
        descendant(
          of: find.byKey(_outer),
          matching: find.text('hidden', skipOffstage: false),
          skipOffstage: false,
        ),
        find.descendant(
          of: find.byKey(_outer),
          matching: find.text('hidden', skipOffstage: false),
          skipOffstage: false,
        ),
      ),
      (same: true, found: 1),
    );
  });

  testWidgets('Given an element in hand, the inner part, '
      'when it is asked for itself, '
      'then it alone is found, where it stands (A581).', (tester) async {
    await showParts(tester);
    final inner = tester.element(find.byKey(_inner));

    expect(
      (
        found: itself(inner).evaluate().single,
        stands: tester.getRect(itself(inner)),
      ),
      (found: inner, stands: tester.getRect(find.byKey(_inner))),
    );
  });

  testWidgets('Given an element in hand, the inner part, '
      'when the parts are taken away and it is asked for itself, '
      'then none is found (A581).', (tester) async {
    await showParts(tester);
    final inner = tester.element(find.byKey(_inner));

    await tester.pumpWidget(const SizedBox());

    expect(itself(inner), findsNothing);
  });
}
