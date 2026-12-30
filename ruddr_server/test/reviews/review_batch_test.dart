import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../decisions/support/decision_world.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/git_processes.dart';
import 'support/review_repos.dart';

/// A review reads its repository's objects through a few long-lived gits
/// (S205): the `git cat-file --batch` its follow holds, each started again
/// and asked again once when it ends as it reads, and ended once no review
/// follows the repository, so none is left running.
void main() {
  withServerpod('A review\'s batch', (sessionBuilder, _) {
    group(
      'Given the review of the branch "bleed", whose commit "feat: Bleed the brakes" makes lib/sled.sled "slow 2" rather than "slow 1" and adds data.txt, 300,000 bytes long, followed, '
      'and its repository\'s objects read through git cat-file --batch, the next read of lib/sled.sled\'s text held as a batch reads it,',
      () {
        late HeldGit git;
        late DecisionWorld world;
        late String repository;
        late int pageId;
        late ReviewView view;

        setUpAll(() async {
          git = await HeldGit.make();
          world = await DecisionWorld.start(
            sessionBuilder,
            git: git.git,
            gitEnvironment: git.environment,
          );
          repository = await gitRepository(name: 'sled');
          await commitChanges(
            repository,
            'chore: Lay the sled out',
            branch: 'main',
            at: '2026-11-15T08:00:00Z',
            files: {'lib/sled.sled': 'slow 1\n'},
          );
          await commitChanges(
            repository,
            'feat: Bleed the brakes',
            branch: 'bleed',
            at: '2026-11-15T09:00:00Z',
            files: {
              'lib/sled.sled': 'slow 2\n',
              'data.txt': _long,
            },
          );
          final chat = await world.coordinatorInRepository(repository);
          pageId = (await world.reviews.openForChat(chat.chatId)).id!;
          view = (await untilDone(
            world.reviews.get(pageId).first,
            'the read of the review',
          )).view!;
          await git.holdLast(_fileOf(view, 'lib/sled.sled').newBlob!);
        });

        group(
          'when the app asks for the texts of lib/sled.sled and data.txt at its head, and the batch is killed as that read waits,',
          () {
            late List<int> killed;
            late List<(String, String)> texts;
            late List<int> after;

            setUpAll(() async {
              final reading = world.reviews.texts(pageId, [
                _fileOf(view, 'lib/sled.sled').newBlob!,
                _fileOf(view, 'data.txt').newBlob!,
              ]);
              await until(() => git.held, what: 'the read of lib/sled.sled');
              // The batch that holds it: its git, and the script's shells.
              killed = batchesReading(repository);
              addTearDown(() => _killIfBatches(killed, repository));
              for (final pid in killed) {
                Process.killPid(pid, ProcessSignal.sigkill);
              }
              texts = [
                for (final text in await reading) (text.blob, text.text),
              ];
              after = batchesReading(repository);
            });

            test(
              'then the texts are those the commit holds, data.txt\'s whole.',
              () {
                expect(texts, [
                  (_fileOf(view, 'lib/sled.sled').newBlob!, 'slow 2\n'),
                  (_fileOf(view, 'data.txt').newBlob!, _long),
                ]);
              },
            );

            test(
              'then its repository\'s objects are read through a batch started again, the killed one gone.',
              () {
                expect(
                  [after.isNotEmpty, after.where(killed.contains)],
                  [true, isEmpty],
                );
              },
            );
          },
        );
      },
    );

    group(
      'Given the review of the branch "bleed", whose commit "feat: Bleed the brakes" makes lib/sled.sled "slow 2" rather than "slow 1" and adds lib/brake.sled, followed, '
      'and its repository\'s batches grown to two, lib/brake.sled\'s text read while a read of lib/sled.sled\'s held the first,',
      () {
        late HeldGit git;
        late DecisionWorld world;
        late String repository;
        late Teammate chat;
        late int started;

        setUpAll(() async {
          git = await HeldGit.make();
          world = await DecisionWorld.start(
            sessionBuilder,
            git: git.git,
            gitEnvironment: git.environment,
          );
          repository = await gitRepository(name: 'sled');
          await commitChanges(
            repository,
            'chore: Lay the sled out',
            branch: 'main',
            at: '2026-11-15T08:00:00Z',
            files: {'lib/sled.sled': 'slow 1\n'},
          );
          await commitChanges(
            repository,
            'feat: Bleed the brakes',
            branch: 'bleed',
            at: '2026-11-15T09:00:00Z',
            files: {'lib/sled.sled': 'slow 2\n', 'lib/brake.sled': 'firm\n'},
          );
          chat = await world.coordinatorInRepository(repository);
          final pageId = (await world.reviews.openForChat(chat.chatId)).id!;
          final view = (await untilDone(
            world.reviews.get(pageId).first,
            'the read of the review',
          )).view!;
          await git.holdLast(_fileOf(view, 'lib/sled.sled').newBlob!);
          final holding = world.reviews.texts(pageId, [
            _fileOf(view, 'lib/sled.sled').newBlob!,
          ]);
          await until(() => git.held, what: 'the read of lib/sled.sled');
          await world.reviews.texts(pageId, [
            _fileOf(view, 'lib/brake.sled').newBlob!,
          ]);
          await git.release();
          await holding;
          started = await git.batchesStarted();
        });

        group('when its agent drops it,', () {
          late List<GitProcess> left;

          setUpAll(() async {
            await world.pages.drop(chat.token, topic: 'review-bleed');
            await until(
              () => gitsReading(repository).isEmpty,
              what: 'its gits to end',
            );
            left = gitsReading(repository);
          });

          test(
            'then no git reads its repository any more, each batch that ran while it was followed gone.',
            () {
              expect([started, left], [greaterThanOrEqualTo(2), isEmpty]);
            },
          );
        });
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}

/// A text longer than what a batch's output holds at first, its lines
/// numbered.
final _long = [
  for (var line = 0; line < 30000; line++) '${'$line'.padLeft(9, '0')}\n',
].join();

/// [view]'s file at [path].
ReviewFile _fileOf(ReviewView view, String path) =>
    view.files.singleWhere((file) => file.path == path);

/// Ends each of [pids] still among [repository]'s batches, as a test that
/// failed before it killed them leaves them.
void _killIfBatches(List<int> pids, String repository) {
  for (final pid in batchesReading(repository)) {
    if (pids.contains(pid)) Process.killPid(pid, ProcessSignal.sigkill);
  }
}
