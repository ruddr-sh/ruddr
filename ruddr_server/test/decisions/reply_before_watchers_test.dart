import 'dart:async';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/services.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/decision_world.dart';
import '../support/sessions.dart';

/// Your answer's and your note's reply comes first (S155): a decision's or
/// a page's view open on it is told your entry only after it, in the order
/// the writes stored it.
void main() {
  withServerpod('Your reply before the views', (sessionBuilder, endpoints) {
    group(
      'Given shell/p1, asking "Where?", waiting on you, its view open,',
      () {
        late DecisionWorld world;
        late int id;
        late List<String> heard;

        setUpAll(() async {
          world = await DecisionWorld.start(sessionBuilder);
          RuddrServices.decisions = world.decisions;
          addTearDown(() => RuddrServices.decisions = null);
          final coordinator = await world.coordinatorOf('app');
          await world.decisions.open(
            coordinator.token,
            topic: 'shell',
            kind: DecisionKind.one,
            waits: true,
            markdown:
                '# Where?\nContext.\n'
                '## A. Docked {rec}\nAt the side.\n'
                '## B. Separate\nIn a window.',
          );
          id = (await world.rowsOf(coordinator)).single.id!;
          heard = [];
          final open = Completer<void>();
          final view = world.decisions.get(id).listen((event) {
            if (event.kind == DecisionViewEventKind.snapshot) {
              open.complete();
            }
            if (event.entry?.kind == DecisionEntryKind.answer) {
              heard.add('view told your answer');
            }
          });
          addTearDown(view.cancel);
          await untilDone(open.future, 'its view to open');
        });

        group('when you answer it A,', () {
          setUpAll(() async {
            await endpoints.decisions.answer(
              asOwner(sessionBuilder),
              id,
              1,
              ['A'],
              null,
            );
            heard.add('answer replied');
            await until(() => heard.length == 2, what: 'the view told');
          });

          test('then the reply comes before its view is told your answer.', () {
            expect(heard, ['answer replied', 'view told your answer']);
          });
        });
      },
    );

    group(
      'Given the page on "design" open by its coordinator, its notes at once, its view open,',
      () {
        late DecisionWorld world;
        late int pageId;
        late List<String> heard;

        setUpAll(() async {
          world = await DecisionWorld.start(sessionBuilder);
          RuddrServices.decisions = world.decisions;
          addTearDown(() => RuddrServices.decisions = null);
          final repository = await gitRepository(name: 'app');
          final coordinator = await world.coordinatorInRepository(repository);
          await writeIn(repository, 'design/index.html', '<p>Drawn</p>');
          await world.pages.open(
            coordinator.token,
            file: '$repository/design/index.html',
            topic: 'design',
          );
          pageId = (await world.pageRowsOf(coordinator)).single.id!;
          await world.pages.setNotes(pageId, PageNotes.atOnce);
          heard = [];
          final open = Completer<void>();
          final view = world.pages.get(pageId).listen((event) {
            if (event.kind == PageViewEventKind.snapshot) open.complete();
            if (event.entry?.kind == PageEntryKind.note) {
              heard.add('view told your note');
            }
          });
          addTearDown(view.cancel);
          await untilDone(open.future, 'its view to open');
        });

        group('when you note "Fewer" on #rules,', () {
          setUpAll(() async {
            await endpoints.pages.note(
              asOwner(sessionBuilder),
              pageId,
              1,
              '#rules',
              'Rules',
              null,
              'Fewer',
            );
            heard.add('note replied');
            await until(() => heard.length == 2, what: 'the view told');
          });

          test('then the reply comes before its view is told your note.', () {
            expect(heard, ['note replied', 'view told your note']);
          });
        });
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
