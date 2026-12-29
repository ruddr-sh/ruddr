import 'dart:async';
import 'dart:io' show SocketException;

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/backend.dart' show Refused;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart' show AgentKind;
import 'package:ruddr_flutter/src/model/machine.dart' show Machine;
import 'package:ruddr_flutter/src/model/role.dart';
import 'package:ruddr_flutter/src/widgets/buttons.dart' show Button;

import '../support/agents_page_fixtures.dart';
import '../support/app.dart' show deliver;
import '../support/chat_menu.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/standing_sheets.dart' show toastWords;
import '../support/templates.dart' hide inMemberCard;
import '../support/unreached_head.dart' show serverComesBack, serverGoes;
import 'new_team_test.dart' show inMemberCard, startedOf;

// New team starts what it shows, and says when it couldn't (L698; agents.md,
// Templates; loading.md, *Out of reach*), on the desktop. The phone's is in
// ../phone/new_team_start_test.dart.

/// Clicks Start the team, and lets what it does come.
Future<void> start(WidgetTester tester) async {
  await tester.tap(inTeamSheet(buttonSaying('Start the team')));
  await deliver(tester);
  await settle(tester);
}

/// Whether Start the team can be pressed.
bool startable(WidgetTester tester) =>
    tester
        .widget<Button>(inTeamSheet(buttonSaying('Start the team')))
        .onPressed !=
    null;

void main() {
  group(
    "Given Design pages open in kestrel on This PC, and New team open on Small team, its reviewer left out by you,",
    () {
      late FakeBackend backend;

      setUp(
        () =>
            backend = TemplatesPage.backend()
              ..machine = const Machine(vm: 'WSL'),
      );

      Future<void> show(WidgetTester tester) async {
        await showAgentsPage(tester, backend, chat: ChatState.designPages.id);
        await openNewTeam(tester, 'Small team');
        await tester.tap(iconButtonSaying('Leave reviewer out'));
        await settle(tester);
      }

      testWidgets(
        'when the PC goes out of reach and Start the team is clicked, '
        "then nothing starts, and the sheet stays as you left it and says This PC can't be reached, with no toast.",
        (tester) async {
          await show(tester);
          await serverGoes(tester, backend, after: const Duration(hours: 1));

          await start(tester);

          expect(
            (
              asked: backend.teamsStarted.length,
              rows: teamRowsOf(tester).join(' | '),
              says: inTeamSheet(
                find.text("This PC can't be reached"),
              ).evaluate().length,
              toast: toastWords(tester).join(),
            ),
            (
              asked: 0,
              rows:
                  'coordinator · coordinator · Claude · Opus · max | '
                  'implementer · implementer · Claude · Opus · high',
              says: 1,
              toast: '',
            ),
          );
        },
      );

      testWidgets(
        'when the PC goes out of reach, Start the team is clicked, the PC is back and Start the team is clicked again, '
        'then the server starts the two you kept, and the sheet goes.',
        (tester) async {
          await show(tester);
          await serverGoes(tester, backend, after: const Duration(hours: 1));
          await start(tester);

          await serverComesBack(tester, backend);
          await start(tester);

          expect(
            (
              started: startedOf(backend).join(' | '),
              sheet: teamSheet.evaluate().length,
            ),
            (
              started:
                  'coordinator · coordinator · claude | '
                  'implementer · implementer · claude',
              sheet: 0,
            ),
          );
        },
      );

      testWidgets(
        "when Start the team is clicked and the server hasn't answered, "
        'then the sheet stands with your two, and Start the team waits.',
        (tester) async {
          final answer = Completer<void>();
          addTearDown(answer.complete);
          backend.teamStartHeld = answer.future;
          await show(tester);

          await start(tester);

          expect(
            (rows: teamRowsOf(tester).length, startable: startable(tester)),
            (rows: 2, startable: false),
          );
        },
      );

      testWidgets(
        'when Start the team is clicked and the connection drops before the server answers, '
        "then the sheet says This PC can't be reached, and Start the team can be clicked again.",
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
                find.text("This PC can't be reached"),
              ).evaluate().length,
              rows: teamRowsOf(tester).length,
              startable: startable(tester),
            ),
            (says: 1, rows: 2, startable: true),
          );
        },
      );

      testWidgets('when Start the team is clicked and the server refuses it, '
          "then the sheet stays and says the server's why.", (tester) async {
        const refused = Refused("there's no role implementer");
        final answer = Completer<void>();
        backend.teamStartHeld = answer.future;
        await show(tester);
        await start(tester);

        answer.completeError(refused);
        await deliver(tester);
        await settle(tester);

        expect(tester.takeException(), same(refused));
        expect(
          inTeamSheet(
            find.text("Couldn't start the team · there's no role implementer"),
          ),
          findsOneWidget,
        );
      });

      testWidgets(
        'when Start the team is clicked, Cancel closes the sheet and the connection then drops, '
        "then the toast says This PC can't be reached.",
        (tester) async {
          const dropped = SocketException('Connection reset by peer');
          final answer = Completer<void>();
          backend.teamStartHeld = answer.future;
          await show(tester);
          await start(tester);
          await tester.tap(inTeamSheet(buttonSaying('Cancel')));
          await settle(tester);

          answer.completeError(dropped);
          await deliver(tester);
          await settle(tester);

          expect(tester.takeException(), same(dropped));
          expect(toastWords(tester), ["This PC can't be reached"]);
        },
      );
    },
  );

  group(
    'Given Design pages open in kestrel, and New team open on Small team, its implementer on its role, Claude at Opus · high,',
    () {
      const onCodex = RoleFile(
        role: Role(
          name: 'implementer',
          agent: AgentKind.codex,
          model: 'sol',
          effort: 'high',
          place: TemplatePlace.yours,
          path: '${TemplatesPage.yourRoles}/implementer.md',
        ),
        body: 'You implement the task.',
      );
      late FakeBackend backend;

      setUp(() => backend = TemplatesPage.backend());

      Future<void> show(WidgetTester tester) async {
        await showAgentsPage(tester, backend, chat: ChatState.designPages.id);
        await openNewTeam(tester, 'Small team');
      }

      testWidgets(
        'when an agent writes that role on Codex, at sol · high, and Start the team is clicked, '
        'then its row says Codex · sol · high, and it starts on Codex.',
        (tester) async {
          await show(tester);

          backend.agentWritesRole(onCodex);
          await settle(tester);
          final row = teamRowsOf(tester)[1];
          await start(tester);

          expect(
            (row: row, started: startedOf(backend)[1]),
            (
              row: 'implementer · implementer · Codex · sol · high',
              started: 'implementer · implementer · codex',
            ),
          );
        },
      );

      testWidgets(
        'when Haiku is picked in its card, an agent then writes that role on Codex, and Start the team is clicked, '
        'then its row says Claude · Haiku · high as you left it, and it starts so.',
        (tester) async {
          await show(tester);
          await tester.tap(
            inTeamRow('implementer', chipSaying('Claude · Opus · high')),
          );
          await settle(tester);
          await tester.tap(inMemberCard(find.text('Haiku')));
          await settle(tester);
          await tester.tap(inTeamSheet(find.text('New team')));
          await settle(tester);

          backend.agentWritesRole(onCodex);
          await settle(tester);
          final row = teamRowsOf(tester)[1];
          await start(tester);

          expect(
            (row: row, started: startedOf(backend)[1]),
            (
              row: 'implementer · implementer · Claude · Haiku · high',
              started: 'implementer · implementer · claude · Haiku · high',
            ),
          );
        },
      );
    },
  );
}
