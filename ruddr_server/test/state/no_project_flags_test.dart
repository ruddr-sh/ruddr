import 'package:test/test.dart';

import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import '../transcripts/support/fixtures.dart' show scratchFolder;
import 'support/state_world.dart';

/// A chat in no project's flags (S355; agents.md, Chats with no project):
/// each stands in its chat's panel as any chat's does, and files no note,
/// as notes are a project's and Projects keeps your projects alone. The
/// chats and the flags are made up.
void main() {
  withServerpod(
    'A chat in no project\'s flags',
    (sessionBuilder, _) {
      group(
        'Given a server holding the chat demo in a project of its own, '
        'and the chat Porto in no project,',
        () {
          late StateWorld world;
          late Teammate demo;
          late Teammate porto;

          setUpAll(() async {
            final home = (await scratchFolder()).path;
            world = await StateWorld.start(
              sessionBuilder,
              clock: DateTime(2026, 12, 6, 15),
              home: home,
            );
            demo = await world.coordinatorOf('demo');
            porto = await coordinatorOfNoProject(world.chats);
          });

          group(
            'when demo\'s agent flags ci "CI is slow", "Since Monday", '
            'and Porto\'s flags ci "CI is slow", "Since Tuesday",',
            () {
              late List<String> flagged;
              late List<String> line;
              late Set<(int, String)> filed;

              setUpAll(() async {
                flagged = [
                  await world.state.flag(
                    demo.token,
                    'ci',
                    'CI is slow',
                    'Since Monday',
                  ),
                  await world.state.flag(
                    porto.token,
                    'ci',
                    'CI is slow',
                    'Since Tuesday',
                  ),
                ];
                line = [
                  for (final shown in (await world.viewOf(porto, 'ci')).lines)
                    shown.text,
                ];
                filed = {
                  for (final key in (await world.projects.flagsFiled()).keys)
                    if (key.$1 == demo.chatId || key.$1 == porto.chatId) key,
                };
              });

              test('then each says ci is flagged.', () {
                expect(flagged, ['ci · flag', 'ci · flag']);
              });

              test('then Porto\'s panel holds ci at "Since Tuesday".', () {
                expect(line, ['Since Tuesday']);
              });

              test('then the notes file demo\'s ci alone.', () {
                expect(filed, {(demo.chatId, 'ci')});
              });
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
