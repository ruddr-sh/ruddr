import 'package:flutter/widgets.dart' show SizedBox;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/rail.dart' show LensTabs;
import 'package:ruddr_flutter/src/widgets/count_pill.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';

import '../support/chat_filter.dart';

void main() {
  group(
    "Given Home with the shell page's chats in their five projects, Retry fix's Allow? waiting in Needs you,",
    () {
      late FakeBackend backend;
      late KeptRailChoices kept;

      setUp(() {
        backend = shellChats();
        kept = KeptRailChoices();
      });

      testWidgets(
        'when you tap the filter in the app bar, '
        'then its sheet reads Projects, all shown, each project in the order they were made, then Group by project.',
        (tester) async {
          await showPhoneKept(tester, backend, kept);

          await openFilter(tester);

          expect(filterWords(tester), [
            'Projects',
            'all shown',
            'Larch',
            'field_notebook',
            'kestrel',
            'Basalt upkeep',
            'pebble_sync',
            'Group by project',
          ]);
        },
      );

      testWidgets(
        'when you untick Larch, Basalt upkeep and pebble_sync, '
        "then Home lists field_notebook's and kestrel's chats alone, under Retry fix's, which needs you.",
        (tester) async {
          await showPhoneKept(tester, backend, kept);

          await openFilter(tester);
          await tickInFilter(tester, 'Larch');
          await tickInFilter(tester, 'Basalt upkeep');
          await tickInFilter(tester, 'pebble_sync');

          expect(listLines(tester), [
            'Retry fix · pebble_sync',
            'Design pages · kestrel',
            'Observações · field_notebook',
            'Contagens · field_notebook',
            'Cadernos · field_notebook',
          ]);
        },
      );

      testWidgets('when you untick Larch, Basalt upkeep and pebble_sync, '
          "then Focus's tab counts nothing, though Retry fix's Allow? shows.", (
        tester,
      ) async {
        await showPhoneKept(tester, backend, kept);

        await openFilter(tester);
        await tickInFilter(tester, 'Larch');
        await tickInFilter(tester, 'Basalt upkeep');
        await tickInFilter(tester, 'pebble_sync');

        expect(
          find.descendant(
            of: find.byType(LensTabs),
            matching: find.byType(CountBadge),
          ),
          findsNothing,
        );
      });

      testWidgets(
        'when you turn on Group by project, '
        "then Home reads each project's name over its chats, in the order of their first rows, and no row names its project.",
        (tester) async {
          await showPhoneKept(tester, backend, kept);

          await openFilter(tester);
          await turnGrouping(tester);

          expect(listLines(tester), [
            'pebble_sync',
            'Retry fix',
            'Larch',
            'Search',
            'Home',
            'kestrel',
            'Design pages',
            'field_notebook',
            'Observações',
            'Contagens',
            'Cadernos',
            'Basalt upkeep',
            'Triage',
          ]);
        },
      );

      testWidgets(
        'when you untick Larch and turn on Group by project, and the app starts again, '
        "then Home is still grouped, with no group of Larch's.",
        (tester) async {
          await showPhoneKept(tester, backend, kept);
          await openFilter(tester);
          await tickInFilter(tester, 'Larch');
          await turnGrouping(tester);

          await tester.pumpWidget(const SizedBox.shrink());
          await showPhoneKept(tester, shellChats(), kept);

          expect(listLines(tester), [
            'pebble_sync',
            'Retry fix',
            'kestrel',
            'Design pages',
            'field_notebook',
            'Observações',
            'Contagens',
            'Cadernos',
            'Basalt upkeep',
            'Triage',
          ]);
        },
      );
    },
  );
}
