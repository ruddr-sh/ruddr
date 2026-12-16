import 'package:clock/clock.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/shell/chat_list.dart';

import '../support/agents.dart';
import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/picker_fixtures.dart';
import 'agent_card_test.dart' show agentAvatar, openDesignPages;
import 'compaction_test.dart' show restOn;
import '../support/focus.dart';
import 'needs_you_test.dart' show needsShown;
import 'team_test.dart' show openStrip, stripRowOf, withMember;

// A third agent the server's registry describes (A147; other-agents.md,
// *The contract*): the app shows it by its descriptor, its name in the
// chat's head, the list, the team strip and Needs you, and what it lacks
// its own way: with no Allow? hook, its permission is a stop at its own
// dialog, its screen forwarded.

/// Search, its agent on Plover, stopped at Plover's own dialog at 14:31.
final _searchAtItsDialog = Chat(
  id: ChatState.search.id,
  name: ChatState.search.name,
  project: ChatState.search.project,
  projectId: ChatState.search.projectId,
  palette: ChatState.search.palette,
  folder: ChatState.search.folder,
  seed: ChatState.search.seed,
  latest: ChatState.search.latest,
  latestAt: ChatState.search.latestAt,
  kind: plover.kind,
  state: AgentState.stopped,
  stop: AgentStop.ownDialog,
  since: ChatState.drawnAt,
);

void main() {
  testWidgets(
    "Given Design pages, kestrel's coordinator on Plover running plover-1 · high, the fake describing Plover, at rest on the desktop, "
    'when the pointer rests on its avatar, '
    'then its tip says coordinator · Plover · plover-1 · high.',
    (tester) async {
      await openDesignPages(
        tester,
        FakeBackend(
          chats: [
            Chat(
              id: PickerPage.designPages.id,
              name: 'Design pages',
              project: PickerPage.designPages.project,
              projectId: PickerPage.designPages.projectId,
              palette: PickerPage.designPages.palette,
              folder: PickerPage.designPages.folder,
              agentId: 't3',
              word: 'idle',
              role: 'coordinator',
              kind: plover.kind,
              runsOn: const RunsOn('plover-1', 'high'),
              seed: 'aa53',
            ),
          ],
          clock: drawingClock(PickerPage.now),
          described: withPlover,
        ),
      );

      await restOn(tester, agentAvatar);

      expect(
        find.text('coordinator · Plover · plover-1 · high'),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    "Given Search stopped at its own dialog, its agent on Plover, the fake describing Plover, "
    'when the rail shows, '
    "then Search's row in the list says it stopped, Blocked at Plover's own dialog.",
    (tester) async {
      await pumpApp(
        tester,
        backend: FakeBackend(
          chats: [_searchAtItsDialog],
          described: withPlover,
        ),
        clock: Clock.fixed(ChatState.drawnAt),
      );

      expect(
        find.descendant(
          of: find.byType(ChatRow),
          matching: find.text("Stopped · Blocked at Plover's own dialog"),
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    "Given Search stopped at its own dialog, its agent on Plover, which has no Allow? hook, the fake describing Plover, "
    'when Focus lists Needs you, '
    "then it has one row for it, its stop at Plover's own dialog.",
    (tester) async {
      await pumpApp(
        tester,
        backend: FakeBackend(
          chats: [_searchAtItsDialog],
          described: withPlover,
        ),
        clock: Clock.fixed(ChatState.drawnAt),
      );

      await lookThrough(tester, 'Focus');

      expect(needsShown(tester), [
        "Search | now | Stopped · Blocked at Plover's own dialog",
      ]);
    },
  );

  testWidgets(
    "Given Search's reviewer on Plover just started, with no terminal yet, the fake describing Plover, "
    'when its strip opens, '
    "then the reviewer's row reads its name and Plover, and no word.",
    (tester) async {
      await openStrip(
        tester,
        TeamState.search.id,
        backend: FakeBackend(
          chats: withMember(
            TeamState.atRest,
            TeamState.member(
              id: 23,
              name: 'reviewer',
              of: ChatState.search,
              kind: plover.kind,
              seed: 'aakn',
            ),
          ),
          described: withPlover,
        ),
      );

      expect(
        [
          for (final text in tester.widgetList<Text>(
            find.descendant(
              of: stripRowOf('reviewer'),
              matching: find.byType(Text),
            ),
          ))
            text.data ?? text.textSpan?.toPlainText(),
        ],
        ['reviewer', 'Plover', ''],
      );
    },
  );
}
