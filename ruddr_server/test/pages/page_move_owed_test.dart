import 'dart:async';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../decisions/support/decision_world.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';

void main() {
  withServerpod(
    'An owed note moves to a ready agent',
    (builder, _) {
      group(
        'Given design held by a paused chat, its notes at once, its note n1 still owed, and another ready coordinator,',
        () {
          late DecisionWorld world;
          late String repository;
          late Teammate first;
          late Teammate second;

          setUpAll(() async {
            world = await DecisionWorld.start(builder, typesNotes: true);
            repository = await gitRepository(name: 'owed-note');
            first = await world.coordinatorInRepository(repository);
            second = await world.coordinatorBeside(first);
            world.chats.terminals.status(second.agent.id, 'working');
            await until(
              () =>
                  world.chats.list.rowOf(second.chatId)?.status?.word ==
                  'working',
            );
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
            await world.pause(first, session: 's52-paused-page');
            final page = (await world.pageRowsOf(first)).single;
            await world.pages.note(
              page.id!,
              version: 1,
              path: '#rules',
              element: 'Rules',
              text: 'What about small projects?',
            );
          });

          group(
            'when the ready coordinator takes the page without starting a watch,',
            () {
              late List<String> typed;
              late List<String> oldTyped;

              setUpAll(() async {
                await world.pages.open(
                  second.token,
                  file: '$repository/design/index.html',
                  topic: 'design',
                );
                try {
                  await until(
                    () => world.typedInto(second.agent.id).isNotEmpty,
                  );
                } on TimeoutException {
                  // Capture the missing delivery for the read-only assertion.
                }
                typed = world.typedInto(second.agent.id);
                oldTyped = world.typedInto(first.agent.id);
              });

              test('then n1 is typed once into its new agent.', () {
                expect(typed, [
                  '<ruddr-watch>\n'
                      'design page note n1 on #rules “Rules” · “What about small projects?”\n'
                      '</ruddr-watch>',
                ]);
              });

              test('then nothing is typed into the paused agent.', () {
                expect(oldTyped, isEmpty);
              });
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
