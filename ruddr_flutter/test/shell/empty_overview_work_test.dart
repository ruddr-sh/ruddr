import 'dart:async';

import 'package:flutter/widgets.dart' show EditableText;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/backend.dart' show KeptList;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/review.dart';
import 'package:ruddr_flutter/src/model/work.dart';
import 'package:ruddr_flutter/src/shell/project_view.dart' show ProjectOverview;
import 'package:ruddr_flutter/src/shell/project_work.dart'
    show ProjectWork, WorkFind;
import 'package:ruddr_flutter/src/shell/rail_state.dart' show ProjectPage;

import '../support/app.dart' show deliver;
import '../support/empty_views.dart';
import '../support/fixtures.dart' show MadeUp, Projects;
import '../support/motion.dart' show eachFrame;
import '../support/project_terminals.dart' show waitOutMotion;
import '../support/pull_requests.dart' show startOnHarbor;
import '../support/wait_faces.dart';
import '../support/work_fixtures.dart' show CodeWork, startOnKestrel;
import 'code_door_test.dart' show openCodeDoor;
import 'project_code_test.dart' show codeWork;

// A project's Overview with no chat, and its Code's Work with no changes
// (L550; github.md, *A view that holds nothing says so with its face at
// rest*): Ruddr's face at rest in the view's middle, over the view's own
// words and where what it holds comes from, until the first comes; never
// before the view knows. Beside A474's (empty_views_test).

/// harbor's Overview.
Finder get overview => find.byType(ProjectOverview);

/// The made-up projects' chats but harbor's.
List<Chat> get notHarbors => [
  for (final chat in MadeUp.chats)
    if (chat.projectId != MadeUp.harbor.id) chat,
];

/// The made-up projects' server, with no chat of harbor's, its list of the
/// chats on its way until [chatsCome].
class ChatsLate extends FakeBackend {
  ChatsLate()
    : super(
        chats: notHarbors,
        projects: [MadeUp.atlas, MadeUp.harborOnGitHub, MadeUp.tide],
      );

  /// Made as the app first asks, so that it's told in the test's own time.
  late final chatsCome = Completer<void>();

  @override
  Stream<List<Chat>> watchChats() => Stream.fromFuture(
    chatsCome.future,
  ).asyncExpand((_) => super.watchChats());
}

/// Docs pass's change to harbor, to review.
final docsChange = WorkRow(
  key: 'chat:${MadeUp.docsPass.id.value}',
  kind: WorkKind.chat,
  chat: MadeUp.docsPass.id,
  faces: [MadeUp.docsPass.id],
  folders: const [
    WorkFolder(name: 'harbor', branch: 'main', uncommitted: true),
  ],
  files: 1,
  added: 4,
  at: DateTime(2026, 11, 6, 14, 30),
  group: ReviewGroup.toReview,
);

/// Lets what the server just told reach the view, and what it moves end.
Future<void> told(WidgetTester tester) async {
  await deliver(tester);
  await waitOutMotion(tester);
}

void main() {
  group('Given harbor with no chat,', () {
    late FakeBackend backend;

    setUp(() => backend = HarborViews.backend(chats: notHarbors));

    testWidgets(
      'when its Overview shows, '
      "then Ruddr's face rests over No chats yet, and where one starts under it.",
      (tester) async {
        await startOnHarbor(tester, backend, page: ProjectPage.overview);

        expect(faceRead(tester, overview), [
          'No chats yet',
          'The + in Chats starts one',
        ]);
        expect(faceWorks(tester, overview), isFalse);
      },
    );

    testWidgets('when its Overview shows and a chat then starts in harbor, '
        'then the Overview lists it, with no face.', (tester) async {
      await startOnHarbor(tester, backend, page: ProjectPage.overview);

      await backend.launch(
        kind: AgentKind.claude,
        folder: MadeUp.harbor.folder,
        task: 'Map the berths.',
        seed: 'berths',
      );
      await told(tester);

      expect(
        find.descendant(
          of: overview,
          matching: find.textContaining('New chat', findRichText: true),
        ),
        findsOneWidget,
      );
      expect(ruddrFaceIn(overview), findsNothing);
    });

    testWidgets(
      'when its Overview shows on the phone, '
      "then Ruddr's face rests over No chats yet, and where one starts, as on the desktop.",
      (tester) async {
        await startPhoneOnHarbor(tester, backend, page: ProjectPage.overview);

        expect(faceRead(tester, overview), [
          'No chats yet',
          'The + in Chats starts one',
        ]);
      },
    );
  });

  testWidgets(
    "Given harbor with no chat, the server's list of the chats on its way, "
    'when its Overview shows and the frames that follow are watched for a second, '
    'then none says No chats yet, the view not knowing them yet.',
    (tester) async {
      final backend = ChatsLate();
      await startOnHarbor(tester, backend, page: ProjectPage.overview);

      final said = await eachFrame(
        tester,
        const Duration(seconds: 1),
        () => faceRead(tester, overview),
      );

      expect(said, everyElement(isNot(contains('No chats yet'))));
    },
  );

  testWidgets(
    'Given a phone that kept harbor with no chat, which its server has yet to tell, '
    'when its Overview shows and a second passes, '
    'then the face works over Reading your chats.',
    (tester) async {
      final backend = HarborViews.backend(chats: notHarbors)
        ..asKept.value = {KeptList.chats};
      await startPhoneOnHarbor(tester, backend, page: ProjectPage.overview);

      await tester.pump(const Duration(seconds: 1));

      expect(faceRead(tester, overview), ['Reading your chats…']);
    },
  );

  testWidgets("Given harbor, the server's list of the chats on its way, "
      'when its Overview shows and 600 ms pass, '
      "then Ruddr's face says it's reading your chats.", (tester) async {
    final backend = ChatsLate();
    await startOnHarbor(tester, backend, page: ProjectPage.overview);

    await tester.pump(const Duration(milliseconds: 600));

    expect(faceRead(tester, overview), ['Reading your chats…']);
  });

  group('Given harbor with no changes in its Work,', () {
    late FakeBackend backend;

    setUp(() => backend = HarborViews.backend());

    testWidgets(
      'when its Code shows, '
      "then Ruddr's face rests over No changes yet, and where they come from, its Find standing over it.",
      (tester) async {
        await startOnHarbor(tester, backend, page: ProjectPage.code);

        expect(faceRead(tester, codeWork), [
          'No changes yet',
          "A chat's changes show here as its agent makes them",
        ]);
        expect(
          find.descendant(of: codeWork, matching: find.byType(WorkFind)),
          findsOneWidget,
        );
      },
    );

    testWidgets("when its Code shows and Docs pass's first change then comes, "
        'then Work lists it, with no face.', (tester) async {
      await startOnHarbor(tester, backend, page: ProjectPage.code);

      backend.tellWork(MadeUp.harbor.id, [docsChange]);
      await told(tester);

      expect(
        find.descendant(
          of: codeWork,
          matching: find.textContaining('harbor · not committed'),
        ),
        findsOneWidget,
      );
      expect(ruddrFaceIn(codeWork), findsNothing);
    });

    testWidgets(
      'when its Code shows on the phone, '
      "then Ruddr's face rests over No changes yet, and where they come from, as on the desktop, its Find over it.",
      (tester) async {
        await startPhoneOnHarbor(tester, backend, page: ProjectPage.code);

        expect(faceRead(tester, codeWork), [
          'No changes yet',
          "A chat's changes show here as its agent makes them",
        ]);
        expect(
          find.descendant(of: codeWork, matching: find.byType(WorkFind)),
          findsOneWidget,
        );
      },
    );
  });

  testWidgets("Given harbor with Docs pass's change alone in its Work, "
      'when its Code shows and tide is typed in its Find, '
      'then Find finds none, and no face says No changes yet.', (tester) async {
    final backend = HarborViews.backend()
      ..tellWork(MadeUp.harbor.id, [docsChange]);
    await startOnHarbor(tester, backend, page: ProjectPage.code);

    await tester.enterText(
      find.descendant(of: codeWork, matching: find.byType(EditableText)),
      'tide',
    );
    await told(tester);

    expect(
      find.descendant(
        of: codeWork,
        matching: find.textContaining('harbor · not committed'),
      ),
      findsNothing,
    );
    expect(ruddrFaceIn(codeWork), findsNothing);
  });

  testWidgets(
    "Given harbor with no changes in its Work, the server's reading of it on its way, "
    'when its Code shows and the frames that follow are watched for a second, '
    'then none says No changes yet, Work not knowing yet.',
    (tester) async {
      final backend = HarborViews.backend()
        ..workHeld = Completer<void>().future;
      await startOnHarbor(tester, backend, page: ProjectPage.code);

      final said = await eachFrame(
        tester,
        const Duration(seconds: 1),
        () => faceRead(tester, codeWork),
      );

      expect(said, everyElement(isNot(contains('No changes yet'))));
    },
  );

  testWidgets(
    "Given kestrel's work, Optimizer's among it, "
    "when Optimizer's Code door shows its work and that work then goes, "
    "then Ruddr's face rests over No changes yet there, and that they show as its agent makes them.",
    (tester) async {
      final backend = CodeWork.backend();
      await startOnKestrel(tester, backend);
      await openCodeDoor(tester, CodeWork.optimizer.id);

      backend.tellWork(Projects.kestrel.id, [
        for (final row in CodeWork.rows)
          if (row.chat != CodeWork.optimizer.id) row,
      ]);
      await told(tester);

      expect(faceRead(tester, find.byType(ProjectWork)), [
        'No changes yet',
        'They show here as its agent makes them',
      ]);
    },
  );
}
