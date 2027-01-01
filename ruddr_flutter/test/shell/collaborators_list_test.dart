import 'dart:async';

import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/material.dart' show TextField;
import 'package:ruddr_flutter/src/shell/on_its_way.dart' show onItsWayAfter;

import '../support/app.dart' show mouseIn;
import '../support/fixtures.dart' show MadeUp;
import '../support/keys.dart' show tipSays;
import '../support/motion.dart'
    show eachFrame, midMotion, motionLimit, settle, stepsEachFrameTo;
import '../support/project_terminals.dart' show waitOutMotion;
import '../support/pull_requests.dart';

// A project's Collaborators list on the fake (A385; the GitHub page's
// Collaborators; design page 98's sheet): the sheet its PRs view's head
// opens, its groups and their rows, each row's ✕ shown as the pointer rests
// on it (L490), and its three changes, each moving the login's pull requests
// between the lanes.

void main() {
  group(
    "Given harbor on GitHub with page 98's PRs and its Collaborators list, its six members from GitHub and dependabot,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = HarborPulls.backend(
          HarborPulls.all,
          collaborators: HarborPulls.listed,
        ),
      );

      testWidgets(
        'when Collaborators list is clicked, '
        "then its sheet lists From GitHub's members, the most open PRs first, then dependabot under Added by you.",
        (tester) async {
          await startOnHarbor(tester, backend);

          await openCollaborators(tester);

          expect(collaboratorsRead(tester), [
            'From GitHub',
            'tolsen · 6 open',
            'mira-k · 5 open',
            'jbollard · 4 open',
            'renata-v · 4 open',
            'harbor-owner you · 3 open',
            'pallas-o · 3 open',
            'Added by you',
            'dependabot · 2 open',
          ]);
        },
      );

      testWidgets('when Collaborators list is clicked and then its Done, '
          'then its sheet is gone.', (tester) async {
        await startOnHarbor(tester, backend);
        await openCollaborators(tester);

        await tester.tap(find.text('Done'));
        await waitOutMotion(tester);

        expect(collaboratorsSheet, findsNothing);
      });

      testWidgets('when Collaborators list is clicked and Esc then pressed, '
          'then its sheet is gone.', (tester) async {
        await startOnHarbor(tester, backend);
        await openCollaborators(tester);

        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await waitOutMotion(tester);

        expect(collaboratorsSheet, findsNothing);
      });

      testWidgets('when quillon is typed in Add a login… and Esc then pressed, '
          'then its sheet is gone, as Esc closes it anywhere in it.', (
        tester,
      ) async {
        await startOnHarbor(tester, backend);
        await openCollaborators(tester);
        await tester.enterText(
          find.descendant(
            of: collaboratorsSheet,
            matching: find.byType(TextField),
          ),
          'quillon',
        );

        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await waitOutMotion(tester);

        expect(collaboratorsSheet, findsNothing);
      });

      testWidgets(
        'when Collaborators list is clicked and the window then clicked left of its sheet, '
        'then its sheet is gone.',
        (tester) async {
          await startOnHarbor(tester, backend);
          await openCollaborators(tester);

          await tester.tapAt(
            Offset(tester.getTopLeft(collaboratorsSheet).dx / 2, 400),
          );
          await waitOutMotion(tester);

          expect(collaboratorsSheet, findsNothing);
        },
      );

      testWidgets(
        "when tolsen's ✕ in its sheet is clicked, "
        "then its lanes read Collaborators 21 and Community 54, Collaborators without tolsen's #5007, #6085, #6087 and #6112, and its 9 other drafts.",
        (tester) async {
          await startOnHarbor(tester, backend);
          await openCollaborators(tester);

          await takeOff(tester, 'tolsen');

          expect(
            [...lanesRead(tester), ...laneRead(tester)],
            [
              'Collaborators 21',
              'Community 54',
              '#5602',
              '#5603',
              '#5690',
              '#5902',
              '#4863',
              '#4882',
              '#5812',
              '#6128',
              '#6131',
              '#6152',
              '2 upgrades, by dependabot · both failing CI',
              '9 drafts, never your move until marked ready',
            ],
          );
        },
      );

      testWidgets(
        "when tolsen's ✕ in its sheet is clicked, "
        'then From GitHub lists its five other members, tolsen off the list (n10).',
        (tester) async {
          await startOnHarbor(tester, backend);
          await openCollaborators(tester);

          await takeOff(tester, 'tolsen');

          expect(collaboratorsRead(tester).take(6), [
            'From GitHub',
            'mira-k · 5 open',
            'jbollard · 4 open',
            'renata-v · 4 open',
            'harbor-owner you · 3 open',
            'pallas-o · 3 open',
          ]);
        },
      );

      testWidgets(
        "when tolsen's ✕ in its sheet is clicked and tolsen then added in Add a login…, "
        "then its lanes read Collaborators 27 and Community 48 again, tolsen's #5007, #6085, #6087 and #6112 back in Collaborators.",
        (tester) async {
          await startOnHarbor(tester, backend);
          await openCollaborators(tester);
          await takeOff(tester, 'tolsen');

          await addLogin(tester, 'tolsen');

          expect(
            (
              tabs: lanesRead(tester).join(', '),
              back: laneRead(
                tester,
              ).toSet().containsAll(['#5007', '#6085', '#6087', '#6112']),
            ),
            (tabs: 'Collaborators 27, Community 48', back: true),
          );
        },
      );

      testWidgets(
        "when tolsen's ✕ in its sheet is clicked and tolsen then added in Add a login…, "
        'then tolsen stands under Added by you after dependabot, with 6 open.',
        (tester) async {
          await startOnHarbor(tester, backend);
          await openCollaborators(tester);
          await takeOff(tester, 'tolsen');

          await addLogin(tester, 'tolsen');

          expect(collaboratorsRead(tester).skip(6), [
            'Added by you',
            'dependabot · 2 open',
            'tolsen · 6 open',
          ]);
        },
      );

      testWidgets("when the pointer rests on tolsen's ✕ in its sheet, "
          'then its tip says Remove tolsen from collaborators (n18).', (
        tester,
      ) async {
        await startOnHarbor(tester, backend);
        await openCollaborators(tester);
        final mouse = await mouseIn(tester);

        await mouse.moveTo(tester.getCenter(removeOf('tolsen')));
        await tester.pump();

        expect(
          tipSays(removeOf('tolsen'), 'Remove tolsen from collaborators'),
          findsOneWidget,
        );
      });

      testWidgets(
        'when Collaborators list is clicked with no pointer over its sheet, '
        "then no row's ✕ shows, a member's nor dependabot's (n23).",
        (tester) async {
          await startOnHarbor(tester, backend);

          await openCollaborators(tester);

          expect(
            {
              for (final login in ['tolsen', 'pallas-o', 'dependabot'])
                login: removeShownOf(tester, login),
            },
            {'tolsen': 0, 'pallas-o': 0, 'dependabot': 0},
          );
        },
      );

      testWidgets(
        "when the pointer rests on tolsen's row in its sheet, "
        "then tolsen's ✕ alone shows, mira-k's and dependabot's hidden (n23).",
        (tester) async {
          await startOnHarbor(tester, backend);
          await openCollaborators(tester);

          await restOnCollaborator(tester, 'tolsen');
          await tester.pump();
          await tester.pump(motionLimit);

          expect(
            {
              for (final login in ['tolsen', 'mira-k', 'dependabot'])
                login: removeShownOf(tester, login),
            },
            {'tolsen': 1, 'mira-k': 0, 'dependabot': 0},
          );
        },
      );

      testWidgets("when the pointer rests on dependabot's row in its sheet, "
          "then dependabot's ✕ shows, as an added login's does (n23).", (
        tester,
      ) async {
        await startOnHarbor(tester, backend);
        await openCollaborators(tester);

        await restOnCollaborator(tester, 'dependabot');
        await tester.pump();
        await tester.pump(motionLimit);

        expect(removeShownOf(tester, 'dependabot'), 1);
      });

      testWidgets(
        "when the pointer comes to rest on tolsen's row in its sheet, "
        "then tolsen's ✕ fades in, partly midway and whole by motion.md's limit.",
        (tester) async {
          await startOnHarbor(tester, backend);
          await openCollaborators(tester);

          await restOnCollaborator(tester, 'tolsen');
          await tester.pump();
          await tester.pump(midMotion);
          final midway = removeShownOf(tester, 'tolsen');
          await tester.pump(motionLimit - midMotion);

          expect(
            (
              midway: midway > 0 && midway < 1,
              end: removeShownOf(tester, 'tolsen'),
            ),
            (midway: true, end: 1.0),
          );
        },
      );

      testWidgets(
        "when the pointer rests on tolsen's row in its sheet and then leaves it for the sheet's head, "
        "then tolsen's ✕ is hidden again once motion.md's limit has passed.",
        (tester) async {
          await startOnHarbor(tester, backend);
          await openCollaborators(tester);
          final mouse = await restOnCollaborator(tester, 'tolsen');
          await tester.pump();
          await tester.pump(motionLimit);

          await mouse.moveTo(
            tester.getCenter(
              find.descendant(
                of: collaboratorsSheet,
                matching: find.text('Collaborators'),
              ),
            ),
          );
          await tester.pump();
          await tester.pump(motionLimit);

          expect(removeShownOf(tester, 'tolsen'), 0);
        },
      );

      testWidgets(
        'when quillon is typed in Add a login… and Enter pressed, '
        "then its lanes read Collaborators 28 and Community 47, quillon's #5330 in Collaborators after the pinned #5007.",
        (tester) async {
          await startOnHarbor(tester, backend);
          await openCollaborators(tester);

          await addLogin(tester, 'quillon');

          expect(
            [...lanesRead(tester), ...laneRead(tester).take(2)],
            ['Collaborators 28', 'Community 47', '#5007', '#5330'],
          );
        },
      );

      testWidgets(
        'when quillon is typed in Add a login… and Enter pressed, '
        'then quillon stands under Added by you after dependabot, with 1 open.',
        (tester) async {
          await startOnHarbor(tester, backend);
          await openCollaborators(tester);

          await addLogin(tester, 'quillon');

          expect(collaboratorsRead(tester).skip(7), [
            'Added by you',
            'dependabot · 2 open',
            'quillon · 1 open',
          ]);
        },
      );

      testWidgets(
        "when quillon is added in Add a login… and its ✕ then clicked, "
        "then its lanes read Collaborators 27 and Community 48 again, quillon's #5330 gone from Collaborators.",
        (tester) async {
          await startOnHarbor(tester, backend);
          await openCollaborators(tester);
          await addLogin(tester, 'quillon');

          await takeOff(tester, 'quillon');

          expect(
            [...lanesRead(tester), ...laneRead(tester).take(2)],
            ['Collaborators 27', 'Community 48', '#5007', '#5602'],
          );
        },
      );

      testWidgets(
        "when quillon is added in Add a login… and its ✕ then clicked, "
        'then Added by you holds dependabot alone again.',
        (tester) async {
          await startOnHarbor(tester, backend);
          await openCollaborators(tester);
          await addLogin(tester, 'quillon');

          await takeOff(tester, 'quillon');

          expect(collaboratorsRead(tester).skip(7), [
            'Added by you',
            'dependabot · 2 open',
          ]);
        },
      );

      testWidgets(
        'when nobody-yet, a login with no open PRs, is added in Add a login…, '
        'then its row reads none open.',
        (tester) async {
          await startOnHarbor(tester, backend);
          await openCollaborators(tester);

          await addLogin(tester, 'nobody-yet');

          expect(collaboratorsRead(tester).last, 'nobody-yet · none open');
        },
      );

      testWidgets(
        'when quillon is typed in Add a login…, Enter pressed and the frames that follow watched, '
        "then its row opens in under dependabot's, the field moving down by the row's room through places between.",
        (tester) async {
          await startOnHarbor(tester, backend);
          await openCollaborators(tester);
          final field = find.descendant(
            of: collaboratorsSheet,
            matching: find.byType(TextField),
          );
          final from = tester.getTopLeft(field).dy;
          await tester.enterText(field, 'quillon');

          await tester.sendKeyEvent(LogicalKeyboardKey.enter);
          final places = await eachFrame(
            tester,
            motionLimit,
            () => tester.getTopLeft(field).dy,
          );

          final room =
              tester.getBottomLeft(collaboratorRow('quillon')).dy -
              tester.getBottomLeft(collaboratorRow('dependabot')).dy;
          expect(places, stepsEachFrameTo(from + room));
        },
      );

      testWidgets(
        'when quillon is added in Add a login…, its ✕ then clicked and the frames that follow watched, '
        "then its row folds away, the field moving up by the row's room through places between.",
        (tester) async {
          await startOnHarbor(tester, backend);
          await openCollaborators(tester);
          await addLogin(tester, 'quillon');
          final field = find.descendant(
            of: collaboratorsSheet,
            matching: find.byType(TextField),
          );
          final from = tester.getTopLeft(field).dy;
          final room =
              tester.getBottomLeft(collaboratorRow('quillon')).dy -
              tester.getBottomLeft(collaboratorRow('dependabot')).dy;

          await clickRemove(tester, 'quillon');
          final places = await eachFrame(
            tester,
            motionLimit,
            () => tester.getTopLeft(field).dy,
          );

          expect(places, stepsEachFrameTo(from - room));
        },
      );
    },
  );

  group(
    "Given harbor on GitHub with page 98's PRs, its Collaborators list not read yet,",
    () {
      late FakeBackend backend;

      setUp(
        () =>
            backend = HarborPulls.backend(HarborPulls.all)
              ..holdCollaborators(MadeUp.harbor.id),
      );

      testWidgets(
        'when Collaborators list is clicked, its reading face fades in whole and the list then comes, '
        'then once the sheet draws the list, From GitHub stands under the reading face as it leaves (loading.md).',
        (tester) async {
          await startOnHarbor(tester, backend);
          await openCollaborators(tester);
          await tester.pump(onItsWayAfter);
          await tester.pump();
          await tester.pump(motionLimit);
          await tester.pump();

          backend.tellCollaborators(MadeUp.harbor.id, HarborPulls.listed);
          // The frame its list lands in, then the one the sheet draws it in,
          // neither moving the motion on.
          await tester.pump();
          await tester.pump();

          expect(
            [
              find.descendant(
                of: collaboratorsSheet,
                matching: find.text('Reading the Collaborators list…'),
              ),
              find.descendant(
                of: collaboratorsSheet,
                matching: find.text('From GitHub'),
              ),
            ].map((found) => found.evaluate().length).toList(),
            [1, 1],
          );
        },
      );

      testWidgets(
        'when Collaborators list is clicked, its reading face fades in whole and the list then comes, '
        'then once the motion ends the face is gone and From GitHub stands.',
        (tester) async {
          await startOnHarbor(tester, backend);
          await openCollaborators(tester);
          await tester.pump(onItsWayAfter);
          await tester.pump();
          await tester.pump(motionLimit);
          await tester.pump();

          backend.tellCollaborators(MadeUp.harbor.id, HarborPulls.listed);
          await settle(tester);

          expect(
            [
              find.descendant(
                of: collaboratorsSheet,
                matching: find.text('Reading the Collaborators list…'),
              ),
              find.descendant(
                of: collaboratorsSheet,
                matching: find.text('From GitHub'),
              ),
            ].map((found) => found.evaluate().length).toList(),
            [0, 1],
          );
        },
      );

      testWidgets(
        "when Collaborators list is clicked and the server then doesn't answer in 20 s, "
        "then its sheet says Couldn't read the Collaborators list, over why: the server didn't answer in 20 s.",
        (tester) async {
          await startOnHarbor(tester, backend);
          await openCollaborators(tester);

          backend.failCollaborators(
            MadeUp.harbor.id,
            TimeoutException('', const Duration(seconds: 20)),
          );
          await settle(tester);

          final words = find.descendant(
            of: collaboratorsSheet,
            matching: find.text("Couldn't read the Collaborators list"),
          );
          final why = find.descendant(
            of: collaboratorsSheet,
            matching: find.text("The server didn't answer in 20 s"),
          );
          expect(
            tester.getBottomLeft(words).dy <= tester.getTopLeft(why).dy,
            isTrue,
          );
        },
      );

      testWidgets(
        "when Collaborators list is clicked, the server then doesn't answer in 20 s, "
        "and Couldn't read the Collaborators list is clicked once the list is read, "
        "then its sheet lists From GitHub's members and dependabot under Added by you.",
        (tester) async {
          await startOnHarbor(tester, backend);
          await openCollaborators(tester);
          backend.failCollaborators(
            MadeUp.harbor.id,
            TimeoutException('', const Duration(seconds: 20)),
          );
          await settle(tester);
          backend.tellCollaborators(MadeUp.harbor.id, HarborPulls.listed);

          await tester.tap(
            find.descendant(
              of: collaboratorsSheet,
              matching: find.text("Couldn't read the Collaborators list"),
            ),
          );
          await waitOutMotion(tester);

          expect(collaboratorsRead(tester), [
            'From GitHub',
            'tolsen · 6 open',
            'mira-k · 5 open',
            'jbollard · 4 open',
            'renata-v · 4 open',
            'harbor-owner you · 3 open',
            'pallas-o · 3 open',
            'Added by you',
            'dependabot · 2 open',
          ]);
        },
      );
    },
  );
}
