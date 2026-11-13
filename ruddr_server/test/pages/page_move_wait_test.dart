import 'dart:async';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../decisions/support/decision_world.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';

/// A move waits for what goes into the chat that holds the page (S52's
/// rule review): a note goes once, to the chat that holds the page when
/// its delivery starts.
void main() {
  withServerpod(
    'A page moved while its note goes in',
    (sessionBuilder, _) {
      group(
        'Given the page on "design" held by the coordinator "first", its notes at once, your note n1 going into its agent typed, hc\'s answer held, and a second coordinator in its repository,',
        () {
          late DecisionWorld world;
          late String repository;
          late Teammate first;
          late Teammate second;
          late Completer<void> release;

          setUpAll(() async {
            world = await DecisionWorld.start(
              sessionBuilder,
              hold: Duration.zero,
              typesNotes: true,
            );
            repository = await gitRepository(name: 'app');
            first = await world.coordinatorInRepository(repository);
            second = await world.coordinatorBeside(first);
            await writeIn(repository, 'design/index.html', '<p>Drawn</p>');
            await world.pages.open(
              first.token,
              file: '$repository/design/index.html',
              topic: 'design',
            );
            await world.pages.setNotes(
              (await world.pageRowsOf(first)).single.id!,
              PageNotes.atOnce,
            );
            release = Completer<void>();
            addTearDown(() {
              if (!release.isCompleted) release.complete();
            });
            final normal = world.chats.core.onCall;
            world.chats.core.onCall = (method, params) =>
                method == 'terminal.send' &&
                    params['terminal'] == first.agent.id
                ? release.future.then((_) => normal(method, params))
                : normal(method, params);
            await world.pages.note(
              (await world.pageRowsOf(first)).single.id!,
              version: 1,
              path: '#rules',
              element: 'Rules',
              text: 'Too hard?',
            );
            await until(() => world.typedInto(first.agent.id).isNotEmpty);
          });

          group('when the second opens the page while n1 goes in,', () {
            late int? heldBy;

            setUpAll(() async {
              final pages = <PageEvent>[];
              final watching = world.pages.watch().listen(pages.add);
              addTearDown(watching.cancel);
              final opening = world.pages.open(
                second.token,
                file: '$repository/design/index.html',
                topic: 'design',
              );
              // The open waits for n1 to go in, or, moving at once, moved.
              await until(
                () =>
                    world.logLines.any((line) => line.contains('moves to')) ||
                    pages.any((event) => event.page?.chatId == second.chatId),
              );
              heldBy = (await world.pageRowsOf(first)).single.chatId;
              release.complete();
              await opening;
            });

            test('then the page stays the first\'s until n1 went in.', () {
              expect(heldBy, first.chatId);
            });
          });
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
