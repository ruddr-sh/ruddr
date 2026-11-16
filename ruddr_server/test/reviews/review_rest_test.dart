import 'dart:async';
import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/languages/languages.dart';
import 'package:test/test.dart';

import '../decisions/support/decision_world.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../languages/support/fake_languages.dart';
import '../team/support/team_support.dart';
import 'support/review_repos.dart';

/// A review's language servers rest with it and its chat (S116; review.md,
/// Built in Ruddr; SPEC §27, D15): stopped, by their pids, as its chat
/// pauses, the app closes it or its agent drops it, and started again at
/// the next need. Here the
/// language is sled, served by the tests' fake server, which logs its
/// starts and exits.
void main() {
  withServerpod('A review\'s servers at rest', (sessionBuilder, _) {
    late Directory scratch;
    late String log;
    late DecisionWorld world;
    late Teammate first;
    late int pageId;
    late StreamSubscription<ReviewEvent> viewing;
    late int pid;

    /// The world, its decisions following the chats as the server's do,
    /// and the review of the branch "bleed", whose commit makes "slow" in
    /// lib/sled.sled return "bled" rather than 1, the app [viewing] it, its
    /// code told, read by the server whose pid is [pid].
    Future<void> reviewRead() async {
      scratch = await Directory.systemTemp.createTemp('sled.');
      addTearDown(() => scratch.delete(recursive: true));
      log = '${scratch.path}/server.log';
      world = await DecisionWorld.start(
        sessionBuilder,
        hold: Duration.zero,
        typesNotes: true,
        languages: Languages([sledLanguage(log)]),
      );
      final repository = await gitRepository(name: 'sled');
      await commitChanges(
        repository,
        'chore: Lay the sled out',
        branch: 'main',
        at: '2026-11-15T08:00:00Z',
        files: {'lib/sled.sled': 'fn slow(grip) {\n  return 1\n}\n'},
      );
      await commitChanges(
        repository,
        'feat: Bleed the brakes',
        branch: 'bleed',
        at: '2026-11-15T09:00:00Z',
        files: {'lib/sled.sled': 'fn slow(grip) {\n  return "bled"\n}\n'},
      );
      first = await world.coordinatorInRepository(repository);
      pageId = (await world.reviews.openForChat(first.chatId)).id!;
      final events = <ReviewEvent>[];
      viewing = world.reviews.get(pageId).listen(events.add);
      addTearDown(() => viewing.cancel());
      await until(
        () => events.any((event) => event.kind == ReviewEventKind.code),
        within: const Duration(seconds: 30),
      );
      pid = int.parse(
        serverLines(
          log,
        ).firstWhere((line) => line.startsWith('start ')).split(' ')[1],
      );
    }

    group(
      'Given the review of the branch of a chat, its code read by sled\'s server,',
      () {
        setUp(reviewRead);

        test(
          'when its chat pauses, '
          'then its server is told to exit, by its pid, and ends.',
          () async {
            await world.pause(first, session: 's116-paused');
            await until(() => !runs(pid), within: const Duration(seconds: 30));

            expect(serverLines(log).last, 'exit $pid');
          },
        );

        test(
          'when the app closes it, '
          'then its server is told to exit, by its pid, and ends.',
          () async {
            await viewing.cancel();
            await until(() => !runs(pid), within: const Duration(seconds: 30));

            expect(serverLines(log).last, 'exit $pid');
          },
        );

        test(
          'when its agent drops it, '
          'then the folder its base was read from, in the server\'s data directory, goes.',
          () async {
            final bases = Directory('${world.directory}/reviews/bases/$pageId');
            final had = bases.existsSync();
            await world.pages.drop(first.token, topic: 'review-bleed');
            await until(
              () => !bases.existsSync(),
              within: const Duration(seconds: 30),
            );

            expect((had, bases.existsSync()), (true, false));
          },
        );

        test(
          'when its agent drops it, '
          'then its server is told to exit, by its pid, and ends.',
          () async {
            await world.pages.drop(first.token, topic: 'review-bleed');
            await until(() => !runs(pid), within: const Duration(seconds: 30));

            expect(serverLines(log).last, 'exit $pid');
          },
        );
      },
    );

    group(
      'Given the review of the branch of a chat, its code read by sled\'s server, its chat paused since and its server ended,',
      () {
        setUpAll(() async {
          await reviewRead();
          await world.pause(first, session: 's116-paused');
          await until(() => !runs(pid), within: const Duration(seconds: 30));
        });

        group('when the app asks for a hover on "slow" at the head,', () {
          late String? hover;

          setUpAll(() async {
            hover = await world.reviews.hover(
              pageId,
              'lib/sled.sled',
              ReviewSide.head,
              1,
              4,
            );
          });

          test('then it is the server\'s Markdown.', () {
            expect(hover, '```sled\nfn slow\n```');
          });

          test('then a server of its own started again for it.', () {
            expect(
              [
                for (final line in serverLines(log))
                  if (line.startsWith('start ')) line.split(' ')[1],
              ],
              ['$pid', isNot('$pid')],
            );
          });
        });
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
