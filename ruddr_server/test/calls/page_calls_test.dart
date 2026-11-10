import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../decisions/support/decision_world.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/call_world.dart';

/// A page's questions call as decisions do, each once, keyed by its own
/// decision (S51), but those that come due together for one page go out
/// as one call, naming the earliest opened (S52's rule review).
void main() {
  withServerpod('Calls for a page\'s questions', (sessionBuilder, _) {
    /// Opens [question], waited for, on [topic] for [caller], on the page
    /// at [pageOn] when given; returns its row's id.
    Future<int> openQuestion(
      CallWorld world,
      Teammate caller,
      String topic,
      String question, {
      String? pageOn,
    }) async {
      await world.decisions.decisions.open(
        caller.token,
        topic: topic,
        kind: DecisionKind.one,
        waits: true,
        markdown: '# $question\n## A. Yes\n## B. No',
        pageOn: pageOn,
      );
      return (await world.decisions.rowsOf(caller)).last.id!;
    }

    group(
      'Given the page on "design" held by a working coordinator, which opens design/p1 and design/p2 on it and shell/p1 off it, all waiting, in one turn,',
      () {
        late CallWorld world;
        late Teammate caller;
        late int designP1;
        late int designP2;
        late int shellP1;

        setUpAll(() async {
          world = await CallWorld.start(
            sessionBuilder,
            hold: const Duration(days: 1),
          );
          final repository = await gitRepository(name: 'app');
          caller = await world.decisions.coordinatorInRepository(repository);
          await world.statusOf(caller.agent, 'working');
          await writeIn(repository, 'design/index.html', '<p>Drawn</p>');
          await world.decisions.pages.open(
            caller.token,
            file: '$repository/design/index.html',
            topic: 'design',
          );
          designP1 = await openQuestion(
            world,
            caller,
            'design',
            'Where does Try it open?',
            pageOn: '#rules',
          );
          designP2 = await openQuestion(
            world,
            caller,
            'design',
            'Does a reply call?',
            pageOn: '#rules',
          );
          shellP1 = await openQuestion(
            world,
            caller,
            'shell',
            'Where does the window go?',
            pageOn: null,
          );
        });

        group('when the turn ends,', () {
          late List<Call> made;
          late List<int?> pushed;

          setUpAll(() async {
            await world.endTurnOf(caller.agent);
            made = await world.made();
            pushed = [for (final push in world.pushes) push.decisionId];
          });

          test('then each question keeps a call of its own.', () {
            expect(
              [for (final call in made) (call.type, call.decisionId)],
              unorderedEquals([
                (CallType.decision, designP1),
                (CallType.decision, designP2),
                (CallType.decision, shellP1),
              ]),
            );
          });

          test(
            'then one push goes out for the page\'s questions, naming design/p1, and one for shell/p1.',
            () {
              expect(pushed, unorderedEquals([designP1, shellP1]));
            },
          );
        });
      },
    );
    group(
      'Given design/p1 and design/p2 on a page and shell/p1 off it already called at their turn end, and design/p3 waiting in the next turn,',
      () {
        late CallWorld world;
        late Teammate caller;
        late int designP3;
        late int before;

        setUpAll(() async {
          world = await CallWorld.start(
            sessionBuilder,
            hold: const Duration(days: 1),
          );
          final repository = await gitRepository(name: 'app');
          caller = await world.decisions.coordinatorInRepository(repository);
          await world.statusOf(caller.agent, 'working');
          await writeIn(repository, 'design/index.html', '<p>Drawn</p>');
          await world.decisions.pages.open(
            caller.token,
            file: '$repository/design/index.html',
            topic: 'design',
          );
          await openQuestion(
            world,
            caller,
            'design',
            'Where does Try it open?',
            pageOn: '#rules',
          );
          await openQuestion(
            world,
            caller,
            'design',
            'Does a reply call?',
            pageOn: '#rules',
          );
          await openQuestion(
            world,
            caller,
            'shell',
            'Where does the window go?',
            pageOn: null,
          );
          await world.endTurnOf(caller.agent);
          await world.made();
          before = world.pushes.length;
          await world.statusOf(caller.agent, 'working');
          designP3 = await openQuestion(
            world,
            caller,
            'design',
            'Is a note a thread?',
            pageOn: '#rules',
          );
        });

        group('when the next turn ends,', () {
          late List<int?> pushedSince;

          setUpAll(() async {
            await world.endTurnOf(caller.agent);
            await world.made();
            pushedSince = [
              for (final push in world.pushes.skip(before)) push.decisionId,
            ];
          });

          test('then design/p3 calls on its own, and no other.', () {
            expect(pushedSince, [designP3]);
          });
        });
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
