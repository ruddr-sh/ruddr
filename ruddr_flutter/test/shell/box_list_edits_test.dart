import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/files.dart';

import '../support/app.dart';
import '../support/mentions.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/shortcuts.dart';

void main() {
  testWidgets(
    r'Given the coordinator listing test and dart-test-coverage-review for $te, '
    'when s is typed, '
    'then both skills stay in place with tes in bold on the first frame.',
    (tester) async {
      await showCoordinator(tester, ShortcutsPage.backend());
      await typeInComposer(tester, r'$te');
      final before = tester.getRect(mentionList);

      await tester.enterText(composerField, r'$tes');
      await tester.pump();

      expect(tester.getRect(mentionList), before);
      expect(namesListed(tester), ['test', 'dart-test-coverage-review']);
      expect(boldListed(tester, 'test'), ['tes']);
      expect(boldListed(tester, 'dart-test-coverage-review'), ['tes']);
    },
  );

  testWidgets(
    r'Given the coordinator listing design-qa-coordinator among the matches for $t, '
    'when e is typed, '
    'then only test and dart-test-coverage-review stay in the list.',
    (tester) async {
      await showCoordinator(tester, ShortcutsPage.backend());
      await typeInComposer(tester, r'$t');

      await writeAfter(tester, composerField, 'e');

      expect(namesListed(tester), ['test', 'dart-test-coverage-review']);
    },
  );

  testWidgets(
    r'Given the coordinator listing test and dart-test-coverage-review for $te, '
    'when e is deleted, '
    'then design-qa-coordinator returns to the end with t in bold.',
    (tester) async {
      await showCoordinator(tester, ShortcutsPage.backend());
      await typeInComposer(tester, r'$te');

      await pressIn(tester, LogicalKeyboardKey.backspace);

      expect(namesListed(tester), [
        'test',
        'dart-test-coverage-review',
        'design-qa-coordinator',
      ]);
      expect(boldListed(tester, 'design-qa-coordinator'), ['t']);
    },
  );

  testWidgets('Given the coordinator listing only compact for /com, '
      'when p is typed, '
      'then compact stays in place with comp in bold.', (tester) async {
    await showCoordinator(tester, ShortcutsPage.backend());
    await typeInComposer(tester, '/com');
    final before = tester.getRect(mentionList);

    await writeAfter(tester, composerField, 'p');

    expect(tester.getRect(mentionList), before);
    expect(namesListed(tester), ['compact']);
    expect(boldListed(tester, 'compact'), ['comp']);
  });

  testWidgets('Given the coordinator listing compact and context for /co, '
      'when n is typed, '
      'then only context stays in the list with con in bold.', (tester) async {
    await showCoordinator(tester, ShortcutsPage.backend());
    await typeInComposer(tester, '/co');

    await writeAfter(tester, composerField, 'n');

    expect(namesListed(tester), ['context']);
    expect(boldListed(tester, 'context'), ['con']);
  });

  testWidgets('Given the coordinator listing only context for /con, '
      'when n is deleted, '
      'then compact returns before context and both mark co in bold.', (
    tester,
  ) async {
    await showCoordinator(tester, ShortcutsPage.backend());
    await typeInComposer(tester, '/con');

    await pressIn(tester, LogicalKeyboardKey.backspace);

    expect(namesListed(tester), ['compact', 'context']);
    expect(boldListed(tester, 'compact'), ['co']);
    expect(boldListed(tester, 'context'), ['co']);
  });

  testWidgets(
    r'Given the arrows moved the selection to dart-test-coverage-review for $te, '
    'when s is typed and Enter is pressed, '
    r'then the composer gets a $test chip from the first row.',
    (tester) async {
      await showCoordinator(tester, ShortcutsPage.backend());
      await typeInComposer(tester, r'$te');
      await pressIn(tester, LogicalKeyboardKey.arrowDown);
      final selected = tester
          .widgetList<Semantics>(mentionRows)
          .singleWhere((row) => row.properties.selected == true)
          .properties
          .label;

      await writeAfter(tester, composerField, 's');
      await pressIn(tester, LogicalKeyboardKey.enter);

      expect(selected, 'dart-test-coverage-review');
      expect(picksIn(tester, composerField), [r'$test']);
    },
  );

  testWidgets(
    'Given the coordinator listing 24 part files for #p and the list scrolled down, '
    'when a is typed, '
    'then the list keeps its scroll position and stays the same size.',
    (tester) async {
      final backend = ShortcutsPage.backend();
      for (var index = 0; index < 24; index++) {
        const worktree = ShortcutsPage.worktree;
        final path = 'lib/part_$index.dart';
        backend.tellFile(
          FilesFile(worktree: worktree, path: path, full: '$worktree/$path'),
        );
      }
      await showCoordinator(tester, backend);
      await typeInComposer(tester, '#p');
      final list = find.descendant(
        of: mentionList,
        matching: find.byType(Scrollable),
      );
      final before = tester.getRect(mentionList);
      await tester.drag(mentionList, Offset(0, -before.height / 2));
      await settle(tester);
      final position = tester.state<ScrollableState>(list).position;
      final scrolled = position.pixels;

      await writeAfter(tester, composerField, 'a');

      expect(scrolled, greaterThan(position.minScrollExtent));
      expect(tester.state<ScrollableState>(list).position.pixels, scrolled);
      expect(tester.getRect(mentionList), before);
    },
  );

  testWidgets(
    'Given the coordinator listing the terminal files for #term on the phone, '
    'when i is typed, '
    'then the file rows stay in place and terminal.md marks termi in bold.',
    (tester) async {
      setPhoneDrawingSize(tester);
      await showCoordinator(tester, ShortcutsPage.backend());
      await typeInComposer(tester, '#term');
      final before = tester.getRect(mentionList);
      final names = namesListed(tester);

      await writeAfter(tester, composerField, 'i');

      expect(tester.getRect(mentionList), before);
      expect(namesListed(tester), names);
      expect(boldListed(tester, 'docs/features/terminal.md'), ['termi']);
    },
  );

  testWidgets(
    'Given the coordinator listing terminal.md and both live_terminal.dart files for #terminal., '
    'when m is typed, '
    'then only terminal.md stays in the list.',
    (tester) async {
      await showCoordinator(tester, ShortcutsPage.backend());
      await typeInComposer(tester, '#terminal.');

      await writeAfter(tester, composerField, 'm');

      expect(namesListed(tester), ['docs/features/terminal.md']);
    },
  );

  testWidgets('Given the coordinator listing only terminal.md for #terminal.m, '
      'when m is deleted, '
      'then both live_terminal.dart files return after terminal.md.', (
    tester,
  ) async {
    await showCoordinator(tester, ShortcutsPage.backend());
    await typeInComposer(tester, '#terminal.m');

    await pressIn(tester, LogicalKeyboardKey.backspace);

    expect(namesListed(tester), [
      'docs/features/terminal.md',
      'ruddr_flutter/lib/src/shell/live_terminal.dart',
      'ruddr_server/lib/src/agents/live_terminal.dart',
    ]);
    expect(boldListed(tester, 'docs/features/terminal.md'), ['terminal.']);
  });
}
