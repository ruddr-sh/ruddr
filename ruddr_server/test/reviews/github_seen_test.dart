import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/services.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../projects/support/no_projects.dart';
import '../support/sessions.dart';
import '../team/support/team_support.dart' show failureOf;
import 'support/pull_on_github.dart';

/// What you've seen of GitHub's comments on a PR's lines (A763; threads.md, A
/// long thread, at a glance): one time a review, when the newest you had in
/// front of you came, which every device is told and nothing moves back, so
/// that each names the same ones as new to you. To a fake GitHub alone.
void main() {
  withServerpod('GitHub\'s comments you saw', (sessionBuilder, endpoints) {
    final eleven = DateTime.utc(2026, 11, 29, 11);
    final none = DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);

    // Its writes stay, as the server reads and writes at once: none of a test's
    // review is left to the next.
    setUp(() => noProjects(sessionBuilder));

    /// PR acme/rocket-sled#7's review, opened by its agent, with rider's
    /// comment "Why 2?" of 11:00 on lib/sled.dart's line 2.
    Future<PullOnGitHub> pullWithComment() async {
      final pull = await pullOnGitHub(
        sessionBuilder,
        author: 'sled-maker',
        description: 'Softer brakes for the hill.',
        commits: [
          (message: 'feat: Tune the brakes', lines: {2: 'brakes 2'}),
        ],
      );
      RuddrServices.decisions = pull.world.decisions;
      addTearDown(() => RuddrServices.decisions = null);
      pull.threadOn(id: 101, who: 'rider', body: 'Why 2?', line: 2);
      await pull.open();
      return pull;
    }

    /// Up to when the state in [events] last told says you saw them.
    DateTime? seenIn(List<ReviewEvent> events) =>
        events.lastWhere((event) => event.state != null).state!.gitHubSeenAt;

    group(
      'Given a PR\'s review open on your PC, rider\'s comment of 11:00 on lib/sled.dart:2 in it, which you never had in front of you before,',
      () {
        late PullOnGitHub pull;
        late List<ReviewEvent> pc;

        setUp(() async {
          pull = await pullWithComment();
          pc = await pull.readByDevice();
        });

        test('when your phone opens it, '
            'then it is told that you saw none.', () async {
          final phone = await pull.world.reviewViewing(pull.pageId);

          expect(seenIn(phone), none);
        });

        group('when your PC says you saw them up to 11:00,', () {
          late List<ReviewEvent> phone;

          setUp(() async {
            await endpoints.reviews.seenGitHub(
              asOwner(sessionBuilder),
              pull.pageId,
              eleven,
            );
            await until(
              () => seenIn(pc) != none,
              what: 'the PC told what you saw',
            );
            phone = await pull.world.reviewViewing(pull.pageId);
          });

          test('then your PC is told that you saw them up to 11:00.', () {
            expect(seenIn(pc), eleven);
          });

          test('then your phone is, as it opens it.', () {
            expect(seenIn(phone), eleven);
          });
        });

        test(
          'when your PC says you saw them up to 11:00, and your phone says 10:00 after it, '
          'then a device that opens it is told 11:00.',
          () async {
            await endpoints.reviews.seenGitHub(
              asOwner(sessionBuilder),
              pull.pageId,
              eleven,
            );
            await endpoints.reviews.seenGitHub(
              asOwner(sessionBuilder, app: 2),
              pull.pageId,
              DateTime.utc(2026, 11, 29, 10),
            );
            final device = await pull.world.reviewViewing(pull.pageId);

            expect(seenIn(device), eleven);
          },
        );

        group('when an agent\'s process says you saw them up to 11:00,', () {
          late Object? failure;
          late List<ReviewEvent> device;

          setUp(() async {
            failure = await failureOf(
              () => endpoints.reviews.seenGitHub(
                asAgent(sessionBuilder),
                pull.pageId,
                eleven,
              ),
            );
            device = await pull.world.reviewViewing(pull.pageId);
          });

          test('then it\'s refused, as it speaks for you.', () {
            expect(
              failure,
              isA<AgentException>().having(
                (e) => e.kind,
                'kind',
                AgentErrorKind.unauthorized,
              ),
            );
          });

          test('then a device that opens it is told that you saw none.', () {
            expect(seenIn(device), none);
          });
        });
      },
    );

    test(
      'Given a PR\'s review you opened last at 10:30, on a server from before it kept what you saw of GitHub\'s comments, '
      'when the server starts again, and a device opens it, '
      'then it is told that you saw them up to 10:30.',
      () async {
        final opened = DateTime.utc(2026, 11, 29, 10, 30);
        final pull = await pullWithComment();
        await sessionBuilder.build().db.unsafeExecute(
          'UPDATE "review" SET "openedAt" = ${opened.millisecondsSinceEpoch}, '
          '"gitHubSeenAt" = NULL WHERE "pageId" = ${pull.pageId}',
        );
        await pull.world.restart();

        final device = await pull.world.reviewViewing(pull.pageId);

        expect(seenIn(device), opened);
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
