import 'dart:async';
import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../integration/test_tools/serverpod_test_tools.dart';
import '../reviews/support/review_repos.dart';
import '../hc/support/waits.dart';
import '../support/executables.dart' show writeExecutable;
import '../support/scratch_files.dart' show takeAway;
import '../team/support/team_support.dart';
import 'support/model_world.dart';
import 'support/noting_git.dart';

/// A review's card is part of the review (chat-open/p1 A; chat.md, *It opens
/// on its items, and each card's record comes on its own*): worked out as
/// each push is read and kept with the review, so every chat that points at
/// it reads it with no git, and is told it again only when it changes. A
/// local branch's review moves to the chat that opens it, so ten chats that
/// opened one each point at it, the nine it left by its move's line.
void main() {
  withServerpod(
    'A review\'s card in the chats that point at it',
    (sessionBuilder, _) {
      /// Commits [message] over picker in [repository], at [minute] past
      /// nine, writing [files], then moves picker to it, so its review,
      /// picker checked out nowhere, sees one push, its ref's (mechanics
      /// only).
      Future<void> pushOnPicker(
        String repository,
        String message, {
        required int minute,
        required Map<String, String> files,
      }) async {
        await gitIn(repository, ['checkout', '-q', '--detach', 'picker']);
        await commitChanges(
          repository,
          message,
          branch: 'pushed',
          at: '2026-11-15T09:${'$minute'.padLeft(2, '0')}:00Z',
          files: files,
        );
        await gitIn(repository, ['checkout', '-q', '--detach']);
        await gitIn(repository, ['branch', '-f', 'picker', 'pushed']);
      }

      /// The files and the commits the card of the one page [model] holds
      /// counts.
      (int, int)? countsIn(ChatModel model) =>
          switch (model.pages.single.review) {
            final card? => (card.files, card.commits),
            null => null,
          };

      group(
        'Given ten coordinators in app, and the review of its branch picker, whose one commit "feat: Draw the picker" writes lib/picker.dart, checked out nowhere, opened from each in turn and read once,',
        () {
          late NotingGit git;
          late ModelWorld world;
          late String repository;
          late List<int> chats;
          late int pageId;

          setUp(() async {
            git = await NotingGit.make();
            world = await ModelWorld.start(sessionBuilder, git: git.path);
            repository = await gitRepository(name: 'app');
            await commitChanges(
              repository,
              'feat: Draw the picker',
              branch: 'picker',
              at: '2026-11-15T09:00:00Z',
              files: {'lib/picker.dart': numberedLines(3)},
            );
            await gitIn(repository, ['checkout', '-q', '--detach']);
            final first = await world.world.coordinatorInRepository(repository);
            final coordinators = [
              first,
              for (var beside = 1; beside < 10; beside++)
                await world.world.coordinatorBeside(first),
            ];
            for (final coordinator in coordinators) {
              await world.world.reviews.openFor(
                coordinator.token,
                null,
                cwd: repository,
                branch: 'picker',
              );
            }
            chats = [for (final each in coordinators) each.chatId];
            pageId = (await world.world.pageRowsOf(first)).single.id!;
            await world.world.reviews.cardOf(pageId);
          });

          group(
            'when the server starts again, its git failing each call it notes, and a device opens its stream,',
            () {
              late List<ChatModel> models;
              late List<String> listings;

              setUp(() async {
                await world.close();
                final failing = await Directory.systemTemp.createTemp('git.');
                addTearDown(() => takeAway(failing));
                final calls = File('${failing.path}/calls');
                final git = writeExecutable(
                  '${failing.path}/git',
                  '#!/bin/sh\n'
                      'printf \'%s\\n\' "\$*" >> \'${calls.path}\'\n'
                      'exit 1\n',
                );
                final again = await ModelWorld.start(
                  sessionBuilder,
                  after: world,
                  git: git.path,
                );
                final stream = again.watch();
                models = [
                  for (final chatId in chats) await stream.modelOf(chatId),
                ];
                // Behind what the review reads as it's followed again.
                await again.world.reviews.opened(pageId);
                listings = [
                  if (calls.existsSync())
                    for (final call in calls.readAsLinesSync())
                      if (call.contains('--numstat')) call,
                ];
              });

              test(
                'then each of the ten chats\' models holds the review\'s card, with its one file and its one commit.',
                () {
                  expect(
                    [for (final model in models) countsIn(model)],
                    List.filled(10, (1, 1)),
                  );
                },
              );

              test('then git is asked to list none of its files.', () {
                expect(listings, isEmpty);
              });
            },
          );

          /// Commits [message] on picker, writing [files], until git is asked to
          /// list the push's files, which it answers once the test ends
          /// (mechanics only).
          Future<void> pushStillRead(
            String message, {
            required Map<String, String> files,
          }) async {
            final before = git.noted.length;
            await git.hold('--numstat');
            addTearDown(git.open);
            await pushOnPicker(repository, message, minute: 10, files: files);
            await until(
              () => git.noted
                  .skip(before)
                  .any((call) => call.contains('--numstat')),
              what: 'git asked to list the push\'s files',
            );
          }

          group(
            'when picker takes "feat: Steer the picker", which adds lib/steer.dart, the server stops as git still lists its files, and it starts again, a device opening its stream,',
            () {
              late ModelStream stream;

              setUp(() async {
                await pushStillRead(
                  'feat: Steer the picker',
                  files: {'lib/steer.dart': numberedLines(2)},
                );
                await world.close();
                final again = await ModelWorld.start(
                  sessionBuilder,
                  after: world,
                );
                stream = again.watch();
                await stream.until(
                  (_) => chats.every(
                    (chatId) => _cardsTold(
                      stream,
                      chatId,
                    ).any((card) => card?.files == 2),
                  ),
                  what: 'each chat told the card with two files',
                );
              });

              test(
                'then each of the ten chats ends with the review\'s card of two files and two commits.',
                () {
                  expect(
                    [
                      for (final chatId in chats)
                        if (_cardsTold(stream, chatId).last case final card)
                          (card?.files, card?.commits),
                    ],
                    List.filled(10, (2, 2)),
                  );
                },
              );
            },
          );

          group(
            'when picker takes "feat: Steer the picker", git still listing its files as a device opens its stream,',
            () {
              late List<ChatModel> models;

              setUp(() async {
                await pushStillRead(
                  'feat: Steer the picker',
                  files: {'lib/steer.dart': numberedLines(2)},
                );
                final stream = world.watch();
                models = [
                  for (final chatId in chats) await stream.modelOf(chatId),
                ];
              });

              test(
                'then each of the ten chats\' models holds the review\'s card as it was before, with one file and one commit.',
                () {
                  expect(
                    [for (final model in models) countsIn(model)],
                    List.filled(10, (1, 1)),
                  );
                },
              );
            },
          );

          group('and a device following the ten chats\' models,', () {
            late ModelStream stream;

            setUp(() async {
              stream = world.watch();
              for (final chatId in chats) {
                await stream.modelOf(chatId);
              }
            });

            /// Each time [stream] told chat [chatId] the review's page after
            /// its model: the files and the commits its card counts, and its
            /// thread's last entry's kind.
            List<(int?, int?, PageEntryKind?)> toldOf(int chatId) => [
              for (final event in stream.after(chatId))
                if (event.page case final page?)
                  (
                    page.review?.files,
                    page.review?.commits,
                    page.thread.lastOrNull?.kind,
                  ),
            ];

            /// Watches the device for as long as a test watches for what
            /// must not happen ([absentFor]), or till a chat was told the
            /// review's page more than [times] times since its model
            /// (mechanics only).
            Future<void> watchPast(int times) async {
              try {
                await until(
                  () => chats.any((chatId) => toldOf(chatId).length > times),
                  within: absentFor,
                  what: 'a chat told the page more than $times times',
                );
              } on TimeoutException {
                // Told no more.
              }
            }

            group(
              'when picker takes "feat: Steer the picker", which adds lib/steer.dart,',
              () {
                setUp(() async {
                  await pushOnPicker(
                    repository,
                    'feat: Steer the picker',
                    minute: 10,
                    files: {'lib/steer.dart': numberedLines(2)},
                  );
                  await stream.until(
                    (_) => chats.every(
                      (chatId) => toldOf(
                        chatId,
                      ).any((told) => told.$1 == 2 && told.$2 == 2),
                    ),
                    what: 'each chat told the card with two files',
                  );
                  await watchPast(1);
                });

                test(
                  'then each of the ten chats is told the review\'s page once, with the commit\'s line and its card of two files and two commits.',
                  () {
                    expect(
                      [for (final chatId in chats) toldOf(chatId)],
                      List.filled(10, [(2, 2, PageEntryKind.commit)]),
                    );
                  },
                );
              },
            );

            group('when you mark lib/picker.dart reviewed,', () {
              setUp(() async {
                await world.world.reviews.markFile(
                  pageId,
                  'lib/picker.dart',
                  marked: true,
                );
                await watchPast(0);
              });

              test(
                'then none of the ten chats is told the review\'s page again.',
                () {
                  expect(
                    [for (final chatId in chats) toldOf(chatId)],
                    List.filled(10, isEmpty),
                  );
                },
              );
            });
          });
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}

/// The cards [stream] told chat [chatId] of the review's page, in order, its
/// model's records among them.
List<ChatReview?> _cardsTold(ModelStream stream, int chatId) => [
  for (final event in stream.events)
    if (event.chatId == chatId)
      if (event.page case final page?) page.review,
];
