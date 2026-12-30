import 'dart:async';

import 'package:flutter/widgets.dart' show EditableText;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/backend.dart' show KeptList;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart' show Chat;
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/model/project.dart';
import 'package:ruddr_flutter/src/model/project_kept.dart' show ProjectKept;
import 'package:ruddr_flutter/src/shell/project_decisions.dart'
    show ProjectDecisions;
import 'package:ruddr_flutter/src/shell/project_view.dart'
    show NoteCard, ProjectNotes;
import 'package:ruddr_flutter/src/shell/rail_state.dart' show ProjectPage;
import 'package:ruddr_flutter/src/theme/motion.dart';

import 'package:ruddr_flutter/src/widgets/glide_column.dart' show GlideColumn;
import '../support/app.dart' show deliver, notesPlus;
import '../support/decisions_view.dart' show clickInView, inView, typeInFind;
import '../support/empty_views.dart';
import '../support/fixtures.dart' show MadeUp;
import '../support/motion.dart';
import '../support/pages.dart' show pagesList, pagesListed;
import '../support/phone.dart' show narrowPhone, setWindowSize;
import '../support/project_terminals.dart';
import '../support/pull_requests.dart' show startOnHarbor;
import '../support/wait_faces.dart';
import 'note_undo_test.dart' show deleteNote;
import 'notes_find_test.dart' as notes show typeInFind;
import 'notes_test.dart' show noteCard, reportedWhile, titleField;
import 'pages_find_test.dart' as pages show typeInFind;

// A project's Decisions, Pages, Notes and Terminals with nothing in them
// (A474; github.md, *A view that holds nothing says so with its face at
// rest*, the owner: "Should we show an avatar on the center with the message
// instead? The screen seems too empty."): Ruddr's face at rest in the view's
// middle, over the view's own words, until the first thing comes, and again
// once the last goes; never before the view knows, nor over a reading that
// failed (loading.md).

/// harbor's Decisions.
Finder get decisionsView => find.byType(ProjectDecisions);

/// harbor's Notes.
Finder get notesView => find.byType(ProjectNotes);

/// harbor on a server that doesn't answer in 20 s as it's asked for its
/// decisions, its pages or its notes.
class SilentServer extends FakeBackend {
  SilentServer()
    : super(
        chats: MadeUp.chats,
        projects: [MadeUp.atlas, MadeUp.harborOnGitHub, MadeUp.tide],
      );

  static final _late = TimeoutException('', const Duration(seconds: 20));

  @override
  Stream<List<Decision>> watchDecisions() => Stream.error(_late);

  @override
  Stream<ProjectKept> watchProjectKept(ProjectId project) =>
      Stream.error(_late);

  @override
  Future<List<Note>> notes(ProjectId project) => Future.error(_late);
}

/// The made-up projects' server, its list of the chats on its way until
/// [chatsCome].
class ChatsLate extends FakeBackend {
  ChatsLate()
    : super(
        chats: MadeUp.chats,
        projects: [MadeUp.atlas, MadeUp.harborOnGitHub, MadeUp.tide],
      );

  /// Made as the app first asks, so that it's told in the test's own time.
  late final chatsCome = Completer<void>();

  @override
  Stream<List<Chat>> watchChats() => Stream.fromFuture(
    chatsCome.future,
  ).asyncExpand((_) => super.watchChats());
}

/// Lets what the server just told reach the view, and what it moves end.
Future<void> told(WidgetTester tester) async {
  await deliver(tester);
  await waitOutMotion(tester);
}

void main() {
  group('Given harbor with no decision,', () {
    late FakeBackend backend;

    setUp(() => backend = HarborViews.backend());

    testWidgets('when its Decisions shows, '
        "then Ruddr's face rests over Nothing waits on you.", (tester) async {
      await startOnHarbor(tester, backend, page: ProjectPage.decisions);

      expect(faceRead(tester, decisionsView), ['Nothing waits on you']);
      expect(faceWorks(tester, decisionsView), isFalse);
    });

    testWidgets(
      'when its Decisions shows as the phone kept it, its server having yet to tell it, and a second passes, '
      'then the face works over Reading the decisions.',
      (tester) async {
        backend.asKept.value = {KeptList.decisions};
        await startPhoneOnHarbor(tester, backend, page: ProjectPage.decisions);

        await tester.pump(const Duration(seconds: 1));

        expect(faceRead(tester, decisionsView), ['Reading the decisions…']);
      },
    );

    testWidgets('when you click Open in its Decisions, '
        "then Ruddr's face rests over Nothing waits on you.", (tester) async {
      await startOnHarbor(tester, backend, page: ProjectPage.decisions);

      await clickInView(tester, 'Open');

      expect(faceRead(tester, decisionsView), ['Nothing waits on you']);
    });

    testWidgets('when you click Settled in its Decisions, '
        "then Ruddr's face rests over Nothing settled yet.", (tester) async {
      await startOnHarbor(tester, backend, page: ProjectPage.decisions);

      await clickInView(tester, 'Settled');

      expect(faceRead(tester, decisionsView), ['Nothing settled yet']);
    });

    testWidgets(
      'when you click Built in its Decisions, '
      "then Ruddr's face rests over Nothing built yet, and what moves one there under it.",
      (tester) async {
        await startOnHarbor(tester, backend, page: ProjectPage.decisions);

        await clickInView(tester, 'Built');

        expect(faceRead(tester, decisionsView), [
          'Nothing built yet',
          'A settled decision moves here once one of its commits is on main',
        ]);
      },
    );

    testWidgets('when you type berths in its Find, '
        "then the view says No results for “berths”., with no face.", (
      tester,
    ) async {
      await startOnHarbor(tester, backend, page: ProjectPage.decisions);

      await typeInFind(tester, 'berths');

      expect(inView(find.text('No results for “berths”')), findsOneWidget);
      expect(ruddrFaceIn(decisionsView), findsNothing);
    });

    testWidgets('when Docs pass then asks P1, '
        'then P1 lists in its Decisions, with no face.', (tester) async {
      await startOnHarbor(tester, backend, page: ProjectPage.decisions);

      backend.decisions = [HarborViews.berths];
      await told(tester);

      expect(
        inView(find.text('Does the guide list the berths?')),
        findsOneWidget,
      );
      expect(ruddrFaceIn(decisionsView), findsNothing);
    });

    testWidgets(
      'when Docs pass then asks P1 and half the rise passes, '
      'then the face has risen from where it rested, fading, as P1 rises in under it, part shown.',
      (tester) async {
        await startOnHarbor(tester, backend, page: ProjectPage.decisions);
        final p1 = inView(find.text('Does the guide list the berths?'));
        final rested = tester.getCenter(ruddrFaceIn(decisionsView)).dy;

        backend.decisions = [HarborViews.berths];
        await deliver(tester);
        await tester.pump(Motion.full.long ~/ 2);
        final face = (
          at: tester.getCenter(ruddrFaceIn(decisionsView)).dy,
          shows: opacityOf(tester, ruddrFaceIn(decisionsView)),
        );
        final row = (
          at: tester.getTopLeft(p1).dy,
          shows: opacityOf(tester, p1),
        );
        await tester.pump(Motion.full.long);

        expect(face.at, lessThan(rested));
        expect(face.shows, inExclusiveRange(0, 1));
        expect(row.at, greaterThan(tester.getTopLeft(p1).dy));
        expect(row.shows, inExclusiveRange(0, 1));
      },
    );
  });

  testWidgets(
    'Given harbor with no decision, on a phone 360 wide, '
    'when Built is tapped in its Decisions, '
    "then the line under Nothing built yet stands clear of the screen's edges.",
    (tester) async {
      await startPhoneOnHarbor(
        tester,
        HarborViews.backend(),
        page: ProjectPage.decisions,
      );
      setWindowSize(tester, narrowPhone);
      await waitOutMotion(tester);

      await clickInView(tester, 'Built');

      final line = tester.getRect(
        find.text(
          'A settled decision moves here once one of its commits is on main',
        ),
      );
      expect(line.left, greaterThan(0));
      expect(line.right, lessThan(narrowPhone.width));
    },
  );

  group("Given harbor with Docs pass's P1 alone, waiting on you,", () {
    late FakeBackend backend;

    setUp(() => backend = HarborViews.backend(decisions: [HarborViews.berths]));

    testWidgets('when you click Settled in its Decisions, '
        "then Ruddr's face rests over Nothing settled yet.", (tester) async {
      await startOnHarbor(tester, backend, page: ProjectPage.decisions);

      await clickInView(tester, 'Settled');

      expect(faceRead(tester, decisionsView), ['Nothing settled yet']);
    });

    testWidgets('when you click Open in its Decisions and P1 is then settled, '
        "then Ruddr's face rests over Nothing waits on you in P1's place.", (
      tester,
    ) async {
      await startOnHarbor(tester, backend, page: ProjectPage.decisions);
      await clickInView(tester, 'Open');

      backend.decisions = [HarborViews.berthsSettled];
      await told(tester);

      expect(faceRead(tester, decisionsView), ['Nothing waits on you']);
      expect(
        inView(find.text('Does the guide list the berths?')),
        findsNothing,
      );
    });

    testWidgets(
      'when you click Open in its Decisions and P1 is then settled, '
      "then the face fades in as P1 fades out, both partly midway, P1 gone by motion.md's limit.",
      (tester) async {
        await startOnHarbor(tester, backend, page: ProjectPage.decisions);
        await clickInView(tester, 'Open');
        final p1 = inView(find.text('Does the guide list the berths?'));

        backend.decisions = [HarborViews.berthsSettled];
        await deliver(tester);
        await tester.pump(midMotion);
        final midway = (
          face: opacityOf(tester, ruddrFaceIn(decisionsView)),
          p1: opacityOf(tester, p1),
        );
        await tester.pump(motionLimit - midMotion);
        await tester.pump();

        expect(midway.face, inExclusiveRange(0, 1));
        expect(midway.p1, inExclusiveRange(0, 1));
        expect(opacityOf(tester, ruddrFaceIn(decisionsView)), 1);
        expect(p1, findsNothing);
      },
    );
  });

  testWidgets("Given harbor with Docs pass's P1 alone, settled, "
      'when its Decisions shows, '
      'then its topic lists folded under Settled, with no face.', (
    tester,
  ) async {
    await startOnHarbor(
      tester,
      HarborViews.backend(decisions: [HarborViews.berthsSettled]),
      page: ProjectPage.decisions,
    );

    expect(inView(find.text('SETTLED')), findsOneWidget);
    expect(ruddrFaceIn(decisionsView), findsNothing);
  });

  testWidgets(
    "Given a server that doesn't answer in 20 s for the decisions, "
    "when harbor's Decisions shows and the frames that follow are watched for a second, "
    'then a face stands on the last, and none says that nothing waits on you.',
    (tester) async {
      await startOnHarbor(tester, SilentServer(), page: ProjectPage.decisions);

      final said = await eachFrame(
        tester,
        const Duration(seconds: 1),
        () => faceRead(tester, decisionsView),
      );

      expect(said.last, isNotEmpty);
      expect(said, everyElement(isNot(contains('Nothing waits on you'))));
    },
  );

  group('Given harbor with no page and no artifact,', () {
    late FakeBackend backend;

    setUp(() => backend = HarborViews.backend());

    testWidgets('when its Pages shows, '
        "then Ruddr's face rests over No pages yet.", (tester) async {
      await startOnHarbor(tester, backend, page: ProjectPage.pages);

      expect(faceRead(tester, pagesList), ['No pages yet']);
      expect(faceWorks(tester, pagesList), isFalse);
    });

    testWidgets('when you type outline in its Find, '
        "then Ruddr's face still rests over No pages yet.", (tester) async {
      await startOnHarbor(tester, backend, page: ProjectPage.pages);

      await pages.typeInFind(tester, 'outline');

      expect(faceRead(tester, pagesList), ['No pages yet']);
    });

    testWidgets('when Docs pass then opens The outline, '
        'then The outline lists in its Pages, with no face.', (tester) async {
      await startOnHarbor(tester, backend, page: ProjectPage.pages);

      backend.agentPages = [HarborViews.outline];
      await told(tester);

      expect(pagesListed(tester), contains(startsWith('The outline · v1')));
      expect(ruddrFaceIn(pagesList), findsNothing);
    });

    testWidgets(
      'when Docs pass then opens The outline, '
      "then the face fades out as the list fades in, both partly midway, the face gone by motion.md's limit.",
      (tester) async {
        await startOnHarbor(tester, backend, page: ProjectPage.pages);
        final list = find.descendant(
          of: pagesList,
          matching: find.byType(GlideColumn),
        );

        backend.agentPages = [HarborViews.outline];
        await deliver(tester);
        await tester.pump(midMotion);
        final midway = (
          face: opacityOf(tester, ruddrFaceIn(pagesList)),
          list: opacityOf(tester, list),
        );
        await tester.pump(motionLimit - midMotion);
        await tester.pump();

        expect(midway.face, inExclusiveRange(0, 1));
        expect(midway.list, inExclusiveRange(0, 1));
        expect(opacityOf(tester, list), 1);
        expect(ruddrFaceIn(pagesList), findsNothing);
      },
    );
  });

  group("Given harbor with Docs pass's page The outline alone,", () {
    late FakeBackend backend;

    setUp(() => backend = HarborViews.backend(pages: [HarborViews.outline]));

    testWidgets('when its Pages shows and Docs pass then drops The outline, '
        "then Ruddr's face rests over No pages yet in its place.", (
      tester,
    ) async {
      await startOnHarbor(tester, backend, page: ProjectPage.pages);

      backend.agentPages = [
        HarborViews.outline.copyWith(
          droppedAt: () => DateTime(2026, 11, 6, 14, 20),
        ),
      ];
      await told(tester);

      expect(pagesListed(tester), ['No pages yet']);
    });

    testWidgets('when you type tides in its Find, '
        'then the view shows no row and no face.', (tester) async {
      await startOnHarbor(tester, backend, page: ProjectPage.pages);

      await pages.typeInFind(tester, 'tides');

      expect(pagesListed(tester), isEmpty);
    });
  });

  testWidgets("Given harbor with Docs pass's artifact Tide tables and no page, "
      'when its Pages shows, '
      'then Tide tables lists, with no face.', (tester) async {
    await startOnHarbor(
      tester,
      HarborViews.backend(artifacts: [HarborViews.tides]),
      page: ProjectPage.pages,
    );

    expect(pagesListed(tester), contains(startsWith('Tide tables')));
    expect(ruddrFaceIn(pagesList), findsNothing);
  });

  testWidgets(
    "Given a server that doesn't answer in 20 s for harbor's pages, "
    'when its Pages shows, '
    "then its face says it couldn't read them and why, and not that there are none.",
    (tester) async {
      await startOnHarbor(tester, SilentServer(), page: ProjectPage.pages);

      expect(faceRead(tester, pagesList), [
        "Couldn't read the pages",
        "The server didn't answer in 20 s",
      ]);
    },
  );

  group('Given harbor with no note,', () {
    late FakeBackend backend;

    setUp(() => backend = HarborViews.backend());

    testWidgets('when its Notes shows, '
        "then Ruddr's face rests over No notes yet.", (tester) async {
      await startOnHarbor(tester, backend, page: ProjectPage.notes);

      expect(faceRead(tester, notesView), ['No notes yet']);
      expect(faceWorks(tester, notesView), isFalse);
    });

    testWidgets(
      "when you click its Notes' +, "
      'then an empty note opens in place of the face, its title taking the focus.',
      (tester) async {
        await startOnHarbor(tester, backend, page: ProjectPage.notes);

        await tester.tap(notesPlus);
        await waitOutMotion(tester);

        expect(ruddrFaceIn(notesView), findsNothing);
        expect(
          tester
              .widget<EditableText>(titleField(find.byType(NoteCard)))
              .focusNode
              .hasFocus,
          isTrue,
        );
      },
    );

    testWidgets("when you click its Notes' + and then away from the new note, "
        "then it goes, and Ruddr's face rests over No notes yet again.", (
      tester,
    ) async {
      await startOnHarbor(tester, backend, page: ProjectPage.notes);

      await tester.tap(notesPlus);
      await waitOutMotion(tester);
      await tester.tap(find.text('Recently updated'));
      await waitOutMotion(tester);

      expect(find.byType(NoteCard), findsNothing);
      expect(faceRead(tester, notesView), ['No notes yet']);
    });
  });

  group('Given harbor with your note Ask the pilots alone,', () {
    late FakeBackend backend;

    setUp(() => backend = HarborViews.backend(notes: [HarborViews.pilots]));

    testWidgets('when its Notes shows and you delete Ask the pilots, '
        "then Ruddr's face rests over No notes yet in its place.", (
      tester,
    ) async {
      await startOnHarbor(tester, backend, page: ProjectPage.notes);

      await deleteNote(tester, noteCard('Ask the pilots'));

      expect(find.byType(NoteCard), findsNothing);
      expect(faceRead(tester, notesView), ['No notes yet']);
    });

    testWidgets('when you type tides in its Find, '
        'then the view shows no note and no face.', (tester) async {
      await startOnHarbor(tester, backend, page: ProjectPage.notes);

      await notes.typeInFind(tester, 'tides');

      expect(find.byType(NoteCard), findsNothing);
      expect(ruddrFaceIn(notesView), findsNothing);
    });
  });

  testWidgets(
    "Given a server that doesn't answer in 20 s for harbor's notes, "
    'when its Notes shows, '
    "then its face says it couldn't read them and why, and not that there are none.",
    (tester) async {
      final reported = await reportedWhile(
        () => startOnHarbor(tester, SilentServer(), page: ProjectPage.notes),
      );

      expect(reported, [isA<TimeoutException>()]);
      expect(faceRead(tester, notesView), [
        "Couldn't read your notes",
        "The server didn't answer in 20 s",
      ]);
    },
  );

  group('Given harbor with no terminal,', () {
    late FakeBackend backend;

    setUp(() => backend = HarborViews.backend());

    testWidgets('when you then start bash in Docs pass, '
        'then its Terminals lists bash under Docs pass, with no face.', (
      tester,
    ) async {
      await startOnHarbor(tester, backend, page: ProjectPage.terminals);

      backend.addChatTerminal(HarborViews.bash);
      await told(tester);

      expect(treeRead(tester), [
        'Docs pass',
        'bash | running | Quiet since Nov 6 | since Nov 6',
      ]);
      expect(terminalsFace, findsNothing);
    });

    testWidgets(
      'when its Terminals shows on the phone, '
      "then Ruddr's face rests over No terminals, and where one starts there, with no key.",
      (tester) async {
        await startPhoneOnHarbor(tester, backend, page: ProjectPage.terminals);

        expect(faceRead(tester, terminalsTree), [
          'No terminals',
          "New terminal in a chat's ⋮ starts one",
        ]);
      },
    );
  });

  testWidgets('Given harbor with bash in Docs pass alone, '
      'when its Terminals shows and bash is then ended, '
      "then Ruddr's face rests over No terminals in its place.", (
    tester,
  ) async {
    final backend = HarborViews.backend(terminals: [HarborViews.bash]);
    await startOnHarbor(tester, backend, page: ProjectPage.terminals);

    await backend.endChatTerminal(HarborViews.bash.address);
    await told(tester);

    expect(treeRead(tester), isEmpty);
    expect(faceRead(tester, terminalsTree).first, 'No terminals');
  });

  group(
    "Given harbor with bash in Docs pass, listed before the server's list of the chats comes,",
    () {
      late ChatsLate backend;

      setUp(() => backend = ChatsLate()..addChatTerminal(HarborViews.bash));

      testWidgets(
        'when its Terminals shows and the frames that follow are watched for a second, '
        "then none says No terminals, the view not knowing bash's chat yet.",
        (tester) async {
          await startOnHarbor(tester, backend, page: ProjectPage.terminals);

          final said = await eachFrame(
            tester,
            const Duration(seconds: 1),
            () => faceRead(tester, terminalsTree),
          );

          expect(said, everyElement(isNot(contains('No terminals'))));
          expect(said.last, ['Reading the terminals…']);
        },
      );

      testWidgets('when its Terminals shows and the chats then come, '
          'then it lists bash under Docs pass.', (tester) async {
        await startOnHarbor(tester, backend, page: ProjectPage.terminals);

        backend.chatsCome.complete();
        await told(tester);

        expect(treeRead(tester).first, 'Docs pass');
      });
    },
  );
}
