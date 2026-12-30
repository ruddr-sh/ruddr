import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/github/pull_facts.dart' show dependabot;
import 'package:ruddr_server/src/languages/languages.dart';
import 'package:test/test.dart';

import '../github/support/harbor_pulls.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../languages/support/fake_languages.dart' show runs;
import '../projects/support/no_projects.dart';
import '../team/support/team_support.dart';
import 'support/mooring_review.dart' show mooringUrl;
import 'support/plugged_sled.dart';
import 'support/sled_packages.dart'
    show comingIn, filesIn, openAndDropElsewhere;

/// Whose code this PC runs anything of (S961; github.md, *Whose code your PC
/// prepares*; their-code/p1 A): a pull request from somebody you don't work
/// with is read with git alone, until you press Prepare on it. On made-up PR
/// #11 of harbor-dev/harbor, or of juno/skiff, which no project is on, on a
/// fake GitHub signed in as sam, over real repositories, in a language whose
/// tools run what the code brings.
void main() {
  withServerpod('A pull request\'s code', (sessionBuilder, _) {
    const pier = 'pier/pier.sled';
    const elsewhere = 'juno/skiff';

    late PluggedSled sled;

    setUp(() async {
      sled = await PluggedSled.make();
      // Each test's #11 is a new one: none prepared by a press in another, nor
      // any project left that stands on its repository.
      await noProjects(sessionBuilder);
      await PullRequestPrepared.db.deleteWhere(
        sessionBuilder.build(),
        where: (t) => t.id > 0,
      );
    });

    /// A package [name], whose preparing runs a plugin that leaves its name.
    Map<String, String> package(String name) => {
      '$name/sled.yaml': 'name: $name\n',
      '$name/plugin.sh': sled.leaving(name),
      '$name/$name.sled': 'fn moor() {\n  return 2\n}\n',
    };

    /// harbor, with PR #11 open on [repository], its own unless given, by
    /// [author], who is [association] there by GitHub's word, its branch in
    /// [fork], the repository itself unless given, whose one commit writes
    /// [writes]; the server reading it again every [pullEvery].
    Future<HarborPulls> harborWith({
      String repository = HarborPulls.repository,
      required String author,
      required String association,
      String? fork,
      required Map<String, String> writes,
      Duration pullEvery = const Duration(hours: 1),
    }) async {
      final harbor = await harborPulls(
        sessionBuilder,
        languages: Languages([sled.language]),
        pullEvery: pullEvery,
      );
      await harbor.put(
        [
          HarborPull(
            11,
            title: 'Moor at the pier',
            author: author,
            association: association,
            fork: fork,
            at: DateTime.utc(2026, 12, 9, 9),
            writes: {'.gitignore': '.sled/\n', ...writes},
          ),
        ],
        updated: DateTime.utc(2026, 12, 9, 10),
        repository: repository,
      );
      return harbor;
    }

    /// Waits until [events] say that nothing more of the review comes by
    /// itself.
    Future<void> allCame(List<ReviewEvent> events) => until(
      () => comingIn(events)?.step == ReviewComingStep.ready,
      what: 'all of the review\'s code',
    );

    /// What a device that reads the review on page [pageId] is told, once
    /// nothing more comes by itself.
    Future<({int pageId, List<ReviewEvent> events})> readOn(
      HarborPulls harbor,
      int pageId,
    ) async {
      final events = await harbor.world.reviewViewing(
        pageId,
        readsSteps: true,
      );
      await allCame(events);
      return (pageId: pageId, events: events);
    }

    /// #11's review opened from its row in harbor's list, or in [project]'s,
    /// and read ([readOn]).
    Future<({int pageId, List<ReviewEvent> events})> opened(
      HarborPulls harbor, {
      int? project,
    }) async {
      final page = await harbor.world.reviews.openPull(
        project ?? harbor.projectId,
        11,
      );
      return readOn(harbor, page.id!);
    }

    /// The review of [repository]'s #11 opened by its link, by [agent], as
    /// `ruddr review open` opens one, and read ([readOn]).
    Future<({int pageId, List<ReviewEvent> events})> openedByLink(
      HarborPulls harbor,
      Teammate agent, {
      required String repository,
    }) async {
      await harbor.world.reviews.openFor(
        agent.token,
        'https://github.com/$repository/pull/11',
      );
      final page = (await harbor.world.pageRowsOf(agent)).single;
      return readOn(harbor, page.id!);
    }

    /// What a hover over "moor", in the package "pier", says of it.
    Future<String?> hoverOver(HarborPulls harbor, int pageId) =>
        harbor.world.reviews.hover(pageId, pier, ReviewSide.head, 1, 4);

    /// Its refusal in the words the app shows.
    final isRefused = throwsA(
      isA<AgentException>()
          .having(
            (refused) => refused.kind,
            'kind',
            AgentErrorKind.unprepared,
          )
          .having(
            (refused) => refused.says,
            'says',
            'Its packages aren\'t prepared.',
          ),
    );

    group(
      'Given harbor\'s PR #11 from juno, whom you don\'t work with, whose package "pier" and whose top folder each bring a plugin, and its review open,',
      () {
        late HarborPulls harbor;
        late int pageId;
        late List<ReviewEvent> events;

        setUp(() async {
          harbor = await harborWith(
            author: 'juno',
            association: 'CONTRIBUTOR',
            writes: {
              ...package('pier'),
              'plugin.sh': sled.leaving('server'),
            },
          );
          (:pageId, :events) = await opened(harbor);
        });

        test(
          'when nothing more of it comes by itself, '
          'then the app is told that it waits for you, and that juno wrote it.',
          () {
            expect(comingIn(events)!.waitsFor, 'juno');
          },
        );

        test(
          'when nothing more of it comes by itself, '
          'then its files show.',
          () {
            expect(filesIn(events), contains(pier));
          },
        );

        test(
          'when nothing more of it comes by itself, '
          'then its folder is there for your editor.',
          () async {
            final view = await harbor.world.reviewOnceWhole(pageId);

            expect(File('${view.path}/$pier').existsSync(), isTrue);
          },
        );

        test(
          'when its review opens in a second project on harbor\'s repository, '
          'then the app is told there too that it waits for you (S1003).',
          () async {
            final second = await harbor.projectOnRepository('lighthouse');
            final there = await opened(harbor, project: second);

            expect(comingIn(there.events)!.waitsFor, 'juno');
          },
        );

        test(
          'when an agent in another project opens its review too and drops it, and you press Prepare on yours, '
          'then its package is prepared (S1003).',
          () async {
            await openAndDropElsewhere(
              harbor.world,
              'https://github.com/${HarborPulls.repository}/pull/11',
            );
            events.clear();
            await harbor.world.reviews.prepare(pageId);
            await allCame(events);

            expect(sled.left, contains('pier'));
          },
        );

        test(
          'when you hover over a name, '
          'then it\'s refused, in words the app can show.',
          () async {
            await expectLater(hoverOver(harbor, pageId), isRefused);
          },
        );

        test(
          'when you ask for a name\'s definition, '
          'then it\'s refused, in words the app can show.',
          () async {
            await expectLater(
              harbor.world.reviews.definition(
                pageId,
                pier,
                ReviewSide.head,
                1,
                4,
              ),
              isRefused,
            );
          },
        );

        test(
          'when the app reads ahead, for its colours, for a name\'s places and for the names you may go to, '
          'then it\'s given none, with no refusal.',
          () async {
            final reviews = harbor.world.reviews;
            final code = await reviews.code(pageId, pier);
            final lines = await reviews.lines(
              pageId,
              pier,
              ReviewSide.head,
              1,
              3,
            );
            final places = await reviews.places(
              pageId,
              pier,
              ReviewSide.head,
              1,
              4,
            );
            final names = await reviews.symbolsNamed(pageId, 'moor');

            expect(
              [code, lines.tokens, places, names],
              [isNull, isEmpty, isEmpty, isEmpty],
            );
          },
        );

        test(
          'when the app asks for its colours, and is refused a card and a definition, '
          'then nothing that it brings ran.',
          () async {
            final reviews = harbor.world.reviews;
            await reviews.code(pageId, pier);
            await expectLater(hoverOver(harbor, pageId), isRefused);
            await expectLater(
              reviews.definition(pageId, pier, ReviewSide.head, 1, 4),
              isRefused,
            );

            expect([...sled.left, ...reviews.languageServers.keys], isEmpty);
          },
        );

        test(
          'when you press Prepare, '
          'then its package is prepared, and it waits for nothing.',
          () async {
            events.clear();
            await harbor.world.reviews.prepare(pageId);
            await allCame(events);

            expect(
              (comingIn(events)!.waitsFor, sled.left.join(' ')),
              (null, 'pier'),
            );
          },
        );

        test(
          'when you press Prepare, and hover over a name, '
          'then its card says what it is.',
          () async {
            await harbor.world.reviews.prepare(pageId);
            final hover = await hoverOver(harbor, pageId);

            expect(hover, contains('fn moor'));
          },
        );

        test(
          'when you press Prepare on two devices at once, '
          'then its package is prepared once.',
          () async {
            events.clear();
            await Future.wait([
              harbor.world.reviews.prepare(pageId),
              harbor.world.reviews.prepare(pageId),
            ]);
            await allCame(events);

            expect(sled.left, ['pier']);
          },
        );

        test(
          'when you write a file in its folder, and press Prepare after, '
          'then what you wrote is there still.',
          () async {
            final view = await harbor.world.reviewOnceWhole(pageId);
            final yours = File('${view.path}/pier/tide.txt');
            await yours.writeAsString('high at nine\n');
            events.clear();
            await harbor.world.reviews.prepare(pageId);
            await allCame(events);

            expect(await yours.readAsString(), 'high at nine\n');
          },
        );

        test(
          'when the server starts again, and its review is read, '
          'then it waits for you still, with nothing run.',
          () async {
            await harbor.restart();
            final again = await opened(harbor);

            expect(
              (comingIn(again.events)!.waitsFor, sled.left.join(' ')),
              ('juno', ''),
            );
          },
        );

        test(
          'when the server starts again, and you press Prepare, '
          'then its package is prepared.',
          () async {
            await harbor.restart();
            final again = await opened(harbor);
            again.events.clear();
            await harbor.world.reviews.prepare(again.pageId);
            await allCame(again.events);

            expect(sled.left, ['pier']);
          },
        );

        test(
          'when you add juno to the project\'s collaborators, '
          'then its package is prepared, with no press of yours.',
          () async {
            events.clear();
            await harbor.world.reviews.addCollaborator(
              harbor.projectId,
              'juno',
            );
            await allCame(events);

            expect(
              (comingIn(events)!.waitsFor, sled.left.join(' ')),
              (null, 'pier'),
            );
          },
        );
      },
    );

    group(
      'Given harbor\'s PR #11 from juno, whom you don\'t work with, prepared by your press,',
      () {
        late HarborPulls harbor;
        late int pageId;
        late List<ReviewEvent> events;

        setUp(() async {
          harbor = await harborWith(
            author: 'juno',
            association: 'CONTRIBUTOR',
            writes: package('pier'),
            pullEvery: const Duration(milliseconds: 50),
          );
          (:pageId, :events) = await opened(harbor);
          events.clear();
          await harbor.world.reviews.prepare(pageId);
          await allCame(events);
          events.clear();
        });

        test(
          'when juno pushes a commit with a package more, "berth", '
          'then that one is prepared by itself.',
          () async {
            await harbor.put([
              HarborPull(
                11,
                title: 'Moor at the pier',
                author: 'juno',
                association: 'CONTRIBUTOR',
                at: DateTime.utc(2026, 12, 9, 11),
                writes: {
                  '.gitignore': '.sled/\n',
                  ...package('pier'),
                  ...package('berth'),
                },
              ),
            ], updated: DateTime.utc(2026, 12, 9, 12));
            await until(
              () => events.any((event) => event.coming?.packages != null),
              what: 'the new commit\'s packages',
            );
            await allCame(events);

            expect(sled.left, contains('berth'));
          },
        );

        test(
          'when the server starts again, and you hover over a name, '
          'then its card says what it is.',
          () async {
            await harbor.restart();
            final again = await opened(harbor);
            final hover = await hoverOver(harbor, again.pageId);

            expect(hover, contains('fn moor'));
          },
        );

        test(
          'when its review opens in a second project on harbor\'s repository, '
          'then it waits for nothing there.',
          () async {
            final second = await harbor.projectOnRepository('lighthouse');
            final there = await opened(harbor, project: second);

            expect(comingIn(there.events)!.waitsFor, isNull);
          },
        );
      },
    );

    group(
      'Given harbor\'s PR #11 from juno, whom you added to the project\'s collaborators, and its language\'s server reading it,',
      () {
        late HarborPulls harbor;
        late int pageId;
        late List<ReviewEvent> events;
        late int server;

        setUp(() async {
          harbor = await harborWith(
            author: 'juno',
            association: 'CONTRIBUTOR',
            writes: package('pier'),
          );
          await harbor.world.reviews.addCollaborator(harbor.projectId, 'juno');
          (:pageId, :events) = await opened(harbor);
          await hoverOver(harbor, pageId);
          server = harbor.world.reviews.languageServers.keys.single;
          events.clear();
        });

        test(
          'when you take juno off the list, '
          'then the app is told that it waits for you.',
          () async {
            await harbor.world.reviews.removeCollaborator(
              harbor.projectId,
              'juno',
            );
            await allCame(events);

            expect(comingIn(events)!.waitsFor, 'juno');
          },
        );

        test(
          'when you take juno off the list, '
          'then its server stops.',
          () async {
            await harbor.world.reviews.removeCollaborator(
              harbor.projectId,
              'juno',
            );
            await until(() => !runs(server), what: 'the server\'s end');

            expect(harbor.world.reviews.languageServers, isEmpty);
          },
        );

        test(
          'when the project\'s folder comes to name another repository, sam/harbor, '
          'then the app is told that it waits for you.',
          () async {
            await harbor.remoteNames(HarborPulls.other);
            await allCame(events);

            expect(comingIn(events)!.waitsFor, 'juno');
          },
        );
      },
    );

    group(
      'Given PR #11 of juno/skiff, a repository none of your projects is on, from juno, its owner, its review opened by its link in harbor\'s chat,',
      () {
        late HarborPulls harbor;
        late List<ReviewEvent> events;

        setUp(() async {
          harbor = await harborWith(
            repository: elsewhere,
            author: 'juno',
            association: 'OWNER',
            writes: package('pier'),
          );
          (pageId: _, :events) = await openedByLink(
            harbor,
            await harbor.world.coordinatorInRepository(harbor.checkout),
            repository: elsewhere,
          );
        });

        test(
          'when nothing more of it comes by itself, '
          'then it waits for you.',
          () {
            expect(
              (comingIn(events)!.waitsFor, sled.left.join(' ')),
              ('juno', ''),
            );
          },
        );

        test(
          'when you make a project on juno/skiff, '
          'then its package is prepared, with no press of yours.',
          () async {
            events.clear();
            await harbor.projectOn(elsewhere, name: 'skiff');
            await allCame(events);

            expect(
              (comingIn(events)!.waitsFor, sled.left.join(' ')),
              (null, 'pier'),
            );
          },
        );
      },
    );

    test(
      'Given PR #11 of juno/skiff, a repository none of your projects is on, from mira, whom you added to harbor\'s collaborators, '
      'when its review opens by its link in harbor\'s chat, '
      'then it waits for you.',
      () async {
        final harbor = await harborWith(
          repository: elsewhere,
          author: 'mira',
          association: 'CONTRIBUTOR',
          writes: package('pier'),
        );
        await harbor.world.reviews.addCollaborator(harbor.projectId, 'mira');
        final (pageId: _, :events) = await openedByLink(
          harbor,
          await harbor.world.coordinatorInRepository(harbor.checkout),
          repository: elsewhere,
        );

        expect(
          (comingIn(events)!.waitsFor, sled.left.join(' ')),
          ('mira', ''),
        );
      },
    );

    test(
      'Given PR #11 of juno/skiff, a repository none of your projects is on, from sam, as whom you\'re signed in, '
      'when its review opens by its link in harbor\'s chat, '
      'then its package is prepared by itself.',
      () async {
        final harbor = await harborWith(
          repository: elsewhere,
          author: 'sam',
          association: 'NONE',
          fork: 'sam/skiff',
          writes: package('pier'),
        );
        await openedByLink(
          harbor,
          await harbor.world.coordinatorInRepository(harbor.checkout),
          repository: elsewhere,
        );

        expect(sled.left, ['pier']);
      },
    );

    test(
      'Given harbor\'s PR #11 from juno, whom you added to the project\'s collaborators, and an agent in a project of its own, "desk", '
      'when that agent opens its review by its link, '
      'then its package is prepared by itself.',
      () async {
        final harbor = await harborWith(
          author: 'juno',
          association: 'CONTRIBUTOR',
          writes: package('pier'),
        );
        await harbor.world.reviews.addCollaborator(harbor.projectId, 'juno');
        await openedByLink(
          harbor,
          await harbor.world.coordinatorOf('desk'),
          repository: HarborPulls.repository,
        );

        expect(sled.left, ['pier']);
      },
    );

    test(
      'Given harbor\'s PR #11 from dependabot, which stands on the project\'s collaborators, '
      'when its review opens, '
      'then its package is prepared by itself.',
      () async {
        final harbor = await harborWith(
          author: dependabot,
          association: 'CONTRIBUTOR',
          writes: package('pier'),
        );
        await opened(harbor);

        expect(sled.left, ['pier']);
      },
    );

    test(
      'Given harbor\'s PR #11 from sam, as whom you\'re signed in, from a fork of a repository where you\'re nobody, '
      'when its review opens, '
      'then its package is prepared by itself.',
      () async {
        final harbor = await harborWith(
          author: 'sam',
          association: 'NONE',
          fork: 'sam/harbor',
          writes: package('pier'),
        );
        await opened(harbor);

        expect(sled.left, ['pier']);
      },
    );

    test(
      'Given harbor\'s PR #11, which an agent of yours opened by your login, sam, '
      'when that agent opens its review for you, '
      'then its package is prepared by itself.',
      () async {
        final harbor = await harborWith(
          author: 'sam',
          association: 'CONTRIBUTOR',
          writes: package('pier'),
        );
        final agent = await harbor.world.coordinatorInRepository(
          harbor.checkout,
        );
        await harbor.world.reviews.openFor(agent.token, mooringUrl);
        await opened(harbor);

        expect(sled.left, ['pier']);
      },
    );

    test(
      'Given harbor\'s PR #11 from mira, a member of harbor-dev, from a fork, '
      'when its review opens, '
      'then its package is prepared by itself.',
      () async {
        final harbor = await harborWith(
          author: 'mira',
          association: 'MEMBER',
          fork: 'mira/harbor',
          writes: package('pier'),
        );
        await opened(harbor);

        expect(sled.left, ['pier']);
      },
    );

    test(
      'Given harbor\'s PR #11 from mira, a member of harbor-dev, whom you moved to Community, '
      'when its review opens, '
      'then it waits for you.',
      () async {
        final harbor = await harborWith(
          author: 'mira',
          association: 'MEMBER',
          writes: package('pier'),
        );
        await harbor.readOnce();
        await harbor.world.reviews.removeCollaborator(
          harbor.projectId,
          'mira',
        );
        final (pageId: _, :events) = await opened(harbor);

        expect(
          (comingIn(events)!.waitsFor, sled.left.join(' ')),
          ('mira', ''),
        );
      },
    );

    test(
      'Given harbor\'s PR #11 from juno, whom you don\'t work with, from a branch of harbor itself, '
      'when its review opens, '
      'then it waits for you.',
      () async {
        final harbor = await harborWith(
          author: 'juno',
          association: 'CONTRIBUTOR',
          writes: package('pier'),
        );
        final (pageId: _, :events) = await opened(harbor);

        expect(
          (comingIn(events)!.waitsFor, sled.left.join(' ')),
          ('juno', ''),
        );
      },
    );

    test(
      'Given harbor\'s PR #11 from juno, whom you don\'t work with, that changes nothing but words, '
      'when its review opens, '
      'then it waits for nothing, as nothing would run.',
      () async {
        final harbor = await harborWith(
          author: 'juno',
          association: 'CONTRIBUTOR',
          writes: const {'README.md': 'Moor at the pier.\n'},
        );
        final (pageId: _, :events) = await opened(harbor);

        expect(comingIn(events)!.waitsFor, isNull);
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
