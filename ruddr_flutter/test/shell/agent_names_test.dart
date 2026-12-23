import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/shell/chat_list.dart';

import '../support/app.dart';
import '../support/motion.dart';
import '../support/thread_fixtures.dart';
import '../support/threads.dart';

// A chat's agent is named the same way everywhere (L454; the owner,
// 2026-12-19: "Where does this 'coordinator' come from, since @Account
// linking has no role and is no coordinator?"; L539, 2026-12-23: "Haven't
// we fixed here showing the agent name instead of its role?"): a member by
// its name in its team, and any other chat by its own name, one with
// members too, in its thread's heads, its "started a thread", its resolved
// band and its row's "replied".

/// Design pages coordinating its member "reviewer".
final designPagesCoordinating = Threaded.chat.copyWith(
  members: const [Member(chat: ChatId(901), name: 'reviewer')],
);

/// Design pages as the member "reviewer" of Sync v2's team.
final designPagesAsReviewer = Chat(
  id: Threaded.chat.id,
  name: Threaded.chat.name,
  project: Threaded.chat.project,
  projectId: Threaded.chat.projectId,
  palette: Threaded.chat.palette,
  folder: Threaded.chat.folder,
  kind: Threaded.chat.kind,
  seed: Threaded.chat.seed,
  state: Threaded.chat.state,
  latest: Threaded.chat.latest,
  latestAt: Threaded.chat.latestAt,
  coordinator: Threaded.syncV2Id,
  memberName: 'reviewer',
);

/// Design pages' threads, with [chat] in its place.
ThreadedBackend threadedAs(Chat chat) =>
    Threaded.backend()..chats = [chat, Threaded.syncV2];

/// Opens A context with no window's card, and has its agent resolve it.
Future<void> resolveContext(
  WidgetTester tester,
  ThreadedBackend backend,
) async {
  await openContextCard(tester);
  backend.tellThread(Threaded.contextResolved);
  await deliver(tester);
  await settle(tester);
}

/// The text [words] on a row of the list of chats.
Finder rowLine(String words) =>
    find.descendant(of: find.byType(ChatRow), matching: find.text(words));

void main() {
  group('Given Design pages, a chat with no team, and its threads,', () {
    late ThreadedBackend backend;

    setUp(() {
      backend = threadedAs(Threaded.chat);
    });

    testWidgets('when A context with no window\'s card opens, '
        'then its agent\'s reply at 15:14 is headed Design pages.', (
      tester,
    ) async {
      await startThreaded(tester, backend);

      await openContextCard(tester);

      expect(
        find.descendant(
          of: cardOf(Threaded.context),
          matching: find.text('Design pages · 15:14'),
        ),
        findsOneWidget,
      );
    });

    testWidgets(
      'when the chat shows, '
      'then the threads its agent started read Design pages started a thread.',
      (tester) async {
        await startThreaded(tester, backend);

        expect(find.text('Design pages started a thread'), findsWidgets);
      },
    );

    testWidgets(
      'when its agent resolves A context with no window, its card open, '
      'then its band reads Resolved by Design pages at 15:40.',
      (tester) async {
        await startThreaded(tester, backend);

        await resolveContext(tester, backend);

        expect(
          find.text(
            'Resolved by Design pages at 15:40. Writing opens it again.',
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      "when its row's news becomes a reply in A context with no window, "
      'then its row reads Thread · A context with no window: Design pages replied.',
      (tester) async {
        await startThreaded(tester, backend);

        backend.chats = [
          Threaded.chat.copyWith(newsThread: Threaded.context),
          Threaded.syncV2,
        ];
        await deliver(tester);

        expect(
          rowLine('Thread · A context with no window: Design pages replied'),
          findsOneWidget,
        );
      },
    );
  });

  group(
    'Given Design pages coordinating its member "reviewer", and its threads,',
    () {
      late ThreadedBackend backend;

      setUp(() {
        backend = threadedAs(designPagesCoordinating);
      });

      testWidgets(
        'when A context with no window\'s card opens, '
        'then its agent\'s reply at 15:14 is headed Design pages, by its chat\'s name (L539).',
        (tester) async {
          await startThreaded(tester, backend);

          await openContextCard(tester);

          expect(
            find.descendant(
              of: cardOf(Threaded.context),
              matching: find.text('Design pages · 15:14'),
            ),
            findsOneWidget,
          );
        },
      );

      testWidgets(
        'when the chat shows, '
        'then the threads its agent started read Design pages started a thread (L539).',
        (tester) async {
          await startThreaded(tester, backend);

          expect(find.text('Design pages started a thread'), findsWidgets);
        },
      );

      testWidgets(
        'when its agent resolves A context with no window, its card open, '
        'then its band reads Resolved by Design pages at 15:40 (L539).',
        (tester) async {
          await startThreaded(tester, backend);

          await resolveContext(tester, backend);

          expect(
            find.text(
              'Resolved by Design pages at 15:40. Writing opens it again.',
            ),
            findsOneWidget,
          );
        },
      );

      testWidgets(
        "when its row's news becomes a reply in A context with no window, "
        'then its row reads Thread · A context with no window: Design pages replied (L539).',
        (tester) async {
          await startThreaded(tester, backend);

          backend.chats = [
            designPagesCoordinating.copyWith(newsThread: Threaded.context),
            Threaded.syncV2,
          ];
          await deliver(tester);

          expect(
            rowLine('Thread · A context with no window: Design pages replied'),
            findsOneWidget,
          );
        },
      );
    },
  );

  group(
    "Given Design pages as the member \"reviewer\" of Sync v2's team, and its threads,",
    () {
      late ThreadedBackend backend;

      setUp(() {
        backend = threadedAs(designPagesAsReviewer);
      });

      testWidgets('when A context with no window\'s card opens, '
          'then its agent\'s reply at 15:14 is headed reviewer.', (
        tester,
      ) async {
        await startThreaded(tester, backend);

        await openContextCard(tester);

        expect(
          find.descendant(
            of: cardOf(Threaded.context),
            matching: find.text('reviewer · 15:14'),
          ),
          findsOneWidget,
        );
      });

      testWidgets(
        'when the chat shows, '
        'then the threads its agent started read reviewer started a thread.',
        (tester) async {
          await startThreaded(tester, backend);

          expect(find.text('reviewer started a thread'), findsWidgets);
        },
      );

      testWidgets(
        'when its agent resolves A context with no window, its card open, '
        'then its band reads Resolved by reviewer at 15:40.',
        (tester) async {
          await startThreaded(tester, backend);

          await resolveContext(tester, backend);

          expect(
            find.text('Resolved by reviewer at 15:40. Writing opens it again.'),
            findsOneWidget,
          );
        },
      );
    },
  );
}
