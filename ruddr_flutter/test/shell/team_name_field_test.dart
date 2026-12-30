import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/chat_name.dart' show RefusalUnder;

import '../support/agents_page_fixtures.dart';
import '../support/chat_menu.dart';
import '../support/fixtures.dart';
import '../support/keys.dart' show pressKey;
import '../support/motion.dart';
import '../support/templates.dart';

// The name of a team's agent edits in its place as a chat's does (L726): what
// you wrote stays as the focus leaves, and one that can't be its name says why
// under its field.

/// The field a name of the team's sheet turned into.
Finder get _field => inTeamSheet(find.byType(EditableText));

/// What that field holds; null with none open.
String? _holds(WidgetTester tester) => tester
    .widgetList<EditableText>(_field)
    .map((field) => field.controller.text)
    .firstOrNull;

/// Whether that field has the cursor.
bool _hasCursor(WidgetTester tester) =>
    tester.widget<EditableText>(_field).focusNode.hasFocus;

/// What the names' fields say of what was written; null for nothing.
String? _refused(WidgetTester tester) => tester
    .widgetList<RefusalUnder>(inTeamSheet(find.byType(RefusalUnder)))
    .map((under) => under.words)
    .nonNulls
    .firstOrNull;

void main() {
  group(
    "Given New team's sheet open on Build team, its app-reviewer and server-reviewer among its agents, and app-reviewer's name clicked,",
    () {
      late FakeBackend backend;

      setUp(() => backend = TemplatesPage.backend());

      Future<void> openName(WidgetTester tester) async {
        await showAgentsPage(tester, backend, chat: ChatState.designPages.id);
        await openNewTeam(tester, 'Build team');
        await tester.tap(inTeamRow('app-reviewer', find.text('app-reviewer')));
        await tester.pump();
      }

      testWidgets(
        'when server-reviewer is typed and Enter pressed, '
        'then the field keeps it, and says the team has an agent by that name (L726).',
        (tester) async {
          await openName(tester);

          await tester.enterText(_field, 'server-reviewer');
          await pressKey(tester, LogicalKeyboardKey.enter);
          await settle(tester);

          expect(
            (holds: _holds(tester), says: _refused(tester)),
            (
              holds: 'server-reviewer',
              says: 'The team has an agent by that name',
            ),
          );
        },
      );

      testWidgets(
        'when server-reviewer is typed and the focus leaves, '
        'then the field keeps it, and says the team has an agent by that name (L726).',
        (tester) async {
          await openName(tester);

          await tester.enterText(_field, 'server-reviewer');
          FocusManager.instance.primaryFocus!.unfocus();
          await settle(tester);

          expect(
            (holds: _holds(tester), says: _refused(tester)),
            (
              holds: 'server-reviewer',
              says: 'The team has an agent by that name',
            ),
          );
        },
      );

      testWidgets('when its name is emptied and Enter pressed, '
          'then the field says what a name takes (L726).', (tester) async {
        await openName(tester);

        await tester.enterText(_field, '');
        await pressKey(tester, LogicalKeyboardKey.enter);
        await settle(tester);

        expect(_refused(tester), 'Up to 32 letters, digits, - or _');
      });

      testWidgets(
        'when server-reviewer is refused, and checker typed in its place, '
        'then what it said goes, and Enter names the agent checker (L726).',
        (tester) async {
          await openName(tester);
          await tester.enterText(_field, 'server-reviewer');
          await pressKey(tester, LogicalKeyboardKey.enter);
          await settle(tester);

          await tester.enterText(_field, 'checker');
          await settle(tester);
          final said = _refused(tester);
          await pressKey(tester, LogicalKeyboardKey.enter);
          await settle(tester);

          expect(
            (
              said: said,
              field: _holds(tester),
              named: teamRowOf('checker').evaluate().length,
            ),
            (said: null, field: null, named: 1),
          );
        },
      );

      testWidgets('when server-reviewer is refused, and Escape pressed, '
          'then its name shows as it was, and nothing under it (L726).', (
        tester,
      ) async {
        await openName(tester);
        await tester.enterText(_field, 'server-reviewer');
        await pressKey(tester, LogicalKeyboardKey.enter);
        await settle(tester);

        await pressKey(tester, LogicalKeyboardKey.escape);
        await settle(tester);

        expect(
          (
            field: _holds(tester),
            said: _refused(tester),
            named: inTeamRow(
              'app-reviewer',
              find.text('app-reviewer'),
            ).evaluate().length,
          ),
          (field: null, said: null, named: 1),
        );
      });

      testWidgets(
        'when server-reviewer is typed and Start the team clicked, '
        "then no team starts, and the field keeps the cursor and what's typed, and says the team has an agent by that name (L726).",
        (tester) async {
          await openName(tester);

          await tester.enterText(_field, 'server-reviewer');
          await tester.tap(inTeamSheet(buttonSaying('Start the team')));
          await settle(tester);

          expect(
            (
              started: backend.teamsStarted.length,
              holds: _holds(tester),
              cursor: _hasCursor(tester),
              says: _refused(tester),
            ),
            (
              started: 0,
              holds: 'server-reviewer',
              cursor: true,
              says: 'The team has an agent by that name',
            ),
          );
        },
      );

      testWidgets('when checker is typed and Start the team clicked, '
          'then the team starts with that agent named checker (L726).', (
        tester,
      ) async {
        await openName(tester);

        await tester.enterText(_field, 'checker');
        await tester.tap(inTeamSheet(buttonSaying('Start the team')));
        await settle(tester);

        expect(
          backend.teamsStarted.single.$2.members
              .map((member) => member.name)
              .join(', '),
          'app-implementer, server-implementer, checker, server-reviewer, light-implementer, navigator',
        );
      });

      testWidgets('when checker is typed and the focus leaves, '
          'then the agent is named checker.', (tester) async {
        await openName(tester);

        await tester.enterText(_field, 'checker');
        FocusManager.instance.primaryFocus!.unfocus();
        await settle(tester);

        expect(teamRowOf('checker'), findsOneWidget);
      });
    },
  );
}
