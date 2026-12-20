import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../decisions/support/decision_world.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/review_repos.dart';

/// Commits as they land on a review's branch (S115; review.md, Built in
/// Ruddr): its ref watched, a new head adds an information line to the
/// chat, `Commit <sha> <subject>`, and the review is read again in place,
/// every device told.
void main() {
  withServerpod('A review\'s new head', (sessionBuilder, _) {
    group(
      'Given the review of the branch "picker", one commit beyond main, "feat: Draw the picker" at 9:00, opened at 10:00 on a coordinator\'s chat, the app watching the chat and the review,',
      () {
        late DateTime clock;
        late DecisionWorld world;
        late String repository;
        late String draw;
        late Teammate first;
        late int pageId;
        late List<ChatEvent> chatTold;
        late List<ReviewEvent> reviewTold;

        setUpAll(() async {
          clock = DateTime.utc(2026, 11, 15, 10);
          world = await DecisionWorld.start(
            sessionBuilder,
            now: () => clock,
          );
          repository = await gitRepository(name: 'app');
          draw = await commitChanges(
            repository,
            'feat: Draw the picker',
            branch: 'picker',
            at: '2026-11-15T09:00:00Z',
            files: {'lib/picker.dart': numberedLines(3)},
          );
          first = await world.coordinatorInRepository(repository);
          chatTold = <ChatEvent>[];
          final watch = world.streams.watch(first.chatId).listen(chatTold.add);
          addTearDown(watch.cancel);
          await until(
            () => chatTold.any((event) => event.kind == ChatEventKind.resync),
          );
          pageId = (await world.reviews.openForChat(first.chatId)).id!;
          reviewTold = await world.reviewViewing(pageId);
        });

        group(
          'when a commit "fix: Name the picker" lands on it, seen at 10:30,',
          () {
            late String fix;
            late ChatPage chat;

            setUpAll(() async {
              clock = DateTime.utc(2026, 11, 15, 10, 30);
              fix = await commitChanges(
                repository,
                'fix: Name the picker',
                branch: 'picker',
                at: '2026-11-15T10:20:00Z',
                files: {
                  'lib/picker.dart': numberedLines(3, replaced: {2: 'named 2'}),
                },
              );
              bool toldLine() => chatTold.any(
                (event) => (event.items ?? const <ChatItem>[]).any(
                  (item) => item.pageEntry?.kind == PageEntryKind.commit,
                ),
              );
              // Its add may show first as not committed (S130), its index
              // followed: the head read last is the commit's.
              await until(
                () =>
                    toldLine() &&
                    reviewTold.any(
                      (event) =>
                          event.kind == ReviewEventKind.head &&
                          event.view!.head == fix,
                    ),
              );
              chat = await world.streams.page(first.chatId);
            });

            test(
              'then the app watching the chat is told its line at 10:30, naming the commit and its subject.',
              () {
                expect(
                  [
                    for (final event in chatTold)
                      for (final item in event.items ?? const <ChatItem>[])
                        if (item.pageEntry?.kind == PageEntryKind.commit)
                          (
                            item.id,
                            item.kind,
                            item.at.toUtc(),
                            item.pageEntry!.address,
                            item.pageEntry!.text,
                          ),
                  ],
                  [
                    (
                      'page:$pageId:commit',
                      ChatItemKind.pageLine,
                      DateTime.utc(2026, 11, 15, 10, 30),
                      fix,
                      'fix: Name the picker',
                    ),
                  ],
                );
              },
            );

            test(
              'then the chat holds the review\'s card at 10:00, then the commit\'s line.',
              () {
                expect(
                  [
                    for (final item in chat.items)
                      (item.id, item.kind, item.at.toUtc()),
                  ],
                  [
                    (
                      'page:$pageId',
                      ChatItemKind.pageCard,
                      DateTime.utc(2026, 11, 15, 10),
                    ),
                    (
                      'page:$pageId:commit',
                      ChatItemKind.pageLine,
                      DateTime.utc(2026, 11, 15, 10, 30),
                    ),
                  ],
                );
              },
            );

            test(
              'then the app reading the review is told it read again at its new head, its commits both.',
              () {
                final head = reviewTold.lastWhere(
                  (event) => event.kind == ReviewEventKind.head,
                );

                expect(
                  [
                    head.view!.head,
                    [for (final commit in head.view!.commits) commit.sha],
                  ],
                  [
                    fix,
                    [draw, fix],
                  ],
                );
              },
            );
          },
        );
      },
    );

    group(
      'Given the review of the branch "picker", one commit beyond main, "feat: Draw the picker", opened on a coordinator\'s chat,',
      () {
        late DecisionWorld world;
        late String repository;
        late Teammate first;
        late int pageId;

        setUp(() async {
          world = await DecisionWorld.start(
            sessionBuilder,
          );
          repository = await gitRepository(name: 'app');
          await commitChanges(
            repository,
            'feat: Draw the picker',
            branch: 'picker',
            at: '2026-11-15T09:00:00Z',
            files: {'lib/picker.dart': numberedLines(3)},
          );
          first = await world.coordinatorInRepository(repository);
          pageId = (await world.reviews.openForChat(first.chatId)).id!;
        });

        test(
          'when a commit "fix: Name the picker" lands while the server is stopped, and it starts again, '
          'then the chat holds the commit\'s line.',
          () async {
            await world.decisions.close();
            final fix = await commitChanges(
              repository,
              'fix: Name the picker',
              branch: 'picker',
              at: '2026-11-15T10:00:00Z',
              files: {
                'lib/picker.dart': numberedLines(3, replaced: {2: 'named 2'}),
              },
            );
            await world.restart();
            // The page's thread as the server holds it (S527), which its
            // file's write comes just before.
            final told = await world.pageViewing(pageId);
            await until(
              () => told.any(
                (event) => [
                  ...?event.thread,
                  ?event.entry,
                ].any((entry) => entry.kind == PageEntryKind.commit),
              ),
              what:
                  'the review\'s page to hold the commit, as the server holds it',
            );
            final chat = await world.streams.page(first.chatId);

            expect(
              [
                for (final item in chat.items)
                  if (item.pageEntry?.kind == PageEntryKind.commit)
                    (item.id, item.pageEntry!.address, item.pageEntry!.text),
              ],
              [('page:$pageId:commit', fix, 'fix: Name the picker')],
            );
          },
        );
      },
    );

    group(
      'Given the review of the branch "picker", two commits beyond main, "feat: Draw the picker", adding lib/picker.dart, then "feat: Draw the list", adding lib/list.dart, read by the app,',
      () {
        late DecisionWorld world;
        late String repository;
        late String draw;
        late String list;
        late Teammate first;
        late List<ReviewEvent> events;

        setUp(() async {
          world = await DecisionWorld.start(
            sessionBuilder,
          );
          repository = await gitRepository(name: 'app');
          draw = await commitChanges(
            repository,
            'feat: Draw the picker',
            branch: 'picker',
            at: '2026-11-15T09:00:00Z',
            files: {'lib/picker.dart': numberedLines(3)},
          );
          list = await commitChanges(
            repository,
            'feat: Draw the list',
            branch: 'picker',
            at: '2026-11-15T09:30:00Z',
            files: {'lib/list.dart': numberedLines(2)},
          );
          first = await world.coordinatorInRepository(repository);
          final pageId = (await world.reviews.openForChat(first.chatId)).id!;
          events = await world.reviewViewing(pageId);
        });

        test(
          'when main takes its first commit, the branch\'s head staying, '
          'then the app is told the review read again from that commit, with the second\'s file and commit alone, and the chat holds no commit\'s line.',
          () async {
            await gitIn(repository, ['branch', '-f', 'main', draw]);
            await until(
              () => events.any(
                (event) =>
                    event.kind == ReviewEventKind.head &&
                    event.view!.base == draw,
              ),
            );
            final view = events
                .lastWhere((event) => event.kind == ReviewEventKind.head)
                .view!;
            final chat = await world.streams.page(first.chatId);

            expect(
              [
                view.head,
                [for (final file in view.files) file.path],
                [for (final commit in view.commits) commit.sha],
                [
                  for (final item in chat.items)
                    if (item.pageEntry?.kind == PageEntryKind.commit) item.id,
                ],
              ],
              [
                list,
                ['lib/list.dart'],
                [list],
                isEmpty,
              ],
            );
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
