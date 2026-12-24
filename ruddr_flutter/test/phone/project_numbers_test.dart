import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';

import '../shell/project_kept_pages_test.dart' show railOf;
import '../shell/project_numbers_test.dart'
    show kestrel, listsRead, railSays, tellMoreWaits;
import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/work_fixtures.dart';

// The numbers a project's views show on the phone's Home (A440), the
// server's, as the desktop's rail shows them.

void main() {
  group(
    "Given Home, and kestrel with two pages, a row of its work and a terminal's print waiting on you,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = kestrel(
          thread: KestrelPages.stateReplied,
          rows: CodeWork.rows,
          unseen: true,
        ),
      );

      testWidgets('when you go to kestrel in Projects, '
          'then its Pages counts 2, its Code 1, and its Terminals is dotted.', (
        tester,
      ) async {
        await startPhoneWithPage(tester, backend, FakePageWeb());

        await showProject(tester, Projects.kestrel.id, page: null);

        expect(railSays(tester), (pages: 2, code: 1, printed: true));
      });

      testWidgets(
        'when you go to kestrel in Projects and back to Chats, ten times, '
        "then none of kestrel's lists was read.",
        (tester) async {
          await startPhoneWithPage(tester, backend, FakePageWeb());

          for (var way = 0; way < 10; way++) {
            await showProject(tester, Projects.kestrel.id, page: null);
            railOf(tester).showChats();
            await letPageSettle(tester);
          }

          expect(listsRead(backend), (pages: 0, work: 0, terminals: 0));
        },
      );
    },
  );

  testWidgets(
    'Given Home in Chats, where you came back from kestrel in Projects, with one page of its waiting on you, none of its work and no print, '
    "when Where things stand's agent replies to you, a row of its work comes to wait on you, its terminal prints, and you then go to Projects, "
    'then its first frame counts 2 on Pages and 1 on Code, its Terminals dotted.',
    (tester) async {
      final backend = kestrel(
        thread: KestrelPages.stateView,
        rows: const [],
        unseen: false,
      );
      await startPhoneWithPage(tester, backend, FakePageWeb());
      await showProject(tester, Projects.kestrel.id, page: null);
      final left = railSays(tester);
      railOf(tester).showChats();
      await letPageSettle(tester);

      tellMoreWaits(backend);
      await deliver(tester);
      await letPageSettle(tester);
      railOf(tester).openProject(Projects.kestrel.id, overview: false);
      await tester.pump();

      expect(
        [left, railSays(tester)],
        [
          (pages: 1, code: 0, printed: false),
          (pages: 2, code: 1, printed: true),
        ],
      );
    },
  );
}
