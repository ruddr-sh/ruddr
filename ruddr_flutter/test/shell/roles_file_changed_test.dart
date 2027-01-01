import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/material.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/role.dart';
import 'package:ruddr_flutter/src/shell/roles_view.dart';

import '../support/agents_page_fixtures.dart';
import '../support/chat_menu.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/templates.dart';
import 'roles_view_test.dart' show instructions;

// Roles and teams follows its files (A569; agents.md, *A role*): what an
// agent writes in one shows at once, what you write is made on it as it is
// now, and where both touch the same, nothing is written until you choose.

/// kestrel's reviewer's instructions, their first line and their last for a
/// test to change.
const _first = 'You review a patch against its brief.';
const _middle = 'Findings, not rewrites.';
const _last = 'Say what repeats.';
const _body = '$_first\n$_middle\n$_last';

/// What the instructions' box holds.
String _boxOf(WidgetTester tester) =>
    tester.widget<TextField>(instructions).controller!.text;

void main() {
  group(
    "Given kestrel's reviewer open in Roles and teams from Design pages, its instructions three lines,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = TemplatesPage.backend(
          bodies: {TemplatesPage.reviewer.path!: _body},
        ),
      );

      Future<void> show(WidgetTester tester) async {
        await showAgentsPage(tester, backend, chat: ChatState.designPages.id);
        await openRolesAndTeams(tester);
      }

      /// Has an agent write kestrel's reviewer's file with [body], on what it
      /// runs on unless [role] is given, and lets the app hear of it.
      Future<void> agentWrites(
        WidgetTester tester,
        String body, {
        Role? role,
      }) async {
        backend.agentWritesRole(
          RoleFile(role: role ?? TemplatesPage.reviewer, body: body),
          project: Projects.kestrel.id,
        );
        await settle(tester);
      }

      /// kestrel's reviewer's file as it stands.
      Future<RoleFile> fileNow() => backend.roleFile(
        'reviewer',
        TemplatePlace.project,
        project: Projects.kestrel.id,
      );

      testWidgets(
        'when an agent writes its file with other instructions, on Claude, '
        'then its box and what it runs on show them.',
        (tester) async {
          await show(tester);

          await agentWrites(
            tester,
            'You walk the app.',
            role: TemplatesPage.reviewer.copyWith(
              agent: AgentKind.claude,
              model: 'Opus',
              effort: 'high',
            ),
          );

          expect(
            (
              box: _boxOf(tester),
              runsOn: inRolesView(
                find.text('Claude · Opus · high'),
              ).evaluate().length,
            ),
            (box: 'You walk the app.', runsOn: 1),
          );
        },
      );

      testWidgets(
        'when you change their first line and, before it is saved, an agent their last, '
        'then its file and its box hold both, and nothing is said.',
        (tester) async {
          await show(tester);

          await tester.enterText(
            instructions,
            'You review slowly.\n$_middle\n$_last',
          );
          await agentWrites(tester, '$_first\n$_middle\nCite the line.');
          await tester.pump(RolesView.saveAfter);
          await settle(tester);

          const both = 'You review slowly.\n$_middle\nCite the line.';
          expect(
            (
              file: (await fileNow()).body,
              box: _boxOf(tester),
              says: unsavedIn(tester, rolesView),
            ),
            (file: both, box: both, says: null),
          );
        },
      );

      testWidgets(
        'when you change their first line and an agent changes their last while your save is on its way, '
        'then its file holds both.',
        (tester) async {
          final saving = Completer<void>();
          await show(tester);

          backend.roleSavesWait.add(saving.future);
          await tester.enterText(
            instructions,
            'You review slowly.\n$_middle\n$_last',
          );
          await tester.pump(RolesView.saveAfter);
          await agentWrites(tester, '$_first\n$_middle\nCite the line.');
          saving.complete();
          await settle(tester);

          expect(
            (await fileNow()).body,
            'You review slowly.\n$_middle\nCite the line.',
          );
        },
      );

      testWidgets(
        'when you pick high and, while that is on its way, an agent writes its instructions, '
        'then its file holds them, at high.',
        (tester) async {
          final saving = Completer<void>();
          await show(tester);

          backend.roleSavesWait.add(saving.future);
          await tester.tap(inRolesView(find.text('Codex · astra · xhigh')));
          await settle(tester);
          await tester.tap(find.text('high'));
          await settle(tester);
          await agentWrites(tester, 'You walk the app.');
          saving.complete();
          await settle(tester);

          final file = await fileNow();
          expect(
            (body: file.body, effort: file.role.effort),
            (body: 'You walk the app.', effort: 'high'),
          );
        },
      );

      testWidgets(
        'when your cursor stands in their last line and an agent adds a line over them, '
        'then your cursor stands in the same words.',
        (tester) async {
          await show(tester);
          final field = tester.widget<TextField>(instructions).controller!;
          field.selection = TextSelection.collapsed(
            offset: _body.indexOf('repeats'),
          );

          await agentWrites(tester, 'Read the brief first.\n$_body');

          expect(field.selection.textAfter(field.text), 'repeats.');
        },
      );

      testWidgets(
        'when your cursor stands in their middle line and an agent adds a line over them and changes their last at once, '
        'then your cursor stands in the same words.',
        (tester) async {
          await show(tester);
          final field = tester.widget<TextField>(instructions).controller!;
          field.selection = TextSelection.collapsed(
            offset: _body.indexOf('rewrites'),
          );

          await agentWrites(
            tester,
            'Read the brief first.\n$_first\n$_middle\nSay what repeats, and cite the line.',
          );

          expect(
            field.selection.textAfter(field.text),
            'rewrites.\nSay what repeats, and cite the line.',
          );
        },
      );

      testWidgets('when you leave an empty line at their end and let it save, '
          'then your empty line stays under your cursor.', (tester) async {
        await show(tester);

        await tester.enterText(instructions, '$_body\nOne more.\n');
        await tester.pump(RolesView.saveAfter);
        await settle(tester);

        expect(_boxOf(tester), '$_body\nOne more.\n');
      });

      testWidgets(
        'when you change a line, an agent the same line and a second passes, '
        "then its file stays the agent's, yours in the box, and the line under it says when its file changed and that yours isn't saved.",
        (tester) async {
          const yours = '$_first\n$_middle\nSay what is new.';
          const theirs = '$_first\n$_middle\nCite the line.';
          await show(tester);

          await tester.enterText(instructions, yours);
          await agentWrites(tester, theirs);
          await tester.pump(RolesView.saveAfter);
          await settle(tester);

          expect(
            (
              file: (await fileNow()).body,
              box: _boxOf(tester),
              says: unsavedIn(tester, rolesView),
            ),
            (
              file: theirs,
              box: yours,
              says:
                  "Its file changed at 14:31. Your changes aren't saved. · Save my changes · Use the file's version",
            ),
          );
        },
      );

      group(
        'and a line of yours an agent changed too, which waits under its box,',
        () {
          const yours = '$_first\n$_middle\nSay what is new.';
          const theirs = '$_first\n$_middle\nCite the line.';

          Future<void> showBoth(WidgetTester tester) async {
            await show(tester);
            await tester.enterText(instructions, yours);
            await agentWrites(tester, theirs);
          }

          testWidgets('when you click Save my changes, '
              'then its file holds yours, and the line goes.', (tester) async {
            await showBoth(tester);

            await tester.tap(inRolesView(find.text('Save my changes')));
            await settle(tester);

            expect(
              (
                file: (await fileNow()).body,
                box: _boxOf(tester),
                says: unsavedIn(tester, rolesView),
              ),
              (file: yours, box: yours, says: null),
            );
          });

          testWidgets(
            "when you click Use the file's version, "
            "then its box shows the agent's, nothing is written, and the line goes.",
            (tester) async {
              await showBoth(tester);

              await tester.tap(
                inRolesView(find.text("Use the file's version")),
              );
              await settle(tester);

              expect(
                (
                  box: _boxOf(tester),
                  saved: backend.rolesSaved.length,
                  says: unsavedIn(tester, rolesView),
                ),
                (box: theirs, saved: 0, says: null),
              );
            },
          );

          testWidgets('when you put your line back as it was, '
              "then its box shows the agent's, and the line goes.", (
            tester,
          ) async {
            await showBoth(tester);

            await tester.enterText(instructions, _body);
            await settle(tester);

            expect(
              (box: _boxOf(tester), says: unsavedIn(tester, rolesView)),
              (box: theirs, says: null),
            );
          });

          testWidgets('when you pick navigator and come back to it, '
              'then yours is in its box still, waiting.', (tester) async {
            await showBoth(tester);

            await tester.tap(listRowSaying('navigator'));
            await settle(tester);
            await tester.tap(listRowSaying('reviewer').first);
            await settle(tester);

            expect(
              (box: _boxOf(tester), says: unsavedIn(tester, rolesView)),
              (
                box: yours,
                says:
                    "Its file changed at 14:31. Your changes aren't saved. · Save my changes · Use the file's version",
              ),
            );
          });

          testWidgets(
            'when Roles and teams is left with Escape and opened again, '
            'then yours is in its box still, waiting.',
            (tester) async {
              await showBoth(tester);

              await tester.sendKeyEvent(LogicalKeyboardKey.escape);
              await tester.pump();
              await tester.sendKeyEvent(LogicalKeyboardKey.escape);
              await settle(tester);
              await openRolesAndTeams(tester);

              expect(
                (
                  box: _boxOf(tester),
                  waits: unsavedIn(tester, rolesView) != null,
                ),
                (box: yours, waits: true),
              );
            },
          );

          testWidgets(
            'when you click Save my changes and an agent has changed it once more as your save goes, '
            "then it waits again, its file the agent's.",
            (tester) async {
              final saving = Completer<void>();
              await showBoth(tester);

              backend.roleSavesWait.add(saving.future);
              await tester.tap(inRolesView(find.text('Save my changes')));
              await tester.pump();
              backend.agentWritesRole(
                RoleFile(role: TemplatesPage.reviewer, body: 'Start anew.'),
                project: Projects.kestrel.id,
              );
              saving.complete();
              await settle(tester);

              expect(
                (
                  file: (await fileNow()).body,
                  box: _boxOf(tester),
                  waits: unsavedIn(tester, rolesView) != null,
                ),
                (file: 'Start anew.', box: yours, waits: true),
              );
            },
          );
        },
      );

      testWidgets(
        'when you change a line, an agent the same line, and half a short motion passes, '
        'then the line under its box is opening in, part of its height there.',
        (tester) async {
          await show(tester);
          await tester.enterText(instructions, '$_first\n$_middle\nOne.');

          backend.agentWritesRole(
            RoleFile(
              role: TemplatesPage.reviewer,
              body: '$_first\n$_middle\nTwo.',
            ),
            project: Projects.kestrel.id,
          );
          await framesUntilFound(
            tester,
            inRolesView(find.text('Save my changes')),
          );
          await tester.pump();
          await tester.pump(midMotion);
          final line = inRolesView(find.byType(UnsavedLine));
          final middle = tester.getSize(line).height;
          await settle(tester);
          final whole = tester.getSize(line).height;

          expect(
            (opening: middle > 0, partway: middle < whole),
            (opening: true, partway: true),
          );
        },
      );

      testWidgets('when an agent deletes its file, '
          'then your first role shows in its place, and its row goes.', (
        tester,
      ) async {
        await show(tester);

        backend.agentDeletesRole(
          'reviewer',
          TemplatePlace.project,
          project: Projects.kestrel.id,
        );
        await settle(tester);

        expect(
          (
            runsOn: inRolesView(
              find.text('Claude · Opus · max'),
            ).evaluate().length,
            reviewers: listRowSaying('reviewer').evaluate().length,
          ),
          (runsOn: 1, reviewers: 1),
        );
      });

      testWidgets(
        'when you write in them, an agent deletes its file and a second passes, '
        "then yours stays in its box, its row in the list, and the line under it says the role's file is missing, with Save my changes alone.",
        (tester) async {
          await show(tester);

          await tester.enterText(instructions, 'You review slowly.');
          backend.agentDeletesRole(
            'reviewer',
            TemplatePlace.project,
            project: Projects.kestrel.id,
          );
          await tester.pump(RolesView.saveAfter);
          await settle(tester);

          expect(
            (
              box: _boxOf(tester),
              reviewers: listRowSaying('reviewer').evaluate().length,
              says: unsavedIn(tester, rolesView),
            ),
            (
              box: 'You review slowly.',
              reviewers: 2,
              says:
                  "The role's file is missing. Your changes aren't saved. · Save my changes",
            ),
          );
        },
      );

      group(
        'and "You review slowly." written in them as an agent deleted its file,',
        () {
          const yours = 'You review slowly.';
          const says =
              "The role's file is missing. Your changes aren't saved. · Save my changes";

          Future<void> showGone(WidgetTester tester) async {
            await show(tester);
            await tester.enterText(instructions, yours);
            backend.agentDeletesRole(
              'reviewer',
              TemplatePlace.project,
              project: Projects.kestrel.id,
            );
            await settle(tester);
          }

          testWidgets('when you click Save my changes, '
              'then its file is there again, holding yours.', (tester) async {
            await showGone(tester);

            await tester.tap(inRolesView(find.text('Save my changes')));
            await settle(tester);

            expect(
              (
                file: (await fileNow()).body,
                says: unsavedIn(tester, rolesView),
              ),
              (file: yours, says: null),
            );
          });

          testWidgets('when you pick navigator and come back to it, '
              'then yours is in its box still, waiting.', (tester) async {
            await showGone(tester);

            await tester.tap(listRowSaying('navigator'));
            await settle(tester);
            await tester.tap(listRowSaying('reviewer').first);
            await settle(tester);

            expect(
              (box: _boxOf(tester), says: unsavedIn(tester, rolesView)),
              (box: yours, says: says),
            );
          });

          testWidgets(
            'when Roles and teams is left with Escape, opened again and it picked, '
            'then yours is in its box still, waiting.',
            (tester) async {
              await showGone(tester);

              await tester.sendKeyEvent(LogicalKeyboardKey.escape);
              await tester.pump();
              await tester.sendKeyEvent(LogicalKeyboardKey.escape);
              await settle(tester);
              await openRolesAndTeams(tester);
              await tester.tap(listRowSaying('reviewer').first);
              await settle(tester);

              expect(
                (box: _boxOf(tester), says: unsavedIn(tester, rolesView)),
                (box: yours, says: says),
              );
            },
          );

          testWidgets(
            'when you pick navigator, come back to it and click Save my changes, '
            'then its file is there again, holding yours.',
            (tester) async {
              await showGone(tester);

              await tester.tap(listRowSaying('navigator'));
              await settle(tester);
              await tester.tap(listRowSaying('reviewer').first);
              await settle(tester);
              await tester.tap(inRolesView(find.text('Save my changes')));
              await settle(tester);

              expect((await fileNow()).body, yours);
            },
          );
        },
      );
    },
  );

  group("Given kestrel's Build team open in Roles and teams from Design pages,", () {
    late FakeBackend backend;
    late TeamTemplate build;

    setUp(() {
      backend = TemplatesPage.backend();
      build = backend.projectTeams[Projects.kestrel.id]!.single;
    });

    Future<void> show(WidgetTester tester) async {
      await showAgentsPage(tester, backend, chat: ChatState.designPages.id);
      await openRolesAndTeams(tester);
      await tester.tap(listRowSaying('Build team'));
      await settle(tester);
    }

    /// Has an agent write Build team's file with [members].
    void agentWrites(List<TeamAgent> members) => backend.agentWritesTeam(
      build.copyWith(members: members),
      project: Projects.kestrel.id,
    );

    /// The members Build team's file holds, by their names.
    String membersNow() => [
      for (final member
          in backend.projectTeams[Projects.kestrel.id]!.single.members)
        member.name,
    ].join(' ');

    testWidgets(
      'when an agent adds a tester to it and half a short motion passes, '
      "then the tester's row is opening in, part of its height there, and each other row stays where it was.",
      (tester) async {
        await show(tester);
        final before = tester.getTopLeft(teamRowOf('navigator'));

        agentWrites([
          ...build.members,
          const TeamAgent(name: 'tester', role: 'reviewer'),
        ]);
        await framesUntilFound(tester, teamRowOf('tester'));
        await tester.pump();
        await tester.pump(midMotion);
        final add = inRolesView(find.text('Add a member'));
        final middle = tester.getTopLeft(add).dy;
        final still = tester.getTopLeft(teamRowOf('navigator')) == before;
        await settle(tester);

        expect(
          (still: still, partway: middle < tester.getTopLeft(add).dy),
          (still: true, partway: true),
        );
      },
    );

    testWidgets(
      'when you leave server-reviewer out and, while that is on its way, an agent adds a tester, '
      'then its file has the tester and no server-reviewer.',
      (tester) async {
        final saving = Completer<void>();
        await show(tester);

        backend.teamSavesWait.add(saving.future);
        await tester.tap(iconButtonSaying('Leave server-reviewer out'));
        await tester.pump();
        agentWrites([
          ...build.members,
          const TeamAgent(name: 'tester', role: 'reviewer'),
        ]);
        saving.complete();
        await settle(tester);

        expect(
          membersNow(),
          'app-implementer server-implementer app-reviewer '
          'light-implementer navigator tester',
        );
      },
    );

    testWidgets(
      'when you leave server-reviewer out, '
      'then each other member is written as its file had it, on its own role still.',
      (tester) async {
        await show(tester);

        await tester.tap(iconButtonSaying('Leave server-reviewer out'));
        await settle(tester);

        expect(backend.teamsSaved.single.$1.members, [
          for (final member in build.members)
            if (member.name != 'server-reviewer') member,
        ]);
      },
    );

    group(
      'and server-reviewer left out by you as an agent ran it on Claude, which waits under its rows,',
      () {
        Future<void> showBoth(WidgetTester tester) async {
          final saving = Completer<void>();
          await show(tester);
          backend.teamSavesWait.add(saving.future);
          await tester.tap(iconButtonSaying('Leave server-reviewer out'));
          await tester.pump();
          agentWrites([
            for (final member in build.members)
              member.name == 'server-reviewer'
                  ? member.copyWith(agent: AgentKind.claude)
                  : member,
          ]);
          saving.complete();
          await settle(tester);
        }

        testWidgets(
          'when navigator is picked and Build team again, '
          "then its rows show yours still, its file the agent's, and the line says so.",
          (tester) async {
            await showBoth(tester);

            await tester.tap(listRowSaying('navigator'));
            await settle(tester);
            await tester.tap(listRowSaying('Build team'));
            await settle(tester);

            expect(
              (
                row: teamRowOf('server-reviewer').evaluate().length,
                file: membersNow().contains('server-reviewer'),
                says: unsavedIn(tester, rolesView),
              ),
              (
                row: 0,
                file: true,
                says:
                    "Its file changed at 14:31. Your changes aren't saved. · Save my changes · Use the file's version",
              ),
            );
          },
        );

        testWidgets('when you click Save my changes, '
            'then its file has no server-reviewer, and the line goes.', (
          tester,
        ) async {
          await showBoth(tester);

          await tester.tap(inRolesView(find.text('Save my changes')));
          await settle(tester);

          expect(
            (
              file: membersNow().contains('server-reviewer'),
              says: unsavedIn(tester, rolesView),
            ),
            (file: false, says: null),
          );
        });

        testWidgets("when you click Use the file's version, "
            'then server-reviewer is back on Claude, and the line goes.', (
          tester,
        ) async {
          await showBoth(tester);

          await tester.tap(inRolesView(find.text("Use the file's version")));
          await settle(tester);

          expect(
            (
              runsOn: inTeamRow(
                'server-reviewer',
                find.textContaining('Claude'),
              ).evaluate().length,
              says: unsavedIn(tester, rolesView),
            ),
            (runsOn: 1, says: null),
          );
        });
      },
    );
  });
}
