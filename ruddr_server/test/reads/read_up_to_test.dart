import 'dart:io';

import 'package:ruddr_server/src/agents/agent_machine.dart' show ForYouKind;
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../chats/support/chat_world.dart';
import '../decisions/support/decision_world.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../reviews/support/review_repos.dart';
import '../reviews/support/work_records.dart';
import '../team/support/team_support.dart';
import '../threads/support/thread_world.dart';
import '../units/support/team_reviews.dart';

/// A read says up to what the app had drawn as it went, and marks no more
/// than that (S830): what came while it was on its way is unread still, on
/// every device, and one that comes late, after a newer one, takes nothing
/// back.
void main() {
  withServerpod(
    'A read, up to what was drawn',
    rollbackDatabase: RollbackDatabase.disabled,
    (builder, _) {
      group(
        'Given a chat with news for you at 09:05 and at 09:06, and 09:10 now,',
        () {
          final first = DateTime.utc(2026, 12, 27, 9, 5);
          final second = DateTime.utc(2026, 12, 27, 9, 6);
          final now = DateTime.utc(2026, 12, 27, 9, 10);
          late ChatWorld world;
          late int chatId;

          setUp(() async {
            world = await ChatWorld.start(builder, now: () => now);
            chatId = (await world.launch()).chatId;
            for (final at in [first, second]) {
              await world.agents.forYou(chatId, ForYouKind.reply, at);
            }
          });

          test(
            'when a device that had drawn the first alone says you saw it, '
            'then you saw it up to 09:05, the second news still.',
            () async {
              await world.agents.seen(chatId, upTo: first);

              expect(world.agents.chat(chatId)!.seenAt, first);
            },
          );

          test(
            'when a device that had drawn both says you saw it, '
            'then you saw it now.',
            () async {
              await world.agents.seen(chatId, upTo: second);

              expect(world.agents.chat(chatId)!.seenAt, now);
            },
          );

          test(
            'when a device that had drawn both says you saw it, and one that had drawn the first alone after it, '
            'then you saw it still when the newer said.',
            () async {
              await world.agents.seen(chatId, upTo: second);
              await world.agents.seen(chatId, upTo: first);

              expect(world.agents.chat(chatId)!.seenAt, now);
            },
          );
        },
      );

      test(
        'Given a coordinator, and a member of its with news for you, '
        'when a device whose rows were drawn a minute before it says you saw the coordinator\'s chat, '
        'then you saw the team up to that minute before, the member\'s news still.',
        () async {
          final world = await teamWorld(builder);
          final coordinator = await coordinatorIn(world);
          final name = await world.team.start(
            coordinator.token,
            role: 'implementer',
            task: 'Fix the parser',
          );
          final came = DateTime.now().toUtc();
          final member = memberNamed(world, coordinator.chatId, name).id!;
          await world.agents.forYou(member, ForYouKind.reply, came);
          final drawn = came.subtract(const Duration(minutes: 1));

          await world.agents.seen(coordinator.chatId, upTo: drawn);

          final seen = world.agents.chat(coordinator.chatId)!.seenAt!;
          final news = world.agents.forYouAtOf(member)!;
          expect((seen, news.isAfter(seen)), (drawn, true));
        },
      );

      group(
        'Given your thread "Release notes", whose agent answered at 09:05 and at 09:06,',
        () {
          final first = DateTime.utc(2026, 12, 27, 9, 5);
          final second = DateTime.utc(2026, 12, 27, 9, 6);
          late ThreadWorld world;
          late ThreadChat chat;
          late int threadId;

          setUp(() async {
            var now = DateTime.utc(2026, 12, 27, 9);
            world = await ThreadWorld.start(builder, now: () => now);
            chat = await world.claudeChat();
            threadId = (await world.threads.begin(
              chat.chatId,
              'Shall the notes list the fixes?',
              topic: 'Release notes',
            )).id!;
            now = first;
            await world.threads.reply(chat.token, 't1', 'They do.');
            now = second;
            await world.threads.reply(chat.token, 't1', 'Under Fixed.');
          });

          test(
            'when a device that had drawn the first alone reads it, '
            'then it\'s unread still, read up to 09:05.',
            () async {
              final read = await world.threads.read(threadId, upTo: first);

              expect((read.unread, read.readAt), (true, first));
            },
          );

          test(
            'when a device that had drawn both reads it, and one that had drawn the first alone after it, '
            'then it\'s read.',
            () async {
              await world.threads.read(threadId, upTo: second);

              final read = await world.threads.read(threadId, upTo: first);

              expect((read.unread, read.readAt), (false, second));
            },
          );
        },
      );

      group(
        'Given the decision shell/p1, your note n1 on it, and its agent\'s replies n2 and n3,',
        () {
          late DecisionWorld world;
          late Teammate coordinator;
          late int decisionId;

          setUp(() async {
            world = await DecisionWorld.start(builder);
            coordinator = await world.coordinatorOf('app');
            await world.decisions.open(
              coordinator.token,
              topic: 'shell',
              kind: DecisionKind.one,
              waits: true,
              markdown:
                  '# Where does the window go?\n'
                  '## A. Beside the chat\n## B. Below it',
            );
            decisionId = (await world.rowsOf(coordinator)).single.id!;
            await world.decisions.note(
              decisionId,
              version: 1,
              pin: 'A',
              text: 'Too small?',
            );
            for (final reply in ['It grows.', 'To the edge.']) {
              await world.decisions.reply(
                coordinator.token,
                'shell/p1',
                'n1',
                reply,
              );
            }
          });

          Future<bool> marked() async =>
              (await world.rowsOf(coordinator)).single.replyUnseen;

          test(
            'when a device that had drawn n2 last says you saw it, '
            'then its reply is unseen still.',
            () async {
              await world.decisions.seen(decisionId, version: 1, upTo: 2);

              expect(await marked(), isTrue);
            },
          );

          test(
            'when a device that had drawn n3 says you saw it, and one that had drawn n2 last after it, '
            'then no reply is unseen.',
            () async {
              await world.decisions.seen(decisionId, upTo: 3);
              await world.decisions.seen(decisionId, upTo: 2);

              expect(await marked(), isFalse);
            },
          );
        },
      );

      group(
        'Given the page "design", your note n1 on it, and its agent\'s replies n2 and n3,',
        () {
          late DecisionWorld world;
          late Teammate coordinator;
          late int pageId;

          setUp(() async {
            world = await DecisionWorld.start(builder);
            final repository = await gitRepository(name: 'app');
            coordinator = await world.coordinatorInRepository(repository);
            await writeIn(repository, 'design/index.html', '<p>Drawn</p>');
            await world.pages.open(
              coordinator.token,
              file: '$repository/design/index.html',
              topic: 'design',
            );
            pageId = (await world.pageRowsOf(coordinator)).single.id!;
            await world.pages.note(
              pageId,
              version: 1,
              path: '#rules',
              element: 'Rules',
              text: 'Too hard?',
            );
            for (final reply in ['Fair.', 'Softer now.']) {
              await world.pages.reply(coordinator.token, 'design/n1', reply);
            }
          });

          Future<bool> marked() async =>
              (await world.pageRowsOf(coordinator)).single.replyUnseen;

          Future<List<String>?> unread() async =>
              (await world.pageViewing(pageId)).first.unread;

          test(
            'when a device that had drawn n2 last says you saw the page, '
            'then its reply is unseen still.',
            () async {
              await world.pages.seen(pageId, version: 1, upTo: 2);

              expect(await marked(), isTrue);
            },
          );

          test(
            'when a device that had drawn n3 says you saw the page, and one that had drawn n2 last after it, '
            'then no reply is unseen.',
            () async {
              await world.pages.seen(pageId, upTo: 3);
              await world.pages.seen(pageId, upTo: 2);

              expect(await marked(), isFalse);
            },
          );

          test(
            'when a device that had drawn n2 last reads n1\'s thread, '
            'then it\'s unread still.',
            () async {
              await world.pages.read(pageId, 'n1', upTo: 2);

              expect(await unread(), ['n1']);
            },
          );

          test(
            'when a device that had drawn n3 reads n1\'s thread, and one that had drawn n2 last after it, '
            'then it\'s read.',
            () async {
              await world.pages.read(pageId, 'n1', upTo: 3);
              await world.pages.read(pageId, 'n1', upTo: 2);

              expect(await unread(), isEmpty);
            },
          );
        },
      );

      group(
        'Given the review of the branch "picker", seen at its first commit, two more since,',
        () {
          late DecisionWorld world;
          late int pageId;
          late String second;
          late String third;

          setUp(() async {
            world = await DecisionWorld.start(builder);
            final repository = await gitRepository(name: 'app');
            Future<String> commit(String message, int line) => commitChanges(
              repository,
              message,
              branch: 'picker',
              at: '2026-12-27T09:0$line:00Z',
              files: {
                'lib/picker.dart': numberedLines(3, replaced: {line: message}),
              },
            );
            await commit('feat: Draw the picker', 1);
            final chat = await world.coordinatorInRepository(repository);
            pageId = (await world.reviews.openForChat(chat.chatId)).id!;
            final events = await world.reviewViewing(pageId);
            await world.reviews.seen(pageId);
            second = await commit('fix: Name the picker', 2);
            third = await commit('fix: Round the picker', 3);
            await until(
              () => events.any((event) => event.view?.head == third),
              what: 'the review at its latest commit',
            );
          });

          Future<List<String>> since() async =>
              (await world.reviewViewing(pageId)).first.state!.since;

          test(
            'when a device that had drawn it at the second says Seen, '
            'then the third is since your review.',
            () async {
              await world.reviews.seen(pageId, heads: {'': second});

              expect(await since(), [third]);
            },
          );

          test(
            'when a device that had drawn it at the third says Seen, and one that had drawn it at the second after it, '
            'then nothing is since your review.',
            () async {
              await world.reviews.seen(pageId, heads: {'': third});
              await world.reviews.seen(pageId, heads: {'': second});

              expect(await since(), isEmpty);
            },
          );
        },
      );

      test(
        'Given the review of a chat\'s work in "app" and in its worktree app-sled, seen whole, and "fix: Name the picker" since in app and "fix: Steady the sled" in app-sled, '
        'when a device that had drawn app-sled alone says Seen, '
        'then app\'s commit is since your review still.',
        () async {
          final world = await DecisionWorld.start(builder);
          final repository = await gitRepository(name: 'app');
          final sled = '${Directory(repository).parent.path}/app-sled';
          Future<String> commit(String folder, String message, String file) =>
              commitChanges(
                folder,
                message,
                branch: folder == sled ? 'sled' : 'picker',
                at: '2026-12-27T09:00:00Z',
                files: {file: '$message\n'},
              );
          await commit(repository, 'feat: Draw the picker', 'lib/picker.dart');
          await gitIn(
            repository,
            'worktree add -q -b sled $sled main'.split(' '),
          );
          await commit(sled, 'feat: Steer the sled', 'lib/sled.dart');
          final chat = await world.coordinatorInRepository(repository);
          await world.recordFor(chat, [
            for (final file in [
              '$repository/lib/picker.dart',
              '$sled/lib/sled.dart',
            ])
              claudeWrite(
                file,
                cwd: repository,
                at: DateTime.utc(2026, 12, 27, 8),
              ),
          ], session: 'work');
          final pageId = (await world.reviews.openForChat(chat.chatId)).id!;
          final events = await world.reviewViewing(pageId);
          await world.reviews.seen(pageId);
          final named = await commit(
            repository,
            'fix: Name the picker',
            'lib/picker.dart',
          );
          final steadied = await commit(
            sled,
            'fix: Steady the sled',
            'lib/sled.dart',
          );
          await until(
            () => events.any(
              (event) => {
                for (final folder
                    in event.view?.folders ?? <ReviewFolderView>[])
                  folder.head,
              }.containsAll({named, steadied}),
            ),
            what: 'the review with both commits',
          );

          await world.reviews.seen(pageId, heads: {'../app-sled': steadied});

          final state = (await world.reviewViewing(pageId)).first.state!;
          expect(state.since, [named]);
        },
      );

      test(
        'Given the review of a team\'s units S1 and S2, handed in and not seen yet, '
        'when a device that had drawn S1 alone says Seen, '
        'then you looked at S1, and not at S2.',
        () async {
          final (
            :world,
            coordinator: _,
            implementer: _,
            repository: _,
            :page,
            :events,
          ) = await sledTeam(
            builder,
            head: {'README.md': 'Payments\n'},
            units: [
              (
                unit: 'S1',
                title: 'Front brakes',
                patch: {'lib/front.sled': 'fn brake() {\n}\n'},
                findings: null,
              ),
              (
                unit: 'S2',
                title: 'Rear brakes',
                patch: {'lib/rear.sled': 'fn brake() {\n}\n'},
                findings: null,
              ),
            ],
          );
          final drawn = viewOf(
            events,
          ).folders!.singleWhere((folder) => folder.key == 'S1').head;

          final reviews = world.decisions.reviews;
          await reviews.seen(page.id!, heads: {'S1': drawn});

          final state = (await following(world, page.id!)).first.state!;
          expect([for (final each in state.seen!) each.folder], ['S1']);
        },
      );
    },
  );
}
