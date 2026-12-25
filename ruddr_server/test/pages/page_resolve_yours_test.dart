import 'dart:convert';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/services.dart';
import 'package:test/test.dart';

import '../decisions/support/decision_world.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../hc/support/waits.dart';
import '../support/sessions.dart';
import '../team/support/team_support.dart';

/// The resolve [events] streamed, once one came.
Future<PageEntry> streamedResolve(List<PageViewEvent> events) async {
  bool resolves(PageViewEvent event) =>
      event.entry?.kind == PageEntryKind.resolve;
  await until(() => events.any(resolves));
  return events.singleWhere(resolves).entry!;
}

/// Whether [call] fails as [kind].
Matcher refusedAs(AgentErrorKind kind) => throwsA(
  isA<AgentException>().having((error) => error.kind, 'kind', kind),
);

/// You resolve a page's thread from its card's head (L117; decisions.md:
/// "You resolve one from its card's head"): the resolve its agent's
/// `ruddr note resolve` makes, marked yours, closing every word of yours in
/// it, until you write in it again.
void main() {
  withServerpod(
    'You resolve a page thread',
    (builder, endpoints) {
      group(
        'Given design at v1, its notes at once, your note n1 "Is this necessary?" on #rules given to its agent, and its reply n2,',
        () {
          late DecisionWorld world;
          late Teammate caller;
          late int pageId;

          setUp(() async {
            world = await DecisionWorld.start(builder, typesNotes: true);
            final repository = await gitRepository(name: 'resolve-yours');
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
            await world.pages.reply(caller.token, 'design/n1', 'It keeps.');
          });

          group('when you resolve n1 and the server restarts,', () {
            late PageEntry resolved;
            late PageEntry streamed;
            late PageEntry reloaded;

            setUp(() async {
              final events = await world.pageViewing(pageId);
              resolved = await world.pages.resolveYours(pageId, 'n1');
              streamed = await streamedResolve(events);
              await world.restart();
              reloaded = (await world.pageViewing(pageId)).first.thread!
                  .singleWhere((entry) => entry.kind == PageEntryKind.resolve);
            });

            test(
              'then the resolve it returns is yours, of n1, at v1, closing up to n1.',
              () {
                expect(
                  (
                    resolved.kind,
                    resolved.yours,
                    resolved.note,
                    resolved.version,
                    resolved.upTo,
                  ),
                  (PageEntryKind.resolve, true, 'n1', 1, 1),
                );
              },
            );

            test('then every device is told the resolve, yours.', () {
              expect((streamed.note, streamed.yours), ('n1', true));
            });

            test('then the reloaded thread keeps the resolve, yours.', () {
              expect((reloaded.note, reloaded.yours), ('n1', true));
            });
          });

          test(
            "when its agent resolves n1 with `ruddr note resolve`, "
            'then its resolve is no one\'s but its agent\'s.',
            () async {
              final events = await world.pageViewing(pageId);

              await world.pages.resolve(caller.token, 'design/n1');
              final streamed = await streamedResolve(events);

              expect(streamed.yours, isNull);
            },
          );

          test(
            'when you resolve n1 and then again, '
            'then the second is refused: n1 is resolved already.',
            () async {
              await world.pages.resolveYours(pageId, 'n1');

              await expectLater(
                world.pages.resolveYours(pageId, 'n1'),
                refusedAs(AgentErrorKind.invalid),
              );
            },
          );

          test(
            'when you resolve n1, write "And small projects?" in it and resolve it again, '
            'then the second resolve closes up to your write, n3.',
            () async {
              await world.pages.resolveYours(pageId, 'n1');
              await world.pages.write(pageId, 'n1', 'And small projects?');

              final again = await world.pages.resolveYours(pageId, 'n1');

              expect((again.note, again.upTo), ('n1', 3));
            },
          );

          group(
            'when you resolve n1 with the send id "r1", write "And small projects?" in it, the server restarts, '
            'and the same Resolve goes again with that id (S714),',
            () {
              late PageEntry first;
              late PageEntry again;

              setUp(() async {
                RuddrServices.decisions = world.decisions;
                addTearDown(() => RuddrServices.decisions = null);
                first = await endpoints.pages.resolveNote(
                  asOwner(builder),
                  pageId,
                  'n1',
                  sendId: 'r1',
                );
                await world.pages.write(pageId, 'n1', 'And small projects?');
                await world.restart();
                RuddrServices.decisions = world.decisions;
                again = await endpoints.pages.resolveNote(
                  asOwner(builder),
                  pageId,
                  'n1',
                  sendId: 'r1',
                );
              });

              test(
                'then it is answered with the first\'s entry, its send id on it.',
                () {
                  expect(
                    jsonEncode(again.toJson()),
                    jsonEncode(first.toJson()),
                  );
                  expect(first.sendId, 'r1');
                },
              );

              test(
                'then n1 is resolved once, up to its own words, so yours after them stay open.',
                () {
                  expect(
                    [
                      for (final entry in world.pageThreadOf(caller, 'design'))
                        if (entry['kind'] == 'resolve') entry['upTo'],
                    ],
                    [1],
                  );
                },
              );
            },
          );

          test(
            'when you resolve n9, '
            'then it is refused: the page has no such note.',
            () async {
              await expectLater(
                world.pages.resolveYours(pageId, 'n9'),
                refusedAs(AgentErrorKind.notFound),
              );
            },
          );

          test(
            'when you resolve n1 on a page there is none of, '
            'then it is refused: no such page.',
            () async {
              await expectLater(
                world.pages.resolveYours(pageId + 1000, 'n1'),
                refusedAs(AgentErrorKind.notFound),
              );
            },
          );

          test(
            'when its agent drops the page and you resolve n1, '
            'then it is refused: the page was dropped.',
            () async {
              await world.pages.drop(caller.token, topic: 'design');

              await expectLater(
                world.pages.resolveYours(pageId, 'n1'),
                refusedAs(AgentErrorKind.invalid),
              );
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
