import 'package:ruddr_client/review_notes.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../chats/support/model_world.dart' show ModelStream;
import '../chats/support/noting_git.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../reviews/support/review_repos.dart' show commitChanges;
import '../team/support/team_support.dart';
import 'support/team_reviews.dart';
import 'support/unit_world.dart';

/// A team's review's card as a push comes (chat-open/p1 A; chat.md, *It
/// opens on its items, and each card's record comes on its own*): the push
/// reads each of the review's sources once, what landed and each unit's
/// round, in one batch, a start reads none that didn't move, and its card
/// reaches the chat that points at it only when it changed. The team, its
/// units and its patches are made up.
void main() {
  withServerpod(
    'A team\'s review\'s card',
    (sessionBuilder, _) {
      group(
        'Given Payments\'s team landing on projects, which holds README.md beyond main, its S1 passed with a patch writing lib/brake.sled, '
        'and its S2 given findings back, with one writing lib/horn.sled; their review opened from Payments\'s chat, and a device following its chats\' models,',
        () {
          late NotingGit git;
          late UnitWorld world;
          late Teammate coordinator;
          late Teammate implementer;
          late String repository;
          late int pageId;
          late List<ReviewEvent> events;
          late ModelStream stream;

          setUp(() async {
            git = await NotingGit.make();
            final Page page;
            (
              :world,
              :coordinator,
              :implementer,
              :repository,
              :page,
              :events,
            ) = await sledTeam(
              sessionBuilder,
              noting: git,
              head: {'README.md': 'Payments\n'},
              units: [
                (
                  unit: 'S1',
                  title: 'Brake the sled',
                  patch: {'lib/brake.sled': 'firm\n'},
                  findings: null,
                ),
                (
                  unit: 'S2',
                  title: 'Sound the horn',
                  patch: {'lib/horn.sled': 'low\n'},
                  findings: 'fix: lib/horn.sled:1 — sound it louder.',
                ),
              ],
            );
            pageId = page.id!;
            await world.watchWith(implementer, 'unit S2 findings, round 1');
            stream = world.models();
            await stream.modelOf(coordinator.chatId);
          });

          /// Each time the device was told Payments's chat's page after its
          /// model: the files its card counts, and its thread's last words.
          List<(int?, String?)> told() => [
            for (final event in stream.after(coordinator.chatId))
              if (event.page case final page?)
                (page.review?.files, page.thread.lastOrNull?.text),
          ];

          group(
            'when "feat: Ring the bell", writing lib/bell.sled, lands on projects, git holding each listing of a source\'s files until three are asked,',
            () {
              late List<String> listed;
              late List<String> heads;

              setUp(() async {
                final from = git.noted.length;
                List<String> listings() => [
                  for (final call in git.noted.skip(from))
                    if (call.contains(' --numstat ')) call.split(' ').last,
                ];
                await git.hold('--numstat');
                addTearDown(git.open);
                final landed = await commitChanges(
                  repository,
                  'feat: Ring the bell',
                  branch: 'projects',
                  at: '2026-11-15T10:00:00Z',
                  files: {'lib/bell.sled': 'bright\n'},
                );
                await until(
                  () => listings().length >= 3,
                  what: 'git asked for three listings, none answered yet',
                );
                await git.open();
                bool rang(ReviewEvent event) =>
                    event.view?.folders?.any(
                      (folder) => folder.key.isEmpty && folder.head == landed,
                    ) ??
                    false;
                await until(
                  () => events.any(rang),
                  what: 'the review told the bell landed',
                );
                await stream.until(
                  (_) => told().any((page) => page.$1 == 4),
                  what: 'the card with four files',
                );
                listed = listings();
                heads = [
                  for (final folder in events.firstWhere(rang).view!.folders!)
                    folder.head,
                ];
              });

              test(
                'then the push lists what landed, S1 and S2, each once.',
                () {
                  expect(listed, unorderedEquals(heads));
                },
              );
            },
          );

          group(
            'when the server starts again, and a device opens its stream,',
            () {
              late ChatReview? before;
              late ChatModel model;
              late List<String> listed;

              setUp(() async {
                before = await world.decisions.reviews.cardOf(pageId);
                late int from;
                await world.restartServer(
                  whileDown: () async => from = git.noted.length,
                );
                model = await world.models().modelOf(coordinator.chatId);
                // Behind what the review reads as it's followed again.
                await world.decisions.reviews.opened(pageId);
                listed = [
                  for (final call in git.noted.skip(from))
                    if (call.contains(' --numstat ')) call,
                ];
              });

              test(
                'then Payments\'s chat\'s model holds the review\'s card as it was.',
                () {
                  expect(
                    model.pages.single.review?.toJson(),
                    before?.toJson(),
                  );
                },
              );

              test('then git is asked to list none of its sources.', () {
                expect(listed, isEmpty);
              });
            },
          );

          group(
            'when S2\'s round 2 is handed in, writing lib/horn.sled alone again, then you note the review, "Is it whole?",',
            () {
              setUp(() async {
                await handIn(
                  world,
                  implementer,
                  'S2',
                  await world.patchWriting(coordinator, {
                    'lib/horn.sled': 'loud\n',
                  }),
                );
                await until(
                  () => unitsOf(events).contains(('S2', 2)),
                  what: 'the review told S2\'s round 2',
                );
                await world.decisions.pages.note(
                  pageId,
                  version: 0,
                  path: reviewItselfPath,
                  element: '',
                  text: 'Is it whole?',
                );
                await stream.until(
                  (_) => told().any((page) => page.$2 == 'Is it whole?'),
                  what: 'Payments\'s chat told your note',
                );
              });

              test(
                'then Payments\'s chat is told the review\'s page once, for your note, its card still with three files.',
                () {
                  expect(told(), [(3, 'Is it whole?')]);
                },
              );
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
