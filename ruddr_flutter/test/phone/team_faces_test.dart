import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/shell/team.dart';
import 'package:ruddr_flutter/src/widgets/avatar.dart';

import '../support/app.dart';
import '../support/builds.dart';
import '../support/captures.dart';
import '../support/face_dots.dart';
import '../support/keys.dart' show justAbove, tipSays;
import '../support/large_team.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/semantics.dart';
import '../support/team_rows.dart';
import 'icon_tips_test.dart' show pressLongAt;

// small-r8/p1 D (A574) on the phone: the owner's team of 32 was pressed into
// the row under the app bar, each showing less than half its face.

/// Opens the team's chat among [chats] on the phone, [pixelsAPoint] of its
/// screen, and lets it all come in.
Future<FakeBackend> openTeamOnPhone(
  WidgetTester tester,
  List<Chat> chats, {
  double pixelsAPoint = 1,
}) async {
  setPhoneDrawingSize(tester);
  tester.view
    ..physicalSize = phoneDrawing * pixelsAPoint
    ..devicePixelRatio = pixelsAPoint;
  final backend = FakeBackend(chats: chats);
  await pumpApp(tester, backend: backend, clock: drawingClock(largeTeamAt));
  await showChat(tester, lead);
  await tester.pump(motionLimit);
  return backend;
}

void main() {
  readsSemantics();

  group(
    'Given the chat of a team of 32 open on the phone, its first 18 at work and the rest at rest,',
    () {
      List<Chat> team() => largeTeam(of: 32, atWork: 18, leadAtWork: true);

      testWidgets(
        'when the phone shows it, '
        'then the row under its app bar has the first eight at work, all of them moving, then 18 (small-r8/p1 D).',
        (tester) async {
          await openTeamOnPhone(tester, team());

          expect(headShows(tester), (
            faces: '0 1 2 3 4 5 6 7',
            moving: '0 1 2 3 4 5 6 7',
            faded: '',
            dots: '',
            words: '18',
          ));
        },
      );

      testWidgets('when its team button is pressed long, '
          'then its tip says 18 at work, 14 at rest.', (tester) async {
        await openTeamOnPhone(tester, team());

        await pressLongAt(tester, justAbove(tester, find.byType(TeamButton)));

        expect(
          tipSays(find.byType(TeamButton), '18 at work, 14 at rest'),
          findsOneWidget,
        );
      });

      testWidgets('when a screen reader reads its team button, '
          'then it says 18 at work, 14 at rest.', (tester) async {
        await openTeamOnPhone(tester, team());

        final says = teamSays(tester);

        expect(says, '18 at work, 14 at rest');
      });

      testWidgets('when its team button is tapped, '
          "then the team's sheet opens with a row for each of the 32.", (
        tester,
      ) async {
        await openTeamOnPhone(tester, team());

        await tester.tap(find.byType(TeamButton));
        await tester.pump();
        await tester.pump(motionLimit);

        expect(teamRowNames(tester), [
          for (var index = 0; index < 32; index++) 'member-$index',
        ]);
      });

      testWidgets(
        "when the third's turn ends, "
        'then its face goes, the ninth comes in after the others, and 17 stands after them.',
        (tester) async {
          final backend = await openTeamOnPhone(tester, team());

          await changeTeam(tester, backend, memberAt(2), ended);

          expect(headShows(tester), (
            faces: '0 1 3 4 5 6 7 8',
            moving: '0 1 3 4 5 6 7 8',
            faded: '',
            dots: '',
            words: '17',
          ));
        },
      );

      testWidgets("when the twelfth's turn ends, "
          'then the same eight faces stand, and 17 after them.', (
        tester,
      ) async {
        final backend = await openTeamOnPhone(tester, team());

        await changeTeam(tester, backend, memberAt(11), ended);

        expect(headShows(tester), (
          faces: '0 1 2 3 4 5 6 7',
          moving: '0 1 2 3 4 5 6 7',
          faded: '',
          dots: '',
          words: '17',
        ));
      });

      testWidgets(
        'when an Allow? of the 21st, at rest, reaches you, '
        'then its face comes first, with its dot, the first seven at work after it, and 18 still.',
        (tester) async {
          final backend = await openTeamOnPhone(tester, team());

          await changeTeam(
            tester,
            backend,
            memberAt(20),
            (member) => asking(member, forwarded: 'The push needs your word.'),
          );

          expect(headShows(tester), (
            faces: '20 0 1 2 3 4 5 6',
            moving: '0 1 2 3 4 5 6',
            faded: '',
            dots: '20 need',
            words: '18',
          ));
        },
      );

      testWidgets(
        'when the 21st waits at an Allow? its coordinator is to answer, '
        'then no face in the row changes, and none builds again (shell.md, Needs you is what blocks).',
        (tester) async {
          final backend = await openTeamOnPhone(tester, team());

          final built = await buildsUnder<TeamAvatars>(
            () => tellChat(
              tester,
              backend,
              memberAt(20),
              (member) => asking(member, forwarded: null),
            ),
            which: (faces) => faces.dimRest,
          );

          expect(
            (built: built, shows: headShows(tester)),
            (
              built: 0,
              shows: (
                faces: '0 1 2 3 4 5 6 7',
                moving: '0 1 2 3 4 5 6 7',
                faded: '',
                dots: '',
                words: '18',
              ),
            ),
          );
        },
      );

      testWidgets('when the 21st stops on an error that reaches you, '
          'then its face comes first, with the dot of a stop.', (tester) async {
        final backend = await openTeamOnPhone(tester, team());

        await changeTeam(
          tester,
          backend,
          memberAt(20),
          (member) => stopped(member, forwarded: 'Its login ran out.'),
        );

        expect(headShows(tester), (
          faces: '20 0 1 2 3 4 5 6',
          moving: '0 1 2 3 4 5 6',
          faded: '',
          dots: '20 stop',
          words: '18',
        ));
      });
    },
  );

  testWidgets(
    'Given a team of 32 whose fourth, at work, waits at an Allow? its coordinator is to answer, '
    "when its coordinator's chat opens on the phone, "
    "then under its app bar the fourth's dot stands whole over the fifth's face, ringed by the ground (small-r8/p1 D).",
    (tester) async {
      // Two pixels a point, so that what is sampled of its ring is all ring.
      await openTeamOnPhone(
        tester,
        teamWithADot(
          largeTeamLead(atWork: true, members: Iterable.generate(32)),
        ),
        pixelsAPoint: 2,
      );

      final faces = find.descendant(
        of: find.byType(TeamButton),
        matching: find.byType(TeamAvatars),
      );
      final dot = await dotIn(
        tester,
        faces,
        ground: tester.widget<TeamAvatars>(faces).ring,
      );
      await captureWindow(tester, 'team/dot-in-header.phone');

      expect(dot, (overNext: true, whole: true, ringed: true));
    },
  );

  testWidgets(
    'Given the chat of a team of 32 open on the phone, its first 18 at work, and the 21st waiting on you at an Allow?, '
    'when the Allow? is answered, '
    'then its face goes, and the eighth at work comes back.',
    (tester) async {
      final backend = await openTeamOnPhone(tester, [
        for (final chat in largeTeam(of: 32, atWork: 18, leadAtWork: true))
          chat.id == memberAt(20)
              ? asking(chat, forwarded: 'The push needs your word.')
              : chat,
      ]);

      await changeTeam(tester, backend, memberAt(20), answered);

      expect(headShows(tester), (
        faces: '0 1 2 3 4 5 6 7',
        moving: '0 1 2 3 4 5 6 7',
        faded: '',
        dots: '',
        words: '18',
      ));
    },
  );

  testWidgets(
    'Given the chat of a team of 32 open on the phone, its first three at work, '
    'when the phone shows it, '
    'then the row under its app bar has those three moving, five at rest faded after them, then 3.',
    (tester) async {
      await openTeamOnPhone(
        tester,
        largeTeam(of: 32, atWork: 3, leadAtWork: true),
      );

      expect(headShows(tester), (
        faces: '0 1 2 3 4 5 6 7',
        moving: '0 1 2',
        faded: '3 4 5 6 7',
        dots: '',
        words: '3',
      ));
    },
  );

  testWidgets(
    'Given the chat of a team of 32 open on the phone, its first three at work, '
    'when the seventh starts, whose face goes past three others, '
    'then its face alone builds again in the row under the app bar, and 4 stands after them.',
    (tester) async {
      final backend = await openTeamOnPhone(
        tester,
        largeTeam(of: 32, atWork: 3, leadAtWork: true),
      );

      final built = await headBuilds(
        () => changeTeam(tester, backend, memberAt(6), started),
      );

      expect(
        (built: built, shows: headShows(tester)),
        (
          built: 'seed6',
          shows: (
            faces: '0 1 2 6 3 4 5 7',
            moving: '0 1 2 6',
            faded: '3 4 5 7',
            dots: '',
            words: '4',
          ),
        ),
      );
    },
  );

  group(
    'Given the chat of a team of 32 open on the phone, all of them at rest,',
    () {
      List<Chat> team() => largeTeam(of: 32, atWork: 0, leadAtWork: false);

      testWidgets(
        'when the phone shows it, '
        'then the row under its app bar has the first eight, still and faded, and no number.',
        (tester) async {
          await openTeamOnPhone(tester, team());

          expect(headShows(tester), (
            faces: '0 1 2 3 4 5 6 7',
            moving: '',
            faded: '0 1 2 3 4 5 6 7',
            dots: '',
            words: '',
          ));
        },
      );

      testWidgets('when a screen reader reads its team button, '
          'then it says 32 at rest, and nothing of work.', (tester) async {
        await openTeamOnPhone(tester, team());

        final says = teamSays(tester);

        expect(says, '32 at rest');
      });

      testWidgets(
        'when the first starts, under full motion, '
        "then 1 folds in after the faces, nothing of the second's face building as it does.",
        (tester) async {
          final backend = await openTeamOnPhone(tester, team());
          double wide() => tester.getSize(find.byType(TeamButton)).width;
          final before = wide();

          late double midway;
          final built = await buildsHolding<TeamAvatars>(
            find.descendant(
              of: find.byType(TeamButton),
              matching: find.byWidgetPredicate(
                (widget) => widget is Avatar && widget.seed == 'seed1',
              ),
            ),
            () async {
              await tellChat(tester, backend, memberAt(0), started);
              await tester.pump(midMotion);
              midway = wide();
              await tester.pump(motionLimit - midMotion);
            },
          );

          expect(
            (
              built: built,
              folds: before < midway && midway < wide(),
              number: headShows(tester).words,
            ),
            (built: 0, folds: true, number: '1'),
          );
        },
      );
    },
  );

  testWidgets(
    'Given the chat of a team of eight open on the phone, all of them at work, '
    'when the phone shows it, '
    'then the row under its app bar has the whole team, and no number.',
    (tester) async {
      await openTeamOnPhone(
        tester,
        largeTeam(of: 8, atWork: 8, leadAtWork: true),
      );

      expect(headShows(tester), (
        faces: '0 1 2 3 4 5 6 7',
        moving: '0 1 2 3 4 5 6 7',
        faded: '',
        dots: '',
        words: '',
      ));
    },
  );

  testWidgets(
    'Given the chat of a team of nine open on the phone, all of them at work, '
    'when the phone shows it, '
    'then the row under its app bar has the first eight, moving, then 9.',
    (tester) async {
      await openTeamOnPhone(
        tester,
        largeTeam(of: 9, atWork: 9, leadAtWork: true),
      );

      expect(headShows(tester), (
        faces: '0 1 2 3 4 5 6 7',
        moving: '0 1 2 3 4 5 6 7',
        faded: '',
        dots: '',
        words: '9',
      ));
    },
  );
}
