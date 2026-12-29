import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/shell/team.dart';
import 'package:ruddr_flutter/src/widgets/avatar.dart';

import '../support/app.dart';
import '../support/builds.dart';
import '../support/keys.dart' show tipSays;
import '../support/large_team.dart';
import '../support/motion.dart';
import '../support/phone.dart' show setWindowSize;
import '../support/semantics.dart';
import '../support/system.dart' show setReducedMotion;
import '../support/team_rows.dart';
import '../support/threads.dart' show restOn;

// small-r8/p1 D (A574; shell.md, *A long team shows eight faces in its chat's
// header, then how many are at work*): the owner's team of 32 filled the
// header with faces, 18 of them moving.

/// Opens the team's chat among [chats] in a window 1280 wide, and lets it all
/// come in.
Future<FakeBackend> openTeam(WidgetTester tester, List<Chat> chats) async {
  setWindowSize(tester, const Size(1280, 800));
  final backend = FakeBackend(chats: chats);
  await pumpApp(
    tester,
    backend: backend,
    frame: FakeFrame(),
    clock: drawingClock(largeTeamAt),
  );
  await showChat(tester, lead);
  return backend;
}

void main() {
  readsSemantics();

  group(
    'Given the chat of a team of 32 open, its first 18 at work and the rest at rest,',
    () {
      List<Chat> team() => largeTeam(of: 32, atWork: 18, leadAtWork: true);

      testWidgets(
        'when the window shows it, '
        'then its header has the first eight at work, all of them moving, then 18 (small-r8/p1 D).',
        (tester) async {
          await openTeam(tester, team());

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
        'when the pointer rests on its team button, '
        'then its tip and a screen reader say how many are at work and how many at rest.',
        (tester) async {
          await openTeam(tester, team());

          await restOn(tester, find.byType(TeamButton));

          expect(
            (
              tip: tipSays(
                find.byType(TeamButton),
                '18 at work, 14 at rest',
              ).evaluate().length,
              label: teamSays(tester),
            ),
            (tip: 1, label: '18 at work, 14 at rest'),
          );
        },
      );

      testWidgets('when its team button is clicked, '
          "then the team's strip opens with a row for each of the 32.", (
        tester,
      ) async {
        await openTeam(tester, team());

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
          final backend = await openTeam(tester, team());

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

      testWidgets(
        "when the third's turn ends, "
        "then its own face and the ninth's build in the header, and none of those that stay.",
        (tester) async {
          final backend = await openTeam(tester, team());

          final built = await headBuilds(
            () => changeTeam(tester, backend, memberAt(2), ended),
          );

          expect(built.split(' ').toSet(), {'seed2', 'seed8'});
        },
      );

      testWidgets(
        "when the third's turn ends, under full motion, "
        "then its face folds away as the fourth's goes up to its place, no face in the header building as they move.",
        (tester) async {
          final backend = await openTeam(tester, team());
          final [third, fourth] = [
            for (final index in [2, 3]) headFaceAt(tester, index).left,
          ];
          await tellChat(tester, backend, memberAt(2), ended);

          late double midway;
          final built = await headBuilds(() async {
            await tester.pump(midMotion);
            midway = headFaceAt(tester, 3).left;
            await tester.pump(motionLimit - midMotion);
          });

          expect(
            (
              midway: third < midway && midway < fourth,
              ends: headFaceAt(tester, 3).left,
              built: built,
            ),
            (midway: true, ends: third, built: ''),
          );
        },
      );

      testWidgets(
        "when the twelfth's turn ends, "
        'then its header keeps its eight faces, none of them built again, and says 17.',
        (tester) async {
          final backend = await openTeam(tester, team());

          final built = await buildsUnder<TeamAvatars>(
            () => tellChat(tester, backend, memberAt(11), ended),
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
                words: '17',
              ),
            ),
          );
        },
      );

      testWidgets(
        'when an Allow? of the 21st, at rest, reaches you, '
        'then its face comes first, with its dot, the first seven at work after it, and 18 still.',
        (tester) async {
          final backend = await openTeam(tester, team());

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
        'then no face in its header changes, and none builds again (shell.md, Needs you is what blocks).',
        (tester) async {
          final backend = await openTeam(tester, team());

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

      testWidgets(
        'when the fourth waits at an Allow? its coordinator is to answer, at work still, '
        'then its face keeps its place, with its dot.',
        (tester) async {
          final backend = await openTeam(tester, team());

          await changeTeam(
            tester,
            backend,
            memberAt(3),
            (member) => asking(member, forwarded: null),
          );

          expect(headShows(tester), (
            faces: '0 1 2 3 4 5 6 7',
            moving: '0 1 2 3 4 5 6 7',
            faded: '',
            dots: '3 need',
            words: '18',
          ));
        },
      );

      testWidgets('when the 21st stops on an error that reaches you, '
          'then its face comes first, with the dot of a stop.', (tester) async {
        final backend = await openTeam(tester, team());

        await changeTeam(
          tester,
          backend,
          memberAt(20),
          (member) => stopped(member, forwarded: 'Its login ran out.'),
        );
        await tester.pump();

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

  group(
    'Given the chat of a team of 32 open, its first 18 at work, and the 21st waiting on you at an Allow?,',
    () {
      List<Chat> team() => [
        for (final chat in largeTeam(of: 32, atWork: 18, leadAtWork: true))
          chat.id == memberAt(20)
              ? asking(chat, forwarded: 'The push needs your word.')
              : chat,
      ];

      testWidgets(
        'when the Allow? is answered, '
        'then its face goes from the header, and the eighth at work comes back.',
        (tester) async {
          final backend = await openTeam(tester, team());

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

      testWidgets('when the Allow? is answered, under full motion, '
          'then its face folds away with its dot on it, as it stood.', (
        tester,
      ) async {
        final backend = await openTeam(tester, team());

        await tellChat(tester, backend, memberAt(20), answered);
        await tester.pump(midMotion);

        final shown = headShows(tester);
        expect(
          (folding: shown.faces.startsWith('20 '), dots: shown.dots),
          (folding: true, dots: '20 need'),
        );
      });
    },
  );

  group('Given the chat of a team of 32 open, its first three at work,', () {
    List<Chat> team() => largeTeam(of: 32, atWork: 3, leadAtWork: true);

    testWidgets(
      'when the window shows it, '
      'then its header has those three moving, five at rest faded after them, then 3.',
      (tester) async {
        await openTeam(tester, team());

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
      'when the fourth starts, whose face keeps its place, '
      'then its face alone builds again in the header, and 4 stands after them.',
      (tester) async {
        final backend = await openTeam(tester, team());

        final built = await headBuilds(
          () => tellChat(tester, backend, memberAt(3), started),
        );

        expect(
          (built: built, shows: headShows(tester)),
          (
            built: 'seed3',
            shows: (
              faces: '0 1 2 3 4 5 6 7',
              moving: '0 1 2 3',
              faded: '4 5 6 7',
              dots: '',
              words: '4',
            ),
          ),
        );
      },
    );

    testWidgets(
      'when the seventh starts, whose face goes past three others, '
      'then its face alone builds again in the header, and 4 stands after them.',
      (tester) async {
        final backend = await openTeam(tester, team());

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

    testWidgets(
      'when the seventh starts, under full motion, '
      'then its face glides to its place after the three at work within the motion limit.',
      (tester) async {
        final backend = await openTeam(tester, team());
        final from = headFaceAt(tester, 6).left;
        final to = headFaceAt(tester, 3).left;

        await tellChat(tester, backend, memberAt(6), started);
        await tester.pump(midMotion);
        final midway = headFaceAt(tester, 6).left;
        await tester.pump(motionLimit - midMotion);

        expect(midway, inExclusiveRange(to, from));
        expect(headFaceAt(tester, 6).left, to);
      },
    );

    testWidgets(
      'when the seventh starts, and the eighth as the seventh glides, under full motion, '
      'then the seventh glides on from where it was drawn to the same place.',
      (tester) async {
        final backend = await openTeam(tester, team());
        final to = headFaceAt(tester, 3).left;
        await tellChat(tester, backend, memberAt(6), started);
        await tester.pump(midMotion);
        final midway = headFaceAt(tester, 6).left;

        await tellChat(tester, backend, memberAt(7), started);
        final after = headFaceAt(tester, 6).left;
        await tester.pump(motionLimit);

        expect(after, moreOrLessEquals(midway));
        expect((headFaceAt(tester, 6).left, midway > to), (to, true));
      },
    );

    testWidgets(
      'when the seventh starts, under reduced motion, '
      'then its face stands in its place after the three at work on the next frame.',
      (tester) async {
        setReducedMotion(tester);
        final backend = await openTeam(tester, team());
        final to = headFaceAt(tester, 3).left;

        await tellChat(tester, backend, memberAt(6), started);

        expect(
          (at: headFaceAt(tester, 6).left, moves: tester.hasRunningAnimations),
          (at: to, moves: false),
        );
      },
    );
  });

  testWidgets(
    'Given the chat of a team of 32 open, its first three at work, the second waiting at an Allow? its coordinator is to answer, '
    'when the seventh starts, whose face goes past three others, '
    "then the second's dot isn't built again.",
    (tester) async {
      final backend = await openTeam(tester, [
        for (final chat in largeTeam(of: 32, atWork: 3, leadAtWork: true))
          chat.id == memberAt(1) ? asking(chat, forwarded: null) : chat,
      ]);

      final built = await buildsOf<AvatarDot>(
        () => changeTeam(tester, backend, memberAt(6), started),
      );

      expect(
        (built: built, shows: headShows(tester)),
        (
          built: 0,
          shows: (
            faces: '0 1 2 6 3 4 5 7',
            moving: '0 1 2 6',
            faded: '3 4 5 7',
            dots: '1 need',
            words: '4',
          ),
        ),
      );
    },
  );

  group('Given the chat of a team of 32 open, all of them at rest,', () {
    List<Chat> team() => largeTeam(of: 32, atWork: 0, leadAtWork: false);

    testWidgets(
      'when the window shows it, '
      'then its header has the first eight, still and faded, and no number.',
      (tester) async {
        await openTeam(tester, team());

        expect(headShows(tester), (
          faces: '0 1 2 3 4 5 6 7',
          moving: '',
          faded: '0 1 2 3 4 5 6 7',
          dots: '',
          words: '',
        ));
      },
    );

    testWidgets('when the pointer rests on its team button, '
        'then its tip says 32 at rest, and nothing of work.', (tester) async {
      await openTeam(tester, team());

      await restOn(tester, find.byType(TeamButton));

      expect(tipSays(find.byType(TeamButton), '32 at rest'), findsOneWidget);
    });

    testWidgets('when the first starts, under full motion, '
        'then 1 folds in after the faces within the motion limit.', (
      tester,
    ) async {
      final backend = await openTeam(tester, team());
      double wide() => tester.getSize(find.byType(TeamButton)).width;
      final before = wide();

      await tellChat(tester, backend, memberAt(0), started);
      await tester.pump(midMotion);
      final midway = wide();
      await tester.pump(motionLimit - midMotion);
      final after = wide();
      await tester.pump(motionLimit);

      expect(midway, inExclusiveRange(before, after));
      expect((after, headShows(tester).words), (wide(), '1'));
    });
  });

  testWidgets(
    'Given the chat of a team of 32 open, one of them at work, and full motion, '
    'when its turn ends, '
    'then 1 folds away from after the faces within the motion limit.',
    (tester) async {
      final backend = await openTeam(
        tester,
        largeTeam(of: 32, atWork: 1, leadAtWork: false),
      );
      double wide() => tester.getSize(find.byType(TeamButton)).width;
      final before = wide();

      await tellChat(tester, backend, memberAt(0), ended);
      await tester.pump(midMotion);
      final midway = wide();
      await tester.pump(motionLimit - midMotion);
      await tester.pump();

      expect(midway, inExclusiveRange(wide(), before));
      expect(headShows(tester).words, '');
    },
  );

  testWidgets(
    'Given the chat of a team of eight open, its first three at work, '
    'when the pointer rests on its team button, '
    'then it shows the whole team in its order with no number, and its tip says Team.',
    (tester) async {
      await openTeam(tester, largeTeam(of: 8, atWork: 3, leadAtWork: true));

      await restOn(tester, find.byType(TeamButton));

      expect(
        (
          shows: headShows(tester),
          tip: tipSays(find.byType(TeamButton), 'Team').evaluate().length,
        ),
        (
          shows: (
            faces: '0 1 2 3 4 5 6 7',
            moving: '0 1 2',
            faded: '3 4 5 6 7',
            dots: '',
            words: '',
          ),
          tip: 1,
        ),
      );
    },
  );

  testWidgets(
    'Given the chat of a team of nine open, all of them at work, '
    'when the ninth is deleted, '
    'then the eight left stand whole with no number, and its tip is Team again.',
    (tester) async {
      final backend = await openTeam(
        tester,
        largeTeam(of: 9, atWork: 9, leadAtWork: true),
      );

      backend.chats = largeTeam(of: 8, atWork: 8, leadAtWork: true);
      await deliver(tester);
      await tester.pump(motionLimit);
      await tester.pump();

      expect(
        (shows: headShows(tester), label: teamSays(tester)),
        (
          shows: (
            faces: '0 1 2 3 4 5 6 7',
            moving: '0 1 2 3 4 5 6 7',
            faded: '',
            dots: '',
            words: '',
          ),
          label: 'Team',
        ),
      );
    },
  );

  testWidgets(
    'Given the chat of a team of nine open, all of them at work, '
    'when the pointer rests on its team button, '
    'then its header has the first eight, moving, then 9, and its tip says 9 at work, and nothing of rest.',
    (tester) async {
      await openTeam(tester, largeTeam(of: 9, atWork: 9, leadAtWork: true));

      await restOn(tester, find.byType(TeamButton));

      expect(
        (
          shows: headShows(tester),
          tip: tipSays(find.byType(TeamButton), '9 at work').evaluate().length,
        ),
        (
          shows: (
            faces: '0 1 2 3 4 5 6 7',
            moving: '0 1 2 3 4 5 6 7',
            faded: '',
            dots: '',
            words: '9',
          ),
          tip: 1,
        ),
      );
    },
  );
}
