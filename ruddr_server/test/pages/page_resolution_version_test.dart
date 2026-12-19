import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../decisions/support/decision_world.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';

void main() {
  withServerpod(
    'A note resolved without another publish',
    (builder, _) {
      group(
        'Given design at v2, its notes at once, its agent given note n1, and a newer write n2 still owed, going into its agent with hc\'s answer held,',
        () {
          late DecisionWorld world;
          late Teammate caller;
          late int pageId;
          late List<PageViewEvent> events;

          setUpAll(() async {
            world = await DecisionWorld.start(builder, typesNotes: true);
            final repository = await gitRepository(name: 'resolution');
            caller = await world.coordinatorInRepository(repository);
            await writeIn(repository, 'design/index.html', '<p>First</p>');
            await world.pages.open(
              caller.token,
              file: '$repository/design/index.html',
              topic: 'design',
            );
            pageId = (await world.pageRowsOf(caller)).single.id!;
            await world.pages.setNotes(pageId, PageNotes.atOnce);
            await world.pages.note(
              pageId,
              version: 1,
              path: '#rules',
              element: 'Rules',
              text: 'Is this necessary?',
            );
            await world.nextWatch(caller);
            await writeIn(repository, 'design/index.html', '<p>Second</p>');
            await world.pages.publish(caller.token, topic: 'design');
            world.holdTypingInto(caller);
            await world.pages.write(pageId, 'n1', 'What about small projects?');
            await until(() => world.typedInto(caller.agent.id).length > 1);
            events = await world.pageViewing(pageId);
          });

          group('when its agent resolves n1 and the server restarts,', () {
            late String result;
            late PageEntry streamed;
            late PageEntry reloaded;

            setUpAll(() async {
              result = await world.pages.resolve(caller.token, 'design/n1');
              await until(
                () => events.any(
                  (event) => event.entry?.kind == PageEntryKind.resolve,
                ),
                what: 'the page\'s stream telling the resolution',
              );
              streamed = events
                  .where((event) => event.entry?.kind == PageEntryKind.resolve)
                  .single
                  .entry!;
              await world.restart();
              reloaded = (await world.pageViewing(pageId)).first.thread!
                  .singleWhere((entry) => entry.kind == PageEntryKind.resolve);
            });

            test('then the newer words leave the note open.', () {
              expect(
                result,
                'design/n1 · still open, with words you haven\'t had',
              );
            });

            test(
              'then the streamed resolution names v2 and only the delivered words.',
              () {
                expect(
                  (streamed.note, streamed.version, streamed.upTo),
                  ('n1', 2, 1),
                );
              },
            );

            test(
              'then the reloaded resolution still names v2 and the same words.',
              () {
                expect(
                  (reloaded.note, reloaded.version, reloaded.upTo),
                  ('n1', 2, 1),
                );
              },
            );
          });
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
