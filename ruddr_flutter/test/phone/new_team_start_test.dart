import 'dart:async';
import 'dart:io' show SocketException;

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart' show AgentKind;
import 'package:ruddr_flutter/src/model/machine.dart' show Machine;
import 'package:ruddr_flutter/src/model/role.dart';

import '../shell/new_team_start_test.dart' show start, startable;
import '../shell/new_team_test.dart' show startedOf;
import '../support/agents_page_fixtures.dart';
import '../support/app.dart' show deliver;
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/standing_sheets.dart' show toastWords;
import '../support/templates.dart';
import '../support/unreached_head.dart' show serverGoes;
import 'roles_screen_test.dart' show openNewChatsRoleIn;

// New team starts what it shows, and says when it couldn't, on the phone too
// (L698; phone.md; loading.md, *Out of reach*).

/// Your Dock crew: a coordinator, and dock-tester in the role dock-tester,
/// which has no file.
const _crew = TeamTemplate(
  name: 'dock-crew',
  coordinator: TeamAgent(role: 'coordinator'),
  members: [TeamAgent(name: 'dock-tester', role: 'dock-tester')],
  place: TemplatePlace.yours,
);

void main() {
  group(
    'Given a phone paired with Studio-PC, and New team open on it, on Small team,',
    () {
      late FakeBackend backend;

      setUp(
        () =>
            backend = TemplatesPage.backend()
              ..machine = const Machine(name: 'Studio-PC'),
      );

      Future<void> show(WidgetTester tester) async {
        await openNewChatsRoleIn(
          tester,
          backend,
          project: Projects.pebbleSync.name,
        );
        await pickInRole(tester, 'Small team');
      }

      testWidgets(
        'when the PC goes out of reach and Start the team is tapped, '
        "then nothing starts, and the sheet stays with its three and says Studio-PC can't be reached, with no toast.",
        (tester) async {
          await show(tester);
          await serverGoes(tester, backend, after: const Duration(hours: 1));

          await start(tester);

          expect(
            (
              asked: backend.teamsStarted.length,
              rows: phoneTeamRowsOf(tester).length,
              says: inTeamSheet(
                find.text("Studio-PC can't be reached"),
              ).evaluate().length,
              toast: toastWords(tester).join(),
            ),
            (asked: 0, rows: 3, says: 1, toast: ''),
          );
        },
      );

      testWidgets(
        'when Start the team is tapped and the connection drops before the server answers, '
        "then the sheet says Studio-PC can't be reached, and Start the team can be tapped again.",
        (tester) async {
          const dropped = SocketException('Connection reset by peer');
          final answer = Completer<void>();
          backend.teamStartHeld = answer.future;
          await show(tester);
          await start(tester);

          answer.completeError(dropped);
          await deliver(tester);
          await settle(tester);

          expect(tester.takeException(), same(dropped));
          expect(
            (
              says: inTeamSheet(
                find.text("Studio-PC can't be reached"),
              ).evaluate().length,
              startable: startable(tester),
            ),
            (says: 1, startable: true),
          );
        },
      );
    },
  );

  testWidgets(
    'Given New team open on the phone, on Dock crew, whose dock-tester has no role file, '
    'when an agent writes that role on Codex, at sol · high, and Start the team is tapped, '
    'then its row says Codex · sol · high, and it starts on Codex.',
    (tester) async {
      final backend = TemplatesPage.backend()..teamFiles.add(_crew);
      await openNewChatsRoleIn(
        tester,
        backend,
        project: Projects.pebbleSync.name,
      );
      await pickInRole(tester, 'Dock crew');

      backend.agentWritesRole(
        const RoleFile(
          role: Role(
            name: 'dock-tester',
            agent: AgentKind.codex,
            model: 'sol',
            effort: 'high',
            place: TemplatePlace.yours,
          ),
          body: 'You test the dock.',
        ),
      );
      await settle(tester);
      final row = phoneTeamRowsOf(tester).last;
      await start(tester);

      expect(
        (row: row, started: startedOf(backend).last),
        (
          row: 'dock-tester · dock-tester · Codex · sol · high',
          started: 'dock-tester · dock-tester · codex',
        ),
      );
    },
  );
}
