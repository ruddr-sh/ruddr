import 'dart:io';

import 'package:test/test.dart';

import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/held_folders.dart';
import 'support/state_world.dart';

/// A write whose view fails to read after its version is kept (S349): the
/// write fails, and the state keeps the version as its row does, so the
/// next write of the block goes on from it.
void main() {
  withServerpod(
    'A write whose view fails to read',
    (sessionBuilder, _) {
      group(
        'Given a coordinator, '
        'and a write whose looks at plan\'s folder fail once plan\'s first version is written,',
        () {
          late StateWorld world;
          late Teammate chat;
          late HeldFolders failing;

          setUpAll(() async {
            world = await StateWorld.start(
              sessionBuilder,
              clock: DateTime(2026, 12, 6, 9),
            );
            chat = await world.coordinatorOf('sync');
            final plan = world.folderOf(chat, 'plan');
            failing = HeldFolders(
              (path) => path == plan && File('$plan/v1.md').existsSync(),
            )..fail(FileSystemException('could not look', plan));
          });

          group(
            'when that write writes plan titled "Plan" at "Planned", '
            'and once it fails, plan is written so again,',
            () {
              late Object? first;
              late String again;

              setUpAll(() async {
                first = await failing
                    .run(
                      () => world.state.set(
                        chat.token,
                        'plan',
                        title: 'Plan',
                        markdown: 'Planned',
                      ),
                    )
                    .then<Object?>(
                      (_) => null,
                      onError: (Object error) => error,
                    );
                again = await world.state.set(
                  chat.token,
                  'plan',
                  title: 'Plan',
                  markdown: 'Planned',
                );
              });

              test('then the first write fails, as its look at plan did.', () {
                expect(first, isA<FileSystemException>());
              });

              test('then the second writes plan\'s v2.', () {
                expect(again, 'plan · v2');
              });
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
