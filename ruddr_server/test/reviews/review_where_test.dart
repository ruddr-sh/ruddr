import 'dart:convert';
import 'dart:io';

import 'package:ruddr_client/ruddr_client.dart' as app;
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:serverpod/serverpod.dart'
    show MethodStreamMessage, UuidValue, WebSocketMessage;
import 'package:test/test.dart';

import '../decisions/support/decision_world.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/review_repos.dart';
import 'support/review_view_before_s184.dart' as before;
import 'support/sled_reviews.dart';
import 'support/work_records.dart';

/// Where a review's code lives (S184; review.md, Open in VS Code): the
/// folder its files' paths run from, in full, a chat's the one it started
/// in, and the WSL distro the server runs in, so that the app opens a
/// file there; neither for a review whose folder is gone from disk, as a
/// worktree removed once its work is done.
void main() {
  withServerpod('Where a review\'s code lives', (sessionBuilder, _) {
    /// [event] as `reviews.get` sends it to a device, its stream's message.
    String sent(ReviewEvent event) => MethodStreamMessage.buildMessage(
      endpoint: 'reviews',
      method: 'get',
      connectionId: UuidValue.fromString(
        '00000000-0000-4000-8000-000000000001',
      ),
      object: event,
      serializationManager: Protocol(),
    );

    /// The view of [message] as the app decodes it.
    app.ReviewView decoded(String message) {
      final received =
          WebSocketMessage.fromJsonString(message, app.Protocol())
              as MethodStreamMessage;
      return (received.object as app.ReviewEvent).view!;
    }

    /// The view of [message] as it is on the wire: Serverpod's stream
    /// message, `{"type": …, "data": {…, "o": {"className": "ReviewEvent",
    /// "data": <its event>}}}`.
    Map<String, dynamic> wireViewOf(String message) {
      final json = jsonDecode(message) as Map<String, dynamic>;
      final object = (json['data'] as Map<String, dynamic>)['o'] as Map;
      return (object['data'] as Map<String, dynamic>)['view']
          as Map<String, dynamic>;
    }

    group(
      'Given the review of chat "sled"\'s branch "brakes", whose one commit "feat: Tune the brakes" changes lib/sled.dart, its server in WSL distro "Ubuntu-24.04",',
      () {
        late DecisionWorld world;
        late ({int pageId, String repository}) review;

        setUp(() async {
          world = await DecisionWorld.start(
            sessionBuilder,
            wslDistro: 'Ubuntu-24.04',
          );
          review = await branchReview(
            world,
            branch: 'brakes',
            message: 'feat: Tune the brakes',
            base: {'lib/sled.dart': 'brake 1\n'},
            head: {'lib/sled.dart': 'brake 2\n'},
          );
        });

        test(
          'when the app opens it, '
          'then it decodes off the wire the folder the chat started in, in full, and "Ubuntu-24.04".',
          () async {
            final message = sent(await world.reviews.get(review.pageId).first);

            final view = decoded(message);
            expect(
              (view.path, view.wslDistro),
              (
                review.repository,
                'Ubuntu-24.04',
              ),
            );
          },
        );

        test(
          'when "fix: Ease the brakes" lands on "brakes" while the app follows it, '
          'then the new head\'s view decodes off the wire the folder and "Ubuntu-24.04" too.',
          () async {
            final told = await world.reviewViewing(review.pageId);
            final fix = await commitChanges(
              review.repository,
              'fix: Ease the brakes',
              branch: 'brakes',
              at: '2026-11-15T10:00:00Z',
              files: {'lib/sled.dart': 'brake 3\n'},
            );
            bool atFix(ReviewEvent event) =>
                event.kind == ReviewEventKind.head && event.view!.head == fix;
            await until(() => told.any(atFix));
            final message = sent(told.lastWhere(atFix));

            final view = decoded(message);
            expect(
              (view.path, view.wslDistro),
              (
                review.repository,
                'Ubuntu-24.04',
              ),
            );
          },
        );

        test(
          'when an app before S184 opens it, '
          'then it decodes the same message, its file lib/sled.dart and its commit "feat: Tune the brakes".',
          () async {
            final message = sent(await world.reviews.get(review.pageId).first);

            final view = before.ReviewView.fromJson(wireViewOf(message));
            expect(
              [
                for (final file in view.files) file.path,
                for (final commit in view.commits) commit.subject,
              ],
              ['lib/sled.dart', 'feat: Tune the brakes'],
            );
          },
        );
      },
    );

    group(
      'Given the review of a chat started in worktree "app-start", its one change, lib/picker.dart, written in checkout "app" beside it, opened once by the app, its server in WSL distro "Ubuntu-24.04",',
      () {
        late DecisionWorld world;
        late String repository;
        late String start;
        late int pageId;

        setUp(() async {
          world = await DecisionWorld.start(
            sessionBuilder,
            wslDistro: 'Ubuntu-24.04',
          );
          repository = await gitRepository(name: 'app');
          start = '${Directory(repository).parent.path}/app-start';
          await gitIn(repository, [
            'worktree',
            'add',
            '-b',
            'start',
            start,
            'main',
          ]);
          await commitChanges(
            repository,
            'feat: Draw the picker',
            branch: 'picker',
            at: '2026-11-15T09:00:00Z',
            files: {'lib/picker.dart': numberedLines(3)},
          );
          final chat = await world.coordinatorInRepository(start);
          await world.recordFor(chat, [
            claudeWrite(
              '$repository/lib/picker.dart',
              cwd: repository,
              at: DateTime.utc(2026, 11, 15, 8, 50),
            ),
          ], session: 'work-picker');
          pageId = (await world.reviews.openForChat(chat.chatId)).id!;
          await untilDone(
            world.reviews.get(pageId).first,
            'the read of the review',
          );
        });

        test(
          'when the app opens it again, '
          'then it decodes off the wire "app-start", in full, and "Ubuntu-24.04".',
          () async {
            final message = sent(await world.reviews.get(pageId).first);

            final view = decoded(message);
            expect((view.path, view.wslDistro), (start, 'Ubuntu-24.04'));
          },
        );

        test(
          'when "app-start" is removed with `git worktree remove` and the app opens the review again, '
          'then its wire carries no folder and no distro, as a server before S184 sent it, and still its file.',
          () async {
            await gitIn(repository, ['worktree', 'remove', start]);
            final message = sent(await world.reviews.get(pageId).first);

            final wire = wireViewOf(message);
            final view = decoded(message);
            expect(
              [
                wire.containsKey('path'),
                wire.containsKey('wslDistro'),
                view.path,
                view.wslDistro,
                for (final file in view.files) file.path,
              ],
              [false, false, null, null, '../app/lib/picker.dart'],
            );
          },
        );
      },
    );

    test(
      'Given the review of chat "sled"\'s branch "brakes", one commit beyond main, its server outside WSL, '
      'when the app opens it, '
      'then it decodes off the wire the folder the chat started in, in full, and no distro.',
      () async {
        final world = await DecisionWorld.start(sessionBuilder);
        final review = await branchReview(
          world,
          branch: 'brakes',
          message: 'feat: Tune the brakes',
          base: {'lib/sled.dart': 'brake 1\n'},
          head: {'lib/sled.dart': 'brake 2\n'},
        );

        final message = sent(await world.reviews.get(review.pageId).first);

        final view = decoded(message);
        expect((view.path, view.wslDistro), (review.repository, null));
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
