import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart' show Teammate;
import 'support/held_folders.dart';
import 'support/state_world.dart';

/// A chat's state is held once its model read it (S820): each device that
/// connects is told it with no file of it read again, until one is written.
void main() {
  /// What [state] shows of its blocks: each one's title and newest line.
  List<String> shownIn(ChatState state) => [
    for (final block in state.blocks)
      '${block.title}: ${block.lines.firstOrNull?.text}',
  ];

  withServerpod('A chat\'s state held', (sessionBuilder, _) {
    group(
      'Given a chat whose state holds "Plan: Drafted" and "Docs: Outlined", read once, and a disk that then answers nothing of them,',
      () {
        late StateWorld world;
        late Teammate chat;
        late HeldFolders folders;
        late HeldFiles files;

        setUp(() async {
          world = await StateWorld.start(
            sessionBuilder,
            clock: DateTime.utc(2026, 12, 27, 9),
          );
          chat = await world.coordinatorOf('docs');
          await world.state.set(
            chat.token,
            'plan',
            title: 'Plan',
            markdown: 'Drafted',
          );
          await world.state.set(
            chat.token,
            'docs',
            title: 'Docs',
            markdown: 'Outlined',
          );
          await world.state.stateOf(chat.chatId);
          final state = '${world.directory}/state/';
          folders = HeldFolders((path) => path.startsWith(state));
          files = HeldFiles((path) => path.startsWith(state));
          addTearDown(() {
            folders.open();
            files.open();
          });
        });

        test(
          'when it\'s read again, '
          'then it comes as it was, the disk still silent.',
          () async {
            final (:state, told: _) = await folders.run(
              () => files.run(() => world.state.stateOf(chat.chatId)),
            );

            expect(shownIn(state), ['Plan: Drafted', 'Docs: Outlined']);
          },
        );

        test(
          'when its agent writes "Designed" on the plan, and it\'s read again, '
          'then the plan reads "Designed".',
          () async {
            await world.state.set(chat.token, 'plan', markdown: 'Designed');

            final (:state, told: _) = await world.state.stateOf(chat.chatId);

            expect(shownIn(state), ['Plan: Designed', 'Docs: Outlined']);
          },
        );
      },
    );

    group(
      'Given a chat whose state holds "Plan" at its second line, "Built", and "Docs", done at its third, "Published", neither read yet, and a disk that lists none of their folders,',
      () {
        late StateWorld world;
        late Teammate chat;
        late HeldFolders folders;

        setUp(() async {
          world = await StateWorld.start(
            sessionBuilder,
            clock: DateTime.utc(2026, 12, 30, 19),
          );
          chat = await world.coordinatorOf('docs');
          for (final (block, title, lines) in [
            ('plan', 'Plan', ['Drafted', 'Built']),
            ('docs', 'Docs', ['Outlined', 'Written']),
          ]) {
            for (final line in lines) {
              await world.state.set(
                chat.token,
                block,
                title: title,
                markdown: line,
              );
            }
          }
          await world.state.done(chat.token, 'docs', 'Published');
          final state = '${world.directory}/state/';
          folders = HeldFolders(
            (path) => path.startsWith(state),
            records: false,
          );
          addTearDown(folders.open);
        });

        test(
          'when it\'s read, '
          'then each comes at its newest line, the disk still silent.',
          () async {
            final (:state, told: _) = await folders.run(
              () => world.state.stateOf(chat.chatId),
            );

            expect(shownIn(state), ['Plan: Built', 'Docs: Published']);
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
